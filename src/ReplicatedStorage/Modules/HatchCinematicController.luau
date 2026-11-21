--!strict
-- HatchCinematicController.luau
-- Isolated Magical Sanctuary Pet Reveal Cinematic System (Mythic+, Toggleable in Settings).
-- Uses a reusable client-only open-air Magical Sanctuary stage isolated from cages to prevent
-- pet occlusion, with rarity roulette, tier-based reveal VFX, smooth RenderStepped camera,
-- animated letterbox bars, Skip / Continue controls, respawn safety, and zero duplicate ownership.

local Debris = game:GetService("Debris")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Config = ReplicatedStorage:WaitForChild("Config")
local Modules = ReplicatedStorage:WaitForChild("Modules")

local GameConfig = require(Config:WaitForChild("GameConfig"))
local AnimalConfig = require(Config:WaitForChild("AnimalConfig"))
local SoundConfig = require(Config:WaitForChild("SoundConfig"))
local AnimalVisualBuilder = require(Modules:WaitForChild("AnimalVisualBuilder"))
local VoxelPets = require(Modules:WaitForChild("VoxelPets"))
local RarityEffects = require(Modules:WaitForChild("RarityEffects"))
local FormatUtil = require(Modules:WaitForChild("FormatUtil"))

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
local PEDESTAL_TOP_REL_Y = 1.85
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
		revealHoldDur = 3.60,
		rouletteSteps = 16,
		primary = Color3.fromRGB(255, 62, 108),
		secondary = Color3.fromRGB(255, 178, 196),
		fovPeak = 55,
	},
	Cosmic = {
		effectStyle = "cosmicVortex",
		crateDur = 1.02,
		rouletteDur = 1.62,
		revealHoldDur = 4.00,
		rouletteSteps = 18,
		primary = Color3.fromRGB(118, 92, 255),
		secondary = Color3.fromRGB(64, 224, 255),
		fovPeak = 56,
	},
	Secret = {
		effectStyle = "cosmicVortex",
		crateDur = 1.08,
		rouletteDur = 1.70,
		revealHoldDur = 4.20,
		rouletteSteps = 19,
		primary = Color3.fromRGB(32, 234, 198),
		secondary = Color3.fromRGB(128, 255, 242),
		fovPeak = 56,
	},
	Eternal = {
		effectStyle = "divineRays",
		crateDur = 1.14,
		rouletteDur = 1.78,
		revealHoldDur = 4.40,
		rouletteSteps = 20,
		primary = Color3.fromRGB(255, 218, 98),
		secondary = Color3.fromRGB(255, 148, 52),
		fovPeak = 56,
	},
	Divine = {
		effectStyle = "divineRays",
		crateDur = 1.20,
		rouletteDur = 1.88,
		revealHoldDur = 4.60,
		rouletteSteps = 21,
		primary = Color3.fromRGB(255, 248, 206),
		secondary = Color3.fromRGB(255, 204, 86),
		fovPeak = 57,
	},
	Infinity = {
		effectStyle = "infinityDistortion",
		crateDur = 1.26,
		rouletteDur = 1.98,
		revealHoldDur = 4.80,
		rouletteSteps = 22,
		primary = Color3.fromRGB(68, 202, 255),
		secondary = Color3.fromRGB(224, 248, 255),
		fovPeak = 58,
	},
	Astral = {
		effectStyle = "infinityDistortion",
		crateDur = 1.30,
		rouletteDur = 2.05,
		revealHoldDur = 5.00,
		rouletteSteps = 22,
		primary = Color3.fromRGB(186, 128, 255),
		secondary = Color3.fromRGB(92, 186, 255),
		fovPeak = 58,
	},
	Omega = {
		effectStyle = "singularityHole",
		crateDur = 1.34,
		rouletteDur = 2.15,
		revealHoldDur = 5.20,
		rouletteSteps = 23,
		primary = Color3.fromRGB(255, 58, 92),
		secondary = Color3.fromRGB(255, 168, 62),
		fovPeak = 59,
	},
	Singularity = {
		effectStyle = "singularityHole",
		crateDur = 1.40,
		rouletteDur = 2.25,
		revealHoldDur = 5.50,
		rouletteSteps = 24,
		primary = Color3.fromRGB(142, 62, 255),
		secondary = Color3.fromRGB(24, 218, 255),
		fovPeak = 60,
	},
	Primordial = {
		effectStyle = "primordialFire",
		crateDur = 1.48,
		rouletteDur = 2.40,
		revealHoldDur = 6.00,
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

local function buildStageVoxelPaw(parent: Instance, originCF: CFrame, s: number, col: Color3, prefix: string)
	makeStagePart(prefix .. "_Palm", Vector3.new(1.24 * s, 0.90 * s, 0.16 * s), originCF * CFrame.new(0, -0.24 * s, 0), col, nil, parent)
	makeStagePart(prefix .. "_PalmTop", Vector3.new(0.88 * s, 0.34 * s, 0.16 * s), originCF * CFrame.new(0, 0.28 * s, 0), col, nil, parent)
	for idx, off in ipairs({
		Vector3.new(-0.74, 0.42, 0),
		Vector3.new(-0.26, 0.78, 0),
		Vector3.new(0.26, 0.78, 0),
		Vector3.new(0.74, 0.42, 0),
	}) do
		makeStagePart(prefix .. "_Toe" .. idx, Vector3.new(0.36 * s, 0.40 * s, 0.16 * s), originCF * CFrame.new(off * s), col, nil, parent)
	end
end

local function buildVoxelTree(parent: Instance, baseCF: CFrame, scale: number, tag: string)
	local trunkCol = Color3.fromRGB(118, 72, 36)
	local leafA = Color3.fromRGB(78, 174, 52)
	local leafB = Color3.fromRGB(112, 206, 62)
	makeStagePart(tag .. "_Trunk", Vector3.new(1.3, 4.4, 1.3) * scale, baseCF * CFrame.new(0, 2.2 * scale, 0), trunkCol, nil, parent)
	makeStagePart(tag .. "_CanopyBot", Vector3.new(4.8, 2.1, 4.8) * scale, baseCF * CFrame.new(0, 5.1 * scale, 0), leafA, nil, parent)
	makeStagePart(tag .. "_CanopyMid", Vector3.new(3.7, 1.9, 3.7) * scale, baseCF * CFrame.new(0.2 * scale, 6.7 * scale, -0.1 * scale), leafB, nil, parent)
	makeStagePart(tag .. "_CanopyTop", Vector3.new(2.2, 1.3, 2.2) * scale, baseCF * CFrame.new(-0.1 * scale, 8.0 * scale, 0.1 * scale), leafA, nil, parent)
end

function HatchCinematicController.EnsureStage(): Model
	local existing = Workspace:FindFirstChild(STAGE_MODEL_NAME)
	if existing and existing:IsA("Model") then
		return existing
	end
	if existing then
		existing:Destroy()
	end

	local stage = Instance.new("Model")
	stage.Name = STAGE_MODEL_NAME
	local originCF = CFrame.new(STAGE_ORIGIN)

	local STONE_DARK = Color3.fromRGB(82, 86, 100)
	local STONE_MID = Color3.fromRGB(122, 128, 144)
	local STONE_LIGHT = Color3.fromRGB(164, 170, 186)
	local WOOD_WARM = Color3.fromRGB(162, 98, 44)
	local WOOD_DARK = Color3.fromRGB(104, 58, 24)
	local GRASS_MAIN = Color3.fromRGB(98, 184, 72)
	local MOSS_COL = Color3.fromRGB(114, 208, 60)
	local GOLD_WARM = Color3.fromRGB(255, 206, 56)
	local LANTERN_COL = Color3.fromRGB(255, 224, 96)
	local WHITE = Color3.fromRGB(252, 250, 246)

	-- 1. Open-Air Circular Sanctuary Grass & Stone Plaza Floor
	local floorRoot = makeStagePart(
		"SanctuaryLawn",
		Vector3.new(0.7, 54, 54),
		originCF * CFrame.new(0, -0.35, -4) * CFrame.Angles(0, 0, math.rad(90)),
		GRASS_MAIN,
		Enum.Material.SmoothPlastic,
		stage,
		Enum.PartType.Cylinder
	)
	stage.PrimaryPart = floorRoot

	makeStagePart(
		"SanctuaryStonePlaza",
		Vector3.new(0.76, 15.5, 15.5),
		originCF * CFrame.new(0, -0.34, 0) * CFrame.Angles(0, 0, math.rad(90)),
		STONE_MID,
		Enum.Material.SmoothPlastic,
		stage,
		Enum.PartType.Cylinder
	)

	-- 2. Hero Stepped Pedestal (Top at +1.85, Front Paw Plaque facing +Z camera)
	makeStagePart("PedestalStep1", Vector3.new(8.2, 0.52, 8.2), originCF * CFrame.new(0, 0.26, 0), STONE_DARK, nil, stage)
	makeStagePart("PedestalStep2", Vector3.new(6.8, 0.72, 6.8), originCF * CFrame.new(0, 0.88, 0), STONE_MID, nil, stage)
	makeStagePart("PedestalRim", Vector3.new(5.8, 0.56, 5.8), originCF * CFrame.new(0, 1.52, 0), STONE_LIGHT, nil, stage)

	local glowTop = makeStagePart(
		"PedestalGlowTop",
		Vector3.new(4.95, 0.14, 4.95),
		originCF * CFrame.new(0, PEDESTAL_TOP_REL_Y - 0.04, 0),
		GOLD_WARM,
		Enum.Material.Neon,
		stage
	)
	glowTop:SetAttribute("RarityTintTarget", true)

	-- Front Pedestal Carved Paw Plaque
	makeStagePart("PedestalPlaqueFrame", Vector3.new(2.15, 1.55, 0.28), originCF * CFrame.new(0, 1.12, 2.95), GOLD_WARM, nil, stage)
	makeStagePart("PedestalPlaqueBg", Vector3.new(1.75, 1.22, 0.30), originCF * CFrame.new(0, 1.12, 2.98), Color3.fromRGB(186, 118, 24), nil, stage)
	buildStageVoxelPaw(stage, originCF * CFrame.new(0, 1.12, 3.16), 0.38, GOLD_WARM, "PedestalPaw")

	-- Rotating Magical Rune Ring around Pedestal
	local runeRing = Instance.new("Model")
	runeRing.Name = "RuneRing"
	local runePivot = makeStagePart("RuneCenter", Vector3.new(0.4, 0.4, 0.4), originCF * CFrame.new(0, 0.18, 0), GOLD_WARM, nil, runeRing, nil, 1)
	runeRing.PrimaryPart = runePivot
	for i = 1, 12 do
		local a = (i / 12) * math.pi * 2
		local r = 4.65
		local seg = makeStagePart(
			"RuneSeg_" .. i,
			Vector3.new(1.35, 0.12, 0.38),
			originCF * CFrame.new(math.cos(a) * r, 0.16, math.sin(a) * r) * CFrame.Angles(0, -a + math.pi * 0.5, 0),
			GOLD_WARM,
			Enum.Material.Neon,
			runeRing
		)
		seg:SetAttribute("RarityTintTarget", true)
	end
	runeRing.Parent = stage

	-- Pedestal Lights & Sparkle Anchor (OFF when idle)
	local lightAnchor = makeStagePart("PedestalLightAnchor", Vector3.new(0.6, 0.6, 0.6), originCF * CFrame.new(0, 4.6, 3.2), WHITE, nil, stage, nil, 1)
	local keyLight = Instance.new("PointLight")
	keyLight.Name = "PedestalKeyLight"
	keyLight.Color = Color3.fromRGB(255, 240, 210)
	keyLight.Range = 36
	keyLight.Brightness = 1.45
	keyLight.Enabled = false
	keyLight.Parent = lightAnchor

	local rimAnchor = makeStagePart("PedestalRimAnchor", Vector3.new(0.6, 0.6, 0.6), originCF * CFrame.new(0, 4.2, -3.5), WHITE, nil, stage, nil, 1)
	local rimLight = Instance.new("PointLight")
	rimLight.Name = "PedestalRimLight"
	rimLight.Color = GOLD_WARM
	rimLight.Range = 30
	rimLight.Brightness = 1.85
	rimLight.Enabled = false
	rimLight.Parent = rimAnchor

	local sparkleAnchor = makeStagePart("StageSparkleAnchor", Vector3.new(5.5, 0.4, 5.5), originCF * CFrame.new(0, 2.2, 0), WHITE, nil, stage, nil, 1)
	local ambientSparkles = Instance.new("ParticleEmitter")
	ambientSparkles.Name = "AmbientPawSparkles"
	ambientSparkles.Color = ColorSequence.new(WHITE, GOLD_WARM)
	ambientSparkles.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.16),
		NumberSequenceKeypoint.new(0.5, 0.28),
		NumberSequenceKeypoint.new(1, 0),
	})
	ambientSparkles.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.15),
		NumberSequenceKeypoint.new(1, 1),
	})
	ambientSparkles.Lifetime = NumberRange.new(1.1, 1.9)
	ambientSparkles.Speed = NumberRange.new(1.4, 2.8)
	ambientSparkles.SpreadAngle = Vector2.new(35, 35)
	ambientSparkles.Acceleration = Vector3.new(0, 1.4, 0)
	ambientSparkles.LightEmission = 0.85
	ambientSparkles.Rate = 14
	ambientSparkles.Enabled = false
	ambientSparkles.Parent = sparkleAnchor

	-- 3. Left Background: Stone Sanctuary Archway, Lanterns, Moss & Hanging Rarity Paw Banner
	local archCF = originCF * CFrame.new(-10.5, 0, -13.0) * CFrame.Angles(0, math.rad(28), 0)
	makeStagePart("ArchPillarL", Vector3.new(2.2, 9.5, 2.2), archCF * CFrame.new(-3.2, 4.75, 0), STONE_MID, nil, stage)
	makeStagePart("ArchPillarR", Vector3.new(2.2, 9.5, 2.2), archCF * CFrame.new(3.2, 4.75, 0), STONE_MID, nil, stage)
	makeStagePart("ArchLintel", Vector3.new(9.2, 1.8, 2.5), archCF * CFrame.new(0, 10.1, 0), STONE_DARK, nil, stage)
	makeStagePart("ArchCapWood", Vector3.new(8.2, 0.9, 2.1), archCF * CFrame.new(0, 9.2, 0.1), WOOD_WARM, nil, stage)
	makeStagePart("ArchMoss1", Vector3.new(3.8, 0.9, 2.2), archCF * CFrame.new(-1.8, 11.2, 0.1), MOSS_COL, nil, stage)
	makeStagePart("ArchMoss2", Vector3.new(2.9, 0.8, 2.0), archCF * CFrame.new(2.4, 11.1, 0), MOSS_COL, nil, stage)

	for idx, sideX in ipairs({ -3.3, 3.3 }) do
		makeStagePart("ArchLanternFrame_" .. idx, Vector3.new(1.15, 0.25, 1.15), archCF * CFrame.new(sideX, 7.6, 1.35), WOOD_DARK, nil, stage)
		makeStagePart("ArchLanternGlow_" .. idx, Vector3.new(0.85, 1.15, 0.85), archCF * CFrame.new(sideX, 6.9, 1.35), LANTERN_COL, Enum.Material.Neon, stage)
	end

	local banner = makeStagePart("BannerCloth", Vector3.new(3.8, 5.4, 0.24), archCF * CFrame.new(0, 5.9, 0.95), Color3.fromRGB(204, 48, 68), nil, stage)
	banner:SetAttribute("BannerTintTarget", true)
	buildStageVoxelPaw(stage, archCF * CFrame.new(0, 6.2, 1.15), 1.05, WHITE, "BannerPaw")

	-- 4. Right Background: Sanctuary Wooden Fence, Warm Lanterns & Voxel Trees
	local fenceParts = {
		{ x = 5.5, z = -10.5, yaw = -18, len = 6.2 },
		{ x = 11.5, z = -9.0, yaw = -26, len = 6.2 },
	}
	for i, fp in ipairs(fenceParts) do
		local fCF = originCF * CFrame.new(fp.x, 0, fp.z) * CFrame.Angles(0, math.rad(fp.yaw), 0)
		makeStagePart("FenceRailHi_" .. i, Vector3.new(fp.len, 0.36, 0.28), fCF * CFrame.new(0, 2.1, 0), WOOD_WARM, nil, stage)
		makeStagePart("FenceRailLo_" .. i, Vector3.new(fp.len, 0.36, 0.28), fCF * CFrame.new(0, 1.1, 0), WOOD_WARM, nil, stage)
		makeStagePart("FencePost_" .. i, Vector3.new(0.68, 3.0, 0.68), fCF * CFrame.new(-fp.len * 0.45, 1.5, 0), WOOD_DARK, nil, stage)
		makeStagePart("FenceLantern_" .. i, Vector3.new(0.62, 0.62, 0.62), fCF * CFrame.new(-fp.len * 0.45, 3.28, 0), LANTERN_COL, Enum.Material.Neon, stage)
	end

	buildVoxelTree(stage, originCF * CFrame.new(9.5, 0, -15.5), 1.12, "StageTree_1")
	buildVoxelTree(stage, originCF * CFrame.new(15.2, 0, -12.0), 0.92, "StageTree_2")
	buildVoxelTree(stage, originCF * CFrame.new(-16.2, 0, -8.5), 0.96, "StageTree_3")

	stage.Parent = Workspace
	return stage
