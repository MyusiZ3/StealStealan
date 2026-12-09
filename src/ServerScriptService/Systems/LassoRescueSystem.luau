--!strict
-- LassoRescueSystem.luau
-- Server-authoritative Buried Crate Spawner, Lasso Pull (K-Sp Power), Co-op Dual Pull,
-- Velocity-Validated Crate Towing & Delivery, and Admin Crate Rain!

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Types = require(game.ReplicatedStorage.Shared.Types)
local GameConfig = require(game.ReplicatedStorage.Config.GameConfig)
local BiomeConfig = require(game.ReplicatedStorage.Config.BiomeConfig)
local LassoConfig = require(game.ReplicatedStorage.Config.LassoConfig)
local VehicleConfig = require(game.ReplicatedStorage.Config.VehicleConfig)
local AnimalConfig = require(game.ReplicatedStorage.Config.AnimalConfig)
local AnimalVisualBuilder = require(game.ReplicatedStorage.Modules.AnimalVisualBuilder)
local DynamicGateBuilder = require(game.ReplicatedStorage.Modules.DynamicGateBuilder)
local FormatUtil = require(game.ReplicatedStorage.Modules.FormatUtil)
local Remotes = require(game.ReplicatedStorage.Shared.Remotes)

local DataService = require(script.Parent.Parent.Services.DataService)
local PlotService = require(script.Parent.Parent.Services.PlotService)
local PassManager = require(script.Parent.Parent.Services.PassManager)
local AdminService = require(script.Parent.Parent.Services.AdminService)
local MissionService = require(script.Parent.Parent.Services.MissionService)
local BadgeAwardService = require(script.Parent.Parent.Services.BadgeAwardService)
local PoacherAISystem = require(script.Parent.PoacherAISystem)

local LassoRescueSystem = {}

type WorldCrate = {
	id: string,
	biomeId: string,
	rarity: Types.AnimalRarity,
	speciesId: string,
	crateTitle: string,
	variantIdx: number,
	sizeScale: number,
	customSizeRatio: number,
	customMutation: Types.AnimalMutation?,
	resistance: number,
	progress: number,
	spawnPos: Vector3,
	model: Model,
	billboardLabel: TextLabel,
	lassoPrompt: ProximityPrompt,
	grabPrompt: ProximityPrompt,
	pullers: { [number]: number }, -- userId -> lastTapBoostTime
	pullStartedAt: number?,
	hadPeakProgress: boolean?,
	lastSyncAt: number?,
	lastSentProgress: number?,
	isExtracted: boolean,
	extractedAt: number?,
	isTaken: boolean,
}

type TowedCrateRecord = {
	worldToken: string,
	biomeId: string,
	rarity: Types.AnimalRarity,
	speciesId: string,
	variantIdx: number,
	sizeScale: number,
	customSizeRatio: number,
	customMutation: Types.AnimalMutation?,
	hookedAt: number,
	peakAllowedSpeed: number?,
	originPos: Vector3,
	originSpawnPos: Vector3,
	isOnboarding: boolean,
}

type DroppedCrateRecord = {
	id: string,
	rec: TowedCrateRecord,
	model: Model,
	expiresAt: number,
	pickedUp: boolean,
}

local worldCrates: { [string]: WorldCrate } = {}
local droppedCrates: { [string]: DroppedCrateRecord } = {}
local playerPullingCrateId: { [number]: string } = {}
local playerTowedCrates: { [number]: { TowedCrateRecord } } = {}
local claimedWorldTokens: { [string]: boolean } = {}
local deliveringUsers: { [number]: boolean } = {}
local lastFullNotifyAt: { [number]: number } = {}
local lastDropCrateAt: { [number]: number } = {}
local flyViolationAccum: { [number]: number } = {}
local lastFlyCheckAt: { [number]: number } = {}
local wavePhase: "OPEN" | "RESETTING" = "OPEN"

local function computePlayerCurrentSpeedAllowance(player: Player): number
	local actualWs = tonumber(player:GetAttribute("ActualWalkSpeed")) or GameConfig.SPEED.BASE_WALK_SPEED
	local boostUntil = tonumber(player:GetAttribute("VehicleBoostUntil")) or 0
	local boostPad = if Workspace:GetServerTimeNow() < boostUntil + 1.0 then 36 else 0
	return math.clamp(actualWs + boostPad, GameConfig.SPEED.BASE_WALK_SPEED, GameConfig.SPEED.MAX_EFFECTIVE_WALKSPEED + 45)
end

local function isWithinAntiTeleportEnvelope(player: Player, currentPos: Vector3, rec: TowedCrateRecord, now: number): boolean
	if AdminService.HasInstantPull(player) or player:GetAttribute("AdminSuperSpeed") == true then
		return true
	end
	if currentPos.X ~= currentPos.X or currentPos.Y ~= currentPos.Y or currentPos.Z ~= currentPos.Z then
		return false
	end
	local globalCeiling = (GameConfig.SPEED.MAX_EFFECTIVE_WALKSPEED + 45) * GameConfig.SPEED.ANTI_TELEPORT_TOLERANCE
	local curAllow = computePlayerCurrentSpeedAllowance(player)
	local peakWs = math.max(rec.peakAllowedSpeed or curAllow, curAllow)
	local playerCeiling = math.min(globalCeiling, (peakWs + 26) * GameConfig.SPEED.ANTI_TELEPORT_TOLERANCE)
	local dt = math.max(0.5, now - rec.hookedAt)
	local dist = (currentPos - rec.originPos).Magnitude
	return (dist / dt) <= playerCeiling
end
local waveEndsAt = os.time() + 300
local waveTotalSec = 300

local BIOME_ZONE_NAMES: { [string]: string } = {
	PineWoods = "Pine Woods",
	MangroveSwamp = "Mangrove Swamp",
	SavannaCamp = "Savanna Camp",
	AlpinePeaks = "Alpine Peaks",
	VolcanicJungle = "Volcanic Jungle",
}

local RARITY_ANNOUNCE_ICON: { [string]: string } = {
	Common = "📦",
	Uncommon = "📦",
	Rare = "💠",
	Epic = "💎",
	Legendary = "🔥",
	Mythic = "🌟",
	Cosmic = "🌌",
	Secret = "👁️",
	Eternal = "⏳",
	Divine = "😇",
	Infinity = "♾️",
	Astral = "🌠",
	Omega = "Ω",
	Singularity = "🕳️",
	Primordial = "👑",
}

local function makeAnnounceItem(rarity: Types.AnimalRarity, biomeId: string, mutation: Types.AnimalMutation?)
	return {
		rarity = rarity,
		biomeId = biomeId,
		zoneName = BIOME_ZONE_NAMES[biomeId] or biomeId,
		mutation = mutation or "None",
	}
end

local MIN_ANNOUNCE_TIER = GameConfig.GetRarityTier("Mythic")

local function announceCrateSpawn(rarity: Types.AnimalRarity, crateTitle: string, biomeId: string, _mutation: Types.AnimalMutation?)
	if GameConfig.GetRarityTier(rarity) < MIN_ANNOUNCE_TIER then
		return
	end
	local zoneName = BIOME_ZONE_NAMES[biomeId] or biomeId
	local icon = RARITY_ANNOUNCE_ICON[rarity] or "📦"
	local col = GameConfig.RARITY_COLORS[rarity] or Color3.fromRGB(255, 224, 92)
	local fallbackMsg = string.format("%s %s Crate Spawned In %s!", icon, rarity, zoneName)
	Remotes.Get("CrateSpawnAnnounce"):FireAllClients({
		isWaveReset = false,
		items = { makeAnnounceItem(rarity, biomeId, "None") },
		message = fallbackMsg,
		rarity = rarity,
		crateTitle = crateTitle,
		biomeId = biomeId,
		zoneName = zoneName,
		mutation = "None",
		color = col,
	})
end

local function announceWaveResetBatch(headerText: string, crates: { WorldCrate })
	local eligible: { WorldCrate } = {}
	for _, c in ipairs(crates) do
		if GameConfig.GetRarityTier(c.rarity) >= MIN_ANNOUNCE_TIER then
			table.insert(eligible, c)
		end
	end
	if #eligible == 0 then return end
	local function scoreCrate(c: WorldCrate): number
		-- Score purely by public rarity (never factor hidden mutation into ordering!)
		return (GameConfig.RARITY_WAVE_POINTS :: any)[c.rarity] or 1
	end

	-- Pick the best crate from each biome first for zone variety (up to 5 lines), then fill remaining slots
	local bestByBiome: { [string]: WorldCrate } = {}
	local sortedAll = table.clone(eligible)
	table.sort(sortedAll, function(a, b)
		return scoreCrate(a) > scoreCrate(b)
	end)
	for _, c in ipairs(sortedAll) do
		if not bestByBiome[c.biomeId] then
			bestByBiome[c.biomeId] = c
		end
	end

	local chosen: { WorldCrate } = {}
	local seen: { [string]: boolean } = {}
	for _, biome in ipairs(BiomeConfig) do
		local c = bestByBiome[biome.id]
		if c and #chosen < 5 then
			table.insert(chosen, c)
			seen[c.id] = true
		end
	end
	for _, c in ipairs(sortedAll) do
		if #chosen >= 5 then break end
		if not seen[c.id] then
			table.insert(chosen, c)
			seen[c.id] = true
		end
	end

	table.sort(chosen, function(a, b)
		return scoreCrate(a) > scoreCrate(b)
	end)

	local items = {}
	for _, c in ipairs(chosen) do
		table.insert(items, makeAnnounceItem(c.rarity, c.biomeId, "None"))
	end
	Remotes.Get("CrateSpawnAnnounce"):FireAllClients({
		isWaveReset = true,
		headerText = headerText,
		items = items,
		message = headerText,
		color = Color3.new(1, 1, 1),
	})
