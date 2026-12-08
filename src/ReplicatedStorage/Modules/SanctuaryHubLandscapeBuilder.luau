--!strict
-- SanctuaryHubLandscapeBuilder.luau
-- Procedurally builds the redesigned Shallow-Arc Lush Voxel Sanctuary environment inside
-- Workspace.GameWorld.SanctuaryHub:
--   1. SanctuaryRoadAndPlazas (straight boulevard spine + widened central & end plazas)
--   2. CentralPlazaLandmark (multi-tiered fountain + glowing 3D voxel paw & crystal monument)
--   3. PlotTerritoryFences (consistent voxel timber boundary fences & warm lamps for all 6 plots)
--   4. PlotConnectingPaths (flush stone walkways linking every plot entrance to the central spine)
--   5. HubPerimeterNature (lush voxel trees, shrubs, flowers, rocks, pergola nook, mosaic turf)
--   6. SanctuaryGrandGate (grand voxel transition archway at Z=143.8 clearing shops & exit barrier)
--   7. HubCliffEdges (layered voxel cliffs, hanging vines & floating-island rock outcrops)
--
-- Non-destructive: preserves Plots, TrailShop, LassoShop, VehicleShop, FuseAndMergePlaza,
-- LeaderboardWall, all *ShopZones, SanctuaryExitGate, HubFloor, and HubWall*.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PlotVisualBuilder = require(ReplicatedStorage.Modules.PlotVisualBuilder)
local ClassicStudBiomeBuilder = require(ReplicatedStorage.Modules.ClassicStudBiomeBuilder)

local SanctuaryHubLandscapeBuilder = {}

local makePart = PlotVisualBuilder.MakePart

local MANAGED_CONTAINERS = {
	"SanctuaryRoadAndPlazas",
	"CentralLandmark",
	"PlotTerritoryFences",
	"PlotConnectingPaths",
	"HubPerimeterNature",
	"SanctuaryGrandGate",
	"HubCliffEdges",
}

local LEGACY_PARTS_TO_REMOVE = {
	"BoulevardCurb_-22.5",
	"BoulevardCurb_22.5",
	"HubEdgeTrim_-131",
	"HubEdgeTrim_131",
	"HubEdgeTrim_Back",
	"CentralPlazaLandmark",
}

-- Color Palette (Warm Wild Rescue Voxel Aesthetic)
local STONE_WARM = Color3.fromRGB(184, 178, 168)
local STONE_MID = Color3.fromRGB(154, 150, 144)
local STONE_DARK = Color3.fromRGB(102, 104, 114)
local STONE_DEEP = Color3.fromRGB(68, 72, 82)
local STONE_CREAM = Color3.fromRGB(224, 214, 188)
local STONE_GOLD_TRIM = Color3.fromRGB(218, 176, 86)

local WOOD_WARM = Color3.fromRGB(168, 102, 52)
local WOOD_DARK = Color3.fromRGB(108, 64, 34)
local WOOD_DEEP = Color3.fromRGB(72, 42, 24)

local GOLD_GLOW = Color3.fromRGB(255, 206, 78)
local LANTERN_GLOW = Color3.fromRGB(255, 212, 92)
local CRYSTAL_CYAN = Color3.fromRGB(78, 244, 228)
local CRYSTAL_EMERALD = Color3.fromRGB(92, 248, 162)
local WATER_AQUA = Color3.fromRGB(64, 198, 224)

local BANNER_RED = Color3.fromRGB(204, 42, 48)
local BANNER_RED_DARK = Color3.fromRGB(158, 28, 34)
local BANNER_GOLD = Color3.fromRGB(246, 194, 52)

local GRASS_SHADES = {
	Color3.fromRGB(104, 186, 82),
	Color3.fromRGB(84, 158, 72),
	Color3.fromRGB(118, 198, 90),
	Color3.fromRGB(96, 172, 78),
}

local LEAF_LIME = Color3.fromRGB(116, 208, 58)
local LEAF_MID = Color3.fromRGB(76, 168, 52)
local LEAF_DEEP = Color3.fromRGB(52, 128, 40)

local CENTRAL_PLAZA_Z = -6

local function newContainer(name: string, parent: Instance): Folder
	local existing = parent:FindFirstChild(name)
	if existing then
		existing:Destroy()
	end
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = parent
	return f
end

local function makeNonCollidePart(props: {
	name: string,
	size: Vector3,
	cframe: CFrame,
	color: Color3,
	material: Enum.Material?,
	materialVariant: string?,
	studded: boolean?,
	transparency: number?,
	castShadow: boolean?,
	shape: Enum.PartType?,
	parent: Instance,
}): Part
	local p = makePart({
		name = props.name,
		size = props.size,
		cframe = props.cframe,
		color = props.color,
		material = props.material,
		materialVariant = props.materialVariant,
		studded = props.studded,
		canCollide = false,
		canQuery = false,
		transparency = props.transparency,
		shape = props.shape,
		parent = props.parent,
	})
	p.CanTouch = false
	p.CastShadow = if props.castShadow ~= nil then props.castShadow else false
	return p
end

local function sanitizeDecorModel(model: Model, stripPointLights: boolean?): Model
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
		elseif stripPointLights and d:IsA("PointLight") then
			d:Destroy()
		end
	end
	return model
end

local function addWarmPointLight(parent: Instance, range: number, brightness: number, color: Color3?, attrTag: string?): PointLight
	local pl = Instance.new("PointLight")
	pl.Color = color or LANTERN_GLOW
	pl.Range = range
	pl.Brightness = brightness
	pl.Shadows = false
	pl:SetAttribute("BaseBrightness", brightness)
	if attrTag then
		pl:SetAttribute(attrTag, true)
	end
	pl.Parent = parent
	return pl
end

local function buildVoxelPawRel(
	cf: CFrame,
	scale: number,
	color: Color3,
	mat: Enum.Material,
	parent: Instance,
	prefix: string,
	thickness: number?
)
	local s = scale
	local th = thickness or (0.42 * s)
	-- Main palm pad
	makeNonCollidePart({
		name = prefix .. "_Palm",
		size = Vector3.new(1.55 * s, 1.15 * s, th),
		cframe = cf * CFrame.new(0, -0.35 * s, 0),
		color = color,
		material = mat,
		parent = parent,
	})
	makeNonCollidePart({
		name = prefix .. "_PalmTop",
		size = Vector3.new(1.15 * s, 0.45 * s, th),
		cframe = cf * CFrame.new(0, 0.35 * s, 0),
		color = color,
		material = mat,
		parent = parent,
	})
	-- 4 toe beans arched above palm
	local toes = {
		Vector3.new(-0.92, 0.55, 0),
		Vector3.new(-0.34, 1.02, 0),
		Vector3.new(0.34, 1.02, 0),
		Vector3.new(0.92, 0.55, 0),
	}
	for i, t in ipairs(toes) do
		makeNonCollidePart({
			name = prefix .. "_Toe_" .. i,
			size = Vector3.new(0.46 * s, 0.54 * s, th),
			cframe = cf * CFrame.new(t * s),
			color = color,
			material = mat,
			parent = parent,
		})
	end
end

