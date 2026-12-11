--!strict
-- PetRevealArenaBuilder.luau
-- Builds the reusable isolated 3D Voxel Fantasy Sanctuary Pet Reveal Arena prefab
-- (three-tier stone pedestal, front glowing paw keystone, dual crimson paw banner
-- pillars, glowing lanterns, crystals, floating islands/clouds, orbital rune rings,
-- Primordial rift extras, and 1 shared model supporting all 11+ rarity atmosphere themes).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PetRevealArenaBuilder = {}

PetRevealArenaBuilder.PREFAB_NAME = "PetRevealArenaPrefab"
PetRevealArenaBuilder.ARENA_VERSION = 3
PetRevealArenaBuilder.PEDESTAL_TOP_REL_Y = 2.65

local BLENDER_STAGE_NAME = "BlenderHatchStage"

export type ArenaTheme = {
	primary: Color3,
	secondary: Color3,
	crystalA: Color3,
	crystalB: Color3,
	cloudTint: Color3,
	clockTime: number,
	brightness: number,
	ambient: Color3,
	outdoorAmbient: Color3,
	colorShiftTop: Color3,
	atmoColor: Color3,
	atmoDecay: Color3,
	atmoDensity: number,
	atmoHaze: number,
	bloomIntensity: number,
	bloomThreshold: number,
	sunRaysIntensity: number,
	dramaticLevel: number,
}

PetRevealArenaBuilder.RARITY_THEMES = {
	Common = {
		primary = Color3.fromRGB(232, 238, 248),
		secondary = Color3.fromRGB(255, 255, 255),
		crystalA = Color3.fromRGB(218, 228, 242),
		crystalB = Color3.fromRGB(168, 198, 232),
		cloudTint = Color3.fromRGB(244, 248, 255),
		clockTime = 14.6,
		brightness = 2.0,
		ambient = Color3.fromRGB(132, 144, 168),
		outdoorAmbient = Color3.fromRGB(148, 162, 186),
		colorShiftTop = Color3.fromRGB(255, 252, 245),
		atmoColor = Color3.fromRGB(214, 228, 252),
		atmoDecay = Color3.fromRGB(168, 194, 235),
		atmoDensity = 0.24,
		atmoHaze = 1.4,
		bloomIntensity = 0.26,
		bloomThreshold = 1.55,
		sunRaysIntensity = 0.08,
		dramaticLevel = 1.0,
	},
	Uncommon = {
		primary = Color3.fromRGB(72, 232, 118),
		secondary = Color3.fromRGB(184, 255, 198),
		crystalA = Color3.fromRGB(84, 236, 128),
		crystalB = Color3.fromRGB(68, 206, 184),
		cloudTint = Color3.fromRGB(224, 250, 232),
		clockTime = 14.8,
		brightness = 2.0,
		ambient = Color3.fromRGB(122, 148, 134),
		outdoorAmbient = Color3.fromRGB(136, 168, 150),
		colorShiftTop = Color3.fromRGB(228, 255, 236),
		atmoColor = Color3.fromRGB(186, 244, 208),
		atmoDecay = Color3.fromRGB(128, 206, 168),
		atmoDensity = 0.25,
		atmoHaze = 1.5,
		bloomIntensity = 0.30,
		bloomThreshold = 1.48,
		sunRaysIntensity = 0.09,
		dramaticLevel = 1.4,
	},
	Rare = {
		primary = Color3.fromRGB(58, 174, 255),
		secondary = Color3.fromRGB(168, 238, 255),
		crystalA = Color3.fromRGB(68, 186, 255),
		crystalB = Color3.fromRGB(108, 142, 255),
		cloudTint = Color3.fromRGB(218, 238, 255),
		clockTime = 15.2,
		brightness = 1.95,
		ambient = Color3.fromRGB(116, 136, 168),
		outdoorAmbient = Color3.fromRGB(132, 158, 192),
		colorShiftTop = Color3.fromRGB(212, 238, 255),
		atmoColor = Color3.fromRGB(164, 214, 255),
		atmoDecay = Color3.fromRGB(108, 168, 236),
		atmoDensity = 0.27,
		atmoHaze = 1.6,
		bloomIntensity = 0.34,
		bloomThreshold = 1.42,
		sunRaysIntensity = 0.10,
		dramaticLevel = 1.8,
	},
	Epic = {
		primary = Color3.fromRGB(182, 82, 255),
		secondary = Color3.fromRGB(234, 174, 255),
		crystalA = Color3.fromRGB(196, 92, 255),
		crystalB = Color3.fromRGB(118, 148, 255),
		cloudTint = Color3.fromRGB(232, 206, 255),
		clockTime = 16.0,
		brightness = 1.88,
		ambient = Color3.fromRGB(126, 108, 156),
		outdoorAmbient = Color3.fromRGB(144, 122, 182),
		colorShiftTop = Color3.fromRGB(236, 204, 255),
		atmoColor = Color3.fromRGB(198, 158, 248),
		atmoDecay = Color3.fromRGB(142, 102, 206),
		atmoDensity = 0.30,
		atmoHaze = 1.9,
		bloomIntensity = 0.40,
		bloomThreshold = 1.35,
		sunRaysIntensity = 0.11,
		dramaticLevel = 2.2,
	},
	Legendary = {
		primary = Color3.fromRGB(255, 198, 48),
		secondary = Color3.fromRGB(255, 244, 156),
		crystalA = Color3.fromRGB(255, 126, 48),
		crystalB = Color3.fromRGB(78, 174, 255),
		cloudTint = Color3.fromRGB(255, 232, 212),
		clockTime = 16.4,
		brightness = 2.05,
		ambient = Color3.fromRGB(142, 126, 118),
		outdoorAmbient = Color3.fromRGB(166, 148, 142),
		colorShiftTop = Color3.fromRGB(255, 236, 192),
		atmoColor = Color3.fromRGB(232, 210, 248),
		atmoDecay = Color3.fromRGB(218, 168, 186),
		atmoDensity = 0.28,
		atmoHaze = 1.8,
		bloomIntensity = 0.44,
		bloomThreshold = 1.30,
		sunRaysIntensity = 0.14,
		dramaticLevel = 2.8,
	},
	Mythic = {
		primary = Color3.fromRGB(255, 48, 78),
		secondary = Color3.fromRGB(255, 152, 112),
		crystalA = Color3.fromRGB(255, 62, 84),
		crystalB = Color3.fromRGB(122, 152, 255),
		cloudTint = Color3.fromRGB(255, 206, 216),
		clockTime = 17.3,
		brightness = 1.92,
		ambient = Color3.fromRGB(138, 104, 124),
		outdoorAmbient = Color3.fromRGB(158, 122, 146),
		colorShiftTop = Color3.fromRGB(255, 192, 198),
		atmoColor = Color3.fromRGB(224, 168, 218),
		atmoDecay = Color3.fromRGB(204, 112, 148),
		atmoDensity = 0.31,
		atmoHaze = 2.1,
		bloomIntensity = 0.48,
		bloomThreshold = 1.24,
		sunRaysIntensity = 0.15,
		dramaticLevel = 3.4,
	},
	Cosmic = {
		primary = Color3.fromRGB(108, 86, 255),
		secondary = Color3.fromRGB(64, 224, 255),
		crystalA = Color3.fromRGB(132, 94, 255),
		crystalB = Color3.fromRGB(68, 218, 255),
		cloudTint = Color3.fromRGB(186, 192, 246),
		clockTime = 20.6,
		brightness = 1.72,
		ambient = Color3.fromRGB(98, 102, 158),
		outdoorAmbient = Color3.fromRGB(116, 124, 186),
		colorShiftTop = Color3.fromRGB(178, 196, 255),
		atmoColor = Color3.fromRGB(122, 138, 232),
		atmoDecay = Color3.fromRGB(72, 68, 156),
		atmoDensity = 0.34,
		atmoHaze = 2.2,
		bloomIntensity = 0.52,
		bloomThreshold = 1.20,
		sunRaysIntensity = 0.10,
		dramaticLevel = 3.8,
	},
	Secret = {
		primary = Color3.fromRGB(36, 234, 198),
		secondary = Color3.fromRGB(142, 255, 242),
		crystalA = Color3.fromRGB(48, 238, 198),
		crystalB = Color3.fromRGB(92, 146, 255),
		cloudTint = Color3.fromRGB(176, 228, 236),
		clockTime = 20.2,
		brightness = 1.78,
		ambient = Color3.fromRGB(92, 128, 142),
		outdoorAmbient = Color3.fromRGB(110, 154, 168),
		colorShiftTop = Color3.fromRGB(178, 255, 244),
		atmoColor = Color3.fromRGB(118, 196, 218),
		atmoDecay = Color3.fromRGB(64, 118, 152),
		atmoDensity = 0.32,
		atmoHaze = 2.0,
		bloomIntensity = 0.52,
		bloomThreshold = 1.20,
		sunRaysIntensity = 0.11,
		dramaticLevel = 3.9,
	},
	Eternal = {
		primary = Color3.fromRGB(255, 214, 92),
		secondary = Color3.fromRGB(255, 142, 54),
		crystalA = Color3.fromRGB(255, 182, 68),
		crystalB = Color3.fromRGB(255, 246, 178),
		cloudTint = Color3.fromRGB(255, 236, 210),
		clockTime = 16.0,
		brightness = 2.15,
		ambient = Color3.fromRGB(148, 128, 116),
		outdoorAmbient = Color3.fromRGB(172, 148, 138),
		colorShiftTop = Color3.fromRGB(255, 238, 194),
		atmoColor = Color3.fromRGB(246, 216, 188),
		atmoDecay = Color3.fromRGB(224, 158, 126),
		atmoDensity = 0.28,
		atmoHaze = 1.8,
		bloomIntensity = 0.54,
		bloomThreshold = 1.18,
		sunRaysIntensity = 0.16,
		dramaticLevel = 4.0,
	},
	Divine = {
		primary = Color3.fromRGB(255, 246, 206),
		secondary = Color3.fromRGB(255, 204, 72),
		crystalA = Color3.fromRGB(255, 236, 146),
		crystalB = Color3.fromRGB(238, 246, 255),
		cloudTint = Color3.fromRGB(255, 252, 240),
		clockTime = 13.4,
		brightness = 2.25,
		ambient = Color3.fromRGB(158, 152, 142),
		outdoorAmbient = Color3.fromRGB(182, 174, 162),
		colorShiftTop = Color3.fromRGB(255, 252, 232),
		atmoColor = Color3.fromRGB(255, 246, 220),
		atmoDecay = Color3.fromRGB(240, 216, 178),
		atmoDensity = 0.24,
		atmoHaze = 1.5,
		bloomIntensity = 0.56,
		bloomThreshold = 1.16,
		sunRaysIntensity = 0.18,
		dramaticLevel = 4.1,
	},
	Infinity = {
		primary = Color3.fromRGB(62, 212, 255),
		secondary = Color3.fromRGB(226, 250, 255),
		crystalA = Color3.fromRGB(78, 224, 255),
		crystalB = Color3.fromRGB(188, 240, 255),
		cloudTint = Color3.fromRGB(214, 242, 255),
		clockTime = 19.4,
		brightness = 1.92,
		ambient = Color3.fromRGB(108, 136, 168),
		outdoorAmbient = Color3.fromRGB(128, 162, 198),
		colorShiftTop = Color3.fromRGB(212, 246, 255),
		atmoColor = Color3.fromRGB(156, 222, 255),
		atmoDecay = Color3.fromRGB(96, 158, 226),
		atmoDensity = 0.30,
		atmoHaze = 2.0,
		bloomIntensity = 0.58,
		bloomThreshold = 1.14,
		sunRaysIntensity = 0.14,
		dramaticLevel = 4.4,
	},
	Astral = {
		primary = Color3.fromRGB(186, 128, 255),
		secondary = Color3.fromRGB(92, 198, 255),
		crystalA = Color3.fromRGB(192, 134, 255),
		crystalB = Color3.fromRGB(108, 210, 255),
		cloudTint = Color3.fromRGB(210, 196, 255),
		clockTime = 20.4,
		brightness = 1.84,
		ambient = Color3.fromRGB(110, 108, 162),
		outdoorAmbient = Color3.fromRGB(132, 128, 192),
		colorShiftTop = Color3.fromRGB(214, 194, 255),
		atmoColor = Color3.fromRGB(168, 148, 246),
		atmoDecay = Color3.fromRGB(104, 88, 186),
		atmoDensity = 0.33,
		atmoHaze = 2.1,
		bloomIntensity = 0.58,
		bloomThreshold = 1.14,
		sunRaysIntensity = 0.12,
		dramaticLevel = 4.5,
	},
	Omega = {
		primary = Color3.fromRGB(255, 58, 92),
		secondary = Color3.fromRGB(255, 174, 66),
		crystalA = Color3.fromRGB(255, 62, 92),
		crystalB = Color3.fromRGB(164, 72, 255),
		cloudTint = Color3.fromRGB(242, 188, 206),
		clockTime = 21.2,
		brightness = 1.76,
		ambient = Color3.fromRGB(118, 88, 124),
		outdoorAmbient = Color3.fromRGB(138, 104, 146),
		colorShiftTop = Color3.fromRGB(255, 172, 188),
		atmoColor = Color3.fromRGB(198, 124, 178),
		atmoDecay = Color3.fromRGB(132, 62, 118),
		atmoDensity = 0.36,
		atmoHaze = 2.3,
		bloomIntensity = 0.62,
		bloomThreshold = 1.12,
		sunRaysIntensity = 0.12,
		dramaticLevel = 4.6,
	},
	Singularity = {
		primary = Color3.fromRGB(142, 48, 255),
		secondary = Color3.fromRGB(186, 110, 255),
		crystalA = Color3.fromRGB(122, 42, 236),
		crystalB = Color3.fromRGB(36, 22, 68),
		cloudTint = Color3.fromRGB(134, 106, 184),
		clockTime = 22.0,
		brightness = 1.56,
		ambient = Color3.fromRGB(78, 64, 118),
		outdoorAmbient = Color3.fromRGB(96, 82, 144),
		colorShiftTop = Color3.fromRGB(164, 128, 242),
		atmoColor = Color3.fromRGB(96, 72, 168),
		atmoDecay = Color3.fromRGB(48, 30, 96),
		atmoDensity = 0.40,
		atmoHaze = 2.5,
		bloomIntensity = 0.64,
		bloomThreshold = 1.10,
		sunRaysIntensity = 0.08,
		dramaticLevel = 4.7,
	},
	Primordial = {
		primary = Color3.fromRGB(255, 92, 32),
		secondary = Color3.fromRGB(255, 206, 58),
		crystalA = Color3.fromRGB(255, 76, 28),
		crystalB = Color3.fromRGB(255, 186, 44),
		cloudTint = Color3.fromRGB(255, 178, 146),
		clockTime = 17.8,
		brightness = 2.02,
		ambient = Color3.fromRGB(146, 98, 92),
		outdoorAmbient = Color3.fromRGB(172, 118, 106),
		colorShiftTop = Color3.fromRGB(255, 198, 138),
		atmoColor = Color3.fromRGB(236, 148, 128),
		atmoDecay = Color3.fromRGB(186, 76, 56),
		atmoDensity = 0.36,
		atmoHaze = 2.4,
		bloomIntensity = 0.68,
		bloomThreshold = 1.06,
		sunRaysIntensity = 0.16,
		dramaticLevel = 5.0,
	},
} :: { [string]: ArenaTheme }

