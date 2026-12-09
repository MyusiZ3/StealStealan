--!strict
-- RoamingPenClient.client.luau
-- Spawns & animates free-roaming blocky animals AND up to 30 hatching crates inside each plot's Open-Pen Paddock.
-- Supports random sizeRatio scaling, 7 mutation VFX, Rainbow hue cycling, varied crate biome/rarity visuals, and live hatch countdowns.

local AvatarEditorService = game:GetService("AvatarEditorService")
local ExperienceNotificationService = game:GetService("ExperienceNotificationService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Types = require(ReplicatedStorage.Shared.Types)
local GameConfig = require(ReplicatedStorage.Config.GameConfig)
local RewardConfig = require(ReplicatedStorage.Config.RewardConfig)
local AnimalConfig = require(ReplicatedStorage.Config.AnimalConfig)
local AnimalVisualBuilder = require(ReplicatedStorage.Modules.AnimalVisualBuilder)
local VoxelPets = require(ReplicatedStorage.Modules.VoxelPets)
local CinematicVFX = require(ReplicatedStorage.Modules.CinematicVFX)
local RarityEffects = require(ReplicatedStorage.Modules.RarityEffects)
local FormatUtil = require(ReplicatedStorage.Modules.FormatUtil)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

RarityEffects.BindWorldCrateEffects()

local localPlayer = Players.LocalPlayer

type PetAIState = "Idle" | "Walk" | "Run" | "Fly" | "Play" | "Sit" | "Sleep" | "Roar" | "HappyJump"

type RoamingEntity = {
	uid: string,
	plotIndex: number,
	isOwn: boolean,
	speciesId: string,
	rawSizeRatio: number,
	speciesBaseScale: number,
	isColossus: boolean,
	appliedScale: number,
	model: Model,
	root: BasePart,
	rootRelToPivot: CFrame,
	fastRootMove: boolean,
	archetype: string,
	isVoxelRig: boolean,
	isRainbow: boolean,
	isScrambled: boolean,
	orbitParts: { { part: BasePart, radius: number, phase: number, y: number } },
	vfxInstances: { Instance },
	highlight: Highlight?,
	highlights: { Highlight },
	cartoonOutline: Highlight?,
	vfxCulled: boolean,
	rigAccum: number,
	pos: Vector3,
	targetPos: Vector3,
	yaw: number,
	speed: number,
	waitUntil: number,
	phase: number,
	aiState: PetAIState,
	stateEndsAt: number,
	flyAlt: number,
	targetFlyAlt: number,
	paddockCF: CFrame,
	topY: number,
	halfZ: number,
	footBotRel: number,
	rarityLabel: TextLabel?,
	shortName: string,
	rarityName: string,
}

type PlacedCrateVisual = {
	uid: string,
	plotIndex: number,
	isOwn: boolean,
	model: Model,
	root: BasePart,
	rootRelToPivot: CFrame,
	baseCF: CFrame,
	localX: number,
	localZ: number,
	sizeScale: number,
	hatchDuration: number,
	lastRelScale: number,
	originSource: string?,
	unlockAt: number,
	rarity: Types.AnimalRarity,
	statusLabel: TextLabel,
	prompt: ProximityPrompt?,
	phase: number,
	atRest: boolean,
}

local function isClientInstantUnbox(isOwnPlot: boolean): boolean
	return Workspace:GetAttribute("InstantUnboxParty") == true
		or (isOwnPlot and localPlayer:GetAttribute("AdminInstantUnbox") == true)
end

local function applyCrateStatusLabel(statLbl: TextLabel, isOwn: boolean, rem: number, instantNow: boolean, prompt: ProximityPrompt?)
	if rem > 0 and instantNow then
		statLbl.Visible = isOwn
		statLbl.Text = if isOwn then "INSTANT UNBOX! [E]" else ""
		statLbl.TextColor3 = Color3.fromRGB(56, 224, 255)
		if prompt then
			prompt.ActionText = "Open Crate"
		end
	elseif rem > 0 then
		statLbl.Visible = true
		statLbl.Text = "Hatch: " .. FormatUtil.Time(rem)
		statLbl.TextColor3 = Color3.fromRGB(255, 224, 96)
		if prompt then
			prompt.ActionText = FormatUtil.Time(rem)
		end
	else
		statLbl.Visible = isOwn
		statLbl.Text = if isOwn then "READY! Click / [E]" else ""
		statLbl.TextColor3 = Color3.fromRGB(108, 255, 132)
		if prompt then
			prompt.ActionText = "Open Crate"
		end
	end
end

local currentPlotsPayload: any = {}
local currentSettings: Types.PlayerSettings = table.clone(GameConfig.DEFAULT_SETTINGS) :: any
local PET_VIEW_KEYS = { "hideOwnAnimals", "hideOtherAnimals", "hideOwnCrates", "compactPetSize", "disableVFX", "lowVFX", "showPetNames", "petOutline" }
local function syncSettingsFromPlayerAttributes(): boolean
	local changed = false
	local nowClk = os.clock()
	for _, k in ipairs(PET_VIEW_KEYS) do
		local ov = localPlayer:GetAttribute("LocalOverride_" .. k)
		local resolved: any = nil
		if type(ov) == "boolean" then
			local ovAt = tonumber(localPlayer:GetAttribute("LocalOverrideAt_" .. k)) or 0
			if ovAt == 0 or (nowClk - ovAt) < 2.5 then
				resolved = ov
			else
				localPlayer:SetAttribute("LocalOverride_" .. k, nil)
				localPlayer:SetAttribute("LocalOverrideAt_" .. k, nil)
			end
		end
		if resolved == nil then
			local srvVal = localPlayer:GetAttribute("Setting_" .. k)
			if type(srvVal) == "boolean" then
				resolved = srvVal
			end
		end
		if type(resolved) == "boolean" and (currentSettings :: any)[k] ~= resolved then
			(currentSettings :: any)[k] = resolved
			changed = true
		end
	end
	return changed
end
syncSettingsFromPlayerAttributes()
local activeEntities: { RoamingEntity } = {}
local activeEntitiesByUid: { [string]: RoamingEntity } = {}
local activePlacedCrates: { PlacedCrateVisual } = {}
local activeCratesByUid: { [string]: PlacedCrateVisual } = {}
local rainbowParts: { BasePart } = {}
local delayedAnimalUids: { [string]: boolean } = {}
local lastAnimalHideSig = ""
local forceHighlightBudgetNextFrame = true

local function clearAllPetEntities()
	for _, ent in ipairs(activeEntities) do
		if ent.model then
			ent.model:Destroy()
		end
	end
	table.clear(activeEntities)
	table.clear(activeEntitiesByUid)
	table.clear(rainbowParts)
end

local function clearAllEntities()
	clearAllPetEntities()
	for _, cr in ipairs(activePlacedCrates) do
		if cr.model then
			cr.model:Destroy()
		end
	end
	table.clear(activePlacedCrates)
	table.clear(activeCratesByUid)
end

local terrainGroundRayParams = RaycastParams.new()
terrainGroundRayParams.FilterType = Enum.RaycastFilterType.Include
terrainGroundRayParams.FilterDescendantsInstances = { Workspace.Terrain }

local paddockSurfaceYCache: { [number]: { [string]: number } } = {}

local function getCachedPaddockSurfaceY(plotIndex: number, paddockCF: CFrame, localX: number, topY: number, localZ: number): number
	local gx = math.round(localX / 4)
	local gz = math.round(localZ / 4)
	local key = tostring(gx) .. ":" .. tostring(gz)
	local plotCache = paddockSurfaceYCache[plotIndex]
	if not plotCache then
		plotCache = {}
		paddockSurfaceYCache[plotIndex] = plotCache
	end
	local cached = plotCache[key]
	if cached then
		return cached
	end
	local basePos = (paddockCF * CFrame.new(localX, topY, localZ)).Position
	local hit = Workspace:Raycast(basePos + Vector3.new(0, 12, 0), Vector3.new(0, -16, 0), terrainGroundRayParams)
	local surfaceY = if hit and hit.Position.Y > basePos.Y then hit.Position.Y else basePos.Y
	plotCache[key] = surfaceY
	return surfaceY
end

local function randomLocalPaddockPos(paddockTopY: number?, halfZ: number?): Vector3
	local topY = paddockTopY or 0.04
	local hz = math.max(8, math.floor(halfZ or 10))
	return Vector3.new(math.random(-16, 16), topY, math.random(-hz, hz))
end

local function computeEntityGroundCFrame(plotIndex: number, paddockCF: CFrame, localX: number, topY: number, localZ: number, hopY: number, yaw: number, footBotRel: number): CFrame
	local basePos = (paddockCF * CFrame.new(localX, topY, localZ)).Position
	local surfaceY = getCachedPaddockSurfaceY(plotIndex, paddockCF, localX, topY, localZ)
	local rotOnly = paddockCF - paddockCF.Position
	return CFrame.new(basePos.X, surfaceY + hopY - footBotRel, basePos.Z) * rotOnly * CFrame.Angles(0, yaw, 0)
end

local FLY_PREFERRED_ARCHETYPES: { [string]: boolean } = {
	WingedDrake = true,
	EasternSerpent = true,
	AquaticPlesiosaur = true,
}

type StateWeightSpec = { state: PetAIState, w: number }
local FLYER_WEIGHTS: { StateWeightSpec } = {
	{ state = "Fly", w = 20 },
	{ state = "Walk", w = 18 },
	{ state = "Run", w = 10 },
	{ state = "Idle", w = 10 },
	{ state = "Sit", w = 12 },
	{ state = "Sleep", w = 8 },
	{ state = "Roar", w = 9 },
	{ state = "HappyJump", w = 7 },
	{ state = "Play", w = 6 },
}
local GROUND_WEIGHTS: { StateWeightSpec } = {
	{ state = "Fly", w = 6 },
	{ state = "Walk", w = 22 },
	{ state = "Run", w = 12 },
	{ state = "Idle", w = 12 },
	{ state = "Sit", w = 14 },
	{ state = "Sleep", w = 10 },
	{ state = "Roar", w = 10 },
	{ state = "HappyJump", w = 8 },
	{ state = "Play", w = 6 },
}

local function pickRandomPetState(ent: RoamingEntity, now: number)
	local tableW = if FLY_PREFERRED_ARCHETYPES[ent.archetype] then FLYER_WEIGHTS else GROUND_WEIGHTS
	local prevState = ent.aiState
	local chosen: PetAIState = "Idle"
	for _ = 1, 3 do
		local roll = math.random(1, 100)
		local acc = 0
		for _, spec in ipairs(tableW) do
			acc += spec.w
			if roll <= acc then
				chosen = spec.state
				break
			end
		end
		if chosen ~= prevState then
			break
		end
	end

	ent.aiState = chosen
	if chosen == "Fly" then
		ent.stateEndsAt = now + (math.random(32, 68) * 0.1)
		ent.speed = math.random(55, 88) * 0.1
		ent.targetFlyAlt = math.random(22, 50) * 0.1
		ent.targetPos = randomLocalPaddockPos(ent.topY, ent.halfZ)
	elseif chosen == "Walk" then
		ent.stateEndsAt = now + (math.random(25, 58) * 0.1)
		ent.speed = math.random(36, 62) * 0.1
		ent.targetFlyAlt = 0
		ent.targetPos = randomLocalPaddockPos(ent.topY, ent.halfZ)
	elseif chosen == "Run" then
		ent.stateEndsAt = now + (math.random(18, 36) * 0.1)
		ent.speed = math.random(76, 108) * 0.1
		ent.targetFlyAlt = 0
		ent.targetPos = randomLocalPaddockPos(ent.topY, ent.halfZ)
	elseif chosen == "Sit" then
		ent.stateEndsAt = now + (math.random(35, 75) * 0.1)
		ent.speed = 0
		ent.targetFlyAlt = 0
	elseif chosen == "Sleep" then
		ent.stateEndsAt = now + (math.random(50, 95) * 0.1)
		ent.speed = 0
		ent.targetFlyAlt = 0
	elseif chosen == "Roar" then
		ent.stateEndsAt = now + (math.random(20, 36) * 0.1)
		ent.speed = 0
		ent.targetFlyAlt = 0
	elseif chosen == "HappyJump" then
		ent.stateEndsAt = now + (math.random(20, 38) * 0.1)
		ent.speed = 0
		ent.targetFlyAlt = 0
	elseif chosen == "Play" then
		ent.stateEndsAt = now + (math.random(22, 40) * 0.1)
		ent.speed = 0
		ent.targetFlyAlt = 0
	else -- "Idle"
		ent.stateEndsAt = now + (math.random(20, 46) * 0.1)
		ent.speed = 0
		ent.targetFlyAlt = 0
	end
end

-- Deterministic 6x5 grid across dynamic OpenPaddockFloor supporting up to 30 hatching crates neatly
local function computePenCrateSlotLocalPos(slotIndex: number, localX: number?, localZ: number?, paddockTopY: number?, halfZ: number?): Vector3
	local topY = paddockTopY or 0.04
	local hz = math.max(9.5, halfZ or 14.5)
	if type(localX) == "number" and type(localZ) == "number" then
		return Vector3.new(math.clamp(localX, -17.5, 17.5), topY, math.clamp(localZ, -hz, hz))
	end
	local idx0 = math.clamp(slotIndex - 1, 0, GameConfig.PEN.MAX_PLACED_CRATES - 1)
	local col = idx0 % 6
	local row = math.floor(idx0 / 6)
	local x = -15 + col * 6.0
	local zSpan = math.min(hz * 1.6, 28.0)
	local z = -zSpan * 0.5 + row * (zSpan / 4.0)
	return Vector3.new(x, topY, z)
end

local function computeTargetPenVisualScale(rawSizeRatio: number, speciesBaseScale: number, isColossus: boolean, compactPet: boolean, titanicActive: boolean): number
	if compactPet then
		-- "Normal Pet Size (No Giant)": cap giant sizeRatio to 1.0 while keeping natural species proportion
		local cappedRatio = math.min(math.max(rawSizeRatio, 0.5), 1.0)
		local cappedSpecies = if isColossus then math.min(speciesBaseScale, 1.15) else math.min(speciesBaseScale, 1.25)
		return cappedRatio * cappedSpecies
	elseif titanicActive then
		return math.max(rawSizeRatio * 2.1, 2.8) * speciesBaseScale
	end
	return rawSizeRatio * speciesBaseScale
end

local SHORT_NAME_FILLERS: { [string]: boolean } = {
	ancient = true,
	imperial = true,
	elder = true,
	grand = true,
	great = true,
	prime = true,
	supreme = true,
	whispering = true,
	luminous = true,
	mystic = true,
	radiant = true,
	abyssal = true,
	golden = true,
	royal = true,
	wild = true,
	giant = true,
	little = true,
	mini = true,
	baby = true,
	the = true,
}

local function getShortPetMainName(rawName: string): string
	local s = string.gsub(rawName, "[,:%-–%(].*$", "")
	s = string.match(s, "^%s*(.-)%s*$") or rawName
	if s == "" then
		s = rawName
	end
	if s == string.upper(s) and string.match(s, "%a") ~= nil then
		s = string.gsub(string.lower(s), "(%a)([%w']*)", function(first: string, rest: string)
			return string.upper(first) .. rest
		end)
	end
	local words: { string } = {}
	for w in string.gmatch(s, "%S+") do
		table.insert(words, w)
	end
	while #words >= 3 and SHORT_NAME_FILLERS[string.lower(words[1])] do
		table.remove(words, 1)
	end
	if #words >= 3 then
		words = { words[#words - 1], words[#words] }
	end
	local res = table.concat(words, " ")
	if #res > 18 and #words >= 2 then
		res = words[#words]
	end
	if #res > 18 then
		res = string.sub(res, 1, 18)
	end
	return res
end

local function formatPetHeaderText(shortName: string, rarityName: string, showNames: boolean): string
	if showNames and shortName ~= "" then
		return string.format("%s [%s]", shortName, rarityName)
	end
	return rarityName
end

local function applyInPlaceSettingsToEntities()
	local vfxOff = (currentSettings.lowVFX == true) or ((currentSettings :: any).disableVFX == true)
	local compactPet = ((currentSettings :: any).compactPetSize == true)
	local showNames = ((currentSettings :: any).showPetNames ~= false)
	local petOutlineOn = ((currentSettings :: any).petOutline ~= false)
	local titanicActive = Workspace:GetAttribute("TitanicZooActive") == true
	forceHighlightBudgetNextFrame = true
	for _, ent in ipairs(activeEntities) do
		if ent.model and ent.model.Parent then
			if ent.rarityLabel and ent.rarityLabel.Parent then
				local bb = ent.rarityLabel.Parent
				if bb and bb:IsA("BillboardGui") then
					bb.Enabled = showNames
				end
				ent.rarityLabel.Text = formatPetHeaderText(ent.shortName, ent.rarityName, showNames)
			end
			local targetScale = computeTargetPenVisualScale(ent.rawSizeRatio, ent.speciesBaseScale, ent.isColossus, compactPet, titanicActive)
			if math.abs(targetScale - ent.appliedScale) > 0.01 then
				ent.appliedScale = targetScale
				local buildBase = tonumber(ent.model:GetAttribute("_BuildBaseScale")) or ent.appliedScale
				local initScale = tonumber(ent.model:GetAttribute("_InitModelScale")) or 1.0
				if buildBase <= 0.01 then
					buildBase = 1.0
				end
				pcall(function()
					ent.model:ScaleTo(math.clamp(initScale * (targetScale / buildBase), 0.15, 50.0))
				end)
				ent.footBotRel = AnimalVisualBuilder.GetModelVerticalBounds(ent.model)
				ent.rootRelToPivot = ent.model:GetPivot():ToObjectSpace(ent.root.CFrame)
				if ent.rarityLabel and ent.rarityLabel.Parent then
					local bb = ent.rarityLabel.Parent
					if bb and bb:IsA("BillboardGui") then
						local _, boxSz = ent.model:GetBoundingBox()
						local minAboveRoot = (boxSz.Y - ent.root.Size.Y * 0.5) + 1.15
						bb.StudsOffset = Vector3.new(0, math.max(3.6 * targetScale, minAboveRoot), 0)
					end
				end
			end
			for _, vfxInst in ipairs(ent.vfxInstances) do
				if vfxInst.Parent then
					(vfxInst :: any).Enabled = (not vfxOff) and (not ent.vfxCulled)
				end
			end
			if petOutlineOn or vfxOff then
				for _, childHl in ipairs(ent.highlights) do
					if childHl.Parent then
						childHl.Enabled = false
					end
				end
			end
			if ent.cartoonOutline and ent.cartoonOutline.Parent and not petOutlineOn then
				ent.cartoonOutline.Enabled = false
			end
			for _, orb in ipairs(ent.orbitParts) do
				if orb.part.Parent then
					orb.part.Transparency = if vfxOff then 1 else 0
				end
			end
		end
	end
end

local function rebuildEntities(forceReset: boolean?)
	local vfxOff = (currentSettings.lowVFX == true) or ((currentSettings :: any).disableVFX == true)
	local compactPet = ((currentSettings :: any).compactPetSize == true)
	local titanicActive = Workspace:GetAttribute("TitanicZooActive") == true
	local hideSig = tostring(currentSettings.hideOwnAnimals == true) .. "|" .. tostring(currentSettings.hideOtherAnimals == true)
	if hideSig ~= lastAnimalHideSig then
		lastAnimalHideSig = hideSig
		clearAllPetEntities()
	elseif forceReset then
		applyInPlaceSettingsToEntities()
	end

	local gw = Workspace:FindFirstChild("GameWorld")
	local hub = if gw then gw:FindFirstChild("SanctuaryHub") else nil
	local plotsFolder = if hub then hub:FindFirstChild("Plots") else nil
	if not plotsFolder then return end

	local entitiesRoot = gw:FindFirstChild("ClientRoamingAnimals")
	if not entitiesRoot then
		entitiesRoot = Instance.new("Folder")
		entitiesRoot.Name = "ClientRoamingAnimals"
		entitiesRoot.Parent = gw
	end
	local legacyOutlineGrp = entitiesRoot:FindFirstChild("PetsOutlineGroup")
	if legacyOutlineGrp then
		legacyOutlineGrp:Destroy()
	end
	forceHighlightBudgetNextFrame = true

	local wantedAnimalUids: { [string]: boolean } = {}
	local wantedCrateUids: { [string]: boolean } = {}

	for _, plotData in pairs(currentPlotsPayload) do
		local isOwn = (plotData.ownerUserId == localPlayer.UserId)
		local shouldHideAnimals = (isOwn and currentSettings.hideOwnAnimals) or ((not isOwn) and currentSettings.hideOtherAnimals)
		local plotModel = plotsFolder:FindFirstChild("Plot_" .. tostring(plotData.plotIndex))
		local liveAttrOwner = if plotModel then (tonumber(plotModel:GetAttribute("OwnerUserId")) or 0) else -1
		local ownerInServer = (plotData.ownerUserId == 0) or (Players:GetPlayerByUserId(plotData.ownerUserId) ~= nil)
		if plotData.ownerUserId ~= 0 and not ownerInServer and liveAttrOwner == 0 then
			-- Leaving player already vacated on server; clear stale cached plot data immediately
			plotData.ownerUserId = 0
			plotData.ownerName = "Vacant"
			plotData.ownerUsername = ""
			plotData.roamingAnimals = {}
			plotData.pendingCrates = {}
		end

		if plotData.ownerUserId ~= 0 then
			local paddock = if plotModel then plotModel:FindFirstChild("OpenPaddockFloor") else nil
			if paddock and paddock:IsA("BasePart") then
				local paddockCF = paddock.CFrame
				local paddockTopY = paddock.Size.Y * 0.5
				local paddockHalfZ = math.max(9.5, paddock.Size.Z * 0.5 - 2.5)

				-- 1. Diff/Preserve Roaming Animals inside Paddock (Equip Best NEVER resets existing pets!)
				if not shouldHideAnimals and type(plotData.roamingAnimals) == "table" then
					for idx, animal in ipairs(plotData.roamingAnimals) do
						if not delayedAnimalUids[animal.uid] then
							wantedAnimalUids[animal.uid] = true
							local existing = activeEntitiesByUid[animal.uid]
							if existing and existing.model and existing.model.Parent and existing.plotIndex == plotData.plotIndex then
								existing.paddockCF = paddockCF
								existing.topY = paddockTopY
								existing.halfZ = paddockHalfZ
								existing.isOwn = isOwn
								local nextRawSize = tonumber(animal.sizeRatio) or existing.rawSizeRatio
								if math.abs(nextRawSize - existing.rawSizeRatio) > 0.005 then
									existing.rawSizeRatio = nextRawSize
									local targetScale = computeTargetPenVisualScale(existing.rawSizeRatio, existing.speciesBaseScale, existing.isColossus, compactPet, titanicActive)
									if math.abs(targetScale - existing.appliedScale) > 0.01 then
										existing.appliedScale = targetScale
										local buildBase = tonumber(existing.model:GetAttribute("_BuildBaseScale")) or existing.appliedScale
										local initScale = tonumber(existing.model:GetAttribute("_InitModelScale")) or 1.0
										if buildBase <= 0.01 then
											buildBase = 1.0
										end
										pcall(function()
											existing.model:ScaleTo(math.clamp(initScale * (targetScale / buildBase), 0.15, 50.0))
										end)
										existing.footBotRel = AnimalVisualBuilder.GetModelVerticalBounds(existing.model)
										existing.rootRelToPivot = existing.model:GetPivot():ToObjectSpace(existing.root.CFrame)
									end
								end
							else
								if existing and existing.model then
									existing.model:Destroy()
								end
								local vpMod = VoxelPets.GetSpeciesModule(animal.speciesId)
								local speciesBaseScale = VoxelPets.GetNormalizedSpeciesScale(animal.speciesId)
								local isColossus = (vpMod ~= nil and vpMod.Archetype == "CataclysmColossus")
								local visualSizeRatio = computeTargetPenVisualScale(animal.sizeRatio, speciesBaseScale, isColossus, compactPet, titanicActive)
								-- Always keep articulated Motor6D rigs alive even in Low/Disable VFX (only particles/highlights are disabled below)
								local buildOk, builtModel = pcall(function()
									return AnimalVisualBuilder.BuildAnimalModel(animal.speciesId, visualSizeRatio, animal.mutation, false)
								end)
								if not buildOk or not builtModel then
									warn("[RoamingPenClient] Failed to build pet:", animal.speciesId, builtModel)
									continue
								end
								local model = builtModel :: Model
								local root = (model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart", true)) :: BasePart?
								if not root then
									model:Destroy()
									task.delay(1.0, function()
										rebuildEntities(false)
									end)
									continue
								end
								if not model.PrimaryPart then
									model.PrimaryPart = root
								end
								model:SetAttribute("_InitModelScale", model:GetScale())
								model:SetAttribute("_BuildBaseScale", visualSizeRatio)
								model.Name = string.format("P%d_%s_%s", plotData.plotIndex, animal.speciesId, string.sub(animal.uid, 1, 6))

								local spec = AnimalConfig.GetById(animal.speciesId)
								local _, boxSz = model:GetBoundingBox()
								local minAboveRoot = (boxSz.Y - root.Size.Y * 0.5) + 1.15
								local showNames = ((currentSettings :: any).showPetNames ~= false)
								local bb = Instance.new("BillboardGui")
								bb.Size = UDim2.fromScale(4.6, 0.95)
								bb.StudsOffset = Vector3.new(0, math.max(3.6 * visualSizeRatio, minAboveRoot), 0)
								bb.MaxDistance = 42
								bb.Enabled = showNames
								bb.Parent = root

								local rarityName = if spec then tostring(spec.rarity) else "Common"
								local shortName = getShortPetMainName(if spec then spec.name else animal.speciesId)
								local inc = AnimalConfig.ComputeIncomePerSec(animal)

								local lbl = Instance.new("TextLabel")
								lbl.Name = "RarityLabel"
								lbl.Size = UDim2.fromScale(1, 0.58)
								lbl.Position = UDim2.fromScale(0, 0)
								lbl.BackgroundTransparency = 1
								lbl.Text = formatPetHeaderText(shortName, rarityName, showNames)
								lbl.TextColor3 = GameConfig.RARITY_COLORS[rarityName] or Color3.new(1, 1, 1)
								lbl.Font = Enum.Font.FredokaOne
								lbl.TextScaled = true
								lbl.Parent = bb
								local lblSt = Instance.new("UIStroke")
								lblSt.Thickness = 2.6
								lblSt.Color = Color3.fromRGB(10, 12, 16)
								lblSt.Parent = lbl
								if spec and GameConfig.IsCosmicOrAbove(spec.rarity) then
									RarityEffects.ApplyTextEffect(lbl, spec.rarity)
								end

								local cashLbl = Instance.new("TextLabel")
								cashLbl.Name = "CashPerSecLabel"
								cashLbl.Size = UDim2.fromScale(0.86, 0.36)
								cashLbl.Position = UDim2.fromScale(0.07, 0.60)
								cashLbl.BackgroundTransparency = 1
								cashLbl.Text = "$" .. FormatUtil.Number(inc) .. "/s"
								cashLbl.TextColor3 = Color3.fromRGB(108, 255, 132)
								cashLbl.Font = Enum.Font.FredokaOne
								cashLbl.TextScaled = true
								cashLbl.Parent = bb
								local cashSt = Instance.new("UIStroke")
								cashSt.Thickness = 2.0
								cashSt.Color = Color3.fromRGB(10, 12, 16)
								cashSt.Parent = cashLbl

								local footBotRel = AnimalVisualBuilder.GetModelVerticalBounds(model)
								local startLocal = randomLocalPaddockPos(paddockTopY, paddockHalfZ)
								local initYaw = math.random() * math.pi * 2
								model:PivotTo(computeEntityGroundCFrame(plotData.plotIndex, paddockCF, startLocal.X, paddockTopY, startLocal.Z, 0, initYaw, footBotRel))
								model.Parent = entitiesRoot

								local entOrbits: { { part: BasePart, radius: number, phase: number, y: number } } = {}
								local entVfx: { Instance } = {}
								local entHighlight: Highlight? = nil
								local entHighlights: { Highlight } = {}
								local hasExtraAnchored = false
								for _, d in ipairs(model:GetDescendants()) do
									if d:IsA("BasePart") then
										if animal.mutation == "Rainbow" and d.Name ~= "Eye" then
											table.insert(rainbowParts, d)
										end
										if d:GetAttribute("OrbitRing") == true then
											if vfxOff then
												d.Transparency = 1
											else
												table.insert(entOrbits, {
													part = d,
													radius = tonumber(d:GetAttribute("OrbitRadius")) or 1.8,
													phase = tonumber(d:GetAttribute("OrbitPhase")) or 0,
													y = tonumber(d:GetAttribute("OrbitY")) or 2.2,
												})
											end
										elseif d ~= root and d.Anchored then
											hasExtraAnchored = true
										end
									elseif d:IsA("Highlight") then
										-- Managed separately under strict global GPU Highlight cap (and disabled while PetCartoonOutline is ON so 3D pets never override black outline)
										d.Enabled = false
										table.insert(entHighlights, d)
										if not vfxOff and not entHighlight then
											entHighlight = d
										end
									elseif
										(d:IsA("ParticleEmitter") or d:IsA("Beam") or d:IsA("Trail") or d:IsA("PointLight"))
										and (d :: any).Enabled == true
									then
										if vfxOff then
											(d :: any).Enabled = false
										else
											table.insert(entVfx, d)
										end
									end
								end

								local cartoonHL = Instance.new("Highlight")
								cartoonHL.Name = "PetCartoonOutline"
								cartoonHL.FillTransparency = 1
								cartoonHL.OutlineColor = Color3.fromRGB(10, 10, 14)
								cartoonHL.OutlineTransparency = 0
								cartoonHL.DepthMode = Enum.HighlightDepthMode.Occluded
								cartoonHL.Adornee = model
								cartoonHL.Enabled = false
								cartoonHL.Parent = model

								local isVoxRig = (model:GetAttribute("VoxelRig") == true)
								local rootRelToPivot = model:GetPivot():ToObjectSpace(root.CFrame)
								local initNow = os.clock()
								local newEnt: RoamingEntity = {
									uid = animal.uid,
									plotIndex = plotData.plotIndex,
									isOwn = isOwn,
									speciesId = animal.speciesId,
									rawSizeRatio = animal.sizeRatio,
									speciesBaseScale = speciesBaseScale,
									isColossus = isColossus,
									appliedScale = visualSizeRatio,
									model = model,
									root = root,
									rootRelToPivot = rootRelToPivot,
									fastRootMove = isVoxRig and root.Anchored and (not hasExtraAnchored),
									archetype = tostring(model:GetAttribute("Archetype") or ""),
									isVoxelRig = isVoxRig,
									isRainbow = (animal.mutation == "Rainbow"),
									isScrambled = (animal.mutation == "Scrambled"),
									orbitParts = entOrbits,
									vfxInstances = entVfx,
									highlight = entHighlight,
									highlights = entHighlights,
									cartoonOutline = cartoonHL,
									vfxCulled = false,
									rigAccum = 0,
									pos = startLocal,
									targetPos = randomLocalPaddockPos(paddockTopY, paddockHalfZ),
									yaw = initYaw,
									speed = math.random(4, 7),
									waitUntil = initNow + (idx * 0.2),
									phase = idx * 0.9 + math.random() * 2.5,
									aiState = "Idle",
									stateEndsAt = initNow,
									flyAlt = 0,
									targetFlyAlt = 0,
									paddockCF = paddockCF,
									topY = paddockTopY,
									halfZ = paddockHalfZ,
									footBotRel = footBotRel,
									rarityLabel = lbl,
									shortName = shortName,
									rarityName = rarityName,
								}
								pickRandomPetState(newEnt, initNow)
								-- Stagger initial switch times across pets in the same cage
								newEnt.stateEndsAt = initNow + 0.8 + math.random() * 4.2
								activeEntitiesByUid[animal.uid] = newEnt
								table.insert(activeEntities, newEnt)
							end
						end
					end
				end

				-- 2. Diff/Preserve Up to 30 Hatching Crates Physically Inside Open Paddock
				local shouldHideCrates = isOwn and ((currentSettings :: any).hideOwnCrates == true)
				if not shouldHideCrates and type(plotData.pendingCrates) == "table" then
					local nowUnix = os.time()
					for idx, crate in ipairs(plotData.pendingCrates) do
						wantedCrateUids[crate.uid] = true
						local existingCr = activeCratesByUid[crate.uid]
						if existingCr and existingCr.model and existingCr.model.Parent and existingCr.plotIndex == plotData.plotIndex then
							existingCr.unlockAt = crate.unlockAt or nowUnix
						else
							if existingCr and existingCr.model then
								existingCr.model:Destroy()
							end
							local slotIdx = tonumber(crate.placedSlot) or idx
							local sc = tonumber(crate.sizeScale) or GameConfig.ComputeCrateScale(crate.rarity)
							local crateSpec = if typeof(crate.speciesId) == "string" then AnimalConfig.GetById(crate.speciesId) else nil
							local variantIdx = tonumber(crate.variantIdx) or (if crateSpec then ((crateSpec.indexNumber % 3) + 1) else ((slotIdx % 3) + 1))
							local crateTitle = AnimalVisualBuilder.GetCrateVariantInfo(crate.biomeId, crate.rarity, variantIdx)
							local crateModel = AnimalVisualBuilder.BuildCrateModel(crate.rarity, crate.biomeId, sc, {
								isBuried = false,
								canCollide = false,
								showBeacon = false,
								variant = variantIdx,
								lowDetail = not isOwn,
							})
							crateModel.Name = string.format("PenCrate_%d_%s", slotIdx, string.sub(crate.uid, 1, 6))

							local localPos = computePenCrateSlotLocalPos(slotIdx, crate.localX, crate.localZ, paddockTopY, paddockHalfZ)
							local yaw = ((slotIdx * 37) % 360) * math.pi / 180
							local baseCF = paddockCF * CFrame.new(localPos) * CFrame.Angles(0, yaw, 0)
							crateModel:PivotTo(baseCF)

							local cRoot = crateModel.PrimaryPart :: BasePart
							cRoot.CanQuery = true

							local rarityCol = GameConfig.RARITY_COLORS[crate.rarity] or Color3.new(1, 1, 1)
							local bb = Instance.new("BillboardGui")
							bb.Size = UDim2.fromOffset(182, 52)
							bb.StudsOffset = Vector3.new(0, 3.6 * sc + 1.4, 0)
							bb.MaxDistance = 75
							bb.Parent = cRoot

							-- Clean 2-line floating text (Rarity + Hatch Status, NO long crate name)
							local topLbl = Instance.new("TextLabel")
							topLbl.Size = UDim2.new(1, -4, 0.48, 0)
							topLbl.Position = UDim2.fromOffset(2, 2)
							topLbl.BackgroundTransparency = 1
							local mergePrefix = if crate.originSource == "Merge" then "MERGED " else ""
							topLbl.Text = mergePrefix .. tostring(crate.rarity)
							topLbl.TextColor3 = if crate.originSource == "Merge" then Color3.fromRGB(118, 240, 255) else rarityCol
							topLbl.Font = Enum.Font.FredokaOne
							topLbl.TextScaled = true
							topLbl.Parent = bb
							local topSt = Instance.new("UIStroke")
							topSt.Thickness = 2.5
							topSt.Color = Color3.fromRGB(10, 12, 16)
							topSt.Parent = topLbl
							RarityEffects.ApplyTextEffect(topLbl, crate.rarity)

							local srvNow = math.floor(Workspace:GetServerTimeNow())
							local rem = math.max(0, (crate.unlockAt or 0) - srvNow)
							local hDur = math.max(1, tonumber(crate.hatchDuration) or GameConfig.ComputeHatchSeconds(crate.rarity, crate.biomeId))
							local initProg = math.clamp(1 - (rem / hDur), 0, 1)
							local initRelScale = 0.72 + initProg * 0.34
							pcall(function()
								crateModel:ScaleTo(initRelScale)
							end)
							-- Weld crate children to anchored cRoot so 20 Hz wobble/bounce moves 1 rigid root via BulkMoveTo instead of 150+ anchored parts!
							for _, d in ipairs(crateModel:GetDescendants()) do
								if d:IsA("BasePart") and d ~= cRoot then
									d.Massless = true
									local wc = Instance.new("WeldConstraint")
									wc.Part0 = cRoot
									wc.Part1 = d
									wc.Parent = cRoot
									d.Anchored = false
								end
							end
							local initRootRel = crateModel:GetPivot():ToObjectSpace(cRoot.CFrame)
							local instantNow = isClientInstantUnbox(isOwn)
							local statLbl = Instance.new("TextLabel")
							statLbl.Size = UDim2.new(1, -4, 0.48, 0)
							statLbl.Position = UDim2.new(0, 2, 0.50, 0)
							statLbl.BackgroundTransparency = 1
							statLbl.Font = Enum.Font.FredokaOne
							statLbl.TextScaled = true
							statLbl.Parent = bb
							local statSt = Instance.new("UIStroke")
							statSt.Thickness = 2.5
							statSt.Color = Color3.fromRGB(10, 12, 16)
							statSt.Parent = statLbl
							applyCrateStatusLabel(statLbl, isOwn, rem, instantNow, nil)

							local hatchPrompt: ProximityPrompt? = nil
							if isOwn then
								local cd = Instance.new("ClickDetector")
								cd.MaxActivationDistance = 24
								cd.Parent = cRoot
								cd.MouseClick:Connect(function()
									Remotes.Get("OpenPendingCrate"):FireServer(crate.uid)
								end)

								local p = Instance.new("ProximityPrompt")
								p.Name = "HatchPenCratePrompt"
								p.ActionText = if rem > 0 and not instantNow then FormatUtil.Time(rem) else "Open Crate"
								p.ObjectText = crate.rarity .. " Crate"
								p.HoldDuration = 0
								p.MaxActivationDistance = 12
								p.RequiresLineOfSight = false
								p.Parent = cRoot
								p.Triggered:Connect(function()
									Remotes.Get("OpenPendingCrate"):FireServer(crate.uid)
								end)
								hatchPrompt = p
							end

							crateModel.Parent = entitiesRoot
							local newCr: PlacedCrateVisual = {
								uid = crate.uid,
								plotIndex = plotData.plotIndex,
								isOwn = isOwn,
								model = crateModel,
								root = cRoot,
								rootRelToPivot = initRootRel,
								baseCF = baseCF,
								localX = localPos.X,
								localZ = localPos.Z,
								sizeScale = sc,
								hatchDuration = hDur,
								lastRelScale = initRelScale,
								originSource = crate.originSource,
								unlockAt = crate.unlockAt or srvNow,
								rarity = crate.rarity,
								statusLabel = statLbl,
								prompt = hatchPrompt,
								phase = slotIdx * 0.7,
								atRest = false,
							}
							activeCratesByUid[crate.uid] = newCr
							table.insert(activePlacedCrates, newCr)
						end
					end
				end
			end
		end
	end

	-- Remove only animals or crates that are no longer active
	for i = #activeEntities, 1, -1 do
		local ent = activeEntities[i]
		if not wantedAnimalUids[ent.uid] then
			if ent.model then
				ent.model:Destroy()
			end
			activeEntitiesByUid[ent.uid] = nil
			table.remove(activeEntities, i)
		end
	end
	for i = #activePlacedCrates, 1, -1 do
		local cr = activePlacedCrates[i]
		if not wantedCrateUids[cr.uid] then
			if cr.model then
				cr.model:Destroy()
			end
			activeCratesByUid[cr.uid] = nil
			table.remove(activePlacedCrates, i)
		end
	end
	for i = #rainbowParts, 1, -1 do
		if not rainbowParts[i].Parent then
			table.remove(rainbowParts, i)
		end
	end
end

-- ============================================================================
-- PLOT PRIVACY VISIBILITY (#2 Hide Other Treadmills Unless Active, #3 Hide Other Upgrade Boards)
-- ============================================================================
local function setInstSubtreeVisible(inst: Instance?, visible: boolean, allowPrompt: boolean)
	if not inst then return end
	if inst:IsA("BasePart") then
		if inst:GetAttribute("_OrigTrans") == nil then
			inst:SetAttribute("_OrigTrans", inst.Transparency)
		end
		inst.Transparency = if visible then (tonumber(inst:GetAttribute("_OrigTrans")) or 0) else 1
	end
	for _, d in ipairs(inst:GetDescendants()) do
		if d:IsA("BasePart") then
			if d:GetAttribute("_OrigTrans") == nil then
				d:SetAttribute("_OrigTrans", d.Transparency)
			end
			d.Transparency = if visible then (tonumber(d:GetAttribute("_OrigTrans")) or 0) else 1
		elseif d:IsA("SurfaceGui") or d:IsA("BillboardGui") then
			d.Enabled = visible
		elseif d:IsA("ProximityPrompt") then
			d.Enabled = allowPrompt
		elseif d:IsA("ClickDetector") then
			d.MaxActivationDistance = if allowPrompt then 24 else 0
		elseif d:IsA("PointLight") or d:IsA("ParticleEmitter") then
			local activeFlag = d:GetAttribute("_ActiveEnabled")
			if activeFlag ~= nil then
				d.Enabled = visible and (activeFlag == true)
			else
				d.Enabled = visible
			end
		end
	end
end

local function updatePlotPrivacyVisuals()
	local gw = Workspace:FindFirstChild("GameWorld")
	local hub = if gw then gw:FindFirstChild("SanctuaryHub") else nil
	local plotsFolder = if hub then hub:FindFirstChild("Plots") else nil
	if not plotsFolder then return end

	for _, plotModel in ipairs(plotsFolder:GetChildren()) do
		if plotModel:IsA("Model") then
			local ownerId = tonumber(plotModel:GetAttribute("OwnerUserId")) or 0
			local isMine = (ownerId == localPlayer.UserId)
			local ownerPlr = if ownerId > 0 then Players:GetPlayerByUserId(ownerId) else nil
			local ownerOnTread = (ownerPlr ~= nil and ownerPlr:GetAttribute("OnTreadmill") == true)

			-- #2 Treadmill invisible on other plots unless owner is actively using it!
			local treadVis = plotModel:FindFirstChild("TreadmillVisual")
			setInstSubtreeVisible(treadVis, isMine or ownerOnTread, false)

			-- Show "+X/Step (xMult)" static Treadmill badge cleanly with custom blue sneaker icon for plot owner only
			local treadAnchor = plotModel:FindFirstChild("TreadmillStandAnchor")
			local stepBadge = if treadAnchor then treadAnchor:FindFirstChild("TreadmillStepBadge") else nil
			if stepBadge and stepBadge:IsA("BillboardGui") then
				stepBadge.Enabled = isMine
				stepBadge.Size = UDim2.fromOffset(268, 40)
				if isMine then
					-- Auto-upgrade legacy emoji-only TreadmillStepBadge in-place to custom Speed icon row
					local stepRow = stepBadge:FindFirstChild("StepRow")
					if not stepRow then
						for _, ch in ipairs(stepBadge:GetChildren()) do
							ch:Destroy()
						end
						local row = Instance.new("Frame")
						row.Name = "StepRow"
						row.Size = UDim2.fromScale(1, 1)
						row.BackgroundTransparency = 1
						row.Parent = stepBadge

						local lay = Instance.new("UIListLayout")
						lay.FillDirection = Enum.FillDirection.Horizontal
						lay.HorizontalAlignment = Enum.HorizontalAlignment.Center
						lay.VerticalAlignment = Enum.VerticalAlignment.Center
						lay.Padding = UDim.new(0, 5)
						lay.SortOrder = Enum.SortOrder.LayoutOrder
						lay.Parent = row

						local speedIcon = Instance.new("ImageLabel")
						speedIcon.Name = "SpeedIcon"
						speedIcon.LayoutOrder = 1
						speedIcon.Size = UDim2.fromOffset(30, 30)
						speedIcon.BackgroundTransparency = 1
						speedIcon.Image = RewardConfig.ICONS.Speed
						speedIcon.ScaleType = Enum.ScaleType.Fit
						speedIcon.Parent = row

						local valLblNew = Instance.new("TextLabel")
						valLblNew.Name = "ValueLabel"
						valLblNew.LayoutOrder = 2
						valLblNew.AutomaticSize = Enum.AutomaticSize.X
						valLblNew.Size = UDim2.fromOffset(0, 36)
						valLblNew.BackgroundTransparency = 1
						valLblNew.TextColor3 = Color3.fromRGB(96, 224, 255)
						valLblNew.Font = Enum.Font.FredokaOne
						valLblNew.TextScaled = false
						valLblNew.TextSize = 24
						valLblNew.Parent = row
						local stNew = Instance.new("UIStroke")
						stNew.Thickness = 2.6
						stNew.Color = Color3.fromRGB(10, 14, 20)
						stNew.Parent = valLblNew
						stepRow = row
					end
					local valLbl = stepRow:FindFirstChild("ValueLabel")
					if valLbl and valLbl:IsA("TextLabel") then
						local stepVal = tonumber(localPlayer:GetAttribute("StepGainPerPulse")) or 1
						local stepMult = tonumber(localPlayer:GetAttribute("StepSpeedMultiplier")) or 1
						local multTag = if stepMult > 1.005 then string.format(" (x%s)", FormatUtil.Multiplier(stepMult)) else ""
						valLbl.Text = "+" .. FormatUtil.Number(stepVal) .. "/Step" .. multTag
					end
				end
			end

			-- #3 Pen & Treadmill Upgrade Boards + Other Players' Cash Collector Pads hidden & non-interactive!
			for _, boardName in ipairs({
				"PenUpgradeBoard", "PenUpgradeBoard_Post", "PenUpgradeBoard_WoodBase",
				"TreadmillUpgradeBoard", "TreadmillUpgradeBoard_Post", "TreadmillUpgradeBoard_WoodBase",
				"CashCollectorPad", "CashCollectorPad_Visual", "CashCollectorPad_Plinth", "CashCollectorPad_NeonRim", "CashCollectorPad_Halo",
				"CashCollectorPad_Corner_1", "CashCollectorPad_Corner_2", "CashCollectorPad_Corner_3", "CashCollectorPad_Corner_4",
				"CashCollectorPad_CornerGlow_1", "CashCollectorPad_CornerGlow_2", "CashCollectorPad_CornerGlow_3", "CashCollectorPad_CornerGlow_4",
				"VoxelCashPile",
			}) do
				setInstSubtreeVisible(plotModel:FindFirstChild(boardName), isMine, isMine)
			end

			-- #5 Floating Owner Headshot + @username above Cage (stud-scaled, raised clear of fences & pets, streaming-safe)
			local paddock = plotModel:FindFirstChild("OpenPaddockFloor")
			if paddock and paddock:IsA("BasePart") then
				local badgeAnchor = plotModel:FindFirstChild("OwnerCageBadgeAnchor")
				local anchorPos = paddock.Position + Vector3.new(0, 16.0, 0)
				if badgeAnchor and badgeAnchor:IsA("BasePart") then
					badgeAnchor.CFrame = CFrame.new(anchorPos)
					local oldBb = badgeAnchor:FindFirstChild("OwnerBadgeGui")
					if oldBb and oldBb:GetAttribute("BadgeVersion") ~= 2 then
						oldBb:Destroy()
					end
				elseif badgeAnchor then
					badgeAnchor:Destroy()
					badgeAnchor = nil
				end

				if not badgeAnchor then
					local p = Instance.new("Part")
					p.Name = "OwnerCageBadgeAnchor"
					p.Size = Vector3.new(1, 1, 1)
					p.Anchored = true
					p.CanCollide = false
					p.CanQuery = false
					p.CanTouch = false
					p.CastShadow = false
					p.Transparency = 1
					p.CFrame = CFrame.new(anchorPos)
					p.Parent = plotModel
					badgeAnchor = p
				end

				local bb = badgeAnchor:FindFirstChild("OwnerBadgeGui") :: BillboardGui?
				if not bb then
					local newBb = Instance.new("BillboardGui")
					newBb.Name = "OwnerBadgeGui"
					newBb.Size = UDim2.fromScale(6.6, 4.4)
					newBb.AlwaysOnTop = false
					newBb.Active = false
					newBb.MaxDistance = 155
					newBb.LightInfluence = 0
					newBb:SetAttribute("BadgeVersion", 2)
					newBb.Parent = badgeAnchor

					local avatarFrame = Instance.new("Frame")
					avatarFrame.Name = "AvatarFrame"
					avatarFrame.Size = UDim2.fromScale(0.40, 0.54)
					avatarFrame.AnchorPoint = Vector2.new(0.5, 0)
					avatarFrame.Position = UDim2.fromScale(0.5, 0.02)
					avatarFrame.BackgroundColor3 = Color3.fromRGB(20, 24, 34)
					avatarFrame.BackgroundTransparency = 0.12
					avatarFrame.ZIndex = 2
					avatarFrame.Parent = newBb

					local avAspect = Instance.new("UIAspectRatioConstraint")
					avAspect.AspectRatio = 1
					avAspect.Parent = avatarFrame

					local avCorner = Instance.new("UICorner")
					avCorner.CornerRadius = UDim.new(1, 0)
					avCorner.Parent = avatarFrame

					local avStroke = Instance.new("UIStroke")
					avStroke.Thickness = 2.0
					avStroke.Color = Color3.fromRGB(255, 255, 255)
					avStroke.Parent = avatarFrame

					local avatarImg = Instance.new("ImageLabel")
					avatarImg.Name = "AvatarHeadshot"
					avatarImg.Size = UDim2.fromScale(0.92, 0.92)
					avatarImg.AnchorPoint = Vector2.new(0.5, 0.5)
					avatarImg.Position = UDim2.fromScale(0.5, 0.5)
					avatarImg.BackgroundTransparency = 1
					avatarImg.ZIndex = 3
					avatarImg.Parent = avatarFrame
					local imgCorner = Instance.new("UICorner")
					imgCorner.CornerRadius = UDim.new(1, 0)
					imgCorner.Parent = avatarImg

					local namePill = Instance.new("Frame")
					namePill.Name = "NamePill"
					namePill.Size = UDim2.fromScale(0.96, 0.34)
					namePill.AnchorPoint = Vector2.new(0.5, 0)
					namePill.Position = UDim2.fromScale(0.5, 0.62)
					namePill.BackgroundColor3 = Color3.fromRGB(16, 20, 30)
					namePill.BackgroundTransparency = 0.18
					namePill.ZIndex = 4
					namePill.Parent = newBb
					local pillCorner = Instance.new("UICorner")
					pillCorner.CornerRadius = UDim.new(0.4, 0)
					pillCorner.Parent = namePill
					local pillStroke = Instance.new("UIStroke")
					pillStroke.Thickness = 1.6
					pillStroke.Color = Color3.fromRGB(145, 205, 255)
					pillStroke.Transparency = 0.35
					pillStroke.Parent = namePill

					local nameLbl = Instance.new("TextLabel")
					nameLbl.Name = "UsernameLabel"
					nameLbl.Size = UDim2.new(1, -10, 1, -2)
					nameLbl.Position = UDim2.fromOffset(5, 1)
					nameLbl.BackgroundTransparency = 1
					nameLbl.TextColor3 = Color3.new(1, 1, 1)
					nameLbl.Font = Enum.Font.FredokaOne
					nameLbl.TextScaled = true
					nameLbl.TextTruncate = Enum.TextTruncate.AtEnd
					nameLbl.ZIndex = 5
					nameLbl.Parent = namePill
					local st = Instance.new("UIStroke")
					st.Thickness = 2.0
					st.Color = Color3.fromRGB(8, 10, 14)
					st.Parent = nameLbl

					bb = newBb
				end

				if bb then
					if ownerId > 0 then
						local pIdxStr = tostring(plotModel:GetAttribute("PlotIndex") or "")
						local pSync = currentPlotsPayload and currentPlotsPayload[pIdxStr]
						local uname = ""
						if ownerPlr then
							uname = ownerPlr.Name
						end
						if uname == "" then
							uname = tostring(plotModel:GetAttribute("OwnerUsername") or "")
						end
						if uname == "" and pSync and type(pSync.ownerUsername) == "string" and pSync.ownerUsername ~= "" then
							uname = pSync.ownerUsername
						elseif uname == "" and pSync and type(pSync.ownerName) == "string" and pSync.ownerName ~= "" then
							uname = pSync.ownerName
						end
						if uname == "" then
							uname = "Player_" .. tostring(ownerId)
						end

						if bb:GetAttribute("LastOwnerId") ~= ownerId then
							bb:SetAttribute("LastOwnerId", ownerId)
							local avatarFrame = bb:FindFirstChild("AvatarFrame")
							local avatarImg = (if avatarFrame then avatarFrame:FindFirstChild("AvatarHeadshot") else bb:FindFirstChild("AvatarHeadshot")) :: ImageLabel?
							if avatarImg then
								avatarImg.Image = string.format("rbxthumb://type=AvatarHeadShot&id=%d&w=150&h=150", ownerId)
							end
						end
						if bb:GetAttribute("LastUsername") ~= uname then
							bb:SetAttribute("LastUsername", uname)
							local namePill = bb:FindFirstChild("NamePill")
							local nameLbl = (if namePill then namePill:FindFirstChild("UsernameLabel") else bb:FindFirstChild("UsernameLabel")) :: TextLabel?
							if nameLbl then
								nameLbl.Text = "@" .. uname
							end
						end
						bb.Enabled = true
					else
						bb.Enabled = false
					end
				end
			end
		end
	end
end

local playerPrivacyConns: { [Player]: { RBXScriptConnection } } = {}
local function bindPlayerPrivacySignals(p: Player)
	local existing = playerPrivacyConns[p]
	if existing then
		for _, c in ipairs(existing) do
			c:Disconnect()
		end
	end
	local conns: { RBXScriptConnection } = {}
	table.insert(conns, p:GetAttributeChangedSignal("OnTreadmill"):Connect(updatePlotPrivacyVisuals))
	table.insert(conns, p.CharacterAdded:Connect(function()
		task.defer(updatePlotPrivacyVisuals)
	end))
	if p == localPlayer then
		table.insert(conns, p:GetAttributeChangedSignal("StepGainPerPulse"):Connect(updatePlotPrivacyVisuals))
		table.insert(conns, p:GetAttributeChangedSignal("StepSpeedMultiplier"):Connect(updatePlotPrivacyVisuals))
	end
	playerPrivacyConns[p] = conns
	task.defer(updatePlotPrivacyVisuals)
end
for _, p in ipairs(Players:GetPlayers()) do
	bindPlayerPrivacySignals(p)
end
Players.PlayerAdded:Connect(bindPlayerPrivacySignals)
Players.PlayerRemoving:Connect(function(p)
	local conns = playerPrivacyConns[p]
	if conns then
		for _, c in ipairs(conns) do
			c:Disconnect()
		end
		playerPrivacyConns[p] = nil
	end
	local removedOwner = false
	for _, plotData in pairs(currentPlotsPayload) do
		if type(plotData) == "table" and plotData.ownerUserId == p.UserId then
			plotData.ownerUserId = 0
			plotData.ownerName = "Vacant"
			plotData.ownerUsername = ""
			plotData.roamingAnimals = {}
			plotData.pendingCrates = {}
			removedOwner = true
		end
	end
	if removedOwner then
		rebuildEntities(false)
	end
	task.defer(updatePlotPrivacyVisuals)
end)

local rebuildScheduled = false
local function scheduleRebuildEntities()
	if rebuildScheduled then
		return
	end
	rebuildScheduled = true
	task.defer(function()
		rebuildScheduled = false
		if next(currentPlotsPayload) ~= nil then
			rebuildEntities(false)
		end
	end)
end

local boundPlotModels: { [Instance]: boolean } = setmetatable({}, { __mode = "k" }) :: any
local function bindPlotModel(plotModel: Instance)
	if boundPlotModels[plotModel] or not plotModel:IsA("Model") then
		return
	end
	boundPlotModels[plotModel] = true
	plotModel:GetAttributeChangedSignal("OwnerUserId"):Connect(function()
		local newOwner = tonumber(plotModel:GetAttribute("OwnerUserId")) or 0
		if newOwner == 0 then
			local idxStr = string.match(plotModel.Name, "^Plot_(%d+)$")
			local entry = if idxStr then currentPlotsPayload[idxStr] else nil
			if type(entry) == "table" and entry.ownerUserId ~= 0 then
				entry.ownerUserId = 0
				entry.ownerName = "Vacant"
				entry.ownerUsername = ""
				entry.roamingAnimals = {}
				entry.pendingCrates = {}
			end
		end
		scheduleRebuildEntities()
		updatePlotPrivacyVisuals()
	end)
	plotModel:GetAttributeChangedSignal("OwnerUsername"):Connect(updatePlotPrivacyVisuals)
	plotModel:GetAttributeChangedSignal("AppliedTreadTier"):Connect(function()
		task.defer(updatePlotPrivacyVisuals)
	end)
	plotModel.ChildAdded:Connect(function(ch)
		if ch.Name == "OpenPaddockFloor" then
			-- StreamingEnabled: re-spawn roaming pets & crates the instant OpenPaddockFloor streams in!
			scheduleRebuildEntities()
			task.defer(updatePlotPrivacyVisuals)
		elseif ch.Name == "TreadmillVisual" or string.find(ch.Name, "UpgradeBoard") or string.find(ch.Name, "CashCollectorPad") then
			task.defer(updatePlotPrivacyVisuals)
		end
	end)
	if plotModel:FindFirstChild("OpenPaddockFloor") then
		scheduleRebuildEntities()
	end
	task.defer(updatePlotPrivacyVisuals)
end

task.spawn(function()
	local gw = Workspace:WaitForChild("GameWorld", 12)
	local hub = if gw then gw:WaitForChild("SanctuaryHub", 12) else nil
	local plotsFolder = if hub then hub:WaitForChild("Plots", 12) else nil
	if plotsFolder then
		for _, plotModel in ipairs(plotsFolder:GetChildren()) do
			bindPlotModel(plotModel)
		end
		plotsFolder.ChildAdded:Connect(bindPlotModel)
		updatePlotPrivacyVisuals()
		scheduleRebuildEntities()
	end
end)

-- ============================================================================
-- TIERED CINEMATIC HATCH REVEAL (#4, #6, #7 + Biome/Rarity VFX)
-- ============================================================================
local sessionHatchesCompleted = 0
local promptedFavoriteThisSession = false

local function maybePromptFavoriteGame(rarity: string)
	if promptedFavoriteThisSession or game.PlaceId <= 0 then
		return
	end
	sessionHatchesCompleted += 1
	local tier = GameConfig.GetRarityTier(rarity)
	-- Trigger naturally at a peak dopamine moment (first Rare+ hatch or 2nd hatch in session), at most once per session
	if tier < 3 and sessionHatchesCompleted < 2 then
		return
	end
	promptedFavoriteThisSession = true
	task.delay(1.4, function()
		local okFav, alreadyFav = pcall(function()
			return AvatarEditorService:GetFavorite(game.PlaceId, Enum.AvatarItemType.Asset)
		end)
		if okFav and alreadyFav == true then
			-- Already favorited: gently offer Roblox Experience Notifications if eligible
			local okCan, canOptIn = pcall(function()
				return ExperienceNotificationService:CanPromptOptInAsync()
			end)
			if okCan and canOptIn == true then
				pcall(function()
					ExperienceNotificationService:PromptOptIn()
				end)
			end
			return
		end
		pcall(function()
			AvatarEditorService:PromptSetFavorite(game.PlaceId, Enum.AvatarItemType.Asset, true)
		end)
	end)
end

Remotes.Get("CrateHatchReveal").OnClientEvent:Connect(function(data)
	if type(data) ~= "table" then return end
	local gw = Workspace:FindFirstChild("GameWorld")
	local hub = if gw then gw:FindFirstChild("SanctuaryHub") else nil
	local plotsFolder = if hub then hub:FindFirstChild("Plots") else nil
	local plotModel = if plotsFolder then plotsFolder:FindFirstChild("Plot_" .. tostring(data.plotIndex or 1)) else nil
	local paddock = if plotModel then plotModel:FindFirstChild("OpenPaddockFloor") else nil
	if not paddock or not paddock:IsA("BasePart") then return end

	if type(data.animalUid) == "string" then
		delayedAnimalUids[data.animalUid] = true
	end

	local sc = tonumber(data.sizeScale) or GameConfig.ComputeCrateScale(tostring(data.rarity or "Common"))
	local slotIdx = tonumber(data.placedSlot) or 1
	local localPos = computePenCrateSlotLocalPos(slotIdx, data.localX, data.localZ, paddock.Size.Y * 0.5, math.max(9.5, paddock.Size.Z * 0.5 - 2.5))
	local baseCF = paddock.CFrame * CFrame.new(localPos)

	local openerUid = tonumber(data.openerUserId)
	local openerPlayer = if openerUid then Players:GetPlayerByUserId(openerUid) else localPlayer
	local isLocalOpener = (openerUid == nil or openerUid == localPlayer.UserId)

	CinematicVFX.PlayCrateHatchSequence({
		baseCF = baseCF,
		rarity = tostring(data.rarity or "Common"),
		biomeId = tostring(data.biomeId or "PineWoods"),
		sizeScale = sc,
		speciesId = tostring(data.speciesId or "RustyFox"),
		mutation = tostring(data.mutation or "None"),
		sizeRatio = tonumber(data.sizeRatio) or 1.0,
		weightKg = tonumber(data.weightKg) or 5.0,
		oddsDenom = tonumber(data.oddsDenom),
		openerPlayer = openerPlayer,
		isLocalOpener = isLocalOpener,
		lowVFX = (currentSettings.lowVFX == true),
		hatchCutsceneEnabled = ((currentSettings :: any).hatchCutsceneEnabled ~= false),
		playerGui = localPlayer:FindFirstChildOfClass("PlayerGui"),
		onComplete = function()
			if type(data.animalUid) == "string" then
				delayedAnimalUids[data.animalUid] = nil
				rebuildEntities(false)
			end
			if isLocalOpener then
				maybePromptFavoriteGame(tostring(data.rarity or "Common"))
			end
		end,
	})
end)

-- ============================================================================
-- INTERACTIVE PEN PLACEMENT GHOST + SPACE VALIDATOR FOR CRATES & PETS (#8)
-- ============================================================================
local placementGhost: Part? = nil
local placementRayParams = RaycastParams.new()
placementRayParams.FilterType = Enum.RaycastFilterType.Include

local function destroyPlacementGhost()
	if placementGhost then
		placementGhost:Destroy()
		placementGhost = nil
	end
end

local function evaluatePenPlacement(): (boolean, number, number, Vector3?, BasePart?)
	local hType = tostring(localPlayer:GetAttribute("HeldItemType") or "")
	if hType ~= "Crate" and hType ~= "Pet" then
		return false, 0, 0, nil, nil
	end
	local gw = Workspace:FindFirstChild("GameWorld")
	local hub = if gw then gw:FindFirstChild("SanctuaryHub") else nil
	local plotsFolder = if hub then hub:FindFirstChild("Plots") else nil
	if not plotsFolder then return false, 0, 0, nil, nil end

	local myPaddock: BasePart? = nil
	local myPlotIdx = 0
	for _, pm in ipairs(plotsFolder:GetChildren()) do
		if pm:IsA("Model") and pm:GetAttribute("OwnerUserId") == localPlayer.UserId then
			local pd = pm:FindFirstChild("OpenPaddockFloor")
			if pd and pd:IsA("BasePart") then
				myPaddock = pd
				myPlotIdx = tonumber(pm:GetAttribute("PlotIndex")) or 0
				break
			end
		end
	end
	if not myPaddock then
		return false, 0, 0, nil, nil
	end

	-- Must be inside or right beside your own Pen to place a Crate or Pet (prevents placing from the road)
	local char = localPlayer.Character
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
	if not hrp or not hrp:IsA("BasePart") then
		return false, 0, 0, nil, myPaddock
	end
	local pRel = myPaddock.CFrame:PointToObjectSpace(hrp.Position)
	if math.abs(pRel.X) > (myPaddock.Size.X * 0.5 + 6.0)
		or math.abs(pRel.Z) > (myPaddock.Size.Z * 0.5 + 6.0)
		or math.abs(pRel.Y) > 14.0
	then
		return false, 0, 0, nil, myPaddock
	end

	local cam = Workspace.CurrentCamera
	if not cam then return false, 0, 0, nil, nil end
	local mousePos = UserInputService:GetMouseLocation()
	local unitRay = cam:ViewportPointToRay(mousePos.X, mousePos.Y)
	placementRayParams.FilterDescendantsInstances = { myPaddock }
	local res = Workspace:Raycast(unitRay.Origin, unitRay.Direction * 120, placementRayParams)
	if not res or res.Instance ~= myPaddock then
		return false, 0, 0, nil, myPaddock
	end
	if (hrp.Position - res.Position).Magnitude > 30.0 then
		return false, 0, 0, nil, myPaddock
	end

	local rel = myPaddock.CFrame:PointToObjectSpace(res.Position)
	local halfX = math.max(14.0, myPaddock.Size.X * 0.5 - 2.5)
	local halfZ = math.max(14.0, myPaddock.Size.Z * 0.5 - 2.5)
	local lx = math.clamp(rel.X, -halfX, halfX)
	local lz = math.clamp(rel.Z, -halfZ, halfZ)
	local valid = true

	if hType == "Crate" then
		local newScale = tonumber(localPlayer:GetAttribute("HeldItemScale")) or 1.0
		local cnt = 0
		for _, cr in ipairs(activePlacedCrates) do
			if cr.plotIndex == myPlotIdx then
				cnt += 1
				local reqDist = 2.8 + (newScale + cr.sizeScale) * 2.1
				local dx = lx - cr.localX
				local dz = lz - cr.localZ
				if math.sqrt(dx * dx + dz * dz) < reqDist then
					valid = false
					break
				end
			end
		end
		if cnt >= GameConfig.PEN.MAX_PLACED_CRATES then
			valid = false
		end
	end

	local snapWorld = (myPaddock.CFrame * CFrame.new(lx, myPaddock.Size.Y * 0.5 + 0.1, lz)).Position
	return valid, lx, lz, snapWorld, myPaddock
end

UserInputService.InputBegan:Connect(function(inp, gp)
	if gp then return end
	if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
		local hType = tostring(localPlayer:GetAttribute("HeldItemType") or "")
		if hType ~= "Crate" and hType ~= "Pet" then return end
		local heldId = tostring(localPlayer:GetAttribute("HeldItemId") or "")
		if heldId == "" then return end
		local valid, lx, lz, snapPos = evaluatePenPlacement()
		if not snapPos then return end
		if hType == "Crate" then
			if not valid then
				localPlayer:SetAttribute("ClientToastSeq", (tonumber(localPlayer:GetAttribute("ClientToastSeq")) or 0) + 1)
				localPlayer:SetAttribute("ClientToastText", "Need more space between crates in your Pen!")
				return
			end
			Remotes.Get("PlaceCrateInPen"):FireServer(heldId, lx, lz)
			localPlayer:SetAttribute("ClearHeldSlotRequest", not (localPlayer:GetAttribute("ClearHeldSlotRequest") == true))
		elseif hType == "Pet" then
			Remotes.Get("PlacePetInPen"):FireServer(heldId, lx, lz)
			localPlayer:SetAttribute("ClearHeldSlotRequest", not (localPlayer:GetAttribute("ClearHeldSlotRequest") == true))
		end
	end
end)

local receivedPlotsSync = false
Remotes.Get("AllPlotsSync").OnClientEvent:Connect(function(payload)
	receivedPlotsSync = true
	syncSettingsFromPlayerAttributes()
	currentPlotsPayload = payload or {}
	rebuildEntities(false)
	updatePlotPrivacyVisuals()
end)

-- Pull initial AllPlotsSync once listener is active so pen pets & crates appear immediately without manual re-equip
task.spawn(function()
	local reqRemote = Remotes.Get("RequestInitialSync")
	reqRemote:FireServer()
	for _, delaySec in ipairs({ 1.5, 3.5 }) do
		task.wait(delaySec)
		if receivedPlotsSync then
			break
		end
		reqRemote:FireServer()
	end
end)

Remotes.Get("PlayWorldVFX").OnClientEvent:Connect(function(vfxType, data)
	if vfxType ~= "CashPileSuction" or type(data) ~= "table" then
		return
	end
	local char = localPlayer.Character
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
	if not hrp or not hrp:IsA("BasePart") then return end

	local gw = Workspace:FindFirstChild("GameWorld")
	local hub = if gw then gw:FindFirstChild("SanctuaryHub") else nil
	local plotsFolder = if hub then hub:FindFirstChild("Plots") else nil
	local plotModel = if plotsFolder then plotsFolder:FindFirstChild("Plot_" .. tostring(data.plotIndex or 1)) else nil
	local cashPad = if plotModel then plotModel:FindFirstChild("CashCollectorPad") else nil
	local cashVis = if plotModel then plotModel:FindFirstChild("CashCollectorPad_Visual") else nil
	local sparkleAnchor = if cashVis then cashVis:FindFirstChild("ChestSparkleAnchor") else nil
	local originCF = if sparkleAnchor and sparkleAnchor:IsA("BasePart")
		then sparkleAnchor.CFrame
		elseif cashPad and cashPad:IsA("BasePart") then cashPad.CFrame
		else hrp.CFrame

	if sparkleAnchor and not currentSettings.lowVFX then
		local sparkles = sparkleAnchor:FindFirstChild("CoinSparkles")
		if sparkles and sparkles:IsA("ParticleEmitter") then
			sparkles:Emit(10)
		end
	end

	local count = math.clamp(tonumber(data.bundleCount) or 8, 5, 18)
	local vfxFolder = Workspace:FindFirstChild("ClientWorldVFX") or Workspace
	for i = 1, count do
		local isBright = (i % 2 == 1)
		local p = Instance.new("Part")
		p.Name = "SuctionCoin_" .. i
		p.Shape = Enum.PartType.Cylinder
		p.Size = Vector3.new(0.22, 0.72, 0.72)
		p.Color = if isBright then Color3.fromRGB(255, 222, 68) else Color3.fromRGB(244, 178, 34)
		p.Material = if isBright then Enum.Material.Neon else Enum.Material.SmoothPlastic
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		local startPos = (originCF * CFrame.new((math.random() - 0.5) * 1.4, 0.1 + math.floor((i - 1) / 5) * 0.25, (math.random() - 0.5) * 1.0)).Position
		p.CFrame = CFrame.new(startPos) * CFrame.Angles(0, math.random() * math.pi, math.rad(90))
		p.Parent = vfxFolder

		local dur = 0.28 + i * 0.015
		task.spawn(function()
			local t0 = os.clock()
			while os.clock() - t0 < dur and p.Parent do
				local a = math.clamp((os.clock() - t0) / dur, 0, 1)
				local easeA = a * a
				local destPos = if hrp.Parent then hrp.Position else originCF.Position
				local arc = Vector3.new(0, math.sin(a * math.pi) * 2.8, 0)
				local cur = startPos:Lerp(destPos, easeA) + arc
				p.CFrame = CFrame.new(cur) * CFrame.Angles(a * 6.0, a * 8.0, math.rad(90))
				p.Size = Vector3.new(0.22, 0.72, 0.72) * (1.0 - easeA * 0.48)
				RunService.RenderStepped:Wait()
			end
			if p.Parent then
				p:Destroy()
			end
		end)
	end
end)

-- Instant local toggle (settings UI sets these attrs) so pets & cutscenes update without waiting for server sync.
local CUTSCENE_VIEW_KEY = "hatchCutsceneEnabled"
local function overrideAttr(key: string): string
	return "LocalOverride_" .. key
end
local function overrideAtAttr(key: string): string
	return "LocalOverrideAt_" .. key
end
local function serverSettingAttr(key: string): string
	return "Setting_" .. key
end

for _, key in ipairs(PET_VIEW_KEYS) do
	localPlayer:GetAttributeChangedSignal(serverSettingAttr(key)):Connect(function()
		local srvVal = localPlayer:GetAttribute(serverSettingAttr(key))
		local ov = localPlayer:GetAttribute(overrideAttr(key))
		local nowClk = os.clock()
		local ovActive = false
		if type(ov) == "boolean" then
			local ovAt = tonumber(localPlayer:GetAttribute(overrideAtAttr(key))) or 0
			ovActive = (ovAt == 0 or (nowClk - ovAt) < 2.5)
		end
		if type(srvVal) == "boolean" and not ovActive and (currentSettings :: any)[key] ~= srvVal then
			currentSettings = table.clone(currentSettings)
			;(currentSettings :: any)[key] = srvVal
			rebuildEntities(true)
		end
	end)
end

Remotes.Get("ProfileSync").OnClientEvent:Connect(function(profile)
	if type(profile) == "table" and type(profile.settings) == "table" then
		local merged = table.clone(profile.settings)
		local nowClk = os.clock()
		for _, key in ipairs(PET_VIEW_KEYS) do
			local ov = localPlayer:GetAttribute(overrideAttr(key))
			if type(ov) == "boolean" then
				local srvKeyVal = if key == "showPetNames" or key == "petOutline" then (merged[key] ~= false) else (merged[key] == true)
				if srvKeyVal == ov then
					localPlayer:SetAttribute(overrideAttr(key), nil) -- server caught up
					localPlayer:SetAttribute(overrideAtAttr(key), nil)
				else
					local ovAt = tonumber(localPlayer:GetAttribute(overrideAtAttr(key))) or 0
					if ovAt == 0 or (nowClk - ovAt) < 2.5 then
						merged[key] = ov -- stale sync in flight, keep what the player just chose
					else
						localPlayer:SetAttribute(overrideAttr(key), nil)
						localPlayer:SetAttribute(overrideAtAttr(key), nil)
					end
				end
			end
		end
		local cutOv = localPlayer:GetAttribute(overrideAttr(CUTSCENE_VIEW_KEY))
		if type(cutOv) == "boolean" then
			if ((merged :: any)[CUTSCENE_VIEW_KEY] ~= false) == cutOv then
				localPlayer:SetAttribute(overrideAttr(CUTSCENE_VIEW_KEY), nil)
				localPlayer:SetAttribute(overrideAtAttr(CUTSCENE_VIEW_KEY), nil)
			else
				local ovAt = tonumber(localPlayer:GetAttribute(overrideAtAttr(CUTSCENE_VIEW_KEY))) or 0
				if ovAt == 0 or (nowClk - ovAt) < 2.5 then
					(merged :: any)[CUTSCENE_VIEW_KEY] = cutOv
				else
					localPlayer:SetAttribute(overrideAttr(CUTSCENE_VIEW_KEY), nil)
					localPlayer:SetAttribute(overrideAtAttr(CUTSCENE_VIEW_KEY), nil)
				end
			end
		end
		local changed = ((currentSettings.hideOtherAnimals == true) ~= (merged.hideOtherAnimals == true))
			or ((currentSettings.hideOwnAnimals == true) ~= (merged.hideOwnAnimals == true))
			or (((currentSettings :: any).hideOwnCrates == true) ~= ((merged :: any).hideOwnCrates == true))
			or ((currentSettings.lowVFX == true) ~= (merged.lowVFX == true))
			or (((currentSettings :: any).compactPetSize == true) ~= ((merged :: any).compactPetSize == true))
			or (((currentSettings :: any).disableVFX == true) ~= ((merged :: any).disableVFX == true))
			or (((currentSettings :: any).showPetNames ~= false) ~= ((merged :: any).showPetNames ~= false))
			or (((currentSettings :: any).petOutline ~= false) ~= ((merged :: any).petOutline ~= false))
		currentSettings = merged
		if changed then
			rebuildEntities(true)
		end
	end
end)

for _, key in ipairs(PET_VIEW_KEYS) do
	localPlayer:GetAttributeChangedSignal(overrideAttr(key)):Connect(function()
		local ov = localPlayer:GetAttribute(overrideAttr(key))
		if type(ov) == "boolean" and (currentSettings :: any)[key] ~= ov then
			currentSettings = table.clone(currentSettings)
			;(currentSettings :: any)[key] = ov
			rebuildEntities(true)
		end
	end)
end

localPlayer:GetAttributeChangedSignal(overrideAttr(CUTSCENE_VIEW_KEY)):Connect(function()
	local ov = localPlayer:GetAttribute(overrideAttr(CUTSCENE_VIEW_KEY))
	if type(ov) == "boolean" and (currentSettings :: any)[CUTSCENE_VIEW_KEY] ~= ov then
		currentSettings = table.clone(currentSettings)
		;(currentSettings :: any)[CUTSCENE_VIEW_KEY] = ov
	end
end)

Workspace:GetAttributeChangedSignal("TitanicZooActive"):Connect(function()
	rebuildEntities(true)
end)

local timerAccum = 0
local farPetAccum = 0
local stalePlotAccum = 0

local crateAnimAccum = 0
local hlBudgetAccum = 0
local hlCandidates: { { hl: Highlight, distSq: number } } = {}
local petBulkParts: { BasePart } = {}
local petBulkCFs: { CFrame } = {}
RunService.Stepped:Connect(function(_, dt: number)
	local now = os.clock()
	timerAccum += dt
	farPetAccum += dt
	stalePlotAccum += dt
	crateAnimAccum += dt
	hlBudgetAccum += dt
	local refreshTimers = timerAccum >= 0.35
	if refreshTimers then
		timerAccum = 0
	end
	if stalePlotAccum >= 1.2 then
		stalePlotAccum = 0
		if next(currentPlotsPayload) ~= nil then
			local gw = Workspace:FindFirstChild("GameWorld")
			local hub = if gw then gw:FindFirstChild("SanctuaryHub") else nil
			local plotsFolder = if hub then hub:FindFirstChild("Plots") else nil
			local clearedAny = false
			for _, plotData in pairs(currentPlotsPayload) do
				if type(plotData) == "table" and plotData.ownerUserId ~= 0 and not Players:GetPlayerByUserId(plotData.ownerUserId) then
					local pm = if plotsFolder then plotsFolder:FindFirstChild("Plot_" .. tostring(plotData.plotIndex)) else nil
					if pm and (tonumber(pm:GetAttribute("OwnerUserId")) or 0) == 0 then
						plotData.ownerUserId = 0
						plotData.ownerName = "Vacant"
						plotData.ownerUsername = ""
						plotData.roamingAnimals = {}
						plotData.pendingCrates = {}
						clearedAny = true
					end
				end
			end
			if clearedAny then
				rebuildEntities(false)
				updatePlotPrivacyVisuals()
			end
		end
	end
	local stepFarPets = farPetAccum >= 0.05
	if stepFarPets then
		farPetAccum = 0
	end
	local stepPenCrateAnim = crateAnimAccum >= (1 / 20)
	if stepPenCrateAnim then
		crateAnimAccum = 0
	end
	local stepHighlightBudget = hlBudgetAccum >= 0.25
	if stepHighlightBudget then
		hlBudgetAccum = 0
	end
	local cam = Workspace.CurrentCamera
	local camPos = if cam then cam.CFrame.Position else Vector3.zero

	-- Update Pen Placement Ghost Disc when holding a Crate or Pet in hand
	local hType = tostring(localPlayer:GetAttribute("HeldItemType") or "")
	if hType == "Crate" or hType == "Pet" then
		local valid, _, _, snapWorld = evaluatePenPlacement()
		if snapWorld then
			if not placementGhost then
				local g = Instance.new("Part")
				g.Name = "PenPlacementGhostRing"
				g.Shape = Enum.PartType.Cylinder
				g.Material = Enum.Material.Neon
				g.Transparency = 0.45
				g.Anchored = true
				g.CanCollide = false
				g.CanQuery = false
				g.CanTouch = false
				g.CastShadow = false
				g.Parent = Workspace
				placementGhost = g
			end
			local sc = if hType == "Crate" then (tonumber(localPlayer:GetAttribute("HeldItemScale")) or 1.0) else 0.75
			local diam = 5.4 * sc + 1.2
			local pg = placementGhost :: Part
			pg.Size = Vector3.new(0.25, diam, diam)
			pg.Color = if valid then Color3.fromRGB(72, 255, 118) else Color3.fromRGB(255, 68, 68)
			pg.CFrame = CFrame.new(snapWorld + Vector3.new(0, 0.15, 0)) * CFrame.Angles(0, 0, math.pi * 0.5)
		else
			destroyPlacementGhost()
		end
	elseif placementGhost then
		destroyPlacementGhost()
	end

	-- Update Placed Crates inside Pens (distance-culled + 20 Hz BulkMoveTo on welded root -> zero multi-part BVH storms!)
	if #activePlacedCrates > 0 and (refreshTimers or stepPenCrateAnim) then
		local nowUnix = math.floor(Workspace:GetServerTimeNow())
		table.clear(petBulkParts)
		table.clear(petBulkCFs)
		local crateBulkCount = 0
		for _, cr in ipairs(activePlacedCrates) do
			if cr.model and cr.model.Parent and cr.root and cr.root.Parent then
				local crDist = (cr.baseCF.Position - camPos).Magnitude
				if crDist > 165 then
					continue
				end
				local rem = math.max(0, cr.unlockAt - nowUnix)
				if refreshTimers then
					local prog = if cr.hatchDuration > 0 then math.clamp(1 - (rem / cr.hatchDuration), 0, 1) else 1
					local targetRelScale = 0.72 + prog * 0.34
					if math.abs(targetRelScale - cr.lastRelScale) >= 0.015 then
						cr.lastRelScale = targetRelScale
						pcall(function()
							cr.model:ScaleTo(targetRelScale)
						end)
						cr.rootRelToPivot = cr.model:GetPivot():ToObjectSpace(cr.root.CFrame)
					end
					local instantNow = isClientInstantUnbox(cr.isOwn)
					applyCrateStatusLabel(cr.statusLabel, cr.isOwn, rem, instantNow, cr.prompt)
				end

				if stepPenCrateAnim and not currentSettings.lowVFX and not ((currentSettings :: any).disableVFX == true) then
					if crDist <= 85 then
						if rem <= 0 then
							cr.atRest = false
							local jump = math.abs(math.sin(now * 6.5 + cr.phase)) * 0.45
							local wob = math.sin(now * 14 + cr.phase) * 0.11
							crateBulkCount += 1
							petBulkParts[crateBulkCount] = cr.root
							petBulkCFs[crateBulkCount] = cr.baseCF * CFrame.new(0, jump, 0) * CFrame.Angles(wob, 0, wob * 0.7) * cr.rootRelToPivot
						else
							local pulse = (now + cr.phase) % 2.6
							if pulse < 0.35 then
								cr.atRest = false
								local wob = math.sin(pulse * 26) * 0.08
								crateBulkCount += 1
								petBulkParts[crateBulkCount] = cr.root
								petBulkCFs[crateBulkCount] = cr.baseCF * CFrame.Angles(0, 0, wob) * cr.rootRelToPivot
							elseif not cr.atRest then
								cr.atRest = true
								crateBulkCount += 1
								petBulkParts[crateBulkCount] = cr.root
								petBulkCFs[crateBulkCount] = cr.baseCF * cr.rootRelToPivot
							end
						end
					elseif not cr.atRest then
						cr.atRest = true
						crateBulkCount += 1
						petBulkParts[crateBulkCount] = cr.root
						petBulkCFs[crateBulkCount] = cr.baseCF * cr.rootRelToPivot
					end
				end
			end
		end
		if crateBulkCount > 0 then
			Workspace:BulkMoveTo(petBulkParts, petBulkCFs, Enum.BulkMoveMode.FireCFrameChanged)
		end
	end

	if #activeEntities == 0 then return end

	local curQuality = tostring((currentSettings :: any).graphicsQuality or "Medium")
	local isLowQ = (curQuality == "Low") or (currentSettings.lowVFX == true) or ((currentSettings :: any).disableVFX == true)
	local petCullDist = if isLowQ then 135 elseif curQuality == "Medium" then 185 else 220
	local petFarDist = if isLowQ then 65 elseif curQuality == "Medium" then 95 else 110

	-- Strict GPU Highlight Budget (4 Hz + immediate on settings/rebuild):
	-- When PetCartoonOutline is ON, disable all competing child aura/mutation Highlights (so 3D MeshPart pets
	-- never override the crisp black ink outline) and budget up to 24 per-pet PetCartoonOutline Highlights
	-- (own pen prioritized first, staying safely under Roblox's 31-Highlight global cap).
	if stepHighlightBudget or forceHighlightBudgetNextFrame then
		forceHighlightBudgetNextFrame = false
		local petOutlineOn = ((currentSettings :: any).petOutline ~= false)
		table.clear(hlCandidates)
		if petOutlineOn then
			local maxCartoonHl = 24
			local maxDistSq = 125 * 125
			for _, ent in ipairs(activeEntities) do
				for _, childHl in ipairs(ent.highlights) do
					if childHl.Parent and childHl.Enabled then
						childHl.Enabled = false
					end
				end
				local cHl = ent.cartoonOutline
				if cHl and cHl.Parent then
					if not ent.root.Parent then
						cHl.Enabled = false
					else
						local d = ent.root.Position - camPos
						local dSq = d.X * d.X + d.Y * d.Y + d.Z * d.Z
						if dSq <= maxDistSq then
							-- Prioritize own-plot pets so player's own pen always gets 100% cartoon outline coverage
							local sortScore = if ent.isOwn then (dSq * 0.05) else (dSq + 4000)
							table.insert(hlCandidates, { hl = cHl, distSq = sortScore })
						else
							cHl.Enabled = false
						end
					end
				end
			end
			if #hlCandidates > maxCartoonHl then
				table.sort(hlCandidates, function(a, b)
					return a.distSq < b.distSq
				end)
			end
			for idx, item in ipairs(hlCandidates) do
				item.hl.Enabled = (idx <= maxCartoonHl)
			end
		else
			local maxHl = if isLowQ then 0 elseif curQuality == "Medium" then 8 else 12
			local maxDistSq = 55 * 55
			for _, ent in ipairs(activeEntities) do
				if ent.cartoonOutline and ent.cartoonOutline.Parent and ent.cartoonOutline.Enabled then
					ent.cartoonOutline.Enabled = false
				end
				local hl = ent.highlight
				if hl and hl.Parent then
					if maxHl == 0 or not ent.root.Parent then
						hl.Enabled = false
					else
						local d = ent.root.Position - camPos
						local dSq = d.X * d.X + d.Y * d.Y + d.Z * d.Z
						if dSq <= maxDistSq then
							table.insert(hlCandidates, { hl = hl, distSq = dSq })
						else
							hl.Enabled = false
						end
					end
				end
			end
			if #hlCandidates > maxHl then
				table.sort(hlCandidates, function(a, b)
					return a.distSq < b.distSq
				end)
			end
			for idx, item in ipairs(hlCandidates) do
				item.hl.Enabled = (idx <= maxHl)
			end
		end
	end

	-- Distance-culled Rainbow hue cycle (only near Sanctuary Hub at 20 Hz; never wastes CPU in biomes!)
	if #rainbowParts > 0 and stepFarPets and camPos.Z < 220 then
		local hueCol = Color3.fromHSV((now * 0.35) % 1, 0.85, 1)
		for _, p in ipairs(rainbowParts) do
			if p.Parent then
				p.Color = hueCol
			end
		end
	end

	table.clear(petBulkParts)
	table.clear(petBulkCFs)
	local bulkCount = 0

	for _, ent in ipairs(activeEntities) do
		if ent.model and ent.model.Parent then
			if now >= ent.stateEndsAt then
				pickRandomPetState(ent, now)
			end

			ent.flyAlt += (ent.targetFlyAlt - ent.flyAlt) * math.min(1, dt * 3.2)

			local delta = ent.targetPos - ent.pos
			local horiz = Vector3.new(delta.X, 0, delta.Z)
			local dist = horiz.Magnitude

			local isVoxelRig = ent.isVoxelRig
			local wantsMove = (ent.aiState == "Walk" or ent.aiState == "Run" or ent.aiState == "Fly")
			local isMoving = false
			if wantsMove and dist > 0.6 then
				isMoving = true
				local step = math.min(dist, ent.speed * dt)
				local dir = horiz.Unit
				ent.pos += dir * step
				ent.yaw = math.atan2(-dir.X, -dir.Z)
			elseif wantsMove and dist <= 0.6 then
				ent.targetPos = randomLocalPaddockPos(ent.topY, ent.halfZ)
			end

			local entDist = (ent.paddockCF.Position - camPos).Magnitude
			local sizeDistBonus = math.max(0, ent.appliedScale - 1.5)
			local entCullDist = petCullDist + sizeDistBonus * 28
			local entFarDist = petFarDist + sizeDistBonus * 22
			local entRigDist = 85 + sizeDistBonus * 24
			if entDist > entCullDist then
				if not ent.vfxCulled then
					ent.vfxCulled = true
					for _, vfxInst in ipairs(ent.vfxInstances) do
						if vfxInst.Parent then
							(vfxInst :: any).Enabled = false
						end
					end
				end
				continue
			elseif ent.vfxCulled then
				ent.vfxCulled = false
				for _, vfxInst in ipairs(ent.vfxInstances) do
					if vfxInst.Parent then
						(vfxInst :: any).Enabled = true
					end
				end
			end

			local hopY = ent.flyAlt
			if ent.flyAlt > 0.35 then
				hopY += math.sin(now * 2.8 + ent.phase) * 0.25
			elseif ent.aiState == "HappyJump" then
				hopY += math.abs(math.sin(now * 6.2 + ent.phase)) * (if isVoxelRig then 0.55 else 0.95)
			elseif ent.aiState == "Play" then
				hopY += math.abs(math.sin(now * 7.2 + ent.phase)) * (if isVoxelRig then 0.24 else 0.72)
			elseif ent.aiState == "Sit" and not isVoxelRig then
				hopY -= 0.18
			elseif ent.aiState == "Sleep" and not isVoxelRig then
				hopY -= 0.30
			elseif not isVoxelRig then
				if ent.aiState == "Run" and isMoving then
					hopY += math.abs(math.sin(now * 12.0 + ent.phase)) * 0.72
				elseif ent.aiState == "Walk" and isMoving then
					hopY += math.abs(math.sin(now * 8.5 + ent.phase)) * 0.48
				elseif ent.aiState == "Roar" then
					hopY += math.abs(math.sin(now * 4.0 + ent.phase)) * 0.22
				else
					hopY += math.abs(math.sin(now * 2.8 + ent.phase)) * 0.06
				end
			end

			if entDist > entFarDist and not stepFarPets then
				continue
			end

			if (isVoxelRig or ent.model:GetAttribute("LegacyRig") == true) and entDist <= entRigDist then
				local isMovingState = (ent.aiState == "Walk" or ent.aiState == "Run" or ent.aiState == "Fly" or ent.aiState == "Play" or ent.aiState == "HappyJump" or ent.aiState == "Roar")
				local rigInterval = if entDist <= 40 then (if isMovingState then (1 / 24) else (1 / 12)) else (1 / 12)
				ent.rigAccum += dt
				if ent.rigAccum >= rigInterval then
					ent.rigAccum = 0
					if isVoxelRig then
						local rigMode: VoxelPets.AnimMode = if ent.aiState == "Fly" or ent.flyAlt > 0.35
							then "Fly"
							elseif ent.aiState == "Run" and isMoving then "Ride"
							elseif ent.aiState == "Walk" and isMoving then "Walk"
							elseif ent.aiState == "Sit" then "Sit"
							elseif ent.aiState == "Sleep" then "Sleep"
							elseif ent.aiState == "Roar" then "Roar"
							elseif ent.aiState == "HappyJump" then "HappyJump"
							elseif ent.aiState == "Play" then "StressTest"
							else "Idle"
						VoxelPets.StepRig(ent.model, rigMode, now, ent.phase)
					else
						local legMode = if ent.aiState == "Fly" or ent.flyAlt > 0.35
							then "Fly"
							elseif ent.aiState == "Run" and isMoving then "Run"
							elseif ent.aiState == "Walk" and isMoving then "Walk"
							else "Idle"
						AnimalVisualBuilder.StepLegacyRig(ent.model, legMode, now, ent.phase)
					end
				end
			end

			local extraYaw = if ent.aiState == "Play"
				then math.sin(now * 3.6 + ent.phase) * 0.32
				elseif ent.aiState == "HappyJump" then math.sin(now * 4.5 + ent.phase) * 0.22
				elseif ent.aiState == "Roar" then math.sin(now * 2.4 + ent.phase) * 0.14
				else 0
			local worldCF = computeEntityGroundCFrame(ent.plotIndex, ent.paddockCF, ent.pos.X, ent.topY, ent.pos.Z, hopY, ent.yaw + extraYaw, ent.footBotRel)
			if ent.isScrambled and not currentSettings.lowVFX and not ((currentSettings :: any).disableVFX == true) then
				worldCF = worldCF * CFrame.new(math.sin(now * 38 + ent.phase) * 0.08, 0, math.cos(now * 43) * 0.08)
			end
			if ent.fastRootMove and ent.root.Parent then
				bulkCount += 1
				petBulkParts[bulkCount] = ent.root
				petBulkCFs[bulkCount] = worldCF * ent.rootRelToPivot
			else
				ent.model:PivotTo(worldCF)
			end
			if #ent.orbitParts > 0 and not currentSettings.lowVFX and not ((currentSettings :: any).disableVFX == true) and entDist <= petCullDist then
				local basePiv = worldCF
				for _, orb in ipairs(ent.orbitParts) do
					if orb.part.Parent then
						local a = orb.phase + now * 2.2
						local bob = math.sin(now * 3.4 + orb.phase) * 0.22
						bulkCount += 1
						petBulkParts[bulkCount] = orb.part
						petBulkCFs[bulkCount] = basePiv * CFrame.new(math.cos(a) * orb.radius, orb.y + bob, math.sin(a) * orb.radius) * CFrame.Angles(now * 1.4, a, 0)
					end
				end
			end
		end
	end

	if bulkCount > 0 then
		Workspace:BulkMoveTo(petBulkParts, petBulkCFs, Enum.BulkMoveMode.FireCFrameChanged)
	end
end)

-- Lightweight ambient pulse on the local player's Cash Storage chest glow & crest rays when cash > 0
task.spawn(function()
	local rayGoldA = Color3.fromRGB(255, 232, 78)
	local rayGoldB = Color3.fromRGB(255, 248, 178)
	while true do
		task.wait(0.12)
		if currentSettings.lowVFX then
			continue
		end
		local gw = Workspace:FindFirstChild("GameWorld")
		local hub = if gw then gw:FindFirstChild("SanctuaryHub") else nil
		local plotsFolder = if hub then hub:FindFirstChild("Plots") else nil
		if not plotsFolder then
			continue
		end
		local pulse = 0.5 + 0.5 * math.sin(os.clock() * 3.2)
		for _, plotModel in ipairs(plotsFolder:GetChildren()) do
			if plotModel:IsA("Model") and tonumber(plotModel:GetAttribute("OwnerUserId")) == localPlayer.UserId then
				local vis = plotModel:FindFirstChild("CashCollectorPad_Visual")
				if vis and vis:GetAttribute("HasCash") == true then
					local anchor = vis:FindFirstChild("ChestSparkleAnchor")
					local light = if anchor then anchor:FindFirstChild("ChestGlowLight") else nil
					if light and light:IsA("PointLight") then
						local baseBright = tonumber(light:GetAttribute("_BaseBrightness")) or 1.0
						light.Brightness = math.max(0.2, baseBright + (pulse - 0.5) * 0.55)
					end
					local shimmerCol = rayGoldA:Lerp(rayGoldB, pulse)
					for _, rayName in ipairs({ "CrestRay_L", "CrestRay_R" }) do
						local ray = vis:FindFirstChild(rayName)
						if ray and ray:IsA("BasePart") then
							ray.Color = shimmerCol
						end
					end
				end
			end
		end
	end
end)