end

local function syncPlayerTowAttributes(player: Player)
	local list = playerTowedCrates[player.UserId] or {}
	player:SetAttribute("TowedCrateCount", #list)
	local visualList = {}
	local totalWeightPenalty = 0
	local totalWeightKg = 0
	for _, rec in ipairs(list) do
		local spec = AnimalConfig.GetById(rec.speciesId)
		local baseKg = if spec then spec.baseWeightKg else 12
		local petKg = math.floor(baseKg * math.pow(math.max(0.45, rec.customSizeRatio), 2.2) * 10 + 0.5) / 10
		totalWeightKg += petKg
		totalWeightPenalty += GameConfig.ComputeCrateTowWeightPenalty(rec.sizeScale, petKg, rec.rarity)
		table.insert(visualList, {
			b = rec.biomeId,
			r = rec.rarity,
			s = rec.sizeScale,
			v = rec.variantIdx,
		})
	end
	local maxPen = GameConfig.SPEED.MAX_TOW_WEIGHT_PENALTY or 0.45
	local clampedPen = math.floor(math.clamp(totalWeightPenalty, 0, maxPen) * 1000 + 0.5) / 1000
	player:SetAttribute("TowedCrateWeightPenalty", clampedPen)
	player:SetAttribute("TowedCrateWeightKg", math.floor(totalWeightKg * 10 + 0.5) / 10)
	player:SetAttribute("TowedCratesJson", HttpService:JSONEncode(visualList))
end

local function getLassoDef(lassoId: string): Types.LassoDefinition
	for _, l in ipairs(LassoConfig) do
		if l.id == lassoId then return l end
	end
	return LassoConfig[1]
end

local function getVehicleDef(vehicleId: string): Types.VehicleDefinition
	for _, v in ipairs(VehicleConfig) do
		if v.id == vehicleId then return v end
	end
	return VehicleConfig[1]
end

local function getBiomeDef(biomeId: string): Types.BiomeDefinition
	for _, b in ipairs(BiomeConfig) do
		if b.id == biomeId then return b end
	end
	return BiomeConfig[1]
end

local function getTowCapacity(player: Player): number
	local profile = DataService.GetProfile(player)
	if not profile then return 1 end
	local v = getVehicleDef(profile.equippedVehicle)
	local cap = v.towCapacity
	if PassManager.OwnsPass(player, "DualTowHook") then
		cap += 1
	end
	return cap
end

local function computePlayerPullPower(player: Player): (number, number)
	local profile = DataService.GetProfile(player)
	if not profile then return 150, 16 end
	local lasso = getLassoDef(profile.equippedLasso)
	local power = lasso.pullPower
	if PassManager.OwnsPass(player, "DoublePull") then
		power *= 2
	end
	if profile.zoneIndexBonusesClaimed.MangroveSwamp then
		power *= 1.25
	end
	if profile.zoneIndexBonusesClaimed.AlpinePeaks then
		power *= 1.50
	end
	if profile.zoneIndexBonusesClaimed.VolcanicJungle then
		power *= 2.0
	end
	power *= (1 + profile.rebirths * 0.5)
	power *= (1 + PassManager.GetFriendBoost(player))
	return power, lasso.maxRange
end

local function spawnCrateAt(
	biomeId: string,
	spawnPos: Vector3,
	isOnboarding: boolean,
	forcedRarity: Types.AnimalRarity?,
	announceSpawn: boolean?,
	forcedSpeciesId: string?,
	forcedMutation: Types.AnimalMutation?,
	forcedSizeRatio: number?
): WorldCrate?
	local cratesFolder = Workspace:FindFirstChild("GameWorld") and Workspace.GameWorld:FindFirstChild("ActiveCrates")
	if not cratesFolder then return nil end

	local biome = getBiomeDef(biomeId)
	local luckMult = PassManager.GetServerLuckMultiplier() * AdminService.GetRarityLuckMultiplier()
	local customSpec = if forcedSpeciesId then AnimalConfig.GetById(forcedSpeciesId) else nil
	local spec = if customSpec
		then customSpec
		elseif forcedRarity then AnimalConfig.RollSpeciesForRarity(forcedRarity, biomeId)
		elseif isOnboarding then (AnimalConfig.GetById("RustyFox") or AnimalConfig.ALL[1])
		else AnimalConfig.RollSpeciesForBiome(biomeId, luckMult, AdminService.GetRarityWeightOverrides())
	local rarity = if customSpec then customSpec.rarity else spec.rarity
	local preSizeRatio = if type(forcedSizeRatio) == "number" and forcedSizeRatio == forcedSizeRatio and forcedSizeRatio < math.huge and forcedSizeRatio > 0
		then math.max(0.4, forcedSizeRatio)
		elseif isOnboarding then 1.0
		else AnimalConfig.RollSizeRatio(AdminService.GetGiantSizeMultiplier(), AdminService.GetSizeBracketOverrides(), AdminService.GetMaxCrateSize())
	-- Wild crate visual size & variant are randomized/rarity-only so ESP cannot peek hidden pet species or Giant/Colossal size before unboxing!
	local sizeScale = GameConfig.ComputeCrateScale(rarity)
	local mutLuck = PassManager.GetServerLuckMultiplier() * AdminService.GetMutationLuckMultiplier()
	local preMutation: Types.AnimalMutation = if forcedMutation
		then forcedMutation
		elseif isOnboarding then "None"
		else AnimalConfig.RollMutation(mutLuck, AdminService.GetMutationWeightOverrides(), AdminService.GetForcedWildMutation())
	local resMult = (GameConfig.RARITY_RESISTANCE_MULT :: any)[rarity] or 1.0
	local resistance = if isOnboarding then 180 else biome.crateBaseResistance * resMult

	local id = HttpService:GenerateGUID(false)
	local variantIdx = math.random(1, 3)
	local crateTitle = AnimalVisualBuilder.GetCrateVariantInfo(biomeId, rarity, variantIdx)
	local model = AnimalVisualBuilder.BuildBuriedCrate(rarity, biomeId, sizeScale, variantIdx)
	model.Name = "Crate_" .. id
	model:SetAttribute("CrateId", id)
	model:SetAttribute("BiomeId", biomeId)
	model:SetAttribute("Rarity", rarity)
	model:SetAttribute("CrateTitle", crateTitle)
	model:SetAttribute("CrateVariant", variantIdx)
	model:SetAttribute("SizeScale", sizeScale)
	model:SetAttribute("Resistance", resistance)
	-- Mutation hidden on wild biome crates until unboxed at player pen!
	model:SetAttribute("Mutation", "None")
	if spec.id == "AncientCelestialGuardian" then
		model:SetAttribute("WildVFXTag", "CelestialGuardian")
	end
	model:PivotTo(CFrame.new(spawnPos))

	if spec.id == "AncientCelestialGuardian" then
		local portal = Instance.new("Part")
		portal.Name = "CelestialSpawnPortal"
		portal.Shape = Enum.PartType.Cylinder
		portal.Size = Vector3.new(0.14, 9.5 * sizeScale, 9.5 * sizeScale)
		portal.CFrame = CFrame.new(spawnPos + Vector3.new(0, 0.12, 0)) * CFrame.Angles(0, 0, math.rad(90))
		portal.Color = Color3.fromRGB(145, 42, 255)
		portal.Material = Enum.Material.Neon
		portal.Transparency = 0.28
		portal.Anchored = true
		portal.CanCollide = false
		portal.CanQuery = false
		portal.CanTouch = false
		portal.CastShadow = false
		portal.Parent = model

		local portalLight = Instance.new("PointLight")
		portalLight.Color = Color3.fromRGB(224, 72, 255)
		portalLight.Brightness = 2.6
		portalLight.Range = 22
		portalLight.Parent = portal

		local portalPe = Instance.new("ParticleEmitter")
		portalPe.Name = "CosmicSpawnParticles"
		portalPe.Texture = "rbxassetid://14032952906"
		portalPe.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 68, 240)),
			ColorSequenceKeypoint.new(0.5, Color3.fromRGB(165, 42, 255)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 204, 72)),
		})
		portalPe.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.45),
			NumberSequenceKeypoint.new(0.5, 0.8),
			NumberSequenceKeypoint.new(1, 0),
		})
		portalPe.Lifetime = NumberRange.new(0.8, 1.4)
		portalPe.Speed = NumberRange.new(2.5, 5.5)
		portalPe.SpreadAngle = Vector2.new(30, 30)
		portalPe.Rate = 24
		portalPe.LightEmission = 1
		portalPe.Parent = portal
	end

	-- Clean 1-Line Floating Rarity Label (Common, Epic, Mythic, etc.; mutation is revealed on hatch)
	local root = model.PrimaryPart :: BasePart
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(175, 34)
	bb.StudsOffset = Vector3.new(0, 4.4 * sizeScale + 0.9, 0)
	bb.MaxDistance = if GameConfig.IsCosmicOrAbove(rarity) then 135 else 85
	if GameConfig.IsCosmicOrAbove(rarity) then
		bb:SetAttribute("CosmicRarity", rarity)
	end
	bb.Parent = root

	local rarityLbl = Instance.new("TextLabel")
	rarityLbl.Name = "RarityLabel"
	rarityLbl.Size = UDim2.fromScale(1, 1)
	rarityLbl.BackgroundTransparency = 1
	rarityLbl.Text = rarity
	rarityLbl.TextColor3 = GameConfig.RARITY_COLORS[rarity] or Color3.new(1, 1, 1)
	rarityLbl.Font = Enum.Font.FredokaOne
	rarityLbl.TextScaled = true
	rarityLbl.Parent = bb
	local rarStroke = Instance.new("UIStroke")
	rarStroke.Thickness = 2.6
	rarStroke.Color = Color3.fromRGB(10, 12, 16)
	rarStroke.Parent = rarityLbl

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "LassoPullPrompt"
	prompt.ActionText = "Throw Lasso"
	prompt.ObjectText = rarity .. " Crate"
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 22
	prompt.RequiresLineOfSight = false
	prompt.Parent = root

	local grabPrompt = Instance.new("ProximityPrompt")
	grabPrompt.Name = "GrabCratePrompt"
	grabPrompt.ActionText = "Grab Crate"
	grabPrompt.ObjectText = rarity .. " Crate"
	grabPrompt.HoldDuration = 0
	grabPrompt.MaxActivationDistance = 15
	grabPrompt.RequiresLineOfSight = false
	grabPrompt.ClickablePrompt = true
	grabPrompt.Enabled = false
	grabPrompt.Parent = root

	model.Parent = cratesFolder

	local rec: WorldCrate = {
		id = id,
		biomeId = biomeId,
		rarity = rarity,
		speciesId = spec.id,
		crateTitle = crateTitle,
		variantIdx = variantIdx,
		sizeScale = sizeScale,
		customSizeRatio = preSizeRatio,
		customMutation = preMutation,
		resistance = resistance,
		progress = 0,
		spawnPos = spawnPos,
		model = model,
		billboardLabel = rarityLbl,
		lassoPrompt = prompt,
		grabPrompt = grabPrompt,
		pullers = {},
		isExtracted = false,
		extractedAt = nil,
		isTaken = false,
	}
	worldCrates[id] = rec

	prompt.Triggered:Connect(function(player)
		LassoRescueSystem.StartPull(player, id)
	end)
	grabPrompt.Triggered:Connect(function(player)
		LassoRescueSystem.GrabExtractedCrate(player, id)
	end)
	if announceSpawn then
		announceCrateSpawn(rarity, crateTitle, biomeId, preMutation)
	end
	return rec
