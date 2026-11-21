--!strict
-- VoxelTrailShopBuilder.luau
-- Builds the Wild Rescue 3D Voxel Trail Shop Model based on the 360-degree orthographic reference.
-- Organizes geometry cleanly into 11 sub-models (Structure, Roof, MainSign, Awning, DisplayCounter,
-- DisplayItems, Lanterns, Banners, Decorations, Plants, Foundation) with zero external mesh IDs.

local VoxelTrailShopBuilder = {}

-- Warm Stylized Voxel Color Palette
local WOOD_PRIMARY = Color3.fromRGB(196, 114, 52)
local WOOD_WARM = Color3.fromRGB(218, 136, 62)
local WOOD_MID = Color3.fromRGB(154, 86, 38)
local WOOD_DARK = Color3.fromRGB(98, 54, 28)
local WOOD_DEEP = Color3.fromRGB(62, 34, 18)

local STONE_LIGHT = Color3.fromRGB(156, 160, 170)
local STONE_MID = Color3.fromRGB(124, 128, 140)
local STONE_DARK = Color3.fromRGB(88, 92, 104)

local AWNING_RED = Color3.fromRGB(218, 52, 46)
local AWNING_RED_DARK = Color3.fromRGB(174, 34, 32)
local AWNING_CREAM = Color3.fromRGB(246, 238, 224)
local AWNING_CREAM_SHADE = Color3.fromRGB(218, 206, 188)

local BANNER_RED = Color3.fromRGB(204, 36, 42)
local BANNER_RED_DARK = Color3.fromRGB(160, 26, 32)
local BANNER_GOLD = Color3.fromRGB(248, 194, 46)

local SIGN_CREAM = Color3.fromRGB(252, 244, 224)
local SIGN_GOLD = Color3.fromRGB(255, 204, 42)
local IRON_DARK = Color3.fromRGB(52, 54, 64)
local LANTERN_GLOW = Color3.fromRGB(255, 218, 82)
local LANTERN_LIGHT_COLOR = Color3.fromRGB(255, 194, 96)

local LEAF_LIME = Color3.fromRGB(118, 214, 54)
local LEAF_MID = Color3.fromRGB(74, 174, 46)
local LEAF_DEEP = Color3.fromRGB(48, 132, 36)
local MOSS_BRIGHT = Color3.fromRGB(96, 198, 52)

local ITEM_CYAN = Color3.fromRGB(48, 224, 255)
local ITEM_GOLD = Color3.fromRGB(255, 198, 48)
local ITEM_PURPLE = Color3.fromRGB(214, 68, 255)
local ITEM_BLUE = Color3.fromRGB(68, 142, 255)

export type BuildOptions = {
	parent: Instance?,
	scale: number?,
	name: string?,
}

-- Crisp 5x7 voxel pixel bitmap font (left-to-right columns -> +X, top-to-bottom rows -> -Y)
local FONT_5X7: { [string]: { string } } = {
	T = { "#####", "..#..", "..#..", "..#..", "..#..", "..#..", "..#.." },
	R = { "####.", "#...#", "#...#", "####.", "#.#..", "#..#.", "#...#" },
	A = { ".###.", "#...#", "#...#", "#####", "#...#", "#...#", "#...#" },
	I = { "#####", "..#..", "..#..", "..#..", "..#..", "..#..", "#####" },
	L = { "#....", "#....", "#....", "#....", "#....", "#....", "#####" },
	S = { ".####", "#....", "#....", ".###.", "....#", "....#", "####." },
	H = { "#...#", "#...#", "#...#", "#####", "#...#", "#...#", "#...#" },
	O = { ".###.", "#...#", "#...#", "#...#", "#...#", "#...#", ".###." },
	P = { "####.", "#...#", "#...#", "####.", "#....", "#....", "#...." },
}

