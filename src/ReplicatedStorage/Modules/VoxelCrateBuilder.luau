--!strict
-- VoxelCrateBuilder.luau
-- Comprehensive 15-Rarity Modular 3D Voxel Cage & Reliquary System
-- Gives every single rarity tier (Common through Primordial) a distinct structural body silhouette,
-- palette contrast (including Pitch-Black/Cyan Singularity vs Purple Amethyst Epic), and unique crown:
--   1. Common      : Iron Bar Cage (Stone Battlement Crenels + Vertical Bars)
--   2. Uncommon    : Forest Bramble Cage (Emerald Leaf Spires + Timber Bars)
--   3. Rare        : Glacier Vault (Sapphire Ice Spires + Frosted Bars)
--   4. Epic        : Amethyst Crystal Coffer (Magenta-Purple Shards + Side Crystals)
--   5. Legendary   : Solar Gold Reliquary (Radiant Sun-Ray Crown + Gold Blades)
--   6. Mythic      : Abyssal Flame Vault (Rose-Crimson Flame Plume + Twin Blade Fins)
--   7. Cosmic      : Celestial Star Pod (Floating Nebula Sphere + Orbiting Satellites + Halo Ring)
--   8. Secret      : Mystic Prism Vault (Interlocking Diamond Prisms + Tilted Frame Rings)
--   9. Eternal     : Eternal Pyre Shrine (Molten Amber Brazier Horns + Twin Side Pyres)
--  10. Divine      : Seraph Divine Sanctum (White Marble + Wide Sweeping Angel Wings + Sun Halo)
--  11. Infinity    : Spacetime Infinity Vault (Dual Crossed Orbit Rings + Levitating Tesseract Core)
--  12. Astral      : Astral Halo Reliquary (Giant Starlight Halo Ring + 4 Crescent Star Pylons)
--  13. Omega       : Omega Colossus Fortress (Heavy Curved Colossus Horns + Flared Side Buttresses)
--  14. Singularity : Void Singularity Monolith (Pitch-Black Event-Horizon Core + Slanted Cyan Accretion Disk + 4 Obelisks)
--  15. Primordial  : Primordial Cataclysm Reliquary (Obsidian-Gold Dorsal Horn Spire)
--
-- Guaranteed Contract:
--   - PrimaryPart: CrateRoot (CanQuery = true, Anchored = true)
--   - Ground-anchored bottom pivot: PivotOffset at Y = 0 (groundDelta = 0.000)
--   - TowRing preserved for lasso/tow attachment compatibility
--   - Optional RarityBeacon when showBeacon == true
--   - Anti-glare compliant: strictly ZERO PointLights

local GameConfig = require(script.Parent.Parent.Config.GameConfig)

local VoxelCrateBuilder = {}

export type BuildOpts = {
	isBuried: boolean?,
	canCollide: boolean?,
	showBeacon: boolean?,
	variant: number?,
	lowDetail: boolean?,
	iconMode: boolean?,
}

export type BodyStyle = "BarCage" | "Coffer" | "PylonVault" | "SanctumShrine" | "ColossusApex"

export type CrateProfile = {
	title: string,
	crownStyle: string,
	bodyStyle: BodyStyle,
	frameDark: Color3,
	frameMid: Color3,
	frameRim: Color3,
	trimMetal: Color3,
	trimAccent: Color3,
	chamberCol: Color3,
	neonPrimary: Color3,
	neonSecondary: Color3,
	chainCol: Color3,
	chainMat: Enum.Material?,
	isNeonChain: boolean?,
}

local MAT_PLASTIC = Enum.Material.SmoothPlastic
local MAT_NEON = Enum.Material.Neon

-- Canonical Profiles across all 15 rarities
local PROFILES: { [string]: CrateProfile } = {
	Common = {
		title = "Iron Stone Cage",
		crownStyle = "IronBattlement",
		bodyStyle = "BarCage",
		frameDark = Color3.fromRGB(54, 58, 66),
		frameMid = Color3.fromRGB(82, 88, 98),
		frameRim = Color3.fromRGB(118, 126, 138),
		trimMetal = Color3.fromRGB(184, 190, 198),
		trimAccent = Color3.fromRGB(134, 140, 148),
		chamberCol = Color3.fromRGB(24, 26, 30),
		neonPrimary = Color3.fromRGB(214, 224, 236),
		neonSecondary = Color3.fromRGB(255, 255, 255),
		chainCol = Color3.fromRGB(106, 112, 122),
	},
	Uncommon = {
		title = "Forest Emerald Cage",
		crownStyle = "EmeraldSpire",
		bodyStyle = "BarCage",
		frameDark = Color3.fromRGB(36, 48, 28),
		frameMid = Color3.fromRGB(52, 74, 42),
		frameRim = Color3.fromRGB(72, 108, 60),
		trimMetal = Color3.fromRGB(74, 196, 88),
		trimAccent = Color3.fromRGB(48, 138, 56),
		chamberCol = Color3.fromRGB(16, 32, 18),
		neonPrimary = Color3.fromRGB(74, 238, 92),
		neonSecondary = Color3.fromRGB(168, 255, 138),
		chainCol = Color3.fromRGB(44, 72, 42),
	},
	Rare = {
		title = "Glacier Sapphire Cage",
		crownStyle = "GlacierSpires",
		bodyStyle = "BarCage",
		frameDark = Color3.fromRGB(22, 42, 72),
		frameMid = Color3.fromRGB(36, 68, 112),
		frameRim = Color3.fromRGB(58, 102, 162),
		trimMetal = Color3.fromRGB(86, 184, 248),
		trimAccent = Color3.fromRGB(46, 128, 198),
		chamberCol = Color3.fromRGB(14, 28, 52),
		neonPrimary = Color3.fromRGB(72, 218, 255),
		neonSecondary = Color3.fromRGB(204, 248, 255),
		chainCol = Color3.fromRGB(56, 98, 152),
	},
	Epic = {
		title = "Amethyst Crystal Coffer",
		crownStyle = "AmethystCluster",
		bodyStyle = "Coffer",
		frameDark = Color3.fromRGB(48, 30, 62),
		frameMid = Color3.fromRGB(76, 48, 98),
		frameRim = Color3.fromRGB(112, 72, 146),
		trimMetal = Color3.fromRGB(214, 132, 255),
		trimAccent = Color3.fromRGB(154, 82, 206),
		chamberCol = Color3.fromRGB(36, 18, 52),
		neonPrimary = Color3.fromRGB(218, 92, 255),
		neonSecondary = Color3.fromRGB(252, 186, 255),
		chainCol = Color3.fromRGB(84, 54, 108),
	},
	Legendary = {
		title = "Solar Gold Reliquary",
		crownStyle = "SolarCrown",
		bodyStyle = "Coffer",
		frameDark = Color3.fromRGB(64, 46, 20),
		frameMid = Color3.fromRGB(104, 76, 32),
		frameRim = Color3.fromRGB(152, 112, 44),
		trimMetal = Color3.fromRGB(255, 202, 62),
		trimAccent = Color3.fromRGB(198, 136, 32),
		chamberCol = Color3.fromRGB(48, 30, 12),
		neonPrimary = Color3.fromRGB(255, 216, 68),
		neonSecondary = Color3.fromRGB(255, 250, 182),
		chainCol = Color3.fromRGB(186, 128, 38),
	},
	Mythic = {
		title = "Abyssal Flame Vault",
		crownStyle = "AbyssalFlame",
		bodyStyle = "PylonVault",
		frameDark = Color3.fromRGB(36, 18, 26),
		frameMid = Color3.fromRGB(68, 28, 46),
		frameRim = Color3.fromRGB(108, 42, 72),
		trimMetal = Color3.fromRGB(255, 78, 142),
		trimAccent = Color3.fromRGB(192, 38, 94),
		chamberCol = Color3.fromRGB(28, 12, 20),
		neonPrimary = Color3.fromRGB(255, 48, 128),
		neonSecondary = Color3.fromRGB(255, 178, 214),
		chainCol = Color3.fromRGB(255, 78, 142),
		isNeonChain = true,
	},
	Cosmic = {
		title = "Celestial Star Pod",
		crownStyle = "CosmicOrb",
		bodyStyle = "PylonVault",
		frameDark = Color3.fromRGB(22, 18, 44),
		frameMid = Color3.fromRGB(40, 32, 78),
		frameRim = Color3.fromRGB(68, 54, 124),
		trimMetal = Color3.fromRGB(168, 96, 255),
		trimAccent = Color3.fromRGB(64, 218, 255),
		chamberCol = Color3.fromRGB(16, 12, 36),
		neonPrimary = Color3.fromRGB(242, 74, 224),
		neonSecondary = Color3.fromRGB(68, 236, 255),
		chainCol = Color3.fromRGB(78, 226, 255),
		isNeonChain = true,
	},
	Secret = {
		title = "Mystic Prism Vault",
		crownStyle = "MysticPrism",
		bodyStyle = "PylonVault",
		frameDark = Color3.fromRGB(16, 38, 42),
		frameMid = Color3.fromRGB(28, 68, 74),
		frameRim = Color3.fromRGB(44, 108, 118),
		trimMetal = Color3.fromRGB(54, 246, 214),
		trimAccent = Color3.fromRGB(255, 104, 204),
		chamberCol = Color3.fromRGB(12, 28, 32),
		neonPrimary = Color3.fromRGB(36, 248, 214),
		neonSecondary = Color3.fromRGB(255, 134, 224),
		chainCol = Color3.fromRGB(52, 248, 218),
		isNeonChain = true,
	},
	Eternal = {
		title = "Eternal Pyre Shrine",
		crownStyle = "EternalPyre",
		bodyStyle = "SanctumShrine",
		frameDark = Color3.fromRGB(52, 30, 18),
		frameMid = Color3.fromRGB(92, 52, 28),
		frameRim = Color3.fromRGB(144, 82, 42),
		trimMetal = Color3.fromRGB(255, 162, 48),
		trimAccent = Color3.fromRGB(255, 224, 92),
		chamberCol = Color3.fromRGB(38, 18, 10),
		neonPrimary = Color3.fromRGB(255, 134, 34),
		neonSecondary = Color3.fromRGB(255, 236, 128),
		chainCol = Color3.fromRGB(255, 152, 52),
		isNeonChain = true,
	},
	Divine = {
		title = "Seraph Divine Sanctum",
		crownStyle = "DivineWings",
		bodyStyle = "SanctumShrine",
		frameDark = Color3.fromRGB(238, 242, 248),
		frameMid = Color3.fromRGB(214, 220, 232),
		frameRim = Color3.fromRGB(186, 196, 212),
		trimMetal = Color3.fromRGB(252, 204, 52),
		trimAccent = Color3.fromRGB(204, 152, 32),
		chamberCol = Color3.fromRGB(108, 84, 36),
		neonPrimary = Color3.fromRGB(255, 230, 86),
		neonSecondary = Color3.fromRGB(255, 255, 255),
		chainCol = Color3.fromRGB(248, 198, 52),
		isNeonChain = true,
	},
	Infinity = {
		title = "Spacetime Infinity Vault",
		crownStyle = "InfinityShards",
		bodyStyle = "SanctumShrine",
		frameDark = Color3.fromRGB(18, 30, 60),
		frameMid = Color3.fromRGB(32, 54, 104),
		frameRim = Color3.fromRGB(52, 86, 158),
		trimMetal = Color3.fromRGB(68, 212, 255),
		trimAccent = Color3.fromRGB(168, 112, 255),
		chamberCol = Color3.fromRGB(12, 20, 48),
		neonPrimary = Color3.fromRGB(56, 226, 255),
		neonSecondary = Color3.fromRGB(206, 144, 255),
		chainCol = Color3.fromRGB(64, 228, 255),
		isNeonChain = true,
	},
	Astral = {
		title = "Astral Halo Reliquary",
		crownStyle = "AstralHalo",
		bodyStyle = "SanctumShrine",
		frameDark = Color3.fromRGB(16, 24, 42),
		frameMid = Color3.fromRGB(28, 44, 76),
		frameRim = Color3.fromRGB(48, 74, 122),
		trimMetal = Color3.fromRGB(84, 204, 255),
		trimAccent = Color3.fromRGB(154, 148, 255),
		chamberCol = Color3.fromRGB(10, 16, 34),
		neonPrimary = Color3.fromRGB(86, 220, 255),
		neonSecondary = Color3.fromRGB(218, 248, 255),
		chainCol = Color3.fromRGB(86, 220, 255),
		isNeonChain = true,
	},
	Omega = {
		title = "Omega Colossus Fortress",
		crownStyle = "OmegaHorns",
		bodyStyle = "ColossusApex",
		frameDark = Color3.fromRGB(26, 18, 22),
		frameMid = Color3.fromRGB(52, 32, 42),
		frameRim = Color3.fromRGB(86, 48, 62),
		trimMetal = Color3.fromRGB(255, 162, 56),
		trimAccent = Color3.fromRGB(196, 72, 42),
		chamberCol = Color3.fromRGB(36, 14, 22),
		neonPrimary = Color3.fromRGB(255, 58, 92),
		neonSecondary = Color3.fromRGB(255, 188, 72),
		chainCol = Color3.fromRGB(255, 118, 54),
		isNeonChain = true,
	},
	Singularity = {
		title = "Void Singularity Monolith",
		crownStyle = "VoidCrown",
		bodyStyle = "ColossusApex",
		-- Pitch-Black Void Obsidian + Electric Singularity Cyan + Ultraviolet accent (never looks like Epic purple!)
		frameDark = Color3.fromRGB(10, 10, 16),
		frameMid = Color3.fromRGB(22, 24, 38),
		frameRim = Color3.fromRGB(46, 52, 84),
		trimMetal = Color3.fromRGB(24, 218, 255),
		trimAccent = Color3.fromRGB(122, 62, 255),
		chamberCol = Color3.fromRGB(6, 6, 12),
		neonPrimary = Color3.fromRGB(24, 224, 255),
		neonSecondary = Color3.fromRGB(168, 92, 255),
		chainCol = Color3.fromRGB(24, 224, 255),
		isNeonChain = true,
	},
	Primordial = {
		title = "Primordial Cataclysm Reliquary",
		crownStyle = "Spire",
		bodyStyle = "ColossusApex",
		frameDark = Color3.fromRGB(22, 20, 26),
		frameMid = Color3.fromRGB(44, 39, 52),
		frameRim = Color3.fromRGB(64, 56, 74),
		trimMetal = Color3.fromRGB(228, 168, 74),
		trimAccent = Color3.fromRGB(168, 106, 42),
		chamberCol = Color3.fromRGB(158, 14, 42),
		neonPrimary = Color3.fromRGB(255, 34, 78),
		neonSecondary = Color3.fromRGB(255, 134, 168),
		chainCol = Color3.fromRGB(48, 42, 56),
	},
}