function PetRevealArenaBuilder.GetTheme(rarity: string): ArenaTheme
	return PetRevealArenaBuilder.RARITY_THEMES[rarity] or PetRevealArenaBuilder.RARITY_THEMES.Mythic
end

local function makePart(
	name: string,
	size: Vector3,
	cf: CFrame,
	col: Color3,
	mat: Enum.Material?,
	parent: Instance,
	shape: Enum.PartType?,
	trans: number?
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
	p.CastShadow = false
	p.Transparency = trans or 0
	p.Parent = parent
	return p
end

local function makeNeonPaw(
	parent: Instance,
	originCF: CFrame,
	scale: number,
	col: Color3,
	prefix: string,
	tintRole: string?,
	trans: number?
): Model
	local paw = Instance.new("Model")
	paw.Name = prefix
	local depth = 0.18 * scale
	local palm = makePart(prefix .. "_Palm", Vector3.new(1.20 * scale, 0.88 * scale, depth), originCF * CFrame.new(0, -0.22 * scale, 0), col, Enum.Material.Neon, paw, nil, trans)
	local palmTop = makePart(prefix .. "_PalmTop", Vector3.new(0.86 * scale, 0.32 * scale, depth), originCF * CFrame.new(0, 0.28 * scale, 0), col, Enum.Material.Neon, paw, nil, trans)
	paw.PrimaryPart = palm
	local parts: { Part } = { palm, palmTop }
	for idx, off in ipairs({
		Vector3.new(-0.74, 0.42, 0),
		Vector3.new(-0.26, 0.78, 0),
		Vector3.new(0.26, 0.78, 0),
		Vector3.new(0.74, 0.42, 0),
	}) do
		local toe = makePart(prefix .. "_Toe" .. idx, Vector3.new(0.36 * scale, 0.40 * scale, depth), originCF * CFrame.new(off * scale), col, Enum.Material.Neon, paw, nil, trans)
		table.insert(parts, toe)
	end
	if tintRole then
		for _, pt in ipairs(parts) do
			pt:SetAttribute("ArenaTintRole", tintRole)
		end
	end
	paw.Parent = parent
	return paw
end

local function buildVoxelBannerPaw(parent: Instance, originCF: CFrame, scale: number, col: Color3, prefix: string)
	local depth = 0.16 * scale
	makePart(prefix .. "_Palm", Vector3.new(1.24 * scale, 0.90 * scale, depth), originCF * CFrame.new(0, -0.24 * scale, 0), col, Enum.Material.SmoothPlastic, parent)
	makePart(prefix .. "_PalmTop", Vector3.new(0.88 * scale, 0.34 * scale, depth), originCF * CFrame.new(0, 0.28 * scale, 0), col, Enum.Material.SmoothPlastic, parent)
	for idx, off in ipairs({
		Vector3.new(-0.74, 0.42, 0),
		Vector3.new(-0.26, 0.78, 0),
		Vector3.new(0.26, 0.78, 0),
		Vector3.new(0.74, 0.42, 0),
	}) do
		makePart(prefix .. "_Toe" .. idx, Vector3.new(0.36 * scale, 0.40 * scale, depth), originCF * CFrame.new(off * scale), col, Enum.Material.SmoothPlastic, parent)
	end
end

local function buildVoxelTree(parent: Instance, baseCF: CFrame, scale: number, tag: string)
	local trunkCol = Color3.fromRGB(116, 72, 38)
	local leafA = Color3.fromRGB(78, 178, 56)
	local leafB = Color3.fromRGB(108, 212, 68)
	makePart(tag .. "_Trunk", Vector3.new(1.35, 4.6, 1.35) * scale, baseCF * CFrame.new(0, 2.3 * scale, 0), trunkCol, nil, parent)
	makePart(tag .. "_Canopy1", Vector3.new(5.0, 2.2, 5.0) * scale, baseCF * CFrame.new(0, 5.2 * scale, 0), leafA, nil, parent)
	makePart(tag .. "_Canopy2", Vector3.new(3.8, 1.9, 3.8) * scale, baseCF * CFrame.new(0.2 * scale, 6.8 * scale, -0.1 * scale), leafB, nil, parent)
	makePart(tag .. "_Canopy3", Vector3.new(2.2, 1.4, 2.2) * scale, baseCF * CFrame.new(-0.1 * scale, 8.1 * scale, 0.1 * scale), leafA, nil, parent)
end

local function buildVoxelBush(parent: Instance, baseCF: CFrame, scale: number, tag: string)
	local leafA = Color3.fromRGB(72, 178, 54)
	local leafB = Color3.fromRGB(104, 210, 68)
	makePart(tag .. "_A", Vector3.new(2.0, 1.45, 1.8) * scale, baseCF * CFrame.new(0, 0.72 * scale, 0), leafA, nil, parent)
	makePart(tag .. "_B", Vector3.new(1.4, 1.05, 1.4) * scale, baseCF * CFrame.new(0.55 * scale, 1.05 * scale, 0.25 * scale), leafB, nil, parent)
end

local function buildCrystalCluster(parent: Instance, baseCF: CFrame, scale: number, tintRole: string, col: Color3, tag: string)
	local shards = {
		{ size = Vector3.new(0.75, 2.6, 0.75), offset = Vector3.new(0, 1.15, 0), rot = Vector3.new(6, 12, -8) },
		{ size = Vector3.new(0.55, 1.9, 0.55), offset = Vector3.new(0.52, 0.82, 0.22), rot = Vector3.new(-10, -18, 22) },
		{ size = Vector3.new(0.50, 1.6, 0.50), offset = Vector3.new(-0.48, 0.68, -0.18), rot = Vector3.new(14, 24, -24) },
	}
	for i, s in ipairs(shards) do
		local cCF = baseCF * CFrame.new(s.offset * scale) * CFrame.Angles(math.rad(s.rot.X), math.rad(s.rot.Y), math.rad(s.rot.Z))
		local shard = makePart(tag .. "_" .. i, s.size * scale, cCF, col, Enum.Material.Neon, parent)
		shard:SetAttribute("ArenaTintRole", tintRole)
	end
end

local function buildBannerPillar(parent: Instance, originCF: CFrame, sideSign: number, tag: string, stoneLight: Color3, stoneMid: Color3, stoneDark: Color3)
	-- Positioned outside R >= 14.4 so 360-deg orbit camera never clips
	local pos = Vector3.new(sideSign * 16.5, 0, -6.5)
	local yaw = math.rad(-sideSign * 24)
	local pCF = originCF * CFrame.new(pos) * CFrame.Angles(0, yaw, 0)

	makePart(tag .. "_PlinthBot", Vector3.new(6.8, 1.2, 6.2), pCF * CFrame.new(0, 0.6, 0), stoneDark, nil, parent)
	makePart(tag .. "_PlinthTop", Vector3.new(5.8, 1.0, 5.2), pCF * CFrame.new(0, 1.7, 0), stoneMid, nil, parent)
	makePart(tag .. "_Shaft", Vector3.new(4.8, 11.4, 4.2), pCF * CFrame.new(0, 7.9, 0), stoneMid, nil, parent)
	makePart(tag .. "_Buttress", Vector3.new(1.5, 7.4, 3.6), pCF * CFrame.new(sideSign * 2.5, 5.2, 0.1), stoneDark, nil, parent)
	makePart(tag .. "_CapNeck", Vector3.new(5.6, 1.2, 4.8), pCF * CFrame.new(0, 14.1, 0), stoneLight, nil, parent)
	makePart(tag .. "_CapTop", Vector3.new(6.2, 1.1, 5.4), pCF * CFrame.new(0, 15.2, 0), stoneDark, nil, parent)
	makePart(tag .. "_BattlementL", Vector3.new(1.7, 0.9, 1.8), pCF * CFrame.new(-1.8, 16.1, 0.6), stoneLight, nil, parent)
	makePart(tag .. "_BattlementR", Vector3.new(1.7, 0.9, 1.8), pCF * CFrame.new(1.8, 16.1, -0.6), stoneLight, nil, parent)
	makePart(tag .. "_Moss1", Vector3.new(2.2, 0.7, 1.6), pCF * CFrame.new(-0.9, 15.9, 1.4), Color3.fromRGB(96, 198, 62), nil, parent)

	-- Inner glowing stone brazier (facing inward toward arena center)
	makePart(tag .. "_BrazierBowl", Vector3.new(2.2, 1.0, 2.2), pCF * CFrame.new(0, 2.7, 2.7), stoneDark, nil, parent)
	local brazierFlame = makePart(tag .. "_BrazierGlow", Vector3.new(1.5, 1.4, 1.5), pCF * CFrame.new(0, 3.55, 2.7), Color3.fromRGB(255, 168, 52), Enum.Material.Neon, parent)
	brazierFlame:SetAttribute("ArenaTintRole", "Brazier")

	-- Gold Crossbar + Deep Crimson Red Hanging Paw Banner (+Z inward face)
	makePart(tag .. "_BannerRod", Vector3.new(4.2, 0.36, 0.36), pCF * CFrame.new(0, 13.0, 2.35), Color3.fromRGB(255, 206, 62), nil, parent)
	makePart(tag .. "_BannerBody", Vector3.new(3.4, 5.2, 0.24), pCF * CFrame.new(0, 10.2, 2.35), Color3.fromRGB(194, 34, 46), nil, parent)
	makePart(tag .. "_BannerTailL", Vector3.new(1.3, 1.1, 0.24), pCF * CFrame.new(-1.05, 7.2, 2.35), Color3.fromRGB(194, 34, 46), nil, parent)
	makePart(tag .. "_BannerTailR", Vector3.new(1.3, 1.1, 0.24), pCF * CFrame.new(1.05, 7.2, 2.35), Color3.fromRGB(194, 34, 46), nil, parent)
	makePart(tag .. "_BannerTrim", Vector3.new(3.4, 0.32, 0.28), pCF * CFrame.new(0, 12.6, 2.35), Color3.fromRGB(255, 206, 62), nil, parent)
	buildVoxelBannerPaw(parent, pCF * CFrame.new(0, 10.4, 2.54), 0.92, Color3.fromRGB(252, 248, 244), tag .. "_Paw")
end

local function buildLanternPedestal(parent: Instance, originCF: CFrame, sideSign: number, tag: string, stoneMid: Color3, stoneDark: Color3)
	local pCF = originCF * CFrame.new(sideSign * 15.6, 0, 2.8)
	makePart(tag .. "_Base", Vector3.new(2.8, 0.9, 2.8), pCF * CFrame.new(0, 0.45, 0), stoneDark, nil, parent)
	makePart(tag .. "_Post", Vector3.new(2.0, 3.2, 2.0), pCF * CFrame.new(0, 2.45, 0), stoneMid, nil, parent)
	makePart(tag .. "_Cap", Vector3.new(2.4, 0.48, 2.4), pCF * CFrame.new(0, 4.25, 0), stoneDark, nil, parent)
	makePart(tag .. "_Glass", Vector3.new(1.35, 1.55, 1.35), pCF * CFrame.new(0, 5.22, 0), Color3.fromRGB(255, 224, 96), Enum.Material.Neon, parent)
	makePart(tag .. "_Roof", Vector3.new(1.9, 0.52, 1.9), pCF * CFrame.new(0, 6.20, 0), stoneDark, nil, parent)
	makePart(tag .. "_RoofTip", Vector3.new(0.9, 0.42, 0.9), pCF * CFrame.new(0, 6.62, 0), stoneMid, nil, parent)
	buildVoxelBush(parent, originCF * CFrame.new(sideSign * 15.0, 0, 5.2), 1.0, tag .. "_Bush")
end

local function buildFloatingIsland(parent: Instance, islandCF: CFrame, scale: number, tag: string, stoneMid: Color3, stoneDark: Color3)
	local s = scale
	makePart(tag .. "_Grass", Vector3.new(14, 1.8, 12) * s, islandCF, Color3.fromRGB(88, 182, 68), nil, parent)
	makePart(tag .. "_EarthTop", Vector3.new(13, 3.0, 11) * s, islandCF * CFrame.new(0, -2.2 * s, 0), stoneMid, nil, parent)
	makePart(tag .. "_EarthMid", Vector3.new(9.5, 4.2, 8.2) * s, islandCF * CFrame.new(0, -5.6 * s, 0), stoneDark, nil, parent)
	makePart(tag .. "_EarthTip", Vector3.new(5.2, 4.5, 4.8) * s, islandCF * CFrame.new(0, -9.6 * s, 0), stoneDark, nil, parent)
	buildVoxelTree(parent, islandCF * CFrame.new(-2.2 * s, 0.9 * s, 0.8 * s), 0.68 * s, tag .. "_TreeA")
	buildVoxelTree(parent, islandCF * CFrame.new(2.8 * s, 0.9 * s, -1.2 * s), 0.54 * s, tag .. "_TreeB")
end

function PetRevealArenaBuilder.BuildArenaModel(originCF: CFrame?): Model
	local origin = originCF or CFrame.new(0, 0, 0)
	local arena = Instance.new("Model")
	arena.Name = PetRevealArenaBuilder.PREFAB_NAME
	arena:SetAttribute("ArenaVersion", PetRevealArenaBuilder.ARENA_VERSION)

	local STONE_LIGHT = Color3.fromRGB(164, 158, 184)
	local STONE_MID = Color3.fromRGB(118, 112, 138)
	local STONE_DARK = Color3.fromRGB(78, 74, 98)
	local GOLD_DEFAULT = Color3.fromRGB(255, 198, 48)
	local GLOW_DEFAULT = Color3.fromRGB(255, 240, 156)

	local arenaRoot = makePart("ArenaRoot", Vector3.new(1, 1, 1), origin, STONE_MID, nil, arena, nil, 1)
	arena.PrimaryPart = arenaRoot

	-- =========================================================================
	-- 1. FLOATING SANCTUARY STONE COURTYARD & STEPPED ROCKY UNDERSIDE
	-- =========================================================================
	local courtyard = Instance.new("Model")
	courtyard.Name = "SanctuaryCourtyard"
	courtyard.Parent = arena

	makePart(
		"CourtyardTop",
		Vector3.new(0.9, 39.0, 39.0),
		origin * CFrame.new(0, -0.45, 0) * CFrame.Angles(0, 0, math.rad(90)),
		STONE_MID,
		Enum.Material.SmoothPlastic,
		courtyard,
		Enum.PartType.Cylinder
	)
	makePart(
		"CourtyardInnerRing",
		Vector3.new(0.96, 22.0, 22.0),
		origin * CFrame.new(0, -0.44, 0) * CFrame.Angles(0, 0, math.rad(90)),
		STONE_DARK,
		Enum.Material.SmoothPlastic,
		courtyard,
		Enum.PartType.Cylinder
	)
	-- Tapered rocky floating-island base below courtyard so orbit angles look solid
	makePart(
		"CourtyardUnder1",
		Vector3.new(2.8, 33.5, 33.5),
		origin * CFrame.new(0, -2.2, 0) * CFrame.Angles(0, 0, math.rad(90)),
		STONE_DARK,
		Enum.Material.SmoothPlastic,
		courtyard,
		Enum.PartType.Cylinder
	)
	makePart(
		"CourtyardUnder2",
		Vector3.new(3.8, 22.0, 22.0),
		origin * CFrame.new(0, -5.4, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color3.fromRGB(58, 54, 74),
		Enum.Material.SmoothPlastic,
		courtyard,
		Enum.PartType.Cylinder
	)
	makePart("CourtyardSpire", Vector3.new(11.0, 4.8, 11.0), origin * CFrame.new(0, -9.2, 0), Color3.fromRGB(48, 44, 62), nil, courtyard)

	for i = 1, 16 do
		local a = (i / 16) * math.pi * 2
		local r = 19.2
		makePart(
			"RimStone_" .. i,
			Vector3.new(3.6, 0.72, 2.1),
			origin * CFrame.new(math.cos(a) * r, -0.18, math.sin(a) * r) * CFrame.Angles(0, -a + math.pi * 0.5, 0),
			if i % 2 == 0 then STONE_LIGHT else STONE_DARK,
			nil,
			courtyard
		)
	end

	-- =========================================================================
	-- 2. THREE-TIER CIRCULAR STONE PEDESTAL + FRONT GLOWING PAW KEYSTONE
	-- =========================================================================
	local pedFolder = Instance.new("Model")
	pedFolder.Name = "ThreeTierPedestal"
	pedFolder.Parent = arena

	-- Tier 1 (Y = 0 .. 0.72, R = 7.2)
	makePart("Tier1Stone", Vector3.new(0.72, 14.4, 14.4), origin * CFrame.new(0, 0.36, 0) * CFrame.Angles(0, 0, math.rad(90)), STONE_DARK, nil, pedFolder, Enum.PartType.Cylinder)
	local t1Trim = makePart("Tier1GlowTrim", Vector3.new(0.14, 14.65, 14.65), origin * CFrame.new(0, 0.66, 0) * CFrame.Angles(0, 0, math.rad(90)), GOLD_DEFAULT, Enum.Material.Neon, pedFolder, Enum.PartType.Cylinder)
	t1Trim:SetAttribute("ArenaTintRole", "Primary")
	for i = 1, 12 do
		local a = (i / 12) * math.pi * 2
		makePart("Tier1Block_" .. i, Vector3.new(1.8, 0.64, 1.0), origin * CFrame.new(math.cos(a) * 7.2, 0.32, math.sin(a) * 7.2) * CFrame.Angles(0, -a + math.pi * 0.5, 0), STONE_MID, nil, pedFolder)
	end

	-- Tier 2 (Y = 0.72 .. 1.57, R = 5.6)
	makePart("Tier2Stone", Vector3.new(0.85, 11.2, 11.2), origin * CFrame.new(0, 1.145, 0) * CFrame.Angles(0, 0, math.rad(90)), STONE_MID, nil, pedFolder, Enum.PartType.Cylinder)
	local t2Trim = makePart("Tier2GlowTrim", Vector3.new(0.14, 11.45, 11.45), origin * CFrame.new(0, 1.50, 0) * CFrame.Angles(0, 0, math.rad(90)), GOLD_DEFAULT, Enum.Material.Neon, pedFolder, Enum.PartType.Cylinder)
	t2Trim:SetAttribute("ArenaTintRole", "Primary")
	for i = 1, 8 do
		local a = (i / 8) * math.pi * 2
		local runeStrip = makePart("Tier2Rune_" .. i, Vector3.new(1.15, 0.16, 0.45), origin * CFrame.new(math.cos(a) * 5.65, 1.14, math.sin(a) * 5.65) * CFrame.Angles(0, -a + math.pi * 0.5, 0), GLOW_DEFAULT, Enum.Material.Neon, pedFolder)
		runeStrip:SetAttribute("ArenaTintRole", "Secondary")
	end

	-- Tier 3 (Y = 1.57 .. 2.52, Top Disc = 2.65)
	makePart("Tier3Stone", Vector3.new(0.95, 8.0, 8.0), origin * CFrame.new(0, 2.045, 0) * CFrame.Angles(0, 0, math.rad(90)), STONE_LIGHT, nil, pedFolder, Enum.PartType.Cylinder)
	local t3Halo = makePart("Tier3HaloRing", Vector3.new(0.16, 7.2, 7.2), origin * CFrame.new(0, 2.56, 0) * CFrame.Angles(0, 0, math.rad(90)), GOLD_DEFAULT, Enum.Material.Neon, pedFolder, Enum.PartType.Cylinder)
	t3Halo:SetAttribute("ArenaTintRole", "Primary")
	local topDisc = makePart("PedestalGlowTop", Vector3.new(0.14, 5.8, 5.8), origin * CFrame.new(0, 2.58, 0) * CFrame.Angles(0, 0, math.rad(90)), GLOW_DEFAULT, Enum.Material.Neon, pedFolder, Enum.PartType.Cylinder)
	topDisc:SetAttribute("ArenaTintRole", "Secondary")
	makePart("PedestalShadowDisc", Vector3.new(0.05, 3.8, 3.8), origin * CFrame.new(0, 2.66, 0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(28, 22, 42), Enum.Material.SmoothPlastic, pedFolder, Enum.PartType.Cylinder, 0.60)

	-- Front Glowing Paw Keystone (+Z facing front camera)
	makePart("KeystoneBase", Vector3.new(2.8, 2.0, 1.3), origin * CFrame.new(0, 1.05, 4.10), STONE_DARK, nil, pedFolder)
	makePart("KeystoneTrim", Vector3.new(2.4, 1.65, 1.15), origin * CFrame.new(0, 1.12, 4.25), STONE_MID, nil, pedFolder)
	makeNeonPaw(pedFolder, origin * CFrame.new(0, 1.18, 4.92), 0.56, GOLD_DEFAULT, "PedestalFrontPaw", "Primary", 0)

	-- Soft Volumetric Rising Light Column behind Pet
	local beamOuter = makePart("PedestalLightBeam", Vector3.new(14.0, 5.4, 5.4), origin * CFrame.new(0, 9.4, 0) * CFrame.Angles(0, 0, math.rad(90)), GLOW_DEFAULT, Enum.Material.Neon, pedFolder, Enum.PartType.Cylinder, 0.84)
	beamOuter:SetAttribute("ArenaTintRole", "Beam")
	local beamCore = makePart("PedestalLightCore", Vector3.new(11.5, 3.1, 3.1), origin * CFrame.new(0, 8.2, 0) * CFrame.Angles(0, 0, math.rad(90)), Color3.new(1, 1, 1), Enum.Material.Neon, pedFolder, Enum.PartType.Cylinder, 0.87)
	beamCore:SetAttribute("ArenaTintRole", "BeamCore")

	-- =========================================================================
	-- 3. ORBITAL RINGS, FLOOR RUNES, FLOATING ROCKS & FLOATING GLOWING PAWS
	-- =========================================================================
	local runeRing = Instance.new("Model")
	runeRing.Name = "RuneRing"
	local runePivot = makePart("RunePivot", Vector3.new(0.4, 0.4, 0.4), origin * CFrame.new(0, 0.16, 0), GOLD_DEFAULT, nil, runeRing, nil, 1)
	runeRing.PrimaryPart = runePivot
	for i = 1, 16 do
		local a = (i / 16) * math.pi * 2
		local r = 7.85
		local seg = makePart("FloorRune_" .. i, Vector3.new(1.15, 0.12, 0.44), origin * CFrame.new(math.cos(a) * r, 0.14, math.sin(a) * r) * CFrame.Angles(0, -a + math.pi * 0.5, 0), GOLD_DEFAULT, Enum.Material.Neon, runeRing)
		seg:SetAttribute("ArenaTintRole", "Primary")
	end
	runeRing.Parent = arena

	local energyRing = Instance.new("Model")
	energyRing.Name = "FloatingEnergyRing"
	local ePivot = makePart("EnergyRingPivot", Vector3.new(0.4, 0.4, 0.4), origin * CFrame.new(0, 4.9, 0), GLOW_DEFAULT, nil, energyRing, nil, 1)
	energyRing.PrimaryPart = ePivot
	for i = 1, 16 do
		local a = (i / 16) * math.pi * 2
		local r = 4.65
		local arc = makePart("ArcSeg_" .. i, Vector3.new(1.62, 0.14, 0.14), origin * CFrame.new(math.cos(a) * r, 4.9, math.sin(a) * r) * CFrame.Angles(0, -a + math.pi * 0.5, 0), GLOW_DEFAULT, Enum.Material.Neon, energyRing, nil, 0.18)
		arc:SetAttribute("ArenaTintRole", "Secondary")
	end
	energyRing.Parent = arena

	local energyRing2 = Instance.new("Model")
	energyRing2.Name = "FloatingEnergyRing2"
	local ePivot2 = makePart("EnergyRing2Pivot", Vector3.new(0.4, 0.4, 0.4), origin * CFrame.new(0, 4.4, 0), GOLD_DEFAULT, nil, energyRing2, nil, 1)
	energyRing2.PrimaryPart = ePivot2
	for i = 1, 12 do
		local a = (i / 12) * math.pi * 2
		local r = 5.35
		local arc = makePart("OuterArc_" .. i, Vector3.new(1.45, 0.12, 0.12), origin * CFrame.new(math.cos(a) * r, 4.4, math.sin(a) * r) * CFrame.Angles(0, -a + math.pi * 0.5, 0), GOLD_DEFAULT, Enum.Material.Neon, energyRing2, nil, 0.24)
		arc:SetAttribute("ArenaTintRole", "Primary")
	end
	energyRing2.Parent = arena

	-- Floating stone fragments hovering around Tier 2/3 rim (kept below Y <= 4.1 so 360 sightline stays 100% clear)
	local rocksFolder = Instance.new("Folder")
	rocksFolder.Name = "FloatingRocks"
	rocksFolder.Parent = arena
	local rockSpecs = {
		{ r = 5.6, a = 0.35, y = 2.65, sz = Vector3.new(0.85, 0.72, 0.85), spd = 0.32 },
		{ r = 6.2, a = 1.15, y = 3.25, sz = Vector3.new(1.05, 0.86, 0.92), spd = -0.26 },
		{ r = 5.3, a = 1.95, y = 2.40, sz = Vector3.new(0.75, 0.65, 0.75), spd = 0.28 },
		{ r = 6.4, a = 2.75, y = 3.40, sz = Vector3.new(1.12, 0.92, 1.05), spd = -0.30 },
		{ r = 5.5, a = 3.55, y = 2.75, sz = Vector3.new(0.88, 0.76, 0.82), spd = 0.34 },
		{ r = 6.1, a = 4.35, y = 3.15, sz = Vector3.new(0.95, 0.84, 0.92), spd = -0.24 },
		{ r = 5.4, a = 5.15, y = 2.55, sz = Vector3.new(0.78, 0.68, 0.78), spd = 0.29 },
		{ r = 6.3, a = 5.85, y = 3.30, sz = Vector3.new(1.02, 0.88, 0.96), spd = -0.32 },
	}
	for i, rk in ipairs(rockSpecs) do
		local rCF = origin * CFrame.new(math.cos(rk.a) * rk.r, rk.y, math.sin(rk.a) * rk.r) * CFrame.Angles(0.3 * i, 0.5 * i, 0.2 * i)
		local rock = makePart("FloatingRock_" .. i, rk.sz, rCF, if i % 2 == 0 then STONE_MID else STONE_LIGHT, nil, rocksFolder)
		rock:SetAttribute("OrbitRadius", rk.r)
		rock:SetAttribute("OrbitAngle", rk.a)
		rock:SetAttribute("OrbitHeight", rk.y)
		rock:SetAttribute("OrbitSpeed", rk.spd)
		rock:SetAttribute("SpinSpeed", if i % 2 == 0 then 0.85 else -0.75)
	end

	-- Semi-translucent glowing voxel paws flanking pedestal
	local pawsFolder = Instance.new("Folder")
	pawsFolder.Name = "FloatingPaws"
	pawsFolder.Parent = arena
	local pawLocs = {
		{ x = -5.2, y = 6.1, z = -1.6, yaw = 14, sc = 0.90 },
		{ x = 5.2, y = 6.1, z = -1.6, yaw = -14, sc = 0.90 },
		{ x = -7.2, y = 7.4, z = -4.2, yaw = 22, sc = 0.72 },
		{ x = 7.2, y = 7.4, z = -4.2, yaw = -22, sc = 0.72 },
	}
	for i, pl in ipairs(pawLocs) do
		local pwCF = origin * CFrame.new(pl.x, pl.y, pl.z) * CFrame.Angles(0, math.rad(pl.yaw), 0)
		local pm = makeNeonPaw(pawsFolder, pwCF, pl.sc, GLOW_DEFAULT, "FloatingPaw_" .. i, "Secondary", 0.14)
		pm:SetAttribute("BaseX", pl.x)
		pm:SetAttribute("BaseY", pl.y)
		pm:SetAttribute("BaseZ", pl.z)
		pm:SetAttribute("BaseYaw", math.rad(pl.yaw))
		pm:SetAttribute("Phase", i * 1.4)
	end

	-- =========================================================================
	-- 4. FANTASY SANCTUARY PERIMETER (Strictly R >= 14.0 -> 0 Camera Clipping!)
	-- =========================================================================
	local bgFolder = Instance.new("Model")
	bgFolder.Name = "SanctuaryBackground"
	bgFolder.Parent = arena

	buildBannerPillar(bgFolder, origin, -1, "LeftBannerPillar", STONE_LIGHT, STONE_MID, STONE_DARK)
	buildBannerPillar(bgFolder, origin, 1, "RightBannerPillar", STONE_LIGHT, STONE_MID, STONE_DARK)
	buildLanternPedestal(bgFolder, origin, -1, "LeftLantern", STONE_MID, STONE_DARK)
	buildLanternPedestal(bgFolder, origin, 1, "RightLantern", STONE_MID, STONE_DARK)

	-- Crystal Formations (outside orbit corridor R >= 14.2) + 6 tiny low rim crystals (Y <= 1.1)
	buildCrystalCluster(bgFolder, origin * CFrame.new(-15.0, 0, -1.2) * CFrame.Angles(0, math.rad(20), 0), 1.25, "CrystalA", GOLD_DEFAULT, "FrontCrystalL")
	buildCrystalCluster(bgFolder, origin * CFrame.new(15.0, 0, -1.2) * CFrame.Angles(0, math.rad(-20), 0), 1.25, "CrystalA", GOLD_DEFAULT, "FrontCrystalR")
	buildCrystalCluster(bgFolder, origin * CFrame.new(-13.4, 0, -13.8) * CFrame.Angles(0, math.rad(35), 0), 1.15, "CrystalB", GLOW_DEFAULT, "RearCrystalL")
	buildCrystalCluster(bgFolder, origin * CFrame.new(13.4, 0, -13.8) * CFrame.Angles(0, math.rad(-35), 0), 1.15, "CrystalB", GLOW_DEFAULT, "RearCrystalR")
	for i = 1, 6 do
		local a = math.rad(35 + (i - 1) * 58)
		buildCrystalCluster(bgFolder, origin * CFrame.new(math.cos(a) * 8.4, 0, math.sin(a) * 8.4) * CFrame.Angles(0, -a, 0), 0.42, "CrystalB", GLOW_DEFAULT, "PedestalCrystal_" .. i)
	end

	-- Rear Ancient Stone Ruin Archway (Z = -18.5, open sightline view cleanly behind pedestal)
	local archCF = origin * CFrame.new(0, 0, -18.5)
	makePart("BackArchPillarL", Vector3.new(2.4, 9.6, 2.4), archCF * CFrame.new(-4.8, 4.8, 0), STONE_MID, nil, bgFolder)
	makePart("BackArchPillarR", Vector3.new(2.4, 9.6, 2.4), archCF * CFrame.new(4.8, 4.8, 0), STONE_MID, nil, bgFolder)
	makePart("BackArchLintel", Vector3.new(12.6, 2.1, 2.7), archCF * CFrame.new(0, 10.6, 0), STONE_DARK, nil, bgFolder)
	makePart("BackArchCapL", Vector3.new(3.6, 0.9, 2.5), archCF * CFrame.new(-3.6, 12.1, 0), STONE_LIGHT, nil, bgFolder)
	makePart("BackArchCapR", Vector3.new(3.6, 0.9, 2.5), archCF * CFrame.new(3.6, 12.1, 0), STONE_LIGHT, nil, bgFolder)
	makePart("BackArchMoss", Vector3.new(4.2, 0.7, 2.2), archCF * CFrame.new(-1.8, 12.0, 0.2), Color3.fromRGB(92, 194, 62), nil, bgFolder)
	local archRune = makePart("BackArchKeystone", Vector3.new(1.5, 1.5, 2.9), archCF * CFrame.new(0, 10.5, 0), GOLD_DEFAULT, Enum.Material.Neon, bgFolder)
	archRune:SetAttribute("ArenaTintRole", "Primary")

	-- Flanking Sanctuary Voxel Trees & Shrubs
	buildVoxelTree(bgFolder, origin * CFrame.new(-21.2, 0, -14.2), 1.08, "SanctuaryTree_1")
	buildVoxelTree(bgFolder, origin * CFrame.new(21.2, 0, -14.2), 1.04, "SanctuaryTree_2")
	buildVoxelTree(bgFolder, origin * CFrame.new(-23.2, 0, 5.2), 0.94, "SanctuaryTree_3")
	buildVoxelTree(bgFolder, origin * CFrame.new(23.2, 0, 5.2), 0.94, "SanctuaryTree_4")

	-- =========================================================================
	-- 5. 360-DEGREE DISTANT FLOATING ISLANDS & SOFT PASTEL VOXEL CLOUDS
	-- =========================================================================
	local skyFolder = Instance.new("Model")
	skyFolder.Name = "DistantSkyScenery"
	skyFolder.Parent = arena
	local islandDefs = {
		{ x = -44, y = 10, z = -34, yaw = 18, sc = 1.05 },
		{ x = 44, y = 11, z = -32, yaw = -22, sc = 1.00 },
		{ x = -54, y = 6, z = 10, yaw = 42, sc = 0.88 },
		{ x = 54, y = 7, z = 12, yaw = -38, sc = 0.88 },
		{ x = -28, y = 8, z = 48, yaw = 160, sc = 0.82 },
		{ x = 30, y = 9, z = 46, yaw = -155, sc = 0.86 },
	}
	for i, il in ipairs(islandDefs) do
		buildFloatingIsland(skyFolder, origin * CFrame.new(il.x, il.y, il.z) * CFrame.Angles(0, math.rad(il.yaw), 0), il.sc, "SkyIsland_" .. i, STONE_MID, STONE_DARK)
	end

	local cloudDefs = {
		{ x = -34, y = 16, z = -44, sz = Vector3.new(22, 5.2, 11) },
		{ x = 36, y = 18, z = -42, sz = Vector3.new(24, 5.6, 12) },
		{ x = 0, y = 21, z = -56, sz = Vector3.new(30, 6.2, 13) },
		{ x = -52, y = -2, z = -14, sz = Vector3.new(20, 4.8, 12) },
		{ x = 52, y = -1, z = -12, sz = Vector3.new(20, 4.8, 12) },
		{ x = -38, y = 15, z = 42, sz = Vector3.new(22, 5.0, 11) },
		{ x = 38, y = 16, z = 40, sz = Vector3.new(22, 5.0, 11) },
		{ x = 0, y = -5, z = 46, sz = Vector3.new(28, 5.4, 12) },
	}
	for i, cl in ipairs(cloudDefs) do
		local cCF = origin * CFrame.new(cl.x, cl.y, cl.z)
		local cA = makePart("CloudA_" .. i, cl.sz, cCF, Color3.fromRGB(246, 238, 255), Enum.Material.SmoothPlastic, skyFolder, nil, 0.26)
		cA:SetAttribute("ArenaTintRole", "Cloud")
		local cB = makePart("CloudB_" .. i, cl.sz * Vector3.new(0.66, 0.72, 0.78), cCF * CFrame.new(cl.sz.X * 0.12, cl.sz.Y * 0.55, 0), Color3.fromRGB(246, 238, 255), Enum.Material.SmoothPlastic, skyFolder, nil, 0.28)
		cB:SetAttribute("ArenaTintRole", "Cloud")
	end

	-- =========================================================================
	-- 6. PRIMORDIAL RIFT EXTRAS (Hidden unless Rarity == "Primordial")
	-- =========================================================================
	local priFolder = Instance.new("Folder")
	priFolder.Name = "PrimordialRiftExtras"
	priFolder.Parent = arena
	for i = 1, 6 do
		local a = math.rad(28 + (i - 1) * 60)
		local r = 16.4
		local baseY = 8.6 + (i % 2) * 1.4
		local mCF = origin * CFrame.new(math.cos(a) * r, baseY, math.sin(a) * r) * CFrame.Angles(math.rad(12), -a, math.rad(16))
		local shard = makePart("PrimordialObsidian_" .. i, Vector3.new(1.4, 6.2, 1.4), mCF, Color3.fromRGB(32, 16, 24), Enum.Material.SmoothPlastic, priFolder, nil, 1)
		shard:SetAttribute("PrimordialVisible", true)
		shard:SetAttribute("PrimordialTargetTrans", 0)
		shard:SetAttribute("RiftRelX", math.cos(a) * r)
		shard:SetAttribute("RiftRelY", baseY)
		shard:SetAttribute("RiftRelZ", math.sin(a) * r)
		shard:SetAttribute("RiftAngle", -a)
		local core = makePart("PrimordialMagmaVein_" .. i, Vector3.new(0.55, 5.4, 1.55), mCF, Color3.fromRGB(255, 96, 32), Enum.Material.Neon, priFolder, nil, 1)
		core:SetAttribute("PrimordialVisible", true)
		core:SetAttribute("PrimordialTargetTrans", 0.12)
		core:SetAttribute("RiftRelX", math.cos(a) * r)
		core:SetAttribute("RiftRelY", baseY)
		core:SetAttribute("RiftRelZ", math.sin(a) * r)
		core:SetAttribute("RiftAngle", -a)
	end

	-- =========================================================================
	-- 7. CLIENT-ONLY LIGHTS & LIGHTWEIGHT AMBIENT PARTICLES (OFF when idle)
	-- =========================================================================
	local lightsFolder = Instance.new("Folder")
	lightsFolder.Name = "DynamicLights"
	lightsFolder.Parent = arena

	local keyAnchor = makePart("HeroKeyLightAnchor", Vector3.new(0.4, 0.4, 0.4), origin * CFrame.new(0, 10.5, 4.5), GLOW_DEFAULT, nil, lightsFolder, nil, 1)
	local keyLight = Instance.new("PointLight")
	keyLight.Name = "HeroKeyLight"
	keyLight.Color = Color3.fromRGB(255, 244, 224)
	keyLight.Range = 44
	keyLight.Brightness = 1.65
	keyLight.Enabled = false
	keyLight.Parent = keyAnchor

	local underAnchor = makePart("PedestalUnderGlowAnchor", Vector3.new(0.4, 0.4, 0.4), origin * CFrame.new(0, 3.3, 0), GOLD_DEFAULT, nil, lightsFolder, nil, 1)
	local underLight = Instance.new("PointLight")
	underLight.Name = "PedestalUnderLight"
	underLight.Color = GOLD_DEFAULT
	underLight.Range = 28
	underLight.Brightness = 1.9
	underLight.Enabled = false
	underLight.Parent = underAnchor

	local rimAnchor = makePart("HeroRimLightAnchor", Vector3.new(0.4, 0.4, 0.4), origin * CFrame.new(0, 6.6, -5.5), GOLD_DEFAULT, nil, lightsFolder, nil, 1)
	local rimLight = Instance.new("PointLight")
	rimLight.Name = "HeroRimLight"
	rimLight.Color = GOLD_DEFAULT
	rimLight.Range = 36
	rimLight.Brightness = 2.0
	rimLight.Enabled = false
	rimLight.Parent = rimAnchor

	local partFolder = Instance.new("Folder")
	partFolder.Name = "AmbientParticles"
	partFolder.Parent = arena

	local dustHost = makePart("ArenaMagicDustHost", Vector3.new(10.5, 0.4, 10.5), origin * CFrame.new(0, 2.75, 0), GLOW_DEFAULT, nil, partFolder, nil, 1)
	local dustEmitter = Instance.new("ParticleEmitter")
	dustEmitter.Name = "SanctuaryMagicDust"
	dustEmitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.16),
		NumberSequenceKeypoint.new(0.5, 0.34),
		NumberSequenceKeypoint.new(1, 0),
	})
	dustEmitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.18),
		NumberSequenceKeypoint.new(1, 1),
	})
	dustEmitter.Lifetime = NumberRange.new(1.4, 2.5)
	dustEmitter.Speed = NumberRange.new(1.6, 3.4)
	dustEmitter.SpreadAngle = Vector2.new(24, 24)
	dustEmitter.Acceleration = Vector3.new(0, 1.5, 0)
	dustEmitter.LightEmission = 0.85
	dustEmitter.Rate = 12
	dustEmitter.Enabled = false
	dustEmitter.Parent = dustHost

	local starHost = makePart("HeroStarMotesHost", Vector3.new(6.0, 1.5, 6.0), origin * CFrame.new(0, 4.6, 0), GLOW_DEFAULT, nil, partFolder, nil, 1)
	local starEmitter = Instance.new("ParticleEmitter")
	starEmitter.Name = "HeroStarMotes"
	starEmitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.20),
		NumberSequenceKeypoint.new(0.4, 0.40),
		NumberSequenceKeypoint.new(1, 0),
	})
	starEmitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.10),
		NumberSequenceKeypoint.new(1, 1),
	})
	starEmitter.Lifetime = NumberRange.new(0.9, 1.7)
	starEmitter.Speed = NumberRange.new(1.2, 2.6)
	starEmitter.SpreadAngle = Vector2.new(65, 65)
	starEmitter.LightEmission = 0.95
	starEmitter.Rate = 10
	starEmitter.Enabled = false
	starEmitter.Parent = starHost

	return arena
