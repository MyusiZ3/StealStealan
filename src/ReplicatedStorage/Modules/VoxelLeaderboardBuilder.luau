--!strict
-- VoxelLeaderboardBuilder.luau
-- Unified single-template 3D Voxel Builder for SanctuaryHub.LeaderboardWall
-- (TopMoneyBoard [Gold], TopSpeedBoard [Blue], TopPlaytimeBoard [Purple]).
-- Strict rules:
--   - Identical core panel dimensions across all 3 boards for UI consistency.
--   - ZERO 3D text parts; all text uses sharp light-independent 2D SurfaceGuis.
--   - All parts Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false.
--   - Preserves DisplaySurface.BoardGui.Container.ScrollList & FooterLabel contract.

local PlotVisualBuilder = require(script.Parent.PlotVisualBuilder)

local VoxelLeaderboardBuilder = {}

local makePart = PlotVisualBuilder.MakePart

-- Shared panel template geometry (17.4-stud center spacing leaves ~2.1 studs clearance between lanterns)
local TEMPLATE = {
	spacingX = 17.4,
	frameHalfX = 5.75,
	frameColSize = Vector3.new(1.32, 15.8, 1.56),
	frameColY = 9.75,
	topLintSize = Vector3.new(13.6, 1.25, 1.85),
	topLintY = 17.45,
	botSillSize = Vector3.new(11.4, 1.55, 1.48),
	botSillY = 1.05,
	displaySize = Vector3.new(10.6, 14.8, 0.55),
	displayOffset = Vector3.new(0, 9.8, -0.35),
	headerSize = Vector3.new(13.2, 2.55, 1.38),
	headerOffset = Vector3.new(0, 18.85, -0.45),
	lanternX = 6.98,
	lanternY = 14.0,
	pixelsPerStud = 42,
}

local P = {
	WOOD_LIGHT = Color3.fromRGB(192, 118, 56),
	WOOD_WARM = Color3.fromRGB(168, 98, 44),
	WOOD_DARK = Color3.fromRGB(108, 60, 28),
	WOOD_DEEP = Color3.fromRGB(72, 38, 18),

	STONE_LIGHT = Color3.fromRGB(186, 184, 180),
	STONE_MID = Color3.fromRGB(146, 146, 154),
	STONE_DARK = Color3.fromRGB(102, 104, 116),

	CREAM_BG = Color3.fromRGB(246, 234, 210),
	CREAM_TOP = Color3.fromRGB(255, 247, 232),
	CREAM_BOT = Color3.fromRGB(238, 220, 188),
	CREAM_BORDER = Color3.fromRGB(198, 166, 122),

	IRON_DARK = Color3.fromRGB(42, 44, 52),
	LANTERN_GLOW = Color3.fromRGB(255, 214, 82),

	GOLD_BRIGHT = Color3.fromRGB(255, 212, 58),
	GOLD_MID = Color3.fromRGB(236, 166, 36),
	GOLD_DARK = Color3.fromRGB(178, 108, 24),

	WHITE = Color3.fromRGB(252, 250, 246),
	LEAF_LIME = Color3.fromRGB(122, 212, 62),
	LEAF_MID = Color3.fromRGB(78, 170, 52),
	FLOWER_YELLOW = Color3.fromRGB(255, 224, 72),

	BLUE_MAIN = Color3.fromRGB(32, 128, 232),
	BLUE_DARK = Color3.fromRGB(20, 86, 178),
	CYAN_GLOW = Color3.fromRGB(78, 228, 255),
	RED_ROCKET = Color3.fromRGB(224, 48, 54),

	PURPLE_MAIN = Color3.fromRGB(152, 44, 186),
	PURPLE_DARK = Color3.fromRGB(104, 24, 138),
	PINK_BRIGHT = Color3.fromRGB(236, 72, 188),
	AMETHYST_GLOW = Color3.fromRGB(226, 98, 255),
}

export type BoardThemeSpec = {
	name: string,
	offsetX: number,
	title: string,
	badgeIcon: string,
	themeKind: "Money" | "Speed" | "Playtime",
	headerTop: Color3,
	headerBot: Color3,
	accentColor: Color3,
}

