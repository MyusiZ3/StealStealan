--!strict
-- LavaBiomeAssetBuilder.luau
-- 34-Asset Stylized Voxel Lava / Volcanic Biome Asset Pack for VolcanicJungle matching reference showcase.
-- Builds ServerStorage.LavaBiomeAssets organized into 5 clean category subfolders:
--   PathAssets (7), VolcanicRocks (8), Crystals (5), Vegetation (5), DecorativeObjects (9).
-- Pure blocky voxel Parts, Anchored = true, CanCollide/CanQuery/CanTouch = false,
-- PrimaryPart = RootPivot at ground origin CFrame.identity.
-- Balanced palette ratio: ~70% dark purple-gray basalt, ~20% red/orange crystals & dark-red flora,
-- ~10% bright molten orange/yellow lava & warm glowing lanterns.

local MaterialService = game:GetService("MaterialService")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local ClassicStudBiomeBuilder = require(script.Parent.ClassicStudBiomeBuilder)

local LavaBiomeAssetBuilder = {}

export type AssetBuilderFn = (cframe: CFrame, scale: number?, parent: Instance?) -> Model

export type AssetEntry = {
	name: string,
	category: string,
	build: AssetBuilderFn,
}

LavaBiomeAssetBuilder.CATEGORIES = {
	"PathAssets",
	"VolcanicRocks",
	"Crystals",
	"Vegetation",
	"DecorativeObjects",
}

-- ============================================================================
-- VISUAL PALETTE (70% Dark Purple-Gray Basalt, 20% Red/Orange Crystals & Flora, 10% Bright Lava)
-- ============================================================================

local P = {
	BASALT_DEEP = Color3.fromRGB(44, 36, 52),
	BASALT_DARK = Color3.fromRGB(60, 50, 70),
	BASALT_MID = Color3.fromRGB(82, 70, 94),
	BASALT_LIGHT = Color3.fromRGB(108, 94, 118),
	BASALT_WARM = Color3.fromRGB(116, 98, 108),

	CRYSTAL_RED_DEEP = Color3.fromRGB(196, 28, 38),
	CRYSTAL_RED = Color3.fromRGB(255, 62, 54),
	CRYSTAL_ORANGE = Color3.fromRGB(255, 138, 34),
	CRYSTAL_GOLD = Color3.fromRGB(255, 212, 62),
	CRYSTAL_MAGENTA = Color3.fromRGB(236, 46, 112),

	BUSH_DARK_RED = Color3.fromRGB(124, 24, 34),
	BUSH_CRIMSON = Color3.fromRGB(186, 36, 38),
	BUSH_EMBER = Color3.fromRGB(246, 118, 38),

	WOOD_CHARRED = Color3.fromRGB(54, 36, 34),
	WOOD_DARK = Color3.fromRGB(76, 44, 32),
	WOOD_WARM = Color3.fromRGB(128, 74, 44),
	IRON_DARK = Color3.fromRGB(42, 42, 52),

	BANNER_RED = Color3.fromRGB(218, 36, 42),
	BANNER_DARK = Color3.fromRGB(158, 24, 30),
	WHITE_PAW = Color3.fromRGB(252, 248, 240),

	LAVA_DEEP = Color3.fromRGB(216, 54, 20),
	LAVA_ORANGE = Color3.fromRGB(255, 126, 26),
	LAVA_YELLOW = Color3.fromRGB(255, 226, 74),
	LANTERN_GLOW = Color3.fromRGB(255, 214, 78),
	WARN_ORANGE = Color3.fromRGB(244, 118, 36),
}

-- ============================================================================
-- CORE HELPERS
-- ============================================================================

local function ensureStuds()
	ClassicStudBiomeBuilder.EnsureClassicStudsVariant()
	if not MaterialService:FindFirstChild("Studs", true) and not (RunService:IsRunning() and not RunService:IsStudio()) then
		pcall(function()
			local v = Instance.new("MaterialVariant")
			v.Name = "Studs"
			v.BaseMaterial = Enum.Material.Plastic
			v.StudsPerTile = 1
			v.Parent = MaterialService
		end)
	end
end

local function newModel(category: string, assetId: string, originCF: CFrame, parent: Instance?): Model
	ensureStuds()
	local m = Instance.new("Model")
	m.Name = assetId
	m:SetAttribute("AssetCategory", category)
	m:SetAttribute("AssetId", assetId)
	m:SetAttribute("BiomeId", "VolcanicJungle")

	local anchor = Instance.new("Part")
	anchor.Name = "RootPivot"
	anchor.Size = Vector3.new(0.2, 0.2, 0.2)
	anchor.CFrame = originCF
	anchor.Transparency = 1
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.CastShadow = false
	anchor.Parent = m

	m.PrimaryPart = anchor
	m.WorldPivot = originCF
	if parent then
		m.Parent = parent
	end
	return m
end

