--!strict
-- VoxelUpgradeSignBuilder.luau
-- Builds stylized 3D Voxel Wooden Signboards for Cage & Treadmill upgrades:
-- stepped stone base, single wooden support post, staggered 4-plank wooden main board,
-- corner rivets, lush green voxel moss, subtle function-colored accent trim,
-- bold 3D extruded voxel lettering ("UPGRADE CAGE" / "UPGRADE TREADMILL") with NO top icons,
-- plus a compact live wooden PricePlaque mounted cleanly on the lower post.

local VoxelUpgradeSignBuilder = {}

export type SignboardType = "Cage" | "Treadmill"

export type BuildOptions = {
	boardType: SignboardType,
	groundedCF: CFrame, -- Front (-Z) faces player/boulevard
	subText: string,
	priceText: string,
	parent: Instance,
	plaqueParent: Instance?,
	plaqueName: string?,
}

-- 5x7 Voxel Pixel Font covering "UPGRADE CAGE TREADMILL"
local FONT_5X7: { [string]: { string } } = {
	U = { "#...#", "#...#", "#...#", "#...#", "#...#", "#...#", ".###." },
	P = { "####.", "#...#", "#...#", "####.", "#....", "#....", "#...." },
	G = { ".####", "#....", "#....", "#.###", "#...#", "#...#", ".####" },
	R = { "####.", "#...#", "#...#", "####.", "#.#..", "#..#.", "#...#" },
	A = { "..#..", ".#.#.", "#...#", "#####", "#...#", "#...#", "#...#" },
	D = { "####.", "#...#", "#...#", "#...#", "#...#", "#...#", "####." },
	E = { "#####", "#....", "#....", "####.", "#....", "#....", "#####" },
	C = { ".####", "#....", "#....", "#....", "#....", "#....", ".####" },
	T = { "#####", "..#..", "..#..", "..#..", "..#..", "..#..", "..#.." },
	M = { "#...#", "##.##", "#.#.#", "#...#", "#...#", "#...#", "#...#" },
	I = { "#####", "..#..", "..#..", "..#..", "..#..", "..#..", "#####" },
	L = { "#....", "#....", "#....", "#....", "#....", "#....", "#####" },
}

-- Palette matching Wild Rescue lush wooden voxel aesthetic
local WOOD_MAIN = Color3.fromRGB(198, 112, 42)
local WOOD_HIGHLIGHT = Color3.fromRGB(224, 144, 58)
local WOOD_MID = Color3.fromRGB(154, 82, 30)
local WOOD_DARK = Color3.fromRGB(98, 52, 22)
local WOOD_GAP = Color3.fromRGB(62, 32, 14)

local STONE_LIGHT = Color3.fromRGB(186, 192, 202)
local STONE_MID = Color3.fromRGB(142, 148, 160)
local STONE_DARK = Color3.fromRGB(92, 98, 110)

local MOSS_BRIGHT = Color3.fromRGB(118, 210, 56)
local MOSS_MID = Color3.fromRGB(78, 174, 48)
local MOSS_DEEP = Color3.fromRGB(52, 132, 38)

local TEXT_WHITE = Color3.fromRGB(252, 248, 240)
local TEXT_WHITE_SHADOW = Color3.fromRGB(56, 32, 18)

local THEME_PALETTES: { [SignboardType]: { main: Color3, shadow: Color3, accent: Color3, border: Color3 } } = {
	Cage = {
		main = Color3.fromRGB(44, 210, 255),
		shadow = Color3.fromRGB(16, 74, 142),
		accent = Color3.fromRGB(36, 198, 255),
		border = Color3.fromRGB(36, 204, 255),
	},
	Treadmill = {
		main = Color3.fromRGB(204, 102, 255),
		shadow = Color3.fromRGB(78, 24, 142),
		accent = Color3.fromRGB(188, 86, 255),
		border = Color3.fromRGB(196, 94, 255),
	},
}

local function makePart(props: {
	name: string,
	size: Vector3,
	cframe: CFrame,
	color: Color3,
	material: Enum.Material?,
	parent: Instance,
}): Part
	local p = Instance.new("Part")
	p.Name = props.name
	p.Size = props.size
	p.CFrame = props.cframe
	p.Color = props.color
	p.Material = props.material or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Parent = props.parent
	return p
end