local BOARD_SPECS: { BoardThemeSpec } = {
	{
		name = "TopMoneyBoard",
		offsetX = TEMPLATE.spacingX, -- Viewer's Left from hub approach
		title = "Top Money",
		badgeIcon = "🐾",
		themeKind = "Money",
		headerTop = Color3.fromRGB(182, 108, 42),
		headerBot = Color3.fromRGB(132, 72, 26),
		accentColor = Color3.fromRGB(246, 192, 46),
	},
	{
		name = "TopSpeedBoard",
		offsetX = 0, -- Viewer's Center
		title = "Top Speed",
		badgeIcon = "🚀",
		themeKind = "Speed",
		headerTop = Color3.fromRGB(48, 152, 246),
		headerBot = Color3.fromRGB(22, 98, 204),
		accentColor = Color3.fromRGB(64, 196, 255),
	},
	{
		name = "TopPlaytimeBoard",
		offsetX = -TEMPLATE.spacingX, -- Viewer's Right
		title = "Top Playtime",
		badgeIcon = "🕒",
		themeKind = "Playtime",
		headerTop = Color3.fromRGB(184, 58, 212),
		headerBot = Color3.fromRGB(122, 28, 152),
		accentColor = Color3.fromRGB(224, 98, 248),
	},
}

local function xSideName(xSign: number): string
	return if xSign < 0 then "L" else "R"
end

local function makeBoardPart(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	mat: Enum.Material?,
	transparency: number?
): Part
	local p = makePart({
		name = name,
		size = size,
		cframe = cf,
		color = color,
		material = mat or Enum.Material.SmoothPlastic,
		canCollide = false,
		canQuery = false,
		transparency = transparency,
		parent = parent,
	})
	p.CanTouch = false
	p.CastShadow = false
	return p
end

local function buildVoxelPaw(parent: Instance, originCF: CFrame, s: number, col: Color3, prefix: string)
	makeBoardPart(parent, prefix .. "_Palm", Vector3.new(1.25 * s, 0.92 * s, 0.16 * s), originCF * CFrame.new(0, -0.25 * s, 0), col)
	makeBoardPart(parent, prefix .. "_PalmTop", Vector3.new(0.90 * s, 0.36 * s, 0.16 * s), originCF * CFrame.new(0, 0.30 * s, 0), col)
	for idx, off in ipairs({
		Vector3.new(-0.74, 0.42, 0),
		Vector3.new(-0.27, 0.80, 0),
		Vector3.new(0.27, 0.80, 0),
		Vector3.new(0.74, 0.42, 0),
	}) do
		makeBoardPart(parent, prefix .. "_Toe" .. idx, Vector3.new(0.36 * s, 0.42 * s, 0.16 * s), originCF * CFrame.new(off * s), col)
	end
end

local function buildCrystalCluster(parent: Instance, baseCF: CFrame, outerCol: Color3, coreCol: Color3, tag: string)
	local shards = {
		{ off = Vector3.new(0, 0.85, 0), sz = Vector3.new(0.76, 1.85, 0.76), ang = Vector3.new(-8, 12, 6) },
		{ off = Vector3.new(-0.55, 0.60, 0.25), sz = Vector3.new(0.54, 1.30, 0.54), ang = Vector3.new(10, 0, 22) },
		{ off = Vector3.new(0.55, 0.58, -0.20), sz = Vector3.new(0.50, 1.20, 0.50), ang = Vector3.new(-12, 0, -20) },
	}
	for idx, sd in ipairs(shards) do
		local cCF = baseCF * CFrame.new(sd.off) * CFrame.Angles(math.rad(sd.ang.X), math.rad(sd.ang.Y), math.rad(sd.ang.Z))
		makeBoardPart(parent, tag .. "_Outer" .. idx, sd.sz, cCF, outerCol, Enum.Material.Glass, 0.18)
		makeBoardPart(parent, tag .. "_Core" .. idx, sd.sz * Vector3.new(0.54, 0.82, 0.54), cCF, coreCol, Enum.Material.Neon)
	end
end