local function addBox(
	m: Model,
	originCF: CFrame,
	s: number,
	name: string,
	size: Vector3,
	localCF: CFrame,
	color: Color3,
	mat: Enum.Material?,
	studded: boolean?,
	transparency: number?,
	castShadow: boolean?
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size * s
	local rot = localCF - localCF.Position
	p.CFrame = originCF * CFrame.new(localCF.Position * s) * rot
	p.Color = color
	local material = mat or Enum.Material.Plastic
	p.Material = material
	local useStuds = (studded ~= false) and (material == Enum.Material.Plastic)
	if useStuds then
		p.MaterialVariant = "Studs"
	end
	p.TopSurface = if useStuds then Enum.SurfaceType.Studs else Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = if castShadow ~= nil then castShadow else true
	p.Transparency = transparency or 0
	p.Parent = m
	return p
end

local function addPulseLight(parentPart: Part, color: Color3, range: number, brightness: number, phaseOffset: number?)
	local pl = Instance.new("PointLight")
	pl.Name = "LavaLight"
	pl.Color = color
	pl.Range = range
	pl.Brightness = brightness
	pl.Shadows = false
	pl:SetAttribute("AnimKind", "LanternPulse")
	pl:SetAttribute("BaseBrightness", brightness)
	pl:SetAttribute("Phase", phaseOffset or 0.5)
	pl.Parent = parentPart
end

local function addWarmLantern(m: Model, originCF: CFrame, s: number, prefix: string, center: Vector3, range: number?, brightness: number?)
	addBox(m, originCF, s, prefix .. "_CapTop", Vector3.new(1.16, 0.24, 1.16), CFrame.new(center + Vector3.new(0, 0.58, 0)), P.IRON_DARK, Enum.Material.SmoothPlastic, false)
	addBox(m, originCF, s, prefix .. "_CapBot", Vector3.new(1.08, 0.22, 1.08), CFrame.new(center + Vector3.new(0, -0.56, 0)), P.IRON_DARK, Enum.Material.SmoothPlastic, false)
	local glow = addBox(m, originCF, s, prefix .. "_Glow", Vector3.new(0.82, 0.92, 0.82), CFrame.new(center), P.LANTERN_GLOW, Enum.Material.Neon, false, 0, false)
	addPulseLight(glow, P.LANTERN_GLOW, range or 18, brightness or 1.05, (math.abs(center.X) + math.abs(center.Z)) * 0.37)
end

local function addPawEmblem(m: Model, originCF: CFrame, s: number, prefix: string, localCF: CFrame, scaleMul: number)
	local k = scaleMul
	addBox(m, originCF, s, prefix .. "_Palm", Vector3.new(1.10 * k, 0.82 * k, 0.14 * k), localCF * CFrame.new(0, -0.22 * k, 0), P.WHITE_PAW, Enum.Material.SmoothPlastic, false, 0, false)
	addBox(m, originCF, s, prefix .. "_Top", Vector3.new(0.80 * k, 0.32 * k, 0.14 * k), localCF * CFrame.new(0, 0.26 * k, 0), P.WHITE_PAW, Enum.Material.SmoothPlastic, false, 0, false)
	local toes = {
		Vector3.new(-0.66, 0.38, 0),
		Vector3.new(-0.24, 0.72, 0),
		Vector3.new(0.24, 0.72, 0),
		Vector3.new(0.66, 0.38, 0),
	}
	for idx, t in ipairs(toes) do
		addBox(m, originCF, s, prefix .. "_Toe" .. idx, Vector3.new(0.32 * k, 0.38 * k, 0.14 * k), localCF * CFrame.new(t * k), P.WHITE_PAW, Enum.Material.SmoothPlastic, false, 0, false)
	end
end

local function addCrystalSpire(
	m: Model,
	originCF: CFrame,
	s: number,
	prefix: string,
	baseCF: CFrame,
	w: number,
	h: number,
	outerCol: Color3,
	coreCol: Color3
)
	addBox(m, originCF, s, prefix .. "_Outer", Vector3.new(w, h, w), baseCF * CFrame.new(0, h * 0.5, 0), outerCol, Enum.Material.Glass, false, 0.18, true)
	addBox(m, originCF, s, prefix .. "_Core", Vector3.new(w * 0.56, h * 0.82, w * 0.56), baseCF * CFrame.new(0, h * 0.46, 0), coreCol, Enum.Material.Neon, false, 0, false)
	addBox(m, originCF, s, prefix .. "_Tip", Vector3.new(w * 0.52, h * 0.20, w * 0.52), baseCF * CFrame.new(0, h + h * 0.08, 0), coreCol, Enum.Material.Neon, false, 0.08, false)
end

-- ============================================================================
-- 1. PATH ASSETS (7 Modular Basalt & Lava Edge Assets)
-- ============================================================================

local function buildDarkBasaltPathTile(originCF: CFrame, scale: number?, parent: Instance?): Model
	local s = scale or 1
	local m = newModel("PathAssets", "DarkBasaltPathTile", originCF, parent)
	local cols = { P.BASALT_DARK, P.BASALT_MID, P.BASALT_DARK, P.BASALT_LIGHT }
	local offsets = {
		{ pos = Vector3.new(-1.45, 0.08, -1.45), sz = Vector3.new(2.75, 0.16, 2.75) },
		{ pos = Vector3.new(1.45, 0.09, -1.40), sz = Vector3.new(2.75, 0.18, 2.80) },
		{ pos = Vector3.new(-1.40, 0.09, 1.45), sz = Vector3.new(2.80, 0.18, 2.75) },
		{ pos = Vector3.new(1.45, 0.08, 1.45), sz = Vector3.new(2.70, 0.16, 2.70) },
	}
	for i, d in ipairs(offsets) do
		addBox(m, originCF, s, "Slab_" .. i, d.sz, CFrame.new(d.pos), cols[i], Enum.Material.Plastic, true, 0, false)
	end
	return m
end

local function buildCrackedVolcanicStoneTile(originCF: CFrame, scale: number?, parent: Instance?): Model
	local s = scale or 1
	local m = newModel("PathAssets", "CrackedVolcanicStoneTile", originCF, parent)
	addBox(m, originCF, s, "CrackBed", Vector3.new(5.7, 0.08, 5.7), CFrame.new(0, 0.04, 0), P.BASALT_DEEP, Enum.Material.SmoothPlastic, false, 0, false)
	addBox(m, originCF, s, "SlabNW", Vector3.new(2.6, 0.15, 2.6), CFrame.new(-1.45, 0.11, -1.45), P.BASALT_MID)
	addBox(m, originCF, s, "SlabNE", Vector3.new(2.5, 0.14, 2.7), CFrame.new(1.50, 0.10, -1.35), P.BASALT_DARK)
	addBox(m, originCF, s, "SlabSW", Vector3.new(2.7, 0.16, 2.5), CFrame.new(-1.35, 0.12, 1.50), P.BASALT_LIGHT)
	addBox(m, originCF, s, "SlabSE", Vector3.new(2.6, 0.14, 2.5), CFrame.new(1.45, 0.10, 1.45), P.BASALT_MID)
	return m
end

local function buildLavaCrackTile(originCF: CFrame, scale: number?, parent: Instance?): Model
	local s = scale or 1
	local m = newModel("PathAssets", "LavaCrackTile", originCF, parent)
	addBox(m, originCF, s, "MagmaBase", Vector3.new(5.6, 0.08, 5.6), CFrame.new(0, 0.04, 0), P.LAVA_ORANGE, Enum.Material.Neon, false, 0, false)
	addBox(m, originCF, s, "HotCenter", Vector3.new(2.4, 0.10, 2.4), CFrame.new(0, 0.06, 0), P.LAVA_YELLOW, Enum.Material.Neon, false, 0, false)
	addBox(m, originCF, s, "Cap1", Vector3.new(2.55, 0.16, 2.45), CFrame.new(-1.45, 0.12, -1.45), P.BASALT_DARK)
	addBox(m, originCF, s, "Cap2", Vector3.new(2.45, 0.16, 2.55), CFrame.new(1.50, 0.12, -1.40), P.BASALT_MID)
	addBox(m, originCF, s, "Cap3", Vector3.new(2.50, 0.16, 2.45), CFrame.new(-1.45, 0.12, 1.50), P.BASALT_LIGHT)
	addBox(m, originCF, s, "Cap4", Vector3.new(2.45, 0.16, 2.50), CFrame.new(1.48, 0.12, 1.45), P.BASALT_DARK)
	return m
end

local function buildBrokenStonePavement(originCF: CFrame, scale: number?, parent: Instance?): Model
	local s = scale or 1
	local m = newModel("PathAssets", "BrokenStonePavement", originCF, parent)
	addBox(m, originCF, s, "ChunkA", Vector3.new(2.8, 0.34, 2.6), CFrame.new(-1.0, 0.17, -0.7), P.BASALT_MID)
	addBox(m, originCF, s, "ChunkB", Vector3.new(2.3, 0.28, 2.2), CFrame.new(1.4, 0.14, 0.8) * CFrame.Angles(0, math.rad(14), 0), P.BASALT_DARK)
	addBox(m, originCF, s, "ChunkC", Vector3.new(1.9, 0.42, 1.9), CFrame.new(-0.9, 0.21, 1.4) * CFrame.Angles(0, math.rad(-18), 0), P.BASALT_LIGHT)
	addBox(m, originCF, s, "Chip1", Vector3.new(1.1, 0.20, 1.1), CFrame.new(1.6, 0.10, -1.3), P.BASALT_WARM)
	addBox(m, originCF, s, "Chip2", Vector3.new(0.85, 0.22, 0.85), CFrame.new(0.2, 0.11, -1.7), P.BASALT_DARK)
	return m
end

local function buildRaisedStoneBorder(originCF: CFrame, scale: number?, parent: Instance?): Model
	local s = scale or 1
	local m = newModel("PathAssets", "RaisedStoneBorder", originCF, parent)
	addBox(m, originCF, s, "CurbFoot", Vector3.new(1.9, 0.35, 8.0), CFrame.new(0, 0.175, 0), P.BASALT_DEEP)
	addBox(m, originCF, s, "CurbBlock1", Vector3.new(1.45, 0.56, 2.6), CFrame.new(0, 0.42, -2.55), P.BASALT_MID)
	addBox(m, originCF, s, "CurbBlock2", Vector3.new(1.55, 0.68, 2.5), CFrame.new(0.05, 0.48, 0), P.BASALT_LIGHT)
	addBox(m, originCF, s, "CurbBlock3", Vector3.new(1.45, 0.52, 2.6), CFrame.new(-0.04, 0.40, 2.55), P.BASALT_DARK)
	return m
end

local function buildLavaEdgePiece(originCF: CFrame, scale: number?, parent: Instance?): Model
	local s = scale or 1
	local m = newModel("PathAssets", "LavaEdgePiece", originCF, parent)
	addBox(m, originCF, s, "BasaltCurb", Vector3.new(1.5, 0.48, 8.0), CFrame.new(-0.4, 0.24, 0), P.BASALT_DARK)
	addBox(m, originCF, s, "CurbStep", Vector3.new(1.15, 0.66, 2.8), CFrame.new(-0.45, 0.33, -1.8), P.BASALT_MID)
	addBox(m, originCF, s, "CurbStep2", Vector3.new(1.25, 0.62, 2.4), CFrame.new(-0.45, 0.31, 2.0), P.BASALT_LIGHT)
	addBox(m, originCF, s, "LavaOuter", Vector3.new(1.1, 0.18, 7.8), CFrame.new(0.75, 0.12, 0), P.LAVA_ORANGE, Enum.Material.Neon, false, 0, false)
	addBox(m, originCF, s, "LavaHotCore", Vector3.new(0.48, 0.20, 6.2), CFrame.new(0.85, 0.14, 0), P.LAVA_YELLOW, Enum.Material.Neon, false, 0, false)
	return m
end

local function buildSteppingStones(originCF: CFrame, scale: number?, parent: Instance?): Model
	local s = scale or 1
	local m = newModel("PathAssets", "SteppingStones", originCF, parent)
	local stones = {
		{ pos = Vector3.new(-1.35, 0.16, -1.45), sz = Vector3.new(1.9, 0.32, 1.8), col = P.BASALT_MID },
		{ pos = Vector3.new(0.95, 0.18, -0.55), sz = Vector3.new(2.1, 0.36, 1.9), col = P.BASALT_LIGHT },
		{ pos = Vector3.new(-0.85, 0.15, 1.15), sz = Vector3.new(1.8, 0.30, 1.7), col = P.BASALT_DARK },
		{ pos = Vector3.new(1.45, 0.14, 1.55), sz = Vector3.new(1.5, 0.28, 1.5), col = P.BASALT_WARM },
	}
	for i, st in ipairs(stones) do
		addBox(m, originCF, s, "Stone_" .. i, st.sz, CFrame.new(st.pos) * CFrame.Angles(0, math.rad(i * 15), 0), st.col)
	end
	return m
end

-- ============================================================================
-- 2. VOLCANIC ROCKS (8 Models Including Magma Vents, Lava Cascade & Pathway Arch)
-- ============================================================================

local function buildSmallVolcanicRock(originCF: CFrame, scale: number?, parent: Instance?): Model
	local s = scale or 1
	local m = newModel("VolcanicRocks", "SmallVolcanicRock", originCF, parent)
	addBox(m, originCF, s, "RockMain", Vector3.new(2.4, 1.5, 2.2), CFrame.new(0, 0.75, 0), P.BASALT_MID)
	addBox(m, originCF, s, "RockCap", Vector3.new(1.5, 0.75, 1.4), CFrame.new(0.15, 1.75, -0.1), P.BASALT_LIGHT)
	addBox(m, originCF, s, "RockSide", Vector3.new(1.3, 0.9, 1.3), CFrame.new(-1.1, 0.45, 0.65), P.BASALT_DARK)
	addBox(m, originCF, s, "RockChip", Vector3.new(0.8, 0.55, 0.8), CFrame.new(1.15, 0.28, -0.75), P.BASALT_DEEP)
	return m
end

local function buildMediumBasaltFormation(originCF: CFrame, scale: number?, parent: Instance?): Model
	local s = scale or 1
	local m = newModel("VolcanicRocks", "MediumBasaltFormation", originCF, parent)
	addBox(m, originCF, s, "BasePlinth", Vector3.new(4.6, 1.3, 4.2), CFrame.new(0, 0.65, 0), P.BASALT_DEEP)
	addBox(m, originCF, s, "SpireTall", Vector3.new(2.1, 4.2, 2.0), CFrame.new(-0.35, 2.5, -0.2), P.BASALT_MID)
	addBox(m, originCF, s, "SpireSide", Vector3.new(1.7, 3.0, 1.6), CFrame.new(1.15, 1.9, 0.55), P.BASALT_DARK)
	addBox(m, originCF, s, "SpireFront", Vector3.new(1.4, 2.1, 1.5), CFrame.new(-1.2, 1.4, 0.9), P.BASALT_LIGHT)
	addBox(m, originCF, s, "CrownCap", Vector3.new(1.3, 0.6, 1.3), CFrame.new(-0.35, 4.8, -0.2), P.BASALT_WARM)
	return m
end

local function buildLargeVolcanicBoulder(originCF: CFrame, scale: number?, parent: Instance?): Model
	local s = scale or 1
	local m = newModel("VolcanicRocks", "LargeVolcanicBoulder", originCF, parent)
	addBox(m, originCF, s, "BoulderBase", Vector3.new(6.4, 2.2, 5.8), CFrame.new(0, 1.1, 0), P.BASALT_DEEP)
	addBox(m, originCF, s, "BoulderCore", Vector3.new(4.8, 2.4, 4.6), CFrame.new(-0.2, 3.0, 0.1), P.BASALT_DARK)
	addBox(m, originCF, s, "BoulderPeak", Vector3.new(3.0, 1.6, 2.9), CFrame.new(0.3, 4.6, -0.2), P.BASALT_MID)
	addBox(m, originCF, s, "BoulderShoulder", Vector3.new(2.6, 1.8, 2.4), CFrame.new(2.2, 1.7, 1.2), P.BASALT_LIGHT)
	addBox(m, originCF, s, "BoulderButtress", Vector3.new(2.2, 1.5, 2.2), CFrame.new(-2.4, 1.2, -1.4), P.BASALT_MID)
	return m
end

local function buildLayeredRockCluster(originCF: CFrame, scale: number?, parent: Instance?): Model
	local s = scale or 1
	local m = newModel("VolcanicRocks", "LayeredRockCluster", originCF, parent)
	addBox(m, originCF, s, "Tier1", Vector3.new(6.8, 1.4, 5.6), CFrame.new(0, 0.7, 0), P.BASALT_DEEP)
	addBox(m, originCF, s, "Tier2", Vector3.new(5.2, 1.6, 4.4), CFrame.new(-0.3, 2.0, 0.2), P.BASALT_DARK)
	addBox(m, originCF, s, "Tier3", Vector3.new(3.6, 1.8, 3.2), CFrame.new(0.2, 3.5, -0.1), P.BASALT_MID)
	addBox(m, originCF, s, "Tier4", Vector3.new(2.0, 1.6, 2.0), CFrame.new(0.4, 5.0, -0.2), P.BASALT_LIGHT)
	addBox(m, originCF, s, "SideCrag", Vector3.new(2.2, 2.8, 2.0), CFrame.new(-2.1, 1.8, -1.0), P.BASALT_MID)
	return m
end

local function buildLavaCrackedRock(originCF: CFrame, scale: number?, parent: Instance?): Model
	local s = scale or 1
	local m = newModel("VolcanicRocks", "LavaCrackedRock", originCF, parent)
	addBox(m, originCF, s, "BaseSlab", Vector3.new(5.4, 1.2, 4.8), CFrame.new(0, 0.6, 0), P.BASALT_DEEP)
	addBox(m, originCF, s, "LavaVeinCore", Vector3.new(0.75, 4.6, 3.2), CFrame.new(0, 2.8, 0), P.LAVA_ORANGE, Enum.Material.Neon, false, 0, false)
	addBox(m, originCF, s, "LavaVeinHot", Vector3.new(0.45, 3.6, 2.4), CFrame.new(0, 2.6, 0), P.LAVA_YELLOW, Enum.Material.Neon, false, 0, false)
	addBox(m, originCF, s, "LeftShell", Vector3.new(2.2, 4.4, 3.4), CFrame.new(-1.35, 2.7, 0.1), P.BASALT_DARK)
	addBox(m, originCF, s, "RightShell", Vector3.new(2.1, 3.8, 3.1), CFrame.new(1.30, 2.4, -0.1), P.BASALT_MID)
	addBox(m, originCF, s, "TopBridge", Vector3.new(2.4, 1.0, 2.0), CFrame.new(-0.2, 5.1, 0), P.BASALT_LIGHT)
	return m
end

local function buildSmallMagmaVent(originCF: CFrame, scale: number?, parent: Instance?): Model
	local s = scale or 1
	local m = newModel("VolcanicRocks", "SmallMagmaVent", originCF, parent)
	m:SetAttribute("HasEnvironmentalAnim", true)
	addBox(m, originCF, s, "VentBase", Vector3.new(4.4, 0.9, 4.4), CFrame.new(0, 0.45, 0), P.BASALT_DEEP)
	addBox(m, originCF, s, "RimN", Vector3.new(3.4, 0.85, 0.9), CFrame.new(0, 1.2, -1.2), P.BASALT_DARK)
	addBox(m, originCF, s, "RimS", Vector3.new(3.4, 0.85, 0.9), CFrame.new(0, 1.2, 1.2), P.BASALT_DARK)
	addBox(m, originCF, s, "RimW", Vector3.new(0.9, 0.95, 2.4), CFrame.new(-1.2, 1.25, 0), P.BASALT_MID)
	addBox(m, originCF, s, "RimE", Vector3.new(0.9, 0.80, 2.4), CFrame.new(1.2, 1.18, 0), P.BASALT_MID)
	local pool = addBox(m, originCF, s, "MagmaPool", Vector3.new(1.75, 0.35, 1.75), CFrame.new(0, 1.15, 0), P.LAVA_ORANGE, Enum.Material.Neon, false, 0, false)
	addBox(m, originCF, s, "MagmaCore", Vector3.new(1.0, 0.42, 1.0), CFrame.new(0, 1.20, 0), P.LAVA_YELLOW, Enum.Material.Neon, false, 0, false)
	addPulseLight(pool, P.LAVA_ORANGE, 16, 0.95, 0.6)

	local embers = Instance.new("ParticleEmitter")
	embers.Name = "VentEmbers"
	embers.Rate = 4
	embers.Lifetime = NumberRange.new(1.2, 2.0)
	embers.Speed = NumberRange.new(1.4, 2.8)
	embers.SpreadAngle = Vector2.new(20, 20)
	embers.EmissionDirection = Enum.NormalId.Top
	embers.LightEmission = 0.75
	embers.Color = ColorSequence.new(P.LAVA_YELLOW, P.CRYSTAL_RED)
	embers.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.18 * s),
		NumberSequenceKeypoint.new(1, 0),
	})
	embers.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.1),
		NumberSequenceKeypoint.new(1, 1),
	})
	embers.Parent = pool
	return m
