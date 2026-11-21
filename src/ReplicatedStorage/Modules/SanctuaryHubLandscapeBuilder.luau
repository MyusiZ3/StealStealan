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
	"CentralPlazaLandmark",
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
-- 2. CENTRAL LANDMARK: GLOWING 3D VOXEL PAW CRYSTAL MONUMENT
-- ============================================================================
local function buildCentralLandmark(hub: Instance)
	local m = Instance.new("Model")
	m.Name = "CentralPlazaLandmark"
	local existing = hub:FindFirstChild(m.Name)
	if existing then
		existing:Destroy()
	end

	local cx, cz = 0, CENTRAL_PLAZA_Z
	local floorY = 0.55

	-- Non-colliding center pivot core of octagonal fountain (walk-through friendly)
	local coreCollider = makePart({
		name = "FountainCoreCollider",
		size = Vector3.new(11.6, 5.5, 11.6),
		cframe = CFrame.new(cx, floorY + 2.75, cz),
		color = STONE_DARK,
		transparency = 1,
		canCollide = false,
		canQuery = false,
		parent = m,
	})
	coreCollider.CastShadow = false
	m.PrimaryPart = coreCollider

	makeNonCollidePart({
		name = "BaseStepOuterA",
		size = Vector3.new(14.8, 0.6, 10.6),
		cframe = CFrame.new(cx, floorY + 0.3, cz),
		color = STONE_MID,
		material = Enum.Material.Cobblestone,
		parent = m,
	})
	makeNonCollidePart({
		name = "BaseStepOuterB",
		size = Vector3.new(10.6, 0.6, 14.8),
		cframe = CFrame.new(cx, floorY + 0.3, cz),
		color = STONE_MID,
		material = Enum.Material.Cobblestone,
		parent = m,
	})
	makeNonCollidePart({
		name = "BaseStepDiagA",
		size = Vector3.new(13.0, 0.6, 13.0),
		cframe = CFrame.new(cx, floorY + 0.28, cz) * CFrame.Angles(0, math.rad(45), 0),
		color = STONE_DARK,
		material = Enum.Material.Cobblestone,
		parent = m,
	})
	makeNonCollidePart({
		name = "BasinRim",
		size = Vector3.new(12.0, 0.9, 12.0),
		cframe = CFrame.new(cx, floorY + 0.9, cz),
		color = STONE_CREAM,
		material = Enum.Material.Cobblestone,
		parent = m,
	})
	makeNonCollidePart({
		name = "WaterBasin",
		size = Vector3.new(10.4, 0.45, 10.4),
		cframe = CFrame.new(cx, floorY + 1.18, cz),
		color = WATER_AQUA,
		material = Enum.Material.Glass,
		transparency = 0.22,
		parent = m,
	})

	-- Four mossy stone corner piers + glowing amber altar lanterns
	for i, corner in ipairs({
		Vector3.new(-4.8, 0, -4.8),
		Vector3.new(4.8, 0, -4.8),
		Vector3.new(-4.8, 0, 4.8),
		Vector3.new(4.8, 0, 4.8),
	}) do
		local cPos = Vector3.new(cx, floorY, cz) + corner
		makeNonCollidePart({
			name = "CornerPier_" .. i,
			size = Vector3.new(2.0, 3.2, 2.0),
			cframe = CFrame.new(cPos + Vector3.new(0, 1.6, 0)),
			color = STONE_DARK,
			material = Enum.Material.Cobblestone,
			parent = m,
		})
		makeNonCollidePart({
			name = "CornerPierMoss_" .. i,
			size = Vector3.new(1.8, 0.55, 1.8),
			cframe = CFrame.new(cPos + Vector3.new(0, 1.35, 0)),
			color = LEAF_MID,
			parent = m,
		})
		local cLan = makeNonCollidePart({
			name = "CornerAltarLantern_" .. i,
			size = Vector3.new(1.1, 1.1, 1.1),
			cframe = CFrame.new(cPos + Vector3.new(0, 3.85, 0)),
			color = LANTERN_GLOW,
			material = Enum.Material.Neon,
			parent = m,
		})
		makeNonCollidePart({
			name = "CornerAltarCap_" .. i,
			size = Vector3.new(1.5, 0.35, 1.5),
			cframe = CFrame.new(cPos + Vector3.new(0, 4.55, 0)),
			color = STONE_GOLD_TRIM,
			parent = m,
		})
		addWarmPointLight(cLan, 20, 0.85, LANTERN_GLOW, "LandmarkLantern")
	end

	-- Central Stone Pedestal + Golden Sanctuary Trim + 4-Sided Sculpted 3D Voxel Paw Reliefs
	makeNonCollidePart({
		name = "AltarPedestalLower",
		size = Vector3.new(5.8, 2.2, 5.8),
		cframe = CFrame.new(cx, floorY + 2.3, cz),
		color = STONE_DEEP,
		material = Enum.Material.Cobblestone,
		parent = m,
	})
	makeNonCollidePart({
		name = "AltarGoldCollar",
		size = Vector3.new(6.2, 0.55, 6.2),
		cframe = CFrame.new(cx, floorY + 3.65, cz),
		color = STONE_GOLD_TRIM,
		parent = m,
	})
	makeNonCollidePart({
		name = "AltarPedestalUpper",
		size = Vector3.new(4.4, 4.4, 4.4),
		cframe = CFrame.new(cx, floorY + 6.1, cz),
		color = STONE_DEEP,
		material = Enum.Material.Cobblestone,
		parent = m,
	})
	makeNonCollidePart({
		name = "AltarCrown",
		size = Vector3.new(5.0, 0.75, 5.0),
		cframe = CFrame.new(cx, floorY + 8.65, cz),
		color = STONE_GOLD_TRIM,
		parent = m,
	})

	-- Large 3D Glowing Golden Paw Emblem on South (-Z) and North (+Z) + Smaller on West/East!
	local pawY = floorY + 6.2
	buildVoxelPawRel(CFrame.new(cx, pawY, cz + 2.35), 1.45, GOLD_GLOW, Enum.Material.Neon, m, "NorthPaw", 0.55)
	buildVoxelPawRel(CFrame.new(cx, pawY, cz - 2.35) * CFrame.Angles(0, math.pi, 0), 1.45, GOLD_GLOW, Enum.Material.Neon, m, "SouthPaw", 0.55)
	buildVoxelPawRel(CFrame.new(cx - 2.35, pawY, cz) * CFrame.Angles(0, math.rad(-90), 0), 1.15, GOLD_GLOW, Enum.Material.Neon, m, "WestPaw", 0.45)
	buildVoxelPawRel(CFrame.new(cx + 2.35, pawY, cz) * CFrame.Angles(0, math.rad(90), 0), 1.15, GOLD_GLOW, Enum.Material.Neon, m, "EastPaw", 0.45)

	-- Floating Magical Sanctuary Crystal Core + Orbiting Rune Cubes
	local crystalY = floorY + 13.8
	local crystalCore = makeNonCollidePart({
		name = "LandmarkCrystalCore",
		size = Vector3.new(2.6, 5.2, 2.6),
		cframe = CFrame.new(cx, crystalY, cz) * CFrame.Angles(0, math.rad(45), 0),
		color = CRYSTAL_CYAN,
		material = Enum.Material.Neon,
		parent = m,
	})
	crystalCore:SetAttribute("BaseCFrame", crystalCore.CFrame)
	addWarmPointLight(crystalCore, 34, 1.7, CRYSTAL_CYAN, "LandmarkCrystalLight")

	makeNonCollidePart({
		name = "LandmarkCrystalTipTop",
		size = Vector3.new(1.5, 2.2, 1.5),
		cframe = CFrame.new(cx, crystalY + 3.4, cz) * CFrame.Angles(0, math.rad(45), 0),
		color = CRYSTAL_EMERALD,
		material = Enum.Material.Glass,
		transparency = 0.25,
		parent = m,
	})
	makeNonCollidePart({
		name = "LandmarkCrystalTipBot",
		size = Vector3.new(1.5, 2.0, 1.5),
		cframe = CFrame.new(cx, crystalY - 3.3, cz) * CFrame.Angles(0, math.rad(45), 0),
		color = CRYSTAL_EMERALD,
		material = Enum.Material.Glass,
		transparency = 0.25,
		parent = m,
	})

	for i = 1, 4 do
		local ang = math.rad((i - 1) * 90 + 45)
		local r = 4.6
		local orbCF = CFrame.new(cx + math.cos(ang) * r, crystalY + (if i % 2 == 0 then 0.8 else -0.8), cz + math.sin(ang) * r)
			* CFrame.Angles(math.rad(35), ang, math.rad(25))
		local orb = makeNonCollidePart({
			name = "LandmarkRuneOrb_" .. i,
			size = Vector3.new(1.1, 1.1, 1.1),
			cframe = orbCF,
			color = if i % 2 == 0 then GOLD_GLOW else CRYSTAL_EMERALD,
			material = Enum.Material.Neon,
			parent = m,
		})
		orb:SetAttribute("OrbitAngle", ang)
		orb:SetAttribute("OrbitRadius", r)
		orb:SetAttribute("BaseY", orbCF.Position.Y)
		orb:SetAttribute("CenterPos", Vector3.new(cx, crystalY, cz))
	end

	m.Parent = hub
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
	local m = Instance.new("Model")
	m.Name = "SanctuaryGrandGate"
	local existing = hub:FindFirstChild(m.Name)
	if existing then
		existing:Destroy()
	end

	local gateZ = 143.0
	local towerX = 22.3 -- |X| = [19.8..24.8] clears LassoShop (-24.9) & TrailShop (+25.1), Z<146.9 clears BiomeResetBarrier!

	for sideIdx, xSign in ipairs({ -1, 1 }) do
		local tx = xSign * towerX
		local colTag = if xSign < 0 then "L" else "R"

		-- Gate tower base & shaft (CanCollide = false so players/vehicles never snag)
		makePart({
			name = "GateTowerBase_" .. colTag,
			size = Vector3.new(4.8, 4.2, 5.2),
			cframe = CFrame.new(tx, 2.1, gateZ),
			color = STONE_DARK,
			material = Enum.Material.Cobblestone,
			canCollide = false,
			parent = m,
		})
		makePart({
			name = "GateTowerShaft_" .. colTag,
			size = Vector3.new(3.8, 16.5, 4.2),
			cframe = CFrame.new(tx, 12.2, gateZ),
			color = WOOD_DARK,
			material = Enum.Material.Wood,
			canCollide = false,
			parent = m,
		})

		-- Stepped stone collars & glowing emerald rune inlays
		for _, cy in ipairs({ 4.5, 11.5, 18.8 }) do
			makeNonCollidePart({
				name = "TowerCollar_" .. colTag .. "_" .. cy,
				size = Vector3.new(4.6, 0.85, 4.9),
				cframe = CFrame.new(tx, cy, gateZ),
				color = STONE_MID,
				material = Enum.Material.Cobblestone,
				parent = m,
			})
		end
		makeNonCollidePart({
			name = "TowerRuneStrip_" .. colTag,
			size = Vector3.new(1.1, 8.2, 4.5),
			cframe = CFrame.new(tx, 11.5, gateZ),
			color = CRYSTAL_EMERALD,
			material = Enum.Material.Neon,
			parent = m,
		})

		-- Tiered adventure pagoda tower roof cap (Y = 20.5..25.5)
		makeNonCollidePart({
			name = "TowerRoofLower_" .. colTag,
			size = Vector3.new(5.0, 1.1, 5.2),
			cframe = CFrame.new(tx, 21.0, gateZ),
			color = WOOD_WARM,
			material = Enum.Material.Wood,
			parent = m,
		})
		makeNonCollidePart({
			name = "TowerRoofUpper_" .. colTag,
			size = Vector3.new(3.8, 1.4, 4.0),
			cframe = CFrame.new(tx, 22.2, gateZ),
			color = LEAF_DEEP,
			parent = m,
		})
		makeNonCollidePart({
			name = "TowerFinialGem_" .. colTag,
			size = Vector3.new(1.5, 1.8, 1.5),
			cframe = CFrame.new(tx, 23.8, gateZ) * CFrame.Angles(0, math.rad(45), 0),
			color = GOLD_GLOW,
			material = Enum.Material.Neon,
			parent = m,
		})

		-- Hanging warm lantern suspended inward from tower bracket (Y=16.8, plenty high above vehicles/pets)
		local bracketX = tx - xSign * 3.8
		makeNonCollidePart({
			name = "GateBracketArm_" .. colTag,
			size = Vector3.new(3.6, 0.65, 0.85),
			cframe = CFrame.new(tx - xSign * 2.5, 19.0, gateZ),
			color = WOOD_DARK,
			material = Enum.Material.Wood,
			parent = m,
		})
		makeNonCollidePart({
			name = "GateLanternChain_" .. colTag,
			size = Vector3.new(0.32, 1.6, 0.32),
			cframe = CFrame.new(bracketX, 18.0, gateZ),
			color = STONE_DEEP,
			parent = m,
		})
		local lanOrb = makeNonCollidePart({
			name = "GateLanternGlow_" .. colTag,
			size = Vector3.new(1.5, 1.75, 1.5),
			cframe = CFrame.new(bracketX, 16.5, gateZ),
			color = LANTERN_GLOW,
			material = Enum.Material.Neon,
			parent = m,
		})
		makeNonCollidePart({
			name = "GateLanternRoof_" .. colTag,
			size = Vector3.new(2.0, 0.45, 2.0),
			cframe = CFrame.new(bracketX, 17.5, gateZ),
			color = STONE_DEEP,
			parent = m,
		})
		addWarmPointLight(lanOrb, 28, 1.5, LANTERN_GLOW, "GrandGateLantern")

		-- Draped emerald voxel vines on the towers
		for vIdx = 1, 3 do
			makeNonCollidePart({
				name = string.format("GateVine_%s_%d", colTag, vIdx),
				size = Vector3.new(0.55, 2.8 + vIdx * 1.1, 0.75),
				cframe = CFrame.new(tx + xSign * 2.1, 18.5 - vIdx * 1.4, gateZ + (vIdx - 2) * 1.2),
				color = if vIdx % 2 == 0 then LEAF_LIME else LEAF_MID,
				parent = m,
			})
		end

		-- Hanging Crimson/Gold Sanctuary Banner outside SanctuaryExitGate (Hub-facing, Z=141.1)
		local bName = "GateBanner" .. colTag
		local banModel = Instance.new("Model")
		banModel.Name = bName
		banModel:SetAttribute("GrandGateBanner", true)
		local pivCF = CFrame.new(tx, 16.5, gateZ - 2.65)
		banModel:SetAttribute("PivotCFrame", pivCF)
		banModel.Parent = m

		makeNonCollidePart({
			name = "BannerRod",
			size = Vector3.new(2.8, 0.35, 0.35),
			cframe = pivCF,
			color = WOOD_DARK,
			parent = banModel,
		}):SetAttribute("StaticHanger", true)
		makeNonCollidePart({
			name = "BannerCloth",
			size = Vector3.new(2.3, 4.6, 0.25),
			cframe = pivCF * CFrame.new(0, -2.5, 0),
			color = BANNER_RED,
			parent = banModel,
		})
		makeNonCollidePart({
			name = "BannerTrim",
			size = Vector3.new(2.5, 0.55, 0.32),
			cframe = pivCF * CFrame.new(0, -5.05, 0),
			color = BANNER_GOLD,
			parent = banModel,
		})
		buildVoxelPawRel(pivCF * CFrame.new(0, -2.3, -0.18) * CFrame.Angles(0, math.pi, 0), 0.72, Color3.fromRGB(252, 246, 232), Enum.Material.SmoothPlastic, banModel, "BannerPaw", 0.14)
	end

	-- Massive Spanning Timber & Stone Arch Lintel (Portal clear height = 19.5 studs, width = 40 studs!)
	makeNonCollidePart({
		name = "ArchLintelMain",
		size = Vector3.new(47.2, 3.2, 4.2),
		cframe = CFrame.new(0, 21.1, gateZ),
		color = WOOD_DARK,
		material = Enum.Material.Wood,
		parent = m,
	})
	makeNonCollidePart({
		name = "ArchLintelRoof",
		size = Vector3.new(49.5, 1.35, 5.2),
		cframe = CFrame.new(0, 23.2, gateZ),
		color = STONE_DARK,
		material = Enum.Material.Cobblestone,
		parent = m,
	})
	makeNonCollidePart({
		name = "ArchLowerBeam",
		size = Vector3.new(41.5, 1.1, 3.4),
		cframe = CFrame.new(0, 19.3, gateZ),
		color = WOOD_WARM,
		material = Enum.Material.Wood,
		parent = m,
	})

	-- Dual-sided Crisp Wood Signboard on the Arch
	local signPart = makeNonCollidePart({
		name = "GateArchSignboard",
		size = Vector3.new(26, 3.4, 4.6),
		cframe = CFrame.new(0, 21.1, gateZ),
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

	-- Centerpiece Glowing Golden Paw Crest Crowning the Grand Gate
	makeNonCollidePart({
		name = "CrestBackdrop",
		size = Vector3.new(8.2, 5.8, 2.2),
		cframe = CFrame.new(0, 26.6, gateZ),
		color = STONE_DEEP,
		material = Enum.Material.Cobblestone,
		parent = m,
	})
	makeNonCollidePart({
		name = "CrestBorder",
		size = Vector3.new(8.8, 0.7, 2.6),
		cframe = CFrame.new(0, 29.7, gateZ),
		color = STONE_GOLD_TRIM,
		parent = m,
	})
	buildVoxelPawRel(CFrame.new(0, 26.6, gateZ - 1.25) * CFrame.Angles(0, math.pi, 0), 1.55, GOLD_GLOW, Enum.Material.Neon, m, "CrestPawFront", 0.45)
	buildVoxelPawRel(CFrame.new(0, 26.6, gateZ + 1.25), 1.55, GOLD_GLOW, Enum.Material.Neon, m, "CrestPawBack", 0.45)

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
		if ex then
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

return SanctuaryHubLandscapeBuilder