local function attachHeaderGui(headerPart: Part, face: Enum.NormalId, spec: BoardThemeSpec)
	local sg = Instance.new("SurfaceGui")
	sg.Name = "HeaderGui_" .. face.Name
	sg.Face = face
	sg.Active = false
	sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	sg.PixelsPerStud = TEMPLATE.pixelsPerStud
	sg.LightInfluence = 0
	sg.Parent = headerPart

	local bg = Instance.new("Frame")
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = Color3.new(1, 1, 1)
	bg.BorderSizePixel = 0
	bg.Parent = sg

	local grad = Instance.new("UIGradient")
	grad.Rotation = 90
	grad.Color = ColorSequence.new(spec.headerTop, spec.headerBot)
	grad.Parent = bg

	-- Subtle inner highlight frame
	local st = Instance.new("UIStroke")
	st.Thickness = 5
	st.Color = spec.accentColor
	st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	st.Parent = bg

	local iconLbl = Instance.new("TextLabel")
	iconLbl.Name = "HeaderIcon"
	iconLbl.Size = UDim2.new(0.18, 0, 0.80, 0)
	iconLbl.Position = UDim2.new(0.05, 0, 0.10, 0)
	iconLbl.BackgroundTransparency = 1
	iconLbl.Text = if spec.themeKind == "Money" then "🪙" elseif spec.themeKind == "Speed" then "⚡" else "🕒"
	iconLbl.TextScaled = true
	iconLbl.Font = Enum.Font.FredokaOne
	iconLbl.Parent = bg

	local titleLbl = Instance.new("TextLabel")
	titleLbl.Name = "HeaderTitle"
	titleLbl.Size = UDim2.new(0.73, 0, 0.80, 0)
	titleLbl.Position = UDim2.new(0.23, 0, 0.10, 0)
	titleLbl.BackgroundTransparency = 1
	titleLbl.Text = spec.title
	titleLbl.TextColor3 = P.WHITE
	titleLbl.Font = Enum.Font.FredokaOne
	titleLbl.TextScaled = true
	titleLbl.TextXAlignment = Enum.TextXAlignment.Left
	titleLbl.Parent = bg

	local tsc = Instance.new("UITextSizeConstraint")
	tsc.MinTextSize = 20
	tsc.MaxTextSize = 68
	tsc.Parent = titleLbl

	local tSt = Instance.new("UIStroke")
	tSt.Thickness = 4
	tSt.Color = Color3.fromRGB(20, 16, 18)
	tSt.Parent = titleLbl
end

local function attachSideBannerGui(clothPart: Part, face: Enum.NormalId, iconStr: string)
	local sg = Instance.new("SurfaceGui")
	sg.Name = "SideBannerGui_" .. face.Name
	sg.Face = face
	sg.Active = false
	sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	sg.PixelsPerStud = 36
	sg.LightInfluence = 0
	sg.Parent = clothPart

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.fromScale(0.84, 0.65)
	lbl.Position = UDim2.fromScale(0.08, 0.16)
	lbl.BackgroundTransparency = 1
	lbl.Text = iconStr
	lbl.TextColor3 = P.WHITE
	lbl.Font = Enum.Font.FredokaOne
	lbl.TextScaled = true
	lbl.Parent = sg
end

local function buildMoneyCrest(bm: Model, bCF: CFrame)
	-- Golden Paw Coin Medallion atop header + leafy green vines down sides
	local crestCF = bCF * CFrame.new(0, 21.3, -0.45)
	local rim = makeBoardPart(bm, "CoinMedallionRim", Vector3.new(0.68, 3.7, 3.7), crestCF * CFrame.Angles(0, math.rad(90), 0), P.GOLD_MID)
	rim.Shape = Enum.PartType.Cylinder
	local inner = makeBoardPart(bm, "CoinMedallionInner", Vector3.new(0.76, 2.95, 2.95), crestCF * CFrame.Angles(0, math.rad(90), 0), P.GOLD_BRIGHT)
	inner.Shape = Enum.PartType.Cylinder
	buildVoxelPaw(bm, crestCF * CFrame.new(0, 0, -0.42), 1.05, P.WHITE, "MedallionPawF")
	buildVoxelPaw(bm, crestCF * CFrame.new(0, 0, 0.42) * CFrame.Angles(0, math.pi, 0), 1.05, P.WHITE, "MedallionPawB")

	-- Foliage nestled beside header + ivy climbing wooden frame columns
	for _, xSide in ipairs({ -1, 1 }) do
		makeBoardPart(bm, "TopFoliage_" .. xSide, Vector3.new(2.2, 1.0, 1.4), bCF * CFrame.new(xSide * 4.2, 20.3, -0.4), if xSide < 0 then P.LEAF_LIME else P.LEAF_MID)
		makeBoardPart(bm, "CornerVineTop_" .. xSide, Vector3.new(0.95, 2.6, 0.95), bCF * CFrame.new(xSide * 6.2, 16.5, -0.7), P.LEAF_LIME)
	end
	makeBoardPart(bm, "VineLeftLow", Vector3.new(0.85, 3.4, 0.90), bCF * CFrame.new(6.15, 7.6, -0.75), P.LEAF_MID)
	makeBoardPart(bm, "VineRightMid", Vector3.new(0.85, 2.8, 0.90), bCF * CFrame.new(-6.15, 11.4, -0.75), P.LEAF_LIME)

	-- Wildflowers on corner plinths
	for _, xSide in ipairs({ -1, 1 }) do
		makeBoardPart(bm, "MoneyBush_" .. xSide, Vector3.new(1.5, 0.95, 1.4), bCF * CFrame.new(xSide * 6.7, 0.55, -1.1), P.LEAF_LIME)
		makeBoardPart(bm, "Flower_" .. xSide, Vector3.new(0.45, 0.25, 0.45), bCF * CFrame.new(xSide * 5.3, 1.25, -1.25), P.WHITE)
		makeBoardPart(bm, "FlowerCenter_" .. xSide, Vector3.new(0.22, 0.28, 0.22), bCF * CFrame.new(xSide * 5.3, 1.26, -1.25), P.FLOWER_YELLOW)
	end