end

function LassoRescueSystem.StartPull(player: Player, crateId: string)
	if wavePhase ~= "OPEN" then
		Remotes.Get("NotifyClient"):FireClient(player, "Biome gate is resetting! Please wait.", Color3.fromRGB(255, 196, 62))
		return
	end
	local crate = worldCrates[crateId]
	if not crate or crate.isTaken or crate.isExtracted then return end

	local towed = playerTowedCrates[player.UserId] or {}
	if #towed >= getTowCapacity(player) then
		Remotes.Get("NotifyClient"):FireClient(player, "Hands full! Cross into Safe Zone first!", Color3.fromRGB(255, 196, 62))
		return
	end
	if PlotService.IsCrateInventoryFull(player) then
		local maxCap = PlotService.GetMaxInventoryCapacity(player)
		Remotes.Get("NotifyClient"):FireClient(player, string.format("Crate Backpack full (%d/%d)! Place & hatch crates in your Pen first.", maxCap, maxCap), Color3.fromRGB(255, 196, 62))
		return
	end

	local char = player.Character
	local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
	local root = if char then char:FindFirstChild("HumanoidRootPart") else nil
	if not root or not root:IsA("BasePart") or not hum or hum.Health <= 0 then return end
	if player:GetAttribute("FrozenByAdmin") == true or (tonumber(player:GetAttribute("StunnedUntil")) or 0) > os.clock() then
		return
	end

	local _, maxRange = computePlayerPullPower(player)
	local crateRoot = crate.model.PrimaryPart :: BasePart
	local cratePos = crateRoot.Position
	if (root.Position - cratePos).Magnitude > maxRange + 8 then
		Remotes.Get("NotifyClient"):FireClient(player, "Move closer to hook your Lasso!", Color3.fromRGB(255, 196, 62))
		return
	end

	local now = os.clock()
	playerPullingCrateId[player.UserId] = crateId
	crate.pullers[player.UserId] = now
	if not crate.pullStartedAt then
		crate.pullStartedAt = now
	end
	Remotes.Get("PullProgressSync"):FireClient(player, {
		active = true,
		crateId = crateId,
		progress = crate.progress,
		rarity = crate.rarity,
		tooWeak = false,
		cratePos = cratePos,
		crateFrame = crateRoot.CFrame,
		crateSize = crateRoot.Size,
	})
end

function LassoRescueSystem.CancelPull(player: Player)
	local cid = playerPullingCrateId[player.UserId]
	if cid and worldCrates[cid] then
		worldCrates[cid].pullers[player.UserId] = nil
	end
	playerPullingCrateId[player.UserId] = nil
	Remotes.Get("PullProgressSync"):FireClient(player, { active = false })
end

function LassoRescueSystem.CompletePull(crate: WorldCrate)
	if crate.isExtracted or crate.isTaken then
		return
	end
	crate.isExtracted = true
	crate.extractedAt = os.clock()

	for uid, _ in pairs(crate.pullers) do
		local player = Players:GetPlayerByUserId(uid)
		playerPullingCrateId[uid] = nil
		if player then
			Remotes.Get("PullProgressSync"):FireClient(player, { active = false, completed = true, crateId = crate.id })
			Remotes.Get("NotifyClient"):FireClient(player, "Crate freed! Press [E] to Grab it into your hands!", Color3.fromRGB(108, 255, 132))
		end
	end
	table.clear(crate.pullers)

	-- Lift upright cleanly above ground and enable [E] Grab prompt (hide duplicate Grab billboard)
	local uprightPos = crate.spawnPos + Vector3.new(0, 1.8 * crate.sizeScale, 0)
	crate.model:PivotTo(CFrame.new(uprightPos))
	crate.lassoPrompt.Enabled = false
	crate.grabPrompt.Enabled = true
	crate.billboardLabel.Text = ""
	local bbGui = crate.billboardLabel:FindFirstAncestorOfClass("BillboardGui")
	if bbGui then
		bbGui.Enabled = false
	end
	Remotes.Get("PlayWorldVFX"):FireAllClients({
		kind = "LassoExtract",
		pos = crate.spawnPos,
		rarity = crate.rarity,
		biomeId = crate.biomeId,
		scale = crate.sizeScale,
	})
end

function LassoRescueSystem.GrabExtractedCrate(player: Player, crateId: string)
	if (tonumber(player:GetAttribute("StunnedUntil")) or 0) > os.clock() then
		return
	end
	local crate = worldCrates[crateId]
	if not crate or crate.isTaken or not crate.isExtracted then
		return
	end
	local char = player.Character
	local root = if char then char:FindFirstChild("HumanoidRootPart") else nil
	local cRoot = crate.model.PrimaryPart
	if not root or not root:IsA("BasePart") or not cRoot or not cRoot:IsA("BasePart") then
		return
	end
	if (root.Position - cRoot.Position).Magnitude > 22 then
		Remotes.Get("NotifyClient"):FireClient(player, "Move closer to grab the crate!", Color3.fromRGB(255, 196, 62))
		return
	end

	local uid = player.UserId
	local list = playerTowedCrates[uid] or {}
	if #list >= getTowCapacity(player) then
		Remotes.Get("NotifyClient"):FireClient(player, "Hands full! Cross into Safe Zone to bank crates into Inventory!", Color3.fromRGB(255, 196, 62))
		return
	end
	if PlotService.IsCrateInventoryFull(player) then
		local maxCap = PlotService.GetMaxInventoryCapacity(player)
		Remotes.Get("NotifyClient"):FireClient(player, string.format("Crate Backpack full (%d/%d)! Place & hatch crates in your Pen first.", maxCap, maxCap), Color3.fromRGB(255, 196, 62))
		return
	end

	-- Mark taken & remove from worldCrates atomically BEFORE inserting into playerTowedCrates
	crate.isTaken = true
	worldCrates[crate.id] = nil
	local isOnboard = (crate.spawnPos - Vector3.new(10, 0.25, 174)).Magnitude < 6
	table.insert(list, {
		worldToken = crate.id,
		biomeId = crate.biomeId,
		rarity = crate.rarity,
		speciesId = crate.speciesId,
		variantIdx = crate.variantIdx,
		sizeScale = crate.sizeScale,
		customSizeRatio = crate.customSizeRatio or 1.0,
		customMutation = crate.customMutation,
		hookedAt = os.clock(),
		peakAllowedSpeed = computePlayerCurrentSpeedAllowance(player),
		originPos = cRoot.Position,
		originSpawnPos = crate.spawnPos,
		isOnboarding = isOnboard,
	})
	playerTowedCrates[uid] = list
	syncPlayerTowAttributes(player)
	PoacherAISystem.TriggerBiomeAggro(crate.biomeId, player)
	Remotes.Get("NotifyClient"):FireClient(player, "GRABBED CRATE! Run back to Safe Zone to store in Inventory!", Color3.fromRGB(255, 214, 62))

	crate.model:Destroy()