end

function PetRevealArenaBuilder.FindImportedStage(): Model?
	local prefabs = ReplicatedStorage:FindFirstChild("Prefabs")
	local template = prefabs and prefabs:FindFirstChild(BLENDER_STAGE_NAME)
	if template and template:IsA("Model") and template:GetAttribute("HatchStageAssetId") then
		return template
	end
	return nil
end

function PetRevealArenaBuilder.AttachImportedStage(arena: Model)
	if arena:FindFirstChild(BLENDER_STAGE_NAME) then return end
	local template = PetRevealArenaBuilder.FindImportedStage()
	if not template then return end

	local stage = template:Clone()
	stage:PivotTo(arena:GetPivot())
	-- Tone down large bright Neon slabs AND separate coplanar pedestal meshes so zero Z-fighting occurs at Y=720
	local Z_FIGHT_Y_OFFSETS: { [string]: number } = {
		HR_Accent_rim = -0.045,
		HR_Accent_gold = 0.035,
		HR_Static_gold = 0.045,
		HR_Static_pathLight = 0.025,
		HR_Static_stone2 = 0.02,
		HR_Static_stone3 = -0.02,
	}
	for _, d in ipairs(stage:GetDescendants()) do
		if d:IsA("BasePart") then
			local dy = Z_FIGHT_Y_OFFSETS[d.Name]
			if dy and d:GetAttribute("_ZFightFixed") ~= true then
				d.CFrame = d.CFrame + Vector3.new(0, dy, 0)
				d:SetAttribute("_ZFightFixed", true)
			end
			if d.Material == Enum.Material.Neon then
				if d.Name == "HR_Accent_core" or d.Name == "HR_Lantern_core" or d.Name == "HR_Accent_rim" or d.Name == "HR_Sweep_rim" then
					d.Color = d.Color:Lerp(Color3.fromRGB(48, 36, 22), 0.45)
				else
					d.Color = d.Color:Lerp(Color3.fromRGB(36, 28, 18), 0.28)
				end
			end
		elseif d:IsA("PointLight") then
			d.Brightness = math.min(d.Brightness, 0.55)
		end
	end
	stage.Parent = arena

	for _, name in { "SanctuaryCourtyard", "SanctuaryBackground", "ThreeTierPedestal",
		"RuneRing", "FloatingEnergyRing", "FloatingEnergyRing2", "FloatingPaws", "FloatingRocks" } do
		local old = arena:FindFirstChild(name)
		if old then old:Destroy() end
	end