local function buildVoxelPlanterBox(pos: Vector3, yawRad: number, width: number, depth: number, parent: Instance, tag: string)
	local baseCF = CFrame.new(pos) * CFrame.Angles(0, yawRad, 0)
	makeNonCollidePart({
		name = tag .. "_StoneRim",
		size = Vector3.new(width, 0.9, depth),
		cframe = baseCF * CFrame.new(0, 0.45, 0),
		color = STONE_MID,
		material = Enum.Material.Cobblestone,
		parent = parent,
	})
	makeNonCollidePart({
		name = tag .. "_WoodTrim",
		size = Vector3.new(width + 0.3, 0.3, depth + 0.3),
		cframe = baseCF * CFrame.new(0, 0.95, 0),
		color = WOOD_DARK,
		material = Enum.Material.Wood,
		parent = parent,
	})
	makeNonCollidePart({
		name = tag .. "_Soil",
		size = Vector3.new(width - 0.8, 0.4, depth - 0.8),
		cframe = baseCF * CFrame.new(0, 0.9, 0),
		color = Color3.fromRGB(92, 62, 42),
		parent = parent,
	})
	local shrubCols = { LEAF_LIME, LEAF_MID, LEAF_DEEP }
	local flowerCols = { Color3.fromRGB(255, 118, 152), Color3.fromRGB(255, 222, 74), Color3.fromRGB(168, 214, 255) }
	local countX = math.max(2, math.floor(width / 1.8))
	for i = 1, countX do
		local xOff = -width * 0.36 + (i - 1) * (width * 0.72 / math.max(1, countX - 1))
		makeNonCollidePart({
			name = tag .. "_Bush_" .. i,
			size = Vector3.new(1.45, 1.0 + (i % 2) * 0.35, depth * 0.72),
			cframe = baseCF * CFrame.new(xOff, 1.45, 0),
			color = shrubCols[((i - 1) % #shrubCols) + 1],
			parent = parent,
		})
		makeNonCollidePart({
			name = tag .. "_Bloom_" .. i,
			size = Vector3.new(0.45, 0.35, 0.45),
			cframe = baseCF * CFrame.new(xOff + 0.25, 2.05 + (i % 2) * 0.2, 0.15),
			color = flowerCols[((i - 1) % #flowerCols) + 1],
			parent = parent,
		})
	end
end

local function buildVoxelBench(pos: Vector3, yawRad: number, parent: Instance, tag: string)
	local cf = CFrame.new(pos) * CFrame.Angles(0, yawRad, 0)
	for _, xSide in ipairs({ -2.0, 2.0 }) do
		makeNonCollidePart({
			name = tag .. "_Leg",
			size = Vector3.new(0.55, 1.0, 1.7),
			cframe = cf * CFrame.new(xSide, 0.5, 0),
			color = STONE_DARK,
			material = Enum.Material.Cobblestone,
			parent = parent,
		})
	end
	makeNonCollidePart({
		name = tag .. "_Seat",
		size = Vector3.new(5.2, 0.35, 1.85),
		cframe = cf * CFrame.new(0, 1.15, 0),
		color = WOOD_WARM,
		material = Enum.Material.Wood,
		parent = parent,
	})
	makeNonCollidePart({
		name = tag .. "_BackRest",
		size = Vector3.new(5.2, 1.15, 0.35),
		cframe = cf * CFrame.new(0, 2.15, -0.75) * CFrame.Angles(math.rad(-10), 0, 0),
		color = WOOD_DARK,
		material = Enum.Material.Wood,
		parent = parent,
	})
end

local function buildSanctuaryLampPost(pos: Vector3, parent: Instance, tag: string, withLight: boolean?)
	local cf = CFrame.new(pos)
	makeNonCollidePart({
		name = tag .. "_Base",
		size = Vector3.new(1.7, 0.9, 1.7),
		cframe = cf * CFrame.new(0, 0.45, 0),
		color = STONE_MID,
		material = Enum.Material.Cobblestone,
		parent = parent,
	})
	makeNonCollidePart({
		name = tag .. "_Pole",
		size = Vector3.new(0.75, 6.2, 0.75),
		cframe = cf * CFrame.new(0, 4.0, 0),
		color = WOOD_DARK,
		material = Enum.Material.Wood,
		parent = parent,
	})
	makeNonCollidePart({
		name = tag .. "_Cap",
		size = Vector3.new(1.75, 0.45, 1.75),
		cframe = cf * CFrame.new(0, 7.25, 0),
		color = STONE_DEEP,
		parent = parent,
	})
	local orb = makeNonCollidePart({
		name = tag .. "_Orb",
		size = Vector3.new(1.15, 1.25, 1.15),
		cframe = cf * CFrame.new(0, 8.05, 0),
		color = LANTERN_GLOW,
		material = Enum.Material.Neon,
		parent = parent,
	})
	makeNonCollidePart({
		name = tag .. "_Roof",
		size = Vector3.new(1.9, 0.45, 1.9),
		cframe = cf * CFrame.new(0, 8.85, 0),
		color = STONE_DEEP,
		parent = parent,
	})
	if withLight then
		addWarmPointLight(orb, 20, 0.85, LANTERN_GLOW, "HubLampLight")
	end
end

-- ============================================================================
-- 1. ROADS, CENTRAL PLAZA & END PLAZAS
-- ============================================================================
local function buildRoadAndPlazas(hub: Instance)
	local folder = newContainer("SanctuaryRoadAndPlazas", hub)

	local boulevard = hub:FindFirstChild("CentralBoulevard")
	if boulevard and boulevard:IsA("BasePart") then
		boulevard.Size = Vector3.new(44, 0.6, 290)
		boulevard.CFrame = CFrame.new(0, 0.25, 5)
		boulevard.Color = STONE_WARM
		boulevard.Material = Enum.Material.SmoothPlastic
		boulevard.MaterialVariant = ""
		boulevard.TopSurface = Enum.SurfaceType.Smooth
		boulevard.CanCollide = true
	end

	-- Keep IndexMerchantZone & VehicleShopZone cleanly visible above plaza/road paving
	local imz = hub:FindFirstChild("IndexMerchantZone")
	if imz and imz:IsA("BasePart") then
		imz.Position = Vector3.new(imz.Position.X, 0.58, imz.Position.Z)
	end
	local imzIn = hub:FindFirstChild("IndexMerchantZone_Inner")
	if imzIn and imzIn:IsA("BasePart") then
		imzIn.Position = Vector3.new(imzIn.Position.X, 0.59, imzIn.Position.Z)
	end

	-- Subtle flush stone paver inlays along straight Central Boulevard (between plazas)
	for z = -114, 102, 12 do
		if math.abs(z - CENTRAL_PLAZA_Z) > 26 then
			makeNonCollidePart({
				name = "BoulevardRunner_" .. z,
				size = Vector3.new(12, 0.04, 8),
				cframe = CFrame.new(0, 0.56, z),
				color = Color3.fromRGB(198, 192, 180),
				parent = folder,
			})
			for _, xs in ipairs({ -15, 15 }) do
				makeNonCollidePart({
					name = "BoulevardSideTile_" .. z .. "_" .. xs,
					size = Vector3.new(7, 0.04, 9),
					cframe = CFrame.new(xs, 0.56, z + 3),
					color = Color3.fromRGB(168, 162, 152),
					parent = folder,
				})
			end
		end
	end

	-- Widened Chamfered-Octagonal Central Plaza centered at (0, 0.55, -6), spanning X=[-30..+30], Z=[-36..+24]
	local plazaSlabs = {
		{ name = "PlazaWing_Mid", size = Vector3.new(60, 0.6, 36), pos = Vector3.new(0, 0.245, CENTRAL_PLAZA_Z), collide = true },
		{ name = "PlazaWing_Step1", size = Vector3.new(54, 0.6, 48), pos = Vector3.new(0, 0.243, CENTRAL_PLAZA_Z), collide = true },
		{ name = "PlazaWing_Step2", size = Vector3.new(48, 0.6, 56), pos = Vector3.new(0, 0.241, CENTRAL_PLAZA_Z), collide = true },
	}
	for _, s in ipairs(plazaSlabs) do
		makePart({
			name = s.name,
			size = s.size,
			cframe = CFrame.new(s.pos),
			color = STONE_WARM,
			material = Enum.Material.SmoothPlastic,
			canCollide = s.collide,
			parent = folder,
		}).CastShadow = false
	end

	-- Concentric decorative plaza medallion mosaic (CanCollide=false, flush on Y=0.56)
	local ringOuter = makeNonCollidePart({
		name = "PlazaMedallionOuter",
		size = Vector3.new(0.06, 52, 52),
		cframe = CFrame.new(0, 0.556, CENTRAL_PLAZA_Z) * CFrame.Angles(0, 0, math.rad(90)),
		color = Color3.fromRGB(164, 158, 148),
		shape = Enum.PartType.Cylinder,
		parent = folder,
	})
	ringOuter.Transparency = 0
	makeNonCollidePart({
		name = "PlazaMedallionMid",
		size = Vector3.new(0.07, 40, 40),
		cframe = CFrame.new(0, 0.562, CENTRAL_PLAZA_Z) * CFrame.Angles(0, 0, math.rad(90)),
		color = Color3.fromRGB(168, 162, 152),
		shape = Enum.PartType.Cylinder,
		parent = folder,
	})
	makeNonCollidePart({
		name = "PlazaMedallionInner",
		size = Vector3.new(0.08, 22, 22),
		cframe = CFrame.new(0, 0.568, CENTRAL_PLAZA_Z) * CFrame.Angles(0, 0, math.rad(90)),
		color = Color3.fromRGB(142, 148, 140),
		shape = Enum.PartType.Cylinder,
		parent = folder,
	})

	-- Diagonal & cardinal compass spokes inside Central Plaza
	for _, deg in ipairs({ 0, 45, 90, 135 }) do
		makeNonCollidePart({
			name = "PlazaSpoke_" .. deg,
			size = Vector3.new(2.2, 0.05, 50),
			cframe = CFrame.new(0, 0.565, CENTRAL_PLAZA_Z) * CFrame.Angles(0, math.rad(deg), 0),
			color = Color3.fromRGB(186, 174, 142),
			parent = folder,
		})
	end

	-- Flush Stone Courtyard Pad beneath VehicleShop (X=[15.5..30.0], Z=[25..47]) joining seamlessly to CentralBoulevard
	makeNonCollidePart({
		name = "VehicleShopApron",
		size = Vector3.new(14.5, 0.54, 22.0),
		cframe = CFrame.new(22.75, 0.26, 36.0),
		color = STONE_MID,
		parent = folder,
	})

	-- Central Plaza diagonal benches, flower planters & 4 warm plaza lantern posts (clear of paths & Index zone!)
	local diagOffsets = {
		{ dx = -22, dz = -27, yaw = math.rad(45) },
		{ dx = 22, dz = -27, yaw = math.rad(-45) },
		{ dx = -22, dz = 16, yaw = math.rad(135) },
		{ dx = 22, dz = 16, yaw = math.rad(-135) },
	}
	for idx, d in ipairs(diagOffsets) do
		local px, pz = d.dx, CENTRAL_PLAZA_Z + d.dz
		buildSanctuaryLampPost(Vector3.new(px, 0.55, pz), folder, "PlazaLamp_" .. idx, true)
		local pVec = Vector3.new(px, 0.55, pz)
		local inward = CFrame.lookAt(pVec, Vector3.new(0, 0.55, CENTRAL_PLAZA_Z))
		local benchPos = (inward * CFrame.new(3.8, 0, 1.6)).Position
		local _, by, _ = inward:ToEulerAnglesYXZ()
		buildVoxelBench(Vector3.new(benchPos.X, 0.55, benchPos.Z), by + math.pi, folder, "PlazaBench_" .. idx)
		local planPos = (inward * CFrame.new(-3.8, 0, 0.8)).Position
		buildVoxelPlanterBox(Vector3.new(planPos.X, 0.55, planPos.Z), by, 4.4, 2.2, folder, "PlazaPlanter_" .. idx)
	end

	-- South Rear Entry Terrace Plaza (Z = -136..-118, widening to X = [-36..+36])
	makePart({
		name = "RearTerraceDeck",
		size = Vector3.new(72, 0.6, 20),
		cframe = CFrame.new(0, 0.245, -128),
		color = STONE_WARM,
		material = Enum.Material.SmoothPlastic,
		canCollide = true,
		parent = folder,
	}).CastShadow = false
	makeNonCollidePart({
		name = "RearTerraceMedallion",
		size = Vector3.new(0.06, 22, 22),
		cframe = CFrame.new(0, 0.56, -128) * CFrame.Angles(0, 0, math.rad(90)),
		color = STONE_CREAM,
		shape = Enum.PartType.Cylinder,
		parent = folder,
	})
	-- Rear wooden overlook railing (Z=-137) + benches + warm lanterns
	for x = -30, 30, 10 do
		makeNonCollidePart({
			name = "RearRailPost_" .. x,
			size = Vector3.new(0.85, 2.8, 0.85),
			cframe = CFrame.new(x, 1.95, -136.8),
			color = WOOD_DARK,
			material = Enum.Material.Wood,
			parent = folder,
		})
	end
	makeNonCollidePart({
		name = "RearRailBeam",
		size = Vector3.new(61, 0.45, 0.55),
		cframe = CFrame.new(0, 2.95, -136.8),
		color = WOOD_WARM,
		material = Enum.Material.Wood,
		parent = folder,
	})
	for _, xs in ipairs({ -30, 30 }) do
		buildSanctuaryLampPost(Vector3.new(xs, 0.55, -134), folder, "RearLamp_" .. xs, true)
		buildVoxelBench(Vector3.new(xs * 0.45, 0.55, -133.5), 0, folder, "RearBench_" .. xs)
		buildVoxelPlanterBox(Vector3.new(xs * 0.8, 0.55, -120.5), 0, 5.2, 2.2, folder, "RearPlanter_" .. xs)
	end

	-- North Front Shop & Gate Courtyard Apron (flush stone courtyard connecting LassoShop & TrailShop smoothly)
	makeNonCollidePart({
		name = "NorthPlazaApron",
		size = Vector3.new(88, 0.14, 34),
		cframe = CFrame.new(0, 0.06, 126),
		color = Color3.fromRGB(168, 162, 152),
		parent = folder,
	})
	makeNonCollidePart({
		name = "NorthPlazaCenterCarpet",
		size = Vector3.new(18, 0.05, 34),
		cframe = CFrame.new(0, 0.56, 125),
		color = STONE_CREAM,
		parent = folder,
	})
	for _, xs in ipairs({ -20, 20 }) do
		buildVoxelPlanterBox(Vector3.new(xs, 0.55, 114), 0, 4.0, 2.0, folder, "NorthPlazaPlanter_" .. xs)
	end

	-- Segmented warm stone boulevard curbs (ONLY where no plot entrance or plaza widens)
	local curbSegments = {
		{ z1 = -118, z2 = -92 },
		{ z1 = -68, z2 = -36 },
		{ z1 = 24, z2 = 56 },
		{ z1 = 80, z2 = 108 },
	}
	for idx, seg in ipairs(curbSegments) do
		local len = seg.z2 - seg.z1
		local zMid = (seg.z1 + seg.z2) * 0.5
		for _, xSide in ipairs({ -22.4, 22.4 }) do
			-- Skip right-side curb directly in front of VehicleShopZone (Z=24..48)
			if not (xSide > 0 and idx == 3) then
				makeNonCollidePart({
					name = string.format("SegmentedCurb_%d_%d", idx, xSide),
					size = Vector3.new(1.5, 0.65, len),
					cframe = CFrame.new(xSide, 0.35, zMid),
					color = STONE_CREAM,
					material = Enum.Material.Cobblestone,
					parent = folder,
				})
			end
		end
	end
end

-- ============================================================================
-- 2. CENTRAL LANDMARK: COMPACT VOXEL SANCTUARY PAW CRYSTAL MONUMENT
-- ============================================================================
local function buildCentralLandmark(hub: Instance)
	local imported = hub:FindFirstChild("CentralLandmark")
	if imported and imported:GetAttribute("LandmarkAssetId") then
		return
	end
	for _, oldName in ipairs({ "CentralPlazaLandmark", "CentralLandmark" }) do
		local existing = hub:FindFirstChild(oldName)
		if existing then
			existing:Destroy()
		end
	end

	local m = Instance.new("Model")
	m.Name = "CentralLandmark"

	local cx, cz = 0, CENTRAL_PLAZA_Z
	local floorY = 0.61 -- Flush atop PlazaMedallionInner (topY = 0.61)

	-- Non-colliding center pivot core (walk-through friendly SafeZone monument)
	local coreCollider = makeNonCollidePart({
		name = "LandmarkPivotCore",
		size = Vector3.new(2, 2, 2),
		cframe = CFrame.new(cx, floorY + 2.5, cz),
		color = STONE_DARK,
		transparency = 1,
		parent = m,
	})
	m.PrimaryPart = coreCollider

	-- Palette accents matched to Wild Rescue Sanctuary Concept
	local STONE_LIGHT_RIM = Color3.fromRGB(196, 192, 184)
	local GOLD_RING_TOP = Color3.fromRGB(255, 206, 56)
	local GOLD_RING_BOT = Color3.fromRGB(222, 134, 24)
	local CRYSTAL_OUTER = Color3.fromRGB(34, 158, 255)
	local CRYSTAL_CORE = Color3.fromRGB(98, 248, 255)
	local CRYSTAL_HIGHLIGHT = Color3.fromRGB(178, 252, 255)
	local WHITE_PAW = Color3.fromRGB(252, 248, 240)
	local WOOD_CAP_GOLD = Color3.fromRGB(238, 158, 46)
	local WOOD_CAP_TOP = Color3.fromRGB(255, 204, 76)

	local function addStoneBlock(name: string, size: Vector3, localCF: CFrame, col: Color3?, mat: Enum.Material?, target: Instance?)
		return makeNonCollidePart({
			name = name,
			size = size,
			cframe = CFrame.new(cx, floorY, cz) * localCF,
			color = col or STONE_MID,
			material = mat or Enum.Material.Cobblestone,
			parent = target or m,
		})
	end

	local function isStairCorridor(xOff: number, zOff: number): boolean
		return math.abs(xOff) < 2.65 and math.abs(zOff) > 4.2
	end

	-- ------------------------------------------------------------------------
	-- LAYER 1: CIRCULAR STEPPED STONE PLAZA (~18.2 x 18.2 studs) + LUSH BORDER
	-- ------------------------------------------------------------------------
	local baseDisc = makeNonCollidePart({
		name = "PlazaSolidFloor",
		size = Vector3.new(0.44, 17.0, 17.0),
		cframe = CFrame.new(cx, floorY + 0.22, cz) * CFrame.Angles(0, 0, math.rad(90)),
		color = STONE_DARK,
		material = Enum.Material.Cobblestone,
		shape = Enum.PartType.Cylinder,
		parent = m,
	})
	baseDisc.CastShadow = true

	-- Inner paved cream walkway ring + recessed warm gold curb ring
	local walkwayDisc = makeNonCollidePart({
		name = "PlazaWalkwayRing",
		size = Vector3.new(0.32, 12.2, 12.2),
		cframe = CFrame.new(cx, floorY + 0.62, cz) * CFrame.Angles(0, 0, math.rad(90)),
		color = STONE_CREAM,
		material = Enum.Material.SmoothPlastic,
		shape = Enum.PartType.Cylinder,
		parent = m,
	})
	walkwayDisc.CastShadow = false

	for segIdx = 1, 20 do
		local ang = math.rad((segIdx - 1) * 18)
		local gx = math.sin(ang) * 5.98
		local gz = math.cos(ang) * 5.98
		addStoneBlock(
			"PlazaGoldTrim_" .. segIdx,
			Vector3.new(1.92, 0.22, 0.36),
			CFrame.new(gx, 0.72, gz) * CFrame.Angles(0, ang, 0),
			STONE_GOLD_TRIM,
			Enum.Material.SmoothPlastic
		)
	end

	-- 24 chunky voxel outer stone border blocks forming a ~18.2 stud circular rim
	local rimColors = { STONE_LIGHT_RIM, STONE_WARM, STONE_MID }
	for i = 1, 24 do
		local ang = math.rad((i - 1) * 15)
		local r = 8.48 + (if i % 2 == 0 then 0.08 else -0.05)
		local h = 0.54 + (if i % 3 == 0 then 0.08 else 0)
		local block = addStoneBlock(
			"PlazaRimBrick_" .. i,
			Vector3.new(2.38, h, 1.38),
			CFrame.new(math.sin(ang) * r, h * 0.5, math.cos(ang) * r) * CFrame.Angles(0, ang, 0),
			rimColors[((i - 1) % #rimColors) + 1],
			Enum.Material.Cobblestone
		)
		block.CastShadow = true
	end

	-- Front (+Z) & Back (-Z) stepped stone entrances + glowing cyan threshold tiles
	for sIdx, zSign in ipairs({ 1, -1 }) do
		local tag = if zSign > 0 then "Front" else "Back"
		addStoneBlock(tag .. "Step_1", Vector3.new(4.8, 0.40, 1.45), CFrame.new(0, 0.20, zSign * 8.15), STONE_LIGHT_RIM, Enum.Material.Cobblestone)
		addStoneBlock(tag .. "Step_2", Vector3.new(4.4, 0.42, 1.35), CFrame.new(0, 0.56, zSign * 6.95), STONE_WARM, Enum.Material.Cobblestone)
		addStoneBlock(tag .. "Step_3", Vector3.new(4.0, 0.40, 1.25), CFrame.new(0, 0.88, zSign * 5.75), STONE_CREAM, Enum.Material.SmoothPlastic)
		addStoneBlock(tag .. "CyanTile", Vector3.new(2.15, 0.14, 1.05), CFrame.new(0, 0.82, zSign * 5.80), CRYSTAL_CORE, Enum.Material.Neon)
		-- Curb cheek stones framing the steps
		for _, xSide in ipairs({ -2.45, 2.45 }) do
			addStoneBlock(string.format("%sCheek_%d_%d", tag, sIdx, xSide), Vector3.new(0.85, 0.72, 2.2), CFrame.new(xSide, 0.68, zSign * 6.5), STONE_MID, Enum.Material.Cobblestone)
		end
	end

	-- Lush voxel grass patches, moss rocks & wildflowers along Left/Right plaza arcs
	local plazaRng = Random.new(54321)
	local grassClusterAngles = {
		38, 52, 68, 82, 98, 114, 130, 144,
		-38, -52, -68, -82, -98, -114, -130, -144,
	}
	for idx, deg in ipairs(grassClusterAngles) do
		local rad = math.rad(deg)
		local rBase = 6.95 + (idx % 2) * 0.42
		local gx, gz = math.sin(rad) * rBase, math.cos(rad) * rBase
		if not isStairCorridor(gx, gz) then
			local gCol = GRASS_SHADES[((idx - 1) % #GRASS_SHADES) + 1]
			local bushH = 0.65 + (idx % 3) * 0.28
			addStoneBlock("PlazaGrass_" .. idx, Vector3.new(1.75, bushH, 1.65), CFrame.new(gx, 0.42 + bushH * 0.5, gz) * CFrame.Angles(0, rad, 0), gCol, Enum.Material.SmoothPlastic)
			if idx % 2 == 1 then
				local topCol = if idx % 4 == 1 then LEAF_LIME else LEAF_MID
				addStoneBlock("PlazaShrubTop_" .. idx, Vector3.new(1.05, 0.62, 1.05), CFrame.new(gx * 0.96, 0.92 + bushH * 0.4, gz * 0.96), topCol, Enum.Material.SmoothPlastic)
			end
			-- Voxel wildflowers (white & warm yellow)
			if idx % 3 ~= 0 then
				local fx = gx + plazaRng:NextNumber(-0.45, 0.45)
				local fz = gz + plazaRng:NextNumber(-0.45, 0.45)
				local stemH = 0.35
				addStoneBlock("PlazaStem_" .. idx, Vector3.new(0.14, stemH, 0.14), CFrame.new(fx, 0.95 + bushH * 0.45, fz), LEAF_DEEP, Enum.Material.SmoothPlastic)
				addStoneBlock("PlazaPetal_" .. idx, Vector3.new(0.42, 0.18, 0.42), CFrame.new(fx, 1.15 + bushH * 0.45, fz), if idx % 2 == 0 then WHITE_PAW else Color3.fromRGB(255, 224, 78), Enum.Material.SmoothPlastic)
			end
		end
	end
	-- Decorative blocky boulders around the perimeter greenery
	for rIdx, spec in ipairs({
		{ deg = 45, r = 7.65, s = Vector3.new(1.25, 0.95, 1.15) },
		{ deg = -45, r = 7.65, s = Vector3.new(1.15, 0.90, 1.25) },
		{ deg = 132, r = 7.55, s = Vector3.new(1.30, 0.95, 1.15) },
		{ deg = -132, r = 7.55, s = Vector3.new(1.20, 0.88, 1.20) },
	}) do
		local rad = math.rad(spec.deg)
		addStoneBlock("PlazaBoulder_" .. rIdx, spec.s, CFrame.new(math.sin(rad) * spec.r, 0.45 + spec.s.Y * 0.5, math.cos(rad) * spec.r) * CFrame.Angles(0, rad * 0.6, 0), STONE_MID, Enum.Material.Cobblestone)
	end

	-- ------------------------------------------------------------------------
	-- LAYER 2: 6 WOODEN PAW-PRINT POSTS & SIDE TIMBER FENCE RAILS
	-- ------------------------------------------------------------------------
	local postSpecs = {
		{ tag = "FR", angDeg = 28, faceDeg = 18 },
		{ tag = "ER", angDeg = 90, faceDeg = 90 },
		{ tag = "BR", angDeg = 152, faceDeg = 162 },
		{ tag = "FL", angDeg = -28, faceDeg = -18 },
		{ tag = "WL", angDeg = -90, faceDeg = -90 },
		{ tag = "BL", angDeg = -152, faceDeg = -162 },
	}
	local postPositions: { [string]: Vector3 } = {}
	for _, ps in ipairs(postSpecs) do
		local aRad = math.rad(ps.angDeg)
		local pLocal = Vector3.new(math.sin(aRad) * 7.25, 0.45, math.cos(aRad) * 7.25)
		postPositions[ps.tag] = pLocal
		local postCF = CFrame.new(cx + pLocal.X, floorY + pLocal.Y, cz + pLocal.Z) * CFrame.Angles(0, math.rad(ps.faceDeg), 0)

		makeNonCollidePart({
			name = "PostPlinth_" .. ps.tag,
			size = Vector3.new(1.68, 0.50, 1.68),
			cframe = postCF * CFrame.new(0, 0.25, 0),
			color = WOOD_DARK,
			material = Enum.Material.Wood,
			parent = m,
		})
		makeNonCollidePart({
			name = "PostBody_" .. ps.tag,
			size = Vector3.new(1.44, 1.95, 1.44),
			cframe = postCF * CFrame.new(0, 1.45, 0),
			color = Color3.fromRGB(178, 102, 42),
			material = Enum.Material.Wood,
			parent = m,
		}).CastShadow = true
		makeNonCollidePart({
			name = "PostCap_" .. ps.tag,
			size = Vector3.new(1.66, 0.34, 1.66),
			cframe = postCF * CFrame.new(0, 2.58, 0),
			color = WOOD_CAP_GOLD,
			material = Enum.Material.Wood,
			parent = m,
		})
		makeNonCollidePart({
			name = "PostFinial_" .. ps.tag,
			size = Vector3.new(1.10, 0.20, 1.10),
			cframe = postCF * CFrame.new(0, 2.85, 0),
			color = WOOD_CAP_TOP,
			material = Enum.Material.SmoothPlastic,
			parent = m,
		})
		-- Outward-facing 3D white voxel paw print on each post (+Z face in local postCF)
		buildVoxelPawRel(postCF * CFrame.new(0, 1.45, 0.74), 0.44, WHITE_PAW, Enum.Material.SmoothPlastic, m, "PostPaw_" .. ps.tag, 0.14)
	end

	-- Connect posts into tidy Left & Right fence arcs
	local railPairs = {
		{ "FR", "ER" },
		{ "ER", "BR" },
		{ "FL", "WL" },
		{ "WL", "BL" },
	}
	for rIdx, pair in ipairs(railPairs) do
		local pA = Vector3.new(cx, floorY, cz) + postPositions[pair[1]]
		local pB = Vector3.new(cx, floorY, cz) + postPositions[pair[2]]
		local dist = (pB - pA).Magnitude
		local mid = (pA + pB) * 0.5
		local railCF = CFrame.lookAt(mid, pB)
		makeNonCollidePart({
			name = "FenceRailTop_" .. rIdx,
			size = Vector3.new(0.36, 0.34, dist),
			cframe = railCF * CFrame.new(0, 1.85, 0),
			color = Color3.fromRGB(178, 102, 42),
			material = Enum.Material.Wood,
			parent = m,
		})
		makeNonCollidePart({
			name = "FenceRailBot_" .. rIdx,
			size = Vector3.new(0.30, 0.28, dist),
			cframe = railCF * CFrame.new(0, 0.95, 0),
			color = WOOD_DARK,
			material = Enum.Material.Wood,
			parent = m,
		})
	end

	-- ------------------------------------------------------------------------
	-- LAYER 3: MULTI-TIERED CARVED STONE PEDESTAL TOWER + MOSSY VINES
	-- ------------------------------------------------------------------------
	-- Tier 1 Stepped Base Plinth (localY = 0.85 .. 2.25)
	addStoneBlock("PedestalPlinthA", Vector3.new(6.8, 0.72, 4.8), CFrame.new(0, 1.20, 0), STONE_MID, Enum.Material.Cobblestone)
	addStoneBlock("PedestalPlinthB", Vector3.new(4.8, 0.72, 6.8), CFrame.new(0, 1.20, 0), STONE_MID, Enum.Material.Cobblestone)
	addStoneBlock("PedestalPlinthCore", Vector3.new(6.1, 0.85, 6.1), CFrame.new(0, 1.35, 0), STONE_LIGHT_RIM, Enum.Material.Cobblestone)
	addStoneBlock("PedestalStepRing", Vector3.new(5.5, 0.65, 5.5), CFrame.new(0, 2.05, 0), STONE_WARM, Enum.Material.Cobblestone)

	-- Tier 2 Tapering Stone Shaft + Corner Quoins (localY = 2.35 .. 7.75)
	local towerShaft = addStoneBlock("PedestalShaftMain", Vector3.new(4.7, 5.3, 4.7), CFrame.new(0, 5.0, 0), STONE_MID, Enum.Material.Cobblestone)
	towerShaft.CastShadow = true
	addStoneBlock("PedestalShaftLower", Vector3.new(5.15, 2.3, 5.15), CFrame.new(0, 3.45, 0), STONE_WARM, Enum.Material.Cobblestone)
	addStoneBlock("PedestalGoldCollar", Vector3.new(5.35, 0.34, 5.35), CFrame.new(0, 4.65, 0), STONE_GOLD_TRIM, Enum.Material.SmoothPlastic)

	-- Alternating voxel corner masonry stones for rich temple silhouette
	for _, cornerSign in ipairs({
		Vector2.new(-1, -1),
		Vector2.new(1, -1),
		Vector2.new(-1, 1),
		Vector2.new(1, 1),
	}) do
		for qIdx, qSpec in ipairs({
			{ y = 2.9, sz = 1.15, out = 2.15, col = STONE_DARK },
			{ y = 4.1, sz = 1.05, out = 2.10, col = STONE_LIGHT_RIM },
			{ y = 5.4, sz = 1.05, out = 1.98, col = STONE_WARM },
			{ y = 6.7, sz = 1.15, out = 2.02, col = STONE_DARK },
		}) do
			addStoneBlock(
				string.format("Quoin_%d_%d_%d", cornerSign.X, cornerSign.Y, qIdx),
				Vector3.new(qSpec.sz, 1.05, qSpec.sz),
				CFrame.new(cornerSign.X * qSpec.out, qSpec.y, cornerSign.Y * qSpec.out),
				qSpec.col,
				Enum.Material.Cobblestone
			)
		end
	end

	-- Tier 3 Overhanging Crenellated Stone Capital & Top Plinth (localY = 7.65 .. 10.0)
	addStoneBlock("PedestalCorniceUnder", Vector3.new(5.5, 0.55, 5.5), CFrame.new(0, 7.85, 0), STONE_DARK, Enum.Material.Cobblestone)
	addStoneBlock("PedestalCorniceTop", Vector3.new(6.15, 0.72, 6.15), CFrame.new(0, 8.45, 0), STONE_LIGHT_RIM, Enum.Material.Cobblestone).CastShadow = true
	addStoneBlock("PedestalTopGoldRim", Vector3.new(5.65, 0.24, 5.65), CFrame.new(0, 8.88, 0), GOLD_RING_BOT, Enum.Material.SmoothPlastic)
	addStoneBlock("PedestalAltarPad", Vector3.new(2.8, 0.78, 2.8), CFrame.new(0, 9.25, 0), STONE_MID, Enum.Material.Cobblestone)

	for bIdx, cs in ipairs({
		Vector2.new(-2.35, -2.35),
		Vector2.new(2.35, -2.35),
		Vector2.new(-2.35, 2.35),
		Vector2.new(2.35, 2.35),
	}) do
		addStoneBlock("BattlementBlock_" .. bIdx, Vector3.new(1.50, 0.85, 1.50), CFrame.new(cs.X, 9.18, cs.Y), STONE_WARM, Enum.Material.Cobblestone)
	end

	-- Lush moss tufts & hanging vines along top edges of pedestal
	for vIdx, vs in ipairs({
		{ pos = Vector3.new(-2.65, 8.55, 1.4), sz = Vector3.new(0.75, 1.15, 1.35), col = LEAF_LIME },
		{ pos = Vector3.new(2.65, 8.45, 1.5), sz = Vector3.new(0.70, 1.35, 1.25), col = LEAF_MID },
		{ pos = Vector3.new(1.85, 7.75, 2.48), sz = Vector3.new(0.65, 1.85, 0.42), col = LEAF_LIME },
		{ pos = Vector3.new(-1.85, 7.85, 2.48), sz = Vector3.new(0.62, 1.55, 0.42), col = LEAF_MID },
		{ pos = Vector3.new(2.15, 7.80, -2.48), sz = Vector3.new(0.70, 1.75, 0.42), col = LEAF_LIME },
		{ pos = Vector3.new(-2.15, 7.90, -2.48), sz = Vector3.new(0.65, 1.45, 0.42), col = LEAF_MID },
		{ pos = Vector3.new(-1.6, 2.55, 2.55), sz = Vector3.new(1.15, 0.68, 0.85), col = LEAF_LIME },
		{ pos = Vector3.new(1.6, 2.55, 2.55), sz = Vector3.new(1.10, 0.68, 0.85), col = LEAF_MID },
		{ pos = Vector3.new(-1.6, 2.55, -2.55), sz = Vector3.new(1.10, 0.68, 0.85), col = LEAF_LIME },
		{ pos = Vector3.new(1.6, 2.55, -2.55), sz = Vector3.new(1.15, 0.68, 0.85), col = LEAF_MID },
	}) do
		addStoneBlock("PedestalMoss_" .. vIdx, vs.sz, CFrame.new(vs.pos), vs.col, Enum.Material.SmoothPlastic)
	end

	-- ------------------------------------------------------------------------
	-- LAYER 4: RED VERTICAL PAW BANNERS (FRONT +Z & BACK -Z) + SIDE PLAQUES
	-- ------------------------------------------------------------------------
	for _, bSpec in ipairs({
		{ name = "FrontPawBanner", zSign = 1, yaw = 0 },
		{ name = "BackPawBanner", zSign = -1, yaw = math.pi },
	}) do
		local mountZ = cz + bSpec.zSign * 2.84
		local pivCF = CFrame.new(cx, floorY + 7.65, mountZ) * CFrame.Angles(0, bSpec.yaw, 0)
		local banModel = Instance.new("Model")
		banModel.Name = bSpec.name
		banModel:SetAttribute("LandmarkBanner", true)
		banModel:SetAttribute("PivotCFrame", pivCF)
		banModel.Parent = m

		-- Static wood hanger dowel + gold end caps
		local rod = makeNonCollidePart({
			name = "BannerRod",
			size = Vector3.new(2.95, 0.36, 0.36),
			cframe = pivCF,
			color = WOOD_DARK,
			material = Enum.Material.Wood,
			parent = banModel,
		})
		rod:SetAttribute("StaticHanger", true)
		for _, capX in ipairs({ -1.52, 1.52 }) do
			makeNonCollidePart({
				name = "BannerRodCap",
				size = Vector3.new(0.24, 0.46, 0.46),
				cframe = pivCF * CFrame.new(capX, 0, 0),
				color = GOLD_RING_TOP,
				material = Enum.Material.SmoothPlastic,
				parent = banModel,
			}):SetAttribute("StaticHanger", true)
		end

		-- Crimson banner cloth + dark red border + swallowtail split tips + gold accent
		makeNonCollidePart({
			name = "BannerCloth",
			size = Vector3.new(2.22, 3.35, 0.20),
			cframe = pivCF * CFrame.new(0, -1.85, 0),
			color = Color3.fromRGB(220, 34, 42),
			material = Enum.Material.SmoothPlastic,
			parent = banModel,
		})
		for _, trimX in ipairs({ -1.16, 1.16 }) do
			makeNonCollidePart({
				name = "BannerEdgeTrim",
				size = Vector3.new(0.18, 3.25, 0.24),
				cframe = pivCF * CFrame.new(trimX, -1.80, 0),
				color = BANNER_RED_DARK,
				material = Enum.Material.SmoothPlastic,
				parent = banModel,
			})
		end
		-- Forked swallowtail bottom
		makeNonCollidePart({
			name = "BannerTailL",
			size = Vector3.new(0.88, 0.65, 0.20),
			cframe = pivCF * CFrame.new(-0.67, -3.82, 0),
			color = BANNER_RED_DARK,
			material = Enum.Material.SmoothPlastic,
			parent = banModel,
		})
		makeNonCollidePart({
			name = "BannerTailR",
			size = Vector3.new(0.88, 0.65, 0.20),
			cframe = pivCF * CFrame.new(0.67, -3.82, 0),
			color = BANNER_RED_DARK,
			material = Enum.Material.SmoothPlastic,
			parent = banModel,
		})
		makeNonCollidePart({
			name = "BannerGoldTip",
			size = Vector3.new(0.62, 0.28, 0.24),
			cframe = pivCF * CFrame.new(0, -3.55, 0),
			color = BANNER_GOLD,
			material = Enum.Material.SmoothPlastic,
			parent = banModel,
		})

		-- Crisp white 3D voxel paw print facing outward (+Z in pivCF)
		buildVoxelPawRel(pivCF * CFrame.new(0, -1.65, 0.14), 0.72, WHITE_PAW, Enum.Material.SmoothPlastic, banModel, "BannerPaw", 0.14)
	end

	-- Left (-X) & Right (+X) upper wooden paw plaques (matching Left & Right concept views)
	for _, xSign in ipairs({ -1, 1 }) do
		local sideTag = if xSign < 0 then "Left" else "Right"
		local plaqueCF = CFrame.new(cx + xSign * 2.48, floorY + 6.45, cz) * CFrame.Angles(0, math.rad(xSign * 90), 0)
		makeNonCollidePart({
			name = sideTag .. "SidePlaque",
			size = Vector3.new(1.55, 1.35, 0.26),
			cframe = plaqueCF,
			color = Color3.fromRGB(168, 94, 40),
			material = Enum.Material.Wood,
			parent = m,
		})
		buildVoxelPawRel(plaqueCF * CFrame.new(0, 0, 0.16), 0.36, Color3.fromRGB(255, 224, 152), Enum.Material.SmoothPlastic, m, sideTag .. "PlaquePaw", 0.12)
	end

	-- ------------------------------------------------------------------------
	-- LAYER 5: TWO WARM GLOWING HANGING VOXEL LANTERNS (-X & +X)
	-- ------------------------------------------------------------------------
	for _, xSign in ipairs({ -1, 1 }) do
		local sideTag = if xSign < 0 then "Left" else "Right"
		-- Cantilever wooden support arm + angled brace
		addStoneBlock(sideTag .. "LanternArm", Vector3.new(2.7, 0.72, 0.72), CFrame.new(xSign * 3.15, 7.82, 0), WOOD_WARM, Enum.Material.Wood)
		addStoneBlock(sideTag .. "ArmEndCap", Vector3.new(0.28, 0.86, 0.86), CFrame.new(xSign * 4.52, 7.82, 0), WOOD_CAP_GOLD, Enum.Material.Wood)
		addStoneBlock(sideTag .. "ArmStrap", Vector3.new(0.32, 0.82, 0.82), CFrame.new(xSign * 2.75, 7.82, 0), STONE_DEEP, Enum.Material.SmoothPlastic)
		addStoneBlock(
			sideTag .. "ArmBrace",
			Vector3.new(1.7, 0.42, 0.46),
			CFrame.new(xSign * 2.85, 7.02, 0) * CFrame.Angles(0, 0, math.rad(xSign * 38)),
			WOOD_DARK,
			Enum.Material.Wood
		)

		local lx = xSign * 4.05
		addStoneBlock(sideTag .. "LanternChain", Vector3.new(0.32, 0.50, 0.32), CFrame.new(lx, 7.35, 0), STONE_DEEP, Enum.Material.SmoothPlastic)
		addStoneBlock(sideTag .. "LanternRoofTop", Vector3.new(1.20, 0.28, 1.20), CFrame.new(lx, 7.05, 0), WOOD_CAP_GOLD, Enum.Material.Wood)
		addStoneBlock(sideTag .. "LanternRoof", Vector3.new(1.82, 0.32, 1.82), CFrame.new(lx, 6.78, 0), WOOD_DARK, Enum.Material.Wood)

		local lanCore = addStoneBlock(sideTag .. "LanternGlowCore", Vector3.new(1.18, 1.38, 1.18), CFrame.new(lx, 5.95, 0), Color3.fromRGB(255, 224, 96), Enum.Material.Neon)
		addWarmPointLight(lanCore, 22, 1.25, LANTERN_GLOW, "LandmarkLanternLight")

		for mIdx, corner in ipairs({
			Vector2.new(-0.56, -0.56),
			Vector2.new(0.56, -0.56),
			Vector2.new(-0.56, 0.56),
			Vector2.new(0.56, 0.56),
		}) do
			addStoneBlock(string.format("%sLanternPost_%d", sideTag, mIdx), Vector3.new(0.22, 1.44, 0.22), CFrame.new(lx + corner.X, 5.95, corner.Y), WOOD_DARK, Enum.Material.Wood)
		end
		addStoneBlock(sideTag .. "LanternTray", Vector3.new(1.62, 0.28, 1.62), CFrame.new(lx, 5.14, 0), WOOD_CAP_GOLD, Enum.Material.Wood)
	end

	-- ------------------------------------------------------------------------
	-- LAYER 6: SMALL GLOWING BLUE CRYSTALS AROUND PEDESTAL BASE
	-- ------------------------------------------------------------------------
	local groundClusters = {
		{ pos = Vector3.new(-4.35, 1.0, 3.25), yaw = 32, scale = 1.0 },
		{ pos = Vector3.new(4.35, 1.0, 3.25), yaw = -32, scale = 1.0 },
		{ pos = Vector3.new(-4.35, 1.0, -3.25), yaw = 148, scale = 1.0 },
		{ pos = Vector3.new(4.35, 1.0, -3.25), yaw = -148, scale = 1.0 },
		{ pos = Vector3.new(-2.35, 0.95, 4.75), yaw = 18, scale = 0.58 },
		{ pos = Vector3.new(2.35, 0.95, 4.75), yaw = -18, scale = 0.58 },
		{ pos = Vector3.new(-2.35, 0.95, -4.75), yaw = 162, scale = 0.58 },
		{ pos = Vector3.new(2.35, 0.95, -4.75), yaw = -162, scale = 0.58 },
	}
	for cIdx, gc in ipairs(groundClusters) do
		local cCF = CFrame.new(cx + gc.pos.X, floorY + gc.pos.Y, cz + gc.pos.Z) * CFrame.Angles(0, math.rad(gc.yaw), 0)
		local s = gc.scale
		local mainTilt = cCF * CFrame.Angles(math.rad(-14), 0, math.rad(10))
		makeNonCollidePart({
			name = "BaseCrystalMainOuter_" .. cIdx,
			size = Vector3.new(0.86 * s, 2.35 * s, 0.86 * s),
			cframe = mainTilt * CFrame.new(0, 1.05 * s, 0),
			color = CRYSTAL_OUTER,
			material = Enum.Material.Glass,
			transparency = 0.22,
			parent = m,
		})
		makeNonCollidePart({
			name = "BaseCrystalMainCore_" .. cIdx,
			size = Vector3.new(0.50 * s, 1.95 * s, 0.50 * s),
			cframe = mainTilt * CFrame.new(0, 1.0 * s, 0),
			color = CRYSTAL_CORE,
			material = Enum.Material.Neon,
			parent = m,
		})
		local sideTilt = cCF * CFrame.new(0.55 * s, 0, -0.25 * s) * CFrame.Angles(math.rad(12), 0, math.rad(-22))
		makeNonCollidePart({
			name = "BaseCrystalSide_" .. cIdx,
			size = Vector3.new(0.56 * s, 1.45 * s, 0.56 * s),
			cframe = sideTilt * CFrame.new(0, 0.65 * s, 0),
			color = CRYSTAL_OUTER,
			material = Enum.Material.Neon,
			parent = m,
		})
	end

	-- ------------------------------------------------------------------------
	-- LAYER 7: FLOATING 3D VOXEL CYAN PAW CRYSTAL + GOLDEN RING + 4 SHARDS
	-- ------------------------------------------------------------------------
	-- 7A. Tilted Golden Halo Ring (rotates slowly in HubLandmarkAnimatorClient)
	local ringPivotCF = CFrame.new(cx, floorY + 11.45, cz) * CFrame.Angles(math.rad(13), 0, 0)
	local ringModel = Instance.new("Model")
	ringModel.Name = "GoldenHaloRing"
	ringModel:SetAttribute("PivotCFrame", ringPivotCF)
	ringModel.Parent = m

	local ringPivot = makeNonCollidePart({
		name = "GoldenRingPivot",
		size = Vector3.new(0.6, 0.6, 0.6),
		cframe = ringPivotCF,
		color = GOLD_RING_TOP,
		transparency = 1,
		parent = ringModel,
	})
	ringPivot:SetAttribute("BaseCFrame", ringPivotCF)

	local ringRadius = 3.55
	for i = 1, 16 do
		local theta = math.rad((i - 1) * 22.5)
		local segPos = Vector3.new(math.cos(theta) * ringRadius, 0, math.sin(theta) * ringRadius)
		local segCF = ringPivotCF * CFrame.lookAt(segPos, Vector3.zero)
		makeNonCollidePart({
			name = "GoldRingTop_" .. i,
			size = Vector3.new(1.48, 0.56, 0.68),
			cframe = segCF,
			color = GOLD_RING_TOP,
			material = Enum.Material.SmoothPlastic,
			parent = ringModel,
		})
		makeNonCollidePart({
			name = "GoldRingBot_" .. i,
			size = Vector3.new(1.44, 0.24, 0.72),
			cframe = segCF * CFrame.new(0, -0.34, 0),
			color = GOLD_RING_BOT,
			material = Enum.Material.SmoothPlastic,
			parent = ringModel,
		})
		if i % 4 == 1 then
			makeNonCollidePart({
				name = "GoldRingStud_" .. i,
				size = Vector3.new(0.46, 0.22, 0.78),
				cframe = segCF * CFrame.new(0, 0.28, 0),
				color = Color3.fromRGB(255, 228, 102),
				material = Enum.Material.SmoothPlastic,
				parent = ringModel,
			})
		end
	end

	-- 7B. Hero Floating 3D Voxel Cyan Paw Crystal (floats gently up & down)
	local pawCenterCF = CFrame.new(cx, floorY + 13.55, cz)
	local pawModel = Instance.new("Model")
	pawModel.Name = "FloatingPawCrystal"
	pawModel:SetAttribute("PivotCFrame", pawCenterCF)
	pawModel.Parent = m

	local pawPivot = makeNonCollidePart({
		name = "PawCrystalPivot",
		size = Vector3.new(0.8, 0.8, 0.8),
		cframe = pawCenterCF,
		color = CRYSTAL_CORE,
		transparency = 1,
		parent = pawModel,
	})
	pawPivot:SetAttribute("BaseCFrame", pawCenterCF)
	addWarmPointLight(pawPivot, 36, 1.9, CRYSTAL_CYAN, "LandmarkCrystalLight")

	local pawEmitter = Instance.new("ParticleEmitter")
	pawEmitter.Name = "PawCrystalParticles"
	pawEmitter.Rate = 10
	pawEmitter.Lifetime = NumberRange.new(1.1, 1.9)
	pawEmitter.Speed = NumberRange.new(1.1, 2.3)
	pawEmitter.SpreadAngle = Vector2.new(38, 38)
	pawEmitter.EmissionDirection = Enum.NormalId.Top
	pawEmitter.LightEmission = 0.75
	pawEmitter.Color = ColorSequence.new(CRYSTAL_HIGHLIGHT, CRYSTAL_OUTER)
	pawEmitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.22),
		NumberSequenceKeypoint.new(0.5, 0.28),
		NumberSequenceKeypoint.new(1, 0),
	})
	pawEmitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.15),
		NumberSequenceKeypoint.new(1, 1),
	})
	pawEmitter.Parent = pawPivot

	-- Sculpted 3D voxel paw: electric blue outer bevel + glowing aqua neon core + top highlights
	local function addPawLobe(tag: string, offset: Vector3, w: number, h: number, d: number)
		makeNonCollidePart({
			name = tag .. "_Outer",
			size = Vector3.new(w, h, d),
			cframe = pawCenterCF * CFrame.new(offset),
			color = CRYSTAL_OUTER,
			material = Enum.Material.SmoothPlastic,
			parent = pawModel,
		})
		makeNonCollidePart({
			name = tag .. "_Core",
			size = Vector3.new(w * 0.70, h * 0.72, d + 0.24),
			cframe = pawCenterCF * CFrame.new(offset),
			color = CRYSTAL_CORE,
			material = Enum.Material.Neon,
			parent = pawModel,
		})
		makeNonCollidePart({
			name = tag .. "_Crown",
			size = Vector3.new(w * 0.62, 0.24, d * 0.72),
			cframe = pawCenterCF * CFrame.new(offset + Vector3.new(0, h * 0.5 + 0.08, 0)),
			color = CRYSTAL_HIGHLIGHT,
			material = Enum.Material.Neon,
			parent = pawModel,
		})
	end

	-- Main Palm Pad (stepped voxel silhouette)
	addPawLobe("PawPalm", Vector3.new(0, -0.78, 0), 2.55, 1.85, 1.38)
	makeNonCollidePart({
		name = "PawPalm_SideWing",
		size = Vector3.new(3.15, 1.18, 1.18),
		cframe = pawCenterCF * CFrame.new(0, -0.92, 0),
		color = CRYSTAL_OUTER,
		material = Enum.Material.SmoothPlastic,
		parent = pawModel,
	})
	makeNonCollidePart({
		name = "PawPalm_BottomStep",
		size = Vector3.new(1.95, 0.45, 1.24),
		cframe = pawCenterCF * CFrame.new(0, -1.82, 0),
		color = CRYSTAL_OUTER,
		material = Enum.Material.SmoothPlastic,
		parent = pawModel,
	})

	-- 4 Symmetrical Arched Toe Pads (top height ~ +2.65 -> localY 16.2 -> ~16.7 world studs total)
	addPawLobe("PawToe_OuterL", Vector3.new(-1.86, 0.90, 0), 1.08, 1.28, 1.15)
	addPawLobe("PawToe_InnerL", Vector3.new(-0.70, 1.84, 0), 1.14, 1.40, 1.20)
	addPawLobe("PawToe_InnerR", Vector3.new(0.70, 1.84, 0), 1.14, 1.40, 1.20)
	addPawLobe("PawToe_OuterR", Vector3.new(1.86, 0.90, 0), 1.08, 1.28, 1.15)

	-- 7C. Four Orbiting Floating Upper Cyan Crystal Shards
	for i, shSpec in ipairs({
		{ angDeg = 22, rad = 4.65, dy = -0.35, tiltDeg = 26, len = 2.05 },
		{ angDeg = 158, rad = 4.65, dy = 0.65, tiltDeg = 22, len = 2.25 },
		{ angDeg = 202, rad = 4.65, dy = -0.35, tiltDeg = 26, len = 2.05 },
		{ angDeg = 338, rad = 4.65, dy = 0.65, tiltDeg = 22, len = 2.25 },
	}) do
		local ang = math.rad(shSpec.angDeg)
		local pos = Vector3.new(cx + math.sin(ang) * shSpec.rad, floorY + 13.7 + shSpec.dy, cz + math.cos(ang) * shSpec.rad)
		local tiltRad = math.rad(shSpec.tiltDeg)
		local shardCF = CFrame.lookAt(pos, Vector3.new(cx, pos.Y, cz)) * CFrame.Angles(tiltRad, 0, 0)
		local shard = makeNonCollidePart({
			name = "FloatingShard_" .. i,
			size = Vector3.new(0.76, shSpec.len, 0.76),
			cframe = shardCF,
			color = CRYSTAL_CORE,
			material = Enum.Material.Neon,
			parent = m,
		})
		shard:SetAttribute("OrbitAngle", ang)
		shard:SetAttribute("OrbitRadius", shSpec.rad)
		shard:SetAttribute("BaseY", pos.Y)
		shard:SetAttribute("TiltRad", tiltRad)
		shard:SetAttribute("CenterPos", Vector3.new(cx, floorY + 13.7, cz))
	end

	m.Parent = hub
	return m
end

-- ============================================================================
-- 3. PRIVATE BASE TERRITORY VOXEL WOODEN FENCES & LAMPS
-- ============================================================================
local function buildFenceRun(plotCF: CFrame, p1Local: Vector3, p2Local: Vector3, surfaceY: number, parent: Instance, tag: string)
	local p1W = (plotCF * CFrame.new(p1Local.X, 0, p1Local.Z)).Position
	local p2W = (plotCF * CFrame.new(p2Local.X, 0, p2Local.Z)).Position
	local v1 = Vector3.new(p1W.X, surfaceY, p1W.Z)
	local v2 = Vector3.new(p2W.X, surfaceY, p2W.Z)
	local delta = v2 - v1
	local len = delta.Magnitude
	if len < 0.5 then return end

	local mid = (v1 + v2) * 0.5
	local runCF = CFrame.lookAt(mid, v2)

	makeNonCollidePart({
		name = tag .. "_RailTop",
		size = Vector3.new(0.45, 0.36, len),
		cframe = runCF * CFrame.new(0, 2.35, 0),
		color = WOOD_WARM,
		material = Enum.Material.Wood,
		parent = parent,
	})
	makeNonCollidePart({
		name = tag .. "_RailBot",
		size = Vector3.new(0.45, 0.36, len),
		cframe = runCF * CFrame.new(0, 1.15, 0),
		color = WOOD_WARM,
		material = Enum.Material.Wood,
		parent = parent,
	})

	local segCount = math.max(1, math.round(len / 7.8))
	for i = 0, segCount do
		local zOff = -len * 0.5 + (i / segCount) * len
		local isCorner = (i == 0 or i == segCount)
		local pCF = runCF * CFrame.new(0, 0, zOff)
		makeNonCollidePart({
			name = tag .. "_StoneFoot_" .. i,
			size = Vector3.new(1.15, 0.65, 1.15),
			cframe = pCF * CFrame.new(0, 0.32, 0),
			color = STONE_MID,
			material = Enum.Material.Cobblestone,
			parent = parent,
		})
		makeNonCollidePart({
			name = tag .. "_Post_" .. i,
			size = if isCorner then Vector3.new(0.85, 3.6, 0.85) else Vector3.new(0.68, 3.1, 0.68),
			cframe = pCF * CFrame.new(0, if isCorner then 1.8 else 1.55, 0),
			color = WOOD_DARK,
			material = Enum.Material.Wood,
			parent = parent,
		})
		if isCorner or (i % 2 == 0 and len > 20) then
			makeNonCollidePart({
				name = tag .. "_LampCap_" .. i,
				size = Vector3.new(1.05, 0.3, 1.05),
				cframe = pCF * CFrame.new(0, if isCorner then 3.7 else 3.2, 0),
				color = WOOD_DEEP,
				parent = parent,
			})
			makeNonCollidePart({
				name = tag .. "_Lantern_" .. i,
				size = Vector3.new(0.7, 0.72, 0.7),
				cframe = pCF * CFrame.new(0, if isCorner then 4.2 else 3.7, 0),
				color = LANTERN_GLOW,
				material = Enum.Material.Neon,
				parent = parent,
			})
		end
	end
end

local function buildPlotTerritoryFences(hub: Instance)
	local folder = newContainer("PlotTerritoryFences", hub)
	local plots = hub:FindFirstChild("Plots")
	if not plots then return end

	for i = 1, 6 do
		local pm = plots:FindFirstChild("Plot_" .. i)
		local base = if pm then (pm:FindFirstChild("PlotBase") :: BasePart?) else nil
		if pm and base then
			local plotCF = base.CFrame
			local surfaceY = PlotVisualBuilder.GetPlotSurfaceY(plotCF)
			local pf = Instance.new("Model")
			pf.Name = "PlotFence_" .. i
			pf.Parent = folder

			-- Outer private territory border (leaves Z=-31.2 open at X=[-23.8..+23.8] for wide plot entrance,
			-- and leaves rear center X=[-21.5..+21.5] open so Lv.2+ backward pen expansion never clips!)
			buildFenceRun(plotCF, Vector3.new(-31.2, 0, -31.2), Vector3.new(-31.2, 0, 31.2), surfaceY, pf, "Left")
			buildFenceRun(plotCF, Vector3.new(31.2, 0, -31.2), Vector3.new(31.2, 0, 31.2), surfaceY, pf, "Right")
			buildFenceRun(plotCF, Vector3.new(-31.2, 0, -31.2), Vector3.new(-24.2, 0, -31.2), surfaceY, pf, "FrontL")
			buildFenceRun(plotCF, Vector3.new(24.2, 0, -31.2), Vector3.new(31.2, 0, -31.2), surfaceY, pf, "FrontR")
			buildFenceRun(plotCF, Vector3.new(-31.2, 0, 31.2), Vector3.new(-21.5, 0, 31.2), surfaceY, pf, "RearL")
			buildFenceRun(plotCF, Vector3.new(21.5, 0, 31.2), Vector3.new(31.2, 0, 31.2), surfaceY, pf, "RearR")

			-- Twin tall wooden gateposts with glowing warm lanterns framing each plot's entrance
			for sideIdx, xOff in ipairs({ -24.2, 24.2 }) do
				local gPos = (plotCF * CFrame.new(xOff, 0, -31.2)).Position
				local rotOnly = plotCF - plotCF.Position
				local gCF = CFrame.new(gPos.X, surfaceY, gPos.Z) * rotOnly
				makeNonCollidePart({
					name = "GateFoot_" .. sideIdx,
					size = Vector3.new(1.8, 1.1, 1.8),
					cframe = gCF * CFrame.new(0, 0.55, 0),
					color = STONE_DARK,
					material = Enum.Material.Cobblestone,
					parent = pf,
				})
				makeNonCollidePart({
					name = "GatePillar_" .. sideIdx,
					size = Vector3.new(1.15, 6.2, 1.15),
					cframe = gCF * CFrame.new(0, 4.1, 0),
					color = WOOD_DARK,
					material = Enum.Material.Wood,
					parent = pf,
				})
				makeNonCollidePart({
					name = "GateArm_" .. sideIdx,
					size = Vector3.new(2.0, 0.5, 0.75),
					cframe = gCF * CFrame.new(if xOff < 0 then 0.7 else -0.7, 6.75, 0),
					color = WOOD_WARM,
					material = Enum.Material.Wood,
					parent = pf,
				})
				makeNonCollidePart({
					name = "GateCap_" .. sideIdx,
					size = Vector3.new(1.75, 0.5, 1.75),
					cframe = gCF * CFrame.new(0, 7.35, 0),
					color = WOOD_DEEP,
					parent = pf,
				})
				local gLan = makeNonCollidePart({
					name = "GateLantern_" .. sideIdx,
					size = Vector3.new(0.95, 1.1, 0.95),
					cframe = gCF * CFrame.new(if xOff < 0 then 1.25 else -1.25, 5.95, 0),
					color = LANTERN_GLOW,
					material = Enum.Material.Neon,
					parent = pf,
				})
				if sideIdx == 1 then
					addWarmPointLight(gLan, 20, 1.0, LANTERN_GLOW, "PlotGateLight")
				end
			end
		end
	end
end

-- ============================================================================
-- 4. STONE PATHWAYS CONNECTING EACH BASE TO THE CENTRAL SPINE
-- ============================================================================
local function buildConnectingPaths(hub: Instance)
	local folder = newContainer("PlotConnectingPaths", hub)
	local plots = hub:FindFirstChild("Plots")
	if not plots then return end

	for i = 1, 6 do
		local pm = plots:FindFirstChild("Plot_" .. i)
		local base = if pm then (pm:FindFirstChild("PlotBase") :: BasePart?) else nil
		if pm and base then
			local plotCF = base.CFrame
			local startWorld = (plotCF * CFrame.new(0, 0, -32.0)).Position
			local dirXZ = Vector3.new(plotCF.LookVector.X, 0, plotCF.LookVector.Z).Unit
			local roadEdgeAbsX = if i == 2 or i == 5 then 29.0 else 21.6
			local distX = math.max(0, math.abs(startWorld.X) - roadEdgeAbsX)
			local t = distX / math.max(0.1, math.abs(dirXZ.X))
			local pathLen = math.clamp(t, 4.0, 26.0)
			local endWorld = startWorld + dirXZ * pathLen

			local pathMid = Vector3.new((startWorld.X + endWorld.X) * 0.5, 0.08, (startWorld.Z + endWorld.Z) * 0.5)
			local pathCF = CFrame.lookAt(pathMid, Vector3.new(endWorld.X, 0.08, endWorld.Z))

			-- Main stone walkway bed
			makeNonCollidePart({
				name = "PathBed_" .. i,
				size = Vector3.new(13.6, 0.16, pathLen + 1.5),
				cframe = pathCF,
				color = STONE_WARM,
				parent = folder,
			})

			-- Alternating cobblestone flagstones stepping smoothly toward the boulevard
			local paverRows = math.max(3, math.floor(pathLen / 2.2))
			for r = 1, paverRows do
				local frac = (r - 0.5) / paverRows
				local zOff = pathLen * 0.5 - frac * pathLen
				local yStep = 0.12 + frac * 0.36
				for _, colX in ipairs({ -4.2, 0, 4.2 }) do
					local stagger = if (r % 2 == 0) then 0.35 else -0.35
					makeNonCollidePart({
						name = string.format("PathStone_%d_%d_%.0f", i, r, colX),
						size = Vector3.new(3.7, 0.18, 1.85),
						cframe = CFrame.new(pathCF.Position.X, yStep, pathCF.Position.Z)
							* (pathCF - pathCF.Position)
							* CFrame.new(colX + stagger, 0, zOff),
						color = if (r + (if colX == 0 then 1 else 0)) % 2 == 0 then STONE_CREAM else Color3.fromRGB(196, 190, 178),
						material = Enum.Material.Cobblestone,
						parent = folder,
					})
				end
			end

			-- Stone border curbing on both sides of path + small warm lantern posts at boulevard junction
			for _, sideX in ipairs({ -7.3, 7.3 }) do
				makeNonCollidePart({
					name = "PathEdging_" .. i .. "_" .. tostring(sideX),
					size = Vector3.new(1.0, 0.32, pathLen + 0.8),
					cframe = CFrame.new(pathCF.Position.X, 0.18, pathCF.Position.Z)
						* (pathCF - pathCF.Position)
						* CFrame.new(sideX, 0, 0),
					color = STONE_MID,
					material = Enum.Material.Cobblestone,
					parent = folder,
				})
				local juncPos = (CFrame.new(endWorld.X, 0.55, endWorld.Z)
					* (pathCF - pathCF.Position)
					* CFrame.new(sideX * 1.12, 0, 1.0)).Position
				buildSanctuaryLampPost(Vector3.new(juncPos.X, 0.45, juncPos.Z), folder, "PathLamp_" .. i .. "_" .. tostring(sideX), false)
			end
		end
	end
end

-- ============================================================================
-- 5. LUSH VOXEL LANDSCAPING BETWEEN BASES & AROUND PERIMETER
-- ============================================================================
local function buildNatureLandscaping(hub: Instance)
	local folder = newContainer("HubPerimeterNature", hub)
	local plots = hub:FindFirstChild("Plots")
	local plotBases: { BasePart } = {}
	if plots then
		for _, pm in ipairs(plots:GetChildren()) do
			local b = pm:FindFirstChild("PlotBase")
			if b and b:IsA("BasePart") then
				table.insert(plotBases, b)
			end
		end
	end

	local function isClear(pos: Vector3, margin: number): boolean
		local x, z = pos.X, pos.Z
		-- Map outer walls margin
		if math.abs(x) > 125 - margin or z < -137 + margin or z > 144 - margin then
			return false
		end
		-- Main boulevard corridor
		if math.abs(x) <= 24.5 + margin then
			return false
		end
		-- Central Plaza circle
		if Vector2.new(x, z - CENTRAL_PLAZA_Z).Magnitude <= 31.5 + margin then
			return false
		end
		-- Rear Terrace Plaza
		if math.abs(x) <= 38 + margin and z <= -116 + margin then
			return false
		end
		-- North plaza + all front shops & leaderboard
		if z >= 106 - margin and math.abs(x) <= 88 + margin then
			return false
		end
		-- VehicleShop & VehicleShopZone (Z=24..48, X=2..31)
		if x >= 1 - margin and x <= 31.5 + margin and z >= 23 - margin and z <= 48.5 + margin then
			return false
		end
		-- Plots OBBs (plus rear margin up to +36 for pen expansion safety)
		for _, pb in ipairs(plotBases) do
			local rel = pb.CFrame:PointToObjectSpace(Vector3.new(x, pb.Position.Y, z))
			if rel.X >= -(32.5 + margin) and rel.X <= (32.5 + margin)
				and rel.Z >= -(33.0 + margin) and rel.Z <= (36.5 + margin)
			then
				return false
			end
		end
		-- Path corridors from plot entrances (X ~ 21.8..32.5 around plot Z centers)
		for _, pathZ in ipairs({ -81, -6, 69 }) do
			if math.abs(x) <= 35 + margin and math.abs(z - pathZ) <= 9.5 + margin then
				return false
			end
		end
		return true
	end

	local rng = Random.new(202611)

	-- Studded grass mosaic variation patches across lawns between plots & outer margins
	for gx = -114, 114, 16 do
		for gz = -124, 128, 16 do
			local p = Vector3.new(gx, 0.04, gz)
			if isClear(p, -2.5) then
				makeNonCollidePart({
					name = "HubMosaicTurf",
					size = Vector3.new(13.5, 0.08, 13.5),
					cframe = CFrame.new(p),
					color = GRASS_SHADES[rng:NextInteger(1, #GRASS_SHADES)],
					material = Enum.Material.Plastic,
					materialVariant = "Studs",
					studded = true,
					parent = folder,
				})
			end
		end
	end

	-- Inter-plot Garden Parkways (Z ~ -44 and Z ~ +33 between plots, X ~ ±42..±98)
	local parkTrees = {
		ClassicStudBiomeBuilder.BuildOakTreeBroad,
		ClassicStudBiomeBuilder.BuildPineTreeTall,
		ClassicStudBiomeBuilder.BuildBirchTreeForest,
		ClassicStudBiomeBuilder.BuildLushVoxelTreeWithVines,
	}
	local floraFns = {
		ClassicStudBiomeBuilder.BuildBerryBush,
		ClassicStudBiomeBuilder.BuildWildflowerPatch,
		ClassicStudBiomeBuilder.BuildFernCluster,
		ClassicStudBiomeBuilder.BuildMushroomCluster,
		ClassicStudBiomeBuilder.BuildMossyBoulder,
		ClassicStudBiomeBuilder.BuildRockCluster,
		ClassicStudBiomeBuilder.BuildTreeStump,
	}

	-- Populate Left-Side Cozy Pergola Nook (X=-32, Z=33, balancing VehicleShop visually)
	do
		local pCF = CFrame.new(-32, 0.02, 33) * CFrame.Angles(0, math.rad(90), 0)
		local pModel = Instance.new("Model")
		pModel.Name = "SanctuaryGardenPergola"
		pModel.Parent = folder
		makeNonCollidePart({
			name = "PergolaStoneDeck",
			size = Vector3.new(11, 0.28, 9),
			cframe = pCF * CFrame.new(0, 0.14, 0),
			color = STONE_CREAM,
			material = Enum.Material.Cobblestone,
			parent = pModel,
		})
		for _, px in ipairs({ -4.5, 4.5 }) do
			for _, pz in ipairs({ -3.5, 3.5 }) do
				makeNonCollidePart({
					name = "PergolaPost",
					size = Vector3.new(0.95, 7.6, 0.95),
					cframe = pCF * CFrame.new(px, 3.9, pz),
					color = WOOD_DARK,
					material = Enum.Material.Wood,
					parent = pModel,
				})
			end
		end
		for _, bz in ipairs({ -3.5, 0, 3.5 }) do
			makeNonCollidePart({
				name = "PergolaBeam",
				size = Vector3.new(10.6, 0.65, 0.8),
				cframe = pCF * CFrame.new(0, 7.85, bz),
				color = WOOD_WARM,
				material = Enum.Material.Wood,
				parent = pModel,
			})
		end
		for _, bx in ipairs({ -3.8, -1.9, 0, 1.9, 3.8 }) do
			makeNonCollidePart({
				name = "PergolaRafter",
				size = Vector3.new(0.55, 0.45, 9.0),
				cframe = pCF * CFrame.new(bx, 8.35, 0),
				color = WOOD_WARM,
				material = Enum.Material.Wood,
				parent = pModel,
			})
		end
		-- Draped vines & glowing hanging lantern inside pergola
		makeNonCollidePart({
			name = "PergolaVines",
			size = Vector3.new(6.8, 0.55, 4.8),
			cframe = pCF * CFrame.new(0, 8.65, 0),
			color = LEAF_MID,
			parent = pModel,
		})
		local pLan = makeNonCollidePart({
			name = "PergolaLantern",
			size = Vector3.new(1.1, 1.25, 1.1),
			cframe = pCF * CFrame.new(0, 6.7, 0),
			color = LANTERN_GLOW,
			material = Enum.Material.Neon,
			parent = pModel,
		})
		addWarmPointLight(pLan, 20, 1.1, LANTERN_GLOW, "PergolaLight")
		buildVoxelBench((pCF * CFrame.new(0, 0.25, -1.8)).Position, math.rad(90), pModel, "PergolaBench")
	end

	-- Inter-plot parkway trees, benches & flower groves (carefully keeping center walking strip smooth)
	local parkSpots = {
		Vector3.new(-35, 0, -45), Vector3.new(-62, 0, -44), Vector3.new(-88, 0, -45),
		Vector3.new(35, 0, -45),  Vector3.new(62, 0, -44),  Vector3.new(88, 0, -45),
		Vector3.new(-58, 0, 33),  Vector3.new(-86, 0, 33),
		Vector3.new(58, 0, 33),   Vector3.new(86, 0, 33),
	}
	for idx, pt in ipairs(parkSpots) do
		if isClear(pt, 2.0) then
			local fn = parkTrees[((idx - 1) % #parkTrees) + 1]
			sanitizeDecorModel(fn(CFrame.new(pt) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), rng:NextNumber(0.88, 1.15), folder), true)
			local flOff = Vector3.new(pt.X + rng:NextNumber(-4, 4), 0, pt.Z + rng:NextNumber(-3, 3))
			if isClear(flOff, 1.0) then
				sanitizeDecorModel(floraFns[((idx + 1) % #floraFns) + 1](CFrame.new(flOff), rng:NextNumber(0.9, 1.2), folder), true)
			end
		end
	end

	-- Small rustic crates, barrels & lanterns tucked into parkway pockets near plot edges
	for _, xSide in ipairs({ -1, 1 }) do
		for _, zPocket in ipairs({ -44, 33 }) do
			if not (xSide > 0 and zPocket == 33) then
				local benchP = Vector3.new(xSide * 46, 0.02, zPocket)
				if isClear(benchP, 1.5) then
					buildVoxelBench(benchP, if zPocket < 0 then 0 else math.pi, folder, "ParkBench_" .. xSide .. "_" .. zPocket)
				end
			end
			local crateP = Vector3.new(xSide * 74, 0.02, zPocket + 2.5)
			if isClear(crateP, 1.0) then
				makeNonCollidePart({
					name = "PropCrate_" .. xSide .. "_" .. zPocket,
					size = Vector3.new(1.8, 1.8, 1.8),
					cframe = CFrame.new(crateP.X, 0.9, crateP.Z) * CFrame.Angles(0, math.rad(18), 0),
					color = WOOD_WARM,
					material = Enum.Material.Wood,
					parent = folder,
				})
				makeNonCollidePart({
					name = "PropBarrel_" .. xSide .. "_" .. zPocket,
					size = Vector3.new(2.0, 1.5, 1.5),
					cframe = CFrame.new(crateP.X + xSide * 2.2, 1.0, crateP.Z - 0.8) * CFrame.Angles(0, 0, math.rad(90)),
					color = WOOD_DARK,
					material = Enum.Material.Wood,
					shape = Enum.PartType.Cylinder,
					parent = folder,
				})
			end
		end
	end

	-- Dense Lush Outer Perimeter Forest & North/South Framing Groves
	for _, xSide in ipairs({ -1, 1 }) do
		for z = -126, 134, 22 do
			local tx = xSide * rng:NextNumber(111, 121)
			local pos = Vector3.new(tx, 0, z)
			if isClear(pos, 1.5) then
				local treeFn = parkTrees[rng:NextInteger(1, #parkTrees)]
				sanitizeDecorModel(treeFn(CFrame.new(pos) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), rng:NextNumber(0.95, 1.42), folder), true)
			end
			local flPos = Vector3.new(xSide * rng:NextNumber(107, 118), 0, z + 10)
			if isClear(flPos, 1.0) then
				local flFn = floraFns[rng:NextInteger(1, #floraFns)]
				sanitizeDecorModel(flFn(CFrame.new(flPos) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), rng:NextNumber(0.85, 1.25), folder), true)
			end
		end
	end

	-- Rear & Front Outer Framing Groves
	for x = -114, 114, 18 do
		for _, zRow in ipairs({ -128, 122, 135 }) do
			local pos = Vector3.new(x, 0, zRow)
			if isClear(pos, 1.5) then
				local treeFn = parkTrees[rng:NextInteger(1, #parkTrees)]
				sanitizeDecorModel(treeFn(CFrame.new(pos) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), rng:NextNumber(1.0, 1.4), folder), true)
				local bPos = Vector3.new(x + 6, 0, zRow - 5)
				if isClear(bPos, 1.0) then
					sanitizeDecorModel(ClassicStudBiomeBuilder.BuildWildflowerPatch(CFrame.new(bPos), 1.1, folder), true)
				end
			end
		end
	end

	-- Scattered wildflowers, boulders, ferns & shrubs along edge buffer zones between bases
	for i = 1, 48 do
		local x = rng:NextNumber(-108, 108)
		local z = rng:NextNumber(-124, 132)
		local p = Vector3.new(x, 0, z)
		if isClear(p, 1.2) then
			local fn = floraFns[rng:NextInteger(1, #floraFns)]
			sanitizeDecorModel(fn(CFrame.new(p) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), rng:NextNumber(0.75, 1.15), folder), true)
		end
	end

	-- Subtle boulevard curb flowers near Plot path openings (non-colliding!)
	for _, xSide in ipairs({ -24.5, 24.5 }) do
		for _, zGap in ipairs({ -96, -54, -36, 22, 48, 92 }) do
			local p = Vector3.new(xSide, 0.02, zGap)
			if isClear(p, 0.5) then
				sanitizeDecorModel(ClassicStudBiomeBuilder.BuildWildflowerPatch(CFrame.new(p), 0.9, folder), true)
			end
		end
	end
end

-- ============================================================================
-- 6. GRAND BIOME TRANSITION GATE (Z = 143.8, clearing Shops & BiomeResetBarrier!)
-- ============================================================================
local function buildGrandTransitionGate(hub: Instance)
	local existing = hub:FindFirstChild("SanctuaryGrandGate")
	if existing and existing:GetAttribute("ExpeditionGateAssetId") then
		return
	end

	local m = Instance.new("Model")
	m.Name = "SanctuaryGrandGate"
	if existing then
		existing:Destroy()
	end

	local gateZ = 143.0
	local towerX = 22.3 -- |X| = [19.88..24.72] at base clears SanctuaryResetGate3D (|X|<=19.775) & flanking shops

	for _, xSign in ipairs({ -1, 1 }) do
		local tx = xSign * towerX
		local colTag = if xSign < 0 then "L" else "R"

		-- 1. Stepped Stone Bastion Plinth & Buttresses (Y = 0.52..5.36, CanCollide = false)
		makeNonCollidePart({
			name = "GateTowerPlinth_" .. colTag,
			size = Vector3.new(4.84, 1.2, 6.0),
			cframe = CFrame.new(tx, 1.12, gateZ),
			color = STONE_DEEP,
			material = Enum.Material.Cobblestone,
			parent = m,
		})
		makeNonCollidePart({
			name = "GateTowerBase_" .. colTag,
			size = Vector3.new(4.36, 3.2, 5.2),
			cframe = CFrame.new(tx, 3.30, gateZ),
			color = STONE_DARK,
			material = Enum.Material.Cobblestone,
			parent = m,
		})
		makeNonCollidePart({
			name = "GateTowerBaseTrim_" .. colTag,
			size = Vector3.new(4.64, 0.48, 5.5),
			cframe = CFrame.new(tx, 5.12, gateZ),
			color = STONE_GOLD_TRIM,
			material = Enum.Material.SmoothPlastic,
			parent = m,
		})
		for _, zFace in ipairs({ -1, 1 }) do
			local zTag = if zFace < 0 then "F" else "B"
			makeNonCollidePart({
				name = string.format("TowerButtress_%s_%s", colTag, zTag),
				size = Vector3.new(2.2, 3.4, 0.72),
				cframe = CFrame.new(tx, 2.9, gateZ + zFace * 2.88) * CFrame.Angles(zFace * math.rad(10), 0, 0),
				color = STONE_MID,
				material = Enum.Material.Cobblestone,
				parent = m,
			})
			makeNonCollidePart({
				name = string.format("TowerBaseRune_%s_%s", colTag, zTag),
				size = Vector3.new(1.1, 1.35, 0.24),
				cframe = CFrame.new(tx, 3.2, gateZ + zFace * 3.22),
				color = CRYSTAL_EMERALD,
				material = Enum.Material.Neon,
				parent = m,
			})
		end

		-- Front Guardian Brazier Pedestal (hub-facing foot of tower)
		local bzZ = gateZ - 3.95
		makeNonCollidePart({
			name = "BrazierBase_" .. colTag,
			size = Vector3.new(1.85, 1.9, 1.85),
			cframe = CFrame.new(tx, 1.48, bzZ),
			color = STONE_DEEP,
			material = Enum.Material.Cobblestone,
			parent = m,
		})
		makeNonCollidePart({
			name = "BrazierRim_" .. colTag,
			size = Vector3.new(2.1, 0.42, 2.1),
			cframe = CFrame.new(tx, 2.62, bzZ),
			color = STONE_GOLD_TRIM,
			material = Enum.Material.SmoothPlastic,
			parent = m,
		})
		makeNonCollidePart({
			name = "BrazierFlame_" .. colTag,
			size = Vector3.new(1.15, 1.15, 1.15),
			cframe = CFrame.new(tx, 3.15, bzZ) * CFrame.Angles(math.rad(25), math.rad(45), math.rad(15)),
			color = LANTERN_GLOW,
			material = Enum.Material.Neon,
			parent = m,
		})

		-- 2. Sculpted Timber Tower Shaft + Corner Stone Pilasters + Gold-Banded Collars (Y = 5.36..20.4)
		makeNonCollidePart({
			name = "GateTowerShaft_" .. colTag,
			size = Vector3.new(3.6, 15.1, 4.0),
			cframe = CFrame.new(tx, 12.9, gateZ),
			color = WOOD_DARK,
			material = Enum.Material.Wood,
			parent = m,
		})
		for _, cx in ipairs({ -1.62, 1.62 }) do
			for _, cz in ipairs({ -1.82, 1.82 }) do
				makeNonCollidePart({
					name = string.format("TowerPilaster_%s_%d_%d", colTag, if cx > 0 then 1 else 0, if cz > 0 then 1 else 0),
					size = Vector3.new(0.76, 15.0, 0.76),
					cframe = CFrame.new(tx + cx, 12.9, gateZ + cz),
					color = STONE_DEEP,
					material = Enum.Material.Cobblestone,
					parent = m,
				})
			end
		end

		for _, cy in ipairs({ 8.3, 13.6, 18.6 }) do
			makeNonCollidePart({
				name = "TowerCollar_" .. colTag .. "_" .. tostring(cy),
				size = Vector3.new(4.48, 0.72, 4.86),
				cframe = CFrame.new(tx, cy, gateZ),
				color = STONE_MID,
				material = Enum.Material.Cobblestone,
				parent = m,
			})
			makeNonCollidePart({
				name = "TowerCollarGold_" .. colTag .. "_" .. tostring(cy),
				size = Vector3.new(4.64, 0.24, 5.02),
				cframe = CFrame.new(tx, cy + 0.44, gateZ),
				color = STONE_GOLD_TRIM,
				material = Enum.Material.SmoothPlastic,
				parent = m,
			})
		end

		-- Proud Emerald Rune Channels (cleanly offset so zero Z-fighting)
		makeNonCollidePart({
			name = "TowerRuneOuterFrame_" .. colTag,
			size = Vector3.new(0.28, 9.8, 1.48),
			cframe = CFrame.new(tx + xSign * 1.94, 11.4, gateZ),
			color = STONE_GOLD_TRIM,
			material = Enum.Material.SmoothPlastic,
			parent = m,
		})
		makeNonCollidePart({
			name = "TowerRuneOuter_" .. colTag,
			size = Vector3.new(0.24, 9.2, 0.96),
			cframe = CFrame.new(tx + xSign * 2.08, 11.4, gateZ),
			color = CRYSTAL_EMERALD,
			material = Enum.Material.Neon,
			parent = m,
		})
		makeNonCollidePart({
			name = "TowerRuneBack_" .. colTag,
			size = Vector3.new(0.96, 8.2, 0.24),
			cframe = CFrame.new(tx, 11.4, gateZ + 2.12),
			color = CRYSTAL_EMERALD,
			material = Enum.Material.Neon,
			parent = m,
		})

		-- 3. Multi-Tiered Flared Pagoda Tower Roofs & Crystal Spire (Y = 20.4..29.0)
		makeNonCollidePart({
			name = "TowerRoof1Under_" .. colTag,
			size = Vector3.new(5.6, 0.65, 5.8),
			cframe = CFrame.new(tx, 20.75, gateZ),
			color = WOOD_WARM,
			material = Enum.Material.Wood,
			parent = m,
		})
		makeNonCollidePart({
			name = "TowerRoof1Leaf_" .. colTag,
			size = Vector3.new(6.5, 0.96, 6.7),
			cframe = CFrame.new(tx, 21.52, gateZ),
			color = LEAF_DEEP,
			material = Enum.Material.SmoothPlastic,
			parent = m,
		})
		makeNonCollidePart({
			name = "TowerRoof1Gold_" .. colTag,
			size = Vector3.new(6.74, 0.32, 6.94),
			cframe = CFrame.new(tx, 22.14, gateZ),
			color = STONE_GOLD_TRIM,
			material = Enum.Material.SmoothPlastic,
			parent = m,
		})
		for _, rx in ipairs({ -1, 1 }) do
			for _, rz in ipairs({ -1, 1 }) do
				makeNonCollidePart({
					name = string.format("TowerRoof1Horn_%s_%d_%d", colTag, if rx > 0 then 1 else 0, if rz > 0 then 1 else 0),
					size = Vector3.new(1.15, 0.42, 1.15),
					cframe = CFrame.new(tx + rx * 3.35, 22.28, gateZ + rz * 3.45)
						* CFrame.Angles(rz * math.rad(-18), 0, rx * math.rad(18)),
					color = BANNER_GOLD,
					material = Enum.Material.SmoothPlastic,
					parent = m,
				})
			end
		end

		-- Pagoda Lantern Story with Emerald Windows (Y = 22.3..24.3)
		makeNonCollidePart({
			name = "TowerLanternStory_" .. colTag,
			size = Vector3.new(3.5, 2.0, 3.7),
			cframe = CFrame.new(tx, 23.3, gateZ),
			color = WOOD_DEEP,
			material = Enum.Material.Wood,
			parent = m,
		})
		makeNonCollidePart({
			name = "TowerLanternWindowX_" .. colTag,
			size = Vector3.new(3.74, 1.15, 1.8),
			cframe = CFrame.new(tx, 23.3, gateZ),
			color = CRYSTAL_EMERALD,
			material = Enum.Material.Neon,
			parent = m,
		})
		makeNonCollidePart({
			name = "TowerLanternWindowZ_" .. colTag,
			size = Vector3.new(1.8, 1.15, 3.94),
			cframe = CFrame.new(tx, 23.3, gateZ),
			color = CRYSTAL_EMERALD,
			material = Enum.Material.Neon,
			parent = m,
		})

		-- Upper Pagoda Tier + Gold Finial Crystal Obelisk
		makeNonCollidePart({
			name = "TowerRoof2Leaf_" .. colTag,
			size = Vector3.new(4.8, 0.92, 5.0),
			cframe = CFrame.new(tx, 24.76, gateZ),
			color = LEAF_MID,
			material = Enum.Material.SmoothPlastic,
			parent = m,
		})
		makeNonCollidePart({
			name = "TowerRoof2Gold_" .. colTag,
			size = Vector3.new(5.06, 0.34, 5.26),
			cframe = CFrame.new(tx, 25.38, gateZ),
			color = STONE_GOLD_TRIM,
			material = Enum.Material.SmoothPlastic,
			parent = m,
		})
		makeNonCollidePart({
			name = "TowerFinialPedestal_" .. colTag,
			size = Vector3.new(2.2, 0.85, 2.2),
			cframe = CFrame.new(tx, 25.95, gateZ) * CFrame.Angles(0, math.rad(45), 0),
			color = STONE_DEEP,
			material = Enum.Material.Cobblestone,
			parent = m,
		})
		makeNonCollidePart({
			name = "TowerFinialGem_" .. colTag,
			size = Vector3.new(1.35, 2.6, 1.35),
			cframe = CFrame.new(tx, 27.65, gateZ) * CFrame.Angles(0, math.rad(45), 0),
			color = GOLD_GLOW,
			material = Enum.Material.Neon,
			parent = m,
		})

		-- 4. Diagonal Corbel Arch Knee-Brace & Ornate Hanging Cage Lantern (Y = 14.6..19.0)
		makeNonCollidePart({
			name = "ArchKneeBrace_" .. colTag,
			size = Vector3.new(6.8, 1.1, 2.2),
			cframe = CFrame.new(tx - xSign * 3.7, 17.5, gateZ) * CFrame.Angles(0, 0, xSign * math.rad(-42)),
			color = WOOD_DARK,
			material = Enum.Material.Wood,
			parent = m,
		})
		makeNonCollidePart({
			name = "ArchKneeTrim_" .. colTag,
			size = Vector3.new(6.9, 0.32, 2.42),
			cframe = CFrame.new(tx - xSign * 3.5, 17.95, gateZ) * CFrame.Angles(0, 0, xSign * math.rad(-42)),
			color = STONE_GOLD_TRIM,
			material = Enum.Material.SmoothPlastic,
			parent = m,
		})

		local bracketX = tx - xSign * 4.7
		makeNonCollidePart({
			name = "GateBracketArm_" .. colTag,
			size = Vector3.new(4.6, 0.62, 0.92),
			cframe = CFrame.new(tx - xSign * 3.1, 18.8, gateZ),
			color = WOOD_DARK,
			material = Enum.Material.Wood,
			parent = m,
		})
		makeNonCollidePart({
			name = "GateLanternChain_" .. colTag,
			size = Vector3.new(0.28, 1.5, 0.28),
			cframe = CFrame.new(bracketX, 17.8, gateZ),
			color = STONE_DEEP,
			parent = m,
		})
		makeNonCollidePart({
			name = "GateLanternRoof_" .. colTag,
			size = Vector3.new(2.3, 0.48, 2.3),
			cframe = CFrame.new(bracketX, 17.0, gateZ),
			color = STONE_DEEP,
			parent = m,
		})
		makeNonCollidePart({
			name = "GateLanternRoofGold_" .. colTag,
			size = Vector3.new(1.5, 0.32, 1.5),
			cframe = CFrame.new(bracketX, 17.35, gateZ),
			color = STONE_GOLD_TRIM,
			parent = m,
		})
		local lanOrb = makeNonCollidePart({
			name = "GateLanternGlow_" .. colTag,
			size = Vector3.new(1.42, 1.85, 1.42),
			cframe = CFrame.new(bracketX, 15.85, gateZ),
			color = LANTERN_GLOW,
			material = Enum.Material.Neon,
			parent = m,
		})
		for _, lx in ipairs({ -0.82, 0.82 }) do
			for _, lz in ipairs({ -0.82, 0.82 }) do
				makeNonCollidePart({
					name = string.format("LanternCageBar_%s_%d_%d", colTag, if lx > 0 then 1 else 0, if lz > 0 then 1 else 0),
					size = Vector3.new(0.22, 2.0, 0.22),
					cframe = CFrame.new(bracketX + lx, 15.85, gateZ + lz),
					color = STONE_DEEP,
					parent = m,
				})
			end
		end
		makeNonCollidePart({
			name = "GateLanternDrop_" .. colTag,
			size = Vector3.new(1.85, 0.35, 1.85),
			cframe = CFrame.new(bracketX, 14.78, gateZ),
			color = STONE_GOLD_TRIM,
			parent = m,
		})
		addWarmPointLight(lanOrb, 32, 1.6, LANTERN_GLOW, "GrandGateLantern")

		-- Draped emerald voxel vines on tower outer flanks
		for vIdx = 1, 3 do
			makeNonCollidePart({
				name = string.format("GateVine_%s_%d", colTag, vIdx),
				size = Vector3.new(0.55, 2.9 + vIdx * 1.15, 0.72),
				cframe = CFrame.new(tx + xSign * 2.15, 19.2 - vIdx * 1.55, gateZ + (vIdx - 2) * 1.35),
				color = if vIdx % 2 == 0 then LEAF_LIME else LEAF_MID,
				parent = m,
			})
		end

		-- 5. Animated Crimson & Gold Royal Sanctuary Banner (preserves GrandGateBanner contract)
		local bName = "GateBanner" .. colTag
		local banModel = Instance.new("Model")
		banModel.Name = bName
		banModel:SetAttribute("GrandGateBanner", true)
		local pivCF = CFrame.new(tx, 16.5, gateZ - 2.82)
		banModel:SetAttribute("PivotCFrame", pivCF)
		banModel.Parent = m

		makeNonCollidePart({ name = "BannerRod", size = Vector3.new(3.1, 0.36, 0.36), cframe = pivCF, color = WOOD_DARK, parent = banModel }):SetAttribute("StaticHanger", true)
		makeNonCollidePart({ name = "BannerMountL", size = Vector3.new(0.32, 0.34, 0.85), cframe = pivCF * CFrame.new(-1.1, 0, 0.45), color = STONE_DEEP, parent = banModel }):SetAttribute("StaticHanger", true)
		makeNonCollidePart({ name = "BannerMountR", size = Vector3.new(0.32, 0.34, 0.85), cframe = pivCF * CFrame.new(1.1, 0, 0.45), color = STONE_DEEP, parent = banModel }):SetAttribute("StaticHanger", true)
		makeNonCollidePart({ name = "BannerRodTipL", size = Vector3.new(0.32, 0.52, 0.52), cframe = pivCF * CFrame.new(-1.62, 0, 0), color = BANNER_GOLD, parent = banModel }):SetAttribute("StaticHanger", true)
		makeNonCollidePart({ name = "BannerRodTipR", size = Vector3.new(0.32, 0.52, 0.52), cframe = pivCF * CFrame.new(1.62, 0, 0), color = BANNER_GOLD, parent = banModel }):SetAttribute("StaticHanger", true)
		makeNonCollidePart({ name = "BannerCloth", size = Vector3.new(2.45, 5.1, 0.25), cframe = pivCF * CFrame.new(0, -2.75, 0), color = BANNER_RED, parent = banModel })
		makeNonCollidePart({ name = "BannerSideBorder", size = Vector3.new(2.62, 4.9, 0.16), cframe = pivCF * CFrame.new(0, -2.75, 0.02), color = BANNER_RED_DARK, parent = banModel })
		makeNonCollidePart({ name = "BannerTrim", size = Vector3.new(2.65, 0.56, 0.32), cframe = pivCF * CFrame.new(0, -5.56, 0), color = BANNER_GOLD, parent = banModel })
		buildVoxelPawRel(pivCF * CFrame.new(0, -2.4, -0.22) * CFrame.Angles(0, math.pi, 0), 0.78, Color3.fromRGB(252, 246, 232), Enum.Material.SmoothPlastic, banModel, "BannerPaw", 0.14)
	end

	-- 6. Monumental Stepped Timber & Stone Archway Span (Portal clear height = 19.3+, width = 40 studs)
	makeNonCollidePart({
		name = "ArchLowerBeamWide",
		size = Vector3.new(40.6, 1.0, 3.3),
		cframe = CFrame.new(0, 19.35, gateZ),
		color = WOOD_WARM,
		material = Enum.Material.Wood,
		parent = m,
	})
	makeNonCollidePart({
		name = "ArchLowerStepInner",
		size = Vector3.new(28.0, 0.68, 3.65),
		cframe = CFrame.new(0, 20.02, gateZ),
		color = STONE_GOLD_TRIM,
		material = Enum.Material.SmoothPlastic,
		parent = m,
	})
	makeNonCollidePart({
		name = "ArchLintelMain",
		size = Vector3.new(46.2, 3.4, 4.35),
		cframe = CFrame.new(0, 21.85, gateZ),
		color = WOOD_DARK,
		material = Enum.Material.Wood,
		parent = m,
	})
	makeNonCollidePart({
		name = "ArchLintelCornice",
		size = Vector3.new(47.8, 0.78, 4.95),
		cframe = CFrame.new(0, 24.02, gateZ),
		color = WOOD_WARM,
		material = Enum.Material.Wood,
		parent = m,
	})
	makeNonCollidePart({
		name = "ArchLintelRoof",
		size = Vector3.new(49.2, 1.15, 5.45),
		cframe = CFrame.new(0, 24.95, gateZ),
		color = STONE_DARK,
		material = Enum.Material.Cobblestone,
		parent = m,
	})
	makeNonCollidePart({
		name = "ArchLintelRoofGold",
		size = Vector3.new(49.6, 0.34, 5.7),
		cframe = CFrame.new(0, 25.66, gateZ),
		color = STONE_GOLD_TRIM,
		material = Enum.Material.SmoothPlastic,
		parent = m,
	})

	-- Battlement Merlon Studs along the Arch Roof
	for _, mx in ipairs({ -16.8, -13.2, -9.6, 9.6, 13.2, 16.8 }) do
		makeNonCollidePart({
			name = "ArchMerlon_" .. tostring(mx),
			size = Vector3.new(1.85, 1.1, 2.2),
			cframe = CFrame.new(mx, 26.35, gateZ),
			color = STONE_DEEP,
			material = Enum.Material.Cobblestone,
			parent = m,
		})
		makeNonCollidePart({
			name = "ArchMerlonGold_" .. tostring(mx),
			size = Vector3.new(2.05, 0.3, 2.4),
			cframe = CFrame.new(mx, 27.02, gateZ),
			color = STONE_GOLD_TRIM,
			material = Enum.Material.SmoothPlastic,
			parent = m,
		})
	end

	-- Dual-sided Ornate Framed Signboard on the Arch
	local signPart = makeNonCollidePart({
		name = "GateArchSignboard",
		size = Vector3.new(26.6, 3.25, 4.75),
		cframe = CFrame.new(0, 21.85, gateZ),
		color = WOOD_DEEP,
		material = Enum.Material.Wood,
		parent = m,
	})
	PlotVisualBuilder.AddSurfaceSign(
		signPart,
		Enum.NormalId.Front,
		"WILD EXPEDITION GATE",
		"PINE WOODS BIOME ->",
		Color3.fromRGB(36, 44, 58),
		GOLD_GLOW
	)
	PlotVisualBuilder.AddSurfaceSign(
		signPart,
		Enum.NormalId.Back,
		"SANCTUARY SAFE ZONE",
		"WELCOME HOME",
		Color3.fromRGB(36, 56, 42),
		CRYSTAL_EMERALD
	)

	makeNonCollidePart({ name = "SignFrameTop", size = Vector3.new(27.4, 0.42, 5.05), cframe = CFrame.new(0, 23.62, gateZ), color = STONE_GOLD_TRIM, parent = m })
	makeNonCollidePart({ name = "SignFrameBottom", size = Vector3.new(27.4, 0.42, 5.05), cframe = CFrame.new(0, 20.12, gateZ), color = STONE_GOLD_TRIM, parent = m })
	for _, sx in ipairs({ -13.9, 13.9 }) do
		makeNonCollidePart({ name = "SignFramePillar_" .. tostring(sx), size = Vector3.new(0.85, 3.95, 5.1), cframe = CFrame.new(sx, 21.85, gateZ), color = STONE_GOLD_TRIM, parent = m })
		makeNonCollidePart({ name = "SignSconceGem_" .. tostring(sx), size = Vector3.new(0.65, 1.35, 5.35), cframe = CFrame.new(sx, 21.85, gateZ), color = CRYSTAL_EMERALD, material = Enum.Material.Neon, parent = m })
	end

	-- 7. Heroic Crowning Sanctuary Heraldic Winged Emblem (Y = 25.8..35.4)
	makeNonCollidePart({
		name = "CrestPodiumWide",
		size = Vector3.new(12.2, 1.05, 3.8),
		cframe = CFrame.new(0, 26.32, gateZ),
		color = STONE_DEEP,
		material = Enum.Material.Cobblestone,
		parent = m,
	})
	makeNonCollidePart({
		name = "CrestPodiumGold",
		size = Vector3.new(10.6, 0.42, 3.3),
		cframe = CFrame.new(0, 27.04, gateZ),
		color = STONE_GOLD_TRIM,
		material = Enum.Material.SmoothPlastic,
		parent = m,
	})

	-- Sculpted Swept Sanctuary Wings flanking the center shield
	for _, wSign in ipairs({ -1, 1 }) do
		local wTag = if wSign < 0 then "L" else "R"
		for feather = 1, 3 do
			makeNonCollidePart({
				name = string.format("CrestWing_%s_%d", wTag, feather),
				size = Vector3.new(3.2 - feather * 0.35, 1.15, 1.25),
				cframe = CFrame.new(wSign * (4.9 + feather * 1.45), 27.3 + feather * 1.05, gateZ)
					* CFrame.Angles(0, 0, wSign * math.rad(16 + feather * 6)),
				color = STONE_GOLD_TRIM,
				material = Enum.Material.SmoothPlastic,
				parent = m,
			})
			makeNonCollidePart({
				name = string.format("CrestWingGem_%s_%d", wTag, feather),
				size = Vector3.new(1.5, 0.42, 1.48),
				cframe = CFrame.new(wSign * (4.9 + feather * 1.45), 27.3 + feather * 1.05, gateZ)
					* CFrame.Angles(0, 0, wSign * math.rad(16 + feather * 6)),
				color = CRYSTAL_EMERALD,
				material = Enum.Material.Neon,
				parent = m,
			})
		end
	end

	makeNonCollidePart({
		name = "CrestBackdrop",
		size = Vector3.new(8.6, 5.8, 2.3),
		cframe = CFrame.new(0, 30.05, gateZ),
		color = STONE_DEEP,
		material = Enum.Material.Cobblestone,
		parent = m,
	})
	makeNonCollidePart({
		name = "CrestSideTrimL",
		size = Vector3.new(0.65, 5.9, 2.55),
		cframe = CFrame.new(-4.5, 30.05, gateZ),
		color = STONE_GOLD_TRIM,
		material = Enum.Material.SmoothPlastic,
		parent = m,
	})
	makeNonCollidePart({
		name = "CrestSideTrimR",
		size = Vector3.new(0.65, 5.9, 2.55),
		cframe = CFrame.new(4.5, 30.05, gateZ),
		color = STONE_GOLD_TRIM,
		material = Enum.Material.SmoothPlastic,
		parent = m,
	})
	makeNonCollidePart({
		name = "CrestCrownBar",
		size = Vector3.new(9.9, 0.72, 2.75),
		cframe = CFrame.new(0, 33.25, gateZ),
		color = STONE_GOLD_TRIM,
		material = Enum.Material.SmoothPlastic,
		parent = m,
	})
	makeNonCollidePart({
		name = "CrestSpireGem",
		size = Vector3.new(1.45, 2.4, 1.45),
		cframe = CFrame.new(0, 34.6, gateZ) * CFrame.Angles(0, math.rad(45), 0),
		color = CRYSTAL_EMERALD,
		material = Enum.Material.Neon,
		parent = m,
	})
	buildVoxelPawRel(CFrame.new(0, 30.05, gateZ - 1.32) * CFrame.Angles(0, math.pi, 0), 1.65, GOLD_GLOW, Enum.Material.Neon, m, "CrestPawFront", 0.45)
	buildVoxelPawRel(CFrame.new(0, 30.05, gateZ + 1.32), 1.65, GOLD_GLOW, Enum.Material.Neon, m, "CrestPawBack", 0.45)

	m.Parent = hub
end

-- ============================================================================
-- 7. LAYERED VOXEL CLIFF EDGES & NATURAL FLOATING ISLAND ROCK DETAILS
-- ============================================================================
local function buildCliffEdges(hub: Instance)
	local folder = newContainer("HubCliffEdges", hub)
	local rng = Random.new(88421)

	local cliffEarths = {
		Color3.fromRGB(132, 92, 62),
		Color3.fromRGB(112, 78, 54),
		Color3.fromRGB(98, 84, 82),
	}

	-- West (X=-130) & East (X=+130) Stepped Layered Voxel Rim & Cliff Strata
	for _, xSide in ipairs({ -1, 1 }) do
		local xRim = xSide * 130
		for z = -134, 138, 14 do
			local jX = xSide * rng:NextNumber(0.5, 3.8)
			local segW = rng:NextNumber(5.2, 8.8)
			local segD = rng:NextNumber(11.5, 14.2)
			local capY = rng:NextNumber(0.35, 1.05)

			-- Mossy grass overhang lip
			makeNonCollidePart({
				name = "SideGrassLip_" .. xSide .. "_" .. z,
				size = Vector3.new(segW, 1.4, segD),
				cframe = CFrame.new(xRim + jX * 0.65, capY - 0.55, z),
				color = GRASS_SHADES[rng:NextInteger(1, #GRASS_SHADES)],
				material = Enum.Material.Plastic,
				materialVariant = "Studs",
				studded = true,
				parent = folder,
			})
			-- Upper dirt ledge
			makeNonCollidePart({
				name = "SideDirtStrata_" .. xSide .. "_" .. z,
				size = Vector3.new(segW + 1.2, 4.2, segD - 0.8),
				cframe = CFrame.new(xRim + jX * 0.45, -3.1, z),
				color = cliffEarths[1],
				material = Enum.Material.Slate,
				parent = folder,
			})
			-- Lower jagged rock buttress
			local rockH = rng:NextNumber(8.5, 14.5)
			makeNonCollidePart({
				name = "SideRockStrata_" .. xSide .. "_" .. z,
				size = Vector3.new(rng:NextNumber(4.5, 7.2), rockH, segD * 0.68),
				cframe = CFrame.new(xRim + jX * 0.9, -4.8 - rockH * 0.5, z),
				color = cliffEarths[rng:NextInteger(2, 3)],
				material = Enum.Material.Slate,
				parent = folder,
			})
			-- Occasional hanging voxel vine strip & cliffside bush
			if rng:NextNumber() < 0.58 then
				local vH = rng:NextNumber(4.5, 9.5)
				makeNonCollidePart({
					name = "CliffVine_" .. xSide .. "_" .. z,
					size = Vector3.new(0.65, vH, 1.1),
					cframe = CFrame.new(xRim + xSide * (segW * 0.5 + 0.25), -vH * 0.5 + 0.3, z + rng:NextNumber(-3, 3)),
					color = if rng:NextNumber() < 0.5 then LEAF_LIME else LEAF_MID,
					parent = folder,
				})
			end
			if rng:NextNumber() < 0.42 then
				makeNonCollidePart({
					name = "CliffEdgeBush_" .. xSide .. "_" .. z,
					size = Vector3.new(2.8, 1.8, 3.0),
					cframe = CFrame.new(xRim - xSide * 1.4, capY + 0.85, z),
					color = if rng:NextNumber() < 0.5 then LEAF_MID else LEAF_DEEP,
					parent = folder,
				})
			end
		end
	end

	-- South Back Rim (Z = -140) Stepped Layered Voxel Cliffs
	for x = -124, 124, 14 do
		local jZ = -rng:NextNumber(0.5, 3.8)
		local segW = rng:NextNumber(11.5, 14.2)
		local segD = rng:NextNumber(5.2, 8.8)
		local capY = rng:NextNumber(0.35, 1.05)

		makeNonCollidePart({
			name = "BackGrassLip_" .. x,
			size = Vector3.new(segW, 1.4, segD),
			cframe = CFrame.new(x, capY - 0.55, -140 + jZ * 0.65),
			color = GRASS_SHADES[rng:NextInteger(1, #GRASS_SHADES)],
			material = Enum.Material.Plastic,
			materialVariant = "Studs",
			studded = true,
			parent = folder,
		})
		makeNonCollidePart({
			name = "BackDirtStrata_" .. x,
			size = Vector3.new(segW - 0.8, 4.2, segD + 1.2),
			cframe = CFrame.new(x, -3.1, -140 + jZ * 0.45),
			color = cliffEarths[1],
			material = Enum.Material.Slate,
			parent = folder,
		})
		local rockH = rng:NextNumber(8.5, 14.5)
		makeNonCollidePart({
			name = "BackRockStrata_" .. x,
			size = Vector3.new(segW * 0.68, rockH, rng:NextNumber(4.5, 7.2)),
			cframe = CFrame.new(x, -4.8 - rockH * 0.5, -140 + jZ * 0.9),
			color = cliffEarths[rng:NextInteger(2, 3)],
			material = Enum.Material.Slate,
			parent = folder,
		})
		if rng:NextNumber() < 0.55 then
			local vH = rng:NextNumber(4.5, 9.5)
			makeNonCollidePart({
				name = "BackCliffVine_" .. x,
				size = Vector3.new(1.1, vH, 0.65),
				cframe = CFrame.new(x + rng:NextNumber(-3, 3), -vH * 0.5 + 0.3, -140 - segD * 0.5),
				color = LEAF_MID,
				parent = folder,
			})
		end
	end

	-- 6 Floating Satellite Island Outcrops hovering just off the Sanctuary Island Rim
	local outcroppings = {
		{ pos = Vector3.new(-144, -7.5, -138), sz = Vector3.new(11, 8, 11), yaw = 18 },
		{ pos = Vector3.new(144, -8.5, -136), sz = Vector3.new(12, 9, 10), yaw = -22 },
		{ pos = Vector3.new(-142, -9.0, -8), sz = Vector3.new(10, 10, 14), yaw = 12 },
		{ pos = Vector3.new(142, -9.5, -6), sz = Vector3.new(10, 11, 14), yaw = -14 },
		{ pos = Vector3.new(-141, -10.5, 92), sz = Vector3.new(9, 8, 12), yaw = 25 },
		{ pos = Vector3.new(141, -10.0, 96), sz = Vector3.new(9, 8, 12), yaw = -20 },
	}
	for idx, oc in ipairs(outcroppings) do
		local ocCF = CFrame.new(oc.pos) * CFrame.Angles(0, math.rad(oc.yaw), 0)
		makeNonCollidePart({
			name = "SatelliteRock_" .. idx,
			size = oc.sz,
			cframe = ocCF,
			color = Color3.fromRGB(88, 78, 84),
			material = Enum.Material.Slate,
			parent = folder,
		})
		makeNonCollidePart({
			name = "SatelliteKeel_" .. idx,
			size = Vector3.new(oc.sz.X * 0.6, oc.sz.Y * 0.75, oc.sz.Z * 0.6),
			cframe = ocCF * CFrame.new(0, -oc.sz.Y * 0.65, 0),
			color = Color3.fromRGB(68, 62, 74),
			material = Enum.Material.Basalt,
			parent = folder,
		})
		makeNonCollidePart({
			name = "SatelliteGrass_" .. idx,
			size = Vector3.new(oc.sz.X + 1.2, 1.4, oc.sz.Z + 1.2),
			cframe = ocCF * CFrame.new(0, oc.sz.Y * 0.5 + 0.5, 0),
			color = GRASS_SHADES[1],
			material = Enum.Material.Plastic,
			materialVariant = "Studs",
			studded = true,
			parent = folder,
		})
		makeNonCollidePart({
			name = "SatelliteVine_" .. idx,
			size = Vector3.new(0.8, 5.5, 0.8),
			cframe = ocCF * CFrame.new(oc.sz.X * 0.45, 0.2, 0),
			color = LEAF_LIME,
			parent = folder,
		})
	end
end

-- ============================================================================
-- MASTER ENTRYPOINT
-- ============================================================================
function SanctuaryHubLandscapeBuilder.ClearManaged(hub: Instance)
	for _, name in ipairs(MANAGED_CONTAINERS) do
		local ex = hub:FindFirstChild(name)
		local hasImportedVisual = ex and (
			(name == "CentralLandmark" and ex:GetAttribute("LandmarkAssetId"))
			or (name == "SanctuaryGrandGate" and ex:GetAttribute("ExpeditionGateAssetId"))
		)
		if ex and not hasImportedVisual then
			ex:Destroy()
		end
	end
	for _, legacyName in ipairs(LEGACY_PARTS_TO_REMOVE) do
		local leg = hub:FindFirstChild(legacyName)
		if leg then
			leg:Destroy()
		end
	end
end

function SanctuaryHubLandscapeBuilder.BuildAll(hub: Instance)
	if not hub then return end
	ClassicStudBiomeBuilder.EnsureClassicStudsVariant()
	SanctuaryHubLandscapeBuilder.ClearManaged(hub)

	buildRoadAndPlazas(hub)
	task.wait()
	buildCentralLandmark(hub)
	task.wait()
	buildPlotTerritoryFences(hub)
	task.wait()
	buildConnectingPaths(hub)
	task.wait()
	buildNatureLandscaping(hub)
	task.wait()
	buildGrandTransitionGate(hub)
	task.wait()
	buildCliffEdges(hub)
end

SanctuaryHubLandscapeBuilder.BuildCentralLandmark = buildCentralLandmark
SanctuaryHubLandscapeBuilder.BuildGrandGate = buildGrandTransitionGate

return SanctuaryHubLandscapeBuilder