end

function HatchCinematicController.DestroyStage()
	local existing = Workspace:FindFirstChild(STAGE_MODEL_NAME)
	if existing then
		existing:Destroy()
	end
end

local function setStageActive(stage: Model, active: boolean, primaryCol: Color3, secondaryCol: Color3)
	for _, desc in ipairs(stage:GetDescendants()) do
		if desc:IsA("BasePart") then
			if desc:GetAttribute("RarityTintTarget") == true then
				desc.Color = if desc.Name == "PedestalGlowTop" then primaryCol:Lerp(Color3.new(1, 1, 1), 0.28) else primaryCol
			elseif desc:GetAttribute("BannerTintTarget") == true then
				desc.Color = primaryCol:Lerp(Color3.fromRGB(22, 18, 32), 0.25)
			end
		elseif desc:IsA("PointLight") then
			desc.Enabled = active
			if desc.Name == "PedestalRimLight" then
				desc.Color = primaryCol
			end
		elseif desc:IsA("ParticleEmitter") then
			desc.Enabled = active
			if active then
				desc.Color = ColorSequence.new(Color3.new(1, 1, 1), primaryCol:Lerp(secondaryCol, 0.5))
			end
		end
	end
end

-- ============================================================================
-- AUDIO HELPER (Respects SoundGroup & Supports Skip Cancellation)
-- ============================================================================
local function playSFX(assetId: string, vol: number, pitch: number?, activeSounds: { Sound }?): Sound
	local sfxGroup = SoundService:FindFirstChild(SoundConfig.GROUPS.SFX)
	local s = Instance.new("Sound")
	s.SoundId = assetId
	if sfxGroup and sfxGroup:IsA("SoundGroup") then
		s.SoundGroup = sfxGroup
	end
	s.Volume = vol
	if pitch then
		s.PlaybackSpeed = pitch
	end
	s.Parent = SoundService
	s:Play()
	if activeSounds then
		table.insert(activeSounds, s)
	end
	Debris:AddItem(s, 6)
	return s