end

local function buildSpeedCrestAndProps(bm: Model, bCF: CFrame, lanternsCFs: { { xSign: number, pos: Vector3 } })
	-- Blue Aura Backing + Voxel Rocket Ship + Exhaust Clouds
	local crestCF = bCF * CFrame.new(0, 21.45, -0.40)
	makeBoardPart(bm, "SpeedAuraDisc", Vector3.new(6.8, 2.8, 0.55), crestCF * CFrame.new(0, -0.2, 0.25), P.BLUE_MAIN)
	makeBoardPart(bm, "SpeedAuraRing", Vector3.new(5.4, 3.6, 0.48), crestCF * CFrame.new(0, 0.1, 0.35), P.CYAN_GLOW, Enum.Material.Neon)

	local rocketCF = crestCF * CFrame.new(0.2, 0.25, -0.20) * CFrame.Angles(0, 0, math.rad(-32))
	makeBoardPart(bm, "RocketBody", Vector3.new(1.45, 2.3, 1.45), rocketCF, P.WHITE)
	makeBoardPart(bm, "RocketNose", Vector3.new(1.05, 0.95, 1.05), rocketCF * CFrame.new(0, 1.55, 0), P.RED_ROCKET)
	makeBoardPart(bm, "RocketTip", Vector3.new(0.55, 0.55, 0.55), rocketCF * CFrame.new(0, 2.2, 0), P.RED_ROCKET)
	makeBoardPart(bm, "RocketWindow", Vector3.new(0.75, 0.75, 1.55), rocketCF * CFrame.new(0, 0.35, 0), P.CYAN_GLOW, Enum.Material.Neon)
	makeBoardPart(bm, "RocketFinL", Vector3.new(0.55, 1.1, 0.8), rocketCF * CFrame.new(-0.9, -0.75, 0), P.RED_ROCKET)
	makeBoardPart(bm, "RocketFinR", Vector3.new(0.55, 1.1, 0.8), rocketCF * CFrame.new(0.9, -0.75, 0), P.RED_ROCKET)
	makeBoardPart(bm, "RocketFlame", Vector3.new(0.82, 1.15, 0.82), rocketCF * CFrame.new(0, -1.65, 0), P.LANTERN_GLOW, Enum.Material.Neon)

	for idx, cOff in ipairs({ Vector3.new(-2.1, -0.95, -0.15), Vector3.new(2.0, -0.95, -0.15), Vector3.new(0, -1.15, -0.15) }) do
		makeBoardPart(bm, "CloudPuff_" .. idx, Vector3.new(1.5, 0.95, 1.1), crestCF * CFrame.new(cOff), P.WHITE)
	end
	for _, xSide in ipairs({ -1, 1 }) do
		makeBoardPart(bm, "SpeedMoss_" .. xSide, Vector3.new(1.9, 0.85, 1.3), bCF * CFrame.new(xSide * 4.6, 20.1, -0.4), P.LEAF_LIME)
	end

	-- Hanging blue speed banners below both lanterns + cyan crystals on base plinths
	for _, info in ipairs(lanternsCFs) do
		local bPart = makeBoardPart(bm, "SpeedSideBanner_" .. info.xSign, Vector3.new(1.38, 2.6, 0.18), bCF * CFrame.new(info.pos.X, 11.45, info.pos.Z), P.BLUE_MAIN)
		makeBoardPart(bm, "SpeedSideTrim_" .. info.xSign, Vector3.new(1.44, 0.45, 0.20), bCF * CFrame.new(info.pos.X, 10.05, info.pos.Z), P.BLUE_DARK)
		attachSideBannerGui(bPart, Enum.NormalId.Front, "⚡")
		attachSideBannerGui(bPart, Enum.NormalId.Back, "⚡")
		buildCrystalCluster(bm, bCF * CFrame.new(info.xSign * 5.8, 2.1, -0.95), P.BLUE_MAIN, P.CYAN_GLOW, "SpeedCrystal_" .. info.xSign)
	end