end

function PetRevealArenaBuilder.ApplyAtmosphere(arena: Model, rarity: string, active: boolean, lowVFX: boolean): ArenaTheme
	local theme = PetRevealArenaBuilder.GetTheme(rarity)
	local isPrimordial = (rarity == "Primordial")

	for _, desc in ipairs(arena:GetDescendants()) do
		if desc:IsA("BasePart") then
			local role = desc:GetAttribute("ArenaTintRole")
			if role == "Primary" then
				desc.Color = theme.primary
			elseif role == "Secondary" then
				desc.Color = theme.secondary
			elseif role == "CrystalA" then
				desc.Color = theme.crystalA
			elseif role == "CrystalB" then
				desc.Color = theme.crystalB
			elseif role == "Brazier" then
				desc.Color = theme.primary:Lerp(Color3.fromRGB(255, 192, 68), 0.38)
			elseif role == "Cloud" then
				desc.Color = theme.cloudTint
			elseif role == "Beam" then
				desc.Color = theme.primary:Lerp(theme.secondary, 0.4)
				desc.Transparency = if active then math.clamp(0.93 - theme.dramaticLevel * 0.01, 0.86, 0.94) else 1
			elseif role == "BeamCore" then
				desc.Color = theme.secondary:Lerp(Color3.new(1, 1, 1), 0.25)
				desc.Transparency = if active then math.clamp(0.95 - theme.dramaticLevel * 0.01, 0.90, 0.96) else 1
			elseif desc:GetAttribute("PrimordialVisible") == true then
				local targetTr = tonumber(desc:GetAttribute("PrimordialTargetTrans")) or 0
				desc.Transparency = if active and isPrimordial then targetTr else 1
			end
		elseif desc:IsA("PointLight") then
			desc.Enabled = active
			if desc.Name == "PedestalUnderLight" then
				desc.Color = theme.primary
				desc.Brightness = math.min(0.45 + theme.dramaticLevel * 0.05, 0.72)
			elseif desc.Name == "HeroRimLight" then
				desc.Color = theme.primary
				desc.Brightness = math.min(0.55 + theme.dramaticLevel * 0.05, 0.85)
			elseif desc.Name == "HeroKeyLight" then
				desc.Color = theme.secondary:Lerp(Color3.new(1, 1, 1), 0.65)
				desc.Brightness = math.min(0.75 + theme.dramaticLevel * 0.05, 1.05)
			elseif desc.Name == "StageLantern" then
				desc.Brightness = 0.55
			end
		elseif desc:IsA("ParticleEmitter") then
			desc.Enabled = active
			if active then
				desc.Color = ColorSequence.new(theme.secondary:Lerp(Color3.new(1, 1, 1), 0.4), theme.primary)
				local baseRate = if desc.Name == "SanctuaryMagicDust" then 7 + theme.dramaticLevel * 3.0 else 5 + theme.dramaticLevel * 2.2
				desc.Rate = math.max(3, math.floor(baseRate * (if lowVFX then 0.45 else 1.0)))
			end
		end
	end

	return theme