end

function LassoRescueSystem.DropPlayerCrates(player: Player, dropOrigin: Vector3)
	local list = playerTowedCrates[player.UserId]
	if not list or #list == 0 then
		PoacherAISystem.ClearBiomeAggro(player, nil)
		return
	end
	playerTowedCrates[player.UserId] = {}
	syncPlayerTowAttributes(player)
	PoacherAISystem.ClearBiomeAggro(player, nil)

	local cratesFolder = Workspace:FindFirstChild("GameWorld") and Workspace.GameWorld:FindFirstChild("ActiveCrates")
	if not cratesFolder then
		return
	end

	local nowClk = os.clock()
	for idx, rec in ipairs(list) do
		-- Anti-teleport drop guard: if the player moved anomalously fast before dropping, return crate to original biome spawn instead of dropping at cheated dropOrigin
		if not isWithinAntiTeleportEnvelope(player, dropOrigin, rec, nowClk) then
			if wavePhase == "OPEN" then
				spawnCrateAt(rec.biomeId, rec.originSpawnPos, rec.isOnboarding, rec.rarity, false, rec.speciesId, rec.customMutation, rec.customSizeRatio)
			end
			continue
		end

		local angle = (idx - 1) * 1.4
		local dropX = math.clamp(dropOrigin.X + math.cos(angle) * 4, -85, 85)
		local dropZ = math.max(GameConfig.WORLD.SAFE_ZONE_Z_MAX + 2, dropOrigin.Z + math.sin(angle) * 4)
		local dropPos = Vector3.new(dropX, 1.4, dropZ)

		local dropId = HttpService:GenerateGUID(false)
		local model = AnimalVisualBuilder.BuildBuriedCrate(rec.rarity, rec.biomeId, rec.sizeScale, rec.variantIdx)
		model.Name = "DroppedCrate_" .. dropId
		model:PivotTo(CFrame.new(dropPos))

		local root = model.PrimaryPart :: BasePart
		local bb = Instance.new("BillboardGui")
		bb.Size = UDim2.fromOffset(180, 60)
		bb.StudsOffset = Vector3.new(0, 4.5 * rec.sizeScale + 1.2, 0)
		bb.MaxDistance = 90
		bb.Parent = root

		local lbl = Instance.new("TextLabel")
		lbl.Name = "CountdownLabel"
		lbl.Size = UDim2.fromScale(1, 1)
		lbl.BackgroundTransparency = 1
		lbl.Text = string.format("[%s] Dropped Crate\nReturning in: 50s", string.upper(rec.rarity))
		lbl.TextColor3 = Color3.fromRGB(255, 214, 72)
		lbl.Font = Enum.Font.FredokaOne
		lbl.TextScaled = true
		lbl.Parent = bb
		local dropSt = Instance.new("UIStroke")
		dropSt.Thickness = 2.6
		dropSt.Color = Color3.fromRGB(10, 12, 16)
		dropSt.Parent = lbl

		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "PickupDroppedCratePrompt"
		prompt.ActionText = "Pick Up"
		prompt.ObjectText = rec.rarity .. " Crate"
		prompt.HoldDuration = 0
		prompt.MaxActivationDistance = 16
		prompt.RequiresLineOfSight = false
		prompt.Parent = root

		model.Parent = cratesFolder

		local dRec: DroppedCrateRecord = {
			id = dropId,
			rec = rec,
			model = model,
			expiresAt = os.time() + 50,
			pickedUp = false,
		}
		droppedCrates[dropId] = dRec

		prompt.Triggered:Connect(function(picker: Player)
			if (tonumber(picker:GetAttribute("StunnedUntil")) or 0) > os.clock() then
				return
			end
			if dRec.pickedUp or not droppedCrates[dropId] then
				return
			end
			local pChar = picker.Character
			local pHum = if pChar then pChar:FindFirstChildOfClass("Humanoid") else nil
			local pRoot = if pChar then pChar:FindFirstChild("HumanoidRootPart") else nil
			if not pHum or pHum.Health <= 0 or pHum.PlatformStand or not pRoot or not pRoot:IsA("BasePart") then
				return
			end
			if (pRoot.Position - root.Position).Magnitude > 22 then
				return
			end
			if PlotService.IsCrateInventoryFull(picker) then
				local maxCap = PlotService.GetMaxInventoryCapacity(picker)
				Remotes.Get("NotifyClient"):FireClient(picker, string.format("Crate Backpack full (%d/%d)! Hatch crates first.", maxCap, maxCap), Color3.fromRGB(255, 196, 62))
				return
			end
			local pList = playerTowedCrates[picker.UserId] or {}
			if #pList >= getTowCapacity(picker) then
				Remotes.Get("NotifyClient"):FireClient(picker, "Tow capacity full! Deliver your crate first!", Color3.fromRGB(255, 196, 62))
				return
			end
			dRec.pickedUp = true
			droppedCrates[dropId] = nil
			model:Destroy()

			-- Refresh hookedAt timestamp & per-player speed allowance for anti-teleport check on pickup
			rec.hookedAt = os.clock()
			rec.peakAllowedSpeed = computePlayerCurrentSpeedAllowance(picker)
			rec.originPos = dropPos
			table.insert(pList, rec)
			playerTowedCrates[picker.UserId] = pList
			syncPlayerTowAttributes(picker)
			PoacherAISystem.TriggerBiomeAggro(rec.biomeId, picker)
			Remotes.Get("NotifyClient"):FireClient(picker, "Picked up crate! Run to your Sanctuary Pen!", Color3.fromRGB(84, 245, 148))
		end)

		-- 50s Countdown Loop (only active while crate is unheld on the ground)
		task.spawn(function()
			while not dRec.pickedUp and droppedCrates[dropId] do
				local rem = dRec.expiresAt - os.time()
				if rem <= 0 then
					droppedCrates[dropId] = nil
					if model.Parent then
						model:Destroy()
					end
					-- Return crate to its original biome spawn position if current wave is still open
					if wavePhase == "OPEN" then
						spawnCrateAt(rec.biomeId, rec.originSpawnPos, rec.isOnboarding, rec.rarity, true, rec.speciesId, rec.customMutation)
					end
					break
				end
				if lbl.Parent then
					lbl.Text = string.format("[%s] Dropped Crate\nReturning in: %ds", string.upper(rec.rarity), rem)
					lbl.TextColor3 = if rem <= 10 then Color3.fromRGB(255, 84, 84) else Color3.fromRGB(255, 214, 72)
				end
				task.wait(1)
			end
		end)
	end
end

function LassoRescueSystem.TryDeliverToPen(player: Player, bypassSafeZone: boolean?)
	local uid = player.UserId
	if deliveringUsers[uid] then return end
	local list = playerTowedCrates[uid]
	if not list or #list == 0 then return end

	local char = player.Character
	local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
	local root = if char then char:FindFirstChild("HumanoidRootPart") else nil
	if not root or not root:IsA("BasePart") or not hum or hum.Health <= 0 then return end
	local now = os.clock()
	if not bypassSafeZone then
		if player:GetAttribute("FrozenByAdmin") == true or (tonumber(player:GetAttribute("StunnedUntil")) or 0) > now then
			return
		end

		-- Strict server-authoritative Safe Zone boundary verification BEFORE detaching crates!
		local posZ = root.Position.Z
		if posZ ~= posZ or posZ > GameConfig.WORLD.SAFE_ZONE_Z_MAX + 8 then
			Remotes.Get("NotifyClient"):FireClient(player, "Cross into the Safe Zone first to bank your crate!", Color3.fromRGB(255, 196, 62))
			return
		end
	end

	-- Atomically detach towed list FIRST so Heartbeat + Prompt can never double-deliver
	deliveringUsers[uid] = true
	playerTowedCrates[uid] = {}
	syncPlayerTowAttributes(player)

	-- Velocity / Anti-Teleport envelope check across EVERY carried crate (accounts for Primordial Void Boost)
	local profile = DataService.GetProfile(player)
	for _, rec in ipairs(list) do
		if not isWithinAntiTeleportEnvelope(player, root.Position, rec, now) then
			deliveringUsers[uid] = nil
			PoacherAISystem.ClearBiomeAggro(player, nil)
			AdminService.LogSecurityEvent("Security", player.Name, "Rejected crate delivery (speed/teleport anomaly)")
			Remotes.Get("NotifyClient"):FireClient(player, "Delivery rejected (movement speed anomaly)!", Color3.fromRGB(255, 84, 84))
			return
		end
	end

	local remaining: { TowedCrateRecord } = {}
	local deliveredCount = 0
	local lastDeliveredUid: string? = nil
	local blockedByFull = false
	for _, rec in ipairs(list) do
		if not claimedWorldTokens[rec.worldToken] then
			claimedWorldTokens[rec.worldToken] = true
			local cUid = PlotService.AddCrateToInventory(player, rec.biomeId, rec.rarity, rec.speciesId, rec.sizeScale, {
				customSizeRatio = rec.customSizeRatio,
				customMutation = rec.customMutation,
				originSource = "Wild",
				bypassCap = bypassSafeZone == true,
				suppressFullNotify = true,
			})
			if cUid then
				deliveredCount += 1
				lastDeliveredUid = cUid
			else
				claimedWorldTokens[rec.worldToken] = nil
				blockedByFull = true
				table.insert(remaining, rec)
			end
		end
	end
	if #remaining > 0 then
		playerTowedCrates[uid] = remaining
		syncPlayerTowAttributes(player)
		if blockedByFull and (now - (lastFullNotifyAt[uid] or 0)) >= 2.5 then
			lastFullNotifyAt[uid] = now
			local maxCap = PlotService.GetMaxInventoryCapacity(player)
			Remotes.Get("NotifyClient"):FireClient(player, string.format("Crate Backpack full (%d/%d)! Place & hatch crates in your Pen first.", maxCap, maxCap), Color3.fromRGB(255, 196, 62))
		end
	end
	deliveringUsers[uid] = nil
	if deliveredCount > 0 then
		local escapedPoacher = PoacherAISystem.ClearBiomeAggro(player, nil)
		MissionService.RecordProgress(player, "rescue", deliveredCount)
		BadgeAwardService.OnRescued(player, deliveredCount, escapedPoacher == true)
		Remotes.Get("CrateDelivered"):FireClient(player, deliveredCount, lastDeliveredUid)
		if profile and profile.analyticsMeta.onboardingStep == 0 then
			profile.analyticsMeta.onboardingStep = 1
		end
	end