end

local function buildPlaytimeCrestAndProps(bm: Model, bCF: CFrame, lanternsCFs: { { xSign: number, pos: Vector3 } })
	-- Magenta Play Emblem + Clean Voxel Clock Dial atop header
	local crestCF = bCF * CFrame.new(0, 21.35, -0.40)
	makeBoardPart(bm, "PlayBacking", Vector3.new(6.4, 2.7, 0.55), crestCF * CFrame.new(0, -0.25, 0.20), P.PURPLE_DARK)

	-- Stepped Play Button Triangle (pure voxel geometry, left-center)
	local playCF = crestCF * CFrame.new(-1.05, 0.05, -0.15)
	makeBoardPart(bm, "PlayCard", Vector3.new(2.7, 2.5, 0.85), playCF, P.PINK_BRIGHT)
	makeBoardPart(bm, "PlayTriA", Vector3.new(0.45, 1.55, 0.96), playCF * CFrame.new(-0.35, 0, 0), P.WHITE)
	makeBoardPart(bm, "PlayTriB", Vector3.new(0.45, 1.05, 0.96), playCF * CFrame.new(0.10, 0, 0), P.WHITE)
	makeBoardPart(bm, "PlayTriC", Vector3.new(0.45, 0.52, 0.96), playCF * CFrame.new(0.55, 0, 0), P.WHITE)

	-- Blocky Round White & Pink Voxel Clock (right-center)
	local clockCF = bCF * CFrame.new(1.35, 21.50, -0.50)
	local cRim = makeBoardPart(bm, "ClockRim", Vector3.new(0.85, 2.7, 2.7), clockCF * CFrame.Angles(0, math.rad(90), 0), P.PINK_BRIGHT)
	cRim.Shape = Enum.PartType.Cylinder
	local cFace = makeBoardPart(bm, "ClockFace", Vector3.new(0.94, 2.05, 2.05), clockCF * CFrame.Angles(0, math.rad(90), 0), P.WHITE)
	cFace.Shape = Enum.PartType.Cylinder
	makeBoardPart(bm, "ClockHandV", Vector3.new(0.22, 0.72, 1.02), clockCF * CFrame.new(0, 0.25, 0), P.PURPLE_DARK)
	makeBoardPart(bm, "ClockHandH", Vector3.new(0.62, 0.22, 1.02), clockCF * CFrame.new(-0.22, 0, 0), P.PURPLE_DARK)

	for _, xSide in ipairs({ -1, 1 }) do
		makeBoardPart(bm, "PlayMoss_" .. xSide, Vector3.new(1.9, 0.85, 1.3), bCF * CFrame.new(xSide * 4.6, 20.1, -0.4), P.LEAF_LIME)
	end

	-- Hanging purple clock banners under lanterns + amethyst crystals on corner plinths
	for _, info in ipairs(lanternsCFs) do
		local bPart = makeBoardPart(bm, "PlaySideBanner_" .. info.xSign, Vector3.new(1.38, 2.6, 0.18), bCF * CFrame.new(info.pos.X, 11.45, info.pos.Z), P.PURPLE_MAIN)
		makeBoardPart(bm, "PlaySideTrim_" .. info.xSign, Vector3.new(1.44, 0.45, 0.20), bCF * CFrame.new(info.pos.X, 10.05, info.pos.Z), P.PURPLE_DARK)
		attachSideBannerGui(bPart, Enum.NormalId.Front, "🕒")
		attachSideBannerGui(bPart, Enum.NormalId.Back, "🕒")
		buildCrystalCluster(bm, bCF * CFrame.new(info.xSign * 5.8, 2.1, -0.95), P.PINK_BRIGHT, P.AMETHYST_GLOW, "PlayCrystal_" .. info.xSign)
	end
end