end

local function buildLavaCascadeRock(originCF: CFrame, scale: number?, parent: Instance?): Model
	local s = scale or 1
	local m = newModel("VolcanicRocks", "LavaCascadeRock", originCF, parent)
	m:SetAttribute("HasAnimatedWaterfall", true)
	m:SetAttribute("IslandScale", s)

	addBox(m, originCF, s, "CliffLeft", Vector3.new(2.8, 7.2, 4.8), CFrame.new(-2.8, 3.6, -0.4), P.BASALT_DARK)
	addBox(m, originCF, s, "CliffRight", Vector3.new(2.8, 7.6, 4.8), CFrame.new(2.8, 3.8, -0.4), P.BASALT_DEEP)
	addBox(m, originCF, s, "CliffBack", Vector3.new(3.6, 6.8, 2.8), CFrame.new(0, 3.4, -1.6), P.BASALT_MID)
	addBox(m, originCF, s, "CliffCapL", Vector3.new(2.2, 1.4, 3.0), CFrame.new(-2.6, 7.8, -0.6), P.BASALT_LIGHT)
	addBox(m, originCF, s, "CliffCapR", Vector3.new(2.4, 1.8, 3.0), CFrame.new(2.6, 8.2, -0.6), P.BASALT_MID)
	addBox(m, originCF, s, "MagmaCrest", Vector3.new(2.6, 0.45, 2.6), CFrame.new(0, 6.2, 0.1), P.LAVA_ORANGE, Enum.Material.Neon, false, 0, false)
	local basin = addBox(m, originCF, s, "LavaPool", Vector3.new(6.4, 0.24, 4.8), CFrame.new(0, 0.16, 2.8), P.LAVA_ORANGE, Enum.Material.Neon, false, 0, false)
	addBox(m, originCF, s, "LavaPoolHot", Vector3.new(4.2, 0.28, 3.2), CFrame.new(0, 0.18, 2.6), P.LAVA_YELLOW, Enum.Material.Neon, false, 0, false)
	addBox(m, originCF, s, "PoolRimL", Vector3.new(1.2, 0.62, 5.2), CFrame.new(-3.6, 0.31, 2.8), P.BASALT_DARK)
	addBox(m, originCF, s, "PoolRimR", Vector3.new(1.2, 0.62, 5.2), CFrame.new(3.6, 0.31, 2.8), P.BASALT_DARK)
	addPulseLight(basin, P.LAVA_ORANGE, 22, 1.15, 0.9)

	for i = 0, 4 do
		local seg = addBox(
			m,
			originCF,
			s,
			"LavaFallSeg" .. i,
			Vector3.new(2.3, 1.35, 0.55),
			CFrame.new(0, 5.6 - i * 1.1, 0.95),
			if i % 2 == 0 then P.LAVA_YELLOW else P.LAVA_ORANGE,
			Enum.Material.Neon,
			false,
			0.05,
			false
		)
		seg:SetAttribute("FlowAxis", "Down")
		seg:SetAttribute("LocalX", 0)
		seg:SetAttribute("LocalZ", 0.95)
		seg:SetAttribute("StartVal", 5.8)
		seg:SetAttribute("EndVal", 0.45)
		seg:SetAttribute("Speed", 2.4)
		seg:SetAttribute("Phase", i * 0.2)
		seg:SetAttribute("BaseTransparency", 0.05)
	end
	return m