end

local RARITY_WAVE_POINTS = GameConfig.RARITY_WAVE_POINTS

local CRATES_PER_BIOME_WAVE: { [string]: number } = {
	PineWoods = 12,
	MangroveSwamp = 11,
	SavannaCamp = 11,
	AlpinePeaks = 11,
	VolcanicJungle = 11,
}

local biomeGroundRayParams = RaycastParams.new()
biomeGroundRayParams.FilterType = Enum.RaycastFilterType.Include

local waveResetCounter = 0

local function determineActiveGateTheme(): DynamicGateBuilder.GateTheme
	-- 1. Manual forced theme attribute if set for events/testing
	local forced = Workspace:GetAttribute("ForcedGateTheme") :: string?
	if forced and (forced == "Wood" or forced == "Ice" or forced == "Lava" or forced == "Cosmic") then
		return forced :: DynamicGateBuilder.GateTheme
	end

	-- 2. Check Admin / Global Live Events
	if AdminService.IsEventActive("SuperLuck5x") or AdminService.IsEventActive("CrateRain") or AdminService.GetRarityLuckMultiplier() > 1.5 then
		return "Cosmic"
	end
	if AdminService.IsEventActive("PoacherStampede") or AdminService.IsEventActive("VolcanoBurst") then
		return "Lava"
	end
	if AdminService.IsEventActive("WinterBlizzard") or AdminService.IsEventActive("FrostEvent") then
		return "Ice"
	end

	-- 3. Cycle by wave reset counter (Wood -> Ice -> Lava -> Cosmic)
	local cycle = waveResetCounter % 4
	if cycle == 1 then
		return "Ice"
	elseif cycle == 2 then
		return "Lava"
	elseif cycle == 3 then
		return "Cosmic"
	else
		return "Wood"
	end
end

local function updateStartGateVisuals(isClosed: boolean, remainingSec: number)
	local gw = Workspace:FindFirstChild("GameWorld")
	local hub = if gw then gw:FindFirstChild("SanctuaryHub") else nil
	local gate = if hub then hub:FindFirstChild("SanctuaryExitGate") else nil
	if not gate or not hub then return end

	-- Clean up legacy gapura parts if any remain in old saves
	for _, legacyName in ipairs({ "GatePillarLeft", "GatePillarRight", "GateBanner" }) do
		local legacyObj = gate:FindFirstChild(legacyName)
		if legacyObj then
			legacyObj:Destroy()
		end
	end

	-- Tall invisible anti-fling barrier (120 studs high, impenetrable collider against physics glitches/flings)
	local barrier = gate:FindFirstChild("BiomeResetBarrier") :: Part?
	if not barrier then
		local p = Instance.new("Part")
		p.Name = "BiomeResetBarrier"
		p.Anchored = true
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.Parent = gate
		barrier = p
	end

	if barrier then
		-- Clean up legacy surface guis / trims so collider is 100% invisible
		for _, legacyTrim in ipairs({ "GateTrimTop", "GateTrimBot", "GateClosedSign_Back", "GateClosedSign_Front" }) do
			local oldObj = barrier:FindFirstChild(legacyTrim)
			if oldObj then
				oldObj:Destroy()
			end
		end

		-- Tall anti-fling collider (Height 120 studs: from Y = 0 to Y = 120, completely transparent)
		barrier.Size = Vector3.new(280, 120, 4.0)
		barrier.CFrame = CFrame.new(0, 60, 144.5)
		barrier.Transparency = 1
		barrier.CanCollide = isClosed
		barrier.CanQuery = false
		barrier.CanTouch = false
		barrier.CastShadow = false
	end

	-- Update 3D Dynamic Gate (Wood, Ice, Lava, Cosmic)
	local activeTheme = determineActiveGateTheme()
	DynamicGateBuilder.UpdateGate(hub, isClosed, remainingSec, activeTheme)
end

local function sampleBiomeCrateGroundPos(biome: Types.BiomeDefinition, zMinOverride: number?, zMaxOverride: number?): Vector3
	local gw = Workspace:FindFirstChild("GameWorld")
	local biomesFolder = if gw then gw:FindFirstChild("Biomes") else nil
	local bFolder = if biomesFolder then biomesFolder:FindFirstChild(biome.id) else nil
	local blocky = if bFolder then bFolder:FindFirstChild("BlockyTerrain") else nil

	local rx = if math.random() < 0.5 then math.random(-66, -12) else math.random(12, 66)
	local zLo = math.floor(zMinOverride or (biome.zStart + 22))
	local zHi = math.ceil(zMaxOverride or (biome.zEnd - 22))
	if zHi < zLo then
		zHi = zLo
	end
	local rz = math.random(zLo, zHi)

	local targets: { Instance } = { Workspace.Terrain }
	if blocky then
		table.insert(targets, blocky)
	elseif bFolder then
		table.insert(targets, bFolder)
	end
	biomeGroundRayParams.FilterDescendantsInstances = targets
	local hit = Workspace:Raycast(Vector3.new(rx, 45, rz), Vector3.new(0, -80, 0), biomeGroundRayParams)
	local y = if hit then hit.Position.Y else 0.15
	return Vector3.new(rx, y + 0.1, rz)
end

local function clearFieldCratesForReset(yieldBatches: boolean?)
	local destroyed = 0
	for uid, crate in pairs(worldCrates) do
		worldCrates[uid] = nil
		if crate.model and crate.model.Parent then
			crate.model:Destroy()
			destroyed += 1
			if yieldBatches and destroyed >= 6 then
				destroyed = 0
				task.wait()
			end
		end
	end
	for uid, _ in pairs(playerPullingCrateId) do
		local p = Players:GetPlayerByUserId(uid)
		playerPullingCrateId[uid] = nil
		if p then
			Remotes.Get("PullProgressSync"):FireClient(p, { active = false })
		end
	end
	for id, dRec in pairs(droppedCrates) do
		dRec.pickedUp = true
		droppedCrates[id] = nil
		if dRec.model and dRec.model.Parent then
			dRec.model:Destroy()
		end
	end
	-- Prune claimedWorldTokens on wave reset (keep only tokens still carried by players so RAM stays bounded on 24h+ servers)
	local stillActiveTokens: { [string]: boolean } = {}
	for _, list in pairs(playerTowedCrates) do
		for _, rec in ipairs(list) do
			stillActiveTokens[rec.worldToken] = true
		end
	end
	for token in pairs(claimedWorldTokens) do
		if not stillActiveTokens[token] then
			claimedWorldTokens[token] = nil
		end
	end
end

local function spawnSingleBiomeWaveBatch(biome: Types.BiomeDefinition, announceHighlights: boolean?, yieldBetweenCrates: boolean?): (number, { WorldCrate })
	local count = CRATES_PER_BIOME_WAVE[biome.id] or 10
	local spawned: { WorldCrate } = {}
	local totalRarityScore = 0
	for i = 1, count do
		local isOnboard = (biome.id == "PineWoods" and i == 1)
		local pos = if isOnboard
			then sampleBiomeCrateGroundPos(biome, 166, 200)
			else sampleBiomeCrateGroundPos(biome)
		local rec = spawnCrateAt(biome.id, pos, isOnboard, nil, false)
		if rec then
			table.insert(spawned, rec)
		end
		if yieldBetweenCrates then
			task.wait(0.06)
		end
	end
	if announceHighlights and #spawned > 0 then
		table.sort(spawned, function(a, b)
			return (RARITY_WAVE_POINTS[a.rarity] or 1) > (RARITY_WAVE_POINTS[b.rarity] or 1)
		end)
		announceCrateSpawn(spawned[1].rarity, spawned[1].crateTitle, biome.id, spawned[1].customMutation)
		if spawned[2] and GameConfig.GetRarityTier(spawned[2].rarity) >= MIN_ANNOUNCE_TIER then
			announceCrateSpawn(spawned[2].rarity, spawned[2].crateTitle, biome.id, spawned[2].customMutation)
		end
	end
	for _, crate in pairs(worldCrates) do
		if crate.biomeId == biome.id then
			totalRarityScore += RARITY_WAVE_POINTS[crate.rarity] or 1
		end
	end
	return totalRarityScore, spawned