-- Biome subtle frame tint adjustments for environmental harmony
local BIOME_FRAME_TINTS: { [string]: { darkMul: Color3, rimMul: Color3 } } = {
	PineWoods = {
		darkMul = Color3.fromRGB(240, 250, 240),
		rimMul = Color3.fromRGB(220, 255, 220),
	},
	MangroveSwamp = {
		darkMul = Color3.fromRGB(230, 240, 230),
		rimMul = Color3.fromRGB(200, 240, 210),
	},
	SavannaCamp = {
		darkMul = Color3.fromRGB(255, 248, 230),
		rimMul = Color3.fromRGB(255, 235, 190),
	},
	AlpinePeaks = {
		darkMul = Color3.fromRGB(235, 245, 255),
		rimMul = Color3.fromRGB(210, 235, 255),
	},
	VolcanicJungle = {
		darkMul = Color3.fromRGB(255, 230, 230),
		rimMul = Color3.fromRGB(255, 210, 210),
	},
}

local function tintColor(c: Color3, mul: Color3): Color3
	return Color3.new(
		math.clamp(c.R * mul.R, 0, 1),
		math.clamp(c.G * mul.G, 0, 1),
		math.clamp(c.B * mul.B, 0, 1)
	)
end

function VoxelCrateBuilder.GetProfile(rarity: string, biomeId: string?): CrateProfile
	local base = PROFILES[rarity] or PROFILES.Common
	local tint = if biomeId then BIOME_FRAME_TINTS[biomeId] else nil
	if not tint then
		return base
	end
	return {
		title = base.title,
		crownStyle = base.crownStyle,
		bodyStyle = base.bodyStyle,
		frameDark = tintColor(base.frameDark, tint.darkMul),
		frameMid = base.frameMid,
		frameRim = tintColor(base.frameRim, tint.rimMul),
		trimMetal = base.trimMetal,
		trimAccent = base.trimAccent,
		chamberCol = base.chamberCol,
		neonPrimary = base.neonPrimary,
		neonSecondary = base.neonSecondary,
		chainCol = base.chainCol,
		chainMat = base.chainMat,
		isNeonChain = base.isNeonChain,
	}
end

function VoxelCrateBuilder.GetTitle(rarity: string): string
	local prof = PROFILES[rarity] or PROFILES.Common
	return prof.title
end

-- Helper: Rotated Diamond Medallion Lock on given face (6 crisp parts instead of 20 micro-steps!)
local function buildFaceDiamond(
	vox: (string, number, number, number, number, number, number, Color3, Enum.Material, CFrame?) -> Part,
	face: string,
	centerU: number,
	centerY: number,
	faceDepth: number,
	normalSign: number,
	prof: CrateProfile,
	voxelStep: number,
	ringSteps: number,
	starRadius: number,
	lowDetail: boolean
)
	local rot45 = if face == "Front" or face == "Back"
		then CFrame.Angles(0, 0, math.rad(45))
		else CFrame.Angles(math.rad(45), 0, 0)

	local function placeOnFace(name: string, u: number, y: number, wU: number, hY: number, thick: number, outOff: number, col: Color3, mat: Enum.Material, rotCF: CFrame?)
		local d = faceDepth + normalSign * (outOff + thick * 0.5)
		if face == "Front" or face == "Back" then
			local lx = if face == "Front" then u else -u
			vox(name, wU, hY, thick, lx, y - hY * 0.5, d, col, mat, rotCF)
		else
			local lz = if face == "Right" then u else -u
			vox(name, thick, hY, wU, d, y - hY * 0.5, lz, col, mat, rotCF)
		end
	end

	local outerDiag = (ringSteps * 2 + 1) * voxelStep
	local outerSide = outerDiag * 0.7071
	local metalSide = math.max(voxelStep * 1.6, ((ringSteps - 1) * 2 + 1) * voxelStep * 0.7071)
	local innerSide = math.max(voxelStep * 1.1, metalSide * 0.62)

	-- Crisp diamond backing, metallic bezel, and dark gem socket
	placeOnFace("LockBackDiamond", centerU, centerY, outerSide, outerSide, 0.08, 0.00, prof.frameDark, MAT_PLASTIC, rot45)
	placeOnFace("LockMetalDiamond", centerU, centerY, metalSide, metalSide, 0.09, 0.055, prof.trimMetal, MAT_PLASTIC, rot45)
	placeOnFace("LockSocket", centerU, centerY, innerSide, innerSide, 0.07, 0.12, prof.frameDark, MAT_PLASTIC, rot45)

	-- 4-Point Neon Star Gem + Secondary Pin Core
	local armLen = starRadius * 2.0
	local armThick = if lowDetail then voxelStep * 1.15 else voxelStep * 0.95
	placeOnFace("LockGemH", centerU, centerY, armLen, armThick, 0.08, 0.17, prof.neonPrimary, MAT_NEON, nil)
	placeOnFace("LockGemV", centerU, centerY, armThick, armLen, 0.08, 0.176, prof.neonPrimary, MAT_NEON, nil)
	placeOnFace("LockGemCore", centerU, centerY, armThick * 1.15, armThick * 1.15, 0.08, 0.21, prof.neonSecondary, MAT_NEON, nil)
