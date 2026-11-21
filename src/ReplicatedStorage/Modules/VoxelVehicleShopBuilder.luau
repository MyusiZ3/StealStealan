--!strict
-- VoxelVehicleShopBuilder.luau
-- Builds the Wild Rescue 3D Voxel Vehicle Shop Model matching the 360-degree racing-garage reference.
-- Organizes all geometry into the 17 required sub-models under root "VehicleShop":
--   Structure, Foundation, Roof, MainSign, DecorativeCar, Gears, RacingFlags,
--   Awning, GarageInterior, DisplayPlatforms, DisplayVehicles (RedVehicle, BlueVehicle, YellowVehicle),
--   Lanterns, Banners, Decorations, Tires, Props, Plants.

local VoxelVehicleShopBuilder = {}

-- Warm Racing Dealership Voxel Palette
local WOOD_PRIMARY = Color3.fromRGB(196, 114, 52)
local WOOD_WARM = Color3.fromRGB(218, 136, 62)
local WOOD_MID = Color3.fromRGB(154, 86, 38)
local WOOD_DARK = Color3.fromRGB(98, 54, 28)
local WOOD_DEEP = Color3.fromRGB(62, 34, 18)

local STONE_LIGHT = Color3.fromRGB(156, 160, 170)
local STONE_MID = Color3.fromRGB(122, 126, 138)
local STONE_DARK = Color3.fromRGB(74, 78, 92)
local STONE_SLATE = Color3.fromRGB(50, 54, 66)

local AWNING_RED = Color3.fromRGB(218, 52, 46)
local AWNING_RED_DARK = Color3.fromRGB(174, 34, 32)
local AWNING_CREAM = Color3.fromRGB(246, 238, 224)
local AWNING_CREAM_SHADE = Color3.fromRGB(218, 206, 188)

local BANNER_RED = Color3.fromRGB(204, 36, 42)
local BANNER_RED_DARK = Color3.fromRGB(160, 26, 32)
local BANNER_GOLD = Color3.fromRGB(248, 194, 46)

local SIGN_CREAM = Color3.fromRGB(252, 244, 224)
local SIGN_GOLD = Color3.fromRGB(255, 204, 42)
local GEAR_STEEL = Color3.fromRGB(168, 174, 188)
local GEAR_BRONZE = Color3.fromRGB(184, 136, 78)
local IRON_DARK = Color3.fromRGB(48, 50, 60)
local TIRE_BLACK = Color3.fromRGB(32, 34, 40)
local RIM_LIGHT = Color3.fromRGB(196, 204, 218)

local NEON_BLUE = Color3.fromRGB(36, 182, 255)
local NEON_CYAN = Color3.fromRGB(88, 232, 255)
local CAR_RED = Color3.fromRGB(228, 44, 48)
local CAR_RED_DARK = Color3.fromRGB(172, 26, 32)
local CAR_BLUE = Color3.fromRGB(36, 132, 246)
local CAR_YELLOW = Color3.fromRGB(255, 196, 32)
local CAR_YELLOW_DARK = Color3.fromRGB(214, 146, 22)
local HEADLIGHT_WARM = Color3.fromRGB(255, 244, 182)
local BEACON_RED = Color3.fromRGB(255, 58, 58)

local CONE_ORANGE = Color3.fromRGB(248, 114, 28)
local LANTERN_GLOW = Color3.fromRGB(255, 218, 82)
local LANTERN_LIGHT_COLOR = Color3.fromRGB(255, 194, 96)

local LEAF_LIME = Color3.fromRGB(118, 214, 54)
local LEAF_MID = Color3.fromRGB(74, 174, 46)
local LEAF_DEEP = Color3.fromRGB(48, 132, 36)
local MOSS_BRIGHT = Color3.fromRGB(96, 198, 52)

export type BuildOptions = {
	parent: Instance?,
	scale: number?,
	name: string?,
}