end

local function buildVolcanicLavaArch(originCF: CFrame, scale: number?, parent: Instance?): Model
	local s = scale or 1
	local m = newModel("VolcanicRocks", "VolcanicLavaArch", originCF, parent)
	m:SetAttribute("HasEnvironmentalAnim", true)

	-- Stepped outer basalt piers completely outside ExpeditionTrail (|X| >= 16.5; walkway 34 wide unobstructed!)
	for _, side in ipairs({ -1, 1 }) do
		local tag = if side < 0 then "L" else "R"
		addBox(m, originCF, s, "PierBase_" .. tag, Vector3.new(6.8, 2.2, 6.8), CFrame.new(side * 19.6, 1.1, 0), P.BASALT_DEEP)
		addBox(m, originCF, s, "PierShaft_" .. tag, Vector3.new(5.4, 9.6, 5.4), CFrame.new(side * 19.4, 6.9, 0), P.BASALT_DARK)
		addBox(m, originCF, s, "PierButtress_" .. tag, Vector3.new(2.8, 6.4, 3.6), CFrame.new(side * 22.2, 4.4, 0), P.BASALT_MID)
		addBox(m, originCF, s, "PierShoulder_" .. tag, Vector3.new(4.2, 3.2, 4.4), CFrame.new(side * 17.6, 12.6, 0), P.BASALT_MID)

		-- Warm hanging pier lantern facing both approach sides
		for _, zOff in ipairs({ -2.9, 2.9 }) do
			addBox(m, originCF, s, "Bracket_" .. tag, Vector3.new(0.65, 0.65, 1.6), CFrame.new(side * 17.0, 10.6, zOff), P.WOOD_DARK, Enum.Material.Wood, false)
			addWarmLantern(m, originCF, s, "PierLantern_" .. tag .. tostring(zOff), Vector3.new(side * 17.0, 9.6, zOff), 24, 1.25)
		end

		-- Accent red crystal cluster nestled beside each pier base
		addCrystalSpire(m, originCF, s, "PierCrys_" .. tag, CFrame.new(side * 17.2, 2.1, -2.5) * CFrame.Angles(math.rad(-12), 0, math.rad(side * 14)), 0.72, 2.1, P.CRYSTAL_RED, P.CRYSTAL_ORANGE)
	end

	-- Stepped basalt arch span across road (clear vertical height >= 14.2 studs)
	local archSteps = {
		{ x = -14.2, y = 14.6, w = 4.6, h = 2.6, d = 4.2, col = P.BASALT_DARK },
		{ x = -10.2, y = 16.4, w = 4.8, h = 2.8, d = 4.4, col = P.BASALT_MID },
		{ x = -5.6, y = 17.8, w = 5.2, h = 3.0, d = 4.6, col = P.BASALT_DARK },
		{ x = 0, y = 18.6, w = 6.4, h = 3.4, d = 5.0, col = P.BASALT_DEEP },
		{ x = 5.6, y = 17.8, w = 5.2, h = 3.0, d = 4.6, col = P.BASALT_DARK },
		{ x = 10.2, y = 16.4, w = 4.8, h = 2.8, d = 4.4, col = P.BASALT_MID },
		{ x = 14.2, y = 14.6, w = 4.6, h = 2.6, d = 4.2, col = P.BASALT_DARK },
	}
	for i, seg in ipairs(archSteps) do
		addBox(m, originCF, s, "ArchSpan_" .. i, Vector3.new(seg.w, seg.h, seg.d), CFrame.new(seg.x, seg.y, 0), seg.col)
	end

	-- Molten glowing lava fissure crowning the archway keystone & inner soffit
	addBox(m, originCF, s, "ArchLavaKeystone", Vector3.new(2.2, 4.2, 5.25), CFrame.new(0, 18.7, 0), P.LAVA_ORANGE, Enum.Material.Neon, false, 0, false)
	addBox(m, originCF, s, "ArchLavaCore", Vector3.new(1.1, 3.6, 5.35), CFrame.new(0, 18.5, 0), P.LAVA_YELLOW, Enum.Material.Neon, false, 0, false)
	addBox(m, originCF, s, "ArchSoffitGlowL", Vector3.new(9.5, 0.45, 2.2), CFrame.new(-7.6, 16.3, 0) * CFrame.Angles(0, 0, math.rad(16)), P.LAVA_ORANGE, Enum.Material.Neon, false, 0, false)
	addBox(m, originCF, s, "ArchSoffitGlowR", Vector3.new(9.5, 0.45, 2.2), CFrame.new(7.6, 16.3, 0) * CFrame.Angles(0, 0, math.rad(-16)), P.LAVA_ORANGE, Enum.Material.Neon, false, 0, false)
	addBox(m, originCF, s, "ArchCrestTopL", Vector3.new(3.4, 2.2, 3.6), CFrame.new(-3.4, 20.6, 0), P.BASALT_LIGHT)
	addBox(m, originCF, s, "ArchCrestTopR", Vector3.new(3.4, 2.0, 3.6), CFrame.new(3.4, 20.4, 0), P.BASALT_MID)
	return m
end