function VoxelLeaderboardBuilder.BuildBoard(spec: BoardThemeSpec, bCF: CFrame, parent: Instance?): Model
	local bm = Instance.new("Model")
	bm.Name = spec.name
	bm:SetAttribute("LeaderboardTheme", spec.themeKind)

	-- 1. Uniform Stepped Stone Plinths + Warm Wood Bottom Sill
	for _, xSide in ipairs({ -1, 1 }) do
		makeBoardPart(bm, "StonePlinthLow_" .. xSide, Vector3.new(2.7, 1.0, 2.8), bCF * CFrame.new(xSide * TEMPLATE.frameHalfX, 0.5, -0.1), P.STONE_DARK)
		makeBoardPart(bm, "StonePlinthMid_" .. xSide, Vector3.new(2.3, 1.3, 2.4), bCF * CFrame.new(xSide * TEMPLATE.frameHalfX, 1.5, -0.1), P.STONE_MID)
		makeBoardPart(bm, "StonePlinthCap_" .. xSide, Vector3.new(2.5, 0.4, 2.6), bCF * CFrame.new(xSide * TEMPLATE.frameHalfX, 2.25, -0.1), P.STONE_LIGHT)
		makeBoardPart(bm, "BaseGrass_" .. xSide, Vector3.new(1.2, 0.7, 1.2), bCF * CFrame.new(xSide * 7.2, 0.35, -0.6), P.LEAF_MID)
	end
	makeBoardPart(bm, "BottomWoodSill", TEMPLATE.botSillSize, bCF * CFrame.new(0, TEMPLATE.botSillY, -0.15), P.WOOD_DARK, Enum.Material.Wood)
	makeBoardPart(bm, "BottomWoodTrim", Vector3.new(10.8, 0.45, 1.7), bCF * CFrame.new(0, 1.95, -0.2), P.WOOD_WARM, Enum.Material.Wood)

	-- 2. Uniform Timber Frame Columns & Top Lintel
	for _, xSide in ipairs({ -1, 1 }) do
		makeBoardPart(bm, "FramePost_" .. xSide, TEMPLATE.frameColSize, bCF * CFrame.new(xSide * TEMPLATE.frameHalfX, TEMPLATE.frameColY, 0), P.WOOD_WARM, Enum.Material.Wood)
		makeBoardPart(bm, "FramePostCap_" .. xSide, Vector3.new(1.7, 1.5, 1.85), bCF * CFrame.new(xSide * TEMPLATE.frameHalfX, 17.45, -0.1), P.WOOD_DARK, Enum.Material.Wood)
	end
	makeBoardPart(bm, "TopWoodLintel", TEMPLATE.topLintSize, bCF * CFrame.new(0, TEMPLATE.topLintY, -0.12), P.WOOD_DARK, Enum.Material.Wood)
	makeBoardPart(bm, "BoardBackPlate", Vector3.new(10.8, 15.2, 0.45), bCF * CFrame.new(0, 9.8, 0.25), P.WOOD_DEEP, Enum.Material.Wood)

	-- 3. Unified Cream DisplaySurface & SurfaceGui (Preserved Hierarchy for LeaderboardClient)
	local display = makeBoardPart(bm, "DisplaySurface", TEMPLATE.displaySize, bCF * CFrame.new(TEMPLATE.displayOffset), P.CREAM_BG)
	display.CanQuery = true

	local boardGui = Instance.new("SurfaceGui")
	boardGui.Name = "BoardGui"
	boardGui.Face = Enum.NormalId.Front
	boardGui.Active = true
	boardGui.ResetOnSpawn = false
	boardGui.MaxDistance = 65
	boardGui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	boardGui.PixelsPerStud = TEMPLATE.pixelsPerStud
	boardGui.LightInfluence = 0
	boardGui.Parent = display

	local container = Instance.new("Frame")
	container.Name = "Container"
	container.Size = UDim2.fromScale(1, 1)
	container.BackgroundColor3 = P.CREAM_BG
	container.BorderSizePixel = 0
	container.Parent = boardGui

	local cGrad = Instance.new("UIGradient")
	cGrad.Rotation = 90
	cGrad.Color = ColorSequence.new(P.CREAM_TOP, P.CREAM_BOT)
	cGrad.Parent = container

	local innerStroke = Instance.new("UIStroke")
	innerStroke.Thickness = 4
	innerStroke.Color = P.CREAM_BORDER
	innerStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	innerStroke.Parent = container

	local scroll = Instance.new("ScrollingFrame")
	scroll.Name = "ScrollList"
	scroll.Size = UDim2.new(1, -18, 1, -64)
	scroll.Position = UDim2.fromOffset(9, 10)
	scroll.BackgroundTransparency = 1
	scroll.Active = true
	scroll.ScrollingEnabled = true
	scroll.ScrollingDirection = Enum.ScrollingDirection.Y
	scroll.VerticalScrollBarInset = Enum.ScrollBarInset.ScrollBar
	scroll.ElasticBehavior = Enum.ElasticBehavior.WhenScrollable
	scroll.ScrollBarThickness = 14
	scroll.ScrollBarImageColor3 = spec.headerTop
	scroll.ClipsDescendants = true
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.CanvasSize = UDim2.fromScale(0, 0)
	scroll.Parent = container

	local listLayout = Instance.new("UIListLayout")
	listLayout.Padding = UDim.new(0, 8)
	listLayout.SortOrder = Enum.SortOrder.LayoutOrder
	listLayout.Parent = scroll

	local listPad = Instance.new("UIPadding")
	listPad.PaddingTop = UDim.new(0, 4)
	listPad.PaddingBottom = UDim.new(0, 6)
	listPad.PaddingLeft = UDim.new(0, 4)
	listPad.PaddingRight = UDim.new(0, 4)
	listPad.Parent = scroll

	-- Default Top 10 placeholder strips (automatically replaced by LeaderboardClient on LeaderboardSync)
	for i = 1, 10 do
		local isTop3 = (i <= 3)
		local row = Instance.new("Frame")
		row.Name = "PlaceholderRow_" .. i
		row.LayoutOrder = i
		row.Size = UDim2.new(1, -8, 0, if isTop3 then 54 else 48)
		row.BackgroundColor3 = if isTop3 then P.CREAM_TOP elseif i % 2 == 1 then Color3.fromRGB(246, 232, 206) else Color3.fromRGB(236, 218, 188)
		row.BackgroundTransparency = 0.08
		row.Parent = scroll
		Instance.new("UICorner", row).CornerRadius = UDim.new(0, 9)
		local rk = Instance.new("TextLabel")
		rk.Size = UDim2.fromOffset(48, 36)
		rk.Position = UDim2.fromOffset(10, if isTop3 then 9 else 6)
		rk.BackgroundTransparency = 1
		rk.Font = Enum.Font.FredokaOne
		rk.TextScaled = true
		if isTop3 then
			rk.Text = "👑" .. tostring(i)
			rk.TextColor3 = if i == 1 then P.GOLD_BRIGHT elseif i == 2 then Color3.fromRGB(204, 216, 232) else Color3.fromRGB(224, 134, 68)
			local rks = Instance.new("UIStroke")
			rks.Thickness = 2
			rks.Color = Color3.fromRGB(72, 46, 24)
			rks.Parent = rk
		else
			rk.Text = tostring(i)
			rk.TextColor3 = Color3.fromRGB(92, 54, 26)
		end
		rk.Parent = row
	end

	-- Matching Dark-Wood Footer Pill + FooterLabel (compatible with LeaderboardClient 1s ticker)
	local footerFrame = Instance.new("Frame")
	footerFrame.Name = "FooterBar"
	footerFrame.Size = UDim2.new(1, -24, 0, 42)
	footerFrame.Position = UDim2.new(0, 12, 1, -50)
	footerFrame.BackgroundColor3 = P.WOOD_DARK
	footerFrame.Parent = container
	Instance.new("UICorner", footerFrame).CornerRadius = UDim.new(0, 8)
	local ffSt = Instance.new("UIStroke")
	ffSt.Thickness = 2.5
	ffSt.Color = P.WOOD_DEEP
	ffSt.Parent = footerFrame

	local footIcon = Instance.new("TextLabel")
	footIcon.Name = "FooterBadgeIcon"
	footIcon.Size = UDim2.fromOffset(32, 32)
	footIcon.Position = UDim2.fromOffset(8, 5)
	footIcon.BackgroundColor3 = spec.headerTop
	footIcon.Text = spec.badgeIcon
	footIcon.TextColor3 = P.WHITE
	footIcon.Font = Enum.Font.FredokaOne
	footIcon.TextScaled = true
	footIcon.Parent = footerFrame
	Instance.new("UICorner", footIcon).CornerRadius = UDim.new(0, 7)

	local footer = Instance.new("TextLabel")
	footer.Name = "FooterLabel"
	footer.Size = UDim2.new(1, -50, 1, -6)
	footer.Position = UDim2.fromOffset(44, 3)
	footer.BackgroundTransparency = 1
	footer.Text = "Top 100 • Updates every 5:00"
	footer.TextColor3 = P.WHITE
	footer.Font = Enum.Font.FredokaOne
	footer.TextScaled = true
	footer.TextXAlignment = Enum.TextXAlignment.Left
	footer.Parent = footerFrame
	local ftc = Instance.new("UITextSizeConstraint")
	ftc.MinTextSize = 12
	ftc.MaxTextSize = 21
	ftc.Parent = footer
	local fst = Instance.new("UIStroke")
	fst.Thickness = 2
	fst.Color = Color3.fromRGB(24, 14, 8)
	fst.Parent = footer

	-- 4. Uniform Themed Top Header Banner (2D SurfaceGui only, Zero 3D Text)
	local headerPart = makeBoardPart(bm, "HeaderBanner", TEMPLATE.headerSize, bCF * CFrame.new(TEMPLATE.headerOffset), spec.headerTop)
	attachHeaderGui(headerPart, Enum.NormalId.Front, spec)
	attachHeaderGui(headerPart, Enum.NormalId.Back, spec)

	-- 5. Side Hanging Warm Lanterns on Both Sides
	local lanternPositions: { { xSign: number, pos: Vector3 } } = {}
	for _, xSign in ipairs({ -1, 1 }) do
		local lx = xSign * TEMPLATE.lanternX
		local lz = -0.35
		makeBoardPart(bm, "LanternArm_" .. xSideName(xSign), Vector3.new(1.5, 0.42, 0.42), bCF * CFrame.new(xSign * 6.55, 15.1, lz), P.WOOD_DARK, Enum.Material.Wood)
		makeBoardPart(bm, "LanternChain_" .. xSideName(xSign), Vector3.new(0.22, 0.45, 0.22), bCF * CFrame.new(lx, 14.7, lz), P.IRON_DARK)
		makeBoardPart(bm, "LanternCap_" .. xSideName(xSign), Vector3.new(1.22, 0.24, 1.22), bCF * CFrame.new(lx, 14.45, lz), P.IRON_DARK)
		local lanCore = makeBoardPart(bm, "LanternCore_" .. xSideName(xSign), Vector3.new(0.88, 0.96, 0.88), bCF * CFrame.new(lx, TEMPLATE.lanternY, lz), P.LANTERN_GLOW, Enum.Material.Neon)
		makeBoardPart(bm, "LanternBot_" .. xSideName(xSign), Vector3.new(1.10, 0.20, 1.10), bCF * CFrame.new(lx, 13.42, lz), P.IRON_DARK)
		local pl = Instance.new("PointLight")
		pl.Name = "BoardLanternLight"
		pl.Color = P.LANTERN_GLOW
		pl.Range = 16
		pl.Brightness = 0.82
		pl.Shadows = false
		pl.Parent = lanCore

		table.insert(lanternPositions, { xSign = xSign, pos = Vector3.new(lx, TEMPLATE.lanternY, lz) })
	end

	-- 6. Per-Theme Hero Crest & Side Decorations
	if spec.themeKind == "Money" then
		buildMoneyCrest(bm, bCF)
	elseif spec.themeKind == "Speed" then
		buildSpeedCrestAndProps(bm, bCF, lanternPositions)
	else
		buildPlaytimeCrestAndProps(bm, bCF, lanternPositions)
	end

	bm.PrimaryPart = display
	if parent then
		bm.Parent = parent
	end
	return bm
end

function VoxelLeaderboardBuilder.BuildWall(hub: Instance): Model
	local existing = hub:FindFirstChild("LeaderboardWall")
	if existing and existing:IsA("Model") and existing:GetAttribute("LeaderboardDisplayAssetId") then
		return existing
	end
	if existing then
		existing:Destroy()
	end

	local lbWall = Instance.new("Model")
	lbWall.Name = "LeaderboardWall"
	lbWall:SetAttribute("UnifiedTemplate", true)

	local wallCenterCF = CFrame.lookAt(Vector3.new(68, 0, 128), Vector3.new(10, 0, 75))
	for _, spec in ipairs(BOARD_SPECS) do
		local bCF = wallCenterCF * CFrame.new(spec.offsetX, 0, 0)
		VoxelLeaderboardBuilder.BuildBoard(spec, bCF, lbWall)
	end

	lbWall.Parent = hub
	return lbWall
end

return VoxelLeaderboardBuilder