end

local function computeWaveOpenSeconds(): number
	local sum = 0
	local count = 0
	for _, crate in pairs(worldCrates) do
		sum += RARITY_WAVE_POINTS[crate.rarity] or 1
		count += 1
	end
	local avg = if count > 0 then (sum / count) else 1.5
	local t = math.clamp((avg - 1.2) / 3.4, 0, 1)
	return math.round(240 + t * 240) -- 4:00 to 8:00 scaled dynamically by accumulated rarity!
end

local function broadcastWaveState()
	local rem = math.max(0, waveEndsAt - os.time())
	updateStartGateVisuals(wavePhase == "RESETTING", rem)
	Remotes.Get("BiomeWaveSync"):FireAllClients({
		phase = wavePhase,
		remainingSec = rem,
		totalSec = waveTotalSec,
		endsAt = waveEndsAt,
	})
end

function LassoRescueSystem.SpawnCrateRain()
	local rainBest: { WorldCrate } = {}
	for _, biome in ipairs(BiomeConfig) do
		local best: WorldCrate? = nil
		for _ = 1, 5 do
			local pos = sampleBiomeCrateGroundPos(biome)
			local rainSpec = AnimalConfig.RollSpeciesForBiome(biome.id, 16.0, AdminService.GetRarityWeightOverrides())
			local rec = spawnCrateAt(biome.id, pos, false, rainSpec.rarity, false, rainSpec.id)
			if rec and (not best or (RARITY_WAVE_POINTS[rec.rarity] or 1) > (RARITY_WAVE_POINTS[best.rarity] or 1)) then
				best = rec
			end
		end
		if best then
			table.insert(rainBest, best)
		end
	end
	announceWaveResetBatch("CRATE RAIN!", rainBest)
end

