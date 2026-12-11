--!strict
-- HatchCinematicController.luau
-- Isolated Magical Sanctuary Pet Reveal Cinematic System (Mythic+, Toggleable in Settings).
-- Uses a reusable client-only open-air Magical Sanctuary stage isolated from cages to prevent
-- pet occlusion, with rarity roulette, tier-based reveal VFX, smooth RenderStepped camera,
-- animated letterbox bars, Skip / Continue controls, respawn safety, and zero duplicate ownership.

local ContentProvider = game:GetService("ContentProvider")
local Debris = game:GetService("Debris")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Config = ReplicatedStorage:WaitForChild("Config")
local Modules = ReplicatedStorage:WaitForChild("Modules")

local GameConfig = require(Config:WaitForChild("GameConfig"))
local AnimalConfig = require(Config:WaitForChild("AnimalConfig"))
local RewardConfig = require(Config:WaitForChild("RewardConfig"))
local SoundConfig = require(Config:WaitForChild("SoundConfig"))
local AnimalVisualBuilder = require(Modules:WaitForChild("AnimalVisualBuilder"))
local VoxelPets = require(Modules:WaitForChild("VoxelPets"))
local RarityEffects = require(Modules:WaitForChild("RarityEffects"))
local FormatUtil = require(Modules:WaitForChild("FormatUtil"))
local PetRevealArenaBuilder = require(Modules:WaitForChild("PetRevealArenaBuilder"))

local localPlayer = Players.LocalPlayer

local HatchCinematicController = {}

export type EffectStyle =
	"whiteGlow"
	| "greenParticles"
	| "blueEnergy"
	| "purpleAura"
	| "goldBurst"
	| "redLightning"
	| "cosmicVortex"
	| "divineRays"
	| "infinityDistortion"
	| "singularityHole"
	| "primordialFire"

export type TierProfile = {
	effectStyle: EffectStyle,
	crateDur: number,
	rouletteDur: number,
	revealHoldDur: number,
	rouletteSteps: number,
	primary: Color3,
	secondary: Color3,
	fovPeak: number,
}

export type HatchRevealRequest = {
	baseCF: CFrame,
	rarity: string,
	biomeId: string,
	sizeScale: number?,
	speciesId: string,
	mutation: string?,
	sizeRatio: number?,
	weightKg: number?,
	oddsDenom: number?,
	openerPlayer: Player?,
	isLocalOpener: boolean,
	lowVFX: boolean,
	hatchCutsceneEnabled: boolean?,
	playerGui: PlayerGui?,
	variant: number?,
	onComplete: (() -> ())?,
}

-- High-altitude open-air isolated stage so cages/players never occlude camera or subject
local STAGE_ORIGIN = Vector3.new(0, 720, -900)
local PEDESTAL_TOP_REL_Y = PetRevealArenaBuilder.PEDESTAL_TOP_REL_Y
local STAGE_MODEL_NAME = "ClientCinematicStage"
local GUI_NAME = "HatchCinematicGui"

local TIER_PROFILES: { [string]: TierProfile } = {
	Common = {
		effectStyle = "whiteGlow",
		crateDur = 0.70,
		rouletteDur = 1.05,
		revealHoldDur = 2.60,
		rouletteSteps = 12,
		primary = Color3.fromRGB(232, 238, 245),
		secondary = Color3.fromRGB(255, 255, 255),
		fovPeak = 52,
	},
	Uncommon = {
		effectStyle = "greenParticles",
		crateDur = 0.75,
		rouletteDur = 1.15,
		revealHoldDur = 2.80,
		rouletteSteps = 13,
		primary = Color3.fromRGB(78, 224, 118),
		secondary = Color3.fromRGB(186, 255, 198),
		fovPeak = 52,
	},
	Rare = {
		effectStyle = "blueEnergy",
		crateDur = 0.80,
		rouletteDur = 1.25,
		revealHoldDur = 3.00,
		rouletteSteps = 14,
		primary = Color3.fromRGB(64, 174, 255),
		secondary = Color3.fromRGB(168, 234, 255),
		fovPeak = 53,
	},
	Epic = {
		effectStyle = "purpleAura",
		crateDur = 0.85,
		rouletteDur = 1.35,
		revealHoldDur = 3.20,
		rouletteSteps = 15,
		primary = Color3.fromRGB(182, 86, 255),
		secondary = Color3.fromRGB(234, 168, 255),
		fovPeak = 53,
	},
	Legendary = {
		effectStyle = "goldBurst",
		crateDur = 0.90,
		rouletteDur = 1.45,
		revealHoldDur = 3.40,
		rouletteSteps = 16,
		primary = Color3.fromRGB(255, 198, 46),
		secondary = Color3.fromRGB(255, 244, 152),
		fovPeak = 54,
	},
	Mythic = {
		effectStyle = "redLightning",
		crateDur = 0.90,
		rouletteDur = 1.45,
		revealHoldDur = 5.20,
		rouletteSteps = 16,
		primary = Color3.fromRGB(255, 62, 108),
		secondary = Color3.fromRGB(255, 178, 196),
		fovPeak = 55,
	},
	Cosmic = {
		effectStyle = "cosmicVortex",
		crateDur = 1.02,
		rouletteDur = 1.62,
		revealHoldDur = 5.60,
		rouletteSteps = 18,
		primary = Color3.fromRGB(118, 92, 255),
		secondary = Color3.fromRGB(64, 224, 255),
		fovPeak = 56,
	},
	Secret = {
		effectStyle = "cosmicVortex",
		crateDur = 1.08,
		rouletteDur = 1.70,
		revealHoldDur = 5.80,
		rouletteSteps = 19,
		primary = Color3.fromRGB(32, 234, 198),
		secondary = Color3.fromRGB(128, 255, 242),
		fovPeak = 56,
	},
	Eternal = {
		effectStyle = "divineRays",
		crateDur = 1.14,
		rouletteDur = 1.78,
		revealHoldDur = 6.00,
		rouletteSteps = 20,
		primary = Color3.fromRGB(255, 218, 98),
		secondary = Color3.fromRGB(255, 148, 52),
		fovPeak = 56,
	},
	Divine = {
		effectStyle = "divineRays",
		crateDur = 1.20,
		rouletteDur = 1.88,
		revealHoldDur = 6.20,
		rouletteSteps = 21,
		primary = Color3.fromRGB(255, 248, 206),
		secondary = Color3.fromRGB(255, 204, 86),
		fovPeak = 57,
	},
	Infinity = {
		effectStyle = "infinityDistortion",
		crateDur = 1.26,
		rouletteDur = 1.98,
		revealHoldDur = 6.40,
		rouletteSteps = 22,
		primary = Color3.fromRGB(68, 202, 255),
		secondary = Color3.fromRGB(224, 248, 255),
		fovPeak = 58,
	},
	Astral = {
		effectStyle = "infinityDistortion",
		crateDur = 1.30,
		rouletteDur = 2.05,
		revealHoldDur = 6.50,
		rouletteSteps = 22,
		primary = Color3.fromRGB(186, 128, 255),
		secondary = Color3.fromRGB(92, 186, 255),
		fovPeak = 58,
	},
	Omega = {
		effectStyle = "singularityHole",
		crateDur = 1.34,
		rouletteDur = 2.15,
		revealHoldDur = 6.60,
		rouletteSteps = 23,
		primary = Color3.fromRGB(255, 58, 92),
		secondary = Color3.fromRGB(255, 168, 62),
		fovPeak = 59,
	},
	Singularity = {
		effectStyle = "singularityHole",
		crateDur = 1.40,
		rouletteDur = 2.25,
		revealHoldDur = 6.80,
		rouletteSteps = 24,
		primary = Color3.fromRGB(142, 62, 255),
		secondary = Color3.fromRGB(24, 218, 255),
		fovPeak = 60,
	},
	Primordial = {
		effectStyle = "primordialFire",
		crateDur = 1.48,
		rouletteDur = 2.40,
		revealHoldDur = 7.20,
		rouletteSteps = 26,
		primary = Color3.fromRGB(255, 152, 44),
		secondary = Color3.fromRGB(255, 56, 198),
		fovPeak = 62,
	},
}

local isPlaying = false
local queue: { HatchRevealRequest } = {}

function HatchCinematicController.GetTierProfile(rarity: string): TierProfile
	return TIER_PROFILES[rarity] or TIER_PROFILES.Mythic
end

function HatchCinematicController.IsPlaying(): boolean
	return isPlaying
end

type ReelThumbTemplate = {
	model: Model,
	centerOffset: Vector3,
	dist: number,
}

type ReelCardSpec = {
	title: string,
	subTitle: string,
	speciesId: string,
	mutation: string,
	color: Color3,
	readoutText: string,
}

type HeroPetState = {
	model: Model,
	isVoxel: boolean,
	animMode: string,
	scaleUsed: number,
	petHeight: number,
	orbitBaseDist: number,
	heroCloseDist: number,
	petHoverBaseY: number,
}

local function getSpeciesPoolForTier(rarity: string, actualSpeciesId: string): { any }
	local pool: { any } = {}
	local seen: { [string]: boolean } = {}
	local actualSpec = AnimalConfig.GetById(actualSpeciesId)
	if actualSpec then
		seen[actualSpec.id] = true
		table.insert(pool, actualSpec)
	end
	for _, sp in ipairs(AnimalConfig.ALL) do
		if sp.rarity == rarity and not seen[sp.id] then
			seen[sp.id] = true
			table.insert(pool, sp)
		end
	end
	if #pool < 3 then
		local reqTier = GameConfig.GetRarityTier(rarity)
		local others: { { spec: any, diff: number } } = {}
		for _, sp in ipairs(AnimalConfig.ALL) do
			if not seen[sp.id] then
				table.insert(others, {
					spec = sp,
					diff = math.abs(GameConfig.GetRarityTier(sp.rarity) - reqTier),
				})
			end
		end
		table.sort(others, function(a, b)
			if a.diff ~= b.diff then
				return a.diff < b.diff
			end
			return a.spec.indexNumber < b.spec.indexNumber
		end)
		for _, item in ipairs(others) do
			table.insert(pool, item.spec)
			if #pool >= 4 then
				break
			end
		end
	end
	return pool
end

local function buildReelThumbTemplate(speciesId: string, mutation: string): ReelThumbTemplate?
	local ok, m = pcall(function()
		return AnimalVisualBuilder.BuildViewportAnimalClone(speciesId, mutation :: any)
	end)
	if not ok or not m or not m:IsA("Model") then
		return nil
	end
	local center, sz = AnimalVisualBuilder.ComputeVisibleBounds(m, true)
	local maxDim = math.max(sz.X, sz.Y, sz.Z, 1.0)
	return {
		model = m,
		centerOffset = -center,
		dist = maxDim * 1.38,
	}
end

local function populateReelCardViewport(holder: Frame, tpl: ReelThumbTemplate?)
	if not tpl then
		return
	end
	local vp = Instance.new("ViewportFrame")
	vp.Size = UDim2.fromScale(1, 1)
	vp.BackgroundTransparency = 1
	vp.Interactable = false
	vp.Ambient = Color3.fromRGB(210, 218, 232)
	vp.LightColor = Color3.fromRGB(255, 252, 244)
	vp.LightDirection = Vector3.new(-1, -1, -1)
	vp.ZIndex = holder.ZIndex
	vp.Parent = holder

	local wm = Instance.new("WorldModel")
	wm.Parent = vp

	local clone = tpl.model:Clone()
	clone.Parent = wm
	AnimalVisualBuilder.FrameViewportCamera(vp, clone, {
		fov = 30,
		yawDeg = 30,
		pitchDeg = 16,
		fill = 0.93,
	})
end

local function applySilhouetteStyle(model: Model, rimCol: Color3)
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanTouch = false
			d.CanQuery = false
			d.CastShadow = false
			if d.Transparency < 0.99 then
				d.Color = Color3.fromRGB(12, 16, 30)
				d.Material = Enum.Material.SmoothPlastic
				d.Transparency = 0.06
			end
		elseif
			d:IsA("JointInstance")
			or d:IsA("WeldConstraint")
			or d:IsA("Decal")
			or d:IsA("Texture")
			or d:IsA("ParticleEmitter")
			or d:IsA("Beam")
			or d:IsA("Trail")
			or d:IsA("PointLight")
			or d:IsA("SurfaceLight")
			or d:IsA("SpotLight")
			or d:IsA("Sparkles")
			or d:IsA("Fire")
			or d:IsA("Smoke")
			or d:IsA("Highlight")
		then
			d:Destroy()
		end
	end
	local hl = Instance.new("Highlight")
	hl.Name = "SilhouetteHighlight"
	hl.DepthMode = Enum.HighlightDepthMode.Occluded
	hl.FillColor = Color3.fromRGB(10, 14, 28)
	hl.FillTransparency = 0.08
	hl.OutlineColor = rimCol:Lerp(Color3.new(1, 1, 1), 0.36)
	hl.OutlineTransparency = 0
	hl.Parent = model
end