-- Renders merged horizontal voxel runs per character row on rootCF (+Z front) with extruded 3D drop shadow
local function buildVoxelWord3D(
	rootCF: CFrame,
	centerLocal: Vector3,
	word: string,
	cellX: number,
	cellY: number,
	depth: number,
	letterGapCells: number,
	mainColor: Color3,
	shadowColor: Color3,
	parent: Instance,
	tag: string
)
	local charCount = #word
	if charCount == 0 then return end

	local charWidthCells = 5
	local totalCellsW = charCount * charWidthCells + (charCount - 1) * letterGapCells
	local startX = centerLocal.X - (totalCellsW * cellX) * 0.5
	local topY = centerLocal.Y + (7 * cellY) * 0.5

	for cIdx = 1, charCount do
		local ch = string.sub(word, cIdx, cIdx)
		local glyph = FONT_5X7[ch]
		if glyph then
			local charLeftX = startX + (cIdx - 1) * (charWidthCells + letterGapCells) * cellX
			for r = 1, 7 do
				local rowStr = glyph[r]
				local py = topY - (r - 0.5) * cellY
				local col = 1
				while col <= 5 do
					if string.sub(rowStr, col, col) == "#" then
						local runEnd = col
						while runEnd < 5 and string.sub(rowStr, runEnd + 1, runEnd + 1) == "#" do
							runEnd += 1
						end
						local spanCols = runEnd - col + 1
						local px = charLeftX + ((col + runEnd) * 0.5 - 0.5) * cellX
						local runW = spanCols * cellX + 0.015

						-- Extruded drop shadow slightly behind & down-right
						makePart({
							name = string.format("%s_S_%d_%d_%d", tag, cIdx, r, col),
							size = Vector3.new(runW + cellX * 0.22, cellY + cellY * 0.22, depth),
							cframe = rootCF * CFrame.new(px + cellX * 0.16, py - cellY * 0.16, centerLocal.Z - depth * 0.42),
							color = shadowColor,
							parent = parent,
						})
						-- Crisp raised main voxel letter block
						makePart({
							name = string.format("%s_L_%d_%d_%d", tag, cIdx, r, col),
							size = Vector3.new(runW, cellY + 0.012, depth),
							cframe = rootCF * CFrame.new(px, py, centerLocal.Z),
							color = mainColor,
							parent = parent,
						})
						col = runEnd + 1
					else
						col += 1
					end
				end
			end
		end
	end
end

local function buildPricePlaque(
	groundedCF: CFrame,
	subText: string,
	priceText: string,
	accentColor: Color3,
	visualParent: Instance,
	plaqueParent: Instance?,
	plaqueName: string?
)
	-- Centered cleanly on the lower wooden post (Y = 1.72), tilted gently UPWARD (+10 deg) for eye-level readability.
	-- NOTE: SurfaceGui only renders in Workspace when its ancestor chain contains Model/Folder (not a parent BasePart),
	-- so PricePlaque is mounted onto plaqueParent (plotModel / prefabModel) under the privacy-tracked name *_WoodBase!
	local plaqueCF = groundedCF * CFrame.new(0, 1.74, -0.78) * CFrame.Angles(math.rad(10), 0, 0)

	makePart({
		name = "PricePlaque_BackWood",
		size = Vector3.new(6.10, 1.24, 0.28),
		cframe = plaqueCF * CFrame.new(0, 0, 0.08),
		color = WOOD_DARK,
		material = Enum.Material.Wood,
		parent = visualParent,
	})

	local facePart = makePart({
		name = plaqueName or "PricePlaque",
		size = Vector3.new(5.85, 1.04, 0.22),
		cframe = plaqueCF,
		color = Color3.fromRGB(32, 24, 22),
		parent = plaqueParent or visualParent,
	})

	local gui = Instance.new("SurfaceGui")
	gui.Name = "SignGui"
	gui.Face = Enum.NormalId.Front
	gui.Active = false
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 54
	gui.LightInfluence = 0
	gui.ZOffset = 0
	gui.Parent = facePart

	local frame = Instance.new("Frame")
	frame.Size = UDim2.fromScale(1, 1)
	frame.BackgroundColor3 = Color3.fromRGB(48, 30, 22)
	frame.BorderSizePixel = 0
	frame.Parent = gui

	local frameStroke = Instance.new("UIStroke")
	frameStroke.Thickness = 4
	frameStroke.Color = accentColor
	frameStroke.Parent = frame

	local sub = Instance.new("TextLabel")
	sub.Name = "Subtitle"
	sub.Size = UDim2.fromScale(0.66, 0.80)
	sub.Position = UDim2.fromScale(0.03, 0.10)
	sub.BackgroundTransparency = 1
	sub.Text = subText
	sub.TextColor3 = Color3.fromRGB(245, 242, 232)
	sub.Font = Enum.Font.FredokaOne
	sub.TextScaled = true
	sub.Parent = frame
	local ss = Instance.new("UIStroke")
	ss.Thickness = 2.4
	ss.Color = Color3.fromRGB(12, 10, 14)
	ss.Parent = sub

	local btnBox = Instance.new("TextLabel")
	btnBox.Name = "PriceButton"
	btnBox.Size = UDim2.fromScale(0.26, 0.74)
	btnBox.Position = UDim2.fromScale(0.71, 0.13)
	btnBox.BackgroundColor3 = Color3.fromRGB(78, 214, 48)
	btnBox.Text = priceText
	btnBox.TextColor3 = Color3.new(1, 1, 1)
	btnBox.Font = Enum.Font.FredokaOne
	btnBox.TextScaled = true
	btnBox.Parent = frame
	Instance.new("UICorner", btnBox).CornerRadius = UDim.new(0.28, 0)
	local bs = Instance.new("UIStroke")
	bs.Thickness = 2.5
	bs.Color = Color3.fromRGB(10, 14, 16)
	bs.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	bs.Parent = btnBox
	local bts = Instance.new("UIStroke")
	bts.Thickness = 2.2
	bts.Color = Color3.fromRGB(10, 12, 16)
	bts.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	bts.Parent = btnBox