-- ============================================================================
-- 3. CRYSTALS (5 Red, Orange & Magenta Volcanic Crystal Clusters)
-- ============================================================================

local function buildRedMagmaCrystal(originCF: CFrame, scale: number?, parent: Instance?): Model
	local s = scale or 1
	local m = newModel("Crystals", "RedMagmaCrystal", originCF, parent)
	addBox(m, originCF, s, "RockBase", Vector3.new(3.4, 0.9, 3.2), CFrame.new(0, 0.45, 0), P.BASALT_DEEP)
	addBox(m, originCF, s, "RockStep", Vector3.new(2.2, 0.7, 2.2), CFrame.new(-0.3, 1.0, 0.2), P.BASALT_DARK)
	addCrystalSpire(m, originCF, s, "Main", CFrame.new(0, 0.9, 0) * CFrame.Angles(math.rad(-6), 0, math.rad(4)), 1.05, 3.8, P.CRYSTAL_RED, P.CRYSTAL_ORANGE)
	addCrystalSpire(m, originCF, s, "Left", CFrame.new(-0.9, 0.85, 0.3) * CFrame.Angles(0, 0, math.rad(22)), 0.72, 2.4, P.CRYSTAL_RED_DEEP, P.CRYSTAL_RED)
	addCrystalSpire(m, originCF, s, "Right", CFrame.new(0.95, 0.8, -0.25) * CFrame.Angles(math.rad(14), 0, math.rad(-20)), 0.78, 2.6, P.CRYSTAL_RED, P.CRYSTAL_ORANGE)
	addCrystalSpire(m, originCF, s, "Front", CFrame.new(0.15, 0.8, 0.85) * CFrame.Angles(math.rad(-22), 0, 0), 0.56, 1.65, P.CRYSTAL_RED, P.CRYSTAL_GOLD)
	return m
end

local function buildOrangeGlowingCrystal(originCF: CFrame, scale: number?, parent: Instance?): Model
	local s = scale or 1
	local m = newModel("Crystals", "OrangeGlowingCrystal", originCF, parent)
	addBox(m, originCF, s, "RockBase", Vector3.new(3.2, 0.85, 3.0), CFrame.new(0, 0.425, 0), P.BASALT_DARK)
	addCrystalSpire(m, originCF, s, "Main", CFrame.new(0, 0.8, 0) * CFrame.Angles(math.rad(5), 0, math.rad(-5)), 0.98, 3.6, P.CRYSTAL_ORANGE, P.CRYSTAL_GOLD)
	addCrystalSpire(m, originCF, s, "SideA", CFrame.new(-0.85, 0.75, -0.2) * CFrame.Angles(math.rad(10), 0, math.rad(24)), 0.68, 2.35, P.CRYSTAL_ORANGE, P.LAVA_YELLOW)
	addCrystalSpire(m, originCF, s, "SideB", CFrame.new(0.85, 0.75, 0.35) * CFrame.Angles(math.rad(-14), 0, math.rad(-18)), 0.65, 2.15, P.CRYSTAL_RED, P.CRYSTAL_ORANGE)
	return m
end

local function buildMagentaMagmaCrystal(originCF: CFrame, scale: number?, parent: Instance?): Model
	local s = scale or 1
	local m = newModel("Crystals", "MagentaMagmaCrystal", originCF, parent)
	addBox(m, originCF, s, "RockBase", Vector3.new(3.2, 0.85, 3.0), CFrame.new(0, 0.425, 0), P.BASALT_DEEP)
	addCrystalSpire(m, originCF, s, "Main", CFrame.new(0, 0.8, 0), 0.95, 3.4, P.CRYSTAL_MAGENTA, P.CRYSTAL_RED)
	addCrystalSpire(m, originCF, s, "Left", CFrame.new(-0.85, 0.75, 0.2) * CFrame.Angles(0, 0, math.rad(20)), 0.66, 2.2, P.CRYSTAL_MAGENTA, P.CRYSTAL_ORANGE)
	addCrystalSpire(m, originCF, s, "Right", CFrame.new(0.8, 0.75, -0.3) * CFrame.Angles(0, 0, math.rad(-22)), 0.62, 2.0, P.CRYSTAL_RED_DEEP, P.CRYSTAL_MAGENTA)
	return m
end

local function buildSmallCrystalCluster(originCF: CFrame, scale: number?, parent: Instance?): Model
	local s = scale or 1
	local m = newModel("Crystals", "SmallCrystalCluster", originCF, parent)
	addBox(m, originCF, s, "Bed", Vector3.new(2.2, 0.55, 2.0), CFrame.new(0, 0.275, 0), P.BASALT_DARK)
	addCrystalSpire(m, originCF, s, "Shard1", CFrame.new(-0.2, 0.5, 0) * CFrame.Angles(0, 0, math.rad(12)), 0.54, 1.75, P.CRYSTAL_RED, P.CRYSTAL_ORANGE)
	addCrystalSpire(m, originCF, s, "Shard2", CFrame.new(0.45, 0.48, 0.25) * CFrame.Angles(math.rad(-14), 0, math.rad(-20)), 0.42, 1.35, P.CRYSTAL_ORANGE, P.CRYSTAL_GOLD)
	addCrystalSpire(m, originCF, s, "Shard3", CFrame.new(-0.55, 0.45, -0.35) * CFrame.Angles(math.rad(18), 0, math.rad(24)), 0.38, 1.15, P.CRYSTAL_RED_DEEP, P.CRYSTAL_RED)
	return m
end

local function buildLargeCrystalFormation(originCF: CFrame, scale: number?, parent: Instance?): Model
	local s = scale or 1
	local m = newModel("Crystals", "LargeCrystalFormation", originCF, parent)
	m:SetAttribute("HasEnvironmentalAnim", true)
	addBox(m, originCF, s, "SteppedBase", Vector3.new(5.4, 1.3, 5.0), CFrame.new(0, 0.65, 0), P.BASALT_DEEP)
	addBox(m, originCF, s, "SteppedMid", Vector3.new(3.8, 1.0, 3.6), CFrame.new(0, 1.55, 0), P.BASALT_DARK)
	addCrystalSpire(m, originCF, s, "Center", CFrame.new(0, 1.8, 0), 1.35, 5.4, P.CRYSTAL_RED, P.CRYSTAL_GOLD)
	addCrystalSpire(m, originCF, s, "FlankL", CFrame.new(-1.35, 1.4, 0.35) * CFrame.Angles(0, 0, math.rad(20)), 0.92, 3.6, P.CRYSTAL_RED_DEEP, P.CRYSTAL_ORANGE)
	addCrystalSpire(m, originCF, s, "FlankR", CFrame.new(1.35, 1.4, -0.3) * CFrame.Angles(0, 0, math.rad(-22)), 0.88, 3.4, P.CRYSTAL_ORANGE, P.CRYSTAL_GOLD)
	addCrystalSpire(m, originCF, s, "FlankF", CFrame.new(0.25, 1.3, 1.2) * CFrame.Angles(math.rad(-22), 0, 0), 0.74, 2.6, P.CRYSTAL_RED, P.CRYSTAL_ORANGE)
	local lightHost = m:FindFirstChild("Center_Core")
	if lightHost and lightHost:IsA("Part") then
		addPulseLight(lightHost, P.CRYSTAL_ORANGE, 22, 1.0, 0.3)
	end
	return m
end

-- ============================================================================
-- 4. VEGETATION (5 Dead Volcanic Trees, Dark Red Bushes & Ember Plants)
-- ============================================================================

local function buildDeadVoxelTree(originCF: CFrame, scale: number?, parent: Instance?): Model
	local s = scale or 1
	local m = newModel("Vegetation", "DeadVoxelTree", originCF, parent)
	addBox(m, originCF, s, "RootFoot", Vector3.new(2.4, 0.65, 2.4), CFrame.new(0, 0.325, 0), P.BASALT_DEEP)
	addBox(m, originCF, s, "TrunkBot", Vector3.new(1.35, 4.2, 1.35), CFrame.new(0, 2.4, 0), P.WOOD_CHARRED, Enum.Material.Wood, false)
	addBox(m, originCF, s, "TrunkTop", Vector3.new(1.0, 3.8, 1.0), CFrame.new(0.2, 6.2, -0.1) * CFrame.Angles(0, 0, math.rad(-6)), P.WOOD_DARK, Enum.Material.Wood, false)
	addBox(m, originCF, s, "BranchL", Vector3.new(0.65, 3.2, 0.65), CFrame.new(-1.1, 6.4, 0.2) * CFrame.Angles(0, 0, math.rad(38)), P.WOOD_CHARRED, Enum.Material.Wood, false)
	addBox(m, originCF, s, "BranchR", Vector3.new(0.60, 2.8, 0.60), CFrame.new(1.3, 7.2, -0.2) * CFrame.Angles(0, 0, math.rad(-35)), P.WOOD_DARK, Enum.Material.Wood, false)
	addBox(m, originCF, s, "TwigTipL", Vector3.new(0.38, 1.6, 0.38), CFrame.new(-2.1, 7.9, 0.4) * CFrame.Angles(math.rad(18), 0, math.rad(22)), P.WOOD_CHARRED, Enum.Material.Wood, false)
	addBox(m, originCF, s, "TwigTipR", Vector3.new(0.36, 1.5, 0.36), CFrame.new(2.2, 8.6, -0.3) * CFrame.Angles(math.rad(-14), 0, math.rad(-20)), P.WOOD_CHARRED, Enum.Material.Wood, false)
	return m