local function spawnLiveHeroPet(
	stage: Model,
	speciesId: string,
	buildScale: number,
	mutation: string,
	animElapsed: number,
	pedestalBasePos: Vector3,
	forcedScale: number?
): HeroPetState
	local mutArg = mutation :: any
	local chosenScale = forcedScale or buildScale
	local clonedPet = AnimalVisualBuilder.BuildAnimalModel(speciesId, chosenScale, mutArg, false)
	if not forcedScale then
		local _, rawSz = clonedPet:GetBoundingBox()
		local rawMax = math.max(rawSz.X, rawSz.Y, rawSz.Z)
		if rawMax > 7.0 or rawMax < 2.8 then
			local targetMax = math.clamp(rawMax, 2.8, 7.0)
			chosenScale = math.clamp(buildScale * (targetMax / math.max(0.5, rawMax)), 0.42, 2.2)
			clonedPet:Destroy()
			clonedPet = AnimalVisualBuilder.BuildAnimalModel(speciesId, chosenScale, mutArg, false)
		end
	end
	clonedPet.Name = "CinematicRevealPetClone"
	clonedPet.Parent = stage

	local isVoxel = (clonedPet:GetAttribute("VoxelRig") == true)
	local archetype = tostring(clonedPet:GetAttribute("Archetype") or "")
	local isBlenderSpecies = (clonedPet:GetAttribute("IsBlenderMesh") == true)
		or speciesId == "AncientCelestialGuardian"
		or speciesId == "AbyssalShark"
		or speciesId == "CrystalWolf"
	local animMode: string = if isBlenderSpecies
		then "Spawn"
		elseif (archetype == "WingedDrake" or archetype == "EasternSerpent" or archetype == "AquaticPlesiosaur") then "Fly"
		else "Idle"
	if isVoxel then
		VoxelPets.StepRig(clonedPet, animMode :: any, animElapsed, 0)
	end

	local _, petBoxSz = clonedPet:GetBoundingBox()
	local footBotRel, topRelY = AnimalVisualBuilder.GetModelVerticalBounds(clonedPet)
	local petHeight = math.max(2.6, topRelY - footBotRel)
	local baseRadius = math.max(petBoxSz.X, petBoxSz.Y, petBoxSz.Z) * 1.55 + 5.2
	local orbitBaseDist = math.clamp(baseRadius, 10.6, 12.6)
	local heroCloseDist = math.clamp(orbitBaseDist * 0.72, 7.4, 9.6)
	local petHoverBaseY = pedestalBasePos.Y + 0.92 - footBotRel
	local bob = math.sin(animElapsed * 2.6) * 0.22
	local swayTilt = if isVoxel then 0 else math.sin(animElapsed * 2.8) * 0.05
	clonedPet:PivotTo(CFrame.new(STAGE_ORIGIN.X, petHoverBaseY + bob, STAGE_ORIGIN.Z) * CFrame.Angles(0, math.rad(175) + animElapsed * 0.42, swayTilt))

	return {
		model = clonedPet,
		isVoxel = isVoxel,
		animMode = animMode,
		scaleUsed = chosenScale,
		petHeight = petHeight,
		orbitBaseDist = orbitBaseDist,
		heroCloseDist = heroCloseDist,
		petHoverBaseY = petHoverBaseY,
	}
end

-- ============================================================================
-- ISOLATED MAGICAL SANCTUARY REVEAL STAGE BUILDER
-- ============================================================================
local function makeStagePart(
	name: string,
	size: Vector3,
	cf: CFrame,
	col: Color3,
	mat: Enum.Material?,
	parent: Instance,
	shape: Enum.PartType?,
	trans: number?,
	castShadow: boolean?
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = col
	p.Material = mat or Enum.Material.SmoothPlastic
	if shape then
		p.Shape = shape
	end
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = if castShadow ~= nil then castShadow else false
	p.Transparency = trans or 0
	p.Parent = parent
	return p
end

function HatchCinematicController.EnsureStage(useImported: boolean?): Model
	local wantsImported = useImported ~= false and PetRevealArenaBuilder.FindImportedStage() ~= nil
	local existing = Workspace:FindFirstChild(STAGE_MODEL_NAME)
	if existing and existing:IsA("Model")
		and existing:GetAttribute("ArenaVersion") == PetRevealArenaBuilder.ARENA_VERSION
		and (existing:FindFirstChild("BlenderHatchStage") ~= nil) == wantsImported then
		return existing
	end
	if existing then
		existing:Destroy()
	end

	local prefabs = ReplicatedStorage:FindFirstChild("Prefabs")
	local template = if prefabs then prefabs:FindFirstChild(PetRevealArenaBuilder.PREFAB_NAME) else nil
	local stage: Model
	if template and template:IsA("Model") and template:GetAttribute("ArenaVersion") == PetRevealArenaBuilder.ARENA_VERSION then
		stage = template:Clone()
	else
		stage = PetRevealArenaBuilder.BuildArenaModel(CFrame.new(0, 0, 0))
	end
	stage.Name = STAGE_MODEL_NAME
	stage:SetAttribute("ArenaVersion", PetRevealArenaBuilder.ARENA_VERSION)
	if wantsImported then
		PetRevealArenaBuilder.AttachImportedStage(stage)
	end
	stage:PivotTo(CFrame.new(STAGE_ORIGIN))
	PetRevealArenaBuilder.ApplyAtmosphere(stage, "Mythic", false, false)
	stage.Parent = Workspace
	return stage
end

local preloadTemplate: Model? = nil
local preloadState = "Idle"
local preloadEndedAt = 0

local function startStagePreload(template: Model)
	if preloadTemplate == template and (preloadState ~= "Failed" or os.clock() - preloadEndedAt < 10) then
		return
	end
	preloadTemplate = template
	preloadState = "Loading"
	task.spawn(function()
		local assets: { string } = {}
		local seen: { [string]: boolean } = {}
		local function add(id: string)
			if id ~= "" and not seen[id] then
				seen[id] = true
				table.insert(assets, id)
			end
		end
		for _, inst in template:GetDescendants() do
			if inst:IsA("MeshPart") then
				add(inst.MeshId)
				add(inst.TextureID)
			end
		end
		-- SurfaceAppearance texture packs are streamed separately. Request the shared source map as well.
		local sharedTexture = template:GetAttribute("HatchStageTexture")
		if type(sharedTexture) == "string" then add(sharedTexture) end
		local failed = false
		local ok = pcall(function()
			ContentProvider:PreloadAsync(assets, function(_, status)
				if status ~= Enum.AssetFetchStatus.Success then failed = true end
			end)
		end)
		if preloadTemplate ~= template then return end
		preloadEndedAt = os.clock()
		preloadState = if ok and not failed and #assets > 0 then "Ready" else "Failed"
		if preloadState == "Ready" and not isPlaying and PetRevealArenaBuilder.FindImportedStage() == template then
			HatchCinematicController.EnsureStage(true)
		end
	end)
end

task.defer(function()
	local prefabs = ReplicatedStorage:WaitForChild("Prefabs", 12)
	if prefabs then
		prefabs:WaitForChild("BlenderHatchStage", 8)
	end
	local template = PetRevealArenaBuilder.FindImportedStage()
	if template then startStagePreload(template) end
end)

local function importedStageReadyForReveal(): boolean
	local template = PetRevealArenaBuilder.FindImportedStage()
	if not template then return false end
	startStagePreload(template)
	local deadline = os.clock() + 2.25
	while preloadTemplate == template and preloadState == "Loading" and os.clock() < deadline do
		RunService.Heartbeat:Wait()
	end
	-- A slow or failed download uses the built-in stage for this reveal.
	return preloadTemplate == template and preloadState == "Ready"
end

function HatchCinematicController.DestroyStage()
	local existing = Workspace:FindFirstChild(STAGE_MODEL_NAME)
	if existing then
		existing:Destroy()
	end
end

-- ============================================================================
-- AUDIO HELPER (Respects SoundGroup & Supports Skip Cancellation)
-- ============================================================================
local playSFX = require(script.Parent.GameplaySFX).Play

-- ============================================================================
-- TIER-SPECIFIC REVEAL EFFECTS (11 Distinct Visual Tiers)
-- ============================================================================
local function spawnRingWave(
	parent: Instance,
	origin: Vector3,
	startDiam: number,
	endDiam: number,
	thick: number,
	col: Color3,
	dur: number,
	tilt: CFrame?
)
	local rCF = CFrame.new(origin) * (tilt or CFrame.new()) * CFrame.Angles(0, 0, math.rad(90))
	local ring = makeStagePart("WaveRing", Vector3.new(thick, startDiam, startDiam), rCF, col, Enum.Material.Neon, parent, Enum.PartType.Cylinder, 0.15)
	TweenService:Create(ring, TweenInfo.new(dur, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(math.max(0.06, thick * 0.4), endDiam, endDiam),
		Transparency = 1,
	}):Play()
	Debris:AddItem(ring, dur + 0.08)
end

local function spawnRadialBurst(
	parent: Instance,
	pos: Vector3,
	colA: Color3,
	colB: Color3,
	count: number,
	spdMin: number,
	spdMax: number,
	sizePeak: number
)
	local host = makeStagePart("BurstHost", Vector3.new(0.4, 0.4, 0.4), CFrame.new(pos), colA, nil, parent, nil, 1)
	local pe = Instance.new("ParticleEmitter")
	pe.Color = ColorSequence.new(colA, colB)
	pe.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, sizePeak * 0.35),
		NumberSequenceKeypoint.new(0.25, sizePeak),
		NumberSequenceKeypoint.new(1, 0),
	})
	pe.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.08),
		NumberSequenceKeypoint.new(0.8, 0.35),
		NumberSequenceKeypoint.new(1, 1),
	})
	pe.Lifetime = NumberRange.new(0.55, 1.05)
	pe.Speed = NumberRange.new(spdMin, spdMax)
	pe.SpreadAngle = Vector2.new(110, 110)
	pe.Acceleration = Vector3.new(0, -10, 0)
	pe.LightEmission = 0.85
	pe.Rate = 0
	pe.Parent = host
	pe:Emit(count)
end