-- Crisp 5x7 voxel pixel bitmap font for "VEHICLE" and "SHOP"
local FONT_5X7: { [string]: { string } } = {
	V = { "#...#", "#...#", "#...#", "#...#", "#...#", ".#.#.", "..#.." },
	E = { "#####", "#....", "#....", "####.", "#....", "#....", "#####" },
	H = { "#...#", "#...#", "#...#", "#####", "#...#", "#...#", "#...#" },
	I = { "#####", "..#..", "..#..", "..#..", "..#..", "..#..", "#####" },
	C = { ".####", "#....", "#....", "#....", "#....", "#....", ".####" },
	L = { "#....", "#....", "#....", "#....", "#....", "#....", "#####" },
	S = { ".####", "#....", "#....", ".###.", "....#", "....#", "####." },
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

-- Compact 3D voxel front car silhouette emblem (for banners & wooden car sign)
local function buildCarEmblem3D(
	rootCF: CFrame,
	localCF: CFrame,
	emScale: number,
	color: Color3,
	shadowColor: Color3?,
	doubleSided: boolean,
	parent: Instance,
	prefix: string
)
	local baseCF = rootCF * localCF
	local zSpan = if doubleSided then 0.28 * emScale else 0.18 * emScale
	local function addBlk(nm: string, off: Vector3, sz: Vector3)
		makePart({
			name = prefix .. nm,
			size = sz * emScale,
			cframe = baseCF * CFrame.new(off * emScale),
			color = color,
			parent = parent,
		})
		if shadowColor and not doubleSided then
			makePart({
				name = prefix .. nm .. "_Shadow",
				size = (sz + Vector3.new(0.08, 0.08, 0)) * emScale,
				cframe = baseCF * CFrame.new((off + Vector3.new(0.04, -0.05, -0.07)) * emScale),
				color = shadowColor,
				parent = parent,
			})
		end
	end

	-- Roof cabin + hood chassis + twin lower wheels + headlights bar
	addBlk("CabinTop", Vector3.new(0, 0.42, 0), Vector3.new(1.16, 0.48, zSpan))
	addBlk("ChassisBody", Vector3.new(0, -0.04, 0), Vector3.new(1.76, 0.56, zSpan))
	addBlk("WheelL", Vector3.new(-0.58, -0.44, 0), Vector3.new(0.42, 0.34, zSpan))
	addBlk("WheelR", Vector3.new(0.58, -0.44, 0), Vector3.new(0.42, 0.34, zSpan))
	addBlk("WindshieldCut", Vector3.new(0, 0.38, if doubleSided then 0 else 0.05), Vector3.new(0.84, 0.28, zSpan + 0.04))
end

-- Merged-row 3D voxel lettering with extruded shadow backing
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
	local spacingCols = 1.1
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

-- Mechanical Voxel Gear Model (tagged for subtle client spin)
local function buildGearModel(name: string, pivotCF: CFrame, radius: number, thickness: number, primaryCol: Color3, rotSpeed: number, parent: Instance): Model
	local gear = makeSubModel(name, parent)
	gear:SetAttribute("VehicleShopGear", true)
	gear:SetAttribute("GearPivotCF", pivotCF)
	gear:SetAttribute("GearSpeed", rotSpeed)

	-- Inner rim ring (4 crossed bars) + dark hub center + 8 radial blocky teeth
	makePart({
		name = "GearRimA",
		size = Vector3.new(radius * 1.48, radius * 1.48, thickness),
		cframe = pivotCF,
		color = primaryCol,
		parent = gear,
	})
	makePart({
		name = "GearRimB",
		size = Vector3.new(radius * 1.48, radius * 1.48, thickness * 0.96),
		cframe = pivotCF * CFrame.Angles(0, 0, math.rad(45)),
		color = primaryCol,
		parent = gear,
	})
	for t = 1, 8 do
		local ang = math.rad((t - 1) * 45)
		makePart({
			name = "GearTooth_" .. t,
			size = Vector3.new(radius * 0.36, radius * 0.42, thickness * 1.04),
			cframe = pivotCF * CFrame.Angles(0, 0, ang) * CFrame.new(0, radius * 0.92, 0),
			color = primaryCol,
			parent = gear,
		})
	end
	local axle = makePart({
		name = "GearCenterHole",
		size = Vector3.new(radius * 0.56, radius * 0.56, thickness * 1.18),
		cframe = pivotCF,
		color = IRON_DARK,
		parent = gear,
	})
	axle:SetAttribute("StaticGearPart", true)
	return gear
end

-- Checkered 4x3 Black & White Racing Flag on Timber Pole
local function buildRacingFlag(name: string, baseCF: CFrame, tiltDeg: number, s: number, parent: Instance): Model
	local flag = makeSubModel(name, parent)
	local pCF = baseCF * CFrame.Angles(0, 0, math.rad(tiltDeg))

	makePart({
		name = "FlagPole",
		size = Vector3.new(0.24 * s, 3.85 * s, 0.24 * s),
		cframe = pCF * CFrame.new(0, 1.92 * s, 0),
		color = WOOD_DARK,
		parent = flag,
	})
	makePart({
		name = "FlagFinial",
		size = Vector3.new(0.38 * s, 0.32 * s, 0.38 * s),
		cframe = pCF * CFrame.new(0, 3.92 * s, 0),
		color = BANNER_GOLD,
		parent = flag,
	})

	-- 4x3 alternating black/white checkered voxel cloth attached cleanly to upper pole
	local dir = if tiltDeg >= 0 then 1 else -1
	local tileW, tileH = 0.62 * s, 0.58 * s
	for row = 0, 2 do
		for col = 0, 3 do
			local isBlack = ((row + col) % 2 == 0)
			local waveZ = math.sin((col / 3) * math.pi) * 0.12 * s
			local cx = dir * (0.42 * s + col * tileW)
			local cy = (3.55 * s) - row * tileH
			makePart({
				name = string.format("CheckTile_%d_%d", row, col),
				size = Vector3.new(tileW + 0.02 * s, tileH + 0.02 * s, 0.16 * s),
				cframe = pCF * CFrame.new(cx, cy, waveZ),
				color = if isBlack then TIRE_BLACK else SIGN_CREAM,
				parent = flag,
			})
		end
	end
	return flag
end

-- Reusable Blocky Voxel Tire & Stack
local function buildTireModel(name: string, originCF: CFrame, radius: number, height: number, s: number, parent: Instance): Model
	local tire = makeSubModel(name, parent)
	local r = radius * s
	local h = height * s
	local tCF = originCF * CFrame.new(0, h * 0.5, 0)
	makePart({
		name = "RubberOctA",
		size = Vector3.new(r * 2.0, h, r * 1.42),
		cframe = tCF,
		color = TIRE_BLACK,
		parent = tire,
	})
	makePart({
		name = "RubberOctB",
		size = Vector3.new(r * 1.42, h * 0.98, r * 2.0),
		cframe = tCF,
		color = TIRE_BLACK,
		parent = tire,
	})
	makePart({
		name = "TireRim",
		size = Vector3.new(r * 0.96, h * 1.04, r * 0.96),
		cframe = tCF,
		color = RIM_LIGHT,
		parent = tire,
	})
	makePart({
		name = "TireHub",
		size = Vector3.new(r * 0.48, h * 1.08, r * 0.48),
		cframe = tCF,
		color = IRON_DARK,
		parent = tire,
	})
	return tire
end

local function buildTireStack(name: string, baseCF: CFrame, count: number, s: number, parent: Instance): Model
	local stack = makeSubModel(name, parent)
	local tireH = 0.56
	for i = 1, count do
		local rotY = math.rad((i % 2) * 22 - 11)
		local offX = ((i % 2) * 0.06 - 0.03) * s
		buildTireModel(
			"Tire_" .. i,
			baseCF * CFrame.new(offX, ((i - 1) * tireH) * s, 0) * CFrame.Angles(0, rotY, 0),
			0.78,
			tireH,
			s,
			stack
		)
	end
	return stack
end

-- Reusable Traffic Cone (orange & cream safety bands, flush at Y = 0)
local function buildTrafficCone(name: string, originCF: CFrame, s: number, parent: Instance): Model
	local cone = makeSubModel(name, parent)
	makePart({ name = "ConeBase", size = Vector3.new(1.15, 0.18, 1.15) * s, cframe = originCF * CFrame.new(0, 0.09 * s, 0), color = CONE_ORANGE, parent = cone })
	makePart({ name = "ConeLower", size = Vector3.new(0.84, 0.44, 0.84) * s, cframe = originCF * CFrame.new(0, 0.40 * s, 0), color = CONE_ORANGE, parent = cone })
	makePart({ name = "ConeStripe", size = Vector3.new(0.68, 0.34, 0.68) * s, cframe = originCF * CFrame.new(0, 0.78 * s, 0), color = AWNING_CREAM, parent = cone })
	makePart({ name = "ConeUpper", size = Vector3.new(0.46, 0.42, 0.46) * s, cframe = originCF * CFrame.new(0, 1.16 * s, 0), color = CONE_ORANGE, parent = cone })
	makePart({ name = "ConeTip", size = Vector3.new(0.28, 0.26, 0.28) * s, cframe = originCF * CFrame.new(0, 1.50 * s, 0), color = CONE_ORANGE, parent = cone })
	return cone
end

-- Reusable Banded Oak Barrel (full-height core flush on originCF Y)
local function buildWoodenBarrel(name: string, originCF: CFrame, s: number, parent: Instance): Model
	local barrel = makeSubModel(name, parent)
	local h = 2.05 * s
	local bCF = originCF * CFrame.new(0, h * 0.5, 0)
	makePart({ name = "BodyMain", size = Vector3.new(1.48 * s, h, 1.48 * s), cframe = bCF, color = WOOD_PRIMARY, parent = barrel })
	makePart({ name = "BodyMidWideX", size = Vector3.new(1.66 * s, h * 0.60, 1.24 * s), cframe = bCF, color = WOOD_WARM, parent = barrel })
	makePart({ name = "BodyMidWideZ", size = Vector3.new(1.24 * s, h * 0.60, 1.66 * s), cframe = bCF, color = WOOD_WARM, parent = barrel })
	makePart({ name = "LidRecessed", size = Vector3.new(1.28 * s, 0.16 * s, 1.28 * s), cframe = bCF * CFrame.new(0, h * 0.47, 0), color = WOOD_DARK, parent = barrel })
	for _, yHoop in { -0.58, 0.52 } do
		makePart({ name = "IronHoop", size = Vector3.new(1.70 * s, 0.18 * s, 1.70 * s), cframe = bCF * CFrame.new(0, yHoop * s, 0), color = IRON_DARK, parent = barrel })
	end
	return barrel
end

-- Reusable Wooden Crate (flush on originCF Y)
local function buildWoodenCrate(name: string, originCF: CFrame, sizeStuds: number, s: number, parent: Instance): Model
	local crate = makeSubModel(name, parent)
	local sz = sizeStuds * s
	local cCF = originCF * CFrame.new(0, sz * 0.5, 0)
	makePart({ name = "CrateCore", size = Vector3.new(sz * 0.90, sz * 0.90, sz * 0.90), cframe = cCF, color = WOOD_MID, parent = crate })
	makePart({ name = "FrameTop", size = Vector3.new(sz, sz * 0.16, sz), cframe = cCF * CFrame.new(0, sz * 0.42, 0), color = WOOD_PRIMARY, parent = crate })
	makePart({ name = "FrameBot", size = Vector3.new(sz, sz * 0.16, sz), cframe = cCF * CFrame.new(0, -sz * 0.42, 0), color = WOOD_DARK, parent = crate })
	for _, cx in { -0.42, 0.42 } do
		for _, cz in { -0.42, 0.42 } do
			makePart({ name = "CornerPost", size = Vector3.new(sz * 0.17, sz * 0.98, sz * 0.17), cframe = cCF * CFrame.new(cx * sz, 0, cz * sz), color = WOOD_WARM, parent = crate })
		end
	end
	return crate
end

-- Reusable Hanging Warm Lantern
local function buildLanternModel(name: string, mountCF: CFrame, s: number, parent: Instance, withPointLight: boolean): Model
	local lan = makeSubModel(name, parent)
	makePart({ name = "BracketArm", size = Vector3.new(0.24 * s, 0.24 * s, 1.05 * s), cframe = mountCF * CFrame.new(0, 0.72 * s, -0.35 * s), color = IRON_DARK, parent = lan })
	makePart({ name = "BracketPlate", size = Vector3.new(0.42 * s, 0.58 * s, 0.18 * s), cframe = mountCF * CFrame.new(0, 0.62 * s, -0.82 * s), color = IRON_DARK, parent = lan })
	makePart({ name = "HangHook", size = Vector3.new(0.16 * s, 0.36 * s, 0.16 * s), cframe = mountCF * CFrame.new(0, 0.48 * s, 0), color = IRON_DARK, parent = lan })
	makePart({ name = "CapTop", size = Vector3.new(0.56 * s, 0.18 * s, 0.56 * s), cframe = mountCF * CFrame.new(0, 0.28 * s, 0), color = IRON_DARK, parent = lan })
	makePart({ name = "CapBrim", size = Vector3.new(0.92 * s, 0.18 * s, 0.92 * s), cframe = mountCF * CFrame.new(0, 0.12 * s, 0), color = IRON_DARK, parent = lan })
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
		pl:SetAttribute("VehicleShopLantern", true)
		pl:SetAttribute("BaseBrightness", 1.65)
		pl.Parent = core
	end
	for _, cx in { -0.34, 0.34 } do
		for _, cz in { -0.34, 0.34 } do
			makePart({ name = "FramePost", size = Vector3.new(0.12 * s, 0.78 * s, 0.12 * s), cframe = mountCF * CFrame.new(cx * s, -0.32 * s, cz * s), color = IRON_DARK, parent = lan })
		end
	end
	makePart({ name = "BasePlate", size = Vector3.new(0.84 * s, 0.18 * s, 0.84 * s), cframe = mountCF * CFrame.new(0, -0.76 * s, 0), color = IRON_DARK, parent = lan })
	makePart({ name = "BaseFinial", size = Vector3.new(0.32 * s, 0.18 * s, 0.32 * s), cframe = mountCF * CFrame.new(0, -0.92 * s, 0), color = IRON_DARK, parent = lan })
	return lan
end

-- Reusable Red Banner with 3D White Car Symbol
local function buildCarBanner(
	name: string,
	pivotCF: CFrame,
	w: number,
	h: number,
	s: number,
	doubleSided: boolean,
	mountDir: number?,
	parent: Instance
): Model
	local banner = makeSubModel(name, parent)
	if mountDir ~= nil then
		banner:SetAttribute("VehicleShopBanner", true)
		banner:SetAttribute("PivotCFrame", pivotCF)
	end

	local clothCenterY = -(h * 0.5 + 0.15) * s
	local clothCF = pivotCF * CFrame.new(0, clothCenterY, 0)

	if mountDir ~= nil then
		local dir = if mountDir >= 0 then 1 else -1
		makePart({
			name = "TopWoodRod",
			size = Vector3.new((w + 1.55) * s, 0.34 * s, 0.34 * s),
			cframe = pivotCF * CFrame.new((-0.48 * dir) * s, 0, 0),
			color = WOOD_DARK,
			parent = banner,
		}):SetAttribute("StaticHanger", true)
		makePart({
			name = "WallMountCleat",
			size = Vector3.new(0.42 * s, 1.35 * s, 0.56 * s),
			cframe = pivotCF * CFrame.new((-(w * 0.5 + 0.32) * dir) * s, -0.58 * s, 0),
			color = WOOD_DARK,
			parent = banner,
		}):SetAttribute("StaticHanger", true)
		makePart({
			name = "BracketDiag",
			size = Vector3.new(0.28 * s, 1.35 * s, 0.28 * s),
			cframe = pivotCF * CFrame.new((-(w * 0.42) * dir) * s, -0.52 * s, 0) * CFrame.Angles(0, 0, math.rad(-45 * dir)),
			color = WOOD_MID,
			parent = banner,
		}):SetAttribute("StaticHanger", true)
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

	makePart({ name = "BannerCloth", size = Vector3.new(w * s, (h - 0.55) * s, 0.24 * s), cframe = clothCF * CFrame.new(0, 0.25 * s, 0), color = BANNER_RED, parent = banner })
	makePart({ name = "BannerTopTrim", size = Vector3.new((w + 0.14) * s, 0.24 * s, 0.30 * s), cframe = clothCF * CFrame.new(0, (h * 0.5 - 0.14) * s, 0), color = BANNER_RED_DARK, parent = banner })
	for _, bx in { -w * 0.31, w * 0.31 } do
		makePart({ name = "ClothTail", size = Vector3.new((w * 0.36) * s, 0.64 * s, 0.24 * s), cframe = clothCF * CFrame.new(bx * s, -(h * 0.5 - 0.12) * s, 0), color = BANNER_RED, parent = banner })
	end
	for _, gx in { -w * 0.32, 0, w * 0.32 } do
		makePart({ name = "GoldStud", size = Vector3.new(0.18 * s, 0.18 * s, 0.32 * s), cframe = clothCF * CFrame.new(gx * s, -(h * 0.28) * s, 0), color = BANNER_GOLD, parent = banner })
	end

	buildCarEmblem3D(
		clothCF,
		CFrame.new(0, 0.15 * s, if doubleSided then 0 else 0.12 * s),
		(w / 2.25) * s,
		AWNING_CREAM,
		if doubleSided then nil else BANNER_RED_DARK,
		doubleSided,
		banner,
		"BannerCar_"
	)
	return banner
end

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
		makePart({ name = "BushTuft_" .. idx, size = t.sz * bs, cframe = originCF * CFrame.new(t.off * bs), color = t.col, parent = bush })
	end
	return bush
end

function VoxelVehicleShopBuilder.Build(rootCF: CFrame, opts: BuildOptions?): Model
	local o = opts or {}
	local s = o.scale or 1.0

	local root = Instance.new("Model")
	root.Name = o.name or "VehicleShop"

	-- Exact 17 organized child sub-models
	local mStructure = makeSubModel("Structure", root)
	local mFoundation = makeSubModel("Foundation", root)
	local mRoof = makeSubModel("Roof", root)
	local mMainSign = makeSubModel("MainSign", root)
	local mDecorativeCar = makeSubModel("DecorativeCar", root)
	local mGears = makeSubModel("Gears", root)
	local mRacingFlags = makeSubModel("RacingFlags", root)
	local mAwning = makeSubModel("Awning", root)
	local mGarageInterior = makeSubModel("GarageInterior", root)
	local mDisplayPlatforms = makeSubModel("DisplayPlatforms", root)
	local mDisplayVehicles = makeSubModel("DisplayVehicles", root)
	local mLanterns = makeSubModel("Lanterns", root)
	local mBanners = makeSubModel("Banners", root)
	local mDecor = makeSubModel("Decorations", root)
	local mTires = makeSubModel("Tires", root)
	local mProps = makeSubModel("Props", root)
	local mPlants = makeSubModel("Plants", root)

	-- =========================================================================
	-- 1. FOUNDATION (Stone plinth Y=-0.55..1.15, perimeter curb, 3 wide steps)
	-- =========================================================================
	local platformCore = makePart({
		name = "PlatformCore",
		size = Vector3.new(18.4 * s, 1.70 * s, 10.6 * s),
		cframe = rootCF * CFrame.new(0, 0.30 * s, -0.35 * s),
		color = STONE_MID,
		canCollide = true,
		canQuery = true,
		castShadow = true,
		parent = mFoundation,
	})
	root.PrimaryPart = platformCore

	local stonePalette = { STONE_LIGHT, STONE_MID, STONE_DARK }
	local function addStoneBrickRow(startX: number, endX: number, zPos: number, baseY: number, topY: number, depthZ: number)
		local curX = startX
		local idx = 1
		while curX < endX - 0.1 do
			local w = math.min(2.2, endX - curX)
			if endX - (curX + w) < 0.7 then
				w = endX - curX
			end
			local topMod = (topY + ((idx % 2) * 0.12)) * s
			local bot = baseY * s
			local h = topMod - bot
			makePart({
				name = "StoneTrim_" .. idx,
				size = Vector3.new((w - 0.06) * s, h, depthZ * s),
				cframe = rootCF * CFrame.new((curX + w * 0.5) * s, bot + h * 0.5, zPos * s),
				color = stonePalette[((idx - 1) % 3) + 1],
				canCollide = true,
				parent = mFoundation,
			})
			curX += w
			idx += 1
		end
	end
	addStoneBrickRow(-9.3, -6.1, 5.20, 0.00, 1.18, 0.85)
	addStoneBrickRow(6.1, 9.3, 5.20, 0.00, 1.18, 0.85)
	addStoneBrickRow(-9.3, 9.3, -5.85, -0.55, 1.22, 0.85)
	for i = 0, 5 do
		local zPos = -5.0 + i * 1.94
		local col = stonePalette[(i % 3) + 1]
		local hTop = (1.16 + ((i % 2) * 0.12)) * s
		local hBot = -0.55 * s
		local h = hTop - hBot
		for _, xSide in { -9.25, 9.25 } do
			makePart({
				name = "SideCurbStone",
				size = Vector3.new(0.85 * s, h, 1.86 * s),
				cframe = rootCF * CFrame.new(xSide * s, hBot + h * 0.5, zPos * s),
				color = col,
				canCollide = true,
				parent = mFoundation,
			})
		end
	end

	-- 3 wide blocky stone entrance steps sitting flush on CentralBoulevard (local Y = 0)
	local stepSpecs = {
		{ z = 5.10, d = 0.72, h = 0.96, w = 12.2 },
		{ z = 5.62, d = 0.68, h = 0.64, w = 12.4 },
		{ z = 6.14, d = 0.68, h = 0.32, w = 12.6 },
	}
	for sIdx, st in ipairs(stepSpecs) do
		local blocks = 5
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

	-- Grounded perimeter moss patches + terrace top moss accents
	local mossSpecs = {
		{ pos = Vector3.new(-8.85, 0.22, 5.60), sz = Vector3.new(1.5, 0.44, 0.9) },
		{ pos = Vector3.new(-6.75, 0.18, 5.70), sz = Vector3.new(1.2, 0.36, 0.7) },
		{ pos = Vector3.new(6.85, 0.18, 5.70), sz = Vector3.new(1.2, 0.36, 0.7) },
		{ pos = Vector3.new(8.85, 0.24, 5.60), sz = Vector3.new(1.5, 0.48, 0.9) },
		{ pos = Vector3.new(-9.60, -0.33, 0.55), sz = Vector3.new(0.8, 0.44, 2.4) },
		{ pos = Vector3.new(9.60, -0.33, -0.80), sz = Vector3.new(0.8, 0.44, 2.2) },
		{ pos = Vector3.new(-3.40, -0.33, -6.28), sz = Vector3.new(2.2, 0.44, 0.8) },
		{ pos = Vector3.new(3.60, -0.33, -6.28), sz = Vector3.new(2.0, 0.44, 0.8) },
		{ pos = Vector3.new(-8.55, 1.27, 4.80), sz = Vector3.new(1.3, 0.24, 0.85) },
		{ pos = Vector3.new(8.55, 1.27, 4.80), sz = Vector3.new(1.3, 0.24, 0.85) },
	}
	for i, ms in ipairs(mossSpecs) do
		makePart({ name = "BaseMossPatch_" .. i, size = ms.sz * s, cframe = rootCF * CFrame.new(ms.pos * s), color = MOSS_BRIGHT, parent = mFoundation })
	end

	-- =========================================================================
	-- 2. STRUCTURE (Columns, Side Walls, Back Wall with 4-Pane Window)
	-- =========================================================================
	local pillars = {
		{ x = -6.75, z = -4.05, sz = Vector3.new(1.00, 7.8, 1.00), col = WOOD_DARK },
		{ x = 6.75, z = -4.05, sz = Vector3.new(1.00, 7.8, 1.00), col = WOOD_DARK },
		{ x = -6.75, z = 2.65, sz = Vector3.new(1.00, 7.8, 1.00), col = WOOD_DARK },
		{ x = 6.75, z = 2.65, sz = Vector3.new(1.00, 7.8, 1.00), col = WOOD_DARK },
		-- Inner stone garage entrance columns
		{ x = -5.75, z = 2.85, sz = Vector3.new(0.95, 7.4, 0.95), col = STONE_MID },
		{ x = 5.75, z = 2.85, sz = Vector3.new(0.95, 7.4, 0.95), col = STONE_MID },
	}
	for idx, pil in ipairs(pillars) do
		makePart({
			name = "MainPillar_" .. idx,
			size = pil.sz * s,
			cframe = rootCF * CFrame.new(pil.x * s, (1.15 + pil.sz.Y * 0.5) * s, pil.z * s),
			color = pil.col,
			canCollide = true,
			castShadow = true,
			parent = mStructure,
		})
	end

	for _, xSide in { -1, 1 } do
		makePart({
			name = "FrontKneeBrace",
			size = Vector3.new(0.45 * s, 1.65 * s, 0.45 * s),
			cframe = rootCF * CFrame.new((xSide * 5.20) * s, 6.45 * s, 2.85 * s) * CFrame.Angles(0, 0, math.rad(xSide * 45)),
			color = WOOD_MID,
			parent = mStructure,
		})
	end

	makePart({ name = "FrontHeaderBeam", size = Vector3.new(14.8 * s, 0.72 * s, 0.95 * s), cframe = rootCF * CFrame.new(0, 8.70 * s, 2.85 * s), color = WOOD_PRIMARY, canCollide = true, castShadow = true, parent = mStructure })
	makePart({ name = "BackHeaderBeam", size = Vector3.new(14.8 * s, 0.72 * s, 0.95 * s), cframe = rootCF * CFrame.new(0, 8.40 * s, -4.15 * s), color = WOOD_DARK, canCollide = true, castShadow = true, parent = mStructure })
	for _, xSide in { -6.75, 6.75 } do
		makePart({ name = "SideHeaderBeam", size = Vector3.new(0.92 * s, 0.72 * s, 7.6 * s), cframe = rootCF * CFrame.new(xSide * s, 8.55 * s, -0.65 * s), color = WOOD_DARK, canCollide = true, parent = mStructure })
	end

	-- Left & Right Exterior Walls (stone lower + warm plank upper + proud exterior side window)
	for _, sideSign in { -1, 1 } do
		local xWall = sideSign * 6.75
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
		makePart({ name = "SideWallLedge", size = Vector3.new(1.04 * s, 0.28 * s, 6.2 * s), cframe = rootCF * CFrame.new((xWall + sideSign * 0.12) * s, 4.70 * s, -0.65 * s), color = WOOD_DARK, parent = mStructure })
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
		makePart({ name = "SideWindowFrame", size = Vector3.new(0.78 * s, 1.45 * s, 1.55 * s), cframe = rootCF * CFrame.new((xWall + sideSign * 0.16) * s, 6.0 * s, 1.35 * s), color = WOOD_DARK, parent = mStructure })
		makePart({ name = "SideWindowGlassGlow", size = Vector3.new(0.82 * s, 0.98 * s, 1.08 * s), cframe = rootCF * CFrame.new((xWall + sideSign * 0.16) * s, 6.0 * s, 1.35 * s), color = Color3.fromRGB(255, 196, 108), material = Enum.Material.Neon, parent = mStructure })
		makePart({ name = "SideWindowMullion", size = Vector3.new(0.88 * s, 1.02 * s, 0.16 * s), cframe = rootCF * CFrame.new((xWall + sideSign * 0.16) * s, 6.0 * s, 1.35 * s), color = WOOD_DARK, parent = mStructure })
	end

	-- Complete Back Wall Exterior (masonry + planks + battens + central warm 4-pane rear window)
	for row = 0, 1 do
		for col = -2, 2 do
			makePart({
				name = "BackBaseStone",
				size = Vector3.new(2.58 * s, 1.18 * s, 0.92 * s),
				cframe = rootCF * CFrame.new((col * 2.62) * s, (1.76 + row * 1.22) * s, -4.18 * s),
				color = stonePalette[((row + col) % 3) + 1],
				canCollide = true,
				parent = mStructure,
			})
		end
	end
	makePart({ name = "BackMidTimberRail", size = Vector3.new(14.2 * s, 0.42 * s, 1.04 * s), cframe = rootCF * CFrame.new(0, 3.75 * s, -4.20 * s), color = WOOD_DARK, canCollide = true, parent = mStructure })
	for row = 0, 4 do
		makePart({
			name = "BackExteriorPlank_" .. row,
			size = Vector3.new(13.2 * s, 0.86 * s, 0.78 * s),
			cframe = rootCF * CFrame.new(0, (4.38 + row * 0.88) * s, -4.22 * s),
			color = if row % 2 == 0 then WOOD_PRIMARY else WOOD_WARM,
			canCollide = true,
			parent = mStructure,
		})
	end
	for _, bx in { -3.1, 3.1 } do
		makePart({ name = "BackTimberBatten", size = Vector3.new(0.58 * s, 7.2 * s, 0.96 * s), cframe = rootCF * CFrame.new(bx * s, 4.95 * s, -4.22 * s), color = WOOD_MID, parent = mStructure })
	end
	makePart({ name = "BackWindowFrame", size = Vector3.new(2.65 * s, 1.85 * s, 0.56 * s), cframe = rootCF * CFrame.new(0, 5.65 * s, -4.38 * s), color = WOOD_DARK, parent = mStructure })
	makePart({ name = "BackWindowWarm", size = Vector3.new(2.08 * s, 1.25 * s, 0.62 * s), cframe = rootCF * CFrame.new(0, 5.65 * s, -4.38 * s), color = Color3.fromRGB(255, 192, 98), material = Enum.Material.Neon, parent = mStructure })
	makePart({ name = "BackWindowBarV", size = Vector3.new(0.22 * s, 1.32 * s, 0.70 * s), cframe = rootCF * CFrame.new(0, 5.65 * s, -4.38 * s), color = WOOD_DARK, parent = mStructure })
	makePart({ name = "BackWindowBarH", size = Vector3.new(2.14 * s, 0.22 * s, 0.70 * s), cframe = rootCF * CFrame.new(0, 5.65 * s, -4.38 * s), color = WOOD_DARK, parent = mStructure })
	makePart({ name = "BackWindowSill", size = Vector3.new(3.00 * s, 0.28 * s, 1.15 * s), cframe = rootCF * CFrame.new(0, 4.65 * s, -4.46 * s), color = WOOD_WARM, parent = mStructure })

	-- =========================================================================
	-- 3. ROOF (Layered Sloped Plank Roof, Side Rafters, Rooftop Crest Platform)
	-- =========================================================================
	local roofPlankCols = { WOOD_WARM, WOOD_PRIMARY, WOOD_WARM, WOOD_MID, WOOD_PRIMARY, WOOD_DARK }
	for stepIdx = 0, 5 do
		local t = stepIdx / 5
		local rz = 2.65 - stepIdx * 1.48
		local ry = 10.65 - t * 1.85
		local rw = if stepIdx == 0 then 15.2 else 15.6 - (stepIdx % 2) * 0.25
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
	for _, xSide in { -7.45, 7.45 } do
		makePart({
			name = "SideRoofTrimBeam",
			size = Vector3.new(0.56 * s, 0.56 * s, 8.6 * s),
			cframe = rootCF * CFrame.new(xSide * s, 9.62 * s, -1.05 * s) * CFrame.Angles(math.rad(-13.5), 0, 0),
			color = WOOD_DARK,
			parent = mRoof,
		})
	end
	-- Raised timber & stone crest pediment supporting DecorativeCar behind sign
	makePart({ name = "RooftopCrestBase", size = Vector3.new(7.4 * s, 1.05 * s, 2.35 * s), cframe = rootCF * CFrame.new(0, 12.15 * s, 2.35 * s), color = WOOD_MID, parent = mRoof })
	for _, bx in { -2.45, 2.45 } do
		makePart({ name = "RooftopCrestTrimPost", size = Vector3.new(0.46 * s, 1.20 * s, 0.36 * s), cframe = rootCF * CFrame.new(bx * s, 12.15 * s, 1.12 * s), color = WOOD_DARK, parent = mRoof })
	end
	makePart({ name = "RooftopStoneParapetL", size = Vector3.new(1.55 * s, 1.35 * s, 1.45 * s), cframe = rootCF * CFrame.new(-4.85 * s, 11.45 * s, 2.20 * s), color = STONE_LIGHT, parent = mRoof })
	makePart({ name = "RooftopStoneParapetR", size = Vector3.new(1.35 * s, 1.15 * s, 1.35 * s), cframe = rootCF * CFrame.new(4.95 * s, 11.35 * s, 2.15 * s), color = STONE_MID, parent = mRoof })

	-- =========================================================================
	-- 4. MAIN SIGN ("VEHICLE SHOP" 3D Voxel Lettering on Stepped Planks)
	-- =========================================================================
	local signZ = 3.68
	makePart({
		name = "SignBackingFrame",
		size = Vector3.new(14.8 * s, 4.45 * s, 0.56 * s),
		cframe = rootCF * CFrame.new(0, 11.15 * s, (signZ - 0.12) * s),
		color = WOOD_DARK,
		castShadow = true,
		parent = mMainSign,
	})
	local signPlanks = {
		{ y = 12.78, w = 12.2, x = 0, h = 0.92, col = WOOD_WARM },
		{ y = 11.75, w = 15.2, x = -0.08, h = 0.96, col = WOOD_PRIMARY },
		{ y = 10.72, w = 15.4, x = 0.08, h = 0.96, col = WOOD_WARM },
		{ y = 9.72, w = 14.4, x = 0, h = 0.92, col = WOOD_PRIMARY },
	}
	for i, sp in ipairs(signPlanks) do
		makePart({ name = "SignPlank_" .. i, size = Vector3.new(sp.w * s, sp.h * s, 0.62 * s), cframe = rootCF * CFrame.new(sp.x * s, sp.y * s, signZ * s), color = sp.col, castShadow = true, parent = mMainSign })
	end
	makePart({ name = "SignBottomRim", size = Vector3.new(14.8 * s, 0.34 * s, 0.82 * s), cframe = rootCF * CFrame.new(0, 9.15 * s, signZ * s), color = WOOD_DARK, parent = mMainSign })

	buildVoxelWord(rootCF, Vector3.new(0, 12.16 * s, (signZ + 0.44) * s), "VEHICLE", 0.195 * s, 0.32 * s, SIGN_CREAM, WOOD_DEEP, mMainSign)
	buildVoxelWord(rootCF, Vector3.new(0, 10.16 * s, (signZ + 0.44) * s), "SHOP", 0.255 * s, 0.32 * s, SIGN_GOLD, WOOD_DEEP, mMainSign)

	-- =========================================================================
	-- 5. DECORATIVE CAR (Mounted Prominently Above Signboard, Broadside Left)
	-- =========================================================================
	do
		local carCF = rootCF * CFrame.new(0, 13.45 * s, 2.55 * s)
		makePart({ name = "ChassisLower", size = Vector3.new(6.2 * s, 0.95 * s, 2.35 * s), cframe = carCF * CFrame.new(0, 0.65 * s, 0), color = CAR_RED_DARK, castShadow = true, parent = mDecorativeCar })
		makePart({ name = "BodyMain", size = Vector3.new(6.0 * s, 0.88 * s, 2.25 * s), cframe = carCF * CFrame.new(0, 1.32 * s, 0), color = CAR_RED, castShadow = true, parent = mDecorativeCar })
		makePart({ name = "CabinShell", size = Vector3.new(3.2 * s, 1.15 * s, 2.02 * s), cframe = carCF * CFrame.new(0.25 * s, 2.22 * s, 0), color = CAR_RED, castShadow = true, parent = mDecorativeCar })
		makePart({ name = "CabinWindows", size = Vector3.new(2.75 * s, 0.72 * s, 2.10 * s), cframe = carCF * CFrame.new(0.25 * s, 2.18 * s, 0), color = NEON_CYAN, material = Enum.Material.Neon, parent = mDecorativeCar })
		makePart({ name = "WindshieldSlope", size = Vector3.new(0.95 * s, 0.78 * s, 1.88 * s), cframe = carCF * CFrame.new(-1.15 * s, 2.02 * s, 0) * CFrame.Angles(0, 0, math.rad(28)), color = NEON_CYAN, material = Enum.Material.Neon, parent = mDecorativeCar })
		makePart({ name = "HeadlightL", size = Vector3.new(0.28 * s, 0.42 * s, 0.56 * s), cframe = carCF * CFrame.new(-3.04 * s, 1.12 * s, 0.72 * s), color = HEADLIGHT_WARM, material = Enum.Material.Neon, parent = mDecorativeCar })
		makePart({ name = "HeadlightR", size = Vector3.new(0.28 * s, 0.42 * s, 0.56 * s), cframe = carCF * CFrame.new(-3.04 * s, 1.12 * s, -0.72 * s), color = HEADLIGHT_WARM, material = Enum.Material.Neon, parent = mDecorativeCar })
		makePart({ name = "RearSpoiler", size = Vector3.new(0.68 * s, 0.36 * s, 2.15 * s), cframe = carCF * CFrame.new(2.75 * s, 1.98 * s, 0), color = CAR_RED_DARK, parent = mDecorativeCar })
		for _, wx in { -1.85, 1.85 } do
			for _, wz in { -1.08, 1.08 } do
				makePart({ name = "CarWheel", size = Vector3.new(1.22 * s, 1.22 * s, 0.46 * s), cframe = carCF * CFrame.new(wx * s, 0.56 * s, wz * s), color = TIRE_BLACK, parent = mDecorativeCar })
				makePart({ name = "CarHub", size = Vector3.new(0.62 * s, 0.62 * s, 0.50 * s), cframe = carCF * CFrame.new(wx * s, 0.56 * s, wz * s), color = RIM_LIGHT, parent = mDecorativeCar })
			end
		end
	end

	-- =========================================================================
	-- 6. GEARS (Twin Sign Gears Flanking Left/Right + Rear Roof Gear)
	-- =========================================================================
	buildGearModel("SignGear_Left", rootCF * CFrame.new(-7.25 * s, 11.45 * s, 4.02 * s), 1.38 * s, 0.46 * s, GEAR_STEEL, 0.42, mGears)
	buildGearModel("SignGear_Right", rootCF * CFrame.new(7.25 * s, 11.20 * s, 4.02 * s), 1.38 * s, 0.46 * s, GEAR_BRONZE, -0.42, mGears)
	buildGearModel("RoofGear_Back", rootCF * CFrame.new(-4.45 * s, 9.88 * s, -2.25 * s) * CFrame.Angles(math.rad(-76), 0, 0), 1.35 * s, 0.40 * s, GEAR_STEEL, 0.35, mGears)

	-- =========================================================================
	-- 7. RACING FLAGS (Two Angled Checkered Racing Flags Behind Upper Sign)
	-- =========================================================================
	buildRacingFlag("RacingFlag_Left", rootCF * CFrame.new(-5.75 * s, 11.95 * s, 2.15 * s), -18, s, mRacingFlags)
	buildRacingFlag("RacingFlag_Right", rootCF * CFrame.new(5.75 * s, 11.95 * s, 2.15 * s), 18, s, mRacingFlags)

	-- =========================================================================
	-- 8. SHOP AWNING (9 Alternating Red & Cream Stripes Over Wide Entrance)
	-- =========================================================================
	local numStripes = 9
	local awningWidth = 13.4
	local stripeW = awningWidth / numStripes
	for i = 1, numStripes do
		local sx = -awningWidth * 0.5 + (i - 0.5) * stripeW
		local isRed = (i % 2 == 1)
		local topCol = if isRed then AWNING_RED else AWNING_CREAM
		local foldCol = if isRed then AWNING_RED_DARK else AWNING_CREAM_SHADE

		makePart({ name = "AwningStripe_" .. i, size = Vector3.new(stripeW * s, 0.34 * s, 3.05 * s), cframe = rootCF * CFrame.new(sx * s, 7.82 * s, 4.30 * s) * CFrame.Angles(math.rad(25), 0, 0), color = topCol, castShadow = true, parent = mAwning })
		makePart({ name = "AwningValance_" .. i, size = Vector3.new(stripeW * s, 0.56 * s, 0.32 * s), cframe = rootCF * CFrame.new(sx * s, 6.96 * s, 5.66 * s), color = foldCol, parent = mAwning })
		makePart({ name = "AwningHem_" .. i, size = Vector3.new((stripeW - 0.16) * s, 0.18 * s, 0.32 * s), cframe = rootCF * CFrame.new(sx * s, 6.62 * s, 5.66 * s), color = foldCol, parent = mAwning })
	end
	makePart({ name = "AwningTopBar", size = Vector3.new(13.8 * s, 0.34 * s, 0.42 * s), cframe = rootCF * CFrame.new(0, 8.48 * s, 2.98 * s), color = WOOD_DARK, parent = mAwning })
	for _, xSide in { -6.80, 6.80 } do
		makePart({ name = "AwningSideRafter", size = Vector3.new(0.24 * s, 0.38 * s, 3.05 * s), cframe = rootCF * CFrame.new(xSide * s, 7.72 * s, 4.28 * s) * CFrame.Angles(math.rad(25), 0, 0), color = WOOD_DARK, parent = mAwning })
	end

	-- =========================================================================
	-- 9. GARAGE INTERIOR (Stone Bay, Blue Neon Lighting & VehicleShopPrompt)
	-- =========================================================================
	makePart({ name = "ShowroomStoneFloor", size = Vector3.new(12.8 * s, 0.20 * s, 7.4 * s), cframe = rootCF * CFrame.new(0, 1.25 * s, -0.6 * s), color = STONE_SLATE, canCollide = true, parent = mGarageInterior })
	for row = 0, 5 do
		for col = -3, 3 do
			local xOff = col * 1.82 + ((row % 2) * 0.20 - 0.10)
			makePart({
				name = string.format("InteriorWallBrick_%d_%d", row, col),
				size = Vector3.new(1.74 * s, 1.08 * s, 0.40 * s),
				cframe = rootCF * CFrame.new(xOff * s, (1.84 + row * 1.14) * s, -3.72 * s),
				color = if (math.abs(row + col) % 2 == 0) then STONE_SLATE else STONE_DARK,
				canCollide = true,
				parent = mGarageInterior,
			})
		end
	end

	-- Blue Neon Lighting Bars inside ceiling, rear cove, & entry pillars
	local neonCount = 0
	local function addNeonBar(nm: string, sz: Vector3, pos: Vector3, withLight: boolean)
		local p = makePart({ name = nm, size = sz * s, cframe = rootCF * CFrame.new(pos * s), color = NEON_BLUE, material = Enum.Material.Neon, parent = mGarageInterior })
		neonCount += 1
		if withLight then
			local pl = Instance.new("PointLight")
			pl.Name = "NeonInteriorLight_" .. neonCount
			pl.Color = NEON_CYAN
			pl.Range = 18 * s
			pl.Brightness = 1.45
			pl.Shadows = false
			pl:SetAttribute("VehicleShopNeon", true)
			pl:SetAttribute("BaseBrightness", 1.45)
			pl.Parent = p
		end
	end
	addNeonBar("CeilingNeonL", Vector3.new(3.2, 0.22, 0.42), Vector3.new(-3.8, 7.85, 0.45), true)
	addNeonBar("CeilingNeonC", Vector3.new(3.2, 0.22, 0.42), Vector3.new(0.0, 7.85, 0.45), false)
	addNeonBar("CeilingNeonR", Vector3.new(3.2, 0.22, 0.42), Vector3.new(3.8, 7.85, 0.45), true)
	addNeonBar("BackCoveNeonL", Vector3.new(4.2, 0.24, 0.24), Vector3.new(-3.0, 5.85, -3.45), false)
	addNeonBar("BackCoveNeonR", Vector3.new(4.2, 0.24, 0.24), Vector3.new(3.0, 5.85, -3.45), false)
	addNeonBar("EntrySideNeonL", Vector3.new(0.24, 4.4, 0.24), Vector3.new(-5.25, 4.15, 2.75), false)
	addNeonBar("EntrySideNeonR", Vector3.new(0.24, 4.4, 0.24), Vector3.new(5.25, 4.15, 2.75), false)

	-- Existing VehicleShopPrompt integration point (no duplicate economy!)
	local promptAnchor = makePart({
		name = "PromptInteractionAnchor",
		size = Vector3.new(2 * s, 2 * s, 2 * s),
		cframe = rootCF * CFrame.new(0, 3.0 * s, 4.4 * s),
		color = NEON_BLUE,
		transparency = 1,
		parent = mGarageInterior,
	})
	local vehPrompt = Instance.new("ProximityPrompt")
	vehPrompt.Name = "VehicleShopPrompt"
	vehPrompt.ActionText = "Open Vehicle Shop"
	vehPrompt.ObjectText = "Vehicle Shop"
	vehPrompt.KeyboardKeyCode = Enum.KeyCode.E
	vehPrompt.HoldDuration = 0
	vehPrompt.MaxActivationDistance = 14
	vehPrompt.RequiresLineOfSight = false
	vehPrompt.UIOffset = Vector2.new(0, 12)
	vehPrompt.Parent = promptAnchor

	-- =========================================================================
	-- 10. DISPLAY PLATFORMS (3 Raised Neon-Edged Pedestals Inside Garage)
	-- =========================================================================
	local platformXs = { -3.85, 0.0, 3.85 }
	for idx, px in ipairs(platformXs) do
		local plat = makeSubModel("Platform_" .. idx, mDisplayPlatforms)
		makePart({ name = "PedestalBase", size = Vector3.new(3.15 * s, 0.52 * s, 2.75 * s), cframe = rootCF * CFrame.new(px * s, 1.59 * s, 0.85 * s), color = STONE_SLATE, canCollide = true, parent = plat })
		local glow = makePart({ name = "NeonTrimRing", size = Vector3.new(3.26 * s, 0.14 * s, 2.86 * s), cframe = rootCF * CFrame.new(px * s, 1.92 * s, 0.85 * s), color = NEON_CYAN, material = Enum.Material.Neon, parent = plat })
		glow:SetAttribute("VehicleShopPlatformGlow", true)
		makePart({ name = "PedestalDeck", size = Vector3.new(2.96 * s, 0.18 * s, 2.56 * s), cframe = rootCF * CFrame.new(px * s, 2.06 * s, 0.85 * s), color = STONE_DARK, canCollide = true, parent = plat })
	end

	-- =========================================================================
	-- 11. DISPLAY VEHICLES (RedVehicle, BlueVehicle, YellowVehicle on Pedestals Y=2.15)
	-- =========================================================================
	-- A. RedVehicle (Compact Adventure Truck/Car facing +Z toward entrance)
	do
		local m = makeSubModel("RedVehicle", mDisplayVehicles)
		m:SetAttribute("VehicleCategory", "Adventure")
		local vCF = rootCF * CFrame.new(-3.85 * s, 2.15 * s, 0.85 * s)
		makePart({ name = "Chassis", size = Vector3.new(1.70 * s, 0.44 * s, 2.18 * s), cframe = vCF * CFrame.new(0, 0.42 * s, 0), color = CAR_RED_DARK, parent = m })
		makePart({ name = "BodyShell", size = Vector3.new(1.66 * s, 0.46 * s, 2.06 * s), cframe = vCF * CFrame.new(0, 0.78 * s, 0), color = CAR_RED, parent = m })
		makePart({ name = "Cabin", size = Vector3.new(1.48 * s, 0.58 * s, 1.10 * s), cframe = vCF * CFrame.new(0, 1.24 * s, -0.22 * s), color = CAR_RED, parent = m })
		makePart({ name = "Windshield", size = Vector3.new(1.26 * s, 0.42 * s, 0.18 * s), cframe = vCF * CFrame.new(0, 1.22 * s, 0.34 * s), color = NEON_CYAN, material = Enum.Material.Neon, parent = m })
		makePart({ name = "FrontGrille", size = Vector3.new(1.12 * s, 0.24 * s, 0.14 * s), cframe = vCF * CFrame.new(0, 0.56 * s, 1.08 * s), color = STONE_LIGHT, parent = m })
		for _, hx in { -0.58, 0.58 } do
			makePart({ name = "Headlight", size = Vector3.new(0.28 * s, 0.24 * s, 0.16 * s), cframe = vCF * CFrame.new(hx * s, 0.78 * s, 1.05 * s), color = HEADLIGHT_WARM, material = Enum.Material.Neon, parent = m })
		end
		for _, wx in { -0.84, 0.84 } do
			for _, wz in { -0.68, 0.68 } do
				makePart({ name = "Wheel", size = Vector3.new(0.32 * s, 0.62 * s, 0.62 * s), cframe = vCF * CFrame.new(wx * s, 0.31 * s, wz * s), color = TIRE_BLACK, parent = m })
				makePart({ name = "Rim", size = Vector3.new(0.36 * s, 0.32 * s, 0.32 * s), cframe = vCF * CFrame.new(wx * s, 0.31 * s, wz * s), color = RIM_LIGHT, parent = m })
			end
		end
	end

	-- B. BlueVehicle (Sleek Futuristic Sports Car with Glowing Cyan Accents)
	do
		local m = makeSubModel("BlueVehicle", mDisplayVehicles)
		m:SetAttribute("VehicleCategory", "Futuristic")
		local vCF = rootCF * CFrame.new(0, 2.15 * s, 0.85 * s)
		makePart({ name = "LowerDeck", size = Vector3.new(1.78 * s, 0.34 * s, 2.24 * s), cframe = vCF * CFrame.new(0, 0.34 * s, 0), color = STONE_SLATE, parent = m })
		makePart({ name = "AeroBody", size = Vector3.new(1.66 * s, 0.42 * s, 2.16 * s), cframe = vCF * CFrame.new(0, 0.66 * s, 0), color = CAR_BLUE, parent = m })
		makePart({ name = "CanopyGlass", size = Vector3.new(1.06 * s, 0.36 * s, 1.06 * s), cframe = vCF * CFrame.new(0, 0.98 * s, -0.10 * s), color = NEON_CYAN, material = Enum.Material.Neon, parent = m })
		makePart({ name = "SideGlowL", size = Vector3.new(0.14 * s, 0.18 * s, 1.78 * s), cframe = vCF * CFrame.new(-0.84 * s, 0.62 * s, 0), color = NEON_CYAN, material = Enum.Material.Neon, parent = m })
		makePart({ name = "SideGlowR", size = Vector3.new(0.14 * s, 0.18 * s, 1.78 * s), cframe = vCF * CFrame.new(0.84 * s, 0.62 * s, 0), color = NEON_CYAN, material = Enum.Material.Neon, parent = m })
		for _, hx in { -0.54, 0.54 } do
			makePart({ name = "Headlight", size = Vector3.new(0.32 * s, 0.18 * s, 0.16 * s), cframe = vCF * CFrame.new(hx * s, 0.66 * s, 1.09 * s), color = HEADLIGHT_WARM, material = Enum.Material.Neon, parent = m })
		end
		makePart({ name = "RearWing", size = Vector3.new(1.72 * s, 0.16 * s, 0.42 * s), cframe = vCF * CFrame.new(0, 1.04 * s, -0.96 * s), color = CAR_BLUE, parent = m })
		for _, wx in { -0.88, 0.88 } do
			for _, wz in { -0.72, 0.72 } do
				makePart({ name = "WheelPod", size = Vector3.new(0.32 * s, 0.54 * s, 0.54 * s), cframe = vCF * CFrame.new(wx * s, 0.27 * s, wz * s), color = TIRE_BLACK, parent = m })
				makePart({ name = "NeonRim", size = Vector3.new(0.36 * s, 0.26 * s, 0.26 * s), cframe = vCF * CFrame.new(wx * s, 0.27 * s, wz * s), color = NEON_CYAN, material = Enum.Material.Neon, parent = m })
			end
		end
	end

	-- C. YellowVehicle (Rugged Off-Road Buggy/ATV with Large Black Wheels)
	do
		local m = makeSubModel("YellowVehicle", mDisplayVehicles)
		m:SetAttribute("VehicleCategory", "OffRoad")
		local vCF = rootCF * CFrame.new(3.85 * s, 2.15 * s, 0.85 * s)
		makePart({ name = "FrameBase", size = Vector3.new(1.52 * s, 0.42 * s, 2.02 * s), cframe = vCF * CFrame.new(0, 0.48 * s, 0), color = IRON_DARK, parent = m })
		makePart({ name = "YellowHood", size = Vector3.new(1.44 * s, 0.48 * s, 1.68 * s), cframe = vCF * CFrame.new(0, 0.84 * s, 0.08 * s), color = CAR_YELLOW, parent = m })
		makePart({ name = "FrontBumper", size = Vector3.new(1.58 * s, 0.26 * s, 0.26 * s), cframe = vCF * CFrame.new(0, 0.56 * s, 1.02 * s), color = CAR_YELLOW_DARK, parent = m })
		for _, hx in { -0.44, 0.44 } do
			makePart({ name = "BuggyLamp", size = Vector3.new(0.26 * s, 0.26 * s, 0.16 * s), cframe = vCF * CFrame.new(hx * s, 0.88 * s, 0.96 * s), color = HEADLIGHT_WARM, material = Enum.Material.Neon, parent = m })
		end
		-- Roll cage bars
		for _, rx in { -0.58, 0.58 } do
			makePart({ name = "RollPillar", size = Vector3.new(0.16 * s, 0.72 * s, 0.16 * s), cframe = vCF * CFrame.new(rx * s, 1.32 * s, -0.35 * s), color = IRON_DARK, parent = m })
		end
		makePart({ name = "RollTopBar", size = Vector3.new(1.32 * s, 0.16 * s, 0.20 * s), cframe = vCF * CFrame.new(0, 1.64 * s, -0.35 * s), color = CAR_YELLOW_DARK, parent = m })
		for _, wx in { -0.90, 0.90 } do
			for _, wz in { -0.68, 0.68 } do
				makePart({ name = "BigWheel", size = Vector3.new(0.42 * s, 0.76 * s, 0.76 * s), cframe = vCF * CFrame.new(wx * s, 0.38 * s, wz * s), color = TIRE_BLACK, parent = m })
				makePart({ name = "YellowHub", size = Vector3.new(0.46 * s, 0.36 * s, 0.36 * s), cframe = vCF * CFrame.new(wx * s, 0.38 * s, wz * s), color = CAR_YELLOW, parent = m })
			end
		end
	end

	-- =========================================================================
	-- 12. LANTERNS (2 Front Hanging Lanterns + 2 Exterior Side Wall Lanterns)
	-- =========================================================================
	buildLanternModel("HangingLantern_Left", rootCF * CFrame.new(-5.85 * s, 6.15 * s, 4.05 * s), 1.0 * s, mLanterns, true)
	buildLanternModel("HangingLantern_Right", rootCF * CFrame.new(5.85 * s, 6.15 * s, 4.05 * s), 1.0 * s, mLanterns, true)
	buildLanternModel("SideLantern_Left", rootCF * CFrame.new(-7.75 * s, 5.20 * s, 2.35 * s) * CFrame.Angles(0, math.rad(-90), 0), 0.88 * s, mLanterns, false)
	buildLanternModel("SideLantern_Right", rootCF * CFrame.new(7.75 * s, 5.20 * s, 2.35 * s) * CFrame.Angles(0, math.rad(90), 0), 0.88 * s, mLanterns, false)

	-- =========================================================================
	-- 13. BANNERS (Front Left Car Banner + Left & Right Side Car Banners)
	-- =========================================================================
	buildCarBanner("FrontBanner_Left", rootCF * CFrame.new(-8.60 * s, 7.75 * s, 2.55 * s), 2.15, 3.55, s, true, -1, mBanners)
	buildCarBanner("SideBanner_Left", rootCF * CFrame.new(-7.38 * s, 8.05 * s, -0.65 * s) * CFrame.Angles(0, math.rad(-90), 0), 2.10, 3.35, s, false, nil, mBanners)
	buildCarBanner("SideBanner_Right", rootCF * CFrame.new(7.38 * s, 8.05 * s, -0.65 * s) * CFrame.Angles(0, math.rad(90), 0), 2.10, 3.35, s, false, nil, mBanners)

	-- =========================================================================
	-- 14. DECORATIONS (Wooden Car Signboard, Rooftop Warning Beacon, Fences)
	-- =========================================================================
	do
		local sign = makeSubModel("WoodenCarSign_FrontRight", mDecor)
		local sgCF = rootCF * CFrame.new(7.85 * s, 1.15 * s, 4.45 * s) * CFrame.Angles(0, math.rad(-14), 0)
		for _, lx in { -0.82, 0.82 } do
			makePart({ name = "EaselPost", size = Vector3.new(0.26 * s, 2.55 * s, 0.28 * s), cframe = sgCF * CFrame.new(lx * s, 1.28 * s, 0), color = WOOD_DARK, parent = sign })
		end
		makePart({ name = "BoardBack", size = Vector3.new(2.25 * s, 1.72 * s, 0.24 * s), cframe = sgCF * CFrame.new(0, 1.78 * s, 0.04 * s), color = WOOD_PRIMARY, parent = sign })
		makePart({ name = "BoardTopBar", size = Vector3.new(2.42 * s, 0.24 * s, 0.34 * s), cframe = sgCF * CFrame.new(0, 2.58 * s, 0.04 * s), color = WOOD_DARK, parent = sign })
		makePart({ name = "BoardBotBar", size = Vector3.new(2.42 * s, 0.24 * s, 0.34 * s), cframe = sgCF * CFrame.new(0, 0.96 * s, 0.04 * s), color = WOOD_DARK, parent = sign })
		buildCarEmblem3D(sgCF, CFrame.new(0, 1.78 * s, 0.18 * s), 0.78 * s, SIGN_CREAM, WOOD_DEEP, false, sign, "SmallSignCar_")
	end

	-- Rooftop Blinking Warning Light Mast on Top-Left Parapet
	do
		local beacon = makeSubModel("RooftopWarningLight", mDecor)
		local bCF = rootCF * CFrame.new(-4.85 * s, 12.15 * s, 2.20 * s)
		makePart({ name = "MastBase", size = Vector3.new(0.68 * s, 0.42 * s, 0.68 * s), cframe = bCF * CFrame.new(0, 0.21 * s, 0), color = IRON_DARK, parent = beacon })
		makePart({ name = "MastPole", size = Vector3.new(0.24 * s, 1.65 * s, 0.24 * s), cframe = bCF * CFrame.new(0, 1.20 * s, 0), color = GEAR_STEEL, parent = beacon })
		local dome = makePart({ name = "BeaconDome", size = Vector3.new(0.54 * s, 0.54 * s, 0.54 * s), cframe = bCF * CFrame.new(0, 2.22 * s, 0), color = BEACON_RED, material = Enum.Material.Neon, parent = beacon })
		dome:SetAttribute("VehicleShopBeacon", true)
		local bLight = Instance.new("PointLight")
		bLight.Name = "BeaconLight"
		bLight.Color = BEACON_RED
		bLight.Range = 10 * s
		bLight.Brightness = 1.4
		bLight.Shadows = false
		bLight:SetAttribute("VehicleShopBeaconLight", true)
		bLight:SetAttribute("BaseBrightness", 1.4)
		bLight.Parent = dome
	end

	-- Rustic Wooden Terrace Fences (Left, Right, Back, flush at Y = 1.15)
	for _, xSide in { -1, 1 } do
		local fName = if xSide < 0 then "SideFence_Left" else "SideFence_Right"
		local fence = makeSubModel(fName, mDecor)
		local fx = xSide * 8.75
		for i, fz in ipairs({ -4.2, -1.8, 0.6, 3.0 }) do
			makePart({ name = "FencePost_" .. i, size = Vector3.new(0.38 * s, 2.05 * s, 0.38 * s), cframe = rootCF * CFrame.new(fx * s, 2.18 * s, fz * s), color = WOOD_DARK, parent = fence })
		end
		for _, ry in { 1.85, 2.68 } do
			makePart({ name = "FenceRail", size = Vector3.new(0.24 * s, 0.28 * s, 7.4 * s), cframe = rootCF * CFrame.new(fx * s, ry * s, -0.6 * s), color = WOOD_PRIMARY, parent = fence })
		end
	end
	do
		local backFence = makeSubModel("BackFence", mDecor)
		for i, bx in ipairs({ -7.8, -5.2, -2.6, 0, 2.6, 5.2, 7.8 }) do
			makePart({ name = "FencePost_" .. i, size = Vector3.new(0.38 * s, 2.00 * s, 0.38 * s), cframe = rootCF * CFrame.new(bx * s, 2.15 * s, -5.42 * s), color = WOOD_DARK, parent = backFence })
		end
		for _, ry in { 1.82, 2.64 } do
			makePart({ name = "FenceRail", size = Vector3.new(15.8 * s, 0.28 * s, 0.24 * s), cframe = rootCF * CFrame.new(0, ry * s, -5.42 * s), color = WOOD_PRIMARY, parent = backFence })
		end
	end

	-- =========================================================================
	-- 15. TIRES (Stacked Tires on Front-Left, Front-Right, Side & Back)
	-- =========================================================================
	buildTireStack("TireStack_FrontLeft", rootCF * CFrame.new(-6.05 * s, 1.15 * s, 4.15 * s), 3, s, mTires)
	buildTireStack("TireStack_FrontRight", rootCF * CFrame.new(6.05 * s, 1.15 * s, 4.15 * s), 3, s, mTires)
	buildTireStack("TireStack_SideRight", rootCF * CFrame.new(7.85 * s, 1.15 * s, 0.85 * s), 2, s, mTires)
	buildTireStack("TireStack_BackLeft", rootCF * CFrame.new(-4.35 * s, 1.15 * s, -4.70 * s), 3, s, mTires)

	-- =========================================================================
	-- 16. PROPS (Traffic Cones, Oak Barrels & Wooden Crates, flush at Y = 1.15)
	-- =========================================================================
	buildTrafficCone("TrafficCone_FrontLeft", rootCF * CFrame.new(-7.95 * s, 1.15 * s, 4.35 * s), s, mProps)
	buildTrafficCone("TrafficCone_SideRight", rootCF * CFrame.new(8.05 * s, 1.15 * s, -3.20 * s), s * 0.92, mProps)
	buildWoodenBarrel("WoodenBarrel_FrontLeft", rootCF * CFrame.new(-7.75 * s, 1.15 * s, 2.75 * s), s * 0.96, mProps)
	buildWoodenBarrel("WoodenBarrel_SideLeft", rootCF * CFrame.new(-7.85 * s, 1.15 * s, -0.35 * s), s * 0.92, mProps)
	buildWoodenBarrel("WoodenBarrel_BackRight", rootCF * CFrame.new(7.85 * s, 1.15 * s, -4.45 * s), s * 0.96, mProps)
	buildWoodenCrate("WoodenCrate_BackRight", rootCF * CFrame.new(4.35 * s, 1.15 * s, -4.65 * s), 1.45, s, mProps)
	buildWoodenCrate("WoodenCrate_SideRight", rootCF * CFrame.new(7.85 * s, 1.15 * s, -1.65 * s), 1.35, s, mProps)

	-- =========================================================================
	-- 17. PLANTS (Corner Voxel Trees, Bushes, Roof Foliage & Side Vines)
	-- =========================================================================
	local function buildCornerTree(name: string, originCF: CFrame, sideSign: number)
		local tree = makeSubModel(name, mPlants)
		local trunkSegs = {
			{ pos = Vector3.new(0, 1.8, 0), sz = Vector3.new(1.05, 3.6, 1.05), col = WOOD_MID },
			{ pos = Vector3.new(sideSign * 0.25, 4.8, 0.15), sz = Vector3.new(0.95, 3.0, 0.95), col = WOOD_DARK },
			{ pos = Vector3.new(sideSign * 0.40, 7.4, 0.25), sz = Vector3.new(0.88, 2.6, 0.88), col = WOOD_MID },
		}
		for i, ts in ipairs(trunkSegs) do
			makePart({ name = "TreeTrunk_" .. i, size = ts.sz * s, cframe = originCF * CFrame.new(ts.pos * s), color = ts.col, parent = tree })
		end
		local clusters = {
			{ pos = Vector3.new(sideSign * 0.45, 9.25, 0.20), sz = Vector3.new(3.2, 1.9, 3.0), col = LEAF_DEEP },
			{ pos = Vector3.new(sideSign * 0.85, 10.45, -0.35), sz = Vector3.new(2.5, 1.6, 2.4), col = LEAF_MID },
			{ pos = Vector3.new(sideSign * 0.05, 10.85, 0.65), sz = Vector3.new(2.3, 1.4, 2.2), col = LEAF_LIME },
			{ pos = Vector3.new(sideSign * 1.15, 9.05, 0.85), sz = Vector3.new(1.8, 1.3, 1.8), col = LEAF_LIME },
		}
		for i, cl in ipairs(clusters) do
			makePart({ name = "LeafBlock_" .. i, size = cl.sz * s, cframe = originCF * CFrame.new(cl.pos * s), color = cl.col, parent = tree })
		end
	end
	buildCornerTree("CornerTree_Left", rootCF * CFrame.new(-7.75 * s, 1.15 * s, -2.15 * s), -1)
	buildCornerTree("CornerTree_Right", rootCF * CFrame.new(7.75 * s, 1.15 * s, -1.95 * s), 1)

	buildBushCluster("TropicalBush_FrontRight", rootCF * CFrame.new(7.95 * s, 1.15 * s, 3.05 * s), 1.15 * s, mPlants)
	buildBushCluster("TropicalBush_BackLeft", rootCF * CFrame.new(-6.20 * s, 1.15 * s, -4.95 * s), 1.15 * s, mPlants)
	buildBushCluster("TropicalBush_BackRight", rootCF * CFrame.new(6.20 * s, 1.15 * s, -4.95 * s), 1.15 * s, mPlants)
	buildBushCluster("TropicalBush_SideLeft", rootCF * CFrame.new(-7.95 * s, 1.15 * s, 1.35 * s), 1.05 * s, mPlants)

	do
		local roofPlants = makeSubModel("RoofGreenery", mPlants)
		local roofClusters = {
			{ pos = Vector3.new(6.55, 10.95, -0.60), sz = Vector3.new(1.9, 1.15, 2.0), col = LEAF_LIME },
			{ pos = Vector3.new(-6.45, 10.45, -2.95), sz = Vector3.new(1.9, 1.10, 1.9), col = LEAF_MID },
			{ pos = Vector3.new(-3.20, 9.65, -4.45), sz = Vector3.new(1.8, 0.90, 1.3), col = LEAF_LIME },
			{ pos = Vector3.new(5.15, 9.55, -4.25), sz = Vector3.new(1.7, 0.90, 1.4), col = LEAF_DEEP },
		}
		for i, rc in ipairs(roofClusters) do
			makePart({ name = "RoofFoliage_" .. i, size = rc.sz * s, cframe = rootCF * CFrame.new(rc.pos * s), color = rc.col, parent = roofPlants })
		end
	end

	for _, sideSign in { -1, 1 } do
		local vModel = makeSubModel(if sideSign < 0 then "WallVines_Left" else "WallVines_Right", mPlants)
		for vIdx = 1, 3 do
			local vz = -2.8 + (vIdx - 1) * 1.9
			local vh = 1.6 + (vIdx % 2) * 0.9
			makePart({
				name = "HangingVine_" .. vIdx,
				size = Vector3.new(0.28 * s, vh * s, 0.42 * s),
				cframe = rootCF * CFrame.new((sideSign * 7.28) * s, (8.3 - vh * 0.5) * s, vz * s),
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

return VoxelVehicleShopBuilder