end

function PetRevealArenaBuilder.StepArenaAnimation(arena: Model, origin: Vector3, elapsed: number, dramaticLevel: number, isPrimordial: boolean)
	local imported = arena:FindFirstChild(BLENDER_STAGE_NAME)
	if imported then
		local sweep = imported:FindFirstChild("GoldenSweep")
		if sweep and sweep:IsA("Model") then
			sweep:PivotTo(CFrame.new(origin + Vector3.new(0, 3.2, 0)) * CFrame.Angles(0, -elapsed * 0.74, 0))
		end
	end
	local runeRing = arena:FindFirstChild("RuneRing")
	if runeRing and runeRing:IsA("Model") and runeRing.PrimaryPart then
		runeRing:PivotTo(CFrame.new(origin + Vector3.new(0, 0.16, 0)) * CFrame.Angles(0, elapsed * 0.55, 0))
	end

	local energyRing = arena:FindFirstChild("FloatingEnergyRing")
	if energyRing and energyRing:IsA("Model") and energyRing.PrimaryPart then
		energyRing:PivotTo(
			CFrame.new(origin + Vector3.new(0, 4.9 + math.sin(elapsed * 1.9) * 0.16, 0))
				* CFrame.Angles(math.rad(12), -elapsed * 1.15, math.rad(6))
		)
	end

	local energyRing2 = arena:FindFirstChild("FloatingEnergyRing2")
	if energyRing2 and energyRing2:IsA("Model") and energyRing2.PrimaryPart then
		energyRing2:PivotTo(
			CFrame.new(origin + Vector3.new(0, 4.4 - math.sin(elapsed * 1.6) * 0.14, 0))
				* CFrame.Angles(math.rad(-10), elapsed * 0.85, math.rad(-8))
		)
	end

	local rocksFolder = arena:FindFirstChild("FloatingRocks")
	if rocksFolder then
		for _, ch in ipairs(rocksFolder:GetChildren()) do
			if ch:IsA("BasePart") then
				local rad = tonumber(ch:GetAttribute("OrbitRadius")) or 5.8
				local a0 = tonumber(ch:GetAttribute("OrbitAngle")) or 0
				local y0 = tonumber(ch:GetAttribute("OrbitHeight")) or 3.0
				local oSpd = tonumber(ch:GetAttribute("OrbitSpeed")) or 0.3
				local sSpd = tonumber(ch:GetAttribute("SpinSpeed")) or 0.8
				local ang = a0 + elapsed * oSpd
				local bob = math.sin(elapsed * 2.1 + a0 * 2) * 0.24
				ch.CFrame = CFrame.new(origin + Vector3.new(math.cos(ang) * rad, y0 + bob, math.sin(ang) * rad))
					* CFrame.Angles(elapsed * sSpd * 0.6, elapsed * sSpd, elapsed * sSpd * 0.4)
			end
		end
	end

	local pawsFolder = if imported then imported:FindFirstChild("FloatingPaws") else arena:FindFirstChild("FloatingPaws")
	if pawsFolder then
		for _, pm in ipairs(pawsFolder:GetChildren()) do
			if pm:IsA("Model") and pm.PrimaryPart then
				local bx = tonumber(pm:GetAttribute("BaseX")) or 0
				local by = tonumber(pm:GetAttribute("BaseY")) or 6
				local bz = tonumber(pm:GetAttribute("BaseZ")) or 0
				local yaw = tonumber(pm:GetAttribute("BaseYaw")) or 0
				local ph = tonumber(pm:GetAttribute("Phase")) or 0
				local bob = math.sin(elapsed * 2.4 + ph) * 0.28
				pm:PivotTo(CFrame.new(origin + Vector3.new(bx, by + bob, bz)) * CFrame.Angles(0, yaw, math.sin(elapsed * 1.6 + ph) * 0.08))
			end
		end
	end

	local ped = arena:FindFirstChild("ThreeTierPedestal")
	if ped then
		local beam = ped:FindFirstChild("PedestalLightBeam")
		if beam and beam:IsA("BasePart") then
			local baseTr = math.clamp(0.86 - dramaticLevel * 0.025, 0.72, 0.86)
			beam.Transparency = baseTr + math.sin(elapsed * 3.0) * 0.03
		end
	end

	if isPrimordial then
		local pri = arena:FindFirstChild("PrimordialRiftExtras")
		if pri then
			for idx, ch in ipairs(pri:GetChildren()) do
				if ch:IsA("BasePart") then
					local rx = tonumber(ch:GetAttribute("RiftRelX"))
					local ry = tonumber(ch:GetAttribute("RiftRelY"))
					local rz = tonumber(ch:GetAttribute("RiftRelZ"))
					local rAng = tonumber(ch:GetAttribute("RiftAngle")) or 0
					if rx and ry and rz then
						local hover = math.sin(elapsed * 2.8 + idx) * 0.42
						ch.CFrame = CFrame.new(origin + Vector3.new(rx, ry + hover, rz))
							* CFrame.Angles(math.rad(12), rAng, math.rad(16))
					end
				end
			end
		end
	end
end

function PetRevealArenaBuilder.InstallPrefabInReplicatedStorage(): Model
	local prefabs = ReplicatedStorage:FindFirstChild("Prefabs")
	if not prefabs then
		local f = Instance.new("Folder")
		f.Name = "Prefabs"
		f.Parent = ReplicatedStorage
		prefabs = f
	end
	local existing = (prefabs :: Instance):FindFirstChild(PetRevealArenaBuilder.PREFAB_NAME)
	if existing then
		existing:Destroy()
	end
	local model = PetRevealArenaBuilder.BuildArenaModel(CFrame.new(0, 0, 0))
	PetRevealArenaBuilder.ApplyAtmosphere(model, "Mythic", false, false)
	model.Parent = prefabs
	return model
end

return PetRevealArenaBuilder