end

local function buildTallDeadVolcanicTree(originCF: CFrame, scale: number?, parent: Instance?): Model
	local s = scale or 1
	local m = newModel("Vegetation", "TallDeadVolcanicTree", originCF, parent)
	addBox(m, originCF, s, "Roots", Vector3.new(3.2, 0.85, 3.2), CFrame.new(0, 0.425, 0), P.WOOD_CHARRED, Enum.Material.Wood, false)
	addBox(m, originCF, s, "Trunk1", Vector3.new(1.65, 6.2, 1.65), CFrame.new(0, 3.5, 0), P.WOOD_CHARRED, Enum.Material.Wood, false)
	addBox(m, originCF, s, "Trunk2", Vector3.new(1.2, 5.2, 1.2), CFrame.new(-0.15, 8.8, 0.1), P.WOOD_DARK, Enum.Material.Wood, false)
	addBox(m, originCF, s, "ForkL", Vector3.new(0.75, 4.0, 0.75), CFrame.new(-1.6, 8.6, 0.4) * CFrame.Angles(0, 0, math.rad(42)), P.WOOD_CHARRED, Enum.Material.Wood, false)
	addBox(m, originCF, s, "ForkR", Vector3.new(0.72, 3.8, 0.72), CFrame.new(1.5, 9.8, -0.4) * CFrame.Angles(0, 0, math.rad(-38)), P.WOOD_DARK, Enum.Material.Wood, false)
	addBox(m, originCF, s, "ForkB", Vector3.new(0.62, 3.0, 0.62), CFrame.new(0.1, 7.6, -1.4) * CFrame.Angles(math.rad(38), 0, 0), P.WOOD_CHARRED, Enum.Material.Wood, false)
	addBox(m, originCF, s, "SpireTip", Vector3.new(0.55, 2.4, 0.55), CFrame.new(-0.15, 12.4, 0.1), P.WOOD_CHARRED, Enum.Material.Wood, false)
	return m
end

local function buildDarkRedBush(originCF: CFrame, scale: number?, parent: Instance?): Model
	local s = scale or 1
	local m = newModel("Vegetation", "DarkRedBush", originCF, parent)
	addBox(m, originCF, s, "BushBody", Vector3.new(2.8, 1.5, 2.6), CFrame.new(0, 0.75, 0), P.BUSH_DARK_RED)
	addBox(m, originCF, s, "BushCrown", Vector3.new(2.0, 1.1, 1.9), CFrame.new(0.1, 1.65, -0.1), P.BUSH_CRIMSON)
	addBox(m, originCF, s, "BushL", Vector3.new(1.3, 1.1, 1.4), CFrame.new(-1.1, 0.9, 0.4), P.BUSH_CRIMSON)
	addBox(m, originCF, s, "EmberTip1", Vector3.new(0.55, 0.45, 0.55), CFrame.new(0.55, 2.25, 0.3), P.BUSH_EMBER)
	addBox(m, originCF, s, "EmberTip2", Vector3.new(0.45, 0.40, 0.45), CFrame.new(-0.75, 1.60, -0.4), P.CRYSTAL_GOLD)
	return m
end

local function buildSmallRedVolcanicPlant(originCF: CFrame, scale: number?, parent: Instance?): Model
	local s = scale or 1
	local m = newModel("Vegetation", "SmallRedVolcanicPlant", originCF, parent)
	addBox(m, originCF, s, "AshPod", Vector3.new(1.5, 0.4, 1.5), CFrame.new(0, 0.2, 0), P.BASALT_DEEP)
	addBox(m, originCF, s, "FrondL", Vector3.new(0.45, 1.0, 0.45), CFrame.new(-0.35, 0.7, 0.1) * CFrame.Angles(0, 0, math.rad(18)), P.BUSH_DARK_RED)
	addBox(m, originCF, s, "FrondR", Vector3.new(0.45, 1.15, 0.45), CFrame.new(0.32, 0.75, -0.15) * CFrame.Angles(0, 0, math.rad(-16)), P.BUSH_CRIMSON)
	addBox(m, originCF, s, "EmberBud", Vector3.new(0.38, 0.38, 0.38), CFrame.new(0.05, 1.15, 0.12), P.BUSH_EMBER)
	return m
end

local function buildScatteredDeadBranches(originCF: CFrame, scale: number?, parent: Instance?): Model
	local s = scale or 1
	local m = newModel("Vegetation", "ScatteredDeadBranches", originCF, parent)
	addBox(m, originCF, s, "BranchA", Vector3.new(2.8, 0.35, 0.42), CFrame.new(-0.2, 0.22, 0.1) * CFrame.Angles(0, math.rad(28), math.rad(4)), P.WOOD_CHARRED, Enum.Material.Wood, false)
	addBox(m, originCF, s, "BranchB", Vector3.new(2.2, 0.30, 0.36), CFrame.new(0.5, 0.32, -0.25) * CFrame.Angles(0, math.rad(-42), math.rad(-6)), P.WOOD_DARK, Enum.Material.Wood, false)
	addBox(m, originCF, s, "Pebble1", Vector3.new(0.75, 0.45, 0.65), CFrame.new(-1.1, 0.22, -0.5), P.BASALT_DARK)
	addBox(m, originCF, s, "Pebble2", Vector3.new(0.55, 0.35, 0.55), CFrame.new(1.0, 0.18, 0.55), P.BASALT_MID)
	return m
end

-- ============================================================================
-- 5. DECORATIVE OBJECTS (9 Fences, Lanterns, Red Paw Banners, Props)
-- ============================================================================

local function buildDarkWoodenFence(originCF: CFrame, scale: number?, parent: Instance?): Model
	local s = scale or 1
	local m = newModel("DecorativeObjects", "DarkWoodenFence", originCF, parent)
	for _, xSide in ipairs({ -2.4, 2.4 }) do
		addBox(m, originCF, s, "PostPlinth_" .. xSide, Vector3.new(1.1, 0.55, 1.1), CFrame.new(xSide, 0.275, 0), P.BASALT_DARK)
		addBox(m, originCF, s, "Post_" .. xSide, Vector3.new(0.72, 2.55, 0.72), CFrame.new(xSide, 1.65, 0), P.WOOD_WARM, Enum.Material.Wood, false)
		addBox(m, originCF, s, "PostCap_" .. xSide, Vector3.new(0.88, 0.28, 0.88), CFrame.new(xSide, 3.05, 0), P.WOOD_DARK, Enum.Material.Wood, false)
	end
	addBox(m, originCF, s, "RailTop", Vector3.new(5.8, 0.36, 0.32), CFrame.new(0, 2.45, 0), P.WOOD_WARM, Enum.Material.Wood, false)
	addBox(m, originCF, s, "RailBot", Vector3.new(5.8, 0.32, 0.28), CFrame.new(0, 1.25, 0), P.WOOD_DARK, Enum.Material.Wood, false)
	return m
end

local function buildVolcanicLanternPost(originCF: CFrame, scale: number?, parent: Instance?): Model
	local s = scale or 1
	local m = newModel("DecorativeObjects", "VolcanicLanternPost", originCF, parent)
	m:SetAttribute("HasEnvironmentalAnim", true)
	addBox(m, originCF, s, "StoneBase", Vector3.new(2.0, 0.8, 2.0), CFrame.new(0, 0.4, 0), P.BASALT_DEEP)
	addBox(m, originCF, s, "StoneStep", Vector3.new(1.5, 0.6, 1.5), CFrame.new(0, 1.1, 0), P.BASALT_MID)
	addBox(m, originCF, s, "TimberPole", Vector3.new(0.68, 2.6, 0.68), CFrame.new(0, 2.65, 0), P.WOOD_DARK, Enum.Material.Wood, false)
	addWarmLantern(m, originCF, s, "PostLantern", Vector3.new(0, 4.55, 0), 20, 1.1)
	return m
end