end

-- Helper: Crossed X-Brace arms for side/back faces (4 clean diagonal bars instead of 24 stepped micro-blocks!)
local function buildSteppedXBrace(
	vox: (string, number, number, number, number, number, number, Color3, Enum.Material, CFrame?) -> Part,
	face: string,
	faceDepth: number,
	normalSign: number,
	spanU: number,
	centerY: number,
	spanY: number,
	_steps: number,
	prof: CrateProfile
)
	local diagLen = math.sqrt((spanU * 1.92) ^ 2 + (spanY * 1.92) ^ 2)
	local ang = math.atan2(spanY, spanU)
	local backW = 0.28
	local trimW = 0.17

	for idx, sign in ipairs({ 1, -1 }) do
		local rotCF = if face == "Back"
			then CFrame.Angles(0, 0, sign * ang)
			else CFrame.Angles(sign * ang, 0, 0)
		local relief = (idx - 1) * 0.008
		local dBack = faceDepth + normalSign * (0.04 + relief)
		local dTrim = faceDepth + normalSign * (0.10 + relief)
		if face == "Back" then
			vox("XBraceBack", diagLen, backW, 0.08, 0, centerY - backW * 0.5, dBack, prof.frameDark, MAT_PLASTIC, rotCF)
			vox("XBraceTrim", diagLen * 0.96, trimW, 0.08, 0, centerY - trimW * 0.5, dTrim, prof.trimMetal, MAT_PLASTIC, rotCF)
		else
			vox("XBraceBack", 0.08, backW, diagLen, dBack, centerY - backW * 0.5, 0, prof.frameDark, MAT_PLASTIC, rotCF)
			vox("XBraceTrim", 0.08, trimW, diagLen * 0.96, dTrim, centerY - trimW * 0.5, 0, prof.trimMetal, MAT_PLASTIC, rotCF)
		end
	end
end

-- Helper: Diagonal Wrapped Exterior Chains circling the cage
-- Accurately recreates the crossing diagonal chains with lean part count
local function buildWrappedChains(
	vox: (string, number, number, number, number, number, number, Color3, Enum.Material, CFrame?) -> Part,
	prof: CrateProfile,
	lowDetail: boolean
)
	local chainMat = if prof.isNeonChain then MAT_NEON else (prof.chainMat or MAT_PLASTIC)
	local stepsPerFace = if lowDetail then 2 else 3
	local yBottom = 0.85
	local yTop = 3.25
	local yMid = (yBottom + yTop) * 0.5
	local halfY = (yTop - yBottom) * 0.5

	-- 4 faces: Front (-Z), Right (+X), Back (+Z), Left (-X)
	-- Each face has 2 crossing diagonal chain segments passing outside the bars
	local faces = {
		{ name = "Front", signZ = -1, signX = 0, depth = -2.06 },
		{ name = "Right", signZ = 0, signX = 1, depth = 2.06 },
		{ name = "Back", signZ = 1, signX = 0, depth = 2.06 },
		{ name = "Left", signZ = 0, signX = -1, depth = -2.06 },
	}

	for _, f in ipairs(faces) do
		-- Diagonal 1: from (-spanU, yBottom) to (+spanU, yTop)
		-- Diagonal 2: from (+spanU, yBottom) to (-spanU, yTop)
		local spanU = 1.62
		for _, diagDir in ipairs({ 1, -1 }) do
			for i = 1, stepsPerFace do
				local t = (i - 0.5) / stepsPerFace -- 0 .. 1
				local u = (-1 + 2 * t) * spanU * diagDir
				local y = yBottom + t * (yTop - yBottom)

				-- Skip link if it collides directly with the central lock medallion
				if math.abs(u) < 0.42 and math.abs(y - yMid) < 0.42 then
					continue
				end

				local isOdd = (i % 2 == 1)
				local col = prof.chainCol
				if prof.crownStyle == "CosmicOrb" then
					col = if isOdd then prof.neonPrimary else prof.neonSecondary
				end

				local linkW = 0.22
				local linkH = 0.18
				local linkThick = 0.12

				if f.signZ ~= 0 then
					vox("WrappedChainLink", linkW, linkH, linkThick, u, y - linkH * 0.5, f.depth, col, chainMat)
				else
					vox("WrappedChainLink", linkThick, linkH, linkW, f.depth, y - linkH * 0.5, u, col, chainMat)
				end
			end
		end
	end
end