local function spawnTierRevealEffects(
	style: EffectStyle,
	pedestalPos: Vector3,
	primaryCol: Color3,
	secondaryCol: Color3,
	lowVFX: boolean,
	vfxFolder: Folder,
	updaters: { (el: number) -> () }
)
	local centerPos = pedestalPos + Vector3.new(0, 2.1, 0)
	local burstScale = if lowVFX then 0.5 else 1.0

	if style == "whiteGlow" then
		spawnRingWave(vfxFolder, pedestalPos + Vector3.new(0, 0.2, 0), 2.5, 12.0, 0.28, secondaryCol, 0.55)
		spawnRadialBurst(vfxFolder, centerPos, secondaryCol, primaryCol, math.floor(18 * burstScale), 7, 14, 0.45)

	elseif style == "greenParticles" then
		spawnRingWave(vfxFolder, pedestalPos + Vector3.new(0, 0.2, 0), 2.8, 13.5, 0.32, primaryCol, 0.60)
		spawnRadialBurst(vfxFolder, centerPos, primaryCol, secondaryCol, math.floor(26 * burstScale), 8, 16, 0.55)

	elseif style == "blueEnergy" then
		spawnRingWave(vfxFolder, pedestalPos + Vector3.new(0, 0.25, 0), 2.8, 15.0, 0.34, primaryCol, 0.55)
		spawnRingWave(vfxFolder, centerPos, 2.0, 11.5, 0.26, secondaryCol, 0.48, CFrame.Angles(math.rad(25), 0, 0))
		spawnRadialBurst(vfxFolder, centerPos, primaryCol, secondaryCol, math.floor(32 * burstScale), 10, 19, 0.6)

	elseif style == "purpleAura" then
		spawnRingWave(vfxFolder, pedestalPos + Vector3.new(0, 0.25, 0), 3.0, 16.5, 0.36, primaryCol, 0.62)
		local aura = makeStagePart("PurpleAuraPillar", Vector3.new(3.8, 11.0, 3.8), CFrame.new(centerPos + Vector3.new(0, 3.5, 0)), primaryCol, Enum.Material.Neon, vfxFolder, Enum.PartType.Cylinder, 0.58)
		aura.CFrame = CFrame.new(centerPos + Vector3.new(0, 3.5, 0)) * CFrame.Angles(0, 0, math.rad(90))
		TweenService:Create(aura, TweenInfo.new(1.1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Transparency = 1 }):Play()
		spawnRadialBurst(vfxFolder, centerPos, primaryCol, secondaryCol, math.floor(36 * burstScale), 10, 22, 0.65)

	elseif style == "goldBurst" then
		spawnRingWave(vfxFolder, pedestalPos + Vector3.new(0, 0.25, 0), 3.0, 18.0, 0.42, primaryCol, 0.68)
		spawnRingWave(vfxFolder, centerPos, 2.5, 13.0, 0.30, secondaryCol, 0.54, CFrame.Angles(math.rad(-24), 0.3, 0))
		spawnRadialBurst(vfxFolder, centerPos, primaryCol, secondaryCol, math.floor(42 * burstScale), 12, 24, 0.72)

	elseif style == "redLightning" then
		spawnRingWave(vfxFolder, pedestalPos + Vector3.new(0, 0.25, 0), 3.2, 20.0, 0.44, primaryCol, 0.65)
		spawnRingWave(vfxFolder, centerPos, 2.4, 15.0, 0.30, secondaryCol, 0.52, CFrame.Angles(math.rad(30), 0.4, 0))
		spawnRadialBurst(vfxFolder, centerPos, primaryCol, secondaryCol, math.floor(46 * burstScale), 13, 26, 0.78)
		-- Jagged crimson lightning bolts around pedestal
		local boltCount = if lowVFX then 3 else 6
		local bolts: { { segs: { Part }, phase: number } } = {}
		for i = 1, boltCount do
			local a = (i / boltCount) * math.pi * 2
			local r = 3.9 + (i % 2) * 1.1
			local bx = pedestalPos.X + math.cos(a) * r
			local bz = pedestalPos.Z + math.sin(a) * r
			local segs: { Part } = {}
			for s = 1, 3 do
				local segCF = CFrame.new(bx + (s % 2 == 0 and 0.35 or -0.35), pedestalPos.Y + s * 2.1, bz)
					* CFrame.Angles(0, a, math.rad(if s % 2 == 0 then 16 else -16))
				local bolt = makeStagePart("Lightning_" .. i .. "_" .. s, Vector3.new(0.24, 2.4, 0.24), segCF, if s == 2 then Color3.new(1, 1, 1) else primaryCol, Enum.Material.Neon, vfxFolder, nil, 0.1)
				table.insert(segs, bolt)
			end
			table.insert(bolts, { segs = segs, phase = i * 0.7 })
		end
		table.insert(updaters, function(el: number)
			for _, b in ipairs(bolts) do
				local flash = ((math.sin((el * 26) + b.phase)) > 0.15) and (el < 2.1)
				for _, seg in ipairs(b.segs) do
					if seg.Parent then
						seg.Transparency = if flash then 0.08 else 1
					end
				end
			end
		end)

	elseif style == "cosmicVortex" then
		spawnRingWave(vfxFolder, pedestalPos + Vector3.new(0, 0.25, 0), 3.4, 21.0, 0.46, primaryCol, 0.72)
		spawnRadialBurst(vfxFolder, centerPos, primaryCol, secondaryCol, math.floor(50 * burstScale), 12, 26, 0.80)
		local starCount = if lowVFX then 4 else 6
		local stars: { Part } = {}
		for i = 1, starCount do
			local star = makeStagePart("CosmicStar_" .. i, Vector3.new(0.55, 0.55, 0.55), CFrame.new(centerPos), if i % 2 == 0 then secondaryCol else primaryCol, Enum.Material.Neon, vfxFolder, Enum.PartType.Ball, 0.08)
			table.insert(stars, star)
		end
		table.insert(updaters, function(el: number)
			for i, star in ipairs(stars) do
				if star.Parent then
					local ang = (i / starCount) * math.pi * 2 + el * 2.4
					local rad = 3.6 + math.sin(el * 2 + i) * 0.45
					star.Position = centerPos + Vector3.new(math.cos(ang) * rad, math.sin(el * 2.6 + i) * 1.15, math.sin(ang) * rad)
				end
			end
		end)

	elseif style == "divineRays" then
		spawnRingWave(vfxFolder, pedestalPos + Vector3.new(0, 0.25, 0), 3.6, 22.0, 0.48, primaryCol, 0.76)
		spawnRadialBurst(vfxFolder, centerPos, primaryCol, secondaryCol, math.floor(52 * burstScale), 12, 26, 0.85)
		local rayCount = if lowVFX then 3 else 5
		local rays: { { p: Part, baseCF: CFrame, idx: number } } = {}
		for i = 1, rayCount do
			local a = (i / rayCount) * math.pi * 2
			local rCF = CFrame.new(pedestalPos + Vector3.new(math.cos(a) * 1.8, 7.5, math.sin(a) * 1.8)) * CFrame.Angles(math.rad(14), a, math.rad(12))
			local ray = makeStagePart("DivineRay_" .. i, Vector3.new(0.85, 16.0, 0.85), rCF, if i % 2 == 0 then secondaryCol else primaryCol, Enum.Material.Neon, vfxFolder, Enum.PartType.Cylinder, 0.52)
			ray.Size = Vector3.new(16.0, 0.75, 0.75)
			ray.CFrame = CFrame.new(pedestalPos + Vector3.new(math.cos(a) * 1.8, 7.5, math.sin(a) * 1.8)) * CFrame.Angles(math.rad(14), a, math.rad(82))
			table.insert(rays, { p = ray, baseCF = ray.CFrame, idx = i })
		end
		table.insert(updaters, function(el: number)
			for _, r in ipairs(rays) do
				if r.p.Parent then
					r.p.Transparency = 0.45 + 0.22 * math.sin(el * 3.5 + r.idx)
				end
			end
		end)

	elseif style == "infinityDistortion" then
		spawnRingWave(vfxFolder, pedestalPos + Vector3.new(0, 0.25, 0), 3.8, 24.0, 0.50, primaryCol, 0.78)
		spawnRadialBurst(vfxFolder, centerPos, primaryCol, secondaryCol, math.floor(54 * burstScale), 14, 28, 0.88)
		local ringA = makeStagePart("InfRingA", Vector3.new(0.24, 7.2, 7.2), CFrame.new(centerPos), primaryCol, Enum.Material.Neon, vfxFolder, Enum.PartType.Cylinder, 0.35)
		local ringB = makeStagePart("InfRingB", Vector3.new(0.22, 8.4, 8.4), CFrame.new(centerPos), secondaryCol, Enum.Material.Neon, vfxFolder, Enum.PartType.Cylinder, 0.40)
		table.insert(updaters, function(el: number)
			if ringA.Parent then
				ringA.CFrame = CFrame.new(centerPos) * CFrame.Angles(el * 1.8, el * 2.2, math.rad(45))
			end
			if ringB.Parent then
				ringB.CFrame = CFrame.new(centerPos) * CFrame.Angles(-el * 1.5, -el * 2.0, math.rad(-45))
			end
		end)

	elseif style == "singularityHole" then
		spawnRingWave(vfxFolder, pedestalPos + Vector3.new(0, 0.25, 0), 4.0, 25.0, 0.52, secondaryCol, 0.82)
		spawnRadialBurst(vfxFolder, centerPos, primaryCol, secondaryCol, math.floor(56 * burstScale), 12, 28, 0.90)
		local corePos = centerPos + Vector3.new(0, 2.2, -3.8)
		local bh = makeStagePart("SingularityCore", Vector3.new(3.4, 3.4, 3.4), CFrame.new(corePos), Color3.fromRGB(8, 8, 14), Enum.Material.SmoothPlastic, vfxFolder, Enum.PartType.Ball, 0)
		local acc = makeStagePart("AccretionDisc", Vector3.new(0.20, 7.6, 7.6), CFrame.new(corePos) * CFrame.Angles(math.rad(68), 0, math.rad(90)), primaryCol, Enum.Material.Neon, vfxFolder, Enum.PartType.Cylinder, 0.24)
		table.insert(updaters, function(el: number)
			local pulse = 1 + math.sin(el * 5.0) * 0.08
			if bh.Parent then
				bh.Size = Vector3.new(3.4, 3.4, 3.4) * pulse
			end
			if acc.Parent then
				acc.CFrame = CFrame.new(corePos) * CFrame.Angles(math.rad(68), el * 2.4, math.rad(90))
			end
		end)

	elseif style == "primordialFire" then
		spawnRingWave(vfxFolder, pedestalPos + Vector3.new(0, 0.30, 0), 4.2, 28.0, 0.56, primaryCol, 0.86)
		spawnRingWave(vfxFolder, centerPos, 3.2, 20.0, 0.42, secondaryCol, 0.72, CFrame.Angles(math.rad(32), 0.3, 0))
		spawnRingWave(vfxFolder, centerPos, 3.2, 20.0, 0.42, primaryCol, 0.72, CFrame.Angles(math.rad(-32), -0.3, 0))
		spawnRadialBurst(vfxFolder, centerPos, primaryCol, secondaryCol, math.floor(64 * burstScale), 15, 32, 0.95)
		local pillarCount = if lowVFX then 4 else 6
		local pillars: { { p: Part, phase: number } } = {}
		for i = 1, pillarCount do
			local a = (i / pillarCount) * math.pi * 2
			local pillar = makeStagePart(
				"PrimordialFlame_" .. i,
				Vector3.new(0.9, 9.5, 0.9),
				CFrame.new(pedestalPos + Vector3.new(math.cos(a) * 4.8, 4.75, math.sin(a) * 4.8)),
				if i % 2 == 0 then primaryCol else secondaryCol,
				Enum.Material.Neon,
				vfxFolder,
				nil,
				0.34
			)
			table.insert(pillars, { p = pillar, phase = a })
		end
		table.insert(updaters, function(el: number)
			for idx, item in ipairs(pillars) do
				if item.p.Parent then
					local ang = item.phase + el * 1.4
					local r = 4.6 + math.sin(el * 3.0 + idx) * 0.35
					local h = 8.5 + math.sin(el * 5.0 + idx) * 2.2
					item.p.Size = Vector3.new(0.95, h, 0.95)
					item.p.CFrame = CFrame.new(pedestalPos.X + math.cos(ang) * r, pedestalPos.Y + h * 0.5, pedestalPos.Z + math.sin(ang) * r)
						* CFrame.Angles(0, -ang, math.rad(8))
				end
			end
		end)
	end
end