local function buildRedPawBannerPost(originCF: CFrame, scale: number?, parent: Instance?): Model
	local s = scale or 1
	local m = newModel("DecorativeObjects", "RedPawBannerPost", originCF, parent)
	m:SetAttribute("HasEnvironmentalAnim", true)
	addBox(m, originCF, s, "StoneFoot", Vector3.new(2.2, 0.85, 2.2), CFrame.new(0, 0.425, 0), P.BASALT_DEEP)
	addBox(m, originCF, s, "StoneCollar", Vector3.new(1.6, 0.65, 1.6), CFrame.new(0, 1.15, 0), P.BASALT_MID)
	addBox(m, originCF, s, "MainPole", Vector3.new(0.74, 6.2, 0.74), CFrame.new(0, 4.4, 0), P.WOOD_WARM, Enum.Material.Wood, false)
	addBox(m, originCF, s, "TopFinial", Vector3.new(0.95, 0.42, 0.95), CFrame.new(0, 7.65, 0), P.WOOD_DARK, Enum.Material.Wood, false)
	-- Horizontal gallows beam extending to Banner (-X) and Lantern (+X)
	addBox(m, originCF, s, "CrossBeam", Vector3.new(5.4, 0.58, 0.58), CFrame.new(-0.2, 6.75, 0), P.WOOD_WARM, Enum.Material.Wood, false)
	addBox(m, originCF, s, "BraceL", Vector3.new(1.5, 0.34, 0.36), CFrame.new(-1.1, 5.9, 0) * CFrame.Angles(0, 0, math.rad(42)), P.WOOD_DARK, Enum.Material.Wood, false)

	-- Hanging crimson banner + white paw on -X arm
	addBox(m, originCF, s, "BannerCloth", Vector3.new(2.15, 3.25, 0.22), CFrame.new(-1.75, 4.85, 0), P.BANNER_RED, Enum.Material.SmoothPlastic, false)
	addBox(m, originCF, s, "BannerTailL", Vector3.new(0.84, 0.58, 0.22), CFrame.new(-2.40, 2.98, 0), P.BANNER_DARK, Enum.Material.SmoothPlastic, false)
	addBox(m, originCF, s, "BannerTailR", Vector3.new(0.84, 0.58, 0.22), CFrame.new(-1.10, 2.98, 0), P.BANNER_DARK, Enum.Material.SmoothPlastic, false)
	addBox(m, originCF, s, "BannerGoldTip", Vector3.new(0.55, 0.28, 0.24), CFrame.new(-1.75, 3.15, 0), P.CRYSTAL_GOLD, Enum.Material.SmoothPlastic, false)
	addPawEmblem(m, originCF, s, "FrontPaw", CFrame.new(-1.75, 5.05, 0.14), 0.90)
	addPawEmblem(m, originCF, s, "BackPaw", CFrame.new(-1.75, 5.05, -0.14) * CFrame.Angles(0, math.pi, 0), 0.90)

	-- Warm hanging lantern on +X end of crossbeam
	addBox(m, originCF, s, "LanternChain", Vector3.new(0.24, 0.55, 0.24), CFrame.new(1.95, 6.2, 0), P.IRON_DARK, Enum.Material.SmoothPlastic, false)
	addWarmLantern(m, originCF, s, "ArmLantern", CFrame.new(1.95, 5.3, 0).Position, 20, 1.15)
	return m
end

local function buildVolcanicBannerWallPost(originCF: CFrame, scale: number?, parent: Instance?): Model
	local s = scale or 1
	local m = newModel("DecorativeObjects", "VolcanicBannerWallPost", originCF, parent)
	addBox(m, originCF, s, "Plinth", Vector3.new(1.9, 0.75, 1.9), CFrame.new(0, 0.375, 0), P.BASALT_DEEP)
	addBox(m, originCF, s, "Post", Vector3.new(0.68, 5.6, 0.68), CFrame.new(0, 3.55, 0), P.WOOD_DARK, Enum.Material.Wood, false)
	addBox(m, originCF, s, "HangerBar", Vector3.new(2.5, 0.42, 0.42), CFrame.new(0, 5.85, 0.45), P.WOOD_WARM, Enum.Material.Wood, false)
	addBox(m, originCF, s, "BannerBody", Vector3.new(1.85, 2.8, 0.20), CFrame.new(0, 4.25, 0.45), P.BANNER_RED, Enum.Material.SmoothPlastic, false)
	addBox(m, originCF, s, "BannerTipL", Vector3.new(0.72, 0.45, 0.20), CFrame.new(-0.56, 2.65, 0.45), P.BANNER_DARK, Enum.Material.SmoothPlastic, false)
	addBox(m, originCF, s, "BannerTipR", Vector3.new(0.72, 0.45, 0.20), CFrame.new(0.56, 2.65, 0.45), P.BANNER_DARK, Enum.Material.SmoothPlastic, false)
	addPawEmblem(m, originCF, s, "WallPaw", CFrame.new(0, 4.4, 0.58), 0.78)
	return m
end

local function buildWoodenCrate(originCF: CFrame, scale: number?, parent: Instance?): Model
	local s = scale or 1
	local m = newModel("DecorativeObjects", "WoodenCrate", originCF, parent)
	addBox(m, originCF, s, "CoreBox", Vector3.new(1.95, 1.95, 1.95), CFrame.new(0, 0.975, 0), P.WOOD_WARM, Enum.Material.Wood, false)
	addBox(m, originCF, s, "FrameTop", Vector3.new(2.12, 0.28, 2.12), CFrame.new(0, 1.85, 0), P.WOOD_DARK, Enum.Material.Wood, false)
	addBox(m, originCF, s, "FrameBot", Vector3.new(2.12, 0.28, 2.12), CFrame.new(0, 0.14, 0), P.WOOD_DARK, Enum.Material.Wood, false)
	addBox(m, originCF, s, "DiagBrace", Vector3.new(0.24, 1.9, 2.08), CFrame.new(0, 0.98, 0) * CFrame.Angles(0, 0, math.rad(45)), P.WOOD_DARK, Enum.Material.Wood, false)
	return m
end

local function buildWoodenBarrel(originCF: CFrame, scale: number?, parent: Instance?): Model
	local s = scale or 1
	local m = newModel("DecorativeObjects", "WoodenBarrel", originCF, parent)
	addBox(m, originCF, s, "Staves", Vector3.new(1.65, 2.05, 1.65), CFrame.new(0, 1.025, 0), P.WOOD_WARM, Enum.Material.Wood, false)
	addBox(m, originCF, s, "HoopTop", Vector3.new(1.78, 0.26, 1.78), CFrame.new(0, 1.65, 0), P.IRON_DARK, Enum.Material.SmoothPlastic, false)
	addBox(m, originCF, s, "HoopBot", Vector3.new(1.78, 0.26, 1.78), CFrame.new(0, 0.40, 0), P.IRON_DARK, Enum.Material.SmoothPlastic, false)
	addBox(m, originCF, s, "Lid", Vector3.new(1.42, 0.18, 1.42), CFrame.new(0, 2.08, 0), P.WOOD_DARK, Enum.Material.Wood, false)
	return m
end

local function buildBasaltStonePillar(originCF: CFrame, scale: number?, parent: Instance?): Model
	local s = scale or 1
	local m = newModel("DecorativeObjects", "BasaltStonePillar", originCF, parent)
	addBox(m, originCF, s, "BasePlinth", Vector3.new(2.8, 0.9, 2.8), CFrame.new(0, 0.45, 0), P.BASALT_DEEP)
	addBox(m, originCF, s, "Shaft", Vector3.new(1.9, 4.4, 1.9), CFrame.new(0, 3.1, 0), P.BASALT_DARK)
	addBox(m, originCF, s, "EmberBand", Vector3.new(2.02, 0.36, 2.02), CFrame.new(0, 3.6, 0), P.LAVA_ORANGE, Enum.Material.Neon, false, 0, false)
	addBox(m, originCF, s, "Capital", Vector3.new(2.6, 0.85, 2.6), CFrame.new(0, 5.7, 0), P.BASALT_MID)
	addBox(m, originCF, s, "TopCap", Vector3.new(1.7, 0.55, 1.7), CFrame.new(0, 6.4, 0), P.BASALT_LIGHT)
	return m
end