end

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
	gui.ResetOnSpawn = false
	gui.Parent = playerGui

	local root = Instance.new("Frame")
	root.Name = "Root"
	root.Size = UDim2.fromScale(1, 1)
	root.BackgroundTransparency = 1
	root.Parent = gui

	local fadeVeil = Instance.new("Frame")
	fadeVeil.Name = "FadeVeil"
	fadeVeil.Size = UDim2.fromScale(1, 1)
	fadeVeil.BackgroundColor3 = Color3.fromRGB(4, 6, 12)
	fadeVeil.BackgroundTransparency = 1
	fadeVeil.BorderSizePixel = 0
	fadeVeil.ZIndex = 30
	fadeVeil.Parent = root

	local impactFlash = Instance.new("Frame")
	impactFlash.Name = "ImpactFlash"
	impactFlash.Size = UDim2.fromScale(1, 1)
	impactFlash.BackgroundColor3 = secondaryCol:Lerp(Color3.new(1, 1, 1), 0.55)
	impactFlash.BackgroundTransparency = 1
	impactFlash.BorderSizePixel = 0
	impactFlash.ZIndex = 28
	impactFlash.Parent = root

	-- Animated Letterbox Bars
	local topBar = Instance.new("Frame")
	topBar.Name = "TopBar"
	topBar.Size = UDim2.fromScale(1, 0.095)
	topBar.Position = UDim2.fromScale(0, -0.10)
	topBar.BackgroundColor3 = Color3.fromRGB(6, 7, 11)
	topBar.BorderSizePixel = 0
	topBar.ZIndex = 20
	topBar.Parent = root

	local botBar = Instance.new("Frame")
	botBar.Name = "BotBar"
	botBar.Size = UDim2.fromScale(1, 0.095)
	botBar.Position = UDim2.fromScale(0, 1.00)
	botBar.BackgroundColor3 = Color3.fromRGB(6, 7, 11)
	botBar.BorderSizePixel = 0
	botBar.ZIndex = 20
	botBar.Parent = root

	-- Compact Skip Pill inside Top-Right Black Bar (safe on all screens)
	local skipBtn = Instance.new("TextButton")
	skipBtn.Name = "SkipButton"
	skipBtn.AnchorPoint = Vector2.new(1, 0.5)
	skipBtn.Position = UDim2.new(1, -18, 0.5, 0)
	skipBtn.Size = UDim2.fromOffset(108, 34)
	skipBtn.BackgroundColor3 = Color3.fromRGB(24, 28, 38)
	skipBtn.Text = "Skip ⏭"
	skipBtn.TextColor3 = Color3.fromRGB(242, 246, 255)
	skipBtn.Font = Enum.Font.FredokaOne
	skipBtn.TextSize = 16
	skipBtn.ZIndex = 25
	skipBtn.Parent = topBar
	Instance.new("UICorner", skipBtn).CornerRadius = UDim.new(0, 10)
	local skipStroke = Instance.new("UIStroke")
	skipStroke.Thickness = 1.8
	skipStroke.Color = Color3.fromRGB(165, 178, 204)
	skipStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	skipStroke.Parent = skipBtn

	-- Rarity Roulette Strip Overlay (visual-only excitement during Stage 2)
	local rouletteFrame = Instance.new("Frame")
	rouletteFrame.Name = "RouletteOverlay"
	rouletteFrame.AnchorPoint = Vector2.new(0.5, 0.5)
	rouletteFrame.Position = UDim2.fromScale(0.5, 0.24)
	rouletteFrame.Size = UDim2.fromScale(0.54, 0.19)
	rouletteFrame.BackgroundColor3 = Color3.fromRGB(14, 18, 28)
	rouletteFrame.BackgroundTransparency = 0.16
	rouletteFrame.BorderSizePixel = 0
	rouletteFrame.Visible = false
	rouletteFrame.ZIndex = 12
	rouletteFrame.Parent = root
	Instance.new("UICorner", rouletteFrame).CornerRadius = UDim.new(0, 14)

	local rouletteSizeClamp = Instance.new("UISizeConstraint")
	rouletteSizeClamp.MinSize = Vector2.new(300, 112)
	rouletteSizeClamp.MaxSize = Vector2.new(600, 168)
	rouletteSizeClamp.Parent = rouletteFrame

	local rStroke = Instance.new("UIStroke")
	rStroke.Thickness = 2.6
	rStroke.Color = primaryCol
	rStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	rStroke.Parent = rouletteFrame

	local rHeader = Instance.new("TextLabel")
	rHeader.Size = UDim2.fromScale(0.9, 0.20)
	rHeader.Position = UDim2.fromScale(0.05, 0.04)
	rHeader.BackgroundTransparency = 1
	rHeader.Text = "ROLLING RARITY..."
	rHeader.TextColor3 = Color3.fromRGB(190, 202, 224)
	rHeader.Font = Enum.Font.GothamBold
	rHeader.TextScaled = true
	rHeader.ZIndex = 13
	rHeader.Parent = rouletteFrame

	local rHighlight = Instance.new("Frame")
	rHighlight.Name = "HighlightSlot"
	rHighlight.AnchorPoint = Vector2.new(0.5, 0.5)
	rHighlight.Position = UDim2.fromScale(0.5, 0.48)
	rHighlight.Size = UDim2.fromScale(0.38, 0.44)
	rHighlight.BackgroundColor3 = Color3.fromRGB(28, 34, 52)
	rHighlight.BackgroundTransparency = 0.20
	rHighlight.BorderSizePixel = 0
	rHighlight.ZIndex = 13
	rHighlight.Parent = rouletteFrame
	Instance.new("UICorner", rHighlight).CornerRadius = UDim.new(0, 10)
	local rhStroke = Instance.new("UIStroke")
	rhStroke.Thickness = 2.0
	rhStroke.Color = primaryCol
	rhStroke.Parent = rHighlight

	local rPrev = Instance.new("TextLabel")
	rPrev.Name = "PrevRarityLabel"
	rPrev.AnchorPoint = Vector2.new(0.5, 0.5)
	rPrev.Position = UDim2.fromScale(0.16, 0.48)
	rPrev.Size = UDim2.fromScale(0.28, 0.30)
	rPrev.BackgroundTransparency = 1
	rPrev.Text = "EPIC"
	rPrev.TextTransparency = 0.45
	rPrev.TextColor3 = Color3.fromRGB(178, 86, 255)
	rPrev.Font = Enum.Font.FredokaOne
	rPrev.TextScaled = true
	rPrev.ZIndex = 14
	rPrev.Parent = rouletteFrame

	local rCurrent = Instance.new("TextLabel")
	rCurrent.Name = "CurrentRarityLabel"
	rCurrent.AnchorPoint = Vector2.new(0.5, 0.5)
	rCurrent.Position = UDim2.fromScale(0.50, 0.48)
	rCurrent.Size = UDim2.fromScale(0.36, 0.38)
	rCurrent.BackgroundTransparency = 1
	rCurrent.Text = "MYTHIC"
	rCurrent.TextColor3 = primaryCol
	rCurrent.Font = Enum.Font.FredokaOne
	rCurrent.TextScaled = true
	rCurrent.ZIndex = 15
	rCurrent.Parent = rouletteFrame
	local rcSt = Instance.new("UIStroke")
	rcSt.Thickness = 3.0
	rcSt.Color = Color3.fromRGB(10, 12, 18)
	rcSt.Parent = rCurrent

	local rNext = Instance.new("TextLabel")
	rNext.Name = "NextRarityLabel"
	rNext.AnchorPoint = Vector2.new(0.5, 0.5)
	rNext.Position = UDim2.fromScale(0.84, 0.48)
	rNext.Size = UDim2.fromScale(0.28, 0.30)
	rNext.BackgroundTransparency = 1
	rNext.Text = "COSMIC"
	rNext.TextTransparency = 0.45
	rNext.TextColor3 = Color3.fromRGB(118, 92, 255)
	rNext.Font = Enum.Font.FredokaOne
	rNext.TextScaled = true
	rNext.ZIndex = 14
	rNext.Parent = rouletteFrame

	local rSub = Instance.new("TextLabel")
	rSub.Name = "MultiplierLabel"
	rSub.Size = UDim2.fromScale(0.92, 0.24)
	rSub.Position = UDim2.fromScale(0.04, 0.73)
	rSub.BackgroundTransparency = 1
	rSub.Text = "x5.2  •  1 IN 83"
	rSub.TextColor3 = Color3.fromRGB(255, 224, 112)
	rSub.Font = Enum.Font.FredokaOne
	rSub.TextScaled = true
	rSub.ZIndex = 14
	rSub.Parent = rouletteFrame

	-- Top Result Header ("You hatched..." + Pet Name + Rarity Badge Pill)
	local resultHeader = Instance.new("Frame")
	resultHeader.Name = "ResultHeader"
	resultHeader.AnchorPoint = Vector2.new(0.5, 0)
	resultHeader.Position = UDim2.fromScale(0.5, 0.115)
	resultHeader.Size = UDim2.fromScale(0.68, 0.21)
	resultHeader.BackgroundTransparency = 1
	resultHeader.Visible = false
	resultHeader.ZIndex = 15
	resultHeader.Parent = root

	local resScale = Instance.new("UIScale")
	resScale.Scale = 0.72
	resScale.Parent = resultHeader

	local hatTitle = Instance.new("TextLabel")
	hatTitle.Size = UDim2.fromScale(1, 0.22)
	hatTitle.Position = UDim2.fromScale(0, 0)
	hatTitle.BackgroundTransparency = 1
	hatTitle.Text = "You hatched..."
	hatTitle.TextColor3 = Color3.fromRGB(255, 255, 255)
	hatTitle.Font = Enum.Font.FredokaOne
	hatTitle.TextScaled = true
	hatTitle.ZIndex = 16
	hatTitle.Parent = resultHeader
	local htSt = Instance.new("UIStroke")
	htSt.Thickness = 2.8
	htSt.Color = Color3.fromRGB(16, 12, 10)
	htSt.Parent = hatTitle

	local petNameLbl = Instance.new("TextLabel")
	petNameLbl.Name = "PetNameLabel"
	petNameLbl.Size = UDim2.fromScale(1, 0.44)
	petNameLbl.Position = UDim2.fromScale(0, 0.22)
	petNameLbl.BackgroundTransparency = 1
	petNameLbl.Text = "Golden Husky"
	petNameLbl.TextColor3 = Color3.fromRGB(255, 214, 62)
	petNameLbl.Font = Enum.Font.FredokaOne
	petNameLbl.TextScaled = true
	petNameLbl.ZIndex = 16
	petNameLbl.Parent = resultHeader
	local pnSt = Instance.new("UIStroke")
	pnSt.Thickness = 4.0
	pnSt.Color = Color3.fromRGB(28, 16, 8)
	pnSt.Parent = petNameLbl

	local rarityPill = Instance.new("Frame")
	rarityPill.Name = "RarityBadge"
	rarityPill.AnchorPoint = Vector2.new(0.5, 0)
	rarityPill.Position = UDim2.fromScale(0.5, 0.69)
	rarityPill.Size = UDim2.fromScale(0.42, 0.26)
	rarityPill.BackgroundColor3 = primaryCol
	rarityPill.BorderSizePixel = 0
	rarityPill.ZIndex = 16
	rarityPill.Parent = resultHeader
	Instance.new("UICorner", rarityPill).CornerRadius = UDim.new(0.5, 0)
	local rpClamp = Instance.new("UISizeConstraint")
	rpClamp.MinSize = Vector2.new(175, 28)
	rpClamp.MaxSize = Vector2.new(360, 46)
	rpClamp.Parent = rarityPill
	local rpStroke = Instance.new("UIStroke")
	rpStroke.Thickness = 2.6
	rpStroke.Color = Color3.fromRGB(20, 14, 10)
	rpStroke.Parent = rarityPill
	local rpGrad = Instance.new("UIGradient")
	rpGrad.Rotation = 90
	rpGrad.Color = ColorSequence.new(primaryCol:Lerp(Color3.new(1, 1, 1), 0.28), primaryCol:Lerp(Color3.new(0, 0, 0), 0.16))
	rpGrad.Parent = rarityPill

	local rarityLbl = Instance.new("TextLabel")
	rarityLbl.Name = "RarityLabel"
	rarityLbl.Size = UDim2.fromScale(0.92, 0.84)
	rarityLbl.Position = UDim2.fromScale(0.04, 0.08)
	rarityLbl.BackgroundTransparency = 1
	rarityLbl.Text = "★ " .. string.upper(rarity) .. " ★"
	rarityLbl.TextColor3 = Color3.fromRGB(255, 255, 255)
	rarityLbl.Font = Enum.Font.FredokaOne
	rarityLbl.TextScaled = true
	rarityLbl.ZIndex = 17
	rarityLbl.Parent = rarityPill
	local rlSt = Instance.new("UIStroke")
	rlSt.Thickness = 2.4
	rlSt.Color = Color3.fromRGB(16, 12, 10)
	rlSt.Parent = rarityLbl

	-- Bottom Result Footer (Stats + Continue Button above Bottom Bar)
	local resultFooter = Instance.new("Frame")
	resultFooter.Name = "ResultFooter"
	resultFooter.AnchorPoint = Vector2.new(0.5, 1)
	resultFooter.Position = UDim2.fromScale(0.5, 0.885)
	resultFooter.Size = UDim2.fromScale(0.62, 0.15)
	resultFooter.BackgroundTransparency = 1
	resultFooter.Visible = false
	resultFooter.ZIndex = 15
	resultFooter.Parent = root

	local statsPill = Instance.new("TextLabel")
	statsPill.Name = "StatsLabel"
	statsPill.AnchorPoint = Vector2.new(0.5, 0)
	statsPill.Position = UDim2.fromScale(0.5, 0.02)
	statsPill.Size = UDim2.fromScale(0.95, 0.34)
	statsPill.BackgroundTransparency = 1
	statsPill.Text = "+$1,200/s • 1.25x Size • 24.0 KG"
	statsPill.TextColor3 = Color3.fromRGB(132, 255, 162)
	statsPill.Font = Enum.Font.FredokaOne
	statsPill.TextScaled = true
	statsPill.ZIndex = 16
	statsPill.Parent = resultFooter
	local stStroke = Instance.new("UIStroke")
	stStroke.Thickness = 2.6
	stStroke.Color = Color3.fromRGB(12, 14, 18)
	stStroke.Parent = statsPill

	local continueBtn = Instance.new("TextButton")
	continueBtn.Name = "ContinueButton"
	continueBtn.AnchorPoint = Vector2.new(0.5, 1)
	continueBtn.Position = UDim2.fromScale(0.5, 0.96)
	continueBtn.Size = UDim2.fromOffset(196, 44)
	continueBtn.BackgroundColor3 = Color3.fromRGB(64, 214, 96)
	continueBtn.Text = "Continue"
	continueBtn.TextColor3 = Color3.new(1, 1, 1)
	continueBtn.Font = Enum.Font.FredokaOne
	continueBtn.TextSize = 21
	continueBtn.ZIndex = 22
	continueBtn.Parent = resultFooter
	Instance.new("UICorner", continueBtn).CornerRadius = UDim.new(0.5, 0)
	local cbStroke = Instance.new("UIStroke")
	cbStroke.Thickness = 2.8
	cbStroke.Color = Color3.fromRGB(14, 22, 16)
	cbStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	cbStroke.Parent = continueBtn
	local cbtStroke = Instance.new("UIStroke")
	cbtStroke.Thickness = 2.2
	cbtStroke.Color = Color3.fromRGB(14, 22, 16)
	cbtStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	cbtStroke.Parent = continueBtn

	return {
		gui = gui,
		fadeVeil = fadeVeil,
		impactFlash = impactFlash,
		topBar = topBar,
		botBar = botBar,
		skipBtn = skipBtn,
		rouletteFrame = rouletteFrame,
		rStroke = rStroke,
		rhStroke = rhStroke,
		rPrev = rPrev,
		rCurrent = rCurrent,
		rNext = rNext,
		rSub = rSub,
		resultHeader = resultHeader,
		resScale = resScale,
		petNameLbl = petNameLbl,
		rarityPill = rarityPill,
		rarityLbl = rarityLbl,
		resultFooter = resultFooter,
		statsPill = statsPill,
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

	local stage = HatchCinematicController.EnsureStage()
	setStageActive(stage, true, rarCol, secCol)

	local runeRing = stage:FindFirstChild("RuneRing")
	local vfxFolder = stage:FindFirstChild("TempRevealVFX")
	if vfxFolder then
		vfxFolder:Destroy()
	end
	local tempVfx = Instance.new("Folder")
	tempVfx.Name = "TempRevealVFX"
	tempVfx.Parent = stage

	-- Hide normal ScreenGuis safely and snapshot original Enabled flags
	local hiddenGuis: { [ScreenGui]: boolean } = {}
	for _, ch in ipairs(playerGui:GetChildren()) do
		if ch:IsA("ScreenGui") and ch.Name ~= GUI_NAME and ch.Enabled then
			hiddenGuis[ch] = true
			ch.Enabled = false
		end
	end

	-- Snapshot Camera & Lighting Effects
	local cam = Workspace.CurrentCamera
	local origCamType = if cam then cam.CameraType else Enum.CameraType.Custom
	local origCamSubject = if cam then cam.CameraSubject else nil
	local origCamCF = if cam then cam.CFrame else CFrame.new()
	local origFOV = if cam then cam.FieldOfView else 70

	local dof = Lighting:FindFirstChild("GameDepthOfField") :: DepthOfFieldEffect?
	local savedDof = if dof and dof:IsA("DepthOfFieldEffect")
		then {
			Enabled = dof.Enabled,
			FocusDistance = dof.FocusDistance,
			InFocusRadius = dof.InFocusRadius,
			FarIntensity = dof.FarIntensity,
			NearIntensity = dof.NearIntensity,
		}
		else nil

	local bloom = Lighting:FindFirstChild("GameBloom") :: BloomEffect?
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
		if tempVfx.Parent then
			tempVfx:Destroy()
		end
		setStageActive(stage, false, rarCol, secCol)

		-- Restore Lighting effects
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

		-- Restore Camera safely
		local curCam = Workspace.CurrentCamera
		if curCam then
			curCam.CameraType = origCamType
			curCam.FieldOfView = origFOV
			if origCamSubject and origCamSubject.Parent then
				curCam.CameraSubject = origCamSubject
			elseif localPlayer.Character then
				local h = localPlayer.Character:FindFirstChildOfClass("Humanoid")
				if h then
					curCam.CameraSubject = h
				end
			end
			if origCamType == Enum.CameraType.Custom and origCamSubject and origCamSubject.Parent then
				curCam.CFrame = origCamCF
			end
		end

		-- Restore HUD
		for sg, wasEnabled in pairs(hiddenGuis) do
			if sg.Parent then
				sg.Enabled = wasEnabled
			end
		end
		table.clear(hiddenGuis)

		if ui.gui.Parent then
			ui.gui:Destroy()
		end
	end

	local ok, err = pcall(function()
		local spec = AnimalConfig.GetById(params.speciesId)
		local variantIdx = params.variant or (if spec then ((spec.indexNumber % 3) + 1) else 1)
		local sc = math.clamp(tonumber(params.sizeScale) or GameConfig.ComputeCrateScale(rarity), 0.95, 2.25)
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

		-- Brief fade veil + slide-in black bars
		ui.fadeVeil.BackgroundTransparency = 0.25
		TweenService:Create(ui.fadeVeil, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { BackgroundTransparency = 1 }):Play()
		TweenService:Create(ui.topBar, TweenInfo.new(0.28, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Position = UDim2.fromScale(0, 0) }):Play()
		TweenService:Create(ui.botBar, TweenInfo.new(0.28, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Position = UDim2.fromScale(0, 0.905) }):Play()

		if cam then
			cam.CameraType = Enum.CameraType.Scriptable
		end
		if bloom and savedBloom and not params.lowVFX then
			bloom.Intensity = math.max(savedBloom.Intensity, 0.24)
			bloom.Threshold = 1.65
		end
		if dof then
			dof.Enabled = true
			dof.InFocusRadius = 11.0
			dof.FarIntensity = 0.36
			dof.NearIntensity = 0
		end

		local globalT0 = os.clock()

		local function stepRuneAndDOF(camPos: Vector3, focusPos: Vector3)
			local el = os.clock() - globalT0
			if runeRing and runeRing:IsA("Model") and runeRing.PrimaryPart then
				runeRing:PivotTo(CFrame.new(STAGE_ORIGIN + Vector3.new(0, 0.18, 0)) * CFrame.Angles(0, el * 0.85, 0))
			end
			if dof then
				dof.FocusDistance = math.max(2, (camPos - focusPos).Magnitude)
			end
		end

		-- PHASE 1: Crate Close-Up & Anticipation Shake
		playSFX(SoundConfig.SFX.LassoPullTick, 0.72, 1.0, activeSounds)
		local p1Dur = profile.crateDur
		local p1Start = os.clock()
		while not aborted and (os.clock() - p1Start) < p1Dur do
			local el = os.clock() - p1Start
			local a = math.clamp(el / p1Dur, 0, 1)
			local easeA = 1 - math.pow(1 - a, 2)
			local yaw = -0.35 + easeA * 0.18
			local dist = 7.6 + easeA * 2.4
			local camPos = pedestalBasePos + Vector3.new(math.sin(yaw) * dist, 2.2 + easeA * 1.1, math.cos(yaw) * dist)
			local lookPos = pedestalBasePos + Vector3.new(0, 1.3 * sc, 0)
			if tempCrate and tempCrate.Parent then
				local wobble = math.sin(el * (22 + a * 26)) * (0.06 + a * 0.14)
				local hop = math.abs(math.sin(el * 11)) * (0.18 + a * 0.55)
				tempCrate:PivotTo(crateCF * CFrame.new(0, hop, 0) * CFrame.Angles(wobble, a * 1.8, -wobble * 0.7))
			end
			if cam then
				cam.CFrame = CFrame.lookAt(camPos, lookPos)
				cam.FieldOfView = 50 + easeA * 3
			end
			stepRuneAndDOF(camPos, lookPos)
			RunService.RenderStepped:Wait()
		end
		if aborted then
			return
		end

		-- PHASE 2: Rarity Roulette Pan (Visual-Only, Always Stops on Exact Server Rarity)
		ui.rouletteFrame.Visible = true
		local order = GameConfig.RARITY_ORDER
		local stepsTotal = profile.rouletteSteps
		local rouDur = profile.rouletteDur
		local rouStart = os.clock()
		local nextTickAt = 0
		local stepIdx = 0

		while not aborted and (os.clock() - rouStart) < rouDur do
			local el = os.clock() - rouStart
			local a = math.clamp(el / rouDur, 0, 1)
			if el >= nextTickAt then
				stepIdx += 1
				local interval = 0.045 + math.pow(a, 2.2) * 0.19
				nextTickAt = el + interval
				local baseIdx = ((stepIdx * 3 + tier - 1) % #order) + 1
				local isLocked = (stepIdx >= stepsTotal or a > 0.90)
				local curIdx = if isLocked then tier else baseIdx
				local prevRarity = order[if curIdx > 1 then curIdx - 1 else #order]
				local shownRarity = order[curIdx] or rarity
				local nextRarity = order[if curIdx < #order then curIdx + 1 else 1]
				local shownCol = (GameConfig.RARITY_COLORS :: any)[shownRarity] or rarCol
				local prevCol = (GameConfig.RARITY_COLORS :: any)[prevRarity] or shownCol
				local nextCol = (GameConfig.RARITY_COLORS :: any)[nextRarity] or shownCol
				local multVal = (GameConfig.RARITY_RESISTANCE_MULT :: any)[shownRarity] or 1.0
				local oddsDen = GameConfig.ComputePullOddsDenominator(shownRarity, if shownRarity == rarity then params.mutation else nil)
				ui.rPrev.Text = string.upper(prevRarity)
				ui.rPrev.TextColor3 = prevCol
				ui.rCurrent.Text = string.upper(shownRarity)
				ui.rCurrent.TextColor3 = shownCol
				ui.rNext.Text = string.upper(nextRarity)
				ui.rNext.TextColor3 = nextCol
				ui.rStroke.Color = shownCol
				ui.rhStroke.Color = shownCol
				ui.rSub.Text = string.format("x%s  •  1 IN %s", tostring(multVal), FormatUtil.Number(oddsDen))
				playSFX(SoundConfig.SFX.LassoPullTick, 0.52 + a * 0.35, 0.9 + a * 0.45, activeSounds)
			end

			local sweepA = 1 - math.pow(1 - a, 2.4)
			local yaw = -0.17 + sweepA * 0.48
			local dist = 10.0 + sweepA * 2.2
			local camPos = pedestalBasePos + Vector3.new(math.sin(yaw) * dist, 3.3 + sweepA * 1.1, math.cos(yaw) * dist)
			local lookPos = pedestalBasePos + Vector3.new(0, 1.5 * sc, 0)
			if tempCrate and tempCrate.Parent then
				local sq = if a > 0.85 then math.max(0.32, 1.0 - ((a - 0.85) / 0.15) * 0.68) else (1 + math.sin(el * 28) * 0.08)
				tempCrate:PivotTo(crateCF * CFrame.new(0, 0.4 + a * 1.1, 0) * CFrame.Angles(0, a * 4.5, 0))
				pcall(function()
					(tempCrate :: Model):ScaleTo(sq)
				end)
			end
			if cam then
				cam.CFrame = CFrame.lookAt(camPos, lookPos)
				cam.FieldOfView = 53 + sweepA * (profile.fovPeak - 53)
			end
			stepRuneAndDOF(camPos, lookPos)
			RunService.RenderStepped:Wait()
		end

		if tempCrate and tempCrate.Parent then
			tempCrate:Destroy()
			tempCrate = nil
		end
		ui.rouletteFrame.Visible = false
		if aborted then
			return
		end

		-- PHASE 3: Pet Clone Reveal + Rarity VFX + Result Header
		ui.impactFlash.BackgroundTransparency = 0.12
		TweenService:Create(ui.impactFlash, TweenInfo.new(0.28, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { BackgroundTransparency = 1 }):Play()
		playSFX(SoundConfig.SFX.CratePop, 1.0, 1.0, activeSounds)
		playSFX(SoundConfig.SFX.MergeSuccess, 0.95, 1.05, activeSounds)

		local buildScale = math.clamp(tonumber(params.sizeRatio) or 1.0, 0.85, 1.65)
		local clonedPet = AnimalVisualBuilder.BuildAnimalModel(params.speciesId, buildScale, (params.mutation or "None") :: any, false)
		clonedPet.Name = "CinematicRevealPetClone"
		clonedPet.Parent = stage
		tempPet = clonedPet

		-- Normalize oversized pets only if needed so framing stays consistent
		local _, rawSz = clonedPet:GetBoundingBox()
		local rawMax = math.max(rawSz.X, rawSz.Y, rawSz.Z)
		if rawMax > 7.5 then
			pcall(function()
				clonedPet:ScaleTo(7.5 / rawMax)
			end)
		elseif rawMax < 2.8 then
			pcall(function()
				clonedPet:ScaleTo(2.8 / math.max(0.5, rawMax))
			end)
		end

		local _, petBoxSz = clonedPet:GetBoundingBox()
		local footBotRel, topRelY = AnimalVisualBuilder.GetModelVerticalBounds(clonedPet)
		local petHeight = math.max(2.6, topRelY - footBotRel)
		local heroDist = math.clamp(math.max(petBoxSz.X, petBoxSz.Y, petBoxSz.Z) * 1.72 + 4.4, 8.6, 15.0)
		local petRotCF = CFrame.Angles(0, math.rad(162), 0)
		local petHoverBaseY = pedestalBasePos.Y + 0.36 - footBotRel
		clonedPet:PivotTo(CFrame.new(STAGE_ORIGIN.X, petHoverBaseY, STAGE_ORIGIN.Z) * petRotCF)
		local isVoxel = (clonedPet:GetAttribute("VoxelRig") == true)

		local fxUpdaters: { (el: number) -> () } = {}
		spawnTierRevealEffects(profile.effectStyle, pedestalBasePos, rarCol, secCol, params.lowVFX, tempVfx, fxUpdaters)

		-- Populate & Show Result UI
		local mut = tostring(params.mutation or "None")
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
		ui.petNameLbl.Text = (if mut ~= "None" then ("[" .. string.upper(mut) .. "] ") else "") .. spName
		ui.rarityLbl.Text = "★ " .. string.upper(rarity) .. " ★"
		RarityEffects.ApplyTextEffect(ui.rarityLbl, rarity)
		ui.statsPill.Text = string.format(
			"+$%s/s   •   %.2fx Size   •   %.1f KG   •   1 IN %s",
			FormatUtil.Number(inc),
			tonumber(params.sizeRatio) or 1,
			tonumber(params.weightKg) or 5,
			FormatUtil.Number(params.oddsDenom or GameConfig.ComputePullOddsDenominator(rarity, mut))
		)

		ui.resultHeader.Visible = true
		ui.resultFooter.Visible = true
		TweenService:Create(ui.resScale, TweenInfo.new(0.32, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()

		-- PHASE 4: Hero Orbit & Gentle Zoom until Continue or Timeout
		local revStart = os.clock()
		local holdDur = profile.revealHoldDur
		while not aborted and not continueClicked and (os.clock() - revStart) < holdDur and clonedPet.Parent do
			local el = os.clock() - revStart
			local a = math.clamp(el / holdDur, 0, 1)
			local orbitYaw = 0.28 - a * 0.52
			local zoomDist = heroDist * (1.0 - 0.14 * math.min(1, a * 1.4))
			local camPos = pedestalBasePos + Vector3.new(math.sin(orbitYaw) * zoomDist, petHeight * 0.56 + 1.35, math.cos(orbitYaw) * zoomDist)
			local lookPos = Vector3.new(STAGE_ORIGIN.X, pedestalBasePos.Y + petHeight * 0.50, STAGE_ORIGIN.Z)

			local bob = math.sin(el * 2.8) * 0.16
			clonedPet:PivotTo(CFrame.new(STAGE_ORIGIN.X, petHoverBaseY + bob, STAGE_ORIGIN.Z) * petRotCF)
			if isVoxel then
				VoxelPets.StepRig(clonedPet, "Idle", el, 0)
			end
			for _, fn in ipairs(fxUpdaters) do
				fn(el)
			end
			if cam then
				cam.CFrame = CFrame.lookAt(camPos, lookPos)
				cam.FieldOfView = profile.fovPeak - math.min(1, a * 1.5) * 9
			end
			stepRuneAndDOF(camPos, lookPos)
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
				runSingleCinematic(nextReq)
			end
		end
		isPlaying = false
	end)
end

return HatchCinematicController