-- ============================================================================
-- CINEMATIC UI BUILDER (Letterbox, Skip, Roulette, Result Screen)
-- ============================================================================
local function buildCinematicGui(playerGui: PlayerGui, rarity: string, primaryCol: Color3, secondaryCol: Color3)
	local old = playerGui:FindFirstChild(GUI_NAME)
	if old then
		old:Destroy()
	end

	local gui = Instance.new("ScreenGui")
	gui.Name = GUI_NAME
	gui.DisplayOrder = 960
	gui.IgnoreGuiInset = true
	gui.ScreenInsets = Enum.ScreenInsets.None
	gui.ClipToDeviceSafeArea = false
	gui.ResetOnSpawn = false
	gui.Parent = playerGui

	local root = Instance.new("Frame")
	root.Name = "Root"
	root.Size = UDim2.fromScale(1, 1)
	root.BackgroundTransparency = 1
	root.Active = false
	root.Parent = gui

	local fadeVeil = Instance.new("Frame")
	fadeVeil.Name = "FadeVeil"
	fadeVeil.Size = UDim2.new(1.06, 0, 1.06, 0)
	fadeVeil.Position = UDim2.fromScale(-0.03, -0.03)
	fadeVeil.BackgroundColor3 = Color3.fromRGB(4, 6, 12)
	fadeVeil.BackgroundTransparency = 1
	fadeVeil.BorderSizePixel = 0
	fadeVeil.Active = false
	fadeVeil.Interactable = false
	fadeVeil.ZIndex = 30
	fadeVeil.Parent = root

	local impactFlash = Instance.new("Frame")
	impactFlash.Name = "ImpactFlash"
	impactFlash.Size = UDim2.new(1.06, 0, 1.06, 0)
	impactFlash.Position = UDim2.fromScale(-0.03, -0.03)
	impactFlash.BackgroundColor3 = secondaryCol:Lerp(Color3.new(1, 1, 1), 0.35)
	impactFlash.BackgroundTransparency = 1
	impactFlash.BorderSizePixel = 0
	impactFlash.Active = false
	impactFlash.Interactable = false
	impactFlash.ZIndex = 15
	impactFlash.Parent = root

	-- Thicker Animated Cinema Letterbox Bars (oversized bleed for 100% full-width coverage on notched phones)
	local topBar = Instance.new("Frame")
	topBar.Name = "TopBar"
	topBar.Size = UDim2.fromScale(1.08, 0.145)
	topBar.Position = UDim2.fromScale(-0.04, -0.155)
	topBar.BackgroundColor3 = Color3.fromRGB(4, 5, 8)
	topBar.BorderSizePixel = 0
	topBar.Active = false
	topBar.Interactable = false
	topBar.ZIndex = 20
	topBar.Parent = root

	local botBar = Instance.new("Frame")
	botBar.Name = "BotBar"
	botBar.Size = UDim2.fromScale(1.08, 0.145)
	botBar.Position = UDim2.fromScale(-0.04, 1.01)
	botBar.BackgroundColor3 = Color3.fromRGB(4, 5, 8)
	botBar.BorderSizePixel = 0
	botBar.Active = false
	botBar.Interactable = false
	botBar.ZIndex = 20
	botBar.Parent = root

	-- Glossy Dark-Navy Skip Capsule (separate TextLabel so UIGradient never darkens text)
	local skipBtn = Instance.new("TextButton")
	skipBtn.Name = "SkipButton"
	skipBtn.AnchorPoint = Vector2.new(1, 0)
	skipBtn.Position = UDim2.new(1, -22, 0.152, 0)
	skipBtn.Size = UDim2.fromOffset(112, 38)
	skipBtn.BackgroundColor3 = Color3.new(1, 1, 1)
	skipBtn.Text = ""
	skipBtn.AutoButtonColor = true
	skipBtn.ZIndex = 25
	skipBtn.Parent = root
	Instance.new("UICorner", skipBtn).CornerRadius = UDim.new(0.5, 0)
	local skipGrad = Instance.new("UIGradient")
	skipGrad.Rotation = 90
	skipGrad.Color = ColorSequence.new(Color3.fromRGB(48, 60, 108), Color3.fromRGB(22, 27, 50))
	skipGrad.Parent = skipBtn
	local skipStroke = Instance.new("UIStroke")
	skipStroke.Thickness = 2.2
	skipStroke.Color = Color3.fromRGB(184, 212, 255)
	skipStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	skipStroke.Parent = skipBtn
	local skipLbl = Instance.new("TextLabel")
	skipLbl.Name = "SkipLabel"
	skipLbl.Size = UDim2.fromScale(1, 1)
	skipLbl.BackgroundTransparency = 1
	skipLbl.Text = "Skip ▶"
	skipLbl.TextColor3 = Color3.new(1, 1, 1)
	skipLbl.Font = Enum.Font.FredokaOne
	skipLbl.TextSize = 18
	skipLbl.Interactable = false
	skipLbl.ZIndex = 26
	skipLbl.Parent = skipBtn
	local skipTextStroke = Instance.new("UIStroke")
	skipTextStroke.Thickness = 2.2
	skipTextStroke.Color = Color3.fromRGB(10, 14, 24)
	skipTextStroke.Parent = skipLbl

	-- Compact Metallic Blue Horizontal MUTATION Rolling Reel (Image 3 Style)
	local rouletteWrap = Instance.new("Frame")
	rouletteWrap.Name = "MutationReelOverlay"
	rouletteWrap.AnchorPoint = Vector2.new(0.5, 0.5)
	rouletteWrap.Position = UDim2.fromScale(0.5, 0.78)
	rouletteWrap.Size = UDim2.fromScale(0.50, 0.22)
	rouletteWrap.BackgroundTransparency = 1
	rouletteWrap.Visible = false
	rouletteWrap.ZIndex = 14
	rouletteWrap.Parent = root

	local rouletteSizeClamp = Instance.new("UISizeConstraint")
	rouletteSizeClamp.MinSize = Vector2.new(300, 144)
	rouletteSizeClamp.MaxSize = Vector2.new(470, 162)
	rouletteSizeClamp.Parent = rouletteWrap

	local reelTitlePill = Instance.new("Frame")
	reelTitlePill.Name = "TitleCrest"
	reelTitlePill.AnchorPoint = Vector2.new(0.5, 0)
	reelTitlePill.Position = UDim2.fromScale(0.5, 0)
	reelTitlePill.Size = UDim2.fromOffset(196, 26)
	reelTitlePill.BackgroundColor3 = Color3.fromRGB(24, 34, 68)
	reelTitlePill.BorderSizePixel = 0
	reelTitlePill.ZIndex = 18
	reelTitlePill.Parent = rouletteWrap
	Instance.new("UICorner", reelTitlePill).CornerRadius = UDim.new(0.5, 0)
	local rtStroke = Instance.new("UIStroke")
	rtStroke.Thickness = 2.0
	rtStroke.Color = Color3.fromRGB(98, 212, 255)
	rtStroke.Parent = reelTitlePill

	local rtPaw = Instance.new("ImageLabel")
	rtPaw.Size = UDim2.fromOffset(16, 16)
	rtPaw.Position = UDim2.fromOffset(8, 5)
	rtPaw.BackgroundTransparency = 1
	rtPaw.Image = RewardConfig.ICONS.Pets
	rtPaw.ScaleType = Enum.ScaleType.Fit
	rtPaw.ZIndex = 19
	rtPaw.Parent = reelTitlePill

	local rHeader = Instance.new("TextLabel")
	rHeader.Size = UDim2.new(1, -30, 1, 0)
	rHeader.Position = UDim2.fromOffset(26, 0)
	rHeader.BackgroundTransparency = 1
	rHeader.Text = "Rolling Mutation..."
	rHeader.TextColor3 = Color3.new(1, 1, 1)
	rHeader.Font = Enum.Font.FredokaOne
	rHeader.TextSize = 14
	rHeader.ZIndex = 19
	rHeader.Parent = reelTitlePill
	local rhSt = Instance.new("UIStroke")
	rhSt.Thickness = 2.0
	rhSt.Color = Color3.fromRGB(10, 14, 28)
	rhSt.Parent = rHeader

	local reelBody = Instance.new("Frame")
	reelBody.Name = "ReelBody"
	reelBody.AnchorPoint = Vector2.new(0.5, 0)
	reelBody.Position = UDim2.new(0.5, 0, 0, 32)
	reelBody.Size = UDim2.new(1, -14, 0, 88)
	reelBody.BackgroundColor3 = Color3.new(1, 1, 1)
	reelBody.BorderSizePixel = 0
	reelBody.ZIndex = 15
	reelBody.Parent = rouletteWrap
	Instance.new("UICorner", reelBody).CornerRadius = UDim.new(0, 16)
	local rbGrad = Instance.new("UIGradient")
	rbGrad.Rotation = 90
	rbGrad.Color = ColorSequence.new(Color3.fromRGB(64, 82, 134), Color3.fromRGB(28, 36, 64))
	rbGrad.Parent = reelBody
	local rbStroke = Instance.new("UIStroke")
	rbStroke.Thickness = 2.8
	rbStroke.Color = Color3.fromRGB(98, 212, 255)
	rbStroke.Parent = reelBody

	for _, capX in ipairs({ UDim2.new(0, -10, 0.5, 0), UDim2.new(1, 10, 0.5, 0) }) do
		local cap = Instance.new("Frame")
		cap.AnchorPoint = Vector2.new(0.5, 0.5)
		cap.Position = capX
		cap.Size = UDim2.fromOffset(36, 36)
		cap.BackgroundColor3 = Color3.fromRGB(36, 118, 224)
		cap.BorderSizePixel = 0
		cap.ZIndex = 19
		cap.Parent = reelBody
		Instance.new("UICorner", cap).CornerRadius = UDim.new(0.5, 0)
		local capSt = Instance.new("UIStroke")
		capSt.Thickness = 2.2
		capSt.Color = Color3.fromRGB(148, 232, 255)
		capSt.Parent = cap
		local capImg = Instance.new("ImageLabel")
		capImg.Size = UDim2.fromScale(0.76, 0.76)
		capImg.Position = UDim2.fromScale(0.12, 0.12)
		capImg.BackgroundTransparency = 1
		capImg.Image = RewardConfig.ICONS.Pets
		capImg.ScaleType = Enum.ScaleType.Fit
		capImg.ZIndex = 20
		capImg.Parent = cap
	end

	local reelClip = Instance.new("Frame")
	reelClip.Name = "ReelClip"
	reelClip.AnchorPoint = Vector2.new(0.5, 0.5)
	reelClip.Position = UDim2.fromScale(0.5, 0.5)
	reelClip.Size = UDim2.new(1, -46, 0, 92)
	reelClip.BackgroundColor3 = Color3.fromRGB(14, 18, 34)
	reelClip.BackgroundTransparency = 0.18
	reelClip.BorderSizePixel = 0
	reelClip.ClipsDescendants = true
	reelClip.ZIndex = 16
	reelClip.Parent = reelBody
	Instance.new("UICorner", reelClip).CornerRadius = UDim.new(0, 10)
	local rcStroke = Instance.new("UIStroke")
	rcStroke.Thickness = 1.8
	rcStroke.Color = Color3.fromRGB(22, 28, 52)
	rcStroke.Parent = reelClip

	local reelTrack = Instance.new("Frame")
	reelTrack.Name = "ReelTrack"
	reelTrack.AnchorPoint = Vector2.new(0, 0.5)
	reelTrack.Position = UDim2.new(0.5, -46, 0.5, 0)
	reelTrack.Size = UDim2.new(0, 2200, 1, 0)
	reelTrack.BackgroundTransparency = 1
	reelTrack.ZIndex = 17
	reelTrack.Parent = reelClip

	local centerHighlight = Instance.new("Frame")
	centerHighlight.Name = "CenterSelector"
	centerHighlight.AnchorPoint = Vector2.new(0.5, 0.5)
	centerHighlight.Position = UDim2.fromScale(0.5, 0.5)
	centerHighlight.Size = UDim2.fromOffset(98, 92)
	centerHighlight.BackgroundTransparency = 1
	centerHighlight.ZIndex = 21
	centerHighlight.Parent = reelBody
	Instance.new("UICorner", centerHighlight).CornerRadius = UDim.new(0, 12)
	local hlStroke = Instance.new("UIStroke")
	hlStroke.Thickness = 3.4
	hlStroke.Color = Color3.fromRGB(108, 224, 255)
	hlStroke.Parent = centerHighlight

	for _, ptr in ipairs({
		{ name = "PtrTop", pos = UDim2.new(0.5, 0, 0, -5), txt = "▼" },
		{ name = "PtrBot", pos = UDim2.new(0.5, 0, 1, 5), txt = "▲" },
	}) do
		local pLbl = Instance.new("TextLabel")
		pLbl.Name = ptr.name
		pLbl.AnchorPoint = Vector2.new(0.5, 0.5)
		pLbl.Position = ptr.pos
		pLbl.Size = UDim2.fromOffset(18, 14)
		pLbl.BackgroundTransparency = 1
		pLbl.Text = ptr.txt
		pLbl.TextColor3 = Color3.new(1, 1, 1)
		pLbl.Font = Enum.Font.FredokaOne
		pLbl.TextScaled = true
		pLbl.ZIndex = 22
		pLbl.Parent = centerHighlight
		local pSt = Instance.new("UIStroke")
		pSt.Thickness = 1.8
		pSt.Color = Color3.fromRGB(16, 28, 56)
		pSt.Parent = pLbl
	end

	local reelResultLbl = Instance.new("TextLabel")
	reelResultLbl.Name = "ReelResultLabel"
	reelResultLbl.AnchorPoint = Vector2.new(0.5, 0)
	reelResultLbl.Position = UDim2.new(0.5, 0, 0, 158)
	reelResultLbl.Size = UDim2.new(1, 0, 0, 24)
	reelResultLbl.BackgroundTransparency = 1
	reelResultLbl.Text = "NORMAL  •  x1"
	reelResultLbl.TextColor3 = Color3.fromRGB(232, 240, 255)
	reelResultLbl.Font = Enum.Font.FredokaOne
	reelResultLbl.TextSize = 17
	reelResultLbl.ZIndex = 18
	reelResultLbl.Parent = rouletteWrap
	local rrSt = Instance.new("UIStroke")
	rrSt.Thickness = 2.2
	rrSt.Color = Color3.fromRGB(10, 14, 26)
	rrSt.Parent = reelResultLbl

	-- Top Result Header ("You hatched..." + Compact Pet Name + Glossy Paw Rarity Pill)
	local resultHeader = Instance.new("Frame")
	resultHeader.Name = "ResultHeader"
	resultHeader.AnchorPoint = Vector2.new(0.5, 0)
	resultHeader.Position = UDim2.fromScale(0.5, 0.025)
	resultHeader.Size = UDim2.new(0.50, 0, 0, 96)
	resultHeader.BackgroundTransparency = 1
	resultHeader.Visible = false
	resultHeader.ZIndex = 15
	resultHeader.Parent = root

	local resLayout = Instance.new("UIListLayout")
	resLayout.FillDirection = Enum.FillDirection.Vertical
	resLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	resLayout.VerticalAlignment = Enum.VerticalAlignment.Top
	resLayout.Padding = UDim.new(0, 4)
	resLayout.SortOrder = Enum.SortOrder.LayoutOrder
	resLayout.Parent = resultHeader

	local resScale = Instance.new("UIScale")
	resScale.Scale = 0.72
	resScale.Parent = resultHeader

	local hatTitle = Instance.new("TextLabel")
	hatTitle.LayoutOrder = 1
	hatTitle.Size = UDim2.new(1, 0, 0, 18)
	hatTitle.BackgroundTransparency = 1
	hatTitle.Text = "You hatched..."
	hatTitle.TextColor3 = Color3.fromRGB(255, 255, 255)
	hatTitle.Font = Enum.Font.FredokaOne
	hatTitle.TextScaled = true
	hatTitle.ZIndex = 16
	hatTitle.Parent = resultHeader
	local htSt = Instance.new("UIStroke")
	htSt.Thickness = 2.4
	htSt.Color = Color3.fromRGB(12, 16, 28)
	htSt.Parent = hatTitle

	local petNameLbl = Instance.new("TextLabel")
	petNameLbl.Name = "PetNameLabel"
	petNameLbl.LayoutOrder = 2
	petNameLbl.Size = UDim2.new(1, 0, 0, 38)
	petNameLbl.BackgroundTransparency = 1
	petNameLbl.Text = "Husky"
	petNameLbl.TextColor3 = primaryCol:Lerp(Color3.new(1, 1, 1), 0.35)
	petNameLbl.Font = Enum.Font.FredokaOne
	petNameLbl.TextScaled = true
	petNameLbl.ZIndex = 16
	petNameLbl.Parent = resultHeader
	local pnSt = Instance.new("UIStroke")
	pnSt.Thickness = 3.2
	pnSt.Color = Color3.fromRGB(14, 18, 34)
	pnSt.Parent = petNameLbl

	local rarityPill = Instance.new("Frame")
	rarityPill.Name = "RarityBadge"
	rarityPill.LayoutOrder = 3
	rarityPill.Size = UDim2.new(0.36, 0, 0, 28)
	rarityPill.BackgroundColor3 = Color3.new(1, 1, 1)
	rarityPill.BorderSizePixel = 0
	rarityPill.ZIndex = 16
	rarityPill.Parent = resultHeader
	Instance.new("UICorner", rarityPill).CornerRadius = UDim.new(0.5, 0)
	local rpClamp = Instance.new("UISizeConstraint")
	rpClamp.MinSize = Vector2.new(124, 24)
	rpClamp.MaxSize = Vector2.new(220, 32)
	rpClamp.Parent = rarityPill
	local rpStroke = Instance.new("UIStroke")
	rpStroke.Thickness = 3.0
	rpStroke.Color = Color3.fromRGB(12, 16, 28)
	rpStroke.Parent = rarityPill
	local rpGrad = Instance.new("UIGradient")
	rpGrad.Rotation = 90
	rpGrad.Color = ColorSequence.new(primaryCol:Lerp(Color3.new(1, 1, 1), 0.22), primaryCol:Lerp(Color3.new(0, 0, 0), 0.24))
	rpGrad.Parent = rarityPill

	local rpGloss = Instance.new("Frame")
	rpGloss.Size = UDim2.new(0.88, 0, 0.36, 0)
	rpGloss.Position = UDim2.fromScale(0.06, 0.08)
	rpGloss.BackgroundColor3 = Color3.new(1, 1, 1)
	rpGloss.BackgroundTransparency = 0.72
	rpGloss.BorderSizePixel = 0
	rpGloss.ZIndex = 17
	rpGloss.Parent = rarityPill
	Instance.new("UICorner", rpGloss).CornerRadius = UDim.new(0.5, 0)

	local rpPawCircle = Instance.new("Frame")
	rpPawCircle.Name = "PawCircle"
	rpPawCircle.AnchorPoint = Vector2.new(0, 0.5)
	rpPawCircle.Position = UDim2.new(0, 8, 0.5, 0)
	rpPawCircle.Size = UDim2.fromScale(0.76, 0.76)
	rpPawCircle.SizeConstraint = Enum.SizeConstraint.RelativeYY
	rpPawCircle.BackgroundColor3 = primaryCol:Lerp(Color3.fromRGB(20, 28, 52), 0.40)
	rpPawCircle.BorderSizePixel = 0
	rpPawCircle.ZIndex = 18
	rpPawCircle.Parent = rarityPill
	Instance.new("UICorner", rpPawCircle).CornerRadius = UDim.new(0.5, 0)
	local rpPawSt = Instance.new("UIStroke")
	rpPawSt.Thickness = 1.6
	rpPawSt.Color = Color3.fromRGB(220, 240, 255)
	rpPawSt.Parent = rpPawCircle
	local rpPawImg = Instance.new("ImageLabel")
	rpPawImg.Size = UDim2.fromScale(0.78, 0.78)
	rpPawImg.Position = UDim2.fromScale(0.11, 0.11)
	rpPawImg.BackgroundTransparency = 1
	rpPawImg.Image = RewardConfig.ICONS.Pets
	rpPawImg.ScaleType = Enum.ScaleType.Fit
	rpPawImg.ZIndex = 19
	rpPawImg.Parent = rpPawCircle

	local rarityLbl = Instance.new("TextLabel")
	rarityLbl.Name = "RarityLabel"
	rarityLbl.Size = UDim2.new(1, -54, 0.84, 0)
	rarityLbl.Position = UDim2.new(0, 44, 0.08, 0)
	rarityLbl.BackgroundTransparency = 1
	rarityLbl.Text = rarity
	rarityLbl.TextColor3 = Color3.fromRGB(255, 255, 255)
	rarityLbl.Font = Enum.Font.FredokaOne
	rarityLbl.TextScaled = true
	rarityLbl.ZIndex = 18
	rarityLbl.Parent = rarityPill
	local rlSt = Instance.new("UIStroke")
	rlSt.Thickness = 2.6
	rlSt.Color = Color3.fromRGB(12, 16, 26)
	rlSt.Parent = rarityLbl

	-- Bottom-Left Compact "Pet Info:" Glass Card (never overlaps center 3D hero pet)
	local petInfoCard = Instance.new("Frame")
	petInfoCard.Name = "PetInfoCard"
	petInfoCard.AnchorPoint = Vector2.new(0, 1)
	petInfoCard.Position = UDim2.fromScale(0.025, 0.945)
	petInfoCard.Size = UDim2.fromScale(0.20, 0.24)
	petInfoCard.BackgroundColor3 = Color3.fromRGB(22, 28, 56)
	petInfoCard.BackgroundTransparency = 0.18
	petInfoCard.BorderSizePixel = 0
	petInfoCard.Visible = false
	petInfoCard.ZIndex = 15
	petInfoCard.Parent = root
	Instance.new("UICorner", petInfoCard).CornerRadius = UDim.new(0, 12)

	local petInfoClamp = Instance.new("UISizeConstraint")
	petInfoClamp.MinSize = Vector2.new(152, 120)
	petInfoClamp.MaxSize = Vector2.new(198, 142)
	petInfoClamp.Parent = petInfoCard

	local petInfoScale = Instance.new("UIScale")
	petInfoScale.Scale = 0.78
	petInfoScale.Parent = petInfoCard

	local piStroke = Instance.new("UIStroke")
	piStroke.Thickness = 2.0
	piStroke.Color = Color3.fromRGB(116, 178, 255)
	piStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	piStroke.Parent = petInfoCard

	local piHeader = Instance.new("Frame")
	piHeader.Name = "Header"
	piHeader.Size = UDim2.new(1, 0, 0, 26)
	piHeader.BackgroundColor3 = Color3.fromRGB(14, 19, 40)
	piHeader.BackgroundTransparency = 0.12
	piHeader.BorderSizePixel = 0
	piHeader.ZIndex = 16
	piHeader.Parent = petInfoCard
	Instance.new("UICorner", piHeader).CornerRadius = UDim.new(0, 10)

	local piTitle = Instance.new("TextLabel")
	piTitle.Size = UDim2.new(1, -12, 1, 0)
	piTitle.Position = UDim2.fromOffset(6, 0)
	piTitle.BackgroundTransparency = 1
	piTitle.Text = "Pet Info:"
	piTitle.TextColor3 = Color3.fromRGB(255, 255, 255)
	piTitle.Font = Enum.Font.FredokaOne
	piTitle.TextSize = 13
	piTitle.ZIndex = 17
	piTitle.Parent = piHeader
	local piTSt = Instance.new("UIStroke")
	piTSt.Thickness = 1.8
	piTSt.Color = Color3.fromRGB(8, 10, 18)
	piTSt.Parent = piTitle

	local piBody = Instance.new("Frame")
	piBody.Name = "Rows"
	piBody.Position = UDim2.fromOffset(0, 28)
	piBody.Size = UDim2.new(1, 0, 1, -30)
	piBody.BackgroundTransparency = 1
	piBody.ZIndex = 16
	piBody.Parent = petInfoCard
	do
		local pad = Instance.new("UIPadding")
		pad.PaddingLeft = UDim.new(0, 12)
		pad.PaddingRight = UDim.new(0, 12)
		pad.PaddingTop = UDim.new(0, 6)
		pad.PaddingBottom = UDim.new(0, 8)
		pad.Parent = piBody
		local lay = Instance.new("UIListLayout")
		lay.FillDirection = Enum.FillDirection.Vertical
		lay.VerticalAlignment = Enum.VerticalAlignment.Center
		lay.Padding = UDim.new(0, 8)
		lay.SortOrder = Enum.SortOrder.LayoutOrder
		lay.Parent = piBody
	end

	local function makeInfoRow(orderIdx: number, iconBgCol: Color3, iconAsset: string?, iconEmoji: string?, textCol: Color3): TextLabel
		local row = Instance.new("Frame")
		row.LayoutOrder = orderIdx
		row.Size = UDim2.new(1, 0, 0, 26)
		row.BackgroundTransparency = 1
		row.ZIndex = 16
		row.Parent = piBody

		if iconAsset then
			local icWrap = Instance.new("Frame")
			icWrap.Size = UDim2.fromOffset(22, 22)
			icWrap.Position = UDim2.fromOffset(0, 2)
			icWrap.BackgroundColor3 = iconBgCol
			icWrap.BorderSizePixel = 0
			icWrap.ZIndex = 17
			icWrap.Parent = row
			Instance.new("UICorner", icWrap).CornerRadius = UDim.new(0.5, 0)
			local icImg = Instance.new("ImageLabel")
			icImg.Size = UDim2.fromScale(0.80, 0.80)
			icImg.Position = UDim2.fromScale(0.10, 0.10)
			icImg.BackgroundTransparency = 1
			icImg.Image = iconAsset
			icImg.ScaleType = Enum.ScaleType.Fit
			icImg.ZIndex = 18
			icImg.Parent = icWrap
		else
			local icTxt = Instance.new("TextLabel")
			icTxt.Size = UDim2.fromOffset(22, 22)
			icTxt.Position = UDim2.fromOffset(0, 2)
			icTxt.BackgroundTransparency = 1
			icTxt.Text = iconEmoji or "★"
			icTxt.TextScaled = true
			icTxt.Font = Enum.Font.FredokaOne
			icTxt.TextColor3 = iconBgCol
			icTxt.ZIndex = 17
			icTxt.Parent = row
		end

		local valLbl = Instance.new("TextLabel")
		valLbl.Size = UDim2.new(1, -30, 1, 0)
		valLbl.Position = UDim2.fromOffset(29, 0)
		valLbl.BackgroundTransparency = 1
		valLbl.Text = ""
		valLbl.TextColor3 = textCol
		valLbl.Font = Enum.Font.FredokaOne
		valLbl.TextSize = 15
		valLbl.TextXAlignment = Enum.TextXAlignment.Left
		valLbl.TextTruncate = Enum.TextTruncate.AtEnd
		valLbl.ZIndex = 17
		valLbl.Parent = row
		local vSt = Instance.new("UIStroke")
		vSt.Thickness = 2.0
		vSt.Color = Color3.fromRGB(10, 12, 20)
		vSt.Parent = valLbl
		return valLbl
	end

	local infoNameLbl = makeInfoRow(1, Color3.fromRGB(56, 138, 255), RewardConfig.ICONS.Pets, nil, Color3.new(1, 1, 1))
	local infoRarityLbl = makeInfoRow(2, primaryCol, nil, "💎", primaryCol:Lerp(Color3.new(1, 1, 1), 0.25))
	local infoIncomeLbl = makeInfoRow(3, Color3.fromRGB(48, 152, 72), RewardConfig.ICONS.Cash, nil, Color3.fromRGB(255, 224, 92))

	local infoMetaLbl = Instance.new("TextLabel")
	infoMetaLbl.Name = "MetaLine"
	infoMetaLbl.LayoutOrder = 4
	infoMetaLbl.Size = UDim2.new(1, 0, 0, 18)
	infoMetaLbl.BackgroundTransparency = 1
	infoMetaLbl.Text = "1.00x Size • 5.0 KG"
	infoMetaLbl.TextColor3 = Color3.fromRGB(184, 212, 250)
	infoMetaLbl.Font = Enum.Font.GothamBold
	infoMetaLbl.TextSize = 11
	infoMetaLbl.TextXAlignment = Enum.TextXAlignment.Left
	infoMetaLbl.TextTruncate = Enum.TextTruncate.AtEnd
	infoMetaLbl.ZIndex = 17
	infoMetaLbl.Parent = piBody

	-- Bottom-Center Glossy Golden-Orange "Continue" Button
	local resultFooter = Instance.new("Frame")
	resultFooter.Name = "ResultFooter"
	resultFooter.AnchorPoint = Vector2.new(0.5, 1)
	resultFooter.Position = UDim2.fromScale(0.5, 0.955)
	resultFooter.Size = UDim2.fromOffset(200, 46)
	resultFooter.BackgroundTransparency = 1
	resultFooter.Visible = false
	resultFooter.ZIndex = 15
	resultFooter.Parent = root

	local continueBtn = Instance.new("TextButton")
	continueBtn.Name = "ContinueButton"
	continueBtn.AnchorPoint = Vector2.new(0.5, 1)
	continueBtn.Position = UDim2.fromScale(0.5, 1)
	continueBtn.Size = UDim2.fromOffset(172, 38)
	continueBtn.BackgroundColor3 = Color3.new(1, 1, 1)
	continueBtn.Text = ""
	continueBtn.AutoButtonColor = true
	continueBtn.ZIndex = 22
	continueBtn.Parent = resultFooter
	Instance.new("UICorner", continueBtn).CornerRadius = UDim.new(0.5, 0)
	local cbGrad = Instance.new("UIGradient")
	cbGrad.Rotation = 90
	cbGrad.Color = ColorSequence.new(Color3.fromRGB(255, 224, 78), Color3.fromRGB(242, 146, 22))
	cbGrad.Parent = continueBtn
	local cbStroke = Instance.new("UIStroke")
	cbStroke.Thickness = 3.4
	cbStroke.Color = Color3.fromRGB(24, 16, 8)
	cbStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	cbStroke.Parent = continueBtn

	local cbGloss = Instance.new("Frame")
	cbGloss.Size = UDim2.new(0.86, 0, 0.34, 0)
	cbGloss.Position = UDim2.fromScale(0.07, 0.08)
	cbGloss.BackgroundColor3 = Color3.new(1, 1, 1)
	cbGloss.BackgroundTransparency = 0.62
	cbGloss.BorderSizePixel = 0
	cbGloss.Interactable = false
	cbGloss.ZIndex = 23
	cbGloss.Parent = continueBtn
	Instance.new("UICorner", cbGloss).CornerRadius = UDim.new(0.5, 0)

	local cbRow = Instance.new("Frame")
	cbRow.Size = UDim2.fromScale(1, 1)
	cbRow.BackgroundTransparency = 1
	cbRow.Interactable = false
	cbRow.ZIndex = 24
	cbRow.Parent = continueBtn
	do
		local lay = Instance.new("UIListLayout")
		lay.FillDirection = Enum.FillDirection.Horizontal
		lay.HorizontalAlignment = Enum.HorizontalAlignment.Center
		lay.VerticalAlignment = Enum.VerticalAlignment.Center
		lay.Padding = UDim.new(0, 8)
		lay.SortOrder = Enum.SortOrder.LayoutOrder
		lay.Parent = cbRow
	end
	local cbPaw = Instance.new("ImageLabel")
	cbPaw.LayoutOrder = 1
	cbPaw.Size = UDim2.fromOffset(26, 26)
	cbPaw.BackgroundTransparency = 1
	cbPaw.Image = RewardConfig.ICONS.Pets
	cbPaw.ScaleType = Enum.ScaleType.Fit
	cbPaw.Interactable = false
	cbPaw.ZIndex = 25
	cbPaw.Parent = cbRow
	local cbTxt = Instance.new("TextLabel")
	cbTxt.LayoutOrder = 2
	cbTxt.Size = UDim2.fromOffset(0, 32)
	cbTxt.AutomaticSize = Enum.AutomaticSize.X
	cbTxt.BackgroundTransparency = 1
	cbTxt.Text = "Continue"
	cbTxt.TextColor3 = Color3.new(1, 1, 1)
	cbTxt.Font = Enum.Font.FredokaOne
	cbTxt.TextSize = 24
	cbTxt.Interactable = false
	cbTxt.ZIndex = 25
	cbTxt.Parent = cbRow
	local cbtStroke = Instance.new("UIStroke")
	cbtStroke.Thickness = 2.6
	cbtStroke.Color = Color3.fromRGB(24, 16, 8)
	cbtStroke.Parent = cbTxt

	for _, sp in ipairs({
		{ name = "ContinueSparkL1", pos = UDim2.fromOffset(6, 4), rot = -28, sz = UDim2.fromOffset(10, 16) },
		{ name = "ContinueSparkL2", pos = UDim2.fromOffset(-4, 16), rot = -55, sz = UDim2.fromOffset(8, 12) },
		{ name = "ContinueSparkR1", pos = UDim2.new(1, -16, 0, 4), rot = 28, sz = UDim2.fromOffset(10, 16) },
		{ name = "ContinueSparkR2", pos = UDim2.new(1, -4, 0, 16), rot = 55, sz = UDim2.fromOffset(8, 12) },
	}) do
		local ray = Instance.new("Frame")
		ray.Name = sp.name
		ray.Size = sp.sz
		ray.Position = sp.pos
		ray.Rotation = sp.rot
		ray.BackgroundColor3 = Color3.fromRGB(255, 224, 68)
		ray.BorderSizePixel = 0
		ray.Interactable = false
		ray.ZIndex = 16
		ray.Parent = resultFooter
		Instance.new("UICorner", ray).CornerRadius = UDim.new(0.4, 0)
		local rSt = Instance.new("UIStroke")
		rSt.Thickness = 1.6
		rSt.Color = Color3.fromRGB(24, 16, 8)
		rSt.Parent = ray
	end

	return {
		gui = gui,
		fadeVeil = fadeVeil,
		impactFlash = impactFlash,
		topBar = topBar,
		botBar = botBar,
		skipBtn = skipBtn,
		rouletteWrap = rouletteWrap,
		rHeader = rHeader,
		reelTrack = reelTrack,
		hlStroke = hlStroke,
		reelResultLbl = reelResultLbl,
		resultHeader = resultHeader,
		resScale = resScale,
		petNameLbl = petNameLbl,
		rarityPill = rarityPill,
		rarityLbl = rarityLbl,
		petInfoCard = petInfoCard,
		petInfoScale = petInfoScale,
		infoNameLbl = infoNameLbl,
		infoRarityLbl = infoRarityLbl,
		infoIncomeLbl = infoIncomeLbl,
		infoMetaLbl = infoMetaLbl,
		resultFooter = resultFooter,
		continueBtn = continueBtn,
	}