local function buildVolcanicWarningSign(originCF: CFrame, scale: number?, parent: Instance?): Model
	local s = scale or 1
	local m = newModel("DecorativeObjects", "VolcanicWarningSign", originCF, parent)
	addBox(m, originCF, s, "ConeFoot", Vector3.new(1.5, 0.28, 1.5), CFrame.new(0, 0.14, 0), P.BASALT_DEEP)
	addBox(m, originCF, s, "ConeBot", Vector3.new(1.05, 0.65, 1.05), CFrame.new(0, 0.60, 0), P.WARN_ORANGE, Enum.Material.SmoothPlastic, false)
	addBox(m, originCF, s, "ConeStripe", Vector3.new(0.84, 0.46, 0.84), CFrame.new(0, 1.15, 0), P.WHITE_PAW, Enum.Material.SmoothPlastic, false)
	addBox(m, originCF, s, "ConeTip", Vector3.new(0.58, 0.55, 0.58), CFrame.new(0, 1.65, 0), P.WARN_ORANGE, Enum.Material.SmoothPlastic, false)
	return m
end

local function buildSmallVolcanicProps(originCF: CFrame, scale: number?, parent: Instance?): Model
	local s = scale or 1
	local m = newModel("DecorativeObjects", "SmallVolcanicProps", originCF, parent)
	addBox(m, originCF, s, "BrickA", Vector3.new(1.2, 0.55, 0.9), CFrame.new(-0.55, 0.275, 0.25), P.BASALT_MID)
	addBox(m, originCF, s, "BrickB", Vector3.new(1.1, 0.50, 0.85), CFrame.new(-0.45, 0.78, 0.20) * CFrame.Angles(0, math.rad(16), 0), P.BASALT_DARK)
	addBox(m, originCF, s, "MiniCrate", Vector3.new(1.15, 1.15, 1.15), CFrame.new(0.75, 0.575, -0.25), P.WOOD_WARM, Enum.Material.Wood, false)
	addBox(m, originCF, s, "EmberChunk", Vector3.new(0.55, 0.45, 0.55), CFrame.new(0.2, 0.225, 0.85), P.LAVA_ORANGE, Enum.Material.Neon, false, 0, false)
	return m
end

-- ============================================================================
-- CATALOG & LIBRARY MANAGEMENT
-- ============================================================================

LavaBiomeAssetBuilder.Catalog = {
	PathAssets = {
		{ name = "DarkBasaltPathTile", category = "PathAssets", build = buildDarkBasaltPathTile },
		{ name = "CrackedVolcanicStoneTile", category = "PathAssets", build = buildCrackedVolcanicStoneTile },
		{ name = "LavaCrackTile", category = "PathAssets", build = buildLavaCrackTile },
		{ name = "BrokenStonePavement", category = "PathAssets", build = buildBrokenStonePavement },
		{ name = "RaisedStoneBorder", category = "PathAssets", build = buildRaisedStoneBorder },
		{ name = "LavaEdgePiece", category = "PathAssets", build = buildLavaEdgePiece },
		{ name = "SteppingStones", category = "PathAssets", build = buildSteppingStones },
	},
	VolcanicRocks = {
		{ name = "SmallVolcanicRock", category = "VolcanicRocks", build = buildSmallVolcanicRock },
		{ name = "MediumBasaltFormation", category = "VolcanicRocks", build = buildMediumBasaltFormation },
		{ name = "LargeVolcanicBoulder", category = "VolcanicRocks", build = buildLargeVolcanicBoulder },
		{ name = "LayeredRockCluster", category = "VolcanicRocks", build = buildLayeredRockCluster },
		{ name = "LavaCrackedRock", category = "VolcanicRocks", build = buildLavaCrackedRock },
		{ name = "SmallMagmaVent", category = "VolcanicRocks", build = buildSmallMagmaVent },
		{ name = "LavaCascadeRock", category = "VolcanicRocks", build = buildLavaCascadeRock },
		{ name = "VolcanicLavaArch", category = "VolcanicRocks", build = buildVolcanicLavaArch },
	},
	Crystals = {
		{ name = "RedMagmaCrystal", category = "Crystals", build = buildRedMagmaCrystal },
		{ name = "OrangeGlowingCrystal", category = "Crystals", build = buildOrangeGlowingCrystal },
		{ name = "MagentaMagmaCrystal", category = "Crystals", build = buildMagentaMagmaCrystal },
		{ name = "SmallCrystalCluster", category = "Crystals", build = buildSmallCrystalCluster },
		{ name = "LargeCrystalFormation", category = "Crystals", build = buildLargeCrystalFormation },
	},
	Vegetation = {
		{ name = "DeadVoxelTree", category = "Vegetation", build = buildDeadVoxelTree },
		{ name = "TallDeadVolcanicTree", category = "Vegetation", build = buildTallDeadVolcanicTree },
		{ name = "DarkRedBush", category = "Vegetation", build = buildDarkRedBush },
		{ name = "SmallRedVolcanicPlant", category = "Vegetation", build = buildSmallRedVolcanicPlant },
		{ name = "ScatteredDeadBranches", category = "Vegetation", build = buildScatteredDeadBranches },
	},
	DecorativeObjects = {
		{ name = "DarkWoodenFence", category = "DecorativeObjects", build = buildDarkWoodenFence },
		{ name = "VolcanicLanternPost", category = "DecorativeObjects", build = buildVolcanicLanternPost },
		{ name = "RedPawBannerPost", category = "DecorativeObjects", build = buildRedPawBannerPost },
		{ name = "VolcanicBannerWallPost", category = "DecorativeObjects", build = buildVolcanicBannerWallPost },
		{ name = "WoodenCrate", category = "DecorativeObjects", build = buildWoodenCrate },
		{ name = "WoodenBarrel", category = "DecorativeObjects", build = buildWoodenBarrel },
		{ name = "BasaltStonePillar", category = "DecorativeObjects", build = buildBasaltStonePillar },
		{ name = "VolcanicWarningSign", category = "DecorativeObjects", build = buildVolcanicWarningSign },
		{ name = "SmallVolcanicProps", category = "DecorativeObjects", build = buildSmallVolcanicProps },
	},
}

local EXPECTED_LIBRARY_VERSION = 1

function LavaBiomeAssetBuilder.EnsureLibrary(parentOverride: Instance?): Folder
	local rootParent: Instance = parentOverride or ServerStorage
	local existing = rootParent:FindFirstChild("LavaBiomeAssets")
	if existing and existing:IsA("Folder") and existing:GetAttribute("LibraryVersion") == EXPECTED_LIBRARY_VERSION then
		local complete = true
		for _, catName in ipairs(LavaBiomeAssetBuilder.CATEGORIES) do
			local sub = existing:FindFirstChild(catName)
			local list = (LavaBiomeAssetBuilder.Catalog :: any)[catName]
			if not sub or not list or #sub:GetChildren() < #list then
				complete = false
				break
			end
		end
		if complete then
			return existing
		end
	end

	if existing then
		existing:Destroy()
	end

	local lib = Instance.new("Folder")
	lib.Name = "LavaBiomeAssets"
	lib:SetAttribute("BiomeId", "VolcanicJungle")
	lib:SetAttribute("LibraryVersion", EXPECTED_LIBRARY_VERSION)

	local totalCount = 0
	for _, catName in ipairs(LavaBiomeAssetBuilder.CATEGORIES) do
		local catFolder = Instance.new("Folder")
		catFolder.Name = catName
		local list = (LavaBiomeAssetBuilder.Catalog :: any)[catName] :: { AssetEntry }
		for _, entry in ipairs(list) do
			entry.build(CFrame.identity, 1, catFolder)
			totalCount += 1
		end
		catFolder.Parent = lib
		task.wait()
	end

	lib:SetAttribute("AssetCount", totalCount)
	lib.Parent = rootParent
	return lib
end

function LavaBiomeAssetBuilder.SpawnFromLibrary(
	category: string,
	assetName: string,
	cframe: CFrame,
	scale: number?,
	parent: Instance?
): Model
	local lib = LavaBiomeAssetBuilder.EnsureLibrary()
	local catFolder = lib:FindFirstChild(category)
	local template = if catFolder then catFolder:FindFirstChild(assetName) else nil
	if not template or not template:IsA("Model") then
		error(string.format("[LavaBiomeAssetBuilder] Asset '%s/%s' not found in LavaBiomeAssets", category, assetName))
	end

	local s = scale or 1
	local clone = template:Clone()
	if math.abs(s - 1) > 1e-4 then
		clone:ScaleTo(s)
	end
	if clone:GetAttribute("HasAnimatedWaterfall") == true or clone:GetAttribute("HasEnvironmentalAnim") == true then
		clone:SetAttribute("IslandScale", s)
	end
	for _, desc in ipairs(clone:GetDescendants()) do
		if desc:IsA("BasePart") then
			desc.Anchored = true
			desc.CanCollide = false
			desc.CanQuery = false
			desc.CanTouch = false
		end
	end
	clone:PivotTo(cframe)
	if parent then
		clone.Parent = parent
	end
	return clone
end

return LavaBiomeAssetBuilder