function LassoRescueSystem.SpawnCustomCrate(biomeId: string, rarity: Types.AnimalRarity?, speciesId: string?, nearPos: Vector3?, forcedMutation: Types.AnimalMutation?, forcedSizeRatio: number?): boolean
	local biome = getBiomeDef(biomeId)
	local lastBiome = BiomeConfig[#BiomeConfig]
	local maxWorldZ = if lastBiome then (lastBiome.zEnd - 10) else biome.zEnd - 10
	local pos = if nearPos
		then Vector3.new(math.clamp(nearPos.X, -82, 82), math.max(0.2, nearPos.Y - 2), math.clamp(nearPos.Z, GameConfig.WORLD.SAFE_ZONE_Z_MAX + 12, maxWorldZ))
		else sampleBiomeCrateGroundPos(biome)
	local rec = spawnCrateAt(biome.id, pos, false, rarity, true, speciesId, forcedMutation, forcedSizeRatio)
	return rec ~= nil
end

local immediateResetInProgress = false

function LassoRescueSystem.TriggerImmediateWaveReset()
	if immediateResetInProgress then
		return
	end
	immediateResetInProgress = true
	task.spawn(function()
		clearFieldCratesForReset(true)
		local allSpawned: { WorldCrate } = {}
		for _, biome in ipairs(BiomeConfig) do
			local _, spawned = spawnSingleBiomeWaveBatch(biome, false, true)
			for _, c in ipairs(spawned) do
				table.insert(allSpawned, c)
			end
		end
		local openSec = computeWaveOpenSeconds()
		wavePhase = "OPEN"
		waveTotalSec = openSec
		waveEndsAt = os.time() + openSec
		broadcastWaveState()
		announceWaveResetBatch("ALL CRATES RESET!", allSpawned)
		immediateResetInProgress = false
	end)
end

function LassoRescueSystem.Init()
	local gw = Workspace:WaitForChild("GameWorld")
	local cratesFolder = gw:FindFirstChild("ActiveCrates")
	if cratesFolder then cratesFolder:Destroy() end
	cratesFolder = Instance.new("Folder")
	cratesFolder.Name = "ActiveCrates"
	cratesFolder.Parent = gw

	AdminService.RegisterCrateRainCallback(LassoRescueSystem.SpawnCrateRain)
	AdminService.RegisterWorldSpawnerCallback(function(bId, rar, spId, nearP, mut, szRatio)
		return LassoRescueSystem.SpawnCustomCrate(bId, rar, spId, nearP, mut, szRatio)
	end)
	AdminService.RegisterWaveResetCallback(LassoRescueSystem.TriggerImmediateWaveReset)
	AdminService.RegisterKillCleanupCallback(function(p, pos)
		LassoRescueSystem.CancelPull(p)
		LassoRescueSystem.DropPlayerCrates(p, pos)
	end)
	PlotService.RegisterPenDropHandler(LassoRescueSystem.TryDeliverToPen)

	-- Initial random biome-scoped crate wave spawned asynchronously so ServerBootstrap never delays PlayerAdded!
	wavePhase = "OPEN"
	waveTotalSec = 300
	waveEndsAt = os.time() + waveTotalSec
	broadcastWaveState()
	task.spawn(function()
		for _, biome in ipairs(BiomeConfig) do
			spawnSingleBiomeWaveBatch(biome, false, true)
		end
		waveTotalSec = computeWaveOpenSeconds()
		waveEndsAt = os.time() + waveTotalSec
		broadcastWaveState()
	end)

	Players.PlayerAdded:Connect(function(p)
		task.delay(1.0, function()
			if p.Parent then
				Remotes.Get("BiomeWaveSync"):FireClient(p, {
					phase = wavePhase,
					remainingSec = math.max(0, waveEndsAt - os.time()),
					totalSec = waveTotalSec,
					endsAt = waveEndsAt,
				})
			end
		end)
	end)

	-- Autonomous 4-8m Open Window & 20-40s Gate-Closed Random Respawn Wave Loop + Live Random Crate Spawns
	local nextLiveSpawnAt = os.clock() + 18
	local firstJoinAnnounced = false
	local pendingResetCrates: { WorldCrate } = {}
	local resetSpawningDone = true
	local preStreamedWaveEndsAt = 0
	local streamingReturnInFlight: { [number]: boolean } = {}

	local function safeTeleportToSafeZone(p: Player, destPos: Vector3, notifyMsg: string?)
		if streamingReturnInFlight[p.UserId] then
			return
		end
		streamingReturnInFlight[p.UserId] = true
		task.spawn(function()
			-- Pre-stream Safe Zone around destination BEFORE moving HRP so StreamingEnabled never pauses gameplay!
			pcall(function()
				p:RequestStreamAroundAsync(destPos, 2.5)
			end)
			if p.Parent then
				local char = p.Character
				local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
				if hrp and hrp:IsA("BasePart") and hrp.Position.Z > GameConfig.WORLD.SAFE_ZONE_Z_MAX - 2 then
					hrp.AssemblyLinearVelocity = Vector3.zero
					hrp.CFrame = CFrame.new(destPos)
					if notifyMsg then
						Remotes.Get("NotifyClient"):FireClient(p, notifyMsg, Color3.fromRGB(255, 206, 62))
					end
				end
			end
			streamingReturnInFlight[p.UserId] = nil
		end)
	end

	task.spawn(function()
		while true do
			task.wait(1)
			local rem = waveEndsAt - os.time()
			if wavePhase == "OPEN" then
				-- Pre-stream Safe Zone 5s before reset so players in far biomes never hit "Waiting until content loads"
				if rem <= 5 and rem > 0 and preStreamedWaveEndsAt ~= waveEndsAt then
					preStreamedWaveEndsAt = waveEndsAt
					for _, p in ipairs(Players:GetPlayers()) do
						local char = p.Character
						local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
						if hrp and hrp:IsA("BasePart") and hrp.Position.Z > GameConfig.WORLD.SAFE_ZONE_Z_MAX + 40 then
							task.spawn(function()
								pcall(function()
									p:RequestStreamAroundAsync(Vector3.new(0, 5, 134), 3.0)
								end)
							end)
						end
					end
				end
				-- On first wave after first player finishes loading, spawn or announce one fresh wild crate soon
				if not firstJoinAnnounced and #Players:GetPlayers() > 0 then
					firstJoinAnnounced = true
					nextLiveSpawnAt = math.min(nextLiveSpawnAt, os.clock() + 8)
				end
				if rem > 15 and os.clock() >= nextLiveSpawnAt then
					nextLiveSpawnAt = os.clock() + math.random(22, 35)
					local countsByBiome: { [string]: number } = {}
					local totalActive = 0
					for _, wc in pairs(worldCrates) do
						countsByBiome[wc.biomeId] = (countsByBiome[wc.biomeId] or 0) + 1
						totalActive += 1
					end
					local candidates: { Types.BiomeDefinition } = {}
					for _, b in ipairs(BiomeConfig) do
						local cur = countsByBiome[b.id] or 0
						local target = CRATES_PER_BIOME_WAVE[b.id] or 10
						if cur < target then
							table.insert(candidates, b)
						end
					end
					if #candidates == 0 and totalActive < 64 then
						for _, b in ipairs(BiomeConfig) do
							local cur = countsByBiome[b.id] or 0
							local target = CRATES_PER_BIOME_WAVE[b.id] or 10
							if cur < target + 2 then
								table.insert(candidates, b)
							end
						end
					end
					if #candidates > 0 then
						local picked = candidates[math.random(1, #candidates)]
						local pos = sampleBiomeCrateGroundPos(picked)
						local rec = spawnCrateAt(picked.id, pos, false, nil, false)
						if rec and GameConfig.GetRarityTier(rec.rarity) >= 5 then
							announceCrateSpawn(rec.rarity, rec.crateTitle, rec.biomeId, nil)
						end
					end
				end

				if rem <= 0 then
					local resetDur = math.random(20, 40)
					waveResetCounter += 1
					wavePhase = "RESETTING"
					waveTotalSec = resetDur
					waveEndsAt = os.time() + resetDur
					pendingResetCrates = {}
					resetSpawningDone = false
					broadcastWaveState()

					-- Safely bring players back inside Safe Zone; only auto-bank crates if already near the Safe Zone gate (prevents last-second deep-biome free-bank exploit!)
					for _, p in ipairs(Players:GetPlayers()) do
						LassoRescueSystem.CancelPull(p)
						local char = p.Character
						local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
						local pList = playerTowedCrates[p.UserId]
						if pList and #pList > 0 then
							local nearSafeGate = hrp ~= nil and hrp:IsA("BasePart") and hrp.Position.Z <= GameConfig.WORLD.SAFE_ZONE_Z_MAX + 45
							if nearSafeGate then
								LassoRescueSystem.TryDeliverToPen(p, true)
							else
								playerTowedCrates[p.UserId] = {}
								syncPlayerTowAttributes(p)
								Remotes.Get("NotifyClient"):FireClient(p, "Wave reset! Unbanked crate(s) deep in the biomes were lost.", Color3.fromRGB(255, 132, 92))
							end
						end
						PoacherAISystem.ClearBiomeAggro(p, nil)
						if hrp and hrp:IsA("BasePart") and hrp.Position.Z > GameConfig.WORLD.SAFE_ZONE_Z_MAX - 2 then
							safeTeleportToSafeZone(p, Vector3.new(math.random(-8, 8), 4.5, 134), "Gate closed for biome reset! Returning to Safe Zone...")
						end
					end

					-- Stagger clearing + random spawn in background so the gate's 1s countdown updates smoothly without replication spikes
					task.spawn(function()
						clearFieldCratesForReset(true)
						local stepWait = math.max(1.0, (resetDur - 6) / #BiomeConfig)
						for _, biome in ipairs(BiomeConfig) do
							task.wait(stepWait)
							local _, spawned = spawnSingleBiomeWaveBatch(biome, false, true)
							for _, c in ipairs(spawned) do
								table.insert(pendingResetCrates, c)
							end
						end
						resetSpawningDone = true
					end)
				else
					broadcastWaveState()
				end
			else
				-- Guard Safe Zone boundary while RESETTING
				for _, p in ipairs(Players:GetPlayers()) do
					local char = p.Character
					local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
					if hrp and hrp:IsA("BasePart") and hrp.Position.Z > GameConfig.WORLD.SAFE_ZONE_Z_MAX - 1 then
						safeTeleportToSafeZone(p, Vector3.new(math.clamp(hrp.Position.X, -80, 80), 4.5, 138), nil)
					end
				end

				if rem <= 0 and resetSpawningDone then
					local openSec = computeWaveOpenSeconds()
					wavePhase = "OPEN"
					waveTotalSec = openSec
					waveEndsAt = os.time() + openSec
					nextLiveSpawnAt = os.clock() + math.random(22, 35)
					broadcastWaveState()
					announceWaveResetBatch("ALL CRATES RESET!", pendingResetCrates)
					pendingResetCrates = {}
				else
					broadcastWaveState()
				end
			end
		end
	end)

	PoacherAISystem.OnPlayerCaught(function(player, catchPos)
		LassoRescueSystem.CancelPull(player)
		LassoRescueSystem.DropPlayerCrates(player, catchPos)
	end)

	Remotes.Get("RequestStartPull").OnServerEvent:Connect(function(player, crateId)
		if typeof(crateId) == "string" then
			LassoRescueSystem.StartPull(player, crateId)
		end
	end)

	Remotes.Get("RequestCancelPull").OnServerEvent:Connect(function(player)
		LassoRescueSystem.CancelPull(player)
	end)

	Remotes.Get("LassoTapBoost").OnServerEvent:Connect(function(player)
		local cid = playerPullingCrateId[player.UserId]
		if not cid then return end
		local crate = worldCrates[cid]
		if not crate or crate.isExtracted or crate.isTaken then return end
		local now = os.clock()
		if player:GetAttribute("FrozenByAdmin") == true or (tonumber(player:GetAttribute("StunnedUntil")) or 0) > now then
			return
		end
		local char = player.Character
		local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
		local root = if char then char:FindFirstChild("HumanoidRootPart") else nil
		local cRoot = crate.model.PrimaryPart
		if not root or not root:IsA("BasePart") or not cRoot or not hum or hum.Health <= 0 then
			return
		end
		local pwr, maxRange = computePlayerPullPower(player)
		if (root.Position - cRoot.Position).Magnitude > maxRange + 10 then
			LassoRescueSystem.CancelPull(player)
			return
		end
		local lastTap = crate.pullers[player.UserId] or 0
		if now - lastTap >= 0.08 then
			crate.pullers[player.UserId] = now
			if not crate.pullStartedAt then
				crate.pullStartedAt = now
			end
			local effRes = math.max(1, crate.resistance * AdminService.GetResistanceMultiplier())
			local ratio = pwr / effRes
			local tapGain = if AdminService.HasInstantPull(player)
				then 1.0
				elseif ratio >= 0.45 then math.clamp(0.11 + math.min(ratio, 3.0) * 0.05, 0.11, 0.25)
				else math.clamp(0.025 + ratio * 0.08, 0.025, 0.06)
			crate.progress = math.min(1, crate.progress + tapGain)
			if crate.progress >= 0.05 then
				crate.hadPeakProgress = true
			end
		end
	end)

	Remotes.Get("GrabExtractedCrate").OnServerEvent:Connect(function(player, crateId)
		if typeof(crateId) == "string" then
			LassoRescueSystem.GrabExtractedCrate(player, crateId)
		end
	end)

	Remotes.Get("DropCarriedCrate").OnServerEvent:Connect(function(player)
		local uid = player.UserId
		local nowClk = os.clock()
		if nowClk - (lastDropCrateAt[uid] or 0) < 0.35 then
			return
		end
		lastDropCrateAt[uid] = nowClk

		local list = playerTowedCrates[uid]
		if not list or #list == 0 then
			return
		end
		if player:GetAttribute("FrozenByAdmin") == true or (tonumber(player:GetAttribute("StunnedUntil")) or 0) > nowClk then
			return
		end
		local char = player.Character
		local root = if char then char:FindFirstChild("HumanoidRootPart") else nil
		if not root or not root:IsA("BasePart") then
			return
		end
		local dropOrigin = root.Position
		for _, rec in ipairs(list) do
			if not isWithinAntiTeleportEnvelope(player, dropOrigin, rec, nowClk) then
				-- Confiscate carried crates & return them to original biome spawn if teleported before dropping
				playerTowedCrates[uid] = {}
				syncPlayerTowAttributes(player)
				PoacherAISystem.ClearBiomeAggro(player, nil)
				if wavePhase == "OPEN" then
					for _, r in ipairs(list) do
						spawnCrateAt(r.biomeId, r.originSpawnPos, r.isOnboarding, r.rarity, false, r.speciesId, r.customMutation, r.customSizeRatio)
					end
				end
				AdminService.LogSecurityEvent("Security", player.Name, "Rejected crate drop (speed/teleport anomaly)")
				Remotes.Get("NotifyClient"):FireClient(player, "Drop rejected (movement speed anomaly)!", Color3.fromRGB(255, 84, 84))
				return
			end
		end
		LassoRescueSystem.DropPlayerCrates(player, dropOrigin)
		PoacherAISystem.ClearBiomeAggro(player, nil)
		Remotes.Get("NotifyClient"):FireClient(player, "Dropped carried crate(s)!", Color3.fromRGB(255, 214, 72))
	end)

	Remotes.Get("DeliverCrateToPen").OnServerEvent:Connect(function(player)
		LassoRescueSystem.TryDeliverToPen(player)
	end)

	-- Server-authoritative Tug-of-War Pull Tick (Tap to gain, slips & fails if Lasso is too weak!)
	RunService.Heartbeat:Connect(function(dt: number)
		local resMult = AdminService.GetResistanceMultiplier()
		local nowClk = os.clock()

		for _, crate in pairs(worldCrates) do
			if crate.isExtracted and not crate.isTaken and crate.extractedAt and (nowClk - crate.extractedAt) > 35 then
				crate.isExtracted = false
				crate.extractedAt = nil
				crate.progress = 0
				crate.pullStartedAt = nil
				crate.hadPeakProgress = false
				crate.model:PivotTo(CFrame.new(crate.spawnPos))
				crate.lassoPrompt.Enabled = true
				crate.grabPrompt.Enabled = false
				crate.billboardLabel.Text = crate.rarity
				crate.billboardLabel.TextColor3 = GameConfig.RARITY_COLORS[crate.rarity] or Color3.new(1, 1, 1)
			elseif not crate.isTaken and not crate.isExtracted then
				local totalPower = 0
				local pullerCount = 0
				local latestTap = 0
				local validPullers: { Player } = {}

				for uid, tapTime in pairs(crate.pullers) do
					local p = Players:GetPlayerByUserId(uid)
					local char = if p then p.Character else nil
					local root = if char then char:FindFirstChild("HumanoidRootPart") else nil
					local cRoot = crate.model.PrimaryPart
					if p and root and root:IsA("BasePart") and cRoot then
						local pwr, maxR = computePlayerPullPower(p)
						if (root.Position - cRoot.Position).Magnitude <= maxR + 10 then
							totalPower += pwr
							pullerCount += 1
							if tapTime > latestTap then latestTap = tapTime end
							table.insert(validPullers, p)
						else
							LassoRescueSystem.CancelPull(p)
						end
					elseif p then
						LassoRescueSystem.CancelPull(p)
					end
				end

				if pullerCount > 0 then
					if pullerCount > 1 then
						totalPower *= 1.25 -- Co-op Dual Lasso bonus
					end
					if not crate.pullStartedAt then
						crate.pullStartedAt = nowClk
					end
					local effectiveResistance = math.max(1, crate.resistance * resMult)
					local ratio = totalPower / effectiveResistance
					local hasInstant = false
					for _, p in ipairs(validPullers) do
						if AdminService.HasInstantPull(p) then
							hasInstant = true
							crate.progress = 1
							break
						end
					end

					local isTooWeak = (not hasInstant) and (ratio < 0.45)
					if not hasInstant then
						local idleAfterTap = nowClk - math.max(latestTap, crate.pullStartedAt or nowClk)
						if isTooWeak then
							if idleAfterTap > 0.14 or crate.progress > 0 then
								local drainRate = math.clamp(0.28 + (0.45 - ratio) * 0.48, 0.28, 0.56)
								crate.progress = math.max(0, crate.progress - drainRate * dt)
							end
						elseif idleAfterTap > 0.25 and crate.progress > 0 then
							crate.progress = math.max(0, crate.progress - 0.15 * dt)
						end
					end

					local elapsed = nowClk - (crate.pullStartedAt or nowClk)
					local timedOutTooWeak = isTooWeak and elapsed >= 4.2 and crate.progress < 0.99
					local slippedToZero = crate.hadPeakProgress and crate.progress <= 0.005 and elapsed >= 1.2
					local abandonedEmpty = elapsed >= 5.5 and crate.progress <= 0.01

					if timedOutTooWeak or slippedToZero or abandonedEmpty then
						-- Fail tug-of-war: progress drops, rope snaps back!
						crate.progress = 0
						crate.pullStartedAt = nil
						crate.hadPeakProgress = false
						crate.lastSyncAt = nil
						crate.lastSentProgress = nil
						crate.model:PivotTo(CFrame.new(crate.spawnPos))
						for _, p in ipairs(validPullers) do
							playerPullingCrateId[p.UserId] = nil
							crate.pullers[p.UserId] = nil
							Remotes.Get("PullProgressSync"):FireClient(p, {
								active = false,
								failed = true,
								tooWeak = isTooWeak,
							})
							Remotes.Get("NotifyClient"):FireClient(
								p,
								if isTooWeak then "Lasso too weak! Progress slipped — Upgrade your Lasso!" else "Crate slipped away! Keep tapping faster!",
								Color3.fromRGB(255, 92, 92)
							)
						end
						table.clear(crate.pullers)
					else
						-- Throttle server PivotTo & PullProgressSync replication to ~20 Hz (or immediate on >=2.5% jump / completion)
						local lastSync = crate.lastSyncAt or 0
						local lastSent = crate.lastSentProgress or -1
						local progDelta = math.abs(crate.progress - lastSent)
						if crate.progress >= 1 or (nowClk - lastSync) >= 0.05 or progDelta >= 0.025 then
							crate.lastSyncAt = nowClk
							crate.lastSentProgress = crate.progress
							local liftY = crate.progress * 2.4
							crate.model:PivotTo(CFrame.new(crate.spawnPos + Vector3.new(0, liftY, 0)))

							local cratePos = (crate.model.PrimaryPart :: BasePart).Position
							for _, p in ipairs(validPullers) do
								Remotes.Get("PullProgressSync"):FireClient(p, {
									active = true,
									crateId = crate.id,
									progress = crate.progress,
									rarity = crate.rarity,
									tooWeak = isTooWeak,
									cratePos = cratePos,
								})
							end
						end

						if crate.progress >= 1 then
							crate.lastSyncAt = nil
							crate.lastSentProgress = nil
							LassoRescueSystem.CompletePull(crate)
						end
					end
				end
			end
		end

		-- Auto-store carried crates on Safe Zone entry + track per-player speed allowance + anti-flyhack altitude guard
		local gw = Workspace:FindFirstChild("GameWorld")
		local biomesFolder = if gw then gw:FindFirstChild("Biomes") else nil
		for uid, list in pairs(playerTowedCrates) do
			if #list > 0 then
				local p = Players:GetPlayerByUserId(uid)
				local char = if p then p.Character else nil
				local root = if char then char:FindFirstChild("HumanoidRootPart") else nil
				if p and root and root:IsA("BasePart") then
					local curAllow = computePlayerCurrentSpeedAllowance(p)
					for _, rec in ipairs(list) do
						if curAllow > (rec.peakAllowedSpeed or 0) then
							rec.peakAllowedSpeed = curAllow
						end
					end
					if root.Position.Z <= GameConfig.WORLD.SAFE_ZONE_Z_MAX - 2 then
						flyViolationAccum[uid] = nil
						LassoRescueSystem.TryDeliverToPen(p)
					elseif
						root.Position.Z > GameConfig.WORLD.SAFE_ZONE_Z_MAX + 4
						and not AdminService.HasGodMode(p)
						and not AdminService.HasInstantPull(p)
						and p:GetAttribute("AdminSuperSpeed") ~= true
						and (nowClk - (lastFlyCheckAt[uid] or 0)) >= 0.25
					then
						local checkDt = math.min(0.6, nowClk - (lastFlyCheckAt[uid] or nowClk))
						lastFlyCheckAt[uid] = nowClk
						local rayTargets: { Instance } = { Workspace.Terrain }
						if biomesFolder then
							table.insert(rayTargets, biomesFolder)
						end
						biomeGroundRayParams.FilterDescendantsInstances = rayTargets
						local hit = Workspace:Raycast(root.Position, Vector3.new(0, -140, 0), biomeGroundRayParams)
						local isFlying = if hit then ((root.Position.Y - hit.Position.Y) > 26) else (root.Position.Y > 48)
						if isFlying then
							local nextAccum = (flyViolationAccum[uid] or 0) + math.max(0.25, checkDt)
							flyViolationAccum[uid] = nextAccum
							if nextAccum >= 1.5 then
								flyViolationAccum[uid] = nil
								local confiscated = list
								playerTowedCrates[uid] = {}
								syncPlayerTowAttributes(p)
								PoacherAISystem.ClearBiomeAggro(p, nil)
								if wavePhase == "OPEN" then
									for _, r in ipairs(confiscated) do
										spawnCrateAt(r.biomeId, r.originSpawnPos, r.isOnboarding, r.rarity, false, r.speciesId, r.customMutation, r.customSizeRatio)
									end
								end
								AdminService.LogSecurityEvent("Security", p.Name, "Confiscated crate (flyhack/altitude anomaly)")
								Remotes.Get("NotifyClient"):FireClient(p, "Carried crate confiscated (altitude/flight anomaly detected)!", Color3.fromRGB(255, 84, 84))
							end
						else
							flyViolationAccum[uid] = 0
						end
					end
				end
			else
				flyViolationAccum[uid] = nil
			end
		end
	end)

	Players.PlayerRemoving:Connect(function(player)
		LassoRescueSystem.CancelPull(player)
		local list = playerTowedCrates[player.UserId]
		if list and ReplicatedStorage:GetAttribute("ServerShuttingDown") ~= true then
			for _, rec in ipairs(list) do
				spawnCrateAt(rec.biomeId, rec.originSpawnPos, rec.isOnboarding, nil, true)
			end
		end
		playerTowedCrates[player.UserId] = nil
		deliveringUsers[player.UserId] = nil
		lastFullNotifyAt[player.UserId] = nil
		lastDropCrateAt[player.UserId] = nil
		flyViolationAccum[player.UserId] = nil
		lastFlyCheckAt[player.UserId] = nil
	end)
end

return LassoRescueSystem