local function makePart(props: {
	name: string,
	size: Vector3,
	cframe: CFrame,
	color: Color3,
	material: Enum.Material?,
	canCollide: boolean?,
	canQuery: boolean?,
	castShadow: boolean?,
	transparency: number?,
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
	p.CanCollide = if props.canCollide ~= nil then props.canCollide else false
	p.CanQuery = if props.canQuery ~= nil then props.canQuery else false
	p.CanTouch = false
	p.CastShadow = if props.castShadow ~= nil then props.castShadow else false
	p.Transparency = props.transparency or 0
	p.Parent = props.parent
	return p
end

local function makeSubModel(name: string, parent: Instance): Model
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent
	return m
end

-- Helper to build a compact 3D voxel paw-print in local XY plane (normal = +Z, optionally double-sided)
local function buildVoxelPaw3D(
	rootCF: CFrame,
	localCF: CFrame,
	pawScale: number,
	color: Color3,
	shadowColor: Color3?,
	doubleSided: boolean,
	parent: Instance,
	prefix: string
)
	local baseCF = rootCF * localCF
	local depth = 0.20 * pawScale

	local function addPawBlock(nm: string, off: Vector3, sz: Vector3)
		makePart({
			name = prefix .. nm,
			size = sz * pawScale,
			cframe = baseCF * CFrame.new(off * pawScale),
			color = color,
			parent = parent,
		})
		if shadowColor and not doubleSided then
			makePart({
				name = prefix .. nm .. "_Shadow",
				size = (sz + Vector3.new(0.08, 0.08, 0)) * pawScale,
				cframe = baseCF * CFrame.new((off + Vector3.new(0.04, -0.05, -0.08)) * pawScale),
				color = shadowColor,
				parent = parent,
			})
		end
	end

	-- Main palm pad (chunky rounded voxel cross shape)
	local zSpan = if doubleSided then depth * 1.4 else depth
	addPawBlock("PalmMain", Vector3.new(0, -0.25, 0), Vector3.new(1.06, 0.74, zSpan))
	addPawBlock("PalmTop", Vector3.new(0, 0.06, 0), Vector3.new(0.76, 0.34, zSpan))
	addPawBlock("PalmBot", Vector3.new(0, -0.54, 0), Vector3.new(0.84, 0.24, zSpan))

	-- 4 chunky toes arcing neatly above palm
	local toes = {
		{ nm = "Toe1", pos = Vector3.new(-0.62, 0.24, 0), sz = Vector3.new(0.32, 0.42, zSpan) },
		{ nm = "Toe2", pos = Vector3.new(-0.22, 0.50, 0), sz = Vector3.new(0.34, 0.46, zSpan) },
		{ nm = "Toe3", pos = Vector3.new(0.22, 0.50, 0), sz = Vector3.new(0.34, 0.46, zSpan) },
		{ nm = "Toe4", pos = Vector3.new(0.62, 0.24, 0), sz = Vector3.new(0.32, 0.42, zSpan) },
	}
	for _, t in ipairs(toes) do
		addPawBlock(t.nm, t.pos, t.sz)
	end
end

-- Merges consecutive '#' cells per bitmap row into crisp horizontal bars for low part count
local function buildVoxelWord(
	rootCF: CFrame,
	centerLocal: Vector3,
	word: string,
	cellSize: number,
	depth: number,
	frontColor: Color3,
	outlineColor: Color3,
	parent: Instance
)
	local chars = {}
	for i = 1, #word do
		table.insert(chars, string.sub(word, i, i))
	end
	local spacingCols = 1.2
	local totalCols = #chars * 5 + math.max(0, #chars - 1) * spacingCols
	local startX = centerLocal.X - (totalCols * cellSize) * 0.5
	local startY = centerLocal.Y + (7 * cellSize) * 0.5

	for charIdx, ch in ipairs(chars) do
		local glyph = FONT_5X7[ch]
		if glyph then
			local charOffsetX = (charIdx - 1) * (5 + spacingCols) * cellSize
			for row = 1, 7 do
				local line = glyph[row]
				local col = 1
				while col <= 5 do
					if string.sub(line, col, col) == "#" then
						local runStart = col
						while col < 5 and string.sub(line, col + 1, col + 1) == "#" do
							col += 1
						end
						local runLen = col - runStart + 1
						local segW = runLen * cellSize
						local cx = startX + charOffsetX + ((runStart - 1) + runLen * 0.5) * cellSize
						local cy = startY - (row - 0.5) * cellSize

						makePart({
							name = "Glyph_" .. word .. "_" .. ch,
							size = Vector3.new(segW + 0.01, cellSize + 0.01, depth),
							cframe = rootCF * CFrame.new(cx, cy, centerLocal.Z),
							color = frontColor,
							parent = parent,
						})
						-- Crisp dark 3D drop-shadow outline block behind & slightly down
						makePart({
							name = "GlyphShadow_" .. word .. "_" .. ch,
							size = Vector3.new(segW + cellSize * 0.34, cellSize + cellSize * 0.34, depth * 0.85),
							cframe = rootCF * CFrame.new(cx + cellSize * 0.08, cy - cellSize * 0.14, centerLocal.Z - depth * 0.48),
							color = outlineColor,
							parent = parent,
						})
					end
					col += 1
				end
			end
		end
	end
end

-- Reusable Prop: Hanging Lantern
local function buildLanternModel(name: string, mountCF: CFrame, s: number, parent: Instance, withPointLight: boolean): Model
	local lan = makeSubModel(name, parent)
	-- Wall iron arm bracket (projects out to +0.55 local)
	makePart({
		name = "BracketArm",
		size = Vector3.new(0.24 * s, 0.24 * s, 1.05 * s),
		cframe = mountCF * CFrame.new(0, 0.72 * s, -0.35 * s),
		color = IRON_DARK,
		parent = lan,
	})
	makePart({
		name = "BracketPlate",
		size = Vector3.new(0.42 * s, 0.58 * s, 0.18 * s),
		cframe = mountCF * CFrame.new(0, 0.62 * s, -0.82 * s),
		color = IRON_DARK,
		parent = lan,
	})
	makePart({
		name = "HangHook",
		size = Vector3.new(0.16 * s, 0.36 * s, 0.16 * s),
		cframe = mountCF * CFrame.new(0, 0.48 * s, 0),
		color = IRON_DARK,
		parent = lan,
	})
	makePart({
		name = "CapTop",
		size = Vector3.new(0.56 * s, 0.18 * s, 0.56 * s),
		cframe = mountCF * CFrame.new(0, 0.28 * s, 0),
		color = IRON_DARK,
		parent = lan,
	})
	makePart({
		name = "CapBrim",
		size = Vector3.new(0.92 * s, 0.18 * s, 0.92 * s),
		cframe = mountCF * CFrame.new(0, 0.12 * s, 0),
		color = IRON_DARK,
		parent = lan,
	})
	local core = makePart({
		name = "GlowCore",
		size = Vector3.new(0.66 * s, 0.74 * s, 0.66 * s),
		cframe = mountCF * CFrame.new(0, -0.32 * s, 0),
		color = LANTERN_GLOW,
		material = Enum.Material.Neon,
		parent = lan,
	})
	if withPointLight then
		local pl = Instance.new("PointLight")
		pl.Name = "LanternWarmLight"
		pl.Color = LANTERN_LIGHT_COLOR
		pl.Range = 16 * s
		pl.Brightness = 1.65
		pl:SetAttribute("TrailShopLantern", true)
		pl:SetAttribute("BaseBrightness", 1.65)
		pl.Parent = core
	end
	for _, cx in { -0.34, 0.34 } do
		for _, cz in { -0.34, 0.34 } do
			makePart({
				name = "FramePost",
				size = Vector3.new(0.12 * s, 0.78 * s, 0.12 * s),
				cframe = mountCF * CFrame.new(cx * s, -0.32 * s, cz * s),
				color = IRON_DARK,
				parent = lan,
			})
		end
	end
	makePart({
		name = "BasePlate",
		size = Vector3.new(0.84 * s, 0.18 * s, 0.84 * s),
		cframe = mountCF * CFrame.new(0, -0.76 * s, 0),
		color = IRON_DARK,
		parent = lan,
	})
	makePart({
		name = "BaseFinial",
		size = Vector3.new(0.32 * s, 0.18 * s, 0.32 * s),
		cframe = mountCF * CFrame.new(0, -0.92 * s, 0),
		color = IRON_DARK,
		parent = lan,
	})
	return lan
end

-- Reusable Prop: Wooden Crate (detailed framed face & iron corner studs)
local function buildWoodenCrate(name: string, originCF: CFrame, sizeStuds: number, s: number, parent: Instance): Model
	local crate = makeSubModel(name, parent)
	local sz = sizeStuds * s
	local cCF = originCF * CFrame.new(0, sz * 0.5, 0)
	makePart({
		name = "CrateCore",
		size = Vector3.new(sz * 0.90, sz * 0.90, sz * 0.90),
		cframe = cCF,
		color = WOOD_MID,
		parent = crate,
	})
	-- Outer 12 frame edges represented crisply with top/bottom collars + 4 corner pillars
	makePart({
		name = "FrameTop",
		size = Vector3.new(sz, sz * 0.16, sz),
		cframe = cCF * CFrame.new(0, sz * 0.42, 0),
		color = WOOD_PRIMARY,
		parent = crate,
	})
	makePart({
		name = "FrameBot",
		size = Vector3.new(sz, sz * 0.16, sz),
		cframe = cCF * CFrame.new(0, -sz * 0.42, 0),
		color = WOOD_DARK,
		parent = crate,
	})
	for _, cx in { -0.42, 0.42 } do
		for _, cz in { -0.42, 0.42 } do
			makePart({
				name = "CornerPost",
				size = Vector3.new(sz * 0.17, sz * 0.98, sz * 0.17),
				cframe = cCF * CFrame.new(cx * sz, 0, cz * sz),
				color = WOOD_WARM,
				parent = crate,
			})
		end
	end
	-- Diagonal plank brace on front & back
	for _, zSide in { -0.46, 0.46 } do
		makePart({
			name = "DiagBrace",
			size = Vector3.new(sz * 0.16, sz * 0.96, sz * 0.08),
			cframe = cCF * CFrame.new(0, 0, zSide * sz) * CFrame.Angles(0, 0, math.rad(45)),
			color = WOOD_WARM,
			parent = crate,
		})
	end
	return crate
end

-- Reusable Prop: Banded Oak Barrel
local function buildWoodenBarrel(name: string, originCF: CFrame, s: number, parent: Instance): Model
	local barrel = makeSubModel(name, parent)
	local h = 2.05 * s
	local bCF = originCF * CFrame.new(0, h * 0.5, 0)
	-- Tapered octagon-style voxel stave core (flush on base Y = 0)
	makePart({
		name = "BodyMain",
		size = Vector3.new(1.48 * s, h, 1.48 * s),
		cframe = bCF,
		color = WOOD_PRIMARY,
		parent = barrel,
	})
	makePart({
		name = "BodyMidWideX",
		size = Vector3.new(1.66 * s, h * 0.60, 1.24 * s),
		cframe = bCF,
		color = WOOD_WARM,
		parent = barrel,
	})
	makePart({
		name = "BodyMidWideZ",
		size = Vector3.new(1.24 * s, h * 0.60, 1.66 * s),
		cframe = bCF,
		color = WOOD_WARM,
		parent = barrel,
	})
	makePart({
		name = "LidRecessed",
		size = Vector3.new(1.28 * s, 0.16 * s, 1.28 * s),
		cframe = bCF * CFrame.new(0, h * 0.47, 0),
		color = WOOD_DARK,
		parent = barrel,
	})
	for _, yHoop in { -0.58, 0.52 } do
		makePart({
			name = "IronHoop",
			size = Vector3.new(1.70 * s, 0.18 * s, 1.70 * s),
			cframe = bCF * CFrame.new(0, yHoop * s, 0),
			color = IRON_DARK,
			parent = barrel,
		})
	end
	return barrel
end

-- Reusable Prop: Tropical Bush cluster
local function buildBushCluster(name: string, originCF: CFrame, bushScale: number, parent: Instance): Model
	local bush = makeSubModel(name, parent)
	local bs = bushScale
	local tufts = {
		{ off = Vector3.new(0, 0.45, 0), sz = Vector3.new(1.35, 0.90, 1.35), col = LEAF_DEEP },
		{ off = Vector3.new(-0.35, 0.85, 0.25), sz = Vector3.new(0.95, 0.72, 0.95), col = LEAF_MID },
		{ off = Vector3.new(0.42, 0.72, -0.22), sz = Vector3.new(0.88, 0.65, 0.88), col = LEAF_LIME },
		{ off = Vector3.new(0.05, 1.15, 0.05), sz = Vector3.new(0.68, 0.52, 0.68), col = LEAF_LIME },
	}
	for idx, t in ipairs(tufts) do
		makePart({
			name = "BushTuft_" .. idx,
			size = t.sz * bs,
			cframe = originCF * CFrame.new(t.off * bs),
			color = t.col,
			parent = bush,
		})
	end
	return bush
end

-- Reusable Prop: Red Paw Banner (wall or hanging rod)
local function buildPawBanner(
	name: string,
	pivotCF: CFrame,
	w: number,
	h: number,
	s: number,
	doubleSided: boolean,
	withBracketRod: boolean,
	parent: Instance
): Model
	local banner = makeSubModel(name, parent)
	if withBracketRod then
		banner:SetAttribute("TrailShopBanner", true)
		banner:SetAttribute("PivotCFrame", pivotCF)
	end

	-- Hanging cloth base centered vertically below pivot
	local clothCenterY = -(h * 0.5 + 0.15) * s
	local clothCF = pivotCF * CFrame.new(0, clothCenterY, 0)

	if withBracketRod then
		local rod = makePart({
			name = "TopWoodRod",
			size = Vector3.new((w + 1.55) * s, 0.34 * s, 0.34 * s),
			cframe = pivotCF * CFrame.new(-0.48 * s, 0, 0),
			color = WOOD_DARK,
			parent = banner,
		})
		rod:SetAttribute("StaticHanger", true)
		local cleat = makePart({
			name = "WallMountCleat",
			size = Vector3.new(0.42 * s, 1.35 * s, 0.56 * s),
			cframe = pivotCF * CFrame.new(-(w * 0.5 + 0.32) * s, -0.58 * s, 0),
			color = WOOD_DARK,
			parent = banner,
		})
		cleat:SetAttribute("StaticHanger", true)
		local brace = makePart({
			name = "BracketDiag",
			size = Vector3.new(0.28 * s, 1.35 * s, 0.28 * s),
			cframe = pivotCF * CFrame.new(-(w * 0.42) * s, -0.52 * s, 0) * CFrame.Angles(0, 0, math.rad(-45)),
			color = WOOD_MID,
			parent = banner,
		})
		brace:SetAttribute("StaticHanger", true)
		for _, rx in { -w * 0.32, w * 0.32 } do
			makePart({
				name = "HangerStrap",
				size = Vector3.new(0.24 * s, 0.42 * s, 0.42 * s),
				cframe = pivotCF * CFrame.new(rx * s, -0.10 * s, 0),
				color = IRON_DARK,
				parent = banner,
			}):SetAttribute("StaticHanger", true)
		end
	else
		makePart({
			name = "WallCrossbar",
			size = Vector3.new((w + 0.55) * s, 0.28 * s, 0.28 * s),
			cframe = pivotCF,
			color = WOOD_DARK,
			parent = banner,
		})
	end

	-- Main red cloth + notched swallowtail bottom tabs
	makePart({
		name = "BannerCloth",
		size = Vector3.new(w * s, (h - 0.55) * s, 0.24 * s),
		cframe = clothCF * CFrame.new(0, 0.25 * s, 0),
		color = BANNER_RED,
		parent = banner,
	})
	makePart({
		name = "BannerTopTrim",
		size = Vector3.new((w + 0.14) * s, 0.24 * s, 0.30 * s),
		cframe = clothCF * CFrame.new(0, (h * 0.5 - 0.14) * s, 0),
		color = BANNER_RED_DARK,
		parent = banner,
	})
	-- Stepped swallowtail bottom points
	for _, bx in { -w * 0.31, w * 0.31 } do
		makePart({
			name = "ClothTail",
			size = Vector3.new((w * 0.36) * s, 0.64 * s, 0.24 * s),
			cframe = clothCF * CFrame.new(bx * s, -(h * 0.5 - 0.12) * s, 0),
			color = BANNER_RED,
			parent = banner,
		})
	end
	-- Gold studs near bottom trim
	for _, gx in { -w * 0.32, 0, w * 0.32 } do
		makePart({
			name = "GoldStud",
			size = Vector3.new(0.18 * s, 0.18 * s, 0.32 * s),
			cframe = clothCF * CFrame.new(gx * s, -(h * 0.28) * s, 0),
			color = BANNER_GOLD,
			parent = banner,
		})
	end

	-- 3D White Paw emblem in center of banner
	buildVoxelPaw3D(
		clothCF,
		CFrame.new(0, 0.18 * s, if doubleSided then 0 else 0.12 * s),
		(w / 2.25) * s,
		AWNING_CREAM,
		if doubleSided then nil else BANNER_RED_DARK,
		doubleSided,
		banner,
		"BannerPaw_"
	)
	return banner
end

function VoxelTrailShopBuilder.Build(rootCF: CFrame, opts: BuildOptions?): Model
	local o = opts or {}
	local s = o.scale or 1.0

	local root = Instance.new("Model")
	root.Name = o.name or "TrailShop"

	local mFoundation = makeSubModel("Foundation", root)
	local mStructure = makeSubModel("Structure", root)
	local mRoof = makeSubModel("Roof", root)
	local mMainSign = makeSubModel("MainSign", root)
	local mAwning = makeSubModel("Awning", root)
	local mCounter = makeSubModel("DisplayCounter", root)
	local mItems = makeSubModel("DisplayItems", root)
	local mLanterns = makeSubModel("Lanterns", root)
	local mBanners = makeSubModel("Banners", root)
	local mDecor = makeSubModel("Decorations", root)
	local mPlants = makeSubModel("Plants", root)

	-- =========================================================================
	-- 1. FOUNDATION (Stone terrace platform, perimeter bricks, 3 entrance steps)
	-- =========================================================================
	local platformCore = makePart({
		name = "PlatformCore",
		size = Vector3.new(15.6 * s, 1.15 * s, 10.4 * s),
		cframe = rootCF * CFrame.new(0, 0.575 * s, -0.35 * s),
		color = STONE_MID,
		canCollide = true,
		canQuery = true,
		castShadow = true,
		parent = mFoundation,
	})
	root.PrimaryPart = platformCore

	-- Varied stone border blocks on front flanks, left, right & back
	local stonePalette = { STONE_LIGHT, STONE_MID, STONE_DARK }
	local function addStoneBrickRow(startX: number, endX: number, zPos: number, yTop: number, depthZ: number)
		local curX = startX
		local idx = 1
		while curX < endX - 0.1 do
			local w = math.min(2.1, endX - curX)
			if endX - (curX + w) < 0.7 then
				w = endX - curX
			end
			local h = (yTop + ((idx % 2) * 0.12)) * s
			makePart({
				name = "StoneTrim_" .. idx,
				size = Vector3.new((w - 0.06) * s, h, depthZ * s),
				cframe = rootCF * CFrame.new((curX + w * 0.5) * s, h * 0.5, zPos * s),
				color = stonePalette[((idx - 1) % 3) + 1],
				canCollide = true,
				parent = mFoundation,
			})
			curX += w
			idx += 1
		end
	end
	addStoneBrickRow(-7.9, -4.4, 5.15, 1.18, 0.85)
	addStoneBrickRow(4.4, 7.9, 5.15, 1.18, 0.85)
	addStoneBrickRow(-7.9, 7.9, -5.75, 1.22, 0.85)
	for i = 0, 5 do
		local zPos = -4.9 + i * 1.92
		local col = stonePalette[(i % 3) + 1]
		for _, xSide in { -7.85, 7.85 } do
			makePart({
				name = "SideCurbStone",
				size = Vector3.new(0.85 * s, (1.16 + ((i % 2) * 0.12)) * s, 1.84 * s),
				cframe = rootCF * CFrame.new(xSide * s, 0.60 * s, zPos * s),
				color = col,
				canCollide = true,
				parent = mFoundation,
			})
		end
	end

	-- 3 Blocky Stone Entrance Steps in front (Z = +4.85..+6.45)
	local stepSpecs = {
		{ z = 5.05, d = 0.72, h = 0.96, w = 8.8 },
		{ z = 5.58, d = 0.68, h = 0.64, w = 9.0 },
		{ z = 6.10, d = 0.68, h = 0.32, w = 9.2 },
	}
	for sIdx, st in ipairs(stepSpecs) do
		local blocks = 4
		local bw = st.w / blocks
		for b = 1, blocks do
			local bx = -st.w * 0.5 + (b - 0.5) * bw
			makePart({
				name = string.format("FrontStep_%d_%d", sIdx, b),
				size = Vector3.new((bw - 0.05) * s, st.h * s, st.d * s),
				cframe = rootCF * CFrame.new(bx * s, (st.h * 0.5) * s, st.z * s),
				color = stonePalette[((sIdx + b) % 3) + 1],
				canCollide = true,
				canQuery = true,
				parent = mFoundation,
			})
		end
	end

	-- Grounded base moss tufts on HubFloor (bottom Y = 0) + terrace corner moss caps (bottom Y = 1.15)
	local mossSpecs = {
		{ pos = Vector3.new(-7.65, 0.24, 5.55), sz = Vector3.new(1.5, 0.48, 0.9) },
		{ pos = Vector3.new(-5.30, 0.20, 5.65), sz = Vector3.new(1.2, 0.40, 0.7) },
		{ pos = Vector3.new(5.50, 0.20, 5.65), sz = Vector3.new(1.3, 0.40, 0.7) },
		{ pos = Vector3.new(7.65, 0.26, 5.55), sz = Vector3.new(1.4, 0.52, 0.9) },
		{ pos = Vector3.new(-8.35, 0.22, 0.60), sz = Vector3.new(0.8, 0.44, 2.4) },
		{ pos = Vector3.new(8.35, 0.22, -0.80), sz = Vector3.new(0.8, 0.44, 2.2) },
		{ pos = Vector3.new(-2.50, 0.22, -6.20), sz = Vector3.new(2.2, 0.44, 0.8) },
		{ pos = Vector3.new(3.10, 0.22, -6.20), sz = Vector3.new(2.0, 0.44, 0.8) },
		{ pos = Vector3.new(-7.20, 1.27, 4.75), sz = Vector3.new(1.3, 0.24, 0.85) },
		{ pos = Vector3.new(-5.20, 1.27, 4.95), sz = Vector3.new(1.1, 0.24, 0.75) },
		{ pos = Vector3.new(5.40, 1.27, 4.95), sz = Vector3.new(1.1, 0.24, 0.75) },
		{ pos = Vector3.new(7.20, 1.27, 4.75), sz = Vector3.new(1.3, 0.24, 0.85) },
	}
	for i, ms in ipairs(mossSpecs) do
		makePart({
			name = "BaseMossPatch_" .. i,
			size = ms.sz * s,
			cframe = rootCF * CFrame.new(ms.pos * s),
			color = MOSS_BRIGHT,
			parent = mFoundation,
		})
	end

	-- =========================================================================
	-- 2. STRUCTURE (Floor deck, timber columns, side masonry+wood, complete back wall)
	-- =========================================================================
	-- Cozy wooden interior floor planks
	makePart({
		name = "InteriorWoodFloor",
		size = Vector3.new(10.8 * s, 0.18 * s, 7.2 * s),
		cframe = rootCF * CFrame.new(0, 1.24 * s, -0.7 * s),
		color = WOOD_MID,
		canCollide = true,
		parent = mStructure,
	})

	-- Interior recessed dark wooden backdrop wall behind counter
	for row = 0, 5 do
		makePart({
			name = "BackInteriorPlank_" .. row,
			size = Vector3.new(10.4 * s, 1.12 * s, 0.35 * s),
			cframe = rootCF * CFrame.new(0, (1.85 + row * 1.15) * s, -3.75 * s),
			color = if row % 2 == 0 then WOOD_DEEP else WOOD_DARK,
			canCollide = true,
			parent = mStructure,
		})
	end

	-- 4 Main Corner Timber Pillars + 2 Front Awning Posts
	local pillars = {
		{ x = -5.45, z = -4.05, sz = Vector3.new(0.95, 7.8, 0.95) },
		{ x = 5.45, z = -4.05, sz = Vector3.new(0.95, 7.8, 0.95) },
		{ x = -5.45, z = 2.65, sz = Vector3.new(0.95, 7.8, 0.95) },
		{ x = 5.45, z = 2.65, sz = Vector3.new(0.95, 7.8, 0.95) },
		{ x = -4.55, z = 2.85, sz = Vector3.new(0.82, 7.4, 0.82) },
		{ x = 4.55, z = 2.85, sz = Vector3.new(0.82, 7.4, 0.82) },
	}
	for idx, pil in ipairs(pillars) do
		makePart({
			name = "MainPillar_" .. idx,
			size = pil.sz * s,
			cframe = rootCF * CFrame.new(pil.x * s, (1.15 + pil.sz.Y * 0.5) * s, pil.z * s),
			color = WOOD_DARK,
			canCollide = true,
			castShadow = true,
			parent = mStructure,
		})
	end

	-- Front angled timber knee braces framing counter opening
	for _, xSide in { -1, 1 } do
		makePart({
			name = "FrontKneeBrace",
			size = Vector3.new(0.45 * s, 1.55 * s, 0.45 * s),
			cframe = rootCF * CFrame.new((xSide * 4.05) * s, 6.45 * s, 2.85 * s) * CFrame.Angles(0, 0, math.rad(xSide * 45)),
			color = WOOD_MID,
			parent = mStructure,
		})
	end

	-- Top horizontal header beams (front, back, left, right)
	makePart({
		name = "FrontHeaderBeam",
		size = Vector3.new(12.2 * s, 0.72 * s, 0.95 * s),
		cframe = rootCF * CFrame.new(0, 8.70 * s, 2.85 * s),
		color = WOOD_PRIMARY,
		canCollide = true,
		castShadow = true,
		parent = mStructure,
	})
	makePart({
		name = "BackHeaderBeam",
		size = Vector3.new(12.2 * s, 0.72 * s, 0.95 * s),
		cframe = rootCF * CFrame.new(0, 8.40 * s, -4.15 * s),
		color = WOOD_DARK,
		canCollide = true,
		castShadow = true,
		parent = mStructure,
	})
	for _, xSide in { -5.45, 5.45 } do
		makePart({
			name = "SideHeaderBeam",
			size = Vector3.new(0.88 * s, 0.72 * s, 7.6 * s),
			cframe = rootCF * CFrame.new(xSide * s, 8.55 * s, -0.65 * s),
			color = WOOD_DARK,
			canCollide = true,
			parent = mStructure,
		})
	end

	-- Left & Right Exterior Walls (Stone masonry base Y=1.15..4.6 + Warm Wood Planks Y=4.6..8.4 + Timber Ribs)
	for _, sideSign in { -1, 1 } do
		local xWall = sideSign * 5.45
		-- Staggered stone masonry blocks along lower side wall
		for row = 0, 2 do
			for col = 0, 3 do
				local bz = -3.1 + col * 1.65 + (row % 2) * 0.25
				makePart({
					name = "SideMasonryStone",
					size = Vector3.new(0.84 * s, 1.05 * s, 1.56 * s),
					cframe = rootCF * CFrame.new((xWall + sideSign * 0.08) * s, (1.72 + row * 1.10) * s, bz * s),
					color = stonePalette[((row + col) % 3) + 1],
					canCollide = true,
					parent = mStructure,
				})
			end
		end
		-- Stone belt ledge
		makePart({
			name = "SideWallLedge",
			size = Vector3.new(1.02 * s, 0.28 * s, 6.2 * s),
			cframe = rootCF * CFrame.new((xWall + sideSign * 0.12) * s, 4.70 * s, -0.65 * s),
			color = WOOD_DARK,
			parent = mStructure,
		})
		-- Layered horizontal upper wood planks
		for row = 0, 3 do
			makePart({
				name = "SideUpperPlank_" .. row,
				size = Vector3.new(0.76 * s, 0.86 * s, 5.8 * s),
				cframe = rootCF * CFrame.new(xWall * s, (5.25 + row * 0.90) * s, -0.65 * s),
				color = if row % 2 == 0 then WOOD_PRIMARY else WOOD_WARM,
				canCollide = true,
				parent = mStructure,
			})
		end
		-- Side shuttered small window detail near front-side (proud exterior face, clears interior face)
		makePart({
			name = "SideWindowFrame",
			size = Vector3.new(0.78 * s, 1.45 * s, 1.55 * s),
			cframe = rootCF * CFrame.new((xWall + sideSign * 0.16) * s, 6.0 * s, 1.35 * s),
			color = WOOD_DARK,
			parent = mStructure,
		})
		makePart({
			name = "SideWindowGlassGlow",
			size = Vector3.new(0.82 * s, 0.98 * s, 1.08 * s),
			cframe = rootCF * CFrame.new((xWall + sideSign * 0.16) * s, 6.0 * s, 1.35 * s),
			color = Color3.fromRGB(255, 196, 108),
			material = Enum.Material.Neon,
			parent = mStructure,
		})
		makePart({
			name = "SideWindowMullion",
			size = Vector3.new(0.88 * s, 1.02 * s, 0.16 * s),
			cframe = rootCF * CFrame.new((xWall + sideSign * 0.16) * s, 6.0 * s, 1.35 * s),
			color = WOOD_DARK,
			parent = mStructure,
		})
	end

	-- Complete Back Wall Exterior (-Z, layered horizontal planks + stone bottom + framed rear window + battens)
	for row = 0, 1 do
		for col = -2, 2 do
			makePart({
				name = "BackBaseStone",
				size = Vector3.new(2.05 * s, 1.18 * s, 0.92 * s),
				cframe = rootCF * CFrame.new((col * 2.08) * s, (1.76 + row * 1.22) * s, -4.18 * s),
				color = stonePalette[((row + col) % 3) + 1],
				canCollide = true,
				parent = mStructure,
			})
		end
	end
	makePart({
		name = "BackMidTimberRail",
		size = Vector3.new(11.6 * s, 0.42 * s, 1.04 * s),
		cframe = rootCF * CFrame.new(0, 3.75 * s, -4.20 * s),
		color = WOOD_DARK,
		canCollide = true,
		parent = mStructure,
	})
	for row = 0, 4 do
		makePart({
			name = "BackExteriorPlank_" .. row,
			size = Vector3.new(10.6 * s, 0.86 * s, 0.78 * s),
			cframe = rootCF * CFrame.new(0, (4.38 + row * 0.88) * s, -4.22 * s),
			color = if row % 2 == 0 then WOOD_PRIMARY else WOOD_WARM,
			canCollide = true,
			parent = mStructure,
		})
	end
	-- Vertical outer timber battens on Back Wall
	for _, bx in { -2.4, 2.4 } do
		makePart({
			name = "BackTimberBatten",
			size = Vector3.new(0.56 * s, 7.2 * s, 0.96 * s),
			cframe = rootCF * CFrame.new(bx * s, 4.95 * s, -4.22 * s),
			color = WOOD_MID,
			parent = mStructure,
		})
	end
	-- Framed Rear Window + wooden ledge & mini-brow (clear of BackInteriorPlank)
	makePart({
		name = "BackWindowFrame",
		size = Vector3.new(2.55 * s, 1.85 * s, 0.56 * s),
		cframe = rootCF * CFrame.new(0.2 * s, 5.65 * s, -4.38 * s),
		color = WOOD_DARK,
		parent = mStructure,
	})
	makePart({
		name = "BackWindowWarm",
		size = Vector3.new(1.98 * s, 1.25 * s, 0.62 * s),
		cframe = rootCF * CFrame.new(0.2 * s, 5.65 * s, -4.38 * s),
		color = Color3.fromRGB(255, 192, 98),
		material = Enum.Material.Neon,
		parent = mStructure,
	})
	makePart({
		name = "BackWindowBarV",
		size = Vector3.new(0.22 * s, 1.32 * s, 0.70 * s),
		cframe = rootCF * CFrame.new(0.2 * s, 5.65 * s, -4.38 * s),
		color = WOOD_DARK,
		parent = mStructure,
	})
	makePart({
		name = "BackWindowBarH",
		size = Vector3.new(2.04 * s, 0.22 * s, 0.70 * s),
		cframe = rootCF * CFrame.new(0.2 * s, 5.65 * s, -4.38 * s),
		color = WOOD_DARK,
		parent = mStructure,
	})
	makePart({
		name = "BackWindowSill",
		size = Vector3.new(2.90 * s, 0.28 * s, 1.28 * s),
		cframe = rootCF * CFrame.new(0.2 * s, 4.65 * s, -4.42 * s),
		color = WOOD_WARM,
		parent = mStructure,
	})

	-- =========================================================================
	-- 3. ROOF & STONE CHIMNEY (Stepped sloped wooden courses + rock eave + chimney)
	-- =========================================================================
	-- 6 stepped sloped roof courses descending cleanly from Front peak (Z=+2.9, Y=10.6) to Back eave (Z=-4.9, Y=8.8)
	local roofPlankCols = { WOOD_WARM, WOOD_PRIMARY, WOOD_WARM, WOOD_MID, WOOD_PRIMARY, WOOD_DARK }
	for stepIdx = 0, 5 do
		local t = stepIdx / 5
		local rz = 2.65 - stepIdx * 1.48
		local ry = 10.65 - t * 1.85
		local rw = if stepIdx == 0 then 12.6 else 13.0 - (stepIdx % 2) * 0.25
		makePart({
			name = "RoofPlankCourse_" .. (stepIdx + 1),
			size = Vector3.new(rw * s, 0.48 * s, 1.68 * s),
			cframe = rootCF * CFrame.new(0, ry * s, rz * s),
			color = roofPlankCols[stepIdx + 1],
			canCollide = true,
			castShadow = true,
			parent = mRoof,
		})
	end
	-- Stepped side gable rafters & front-right decorative roof stones
	for _, xSide in { -6.18, 6.18 } do
		makePart({
			name = "SideRoofTrimBeam",
			size = Vector3.new(0.56 * s, 0.56 * s, 8.6 * s),
			cframe = rootCF * CFrame.new(xSide * s, 9.62 * s, -1.05 * s) * CFrame.Angles(math.rad(-13.5), 0, 0),
			color = WOOD_DARK,
			parent = mRoof,
		})
	end
	makePart({
		name = "FrontRightRoofStone1",
		size = Vector3.new(1.25 * s, 0.92 * s, 1.25 * s),
		cframe = rootCF * CFrame.new(5.10 * s, 10.72 * s, 2.25 * s),
		color = STONE_LIGHT,
		parent = mRoof,
	})
	makePart({
		name = "FrontRightRoofStone2",
		size = Vector3.new(0.95 * s, 0.65 * s, 0.95 * s),
		cframe = rootCF * CFrame.new(5.85 * s, 10.35 * s, 2.60 * s),
		color = STONE_MID,
		parent = mRoof,
	})

	-- Iconic Stepped Stone Chimney on Back-Left (-X, -Z)
	local chimX, chimZ = -4.15, -2.55
	local chimCourses = {
		{ y = 9.8, sz = Vector3.new(2.25, 1.6, 2.25), col = STONE_DARK },
		{ y = 11.2, sz = Vector3.new(2.15, 1.3, 2.15), col = STONE_MID },
		{ y = 12.4, sz = Vector3.new(2.08, 1.2, 2.08), col = STONE_LIGHT },
		{ y = 13.45, sz = Vector3.new(2.04, 1.0, 2.04), col = STONE_MID },
		{ y = 14.15, sz = Vector3.new(2.58, 0.48, 2.58), col = STONE_LIGHT },
	}
	for idx, ch in ipairs(chimCourses) do
		makePart({
			name = "ChimneyBlock_" .. idx,
			size = ch.sz * s,
			cframe = rootCF * CFrame.new(chimX * s, ch.y * s, chimZ * s),
			color = ch.col,
			canCollide = true,
			castShadow = true,
			parent = mRoof,
		})
	end
	-- Dark recessed chimney flue + corner cap bricks
	makePart({
		name = "ChimneyFlueTop",
		size = Vector3.new(1.32 * s, 0.14 * s, 1.32 * s),
		cframe = rootCF * CFrame.new(chimX * s, 14.42 * s, chimZ * s),
		color = Color3.fromRGB(32, 34, 40),
		parent = mRoof,
	})
	for _, cx in { -0.88, 0.88 } do
		for _, cz in { -0.88, 0.88 } do
			makePart({
				name = "ChimneyCapCorner",
				size = Vector3.new(0.46 * s, 0.36 * s, 0.46 * s),
				cframe = rootCF * CFrame.new((chimX + cx) * s, 14.54 * s, (chimZ + cz) * s),
				color = STONE_MID,
				parent = mRoof,
			})
		end
	end

	-- =========================================================================
	-- 4. MAIN SIGN ("TRAIL SHOP" 3D Voxel Lettering + White Paw Emblem)
	-- =========================================================================
	local signZ = 3.68
	-- Dark wood perimeter backing frame
	makePart({
		name = "SignBackingFrame",
		size = Vector3.new(12.9 * s, 4.45 * s, 0.56 * s),
		cframe = rootCF * CFrame.new(0, 11.15 * s, (signZ - 0.12) * s),
		color = WOOD_DARK,
		castShadow = true,
		parent = mMainSign,
	})
	-- Irregular stepped horizontal rough-cut signboard planks matching reference
	local signPlanks = {
		{ y = 12.78, w = 10.6, x = 0.25, h = 0.92, col = WOOD_WARM },
		{ y = 11.75, w = 13.3, x = -0.05, h = 0.96, col = WOOD_PRIMARY },
		{ y = 10.72, w = 13.7, x = 0.05, h = 0.96, col = WOOD_WARM },
		{ y = 9.72, w = 12.6, x = -0.10, h = 0.92, col = WOOD_PRIMARY },
	}
	for i, sp in ipairs(signPlanks) do
		makePart({
			name = "SignPlank_" .. i,
			size = Vector3.new(sp.w * s, sp.h * s, 0.62 * s),
			cframe = rootCF * CFrame.new(sp.x * s, sp.y * s, signZ * s),
			color = sp.col,
			castShadow = true,
			parent = mMainSign,
		})
	end
	-- Top & bottom dark trim ledges on signboard
	makePart({
		name = "SignBottomRim",
		size = Vector3.new(13.2 * s, 0.34 * s, 0.82 * s),
		cframe = rootCF * CFrame.new(0, 9.15 * s, signZ * s),
		color = WOOD_DARK,
		parent = mMainSign,
	})
	-- 3D White Paw Print on left side of Signboard
	buildVoxelPaw3D(
		rootCF,
		CFrame.new(-4.35 * s, 11.12 * s, (signZ + 0.42) * s),
		1.25 * s,
		SIGN_CREAM,
		WOOD_DEEP,
		false,
		mMainSign,
		"MainSignPaw_"
	)
	-- True 3D Voxel Words ("TRAIL" Cream-White top, "SHOP" Golden-Yellow bottom)
	buildVoxelWord(rootCF, Vector3.new(1.15 * s, 12.16 * s, (signZ + 0.44) * s), "TRAIL", 0.24 * s, 0.32 * s, SIGN_CREAM, WOOD_DEEP, mMainSign)
	buildVoxelWord(rootCF, Vector3.new(1.15 * s, 10.16 * s, (signZ + 0.44) * s), "SHOP", 0.27 * s, 0.32 * s, SIGN_GOLD, WOOD_DEEP, mMainSign)

	-- =========================================================================
	-- 5. SHOP AWNING (9 Alternating Red & Cream-White Protruding Stripes + Folded Valance)
	-- =========================================================================
	local numStripes = 9
	local awningWidth = 11.2
	local stripeW = awningWidth / numStripes
	for i = 1, numStripes do
		local sx = -awningWidth * 0.5 + (i - 0.5) * stripeW
		local isRed = (i % 2 == 1)
		local topCol = if isRed then AWNING_RED else AWNING_CREAM
		local foldCol = if isRed then AWNING_RED_DARK else AWNING_CREAM_SHADE

		-- Main sloped canopy plank
		makePart({
			name = "AwningStripe_" .. i,
			size = Vector3.new(stripeW * s, 0.34 * s, 3.05 * s),
			cframe = rootCF * CFrame.new(sx * s, 7.82 * s, 4.30 * s) * CFrame.Angles(math.rad(25), 0, 0),
			color = topCol,
			castShadow = true,
			parent = mAwning,
		})
		-- Blocky vertical folded front valance
		makePart({
			name = "AwningValance_" .. i,
			size = Vector3.new(stripeW * s, 0.56 * s, 0.32 * s),
			cframe = rootCF * CFrame.new(sx * s, 6.96 * s, 5.66 * s),
			color = foldCol,
			parent = mAwning,
		})
		-- Rounded blocky hem tip
		makePart({
			name = "AwningHem_" .. i,
			size = Vector3.new((stripeW - 0.16) * s, 0.18 * s, 0.32 * s),
			cframe = rootCF * CFrame.new(sx * s, 6.62 * s, 5.66 * s),
			color = foldCol,
			parent = mAwning,
		})
	end
	-- Dark wooden awning end rafters & mounting bar
	makePart({
		name = "AwningTopBar",
		size = Vector3.new(11.6 * s, 0.34 * s, 0.42 * s),
		cframe = rootCF * CFrame.new(0, 8.48 * s, 2.98 * s),
		color = WOOD_DARK,
		parent = mAwning,
	})
	for _, xSide in { -5.70, 5.70 } do
		makePart({
			name = "AwningSideRafter",
			size = Vector3.new(0.24 * s, 0.38 * s, 3.05 * s),
			cframe = rootCF * CFrame.new(xSide * s, 7.72 * s, 4.28 * s) * CFrame.Angles(math.rad(25), 0, 0),
			color = WOOD_DARK,
			parent = mAwning,
		})
	end

	-- =========================================================================
	-- 6. DISPLAY COUNTER & INTERIOR SHELF
	-- =========================================================================
	-- Counter tabletop (overhanging warm wood slab + interactive TrailShopPrompt)
	local counterTop = makePart({
		name = "CounterTabletop",
		size = Vector3.new(7.8 * s, 0.32 * s, 1.95 * s),
		cframe = rootCF * CFrame.new(0, 3.32 * s, 2.25 * s),
		color = WOOD_WARM,
		canCollide = true,
		castShadow = true,
		parent = mCounter,
	})
	local shopPrompt = Instance.new("ProximityPrompt")
	shopPrompt.Name = "TrailShopPrompt"
	shopPrompt.ActionText = "Open Trail Shop"
	shopPrompt.ObjectText = "Trail Shop"
	shopPrompt.KeyboardKeyCode = Enum.KeyCode.E
	shopPrompt.HoldDuration = 0
	shopPrompt.MaxActivationDistance = 12
	shopPrompt.RequiresLineOfSight = false
	shopPrompt.UIOffset = Vector2.new(0, 12)
	shopPrompt.Parent = counterTop
	makePart({
		name = "CounterApron",
		size = Vector3.new(7.2 * s, 0.36 * s, 1.55 * s),
		cframe = rootCF * CFrame.new(0, 3.00 * s, 2.25 * s),
		color = WOOD_DARK,
		canCollide = true,
		parent = mCounter,
	})
	makePart({
		name = "CounterLowerShelf",
		size = Vector3.new(7.0 * s, 0.22 * s, 1.45 * s),
		cframe = rootCF * CFrame.new(0, 1.95 * s, 2.25 * s),
		color = WOOD_MID,
		canCollide = true,
		parent = mCounter,
	})
	for _, lx in { -3.35, 0, 3.35 } do
		for _, lz in { 1.60, 2.90 } do
			makePart({
				name = "CounterLeg",
				size = Vector3.new(0.36 * s, 1.92 * s, 0.36 * s),
				cframe = rootCF * CFrame.new(lx * s, 2.20 * s, lz * s),
				color = WOOD_DARK,
				parent = mCounter,
			})
		end
	end
	-- Interior rear wooden display shelf behind counter
	makePart({
		name = "InteriorBackShelf",
		size = Vector3.new(6.8 * s, 0.24 * s, 0.95 * s),
		cframe = rootCF * CFrame.new(0, 4.15 * s, -3.15 * s),
		color = WOOD_PRIMARY,
		parent = mCounter,
	})
	for _, bx in { -2.8, 2.8 } do
		makePart({
			name = "BackShelfBracket",
			size = Vector3.new(0.28 * s, 0.65 * s, 0.72 * s),
			cframe = rootCF * CFrame.new(bx * s, 3.72 * s, -3.25 * s),
			color = WOOD_DARK,
			parent = mCounter,
		})
	end

	-- =========================================================================
	-- 7. DISPLAY ITEMS (Glowing Colorful Voxel Trail Artifacts on Counter + Shelf)
	-- =========================================================================
	-- Item 1 (Far Left): Violet Glowing Canister
	do
		local it = makeSubModel("TrailArtifact_VioletOrb", mItems)
		local pCF = rootCF * CFrame.new(-2.95 * s, 3.48 * s, 2.30 * s)
		makePart({ name = "Pedestal", size = Vector3.new(0.88, 0.22, 0.88) * s, cframe = pCF * CFrame.new(0, 0.11 * s, 0), color = WOOD_DARK, parent = it })
		local core = makePart({ name = "GlowCore", size = Vector3.new(0.66, 0.64, 0.66) * s, cframe = pCF * CFrame.new(0, 0.54 * s, 0), color = ITEM_PURPLE, material = Enum.Material.Neon, parent = it })
		core:SetAttribute("TrailShopPulse", true)
		makePart({ name = "CapRim", size = Vector3.new(0.76, 0.16, 0.76) * s, cframe = pCF * CFrame.new(0, 0.90 * s, 0), color = BANNER_GOLD, parent = it })
	end

	-- Item 2 (Center-Left): Tall Cyan Trail Crest Ring (Hero item from reference!)
	do
		local it = makeSubModel("TrailArtifact_CyanCore", mItems)
		local pCF = rootCF * CFrame.new(-1.45 * s, 3.48 * s, 2.28 * s)
		makePart({ name = "Pedestal", size = Vector3.new(1.06, 0.24, 0.92) * s, cframe = pCF * CFrame.new(0, 0.12 * s, 0), color = WOOD_DARK, parent = it })
		local core = makePart({ name = "GlowCore", size = Vector3.new(0.96, 1.08, 0.44) * s, cframe = pCF * CFrame.new(0, 0.78 * s, 0), color = ITEM_CYAN, material = Enum.Material.Neon, parent = it })
		core:SetAttribute("TrailShopPulse", true)
		local jewel = makePart({ name = "CenterJewel", size = Vector3.new(0.42, 0.42, 0.54) * s, cframe = pCF * CFrame.new(0, 0.78 * s, 0), color = Color3.new(1, 1, 1), material = Enum.Material.Neon, parent = it })
		jewel:SetAttribute("TrailShopPulse", true)
		makePart({ name = "TopCrown", size = Vector3.new(0.68, 0.20, 0.52) * s, cframe = pCF * CFrame.new(0, 1.40 * s, 0), color = ITEM_BLUE, parent = it })
		local pe = Instance.new("ParticleEmitter")
		pe.Rate = 3
		pe.Lifetime = NumberRange.new(0.9, 1.5)
		pe.Speed = NumberRange.new(0.5, 1.1)
		pe.Size = NumberSequence.new(0.16, 0)
		pe.Color = ColorSequence.new(ITEM_CYAN)
		pe.LightEmission = 0.8
		pe.Parent = core
	end

	-- Item 3 (Center): Tall Golden-Orange Solar Crest Ring (Hero item from reference!)
	do
		local it = makeSubModel("TrailArtifact_SolarCore", mItems)
		local pCF = rootCF * CFrame.new(0.05 * s, 3.48 * s, 2.28 * s)
		makePart({ name = "Pedestal", size = Vector3.new(1.06, 0.24, 0.92) * s, cframe = pCF * CFrame.new(0, 0.12 * s, 0), color = WOOD_DARK, parent = it })
		local core = makePart({ name = "GlowCore", size = Vector3.new(0.96, 1.12, 0.44) * s, cframe = pCF * CFrame.new(0, 0.80 * s, 0), color = ITEM_GOLD, material = Enum.Material.Neon, parent = it })
		core:SetAttribute("TrailShopPulse", true)
		local sun = makePart({ name = "CenterSun", size = Vector3.new(0.42, 0.42, 0.54) * s, cframe = pCF * CFrame.new(0, 0.80 * s, 0), color = Color3.fromRGB(255, 250, 210), material = Enum.Material.Neon, parent = it })
		sun:SetAttribute("TrailShopPulse", true)
		makePart({ name = "TopCrown", size = Vector3.new(0.68, 0.20, 0.52) * s, cframe = pCF * CFrame.new(0, 1.44 * s, 0), color = WOOD_WARM, parent = it })
		local pe = Instance.new("ParticleEmitter")
		pe.Rate = 3
		pe.Lifetime = NumberRange.new(0.9, 1.5)
		pe.Speed = NumberRange.new(0.5, 1.1)
		pe.Size = NumberSequence.new(0.16, 0)
		pe.Color = ColorSequence.new(ITEM_GOLD)
		pe.LightEmission = 0.8
		pe.Parent = core
	end

	-- Item 4 (Center-Right): Radiant Magenta Amethyst Cluster
	do
		local it = makeSubModel("TrailArtifact_AmethystCrystal", mItems)
		local pCF = rootCF * CFrame.new(1.55 * s, 3.48 * s, 2.30 * s)
		makePart({ name = "TrayBase", size = Vector3.new(0.98, 0.20, 0.86) * s, cframe = pCF * CFrame.new(0, 0.10 * s, 0), color = STONE_DARK, parent = it })
		local core = makePart({ name = "CrystalMain", size = Vector3.new(0.54, 0.86, 0.54) * s, cframe = pCF * CFrame.new(0, 0.60 * s, 0), color = ITEM_PURPLE, material = Enum.Material.Neon, parent = it })
		core:SetAttribute("TrailShopPulse", true)
		makePart({ name = "CrystalSideL", size = Vector3.new(0.32, 0.56, 0.34) * s, cframe = pCF * CFrame.new(-0.28 * s, 0.44 * s, 0) * CFrame.Angles(0, 0, math.rad(16)), color = Color3.fromRGB(244, 128, 255), material = Enum.Material.Neon, parent = it })
		makePart({ name = "CrystalSideR", size = Vector3.new(0.30, 0.48, 0.32) * s, cframe = pCF * CFrame.new(0.28 * s, 0.40 * s, 0) * CFrame.Angles(0, 0, math.rad(-18)), color = ITEM_PURPLE, material = Enum.Material.Neon, parent = it })
	end

	-- Item 5 (Far Right): Azure Blue Trail Jar
	do
		local it = makeSubModel("TrailArtifact_AzureJar", mItems)
		local pCF = rootCF * CFrame.new(2.95 * s, 3.48 * s, 2.30 * s)
		makePart({ name = "Coaster", size = Vector3.new(0.86, 0.18, 0.86) * s, cframe = pCF * CFrame.new(0, 0.09 * s, 0), color = WOOD_DARK, parent = it })
		local core = makePart({ name = "GlowJar", size = Vector3.new(0.64, 0.68, 0.64) * s, cframe = pCF * CFrame.new(0, 0.52 * s, 0), color = ITEM_BLUE, material = Enum.Material.Neon, parent = it })
		core:SetAttribute("TrailShopPulse", true)
		makePart({ name = "JarRim", size = Vector3.new(0.76, 0.16, 0.76) * s, cframe = pCF * CFrame.new(0, 0.88 * s, 0), color = ITEM_CYAN, parent = it })
	end

	-- Small interior shelf glowing trail vials (adds rich shop interior depth!)
	for i, col in ipairs({ ITEM_CYAN, ITEM_GOLD, ITEM_PURPLE, ITEM_BLUE }) do
		local sx = -2.1 + (i - 1) * 1.4
		local sm = makeSubModel("InteriorShelfVial_" .. i, mItems)
		makePart({
			name = "VialGlass",
			size = Vector3.new(0.46, 0.64, 0.46) * s,
			cframe = rootCF * CFrame.new(sx * s, 4.58 * s, -3.12 * s),
			color = col,
			material = Enum.Material.Neon,
			parent = sm,
		})
		makePart({
			name = "VialCork",
			size = Vector3.new(0.32, 0.18, 0.32) * s,
			cframe = rootCF * CFrame.new(sx * s, 4.98 * s, -3.12 * s),
			color = WOOD_WARM,
			parent = sm,
		})
	end

	-- =========================================================================
	-- 8. LANTERNS (2 Front Hanging Lanterns + 2 Exterior Side Wall Lanterns)
	-- =========================================================================
	buildLanternModel("HangingLantern_Left", rootCF * CFrame.new(-4.65 * s, 6.15 * s, 4.05 * s), 1.0 * s, mLanterns, true)
	buildLanternModel("HangingLantern_Right", rootCF * CFrame.new(4.65 * s, 6.15 * s, 4.05 * s), 1.0 * s, mLanterns, true)
	buildLanternModel("SideLantern_Left", rootCF * CFrame.new(-6.45 * s, 5.20 * s, 2.55 * s) * CFrame.Angles(0, math.rad(-90), 0), 0.88 * s, mLanterns, false)
	buildLanternModel("SideLantern_Right", rootCF * CFrame.new(6.45 * s, 5.20 * s, 2.55 * s) * CFrame.Angles(0, math.rad(90), 0), 0.88 * s, mLanterns, false)

	-- =========================================================================
	-- 9. BANNERS (Prominent Protruding Right Paw Banner + Left & Right Side Wall Banners)
	-- =========================================================================
	buildPawBanner(
		"MainHangingPawBanner",
		rootCF * CFrame.new(7.45 * s, 9.65 * s, 3.55 * s),
		2.35,
		3.85,
		s,
		true,
		true,
		mBanners
	)
	buildPawBanner(
		"SidePawBanner_Left",
		rootCF * CFrame.new(-6.12 * s, 7.95 * s, -0.55 * s) * CFrame.Angles(0, math.rad(-90), 0),
		2.15,
		3.40,
		s,
		false,
		false,
		mBanners
	)
	buildPawBanner(
		"SidePawBanner_Right",
		rootCF * CFrame.new(6.12 * s, 7.95 * s, -0.55 * s) * CFrame.Angles(0, math.rad(90), 0),
		2.15,
		3.40,
		s,
		false,
		false,
		mBanners
	)

	-- =========================================================================
	-- 10. DECORATIONS (Wooden Paw Sign, Side Fence, Crates, Barrels)
	-- =========================================================================
	-- Freestanding Front-Left Wooden Paw Signboard
	do
		local sign = makeSubModel("WoodenPawSign_FrontLeft", mDecor)
		local sgCF = rootCF * CFrame.new(-6.25 * s, 1.15 * s, 4.45 * s) * CFrame.Angles(0, math.rad(14), 0)
		for _, lx in { -0.82, 0.82 } do
			makePart({
				name = "EaselPost",
				size = Vector3.new(0.26 * s, 2.55 * s, 0.28 * s),
				cframe = sgCF * CFrame.new(lx * s, 1.28 * s, 0),
				color = WOOD_DARK,
				parent = sign,
			})
		end
		makePart({
			name = "BoardBack",
			size = Vector3.new(2.25 * s, 1.72 * s, 0.24 * s),
			cframe = sgCF * CFrame.new(0, 1.78 * s, 0.04 * s),
			color = WOOD_PRIMARY,
			parent = sign,
		})
		makePart({
			name = "BoardTopBar",
			size = Vector3.new(2.42 * s, 0.24 * s, 0.34 * s),
			cframe = sgCF * CFrame.new(0, 2.58 * s, 0.04 * s),
			color = WOOD_DARK,
			parent = sign,
		})
		makePart({
			name = "BoardBotBar",
			size = Vector3.new(2.42 * s, 0.24 * s, 0.34 * s),
			cframe = sgCF * CFrame.new(0, 0.96 * s, 0.04 * s),
			color = WOOD_DARK,
			parent = sign,
		})
		buildVoxelPaw3D(sgCF, CFrame.new(0, 1.78 * s, 0.18 * s), 0.78 * s, SIGN_CREAM, WOOD_DEEP, false, sign, "SmallSignPaw_")
	end

	-- Left Side Fence along Terrace Rim
	do
		local fence = makeSubModel("SideFence_Left", mDecor)
		local fencePostZ = { -3.8, -1.6, 0.6, 2.8 }
		for i, fz in ipairs(fencePostZ) do
			makePart({
				name = "FencePost_" .. i,
				size = Vector3.new(0.38 * s, 2.05 * s, 0.38 * s),
				cframe = rootCF * CFrame.new(-7.40 * s, 2.18 * s, fz * s),
				color = WOOD_DARK,
				parent = fence,
			})
		end
		for _, ry in { 1.85, 2.68 } do
			makePart({
				name = "FenceRail",
				size = Vector3.new(0.24 * s, 0.28 * s, 6.9 * s),
				cframe = rootCF * CFrame.new(-7.40 * s, ry * s, -0.5 * s),
				color = WOOD_PRIMARY,
				parent = fence,
			})
		end
	end

	-- Front-Left Crate + Mini Trail Trinket Box on top
	local flCrateCF = rootCF * CFrame.new(-4.65 * s, 1.15 * s, 3.85 * s)
	buildWoodenCrate("WoodenCrate_FrontLeft", flCrateCF, 1.55, s, mDecor)
	do
		local box = makeSubModel("TrinketBox_OnCrate", mDecor)
		local bxCF = flCrateCF * CFrame.new(0, 1.80 * s, 0)
		makePart({ name = "BoxBase", size = Vector3.new(0.92, 0.56, 0.72) * s, cframe = bxCF, color = AWNING_RED, parent = box })
		makePart({ name = "BoxGoldTrim", size = Vector3.new(0.98, 0.16, 0.78) * s, cframe = bxCF * CFrame.new(0, 0.18 * s, 0), color = BANNER_GOLD, parent = box })
		makePart({ name = "BoxLock", size = Vector3.new(0.22, 0.24, 0.14) * s, cframe = bxCF * CFrame.new(0, 0.05 * s, 0.38 * s), color = BANNER_GOLD, parent = box })
	end

	-- Front-Right Barrel + Side/Back Crates & Barrels (for 360 completion)
	buildWoodenBarrel("WoodenBarrel_FrontRight", rootCF * CFrame.new(4.85 * s, 1.15 * s, 3.85 * s), s, mDecor)
	buildWoodenCrate("WoodenCrate_BackLeft", rootCF * CFrame.new(-6.55 * s, 1.15 * s, -4.45 * s), 1.45, s, mDecor)
	buildWoodenBarrel("WoodenBarrel_BackRight", rootCF * CFrame.new(6.45 * s, 1.15 * s, -4.35 * s), s, mDecor)
	buildWoodenCrate("WoodenCrate_SideRight", rootCF * CFrame.new(6.65 * s, 1.15 * s, 1.20 * s), 1.35, s, mDecor)

	-- =========================================================================
	-- 11. PLANTS (Iconic Back-Left Palm Tree, Tropical Bushes, Roof Leaves & Vines)
	-- =========================================================================
	do
		local palm = makeSubModel("TropicalPalm_BackLeft", mPlants)
		-- Curved stepped blocky palm trunk emerging rear-left & leaning left
		local trunkSegs = {
			{ pos = Vector3.new(-6.20, 2.2, -3.90), sz = Vector3.new(1.15, 2.2, 1.15), col = WOOD_MID },
			{ pos = Vector3.new(-6.45, 4.3, -3.85), sz = Vector3.new(1.10, 2.2, 1.10), col = WOOD_DARK },
			{ pos = Vector3.new(-6.75, 6.4, -3.75), sz = Vector3.new(1.05, 2.2, 1.05), col = WOOD_MID },
			{ pos = Vector3.new(-7.10, 8.5, -3.60), sz = Vector3.new(1.00, 2.2, 1.00), col = WOOD_DARK },
			{ pos = Vector3.new(-7.45, 10.6, -3.45), sz = Vector3.new(0.95, 2.2, 0.95), col = WOOD_MID },
			{ pos = Vector3.new(-7.70, 12.4, -3.25), sz = Vector3.new(1.05, 1.6, 1.05), col = WOOD_DARK },
		}
		for i, ts in ipairs(trunkSegs) do
			makePart({
				name = "PalmTrunk_" .. i,
				size = ts.sz * s,
				cframe = rootCF * CFrame.new(ts.pos * s),
				color = ts.col,
				parent = palm,
			})
		end

		-- Crown of 6 chunky layered blocky palm fronds arching outward around the crown
		local crownOrigin = rootCF * CFrame.new(-7.75 * s, 13.15 * s, -3.20 * s)
		local frondAngles = { 165, 205, 245, 290, 340, 25 }
		for fIdx, yawDeg in ipairs(frondAngles) do
			local fCF = crownOrigin * CFrame.Angles(0, math.rad(yawDeg), 0)
			-- Inner leaf segment (bright lime)
			makePart({
				name = "PalmFrondBase_" .. fIdx,
				size = Vector3.new(1.65 * s, 0.56 * s, 2.35 * s),
				cframe = fCF * CFrame.new(0, 0.45 * s, 1.25 * s) * CFrame.Angles(math.rad(-14), 0, 0),
				color = LEAF_LIME,
				parent = palm,
			})
			-- Mid drooping arch segment (mid emerald)
			makePart({
				name = "PalmFrondMid_" .. fIdx,
				size = Vector3.new(1.42 * s, 0.52 * s, 2.25 * s),
				cframe = fCF * CFrame.new(0, -0.05 * s, 3.10 * s) * CFrame.Angles(math.rad(22), 0, 0),
				color = if fIdx % 2 == 0 then LEAF_MID else LEAF_LIME,
				parent = palm,
			})
			-- Tip segment pointing down
			makePart({
				name = "PalmFrondTip_" .. fIdx,
				size = Vector3.new(1.08 * s, 0.48 * s, 1.45 * s),
				cframe = fCF * CFrame.new(0, -0.95 * s, 4.45 * s) * CFrame.Angles(math.rad(48), 0, 0),
				color = LEAF_DEEP,
				parent = palm,
			})
		end
		-- Crown cap cluster
		makePart({
			name = "PalmCrownCap",
			size = Vector3.new(2.2 * s, 1.1 * s, 2.2 * s),
			cframe = crownOrigin * CFrame.new(0, 0.55 * s, 0),
			color = LEAF_LIME,
			parent = palm,
		})
	end

	-- Surrounding Tropical Bushes & Terrace Tufts
	buildBushCluster("TropicalBush_FrontRight", rootCF * CFrame.new(6.75 * s, 1.15 * s, 3.95 * s), 1.25 * s, mPlants)
	buildBushCluster("TropicalBush_BackLeft", rootCF * CFrame.new(-4.85 * s, 1.15 * s, -4.95 * s), 1.15 * s, mPlants)
	buildBushCluster("TropicalBush_BackRight", rootCF * CFrame.new(4.95 * s, 1.15 * s, -4.95 * s), 1.20 * s, mPlants)
	buildBushCluster("TropicalBush_FrontLeftBack", rootCF * CFrame.new(-6.65 * s, 1.15 * s, 1.45 * s), 1.05 * s, mPlants)

	-- Lush Roof Leaves & Hanging Vines around Roof Edges
	do
		local roofPlants = makeSubModel("RoofGreenery", mPlants)
		local roofClusters = {
			{ pos = Vector3.new(5.35, 11.45, 0.20), sz = Vector3.new(2.1, 1.25, 2.2), col = LEAF_LIME },
			{ pos = Vector3.new(6.10, 10.65, 1.20), sz = Vector3.new(1.4, 1.10, 1.5), col = LEAF_MID },
			{ pos = Vector3.new(-5.25, 10.55, -2.85), sz = Vector3.new(2.0, 1.15, 2.0), col = LEAF_MID },
			{ pos = Vector3.new(-3.20, 9.75, -4.45), sz = Vector3.new(1.8, 0.95, 1.3), col = LEAF_LIME },
			{ pos = Vector3.new(4.85, 9.65, -4.25), sz = Vector3.new(1.7, 0.90, 1.4), col = LEAF_DEEP },
		}
		for i, rc in ipairs(roofClusters) do
			makePart({
				name = "RoofFoliage_" .. i,
				size = rc.sz * s,
				cframe = rootCF * CFrame.new(rc.pos * s),
				color = rc.col,
				parent = roofPlants,
			})
		end
	end

	-- Hanging Side Wall Vines
	for _, sideSign in { -1, 1 } do
		local vModel = makeSubModel(if sideSign < 0 then "WallVines_Left" else "WallVines_Right", mPlants)
		for vIdx = 1, 3 do
			local vz = -2.8 + (vIdx - 1) * 1.9
			local vh = 1.6 + (vIdx % 2) * 0.9
			makePart({
				name = "HangingVine_" .. vIdx,
				size = Vector3.new(0.28 * s, vh * s, 0.42 * s),
				cframe = rootCF * CFrame.new((sideSign * 5.98) * s, (8.3 - vh * 0.5) * s, vz * s),
				color = if vIdx % 2 == 0 then LEAF_LIME else LEAF_MID,
				parent = vModel,
			})
		end
	end

	if o.parent then
		root.Parent = o.parent
	end
	return root
end

return VoxelTrailShopBuilder