end

function VoxelUpgradeSignBuilder.Build(opts: BuildOptions): Model
	local visual = Instance.new("Model")
	visual.Name = "VisualMesh"

	-- Rotate 180 deg around Y so local +Z of rootCF faces player/boulevard (aligned with groundedCF -Z Front)
	local rootCF = opts.groundedCF * CFrame.Angles(0, math.pi, 0)
	local isTread = opts.boardType == "Treadmill"
	local pal = THEME_PALETTES[opts.boardType]

	local boardW = if isTread then 8.8 else 7.6
	local boardBotY = 2.75

	-- 1. Stepped Stone Base Plinth (Y = 0..1.05)
	makePart({
		name = "StoneBaseFoot",
		size = Vector3.new(3.15, 0.24, 1.85),
		cframe = rootCF * CFrame.new(0, 0.12, 0),
		color = STONE_DARK,
		material = Enum.Material.Cobblestone,
		parent = visual,
	})
	makePart({
		name = "StoneBaseBody",
		size = Vector3.new(2.60, 0.68, 1.48),
		cframe = rootCF * CFrame.new(0, 0.58, 0),
		color = STONE_MID,
		material = Enum.Material.Cobblestone,
		parent = visual,
	})
	makePart({
		name = "StoneBaseCap",
		size = Vector3.new(2.25, 0.18, 1.26),
		cframe = rootCF * CFrame.new(0, 1.00, 0),
		color = STONE_LIGHT,
		parent = visual,
	})

	-- 2. Single Wooden Support Post (Y = 0.98..3.40) + rear timber brace
	makePart({
		name = "WoodPostMain",
		size = Vector3.new(1.16, 2.45, 0.88),
		cframe = rootCF * CFrame.new(0, 2.20, 0),
		color = WOOD_MAIN,
		material = Enum.Material.Wood,
		parent = visual,
	})
	makePart({
		name = "WoodPostInnerBrace",
		size = Vector3.new(1.36, 0.30, 1.04),
		cframe = rootCF * CFrame.new(0, 1.22, 0),
		color = WOOD_DARK,
		material = Enum.Material.Wood,
		parent = visual,
	})
	makePart({
		name = "WoodPostRearSpine",
		size = Vector3.new(1.08, 3.35, 0.28),
		cframe = rootCF * CFrame.new(0, 4.10, -0.48),
		color = WOOD_DARK,
		material = Enum.Material.Wood,
		parent = visual,
	})

	-- 3. 4-Plank Rustic Voxel Wooden Main Board (staggered plank ends + recessed dark gaps + bevel highlights)
	makePart({
		name = "BoardInnerCore",
		size = Vector3.new(boardW - 0.55, 3.65, 0.72),
		cframe = rootCF * CFrame.new(0, boardBotY + 1.92, -0.02),
		color = WOOD_GAP,
		parent = visual,
	})

	local plankSpecs = {
		{ idx = 1, offX = -0.14, wDelta = 0.36, col = WOOD_MID, topEdge = false },
		{ idx = 2, offX = 0.18,  wDelta = 0.10, col = WOOD_MAIN, topEdge = true },
		{ idx = 3, offX = -0.10, wDelta = 0.44, col = WOOD_MAIN, topEdge = true },
		{ idx = 4, offX = 0.08,  wDelta = -0.12, col = WOOD_HIGHLIGHT, topEdge = true },
	}
	for _, pl in ipairs(plankSpecs) do
		local py = boardBotY + 0.46 + (pl.idx - 1) * 0.96
		local pw = boardW + pl.wDelta
		makePart({
			name = "WoodPlank_" .. pl.idx,
			size = Vector3.new(pw, 0.86, 0.86),
			cframe = rootCF * CFrame.new(pl.offX, py, 0),
			color = pl.col,
			material = Enum.Material.Wood,
			parent = visual,
		})
		if pl.topEdge then
			makePart({
				name = "PlankTopRim_" .. pl.idx,
				size = Vector3.new(pw - 0.16, 0.14, 0.90),
				cframe = rootCF * CFrame.new(pl.offX, py + 0.38, 0.02),
				color = WOOD_HIGHLIGHT,
				parent = visual,
			})
		end
		-- Dark wood bolt/rivet studs + subtle function-colored trim pips on ends of middle planks
		for _, side in ipairs({ -1, 1 }) do
			local pegX = pl.offX + side * (pw * 0.5 - 0.34)
			local isAccentPeg = (pl.idx == 2 or pl.idx == 3)
			makePart({
				name = string.format("Rivet_%d_%d", pl.idx, side),
				size = Vector3.new(0.24, 0.24, 0.96),
				cframe = rootCF * CFrame.new(pegX, py, 0),
				color = if isAccentPeg then pal.accent else WOOD_DARK,
				parent = visual,
			})
		end
	end

	-- Subtle function-colored top/side inlay accent bars on the board frame (NO top icon!)
	makePart({
		name = "TopAccentTrim",
		size = Vector3.new(boardW * 0.52, 0.18, 0.52),
		cframe = rootCF * CFrame.new(0, boardBotY + 3.92, 0.02),
		color = pal.accent,
		parent = visual,
	})

	-- 4. Lush Green Voxel Moss / Leaf Accents on Board Corners & Sides
	local halfW = boardW * 0.5
	local mossClusters = {
		{ pos = Vector3.new(-halfW - 0.08, boardBotY + 3.35, 0.10), sz = Vector3.new(0.75, 0.72, 0.98), col = MOSS_BRIGHT },
		{ pos = Vector3.new(-halfW + 0.28, boardBotY + 3.72, -0.05), sz = Vector3.new(0.85, 0.48, 0.92), col = MOSS_MID },
		{ pos = Vector3.new(-halfW - 0.15, boardBotY + 1.02, 0.14), sz = Vector3.new(0.68, 0.92, 0.96), col = MOSS_MID },
		{ pos = Vector3.new(-halfW + 0.22, boardBotY + 0.42, 0.18), sz = Vector3.new(0.95, 0.52, 0.95), col = MOSS_BRIGHT },
		{ pos = Vector3.new(halfW + 0.10, boardBotY + 2.95, 0.12), sz = Vector3.new(0.72, 0.88, 0.98), col = MOSS_MID },
		{ pos = Vector3.new(halfW - 0.22, boardBotY + 3.68, -0.04), sz = Vector3.new(0.90, 0.46, 0.90), col = MOSS_BRIGHT },
		{ pos = Vector3.new(halfW + 0.08, boardBotY + 1.48, 0.08), sz = Vector3.new(0.64, 0.76, 0.95), col = MOSS_DEEP },
		{ pos = Vector3.new(-1.15, 1.05, 0.42), sz = Vector3.new(0.45, 0.36, 0.45), col = MOSS_MID },
	}
	for i, mc in ipairs(mossClusters) do
		makePart({
			name = "MossBlock_" .. i,
			size = mc.sz,
			cframe = rootCF * CFrame.new(mc.pos),
			color = mc.col,
			parent = visual,
		})
	end

	-- 5. Crisp Extruded 3D Voxel Lettering on Front Face (+Z of rootCF)
	buildVoxelWord3D(
		rootCF,
		Vector3.new(0, boardBotY + 2.86, 0.56),
		"UPGRADE",
		0.140,
		0.142,
		0.22,
		1.0,
		TEXT_WHITE,
		TEXT_WHITE_SHADOW,
		visual,
		"TopWord"
	)

	if isTread then
		buildVoxelWord3D(
			rootCF,
			Vector3.new(0, boardBotY + 1.24, 0.58),
			"TREADMILL",
			0.140,
			0.195,
			0.26,
			0.9,
			pal.main,
			pal.shadow,
			visual,
			"BottomWord"
		)
	else
		buildVoxelWord3D(
			rootCF,
			Vector3.new(0, boardBotY + 1.24, 0.58),
			"CAGE",
			0.235,
			0.235,
			0.28,
			1.2,
			pal.main,
			pal.shadow,
			visual,
			"BottomWord"
		)
	end

	-- 6. Compact Wooden Live Level & Price Plaque Mounted on Lower Post
	buildPricePlaque(opts.groundedCF, opts.subText, opts.priceText, pal.border, visual, opts.plaqueParent, opts.plaqueName)

	visual.Parent = opts.parent
	return visual
end

return VoxelUpgradeSignBuilder