-- Distinct Crown Generators (all 15 rarities have an unmistakable apex silhouette)
local function buildCrownOrnaments(
	vox: (string, number, number, number, number, number, number, Color3, Enum.Material, CFrame?) -> Part,
	prof: CrateProfile,
	lowDetail: boolean
)
	local style = prof.crownStyle

	if style == "Spire" then
		-- 15. Primordial / Cataclysm Dorsal Horn Spire (Peak at ly = 5.14)
		vox("SpireBase", 0.96, 0.28, 1.76, 0, 4.02, 0, prof.frameDark, MAT_PLASTIC)
		vox("SpireRibStep", 0.64, 0.26, 1.24, 0, 4.30, 0, prof.frameMid, MAT_PLASTIC)
		vox("SpireObsPeak", 0.36, 0.24, 0.56, 0, 4.56, 0, prof.frameDark, MAT_PLASTIC)
		vox("SpireCrimsonCore", 0.22, 0.42, 0.38, 0, 4.42, 0, prof.neonPrimary, MAT_NEON)
		vox("SpireTipCrimson", 0.16, 0.20, 0.22, 0, 4.76, 0, prof.neonPrimary, MAT_NEON)
		vox("SpireApex", 0.10, 0.18, 0.14, 0, 4.96, 0, prof.neonSecondary, MAT_NEON)
		vox("SpireFrontFlank", 0.26, 0.30, 0.26, 0, 4.18, -0.66, prof.trimMetal, MAT_PLASTIC)
		vox("SpireBackFlank", 0.24, 0.28, 0.26, 0, 4.18, 0.66, prof.neonPrimary, MAT_NEON)

	elseif style == "VoidCrown" then
		-- 14. Singularity Black-Hole Event Horizon + Slanted Cyan/Violet Accretion Disk
		-- Visually 100% distinct from Epic: floating pitch-black sphere inside a glowing tilted ring!
		vox("VoidPedestal", 0.78, 0.20, 0.78, 0, 4.02, 0, prof.frameDark, MAT_PLASTIC)
		vox("VoidPedestalRing", 0.96, 0.10, 0.96, 0, 4.14, 0, prof.neonPrimary, MAT_NEON)

		local blackHole = vox("SingularityBlackHole", 1.12, 1.12, 1.12, 0, 4.52, 0, prof.chamberCol, MAT_PLASTIC)
		blackHole.Shape = Enum.PartType.Ball
		-- Inner thin violet photon shell glow (horizontal disk: Cylinder X-axis rotated 90 deg Z)
		local photonHalo = vox("SingularityPhotonRim", 0.14, 1.28, 1.28, 0, 4.44, 0, prof.neonSecondary, MAT_NEON, CFrame.Angles(0, 0, math.rad(90)))
		photonHalo.Shape = Enum.PartType.Cylinder

		-- Tilted Accretion Disk Ring surrounding the black hole
		local tiltCF = CFrame.Angles(math.rad(18), 0, math.rad(-14))
		local diskSegs = if lowDetail then 8 else 12
		local diskR = 1.44
		local segW = (2 * math.pi * diskR / diskSegs) * 1.10
		for i = 1, diskSegs do
			local ang = ((i - 0.5) / diskSegs) * math.pi * 2
			local flatOff = Vector3.new(math.cos(ang) * diskR, 0, math.sin(ang) * diskR)
			local tiltedOff = tiltCF:VectorToWorldSpace(flatOff)
			local col = if i % 2 == 1 then prof.neonPrimary else prof.neonSecondary
			local segRot = tiltCF * CFrame.Angles(0, -ang + math.pi * 0.5, 0)
			vox("AccretionSeg_" .. i, segW, 0.12, 0.24, tiltedOff.X, 4.98 + tiltedOff.Y, tiltedOff.Z, col, MAT_NEON, segRot)
		end

	elseif style == "OmegaHorns" then
		-- 13. Omega Twin Curved Colossus Horns + Crimson Omega Core
		vox("OmegaCenterBase", 0.96, 0.26, 0.96, 0, 4.02, 0, prof.frameDark, MAT_PLASTIC)
		vox("OmegaCrimsonCore", 0.52, 0.56, 0.52, 0, 4.28, 0, prof.neonPrimary, MAT_NEON)
		vox("OmegaGoldCrown", 0.28, 0.34, 0.28, 0, 4.78, 0, prof.neonSecondary, MAT_NEON)
		for _, sx in ipairs({ -1, 1 }) do
			vox("OmegaHornRoot", 0.44, 0.42, 0.44, sx * 0.88, 4.08, 0, prof.frameMid, MAT_PLASTIC, CFrame.Angles(0, 0, math.rad(-sx * 24)))
			vox("OmegaHornMid", 0.36, 0.56, 0.36, sx * 1.24, 4.42, 0, prof.trimAccent, MAT_PLASTIC, CFrame.Angles(0, 0, math.rad(-sx * 12)))
			vox("OmegaHornTip", 0.24, 0.58, 0.24, sx * 1.12, 4.92, 0, prof.trimMetal, MAT_PLASTIC, CFrame.Angles(0, 0, math.rad(sx * 22)))
			vox("OmegaHornGlow", 0.14, 0.32, 0.14, sx * 0.94, 5.40, 0, prof.neonSecondary, MAT_NEON, CFrame.Angles(0, 0, math.rad(sx * 28)))
		end

	elseif style == "AstralHalo" then
		-- 12. Astral Floating Celestial Halo Ring + 4 Crescent Prongs
		vox("HaloMountShaft", 0.20, 0.36, 0.20, 0, 4.02, 0, prof.frameDark, MAT_PLASTIC)
		vox("HaloZenithGem", 0.26, 0.34, 0.26, 0, 4.34, 0, prof.neonSecondary, MAT_NEON)
		vox("HaloZenithPeak", 0.12, 0.22, 0.12, 0, 4.64, 0, prof.neonSecondary, MAT_NEON)
		local ringSegments = if lowDetail then 6 else 10
		for i = 1, ringSegments do
			local ang = ((i - 0.5) / ringSegments) * math.pi * 2
			local rx = math.cos(ang) * 1.18
			local rz = math.sin(ang) * 1.18
			local segW = (2 * math.pi * 1.18 / ringSegments) * 1.08
			local rotCF = CFrame.Angles(0, -ang + math.pi * 0.5, 0)
			vox("HaloRingSeg", segW, 0.16, 0.20, rx, 4.46, rz, prof.neonPrimary, MAT_NEON, rotCF)
		end
		for _, cx in ipairs({ -1, 1 }) do
			for _, cz in ipairs({ -1, 1 }) do
				vox("HaloProngBase", 0.24, 0.34, 0.24, cx * 1.24, 4.00, cz * 1.24, prof.frameMid, MAT_PLASTIC)
				vox("HaloProngTip", 0.14, 0.26, 0.14, cx * 1.18, 4.32, cz * 1.18, prof.trimMetal, MAT_PLASTIC)
			end
		end

	elseif style == "InfinityShards" then
		-- 11. Infinity Tilted Tesseract Cube + Dual Interlocking Spacetime Rings
		vox("InfBase", 0.72, 0.22, 0.72, 0, 4.02, 0, prof.frameDark, MAT_PLASTIC)
		local cubeRot = CFrame.Angles(math.rad(35), math.rad(45), math.rad(15))
		vox("InfTesseractOuter", 0.62, 0.62, 0.62, 0, 4.42, 0, prof.neonPrimary, MAT_NEON, cubeRot)
		vox("InfTesseractInner", 0.42, 0.42, 0.42, 0, 4.52, 0, prof.neonSecondary, MAT_NEON, cubeRot * CFrame.Angles(math.rad(45), 0, 0))
		local infSegs = if lowDetail then 6 else 8
		local ringR = 1.16
		local segW = (2 * math.pi * ringR / infSegs) * 1.12
		for rIdx, tiltAngle in ipairs({ 32, -32 }) do
			local tiltCF = CFrame.Angles(math.rad(tiltAngle), math.rad(if rIdx == 1 then 18 else -18), 0)
			local col = if rIdx == 1 then prof.neonPrimary else prof.neonSecondary
			for i = 1, infSegs do
				local ang = ((i - 0.5) / infSegs) * math.pi * 2
				local off = tiltCF:VectorToWorldSpace(Vector3.new(math.cos(ang) * ringR, 0, math.sin(ang) * ringR))
				vox("InfRingSeg", segW, 0.10, 0.12, off.X, 4.66 + off.Y, off.Z, col, MAT_NEON, tiltCF * CFrame.Angles(0, -ang + math.pi * 0.5, 0))
			end
		end

	elseif style == "DivineWings" then
		-- 10. Divine Angelic Wings & Holy Sun Halo
		vox("DivineHaloBase", 0.54, 0.32, 0.54, 0, 4.02, 0, prof.trimMetal, MAT_PLASTIC)
		vox("DivineHaloRing", 0.76, 0.18, 0.76, 0, 4.30, 0, prof.neonPrimary, MAT_NEON)
		vox("DivineHaloCore", 0.30, 0.48, 0.30, 0, 4.22, 0, prof.neonSecondary, MAT_NEON)
		vox("DivineHaloPeak", 0.14, 0.28, 0.14, 0, 4.66, 0, prof.neonSecondary, MAT_NEON)
		for _, side in ipairs({ -1, 1 }) do
			vox("WingBaseJoint", 0.40, 0.28, 0.42, side * 0.74, 4.04, 0, prof.trimMetal, MAT_PLASTIC)
			vox("WingFeather1", 0.52, 0.24, 0.28, side * 1.18, 4.18, 0, prof.frameDark, MAT_PLASTIC)
			vox("WingFeather2", 0.56, 0.26, 0.26, side * 1.58, 4.42, 0, prof.frameDark, MAT_PLASTIC)
			vox("WingFeather3", 0.44, 0.28, 0.22, side * 1.90, 4.68, 0, prof.frameMid, MAT_PLASTIC)
			vox("WingGoldTip", 0.24, 0.20, 0.18, side * 2.04, 4.92, 0, prof.trimMetal, MAT_PLASTIC)
		end

	elseif style == "EternalPyre" then
		-- 9. Eternal Golden Brazier & Roaring Pyre Crown
		vox("PyreStem", 0.64, 0.26, 0.64, 0, 4.02, 0, prof.frameDark, MAT_PLASTIC)
		vox("PyreBowl", 1.38, 0.26, 1.38, 0, 4.26, 0, prof.trimMetal, MAT_PLASTIC)
		vox("PyreFireBase", 1.06, 0.24, 1.06, 0, 4.46, 0, prof.neonPrimary, MAT_NEON)
		vox("PyreFireMid", 0.64, 0.44, 0.64, 0, 4.64, 0, prof.neonPrimary, MAT_NEON)
		vox("PyreFirePeak", 0.28, 0.42, 0.28, 0, 5.02, 0, prof.neonSecondary, MAT_NEON)
		for _, sx in ipairs({ -1, 1 }) do
			vox("PyreHorn", 0.24, 0.56, 0.24, sx * 0.88, 4.30, 0, prof.trimAccent, MAT_PLASTIC, CFrame.Angles(0, 0, math.rad(-sx * 18)))
		end

	elseif style == "MysticPrism" then
		-- 8. Secret Interlocking Rotated Prisms
		vox("PrismBed", 0.86, 0.22, 0.86, 0, 4.02, 0, prof.frameDark, MAT_PLASTIC)
		vox("PrismDiamondMain", 0.68, 0.68, 0.68, 0, 4.34, 0, prof.neonPrimary, MAT_NEON, CFrame.Angles(math.rad(45), math.rad(45), 0))
		vox("PrismDiamondSub", 0.46, 0.46, 0.46, 0, 4.78, 0, prof.neonSecondary, MAT_NEON, CFrame.Angles(math.rad(45), 0, math.rad(45)))
		for _, ang in ipairs({ 0, 90, 180, 270 }) do
			local rad = math.rad(ang)
			vox("PrismFlankShard", 0.20, 0.52, 0.20, math.cos(rad) * 0.86, 4.18, math.sin(rad) * 0.86, prof.trimMetal, MAT_PLASTIC, CFrame.Angles(0, rad, math.rad(20)))
		end

	elseif style == "CosmicOrb" then
		-- 7. Cosmic Floating Celestial Orb + Orbiting Satellite Spheres
		vox("CosmicOrbPedestal", 0.52, 0.24, 0.52, 0, 4.02, 0, prof.frameMid, MAT_PLASTIC)
		vox("CosmicPedestalGem", 0.30, 0.18, 0.30, 0, 4.22, 0, prof.neonPrimary, MAT_NEON)
		local centerOrb = vox("CosmicCentralOrb", 0.94, 0.94, 0.94, 0, 4.32, 0, prof.neonSecondary, MAT_NEON)
		centerOrb.Shape = Enum.PartType.Ball
		local satellites = {
			{ x = 1.05, z = 0.00, col = prof.neonPrimary, s = 0.30 },
			{ x = -1.05, z = 0.00, col = prof.neonPrimary, s = 0.30 },
			{ x = 0.00, z = 0.95, col = prof.neonSecondary, s = 0.26 },
			{ x = 0.00, z = -0.95, col = prof.neonSecondary, s = 0.26 },
		}
		for i, sat in ipairs(satellites) do
			local p = vox("CosmicSatellite_" .. i, sat.s, sat.s, sat.s, sat.x, 4.54, sat.z, sat.col, MAT_NEON)
			p.Shape = Enum.PartType.Ball
		end

	elseif style == "AbyssalFlame" then
		-- 6. Mythic Jagged Triple Flame Crest
		vox("FlameCrestBase", 0.96, 0.24, 0.72, 0, 4.02, 0, prof.frameDark, MAT_PLASTIC)
		vox("FlameCenter1", 0.42, 0.58, 0.34, 0, 4.24, 0, prof.neonPrimary, MAT_NEON)
		vox("FlameCenter2", 0.24, 0.42, 0.22, 0, 4.78, 0, prof.neonSecondary, MAT_NEON)
		for _, sx in ipairs({ -1, 1 }) do
			vox("FlameSideTongue", 0.26, 0.52, 0.26, sx * 0.58, 4.18, 0, prof.neonPrimary, MAT_NEON, CFrame.Angles(0, 0, math.rad(-sx * 20)))
			vox("FlameSideTip", 0.14, 0.28, 0.14, sx * 0.78, 4.62, 0, prof.neonSecondary, MAT_NEON, CFrame.Angles(0, 0, math.rad(-sx * 24)))
		end

	elseif style == "SolarCrown" then
		-- 5. Legendary Multi-Pointed Radiant Sun-Ray Crown
		vox("SolarBaseHub", 0.88, 0.26, 0.88, 0, 4.02, 0, prof.trimAccent, MAT_PLASTIC)
		vox("SolarCenterRay", 0.38, 0.68, 0.38, 0, 4.24, 0, prof.trimMetal, MAT_PLASTIC)
		vox("SolarCenterGem", 0.24, 0.52, 0.24, 0, 4.40, 0, prof.neonPrimary, MAT_NEON)
		vox("SolarApexTip", 0.14, 0.26, 0.14, 0, 4.88, 0, prof.neonSecondary, MAT_NEON)
		for _, dir in ipairs({ { x = 0.72, z = 0 }, { x = -0.72, z = 0 }, { x = 0, z = 0.72 }, { x = 0, z = -0.72 } }) do
			vox("SolarRayMid", 0.28, 0.48, 0.28, dir.x, 4.16, dir.z, prof.trimMetal, MAT_PLASTIC)
			vox("SolarRayGem", 0.16, 0.32, 0.16, dir.x, 4.36, dir.z, prof.neonPrimary, MAT_NEON)
			vox("SolarRayTip", 0.10, 0.18, 0.10, dir.x, 4.64, dir.z, prof.trimAccent, MAT_PLASTIC)
		end

	elseif style == "AmethystCluster" then
		-- 4. Epic Faceted Amethyst Crystal Geode Cluster (Tilted chunky purple crystal shards)
		vox("AmethystBaseBed", 1.04, 0.26, 1.04, 0, 4.02, 0, prof.frameDark, MAT_PLASTIC)
		vox("AmethystCenterShard", 0.42, 0.62, 0.42, 0, 4.24, 0, prof.neonPrimary, MAT_NEON, CFrame.Angles(math.rad(6), math.rad(15), 0))
		vox("AmethystCenterTip", 0.22, 0.26, 0.22, 0, 4.82, 0, prof.neonSecondary, MAT_NEON)
		local shards = {
			{ x = 0.56, z = 0.34, h = 0.52, col = prof.trimMetal, rx = 18, rz = -22 },
			{ x = -0.56, z = -0.34, h = 0.56, col = prof.neonPrimary, rx = -16, rz = 20 },
			{ x = -0.42, z = 0.52, h = 0.46, col = prof.trimAccent, rx = 20, rz = 16 },
			{ x = 0.42, z = -0.52, h = 0.48, col = prof.neonPrimary, rx = -20, rz = -16 },
		}
		for i, sh in ipairs(shards) do
			local rot = CFrame.Angles(math.rad(sh.rx), 0, math.rad(sh.rz))
			vox("AmethystShard_" .. i, 0.28, sh.h, 0.28, sh.x, 4.14, sh.z, sh.col, MAT_PLASTIC, rot)
			vox("AmethystShardTip_" .. i, 0.16, 0.20, 0.16, sh.x * 1.12, 4.14 + sh.h, sh.z * 1.12, prof.neonSecondary, MAT_NEON, rot)
		end

	elseif style == "GlacierSpires" then
		-- 3. Rare Glacier / Sapphire Pointed Ice Spires
		vox("GlacierBaseBlock", 0.88, 0.24, 0.88, 0, 4.02, 0, prof.frameDark, MAT_PLASTIC)
		vox("GlacierCenterSpire", 0.36, 0.62, 0.36, 0, 4.24, 0, prof.neonPrimary, MAT_NEON)
		vox("GlacierApexIce", 0.16, 0.24, 0.16, 0, 4.82, 0, prof.neonSecondary, MAT_NEON)
		for _, cx in ipairs({ -1, 1 }) do
			vox("GlacierFlankSpire", 0.26, 0.48, 0.26, cx * 0.74, 4.14, 0, prof.trimMetal, MAT_PLASTIC)
			vox("GlacierFlankTip", 0.14, 0.20, 0.14, cx * 0.74, 4.58, 0, prof.neonPrimary, MAT_NEON)
		end

	elseif style == "EmeraldSpire" then
		-- 2. Uncommon Forest / Emerald Bramble Leaf Spires
		vox("EmeraldBase", 0.86, 0.24, 0.86, 0, 4.02, 0, prof.frameDark, MAT_PLASTIC)
		vox("EmeraldCenterLeaf", 0.32, 0.52, 0.32, 0, 4.22, 0, prof.trimMetal, MAT_PLASTIC)
		vox("EmeraldCenterGem", 0.18, 0.34, 0.18, 0, 4.38, 0, prof.neonPrimary, MAT_NEON)
		vox("EmeraldCenterTip", 0.12, 0.22, 0.12, 0, 4.70, 0, prof.neonSecondary, MAT_NEON)
		for _, cz in ipairs({ -1, 1 }) do
			vox("EmeraldSideLeaf", 0.22, 0.40, 0.22, 0, 4.14, cz * 0.68, prof.trimAccent, MAT_PLASTIC)
			vox("EmeraldSideTip", 0.12, 0.18, 0.12, 0, 4.50, cz * 0.68, prof.neonPrimary, MAT_NEON)
		end

	else
		-- 1. Common IronBattlement
		vox("IronRoofSlab", 1.10, 0.24, 1.10, 0, 4.02, 0, prof.frameMid, MAT_PLASTIC)
		vox("IronCenterPost", 0.44, 0.34, 0.44, 0, 4.24, 0, prof.frameDark, MAT_PLASTIC)
		vox("IronPyramidCap", 0.24, 0.22, 0.24, 0, 4.54, 0, prof.trimMetal, MAT_PLASTIC)
		for _, cx in ipairs({ -1, 1 }) do
			vox("CrenelBlockX", 0.28, 0.30, 0.54, cx * 0.82, 4.14, 0, prof.frameDark, MAT_PLASTIC)
		end
		for _, cz in ipairs({ -1, 1 }) do
			vox("CrenelBlockZ", 0.54, 0.30, 0.28, 0, 4.14, cz * 0.82, prof.frameDark, MAT_PLASTIC)
		end
	end