end

-- ============================================================================
-- CORE CINEMATIC RUNNER (Isolated Sanctuary, Camera, Roulette, Reveal, Restore)
-- ============================================================================
local function runSingleCinematic(params: HatchRevealRequest)
	local playerGui = params.playerGui
	if not playerGui then
		if params.onComplete then
			params.onComplete()
		end
		return
	end

	local rarity = tostring(params.rarity or "Mythic")
	local biomeId = tostring(params.biomeId or "PineWoods")
	local profile = HatchCinematicController.GetTierProfile(rarity)
	local tier = GameConfig.GetRarityTier(rarity)
	local rarCol = (GameConfig.RARITY_COLORS :: any)[rarity] or profile.primary
	local secCol = (GameConfig.RARITY_SECONDARY_COLORS :: any)[rarity] or profile.secondary

	local stage = HatchCinematicController.EnsureStage(importedStageReadyForReveal())
	local arenaTheme = PetRevealArenaBuilder.ApplyAtmosphere(stage, rarity, true, params.lowVFX)
	local isPrimordial = (rarity == "Primordial")

	local vfxFolder = stage:FindFirstChild("TempRevealVFX")
	if vfxFolder then
		vfxFolder:Destroy()
	end
	local tempVfx = Instance.new("Folder")
	tempVfx.Name = "TempRevealVFX"
	tempVfx.Parent = stage

	-- Hide normal game ScreenGuis + mobile TouchGui thumbstick/JumpButton safely via ModalEnabled + TouchControlFrame.Visible
	-- (keeps TouchGui ScreenGui enabled so Roblox mobile camera touch-pan never locks on restore!)
	local hiddenGuis: { [ScreenGui]: boolean } = {}
	for _, ch in ipairs(playerGui:GetChildren()) do
		if
			ch:IsA("ScreenGui")
			and ch.Name ~= GUI_NAME
			and ch.Name ~= "TouchGui"
			and ch.Name ~= "Freecam"
			and ch.Name ~= "BubbleChat"
			and ch.Enabled
		then
			hiddenGuis[ch] = true
			ch.Enabled = false
		end
	end
	local origModalEnabled = UserInputService.ModalEnabled
	pcall(function()
		UserInputService.ModalEnabled = true
	end)
	local touchGuiObj = playerGui:FindFirstChild("TouchGui")
	local touchCtrlFrame = if touchGuiObj then touchGuiObj:FindFirstChild("TouchControlFrame") else nil
	local origTouchCtrlVisible: boolean? = nil
	if touchCtrlFrame and touchCtrlFrame:IsA("GuiObject") then
		origTouchCtrlVisible = touchCtrlFrame.Visible
		touchCtrlFrame.Visible = false
	end

	-- Snapshot Camera & Lighting Effects (never snapshot Scriptable/Fixed as restore target!)
	local cam = Workspace.CurrentCamera
	local rawCamType = if cam then cam.CameraType else Enum.CameraType.Custom
	local origCamType = if rawCamType == Enum.CameraType.Scriptable or rawCamType == Enum.CameraType.Fixed
		then Enum.CameraType.Custom
		else rawCamType
	local origCamSubject = if cam then cam.CameraSubject else nil
	local rawFov = if cam then cam.FieldOfView else 70
	local origFOV = if rawFov >= 60 and rawFov <= 90 then rawFov else 70

	local savedLighting = {
		ClockTime = Lighting.ClockTime,
		Brightness = Lighting.Brightness,
		ExposureCompensation = Lighting.ExposureCompensation,
		Ambient = Lighting.Ambient,
		OutdoorAmbient = Lighting.OutdoorAmbient,
		ColorShift_Top = Lighting.ColorShift_Top,
	}

	local atmo = (Lighting:FindFirstChild("GameAtmosphere") or Lighting:FindFirstChildWhichIsA("Atmosphere")) :: Atmosphere?
	local savedAtmo = if atmo and atmo:IsA("Atmosphere")
		then {
			Color = atmo.Color,
			Decay = atmo.Decay,
			Density = atmo.Density,
			Haze = atmo.Haze,
		}
		else nil

	local sunRays = (Lighting:FindFirstChild("GameSunRays") or Lighting:FindFirstChildWhichIsA("SunRaysEffect")) :: SunRaysEffect?
	local savedSunRays = if sunRays and sunRays:IsA("SunRaysEffect")
		then { Intensity = sunRays.Intensity }
		else nil

	local dof = (Lighting:FindFirstChild("GameDepthOfField") or Lighting:FindFirstChildWhichIsA("DepthOfFieldEffect")) :: DepthOfFieldEffect?
	local savedDof = if dof and dof:IsA("DepthOfFieldEffect")
		then {
			Enabled = dof.Enabled,
			FocusDistance = dof.FocusDistance,
			InFocusRadius = dof.InFocusRadius,
			FarIntensity = dof.FarIntensity,
			NearIntensity = dof.NearIntensity,
		}
		else nil

	local bloom = (Lighting:FindFirstChild("GameBloom") or Lighting:FindFirstChildWhichIsA("BloomEffect")) :: BloomEffect?
	local savedBloom = if bloom and bloom:IsA("BloomEffect")
		then {
			Intensity = bloom.Intensity,
			Size = bloom.Size,
			Threshold = bloom.Threshold,
		}
		else nil

	-- Build UI + connect controls + guard respawn
	local ui = buildCinematicGui(playerGui, rarity, rarCol, secCol)
	local aborted = false
	local continueClicked = false
	local activeSounds: { Sound } = {}
	local conns: { RBXScriptConnection } = {}
	local tempCrate: Model? = nil
	local tempPet: Model? = nil
	local tempSilhouette: Model? = nil
	local thumbTemplates: { [string]: ReelThumbTemplate } = {}

	table.insert(conns, ui.skipBtn.MouseButton1Click:Connect(function()
		aborted = true
	end))
	table.insert(conns, ui.continueBtn.MouseButton1Click:Connect(function()
		continueClicked = true
	end))
	table.insert(conns, UserInputService.InputBegan:Connect(function(inp, gp)
		if gp then
			return
		end
		if inp.KeyCode == Enum.KeyCode.Space or inp.KeyCode == Enum.KeyCode.Return then
			if ui.resultFooter.Visible then
				continueClicked = true
			else
				aborted = true
			end
		end
	end))

	-- Respawn / Character removal safety
	table.insert(conns, localPlayer.CharacterRemoving:Connect(function()
		aborted = true
	end))
	local charNow = localPlayer.Character
	local humNow = if charNow then charNow:FindFirstChildOfClass("Humanoid") else nil
	if humNow then
		table.insert(conns, humNow.Died:Connect(function()
			aborted = true
		end))
	end

	local function cleanup()
		for _, c in ipairs(conns) do
			pcall(function()
				c:Disconnect()
			end)
		end
		table.clear(conns)

		for _, s in ipairs(activeSounds) do
			pcall(function()
				if s.Parent then
					s:Stop()
					s:Destroy()
				end
			end)
		end
		table.clear(activeSounds)

		if tempCrate and tempCrate.Parent then
			tempCrate:Destroy()
		end
		if tempPet and tempPet.Parent then
			tempPet:Destroy()
		end
		if tempSilhouette and tempSilhouette.Parent then
			tempSilhouette:Destroy()
		end
		if tempVfx.Parent then
			tempVfx:Destroy()
		end
		for _, tpl in pairs(thumbTemplates) do
			if tpl.model then
				pcall(function()
					tpl.model:Destroy()
				end)
			end
		end
		table.clear(thumbTemplates)
		PetRevealArenaBuilder.ApplyAtmosphere(stage, rarity, false, false)

		-- Restore Lighting effects unconditionally
		Lighting.ClockTime = savedLighting.ClockTime
		Lighting.Brightness = savedLighting.Brightness
		Lighting.ExposureCompensation = savedLighting.ExposureCompensation
		Lighting.Ambient = savedLighting.Ambient
		Lighting.OutdoorAmbient = savedLighting.OutdoorAmbient
		Lighting.ColorShift_Top = savedLighting.ColorShift_Top
		if atmo and savedAtmo then
			atmo.Color = savedAtmo.Color
			atmo.Decay = savedAtmo.Decay
			atmo.Density = savedAtmo.Density
			atmo.Haze = savedAtmo.Haze
		end
		if sunRays and savedSunRays then
			sunRays.Intensity = savedSunRays.Intensity
		end
		if dof and savedDof then
			dof.Enabled = savedDof.Enabled
			dof.FocusDistance = savedDof.FocusDistance
			dof.InFocusRadius = savedDof.InFocusRadius
			dof.FarIntensity = savedDof.FarIntensity
			dof.NearIntensity = savedDof.NearIntensity
		end
		if bloom and savedBloom then
			bloom.Intensity = savedBloom.Intensity
			bloom.Size = savedBloom.Size
			bloom.Threshold = savedBloom.Threshold
		end

		-- Restore Camera unconditionally to interactive gameplay control (fixes stuck camera after hatch cinematic!)
		local function restoreGameplayCamera()
			local curCam = Workspace.CurrentCamera
			if not curCam then
				return
			end
			local char = localPlayer.Character
			local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
			curCam.CameraType = Enum.CameraType.Custom
			curCam.FieldOfView = origFOV
			if hum and hum.Parent then
				curCam.CameraSubject = hum
			elseif origCamSubject and origCamSubject.Parent then
				curCam.CameraSubject = origCamSubject
			end
			pcall(function()
				if UserInputService.MouseBehavior == Enum.MouseBehavior.LockCurrentPosition then
					UserInputService.MouseBehavior = Enum.MouseBehavior.Default
				end
			end)
		end

		restoreGameplayCamera()

		-- Restore HUD & mobile TouchGui controls
		pcall(function()
			UserInputService.ModalEnabled = origModalEnabled
		end)
		if touchCtrlFrame and touchCtrlFrame:IsA("GuiObject") and origTouchCtrlVisible ~= nil then
			touchCtrlFrame.Visible = origTouchCtrlVisible
		end
		for sg, wasEnabled in pairs(hiddenGuis) do
			if sg.Parent then
				sg.Enabled = wasEnabled
			end
		end
		table.clear(hiddenGuis)

		if ui.gui.Parent then
			ui.gui:Destroy()
		end

		-- Deferred safety assertion in case Roblox CameraModule raced on the frame the GUI was destroyed
		task.defer(function()
			if not isPlaying then
				restoreGameplayCamera()
			end
		end)
		task.delay(0.12, function()
			if not isPlaying then
				local curCam = Workspace.CurrentCamera
				if curCam and curCam.CameraType ~= Enum.CameraType.Custom then
					restoreGameplayCamera()
				end
			end
		end)
	end

	local ok, err = pcall(function()
		local spec = AnimalConfig.GetById(params.speciesId)
		local variantIdx = params.variant or (if spec then ((spec.indexNumber % 3) + 1) else 1)
		local sc = math.clamp(tonumber(params.sizeScale) or GameConfig.ComputeCrateScale(rarity), 0.90, 1.38)
		local pedestalBasePos = STAGE_ORIGIN + Vector3.new(0, PEDESTAL_TOP_REL_Y, 0)
		local crateCF = CFrame.new(pedestalBasePos) * CFrame.Angles(0, math.rad(165), 0)

		tempCrate = AnimalVisualBuilder.BuildCrateModel(rarity :: any, biomeId, sc, {
			isBuried = false,
			canCollide = false,
			showBeacon = false,
			variant = variantIdx,
		})
		if tempCrate then
			tempCrate.Name = "CinematicStageCrate"
			tempCrate:PivotTo(crateCF)
			tempCrate.Parent = stage
		end

		-- Brief fade veil + slide-in black bars (full-width bleed for mobile notches)
		ui.fadeVeil.BackgroundTransparency = 0.25
		TweenService:Create(ui.fadeVeil, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { BackgroundTransparency = 1 }):Play()
		TweenService:Create(ui.topBar, TweenInfo.new(0.28, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Position = UDim2.fromScale(-0.04, -0.005) }):Play()
		TweenService:Create(ui.botBar, TweenInfo.new(0.28, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Position = UDim2.fromScale(-0.04, 0.86) }):Play()

		if cam then
			cam.CameraType = Enum.CameraType.Scriptable
		end

		Lighting.ClockTime = arenaTheme.clockTime
		Lighting.Brightness = math.min(arenaTheme.brightness, 1.45)
		Lighting.ExposureCompensation = -0.10
		Lighting.Ambient = arenaTheme.ambient:Lerp(Color3.fromRGB(72, 78, 96), 0.35)
		Lighting.OutdoorAmbient = arenaTheme.outdoorAmbient:Lerp(Color3.fromRGB(84, 92, 112), 0.35)
		Lighting.ColorShift_Top = arenaTheme.colorShiftTop
		if atmo then
			atmo.Color = arenaTheme.atmoColor
			atmo.Decay = arenaTheme.atmoDecay
			atmo.Density = arenaTheme.atmoDensity
			atmo.Haze = arenaTheme.atmoHaze
		end
		if sunRays then
			sunRays.Intensity = math.min(arenaTheme.sunRaysIntensity, 0.04)
		end
		if bloom and savedBloom and not params.lowVFX then
			bloom.Intensity = math.clamp(arenaTheme.bloomIntensity * 0.32, 0.06, 0.16)
			bloom.Size = 10
			bloom.Threshold = math.max(savedBloom.Threshold, 2.25)
		end
		if dof then
			dof.Enabled = true
			dof.InFocusRadius = 15.0
			dof.FarIntensity = 0.28
			dof.NearIntensity = 0
		end

		local globalT0 = os.clock()

		local function stepArenaAndDOF(camPos: Vector3, focusPos: Vector3)
			local el = os.clock() - globalT0
			PetRevealArenaBuilder.StepArenaAnimation(stage, STAGE_ORIGIN, el, arenaTheme.dramaticLevel, isPrimordial)
			if dof then
				dof.FocusDistance = math.max(2, (camPos - focusPos).Magnitude)
			end
		end

		-- PHASE 1: Wide Sanctuary Establishing Shot pushing toward Pedestal Crate
		playSFX(SoundConfig.SFX.HatchCharge, 0.52, 0.92, activeSounds, "HatchChargeSFX")
		local p1Dur = profile.crateDur
		local p1Start = os.clock()
		while not aborted and (os.clock() - p1Start) < p1Dur do
			local el = os.clock() - p1Start
			local a = math.clamp(el / p1Dur, 0, 1)
			local easeA = 1 - math.pow(1 - a, 2)
			local yaw = -0.16 + easeA * 0.16
			local dist = 23.5 - easeA * 8.5
			local camY = pedestalBasePos.Y + 6.6 - easeA * 2.2
			local camPos = pedestalBasePos + Vector3.new(math.sin(yaw) * dist, camY - pedestalBasePos.Y, math.cos(yaw) * dist)
			local lookPos = pedestalBasePos + Vector3.new(0, 1.45 * sc, 0)
			if tempCrate and tempCrate.Parent then
				local wobble = math.sin(el * (22 + a * 26)) * (0.06 + a * 0.14)
				local hop = math.abs(math.sin(el * 11)) * (0.18 + a * 0.55)
				tempCrate:PivotTo(crateCF * CFrame.new(0, hop, 0) * CFrame.Angles(wobble, a * 1.8, -wobble * 0.7))
			end
			if cam then
				cam.CFrame = CFrame.lookAt(camPos, lookPos)
				cam.FieldOfView = 54 - easeA * 4
			end
			stepArenaAndDOF(camPos, lookPos)
			RunService.RenderStepped:Wait()
		end
		if aborted then
			return
		end

		local function getCachedThumb(spId: string, mutId: string): ReelThumbTemplate?
			local key = spId .. "|" .. mutId
			local cached = thumbTemplates[key]
			if cached then
				return cached
			end
			local built = buildReelThumbTemplate(spId, mutId)
			if built then
				thumbTemplates[key] = built
			end
			return built
		end

		local function populateAndSpinReel(
			cardSpecs: { ReelCardSpec },
			titleTxt: string,
			wrapPos: UDim2,
			winIdx: number,
			dur: number,
			stepScene: (el: number, a: number) -> ()
		)
			local totalCards = #cardSpecs
			local cardW = 92
			local cardH = 86
			local stride = 100
			local halfCard = 46

			ui.rouletteWrap.Position = wrapPos
			ui.rHeader.Text = titleTxt
			ui.reelTrack.Size = UDim2.new(0, totalCards * stride, 1, 0)
			ui.reelTrack:ClearAllChildren()

			for i, item in ipairs(cardSpecs) do
				local mCol = item.color
				local card = Instance.new("Frame")
				card.Name = "ReelCard_" .. i
				card.Position = UDim2.fromOffset((i - 1) * stride, 3)
				card.Size = UDim2.fromOffset(cardW, cardH)
				card.BackgroundColor3 = Color3.new(1, 1, 1)
				card.BorderSizePixel = 0
				card.ZIndex = 17
				card.Parent = ui.reelTrack
				Instance.new("UICorner", card).CornerRadius = UDim.new(0, 10)
				local cGrad = Instance.new("UIGradient")
				cGrad.Rotation = 90
				cGrad.Color = ColorSequence.new(mCol:Lerp(Color3.new(1, 1, 1), 0.14), mCol:Lerp(Color3.fromRGB(16, 18, 28), 0.36))
				cGrad.Parent = card
				local cSt = Instance.new("UIStroke")
				cSt.Thickness = 2.0
				cSt.Color = mCol:Lerp(Color3.new(1, 1, 1), 0.35)
				cSt.Parent = card

				local gloss = Instance.new("Frame")
				gloss.Size = UDim2.new(0.88, 0, 0.28, 0)
				gloss.Position = UDim2.fromScale(0.06, 0.05)
				gloss.BackgroundColor3 = Color3.new(1, 1, 1)
				gloss.BackgroundTransparency = 0.76
				gloss.BorderSizePixel = 0
				gloss.ZIndex = 18
				gloss.Parent = card
				Instance.new("UICorner", gloss).CornerRadius = UDim.new(0, 6)

				local vpHolder = Instance.new("Frame")
				vpHolder.Name = "ThumbHolder"
				vpHolder.Size = UDim2.fromOffset(52, 50)
				vpHolder.Position = UDim2.new(0.5, -26, 0, 3)
				vpHolder.BackgroundTransparency = 1
				vpHolder.Interactable = false
				vpHolder.ZIndex = 18
				vpHolder.Parent = card
				populateReelCardViewport(vpHolder, getCachedThumb(item.speciesId, item.mutation))

				local cLbl = Instance.new("TextLabel")
				cLbl.Size = UDim2.new(1, -6, 0, 16)
				cLbl.Position = UDim2.new(0, 3, 1, -32)
				cLbl.BackgroundTransparency = 1
				cLbl.Text = item.title
				cLbl.TextColor3 = Color3.new(1, 1, 1)
				cLbl.Font = Enum.Font.FredokaOne
				cLbl.TextSize = 12
				cLbl.TextTruncate = Enum.TextTruncate.AtEnd
				cLbl.ZIndex = 19
				cLbl.Parent = card
				local clSt = Instance.new("UIStroke")
				clSt.Thickness = 1.8
				clSt.Color = Color3.fromRGB(10, 12, 18)
				clSt.Parent = cLbl

				local mLbl = Instance.new("TextLabel")
				mLbl.Size = UDim2.new(1, -6, 0, 13)
				mLbl.Position = UDim2.new(0, 3, 1, -15)
				mLbl.BackgroundTransparency = 1
				mLbl.Text = item.subTitle
				mLbl.TextColor3 = Color3.fromRGB(255, 236, 142)
				mLbl.Font = Enum.Font.FredokaOne
				mLbl.TextSize = 10
				mLbl.TextTruncate = Enum.TextTruncate.AtEnd
				mLbl.ZIndex = 19
				mLbl.Parent = card
				local mlSt = Instance.new("UIStroke")
				mlSt.Thickness = 1.5
				mlSt.Color = Color3.fromRGB(10, 12, 18)
				mlSt.Parent = mLbl
			end

			ui.rouletteWrap.Visible = true
			local rouStart = os.clock()
			local startIdxFloat = 3.0
			local lastCenterIdx = -1

			while not aborted and (os.clock() - rouStart) < dur do
				local el = os.clock() - rouStart
				local a = math.clamp(el / dur, 0, 1)
				local easeSpin = 1 - math.pow(1 - a, 3.4)
				local curIdxFloat = startIdxFloat + (winIdx - startIdxFloat) * easeSpin
				local centerX = math.round((curIdxFloat - 1) * stride + halfCard)
				ui.reelTrack.Position = UDim2.new(0.5, -centerX, 0.5, 0)

				local curIdx = math.clamp(math.round(curIdxFloat), 1, totalCards)
				if curIdx ~= lastCenterIdx then
					lastCenterIdx = curIdx
					local item = cardSpecs[curIdx]
					ui.hlStroke.Color = item.color:Lerp(Color3.new(1, 1, 1), 0.25)
					ui.reelResultLbl.Text = item.readoutText
					ui.reelResultLbl.TextColor3 = item.color:Lerp(Color3.new(1, 1, 1), 0.28)
					playSFX(SoundConfig.SFX.LassoPullTick, 0.52 + a * 0.30, 0.88 + a * 0.48, activeSounds)
				end

				stepScene(el, a)
				RunService.RenderStepped:Wait()
			end

			if not aborted then
				ui.reelTrack.Position = UDim2.new(0.5, -((winIdx - 1) * stride + halfCard), 0.5, 0)
				local winItem = cardSpecs[winIdx]
				if winItem then
					ui.hlStroke.Color = winItem.color:Lerp(Color3.new(1, 1, 1), 0.32)
					ui.reelResultLbl.Text = winItem.readoutText
					ui.reelResultLbl.TextColor3 = winItem.color:Lerp(Color3.new(1, 1, 1), 0.35)
				end
				local lockT0 = os.clock()
				while not aborted and (os.clock() - lockT0) < 0.24 do
					stepScene(dur, 1)
					RunService.RenderStepped:Wait()
				end
			end

			ui.rouletteWrap.Visible = false
		end

		-- PHASE 2A: Crate Burst -> 3D Pet Silhouette Teaser on Pedestal (NO UI Reel)
		local totalCards = 22
		local winIdx = 18
		local petYawNow = 0.24
		local baseCamDist = 11.6
		local baseCamHeight = pedestalBasePos.Y + 4.1

		-- Sub-step A: Crate Lift & Squash Burst (0.36s)
		local burstDur = 0.36
		local burstStart = os.clock()
		while not aborted and (os.clock() - burstStart) < burstDur do
			local el = os.clock() - burstStart
			local a = math.clamp(el / burstDur, 0, 1)
			local easeA = 1 - math.pow(1 - a, 2)
			local yaw = easeA * 0.10
			local dist = 15.0 - easeA * 2.0
			local camY = pedestalBasePos.Y + 4.4 - easeA * 0.15
			local camPos = pedestalBasePos + Vector3.new(math.sin(yaw) * dist, camY - pedestalBasePos.Y, math.cos(yaw) * dist)
			local lookPos = pedestalBasePos + Vector3.new(0, 1.65 * sc, 0)
			if tempCrate and tempCrate.Parent then
				local sq = if a > 0.72 then math.max(0.28, 1.0 - ((a - 0.72) / 0.28) * 0.72) else (1 + math.sin(el * 32) * 0.08)
				tempCrate:PivotTo(crateCF * CFrame.new(0, 0.4 + a * 1.1, 0) * CFrame.Angles(0, a * 4.5, 0))
				pcall(function()
					(tempCrate :: Model):ScaleTo(sq)
				end)
			end
			if cam then
				cam.CFrame = CFrame.lookAt(camPos, lookPos)
				cam.FieldOfView = 50 + (profile.fovPeak - 50) * (easeA * 0.42)
			end
			stepArenaAndDOF(camPos, lookPos)
			RunService.RenderStepped:Wait()
		end

		if tempCrate and tempCrate.Parent then
			tempCrate:Destroy()
			tempCrate = nil
		end
		if aborted then
			return
		end

		ui.impactFlash.BackgroundTransparency = 0.58
		TweenService:Create(ui.impactFlash, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { BackgroundTransparency = 1 }):Play()
		playSFX(SoundConfig.SFX.HatchOpen, 0.84, 1.04, activeSounds, "HatchOpenSFX")
		spawnRingWave(tempVfx, pedestalBasePos + Vector3.new(0, 1.6, 0), 1.6, 10.5, 0.28, rarCol, 0.45)

		-- Sub-step B: 3D Pet Silhouette Teaser on Pedestal (No UI Box)
		local spPool = getSpeciesPoolForTier(rarity, params.speciesId)
		local decoys: { any } = {}
		for _, sp in ipairs(spPool) do
			if sp.id ~= params.speciesId then
				table.insert(decoys, sp)
			end
		end
		if #decoys == 0 then
			decoys = spPool
		end

		local stepDurs = { 0.09, 0.11, 0.13, 0.16, 0.20, 0.28 }
		local silSpecies: { string } = {}
		local lastDecoyId = ""
		local decoyIdx = ((tier - 1) % #decoys) + 1
		for stepIdx = 1, #stepDurs - 1 do
			local chosen = decoys[decoyIdx]
			if #decoys > 1 and chosen.id == lastDecoyId then
				decoyIdx = (decoyIdx % #decoys) + 1
				chosen = decoys[decoyIdx]
			end
			lastDecoyId = chosen.id
			table.insert(silSpecies, chosen.id)
			decoyIdx = (decoyIdx % #decoys) + 1
		end
		table.insert(silSpecies, params.speciesId)

		local totalTeaserDur = 0
		for _, d in ipairs(stepDurs) do
			totalTeaserDur += d
		end
		local elapsedBefore = 0
		for stepIdx, stepDur in ipairs(stepDurs) do
			if aborted then
				break
			end
			if tempSilhouette and tempSilhouette.Parent then
				tempSilhouette:Destroy()
				tempSilhouette = nil
			end

			local tpl = getCachedThumb(silSpecies[stepIdx], "None")
			local silHoverY = pedestalBasePos.Y + 1.8
			if tpl and tpl.model then
				local sil = tpl.model:Clone()
				sil.Name = "CinematicSilhouetteClone"
				applySilhouetteStyle(sil, rarCol)
				local _, rawSz = sil:GetBoundingBox()
				local rawMax = math.max(rawSz.X, rawSz.Y, rawSz.Z, 1.0)
				local silScale = math.clamp(4.8 / rawMax, 0.45, 1.85)
				pcall(function()
					sil:ScaleTo(silScale)
				end)
				sil.Parent = stage
				tempSilhouette = sil
				local footBotRel, _ = AnimalVisualBuilder.GetModelVerticalBounds(sil)
				silHoverY = pedestalBasePos.Y + 0.92 - footBotRel
			end

			local stepProg = (stepIdx - 1) / math.max(1, #stepDurs - 1)
			playSFX(SoundConfig.SFX.LassoPullTick, 0.56 + stepProg * 0.28, 0.90 + stepProg * 0.46, activeSounds)
			if stepIdx == #stepDurs then
				spawnRingWave(tempVfx, pedestalBasePos + Vector3.new(0, 1.8, 0), 1.4, 8.8, 0.26, rarCol, 0.42)
			end

			local stepStart = os.clock()
			while not aborted and (os.clock() - stepStart) < stepDur do
				local silEl = os.clock() - stepStart
				local overallA = math.clamp((elapsedBefore + silEl) / totalTeaserDur, 0, 1)
				local overallEase = 1 - math.pow(1 - overallA, 2.0)
				local yaw = 0.10 + overallEase * 0.14
				local dist = 13.0 - overallEase * 1.4
				local camY = pedestalBasePos.Y + 4.25 - overallEase * 0.15
				local camPos = Vector3.new(STAGE_ORIGIN.X + math.sin(yaw) * dist, camY, STAGE_ORIGIN.Z + math.cos(yaw) * dist)
				local lookPos = Vector3.new(STAGE_ORIGIN.X, pedestalBasePos.Y + 1.65 * sc + overallEase * 0.55, STAGE_ORIGIN.Z)
				petYawNow = yaw
				baseCamDist = dist
				baseCamHeight = camY
				if tempSilhouette and tempSilhouette.Parent then
					tempSilhouette:PivotTo(
						CFrame.new(STAGE_ORIGIN.X, silHoverY + math.sin(silEl * 6.0) * 0.16, STAGE_ORIGIN.Z)
							* CFrame.Angles(0, math.rad(175) + silEl * 0.65, 0)
					)
				end
				if cam then
					cam.CFrame = CFrame.lookAt(camPos, lookPos)
					cam.FieldOfView = 50 + (profile.fovPeak - 50) * (0.42 + overallEase * 0.58)
				end
				stepArenaAndDOF(camPos, lookPos)
				RunService.RenderStepped:Wait()
			end
			elapsedBefore += stepDur
		end

		if tempSilhouette and tempSilhouette.Parent then
			tempSilhouette:Destroy()
			tempSilhouette = nil
		end
		if aborted then
			return
		end

		-- Sub-step C: Unveil Base (Unmutated) Live 3D Hero Pet on Pedestal
		ui.impactFlash.BackgroundTransparency = 0.55
		TweenService:Create(ui.impactFlash, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { BackgroundTransparency = 1 }):Play()
		playSFX(SoundConfig.SFX.HatchSparkle, 0.62, 1.04, activeSounds, "HatchUnveilSFX")

		local buildScale = math.clamp(tonumber(params.sizeRatio) or 1.0, 0.85, 1.65)
		local heroPet = spawnLiveHeroPet(stage, params.speciesId, buildScale, "None", 0, pedestalBasePos, nil)
		tempPet = heroPet.model
		local lockedPetScale = heroPet.scaleUsed
		local petAnimT0 = os.clock()

		local function stepHeroPetLive(camPos: Vector3, lookPos: Vector3, petState: HeroPetState)
			local pEl = os.clock() - petAnimT0
			if petState.isVoxel then
				local stepMode = petState.animMode
				if (petState.model:GetAttribute("IsBlenderMesh") == true or params.speciesId == "AncientCelestialGuardian" or params.speciesId == "AbyssalShark" or params.speciesId == "CrystalWolf") and pEl >= 1.15 then
					stepMode = "Mount"
				end
				VoxelPets.StepRig(petState.model, stepMode :: any, pEl, 0)
			end
			local bob = math.sin(pEl * 2.6) * 0.22
			local swayTilt = if petState.isVoxel then 0 else math.sin(pEl * 2.8) * 0.05
			petState.model:PivotTo(CFrame.new(STAGE_ORIGIN.X, petState.petHoverBaseY + bob, STAGE_ORIGIN.Z) * CFrame.Angles(0, math.rad(175) + pEl * 0.42, swayTilt))
			stepArenaAndDOF(camPos, lookPos)
		end

		-- Brief 0.38s base pet showcase beat before rolling mutation
		local baseBeatStart = os.clock()
		while not aborted and (os.clock() - baseBeatStart) < 0.38 and heroPet.model.Parent do
			local lookPos = Vector3.new(STAGE_ORIGIN.X, pedestalBasePos.Y + heroPet.petHeight * 0.56 + 0.55, STAGE_ORIGIN.Z)
			local camPos = Vector3.new(STAGE_ORIGIN.X + math.sin(petYawNow) * baseCamDist, baseCamHeight, STAGE_ORIGIN.Z + math.cos(petYawNow) * baseCamDist)
			if cam then
				cam.CFrame = CFrame.lookAt(camPos, lookPos)
			end
			stepHeroPetLive(camPos, lookPos, heroPet)
			RunService.RenderStepped:Wait()
		end
		if aborted then
			return
		end

		-- PHASE 2B: Roll Mutation on THAT Pet (Card Viewports Show Actual Species + Card's Mutation)
		local actualMut = tostring(params.mutation or "None")
		if not (GameConfig.MUTATIONS :: any)[actualMut] then
			actualMut = "None"
		end
		local curatedMuts = { actualMut, "None", "Golden", "Diamond", "Fractured", "Bloom", "Neon", "Rainbow", "Celestial" }
		local mutPool: { string } = {}
		local mutSeen: { [string]: boolean } = {}
		for _, mId in ipairs(curatedMuts) do
			if (GameConfig.MUTATIONS :: any)[mId] and not mutSeen[mId] then
				mutSeen[mId] = true
				table.insert(mutPool, mId)
				if #mutPool >= 7 then
					break
				end
			end
		end

		local mutCards: { ReelCardSpec } = {}
		for i = 1, totalCards do
			local mId = if i == winIdx then actualMut else mutPool[((i * 3 + tier) % #mutPool) + 1]
			local mDef = (GameConfig.MUTATIONS :: any)[mId] or GameConfig.MUTATIONS.None
			local mCol: Color3 = mDef.color or Color3.fromRGB(210, 220, 232)
			local mLabel = tostring(mDef.label or mId)
			local mMult = "x" .. FormatUtil.Multiplier(mDef.multiplier or 1)
			table.insert(mutCards, {
				title = mLabel,
				subTitle = mMult,
				speciesId = params.speciesId,
				mutation = mId,
				color = mCol,
				readoutText = string.upper(mLabel) .. "  •  " .. mMult,
			})
		end

		local mutRollDur = math.max(1.65, profile.rouletteDur)
		populateAndSpinReel(mutCards, "Rolling Mutation...", UDim2.fromScale(0.5, 0.78), winIdx, mutRollDur, function(_el: number, _a: number)
			local lookPos = Vector3.new(STAGE_ORIGIN.X, pedestalBasePos.Y + heroPet.petHeight * 0.56 + 0.55, STAGE_ORIGIN.Z)
			local camPos = Vector3.new(STAGE_ORIGIN.X + math.sin(petYawNow) * baseCamDist, baseCamHeight, STAGE_ORIGIN.Z + math.cos(petYawNow) * baseCamDist)
			if cam then
				cam.CFrame = CFrame.lookAt(camPos, lookPos)
			end
			stepHeroPetLive(camPos, lookPos, heroPet)
		end)
		if aborted then
			return
		end

		-- PHASE 3: Apply Mutation onto Live Hero Pet + Retract Black Bars + Rarity VFX + Result UI
		TweenService:Create(ui.topBar, TweenInfo.new(0.36, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Position = UDim2.fromScale(-0.04, -0.155) }):Play()
		TweenService:Create(ui.botBar, TweenInfo.new(0.36, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Position = UDim2.fromScale(-0.04, 1.01) }):Play()
		TweenService:Create(ui.skipBtn, TweenInfo.new(0.36, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Position = UDim2.new(1, -22, 0.032, 0) }):Play()

		local mutDefFinal = (GameConfig.MUTATIONS :: any)[actualMut] or GameConfig.MUTATIONS.None
		local mutColFinal: Color3 = mutDefFinal.color or secCol
		if actualMut ~= "None" then
			ui.impactFlash.BackgroundColor3 = mutColFinal:Lerp(Color3.new(1, 1, 1), 0.18)
			ui.impactFlash.BackgroundTransparency = 0.44
			TweenService:Create(ui.impactFlash, TweenInfo.new(0.28, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { BackgroundTransparency = 1 }):Play()
			playSFX(SoundConfig.SFX.HatchReveal, 0.79, 1.04, activeSounds, "HatchRevealSFX")
			playSFX(SoundConfig.SFX.HatchSparkle, 0.92, 1.08, activeSounds)
			spawnRingWave(tempVfx, pedestalBasePos + Vector3.new(0, 2.2, 0), 2.0, 14.0, 0.34, mutColFinal, 0.55)
			spawnRadialBurst(tempVfx, pedestalBasePos + Vector3.new(0, 2.2, 0), mutColFinal, Color3.new(1, 1, 1), if params.lowVFX then 22 else 44, 10, 24, 0.80)

			local curAnimElapsed = os.clock() - petAnimT0
			if heroPet.model and heroPet.model.Parent then
				heroPet.model:Destroy()
			end
			heroPet = spawnLiveHeroPet(stage, params.speciesId, buildScale, actualMut, curAnimElapsed, pedestalBasePos, lockedPetScale)
			tempPet = heroPet.model
		else
			ui.impactFlash.BackgroundTransparency = 0.58
			TweenService:Create(ui.impactFlash, TweenInfo.new(0.24, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { BackgroundTransparency = 1 }):Play()
			playSFX(SoundConfig.SFX.HatchReveal, 0.79, 1.02, activeSounds, "HatchRevealSFX")
		end

		local petHeight = heroPet.petHeight
		local orbitBaseDist = heroPet.orbitBaseDist
		local heroCloseDist = heroPet.heroCloseDist
		local fxUpdaters: { (el: number) -> () } = {}
		spawnTierRevealEffects(profile.effectStyle, pedestalBasePos, rarCol, secCol, params.lowVFX, tempVfx, fxUpdaters)

		-- Populate & Show Result UI (Top Header + Mid-Left Pet Info Card + Continue Button)
		local mut = actualMut
		local spName = if spec then spec.name else params.speciesId
		local inc = AnimalConfig.ComputeIncomePerSec({
			uid = "",
			speciesId = params.speciesId,
			sizeRatio = tonumber(params.sizeRatio) or 1.0,
			weightKg = tonumber(params.weightKg) or 5.0,
			mutation = mut :: any,
			locked = false,
			acquiredAt = 0,
		})
		local oddsDen = params.oddsDenom or GameConfig.ComputePullOddsDenominator(rarity, mut)
		ui.petNameLbl.Text = if mut ~= "None" then (tostring(mutDefFinal.label or mut) .. " " .. spName) else spName
		ui.petNameLbl.TextColor3 = rarCol:Lerp(Color3.new(1, 1, 1), 0.35)
		ui.rarityLbl.Text = rarity
		RarityEffects.ApplyTextEffect(ui.rarityLbl, rarity)

		ui.infoNameLbl.Text = spName
		ui.infoRarityLbl.Text = if mut ~= "None" then (tostring(mutDefFinal.label or mut) .. " " .. rarity) else rarity
		ui.infoRarityLbl.TextColor3 = if mut ~= "None" then mutColFinal:Lerp(Color3.new(1, 1, 1), 0.25) else rarCol:Lerp(Color3.new(1, 1, 1), 0.25)
		ui.infoIncomeLbl.Text = string.format("+$%s/s", FormatUtil.Number(inc))
		ui.infoMetaLbl.Text = string.format("%.2fx Size • %s KG • 1 in %s", tonumber(params.sizeRatio) or 1, FormatUtil.Weight(tonumber(params.weightKg) or 5), FormatUtil.Number(oddsDen))

		ui.resultHeader.Visible = true
		ui.petInfoCard.Visible = true
		ui.resultFooter.Visible = true
		TweenService:Create(ui.resScale, TweenInfo.new(0.32, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
		TweenService:Create(ui.petInfoScale, TweenInfo.new(0.34, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()

		-- PHASE 4: Full 360-Degree Sanctuary Orbit -> Smooth Hero Close-Up Finish
		local revStart = os.clock()
		local holdDur = profile.revealHoldDur
		local orbitFraction = 0.76
		while not aborted and not continueClicked and (os.clock() - revStart) < holdDur and heroPet.model.Parent do
			local el = os.clock() - revStart
			local a = math.clamp(el / holdDur, 0, 1)
			local lookPos = Vector3.new(STAGE_ORIGIN.X, pedestalBasePos.Y + petHeight * 0.56 + 0.55, STAGE_ORIGIN.Z)

			local orbitYaw: number
			local camDist: number
			local camHeight: number
			local camFov: number
			if a <= orbitFraction then
				local t = a / orbitFraction
				local s = t * t * (3 - 2 * t)
				orbitYaw = 0.24 + s * (math.pi * 2)
				camDist = orbitBaseDist
				camHeight = lookPos.Y + 1.35 + math.sin(s * math.pi) * 2.25
				camFov = profile.fovPeak - s * 4
			else
				local u = (a - orbitFraction) / (1 - orbitFraction)
				local e = 1 - math.pow(1 - u, 3)
				orbitYaw = 0.24 * (1 - e) + 0.06 * e
				camDist = orbitBaseDist + (heroCloseDist - orbitBaseDist) * e
				camHeight = lookPos.Y + 1.35 * (1 - e) + 0.75 * e
				camFov = (profile.fovPeak - 4) + (44 - (profile.fovPeak - 4)) * e
			end
			local camPos = Vector3.new(
				STAGE_ORIGIN.X + math.sin(orbitYaw) * camDist,
				camHeight,
				STAGE_ORIGIN.Z + math.cos(orbitYaw) * camDist
			)

			for _, fn in ipairs(fxUpdaters) do
				fn(el)
			end
			if cam then
				cam.CFrame = CFrame.lookAt(camPos, lookPos)
				cam.FieldOfView = camFov
			end
			stepHeroPetLive(camPos, lookPos, heroPet)
			RunService.RenderStepped:Wait()
		end

		-- Smooth short fade out before restoring gameplay view
		if ui.fadeVeil.Parent then
			TweenService:Create(ui.fadeVeil, TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { BackgroundTransparency = 0.35 }):Play()
			task.wait(0.14)
		end
	end)

	cleanup()
	if not ok then
		warn("[HatchCinematicController] Reveal error: " .. tostring(err))
	end
	if params.onComplete then
		params.onComplete()
	end
end

function HatchCinematicController.Enqueue(params: HatchRevealRequest)
	table.insert(queue, params)
	if isPlaying then
		return
	end
	isPlaying = true
	task.spawn(function()
		while #queue > 0 do
			local nextReq = table.remove(queue, 1)
			if nextReq then
				local okRun, runErr = pcall(runSingleCinematic, nextReq)
				if not okRun then
					warn("[HatchCinematicController] Queue runner error: " .. tostring(runErr))
					local curCam = Workspace.CurrentCamera
					if curCam then
						curCam.CameraType = Enum.CameraType.Custom
						local char = localPlayer.Character
						local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
						if hum then
							curCam.CameraSubject = hum
						end
					end
				end
			end
		end
		isPlaying = false
		local curCam = Workspace.CurrentCamera
		if curCam and curCam.CameraType ~= Enum.CameraType.Custom then
			curCam.CameraType = Enum.CameraType.Custom
			local char = localPlayer.Character
			local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
			if hum then
				curCam.CameraSubject = hum
			end
		end
	end)
end

return HatchCinematicController