end

-- Distinct Side & Structural Body Silhouettes per Rarity / BodyStyle
local function buildBodyExtensions(
	vox: (string, number, number, number, number, number, number, Color3, Enum.Material, CFrame?) -> Part,
	prof: CrateProfile,
	lowDetail: boolean,
	iconMode: boolean
)
	local style = prof.crownStyle

	if prof.bodyStyle == "BarCage" then
		-- Starter / Lower-Tier Barred Animal Cage look (visible iron/wood/ice vertical prison bars on all 4 faces!)
		for _, sx in ipairs({ -0.66, 0.66 }) do
			vox("FrontJailBar", 0.14, 2.74, 0.14, sx, 0.68, -1.94, prof.trimMetal, MAT_PLASTIC)
			if not iconMode then
				vox("BackJailBar", 0.14, 2.74, 0.14, sx, 0.68, 1.94, prof.trimMetal, MAT_PLASTIC)
			end
		end
		for _, sz in ipairs({ -0.60, 0.60 }) do
			vox("SideJailBarL", 0.14, 2.74, 0.14, -2.02, 0.68, sz, prof.trimMetal, MAT_PLASTIC)
			vox("SideJailBarR", 0.14, 2.74, 0.14, 2.02, 0.68, sz, prof.trimMetal, MAT_PLASTIC)
		end
		if style == "GlacierSpires" then
			-- Rare: icy crystal fin ribs on left/right
			for _, sx in ipairs({ -1, 1 }) do
				vox("GlacierSideFin", 0.24, 1.68, 0.34, sx * 2.24, 1.15, 0, prof.neonPrimary, MAT_NEON)
			end
		elseif style == "EmeraldSpire" then
			-- Uncommon: forest leaf side brackets
			for _, sx in ipairs({ -1, 1 }) do
				vox("ForestSideLeaf", 0.22, 0.42, 0.62, sx * 2.20, 2.86, 0, prof.trimMetal, MAT_PLASTIC)
			end
		end

	elseif style == "AmethystCluster" then
		-- Epic: Side & Shoulder Amethyst Crystal Shards jutting outward
		for _, sx in ipairs({ -1, 1 }) do
			vox("EpicSideCrystalBase", 0.36, 0.46, 0.56, sx * 2.24, 1.78, 0, prof.frameMid, MAT_PLASTIC)
			vox("EpicSideCrystalUp", 0.28, 0.92, 0.32, sx * 2.38, 2.12, 0, prof.neonPrimary, MAT_NEON, CFrame.Angles(0, 0, math.rad(-sx * 24)))
			vox("EpicSideCrystalTip", 0.16, 0.36, 0.18, sx * 2.58, 2.94, 0, prof.neonSecondary, MAT_NEON, CFrame.Angles(0, 0, math.rad(-sx * 26)))
		end

	elseif style == "SolarCrown" then
		-- Legendary: Wide Golden Sun-Fin Wing Buttresses
		for _, sx in ipairs({ -1, 1 }) do
			vox("SolarSideWingLow", 0.44, 0.32, 0.56, sx * 2.32, 1.44, 0, prof.trimAccent, MAT_PLASTIC)
			vox("SolarSideWingMid", 0.56, 0.36, 0.48, sx * 2.46, 2.24, 0, prof.trimMetal, MAT_PLASTIC)
			vox("SolarSideWingTip", 0.32, 0.88, 0.28, sx * 2.66, 2.66, 0, prof.neonPrimary, MAT_NEON)
		end

	elseif style == "AbyssalFlame" then
		-- Mythic: Sweeping Flame Blade Fins on Left/Right
		for _, sx in ipairs({ -1, 1 }) do
			vox("FlameBladeLower", 0.38, 0.88, 0.46, sx * 2.30, 1.24, 0, prof.frameMid, MAT_PLASTIC)
			vox("FlameBladeCore", 0.24, 1.48, 0.28, sx * 2.44, 1.98, 0, prof.neonPrimary, MAT_NEON, CFrame.Angles(0, 0, math.rad(-sx * 14)))
			vox("FlameBladeTip", 0.14, 0.54, 0.18, sx * 2.62, 3.36, 0, prof.neonSecondary, MAT_NEON, CFrame.Angles(0, 0, math.rad(-sx * 18)))
		end

	elseif style == "CosmicOrb" then
		-- Cosmic: Equatorial Neon Ring orbiting the cage waist
		local segs = if lowDetail or iconMode then 8 else 12
		local ringR = 2.62
		local segW = (2 * math.pi * ringR / segs) * 1.08
		local tilt = CFrame.Angles(math.rad(12), 0, math.rad(10))
		for i = 1, segs do
			local ang = ((i - 0.5) / segs) * math.pi * 2
			local off = tilt:VectorToWorldSpace(Vector3.new(math.cos(ang) * ringR, 0, math.sin(ang) * ringR))
			local col = if i % 2 == 1 then prof.neonPrimary else prof.neonSecondary
			vox("CosmicWaistSeg", segW, 0.14, 0.18, off.X, 2.15 + off.Y, off.Z, col, MAT_NEON, tilt * CFrame.Angles(0, -ang + math.pi * 0.5, 0))
		end

	elseif style == "MysticPrism" then
		-- Secret: Tilted Floating Diamond Prism Shields on Left/Right
		for _, sx in ipairs({ -1, 1 }) do
			vox("PrismWingDiamond", 0.20, 1.26, 1.26, sx * 2.48, 1.42, 0, prof.neonPrimary, MAT_NEON, CFrame.Angles(math.rad(45), 0, 0))
			vox("PrismWingCore", 0.28, 0.68, 0.68, sx * 2.52, 1.72, 0, prof.neonSecondary, MAT_NEON, CFrame.Angles(math.rad(45), 0, 0))
		end

	elseif style == "DivineWings" then
		-- Divine: Grand Sweeping Side Seraph Wings extending outward from mid-body
		for _, sx in ipairs({ -1, 1 }) do
			vox("SideWingJoint", 0.42, 0.42, 0.42, sx * 2.26, 2.10, 0, prof.trimMetal, MAT_PLASTIC)
			vox("SideWingFeatherA", 0.64, 0.28, 0.34, sx * 2.68, 2.38, 0, prof.frameDark, MAT_PLASTIC, CFrame.Angles(0, 0, math.rad(-sx * 16)))
			vox("SideWingFeatherB", 0.72, 0.28, 0.28, sx * 3.04, 2.78, 0, prof.frameDark, MAT_PLASTIC, CFrame.Angles(0, 0, math.rad(-sx * 24)))
			vox("SideWingGoldEdge", 0.34, 0.24, 0.22, sx * 3.36, 3.16, 0, prof.neonPrimary, MAT_NEON, CFrame.Angles(0, 0, math.rad(-sx * 26)))
		end

	elseif style == "VoidCrown" then
		-- Singularity: 4 Detached Outer Pitch-Black Void Monolith Obelisks + Cyan Halo Bands (ZERO overlap with Epic!)
		for _, cx in ipairs({ -1, 1 }) do
			for _, cz in ipairs({ -1, 1 }) do
				local mx, mz = cx * 2.42, cz * 2.34
				vox("VoidObeliskBase", 0.44, 0.34, 0.44, mx, 0.00, mz, prof.frameDark, MAT_PLASTIC)
				vox("VoidObeliskShaft", 0.32, 2.65, 0.32, mx, 0.58, mz, prof.chamberCol, MAT_PLASTIC)
				vox("VoidObeliskBand", 0.40, 0.16, 0.40, mx, 1.85, mz, prof.neonPrimary, MAT_NEON)
				vox("VoidObeliskCrown", 0.20, 0.48, 0.20, mx, 3.32, mz, prof.neonSecondary, MAT_NEON)
			end
		end

	elseif prof.bodyStyle == "SanctumShrine" or prof.bodyStyle == "ColossusApex" then
		-- Eternal, Infinity, Astral, Omega, Primordial: Wide Stepped Fortress Buttress Pylons on Left/Right
		for _, sx in ipairs({ -1, 1 }) do
			vox("ButtressFoot", 0.48, 0.56, 1.24, sx * 2.28, 0.00, 0, prof.frameDark, MAT_PLASTIC)
			vox("ButtressMid", 0.38, 1.92, 0.86, sx * 2.22, 0.56, 0, prof.frameMid, MAT_PLASTIC)
			vox("ButtressNeon", 0.16, 1.62, 0.22, sx * 2.44, 0.72, 0, prof.neonPrimary, MAT_NEON)
			vox("ButtressCap", 0.44, 0.30, 0.94, sx * 2.24, 2.48, 0, prof.trimMetal, MAT_PLASTIC)
		end
	end
end

-- Main Build Entry Point
function VoxelCrateBuilder.Build(
	rarity: string,
	biomeId: string?,
	sizeScale: number?,
	opts: BuildOpts?
): Model
	local prof = VoxelCrateBuilder.GetProfile(rarity, biomeId)
	local s = sizeScale or GameConfig.ComputeCrateScale(rarity :: any)
	local isBuried = if opts and opts.isBuried ~= nil then opts.isBuried else true
	local canCollide = if opts and opts.canCollide ~= nil then opts.canCollide else false
	local showBeacon = if opts and opts.showBeacon ~= nil then opts.showBeacon else isBuried
	local styleIdx = math.max(1, math.floor((opts and opts.variant) or 1))
	local iconMode = (opts and opts.iconMode == true)
	local lowDetail = iconMode or (opts and opts.lowDetail == true) or (s < 0.52)

	local bId = biomeId or "PineWoods"
	local crateModel = Instance.new("Model")
	crateModel.Name = string.format("Crate_%s_%s", bId, rarity)
	crateModel:SetAttribute("BiomeId", bId)
	crateModel:SetAttribute("Rarity", rarity)
	crateModel:SetAttribute("SizeScale", s)
	crateModel:SetAttribute("CrateVariant", styleIdx)
	crateModel:SetAttribute("CrateTitle", prof.title)
	crateModel:SetAttribute("IsVoxelCrate", true)

	local baseYUnit = 2.05
	local baseY = baseYUnit * s
	local tilt = if isBuried then CFrame.Angles(math.rad(10), math.rad(12), math.rad(-7)) else CFrame.new()

	local root = Instance.new("Part")
	root.Name = "CrateRoot"
	root.Size = Vector3.new(4.32 * s, 4.10 * s, 4.16 * s)
	root.CFrame = CFrame.new(0, baseY, 0) * tilt
	root.Color = prof.frameDark
	root.Material = MAT_PLASTIC
	root.Transparency = 1
	root.TopSurface = Enum.SurfaceType.Smooth
	root.BottomSurface = Enum.SurfaceType.Smooth
	root.Anchored = true
	root.CanCollide = canCollide
	root.CanQuery = true
	root.CanTouch = false
	root.CastShadow = false
	root.PivotOffset = CFrame.new(0, -baseY, 0)
	root.Parent = crateModel

	crateModel.PrimaryPart = root
	crateModel.WorldPivot = CFrame.new(0, 0, 0)

	local rootCF = root.CFrame

	local function vox(
		name: string,
		sx: number,
		sy: number,
		sz: number,
		lx: number,
		lyBottom: number,
		lz: number,
		color: Color3,
		mat: Enum.Material,
		rotCF: CFrame?
	): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Size = Vector3.new(sx * s, sy * s, sz * s)
		local offsetCF = CFrame.new(lx * s, (lyBottom + sy * 0.5 - baseYUnit) * s, lz * s)
		p.CFrame = rootCF * offsetCF * (rotCF or CFrame.new())
		p.Color = color
		p.Material = mat
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = (sx * sy * sz >= 0.35) and (mat ~= MAT_NEON)
		p.Parent = crateModel
		return p
	end

	-- 1. Stepped Plinth Base & Corner Feet (Y = 0.00 .. 0.68)
	vox("PlinthBottom", 4.32, 0.26, 4.16, 0, 0.00, 0, prof.frameDark, MAT_PLASTIC)
	vox("PlinthStep", 4.08, 0.30, 3.92, 0, 0.26, 0, prof.frameMid, MAT_PLASTIC)

	for _, cx in ipairs({ -1, 1 }) do
		for _, cz in ipairs({ -1, 1 }) do
			vox("CornerFoot", 0.98, 0.44, 0.94, cx * 1.82, 0.00, cz * 1.74, prof.frameDark, MAT_PLASTIC)
			vox("CornerFootRim", 0.88, 0.20, 0.84, cx * 1.82, 0.44, cz * 1.74, prof.frameRim, MAT_PLASTIC)
			if not iconMode and not lowDetail then
				vox("FootClawToe", 0.36, 0.24, 0.36, cx * 2.16, 0.00, cz * 2.08, prof.trimMetal, MAT_PLASTIC)
			end
		end
	end

	-- Front sill & lower horizontal accent slit
	vox("FrontSillBar", 2.48, 0.22, 0.18, 0, 0.24, -2.04, prof.trimAccent, MAT_PLASTIC)
	if not iconMode then
		vox("FrontSillNotch", 0.36, 0.14, 0.12, 0, 0.34, -2.09, prof.neonPrimary, MAT_NEON)
		if not lowDetail then
			for _, sx in ipairs({ -1, 1 }) do
				vox("FrontFangBase", 0.24, 0.56, 0.18, sx * 0.32, 0.24, -2.07, prof.trimMetal, MAT_PLASTIC)
			end
		end

		-- Back & Side lower sill horizontal energy slits
		vox("BackSillSlit", 2.16, 0.10, 0.10, 0, 0.42, 2.04, prof.neonPrimary, MAT_NEON)
		for _, sx in ipairs({ -1, 1 }) do
			vox("SideSillSlit", 0.10, 0.10, 2.00, sx * 2.12, 0.42, 0, prof.neonPrimary, MAT_NEON)
		end
	end

	-- 2. Inner Chamber & 4-Face Glowing Panes (consolidated: 4-8 parts instead of 16)
	vox("InnerChamberCore", 3.68, 2.94, 3.52, 0, 0.60, 0, prof.chamberCol, MAT_PLASTIC)

	vox("GlowPaneFront", 2.40, 2.68, 0.09, 0, 0.72, -1.80, prof.neonPrimary, MAT_NEON)
	vox("GlowPaneRight", 0.09, 2.68, 2.20, 1.88, 0.72, 0, prof.neonPrimary, MAT_NEON)
	vox("GlowPaneLeft", 0.09, 2.68, 2.20, -1.88, 0.72, 0, prof.neonPrimary, MAT_NEON)
	vox("GlowPaneBack", 2.40, 2.68, 0.09, 0, 0.72, 1.80, prof.neonPrimary, MAT_NEON)
	if not iconMode and not lowDetail then
		vox("CoreFront", 0.72, 2.42, 0.06, 0, 0.84, -1.835, prof.neonSecondary, MAT_NEON)
		vox("CoreBack", 0.72, 2.42, 0.06, 0, 0.84, 1.835, prof.neonSecondary, MAT_NEON)
		vox("CoreRight", 0.06, 2.42, 0.64, 1.915, 0.84, 0, prof.neonSecondary, MAT_NEON)
		vox("CoreLeft", 0.06, 2.42, 0.64, -1.915, 0.84, 0, prof.neonSecondary, MAT_NEON)
	end

	-- 3. Four Stepped Corner Pillars + Recessed Vertical Rune Slits & Metallic Collars
	for _, cx in ipairs({ -1, 1 }) do
		for _, cz in ipairs({ -1, 1 }) do
			local px, pz = cx * 1.72, cz * 1.64
			vox("CornerPillar", 0.72, 3.24, 0.70, px, 0.56, pz, prof.frameDark, MAT_PLASTIC)
			vox("PillarRuneZV", 0.16, 2.78, 0.06, px, 0.64, cz * 2.01, prof.neonPrimary, MAT_NEON)
			vox("PillarRuneXV", 0.06, 2.78, 0.16, cx * 2.10, 0.64, pz, prof.neonPrimary, MAT_NEON)
			vox("PillarGoldCollar", 0.88, 0.28, 0.86, cx * 1.76, 3.44, cz * 1.68, prof.trimMetal, MAT_PLASTIC)

			if not iconMode and not lowDetail then
				vox("PillarRuneBandTop", 0.76, 0.14, 0.74, px, 3.16, pz, prof.neonPrimary, MAT_NEON)
				vox("PillarRuneBandBot", 0.76, 0.14, 0.74, px, 0.72, pz, prof.neonPrimary, MAT_NEON)
			end
		end
	end

	-- 4. Diagonal Wrapped Exterior Chains (skip on BarCage & Singularity so cage bars / obelisk ring read clearly)
	if not iconMode and prof.bodyStyle ~= "BarCage" and prof.crownStyle ~= "VoidCrown" then
		buildWrappedChains(vox, prof, lowDetail)
	end

	-- 5. Front View (-Z): Bars, Stepped Diamond Medallion Lock & Lid Clasp
	vox("FrontHBar", 2.60, 0.26, 0.16, 0, 1.74, -1.91, prof.frameDark, MAT_PLASTIC)
	vox("FrontVCenterBar", 0.26, 2.86, 0.16, 0, 0.66, -1.91, prof.frameDark, MAT_PLASTIC)
	if not iconMode then
		for _, sx in ipairs({ -1, 1 }) do
			vox("FrontInnerMul", 0.18, 2.74, 0.12, sx * 0.88, 0.68, -1.90, prof.frameMid, MAT_PLASTIC)
		end
	end
	vox("FrontTopLintel", 2.60, 0.36, 0.22, 0, 3.50, -1.94, prof.frameDark, MAT_PLASTIC)
	vox("FrontBotLintel", 2.60, 0.24, 0.20, 0, 0.48, -1.94, prof.frameDark, MAT_PLASTIC)

	buildFaceDiamond(
		vox,
		"Front",
		0,
		1.86,
		-1.94,
		-1,
		prof,
		if iconMode then 0.26 elseif lowDetail then 0.20 else 0.155,
		if iconMode then 2 elseif lowDetail then 3 else 4,
		if lowDetail then 0.35 else 0.40,
		lowDetail
	)

	-- Front Upper Lid Clasp above Lock
	vox("ClaspCenterObs", 0.46, 0.78, 0.20, 0, 3.12, -2.04, prof.frameDark, MAT_PLASTIC)
	vox("ClaspCenterGem", 0.16, 0.38, 0.10, 0, 3.30, -2.11, prof.neonPrimary, MAT_NEON)
	vox("ClaspCrownPeak", 0.22, 0.46, 0.16, 0, 3.90, -2.04, prof.trimMetal, MAT_PLASTIC)
	if not iconMode and not lowDetail then
		vox("ClaspCenterFang", 0.24, 0.52, 0.18, 0, 2.68, -2.07, prof.trimMetal, MAT_PLASTIC)
		for _, sx in ipairs({ -1, 1 }) do
			vox("ClaspWingOuter", 0.68, 0.26, 0.18, sx * 0.72, 3.58, -2.04, prof.trimMetal, MAT_PLASTIC)
			vox("ClaspWingLow", 0.42, 0.24, 0.18, sx * 0.32, 3.26, -2.06, prof.trimAccent, MAT_PLASTIC)
		end
	end

	-- 6. Back & Sides: Bars, Stepped X-Braces & Diamond Locks
	local xSteps = if lowDetail then 2 else 3
	local sideDiamondStep = if lowDetail then 0.18 else 0.14
	local sideDiamondRings = 3

	if iconMode then
		-- Lightweight bars & lintels on sides (skip heavy stepped X-braces & back-face diamonds)
		for _, sx in ipairs({ -1, 1 }) do
			local fName = if sx > 0 then "Right" else "Left"
			vox(fName .. "HBar", 0.14, 0.24, 2.48, sx * 1.99, 1.92, 0, prof.frameDark, MAT_PLASTIC)
			vox(fName .. "VBar", 0.14, 2.74, 0.24, sx * 1.99, 0.68, 0, prof.frameDark, MAT_PLASTIC)
			vox(fName .. "TopLintel", 0.22, 0.36, 2.48, sx * 2.02, 3.50, 0, prof.frameDark, MAT_PLASTIC)
		end
	else
		-- Back (+Z)
		vox("BackHBar", 2.60, 0.24, 0.14, 0, 1.92, 1.91, prof.frameDark, MAT_PLASTIC)
		vox("BackVBar", 0.24, 2.74, 0.14, 0, 0.68, 1.91, prof.frameDark, MAT_PLASTIC)
		vox("BackTopFriezeSlit", 2.28, 0.11, 0.10, 0, 3.36, 1.96, prof.neonPrimary, MAT_NEON)
		vox("BackTopLintel", 2.60, 0.36, 0.22, 0, 3.50, 1.94, prof.frameDark, MAT_PLASTIC)
		buildSteppedXBrace(vox, "Back", 1.92, 1, 1.10, 2.04, 1.10, xSteps, prof)
		buildFaceDiamond(vox, "Back", 0, 2.04, 1.95, 1, prof, sideDiamondStep, sideDiamondRings, 0.28, lowDetail)

		-- Sides (-X / +X)
		for _, sx in ipairs({ -1, 1 }) do
			local fName = if sx > 0 then "Right" else "Left"
			vox(fName .. "HBar", 0.14, 0.24, 2.48, sx * 1.99, 1.92, 0, prof.frameDark, MAT_PLASTIC)
			vox(fName .. "VBar", 0.14, 2.74, 0.24, sx * 1.99, 0.68, 0, prof.frameDark, MAT_PLASTIC)
			vox(fName .. "TopFriezeSlit", 0.10, 0.11, 2.12, sx * 2.04, 3.36, 0, prof.neonPrimary, MAT_NEON)
			vox(fName .. "TopLintel", 0.22, 0.36, 2.48, sx * 2.02, 3.50, 0, prof.frameDark, MAT_PLASTIC)
			buildSteppedXBrace(vox, fName, 2.00, sx, 1.04, 2.04, 1.10, xSteps, prof)
			buildFaceDiamond(vox, fName, 0, 2.04, 2.03, sx, prof, sideDiamondStep, sideDiamondRings, 0.28, lowDetail)
		end
	end

	-- 7. Roof Chamber, Crossbeams, Cornice & Corner Turrets
	vox("RoofChamberBase", 3.60, 0.22, 3.44, 0, 3.74, 0, prof.chamberCol, MAT_PLASTIC)
	vox("RoofNeonGlow", 3.24, 0.12, 3.08, 0, 3.90, 0, prof.neonPrimary, MAT_NEON)
	if not iconMode then
		vox("RoofLatticeZ", 0.24, 0.18, 3.04, 0, 3.92, 0, prof.frameDark, MAT_PLASTIC)
		vox("RoofLatticeX", 3.22, 0.16, 0.24, 0, 3.91, 0, prof.frameDark, MAT_PLASTIC)
	end

	for _, sz in ipairs({ -1, 1 }) do
		vox("CrownRimZ", 2.82, 0.30, 0.42, 0, 3.80, sz * 1.76, prof.frameDark, MAT_PLASTIC)
	end
	for _, sx in ipairs({ -1, 1 }) do
		vox("CrownRimX", 0.42, 0.30, 2.66, sx * 1.84, 3.80, 0, prof.frameDark, MAT_PLASTIC)
		if not iconMode and not lowDetail then
			vox("CrownSideGold", 0.28, 0.24, 0.44, sx * 1.88, 4.10, 0, prof.trimMetal, MAT_PLASTIC)
		end
	end

	-- Four Pointed Corner Turrets
	for _, cx in ipairs({ -1, 1 }) do
		for _, cz in ipairs({ -1, 1 }) do
			local tx, tz = cx * 1.76, cz * 1.68
			vox("CornerTurretBase", 0.68, 0.34, 0.68, tx, 3.80, tz, prof.frameDark, MAT_PLASTIC)
			vox("CornerTurretFinial", 0.32, 0.36, 0.32, cx * 1.79, 4.14, cz * 1.71, prof.trimMetal, MAT_PLASTIC)
		end
	end

	-- 8. Unique Crown & Side Silhouette Ornaments for Each Rarity Archetype
	buildBodyExtensions(vox, prof, lowDetail, iconMode)
	buildCrownOrnaments(vox, prof, lowDetail)

	-- 9. TowRing preserved invisibly for gameplay tow attachment compatibility
	local ring = vox("TowRing", 0.72, 0.72, 0.72, 0, 4.00, 0, prof.neonPrimary, MAT_PLASTIC)
	ring.Shape = Enum.PartType.Ball
	ring.Transparency = 1
	ring.CastShadow = false

	-- 10. Optional Rarity Beacons for Buried / Wild State (Mythic and above only)
	local tier = GameConfig.GetRarityTier(rarity :: any)
	if showBeacon and tier >= 6 then
		-- Shorter, localized mystical beacon height:
		-- Mythic (tier 6): ~12.5 studs; Primordial (tier 15): ~18.5 studs
		local beamHeight = (12.0 + math.clamp((tier - 6) * 0.7, 0, 6.5)) * s

		-- Calculate top center of crate in model space (before model:PivotTo)
		-- Crate top face is at local offset Y = 2.05 * s from CrateRoot
		local topCenter = (rootCF * CFrame.new(0, 2.05 * s, 0)).Position

		-- Create strictly upright Beacon Anchor (ZERO pitch/roll rotation, aligned with world UP)
		local beaconAnchor = Instance.new("Part")
		beaconAnchor.Name = "RarityBeacon"
		beaconAnchor.Size = Vector3.new(0.2, 0.2, 0.2)
		beaconAnchor.CFrame = CFrame.new(topCenter)
		beaconAnchor.Transparency = 1
		beaconAnchor.CanCollide = false
		beaconAnchor.CanQuery = false
		beaconAnchor.CanTouch = false
		beaconAnchor.CastShadow = false
		beaconAnchor.Anchored = true
		beaconAnchor.Parent = crateModel

		local att0 = Instance.new("Attachment")
		att0.Name = "BeaconBaseAtt"
		att0.Position = Vector3.zero
		att0.Parent = beaconAnchor

		local att1 = Instance.new("Attachment")
		att1.Name = "BeaconTopAtt"
		att1.Position = Vector3.new(0, beamHeight, 0)
		att1.Parent = beaconAnchor

		-- Outer Glowing Aura Beam (Soft vertical fade, face camera, flowing texture)
		local outerBeam = Instance.new("Beam")
		outerBeam.Name = "AuraBeam"
		outerBeam.Attachment0 = att0
		outerBeam.Attachment1 = att1
		outerBeam.FaceCamera = true
		outerBeam.Width0 = 2.2 * s
		outerBeam.Width1 = 3.4 * s
		outerBeam.LightEmission = 0.85
		outerBeam.LightInfluence = 0
		outerBeam.Color = ColorSequence.new(prof.neonPrimary)
		outerBeam.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0.0, 0.35),
			NumberSequenceKeypoint.new(0.55, 0.58),
			NumberSequenceKeypoint.new(1.0, 1.0),
		})
		outerBeam.Texture = "rbxassetid://81622479142639"
		outerBeam.TextureSpeed = 0.55
		outerBeam.TextureLength = 4.5
		outerBeam.Segments = 16
		outerBeam.Parent = beaconAnchor

		-- Inner Core Beam (Brighter radiant energy core)
		local innerBeam = Instance.new("Beam")
		innerBeam.Name = "CoreBeam"
		innerBeam.Attachment0 = att0
		innerBeam.Attachment1 = att1
		innerBeam.FaceCamera = true
		innerBeam.Width0 = 0.75 * s
		innerBeam.Width1 = 1.15 * s
		innerBeam.LightEmission = 1.0
		innerBeam.LightInfluence = 0
		innerBeam.Color = ColorSequence.new(prof.neonSecondary or prof.neonPrimary)
		innerBeam.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0.0, 0.20),
			NumberSequenceKeypoint.new(0.60, 0.45),
			NumberSequenceKeypoint.new(1.0, 1.0),
		})
		innerBeam.Texture = "rbxassetid://81622479142639"
		innerBeam.TextureSpeed = 0.85
		innerBeam.TextureLength = 3.5
		innerBeam.Segments = 16
		innerBeam.Parent = beaconAnchor

		-- Lightweight Gentle Particle Motes (only ~2.5 particles/sec, purely GPU cosmetic)
		local motes = Instance.new("ParticleEmitter")
		motes.Name = "BeaconMotes"
		motes.Texture = "rbxassetid://14032952906"
		motes.Rate = 2.5
		motes.Lifetime = NumberRange.new(1.2, 1.8)
		motes.Speed = NumberRange.new(1.8, 3.2)
		motes.SpreadAngle = Vector2.new(12, 12)
		motes.EmissionDirection = Enum.NormalId.Top
		motes.Acceleration = Vector3.new(0, 1.2, 0)
		motes.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0.0, 0.25 * s),
			NumberSequenceKeypoint.new(0.5, 0.45 * s),
			NumberSequenceKeypoint.new(1.0, 0.0),
		})
		motes.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0.0, 1.0),
			NumberSequenceKeypoint.new(0.2, 0.2),
			NumberSequenceKeypoint.new(0.8, 0.35),
			NumberSequenceKeypoint.new(1.0, 1.0),
		})
		motes.LightEmission = 1.0
		motes.LightInfluence = 0
		motes.Color = ColorSequence.new(prof.neonSecondary or prof.neonPrimary)
		motes.Parent = att0
	end

	return crateModel
end

return VoxelCrateBuilder
