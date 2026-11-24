--!strict
-- PrimordialVehicleBuilder.luau
-- Builds the Primordial Tier Vehicle: "Primordial Void Dragon"
-- Reference-faithful low-profile voxel dragon hypercar with pearl-white armor,
-- royal gold trim, deep void-purple chassis, glowing violet/magenta crystals,
-- 4 articulated cogged energy wheels, dynamic rear wings, rotating golden halo,
-- counter-rotating purple galaxy vortex, and modular VFX/Sound rigs.

local SoundService = game:GetService("SoundService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SoundConfig = require(ReplicatedStorage.Config.SoundConfig)

local BlenderDragonBuilder: any = nil
local function getBlenderBuilder(): any
	if BlenderDragonBuilder then
		return BlenderDragonBuilder
	end
	local folder = script.Parent:FindFirstChild("DragonBlender")
	local mod = if folder then folder:FindFirstChild("BlenderDragonBuilder") else nil
	if mod and mod:IsA("ModuleScript") then
		local ok, loaded = pcall(require, mod)
		if ok and type(loaded) == "table" then
			BlenderDragonBuilder = loaded
		end
	end
	return BlenderDragonBuilder
end

local PrimordialVehicleBuilder = {}

-- Exact Color Palette matching Primordial Void Dragon reference sheet
local C_WHITE = Color3.fromRGB(244, 238, 255)
local C_WHITE_SHADE = Color3.fromRGB(216, 204, 240)
local C_GOLD = Color3.fromRGB(255, 194, 48)
local C_GOLD_DEEP = Color3.fromRGB(212, 144, 24)
local C_CHASSIS = Color3.fromRGB(38, 20, 58)
local C_CHASSIS_DARK = Color3.fromRGB(24, 12, 38)
local C_VIOLET = Color3.fromRGB(132, 42, 235)
local C_MAGENTA = Color3.fromRGB(242, 108, 255)
local C_CORE_WHITE = Color3.fromRGB(255, 238, 255)

-- Authorized project VFX texture IDs (reused from VFXPresets / PrimordialCrateBuilder)
local TEX_SIGIL_OUTER = "rbxassetid://16618677089"
local TEX_SIGIL_INNER = "rbxassetid://93858335764593"
local TEX_CORE_GLOW = "rbxassetid://1360388830"
local TEX_SPARK_STAR = "rbxassetid://14032952906"
local TEX_LIGHTNING_BEAM = "rbxassetid://136218893343214"
local TEX_ENERGY_TRAIL = "rbxassetid://80274190343663"
local TEX_NOS_FLAME_FLIP = "rbxassetid://12782553831"
local TEX_NOS_SMOKE = "rbxassetid://17087884204"

export type BuildOptions = {
	forViewport: boolean?,
	lowVFX: boolean?,
}

local WHEEL_RADIUS = 1.15

local function makeBox(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material?,
	transparency: number?,
	castShadow: boolean?
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.Transparency = transparency or 0
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	p.CastShadow = if castShadow ~= nil then castShadow else false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p:SetAttribute("BaseTransparency", p.Transparency)
	p.Parent = parent
	return p
end

local function makeCyl(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material?,
	transparency: number?
): Part
	local p = makeBox(parent, name, size, cf, color, material, transparency, false)
	p.Shape = Enum.PartType.Cylinder
	return p
end

local function makeAtt(parent: Instance, name: string, pos: Vector3): Attachment
	local a = Instance.new("Attachment")
	a.Name = name
	a.Position = pos
	a.Parent = parent
	return a
end

-- Four wedges meet along the ridge of a bicolored cut crystal.
local function buildCrystalCluster(parent: Instance, name: string, cf: CFrame, sc: number,
	sizeScale: number, tagAttr: string?, withCore: boolean?)
	local size = sc * sizeScale
	local cut = cf * CFrame.Angles(0, math.rad(18), math.rad(-7))
	for half = 0, 1 do
		local height = (if half == 0 then 0.92 else 0.42) * size
		local face = cut * CFrame.Angles(0, 0, half * math.pi)
		for _, side in { -1, 1 } do
			local facet = makeBox(parent, string.format("%s_Facet_%d_%d", name, half, side),
				Vector3.new(0.46 * size, height, 0.38 * size),
				face * CFrame.new(side * 0.19 * size, height * 0.5, 0) * CFrame.Angles(0, -side * math.pi / 2, 0),
				if side < 0 then C_VIOLET else C_MAGENTA, Enum.Material.Neon, 0.12)
			facet.Shape = Enum.PartType.Wedge
			-- Keep the shadow facet saturated while the opposite face pulses.
			facet:SetAttribute("PulseCrystal", side > 0)
			if tagAttr then facet:SetAttribute(tagAttr, true) end
		end
	end
	if withCore then
		makeBox(parent, name .. "_Heart", Vector3.new(0.18, 0.18, 0.50) * size,
			cut * CFrame.Angles(0, 0, math.pi / 4), C_CORE_WHITE, Enum.Material.Neon)
	end
end

-- Builds one articulated cogged voxel wheel assembly centered at centerPos
-- Local rotation: X = spin forward/reverse, Y = steering (front wheels)
local function buildWheelAssembly(
	parent: Instance,
	name: string,
	centerPos: Vector3,
	sideSign: number, -- -1 = left, +1 = right
	isFront: boolean,
	sc: number
): Model
	local wheelModel = Instance.new("Model")
	wheelModel.Name = name
	wheelModel:SetAttribute("WheelSide", sideSign)
	wheelModel:SetAttribute("IsFrontWheel", isFront)
	wheelModel:SetAttribute("WheelRadius", WHEEL_RADIUS * sc)
	wheelModel.Parent = parent

	local hubCF = CFrame.new(centerPos * sc)
	local hub = makeBox(wheelModel, "WheelHub", Vector3.new(0.35 * sc, 0.35 * sc, 0.35 * sc), hubCF, C_CHASSIS_DARK, Enum.Material.SmoothPlastic, 1)
	wheelModel.PrimaryPart = hub

	-- Inner dark-purple tire drum (Cylinder axis = local X, matches axle!)
	makeCyl(
		wheelModel,
		"TireCore",
		Vector3.new(0.88 * sc, 1.88 * sc, 1.88 * sc),
		hubCF,
		C_CHASSIS_DARK,
		Enum.Material.SmoothPlastic
	)

	-- Recessed deep-purple wheel dish + outer gold rim ring
	makeCyl(
		wheelModel,
		"GoldRimRing",
		Vector3.new(0.94 * sc, 1.66 * sc, 1.66 * sc),
		hubCF,
		C_GOLD_DEEP,
		Enum.Material.Metal
	)
	makeCyl(
		wheelModel,
		"RimDish",
		Vector3.new(0.98 * sc, 1.38 * sc, 1.38 * sc),
		hubCF,
		C_CHASSIS,
		Enum.Material.SmoothPlastic
	)

	-- Eight tangential tread plates surround the recessed energy hub.
	for i = 0, 7 do
		local ang = math.rad(i * 45)
		makeBox(
			wheelModel,
			"GoldTreadBar_" .. i,
			Vector3.new(0.96 * sc, 0.26 * sc, 0.83 * sc),
			hubCF * CFrame.Angles(ang, 0, 0) * CFrame.new(0, sc, 0),
			if i % 2 == 0 then C_GOLD else C_GOLD_DEEP,
			Enum.Material.Metal
		)
	end

	-- Glowing Violet-Magenta X-Star Wheel Energy Core spanning cleanly through both inner & outer wheel faces!
	local spoke1 = makeBox(
		wheelModel,
		"EnergySpokeA",
		Vector3.new(1.04 * sc, 1.34 * sc, 0.22 * sc),
		hubCF * CFrame.Angles(math.rad(45), 0, 0),
		C_VIOLET,
		Enum.Material.Neon
	)
	spoke1:SetAttribute("WheelCore", true)

	local spoke2 = makeBox(
		wheelModel,
		"EnergySpokeB",
		Vector3.new(1.04 * sc, 1.34 * sc, 0.22 * sc),
		hubCF * CFrame.Angles(math.rad(-45), 0, 0),
		C_VIOLET,
		Enum.Material.Neon
	)
	spoke2:SetAttribute("WheelCore", true)

	local coreDiamond = makeBox(
		wheelModel,
		"EnergyCoreDiamond",
		Vector3.new(1.08 * sc, 0.64 * sc, 0.64 * sc),
		hubCF * CFrame.Angles(math.rad(45), 0, 0),
		C_MAGENTA,
		Enum.Material.Neon
	)
	coreDiamond:SetAttribute("WheelCore", true)

	local coreCenter = makeBox(
		wheelModel,
		"EnergyCoreWhite",
		Vector3.new(1.12 * sc, 0.28 * sc, 0.28 * sc),
		hubCF * CFrame.Angles(math.rad(45), 0, 0),
		C_CORE_WHITE,
		Enum.Material.Neon
	)
	coreCenter:SetAttribute("WheelCore", true)

	return wheelModel
end

-- Builds articulated Rear Wing assembly (Left or Right)
local function buildRearWing(parent: Instance, name: string, sideSign: number, sc: number): Model
	local wing = Instance.new("Model")
	wing.Name = name
	wing:SetAttribute("WingSide", sideSign)
	wing.Parent = parent

	local pivotPos = Vector3.new(sideSign * 2.02, 2.08, 2.30) * sc
	local pivotCF = CFrame.new(pivotPos)
	local piv = makeBox(wing, "WingPivot", Vector3.new(0.32 * sc, 0.32 * sc, 0.32 * sc), pivotCF, C_GOLD, Enum.Material.Metal, 1)
	wing.PrimaryPart = piv

	-- Base mounting bracket
	makeBox(
		wing,
		"WingMount",
		Vector3.new(0.46 * sc, 0.62 * sc, 0.92 * sc),
		pivotCF * CFrame.new(sideSign * 0.12 * sc, 0.06 * sc, 0.18 * sc),
		C_GOLD_DEEP,
		Enum.Material.Metal
	)

	-- Swept royal-gold leading spar (rises back & outward at heroic angle)
	local sparCF = pivotCF
		* CFrame.new(sideSign * 0.88 * sc, 1.15 * sc, 1.08 * sc)
		* CFrame.Angles(math.rad(34), math.rad(sideSign * -18), math.rad(sideSign * -30))
	makeBox(wing, "GoldLeadingSpar", Vector3.new(0.38 * sc, 2.85 * sc, 0.56 * sc), sparCF, C_GOLD, Enum.Material.Metal)

	-- 3 stepped pearl-white voxel feather blades fanning back behind the golden spar
	local featherSpecs = {
		{ x = 1.30, y = 1.60, z = 1.65, len = 2.65, w = 0.66, h = 0.78, col = C_WHITE, pitch = -29, roll = -30 },
		{ x = 1.06, y = 1.02, z = 1.64, len = 2.40, w = 0.64, h = 0.72, col = C_WHITE_SHADE, pitch = -21, roll = -23 },
		{ x = 0.84, y = 0.48, z = 1.48, len = 2.04, w = 0.54, h = 0.57, col = C_WHITE, pitch = -13, roll = -18 },
	}
	for idx, f in ipairs(featherSpecs) do
		local fCF = pivotCF
			* CFrame.new(sideSign * f.x * sc, f.y * sc, f.z * sc)
			* CFrame.Angles(math.rad(f.pitch), math.rad(sideSign * 23), math.rad(sideSign * f.roll))
		makeBox(
			wing,
			"FeatherBlade_" .. idx,
			Vector3.new(f.w * sc, f.h * sc, f.len * sc),
			fCF,
			f.col,
			Enum.Material.SmoothPlastic
		)
	end

	-- Glowing magenta-violet wingtip energy feather + spike
	local energyTip = makeBox(
		wing,
		"WingEnergyEdge",
		Vector3.new(0.20 * sc, 0.42 * sc, 1.55 * sc),
		pivotCF
			* CFrame.new(sideSign * 1.56 * sc, 2.11 * sc, 2.02 * sc)
			* CFrame.Angles(math.rad(-29), math.rad(sideSign * 23), math.rad(sideSign * -30)),
		C_MAGENTA,
		Enum.Material.Neon,
		0.08
	)
	energyTip:SetAttribute("PulseCrystal", true)

	-- Wingtip attachment for High-Speed white-violet trails & lightning beams
	makeAtt(energyTip, "WingTipTrailA0", Vector3.new(0, 0.22 * sc, 0.72 * sc))
	makeAtt(energyTip, "WingTipTrailA1", Vector3.new(0, -0.22 * sc, 0.72 * sc))
	makeAtt(energyTip, "WingArcAttachment", Vector3.new(0, 0, 0.45 * sc))

	return wing
end

function PrimordialVehicleBuilder.Build(scaleFactor: number?, opts: BuildOptions?): Model
	-- Prefer the Blender-sculpted Slot_04_BlenderVoidDragon asset (auto-falls back to native voxel Part builder if unavailable)
	local blender = getBlenderBuilder()
	if blender and type(blender.Build) == "function" then
		local ok, blenderModel = pcall(blender.Build, scaleFactor, opts)
		if ok and typeof(blenderModel) == "Instance" and blenderModel:IsA("Model") then
			return blenderModel
		end
	end

	local sc = scaleFactor or 1.0
	local forViewport = (opts ~= nil and opts.forViewport == true)
	local lowVFX = (opts ~= nil and opts.lowVFX == true)

	local root = Instance.new("Model")
	root.Name = "PrimordialVoidDragon"
	root:SetAttribute("VehicleStyle", "PrimordialVoidDragon")
	root:SetAttribute("VehicleRarity", "Primordial")
	root:SetAttribute("VehicleScale", sc)
	root:SetAttribute("WheelRadius", WHEEL_RADIUS * sc)
	root:SetAttribute("SeatHeightOffset", 1.42 * sc)
	root:SetAttribute("SeatOffsetZ", -0.45)
	root:SetAttribute("SeatHipBonusR15", 0.06)
	root:SetAttribute("SeatHipR6", 0.55)

	-- Top-level recommended hierarchy
	local mChassis = Instance.new("Model")
	mChassis.Name = "Chassis"
	mChassis.Parent = root

	local mBody = Instance.new("Model")
	mBody.Name = "Body"
	mBody.Parent = root

	local mDragonHead = Instance.new("Model")
	mDragonHead.Name = "DragonHead"
	mDragonHead.Parent = mBody

	local mArmor = Instance.new("Model")
	mArmor.Name = "Armor"
	mArmor.Parent = mBody

	local mGoldTrim = Instance.new("Model")
	mGoldTrim.Name = "GoldTrim"
	mGoldTrim.Parent = mBody

	local mCrystals = Instance.new("Model")
	mCrystals.Name = "Crystals"
	mCrystals.Parent = mBody

	local mRearWings = Instance.new("Model")
	mRearWings.Name = "RearWings"
	mRearWings.Parent = mBody

	local mWheels = Instance.new("Model")
	mWheels.Name = "Wheels"
	mWheels.Parent = root

	local mAnimations = Instance.new("Model")
	mAnimations.Name = "Animations"
	mAnimations.Parent = root

	local mDriverSeat = Instance.new("Model")
	mDriverSeat.Name = "DriverSeat"
	mDriverSeat.Parent = root

	local fAttachments = Instance.new("Folder")
	fAttachments.Name = "Attachments"
	fAttachments.Parent = root

	local fVFX = Instance.new("Folder")
	fVFX.Name = "VFX"
	fVFX.Parent = root

	local fSounds = Instance.new("Folder")
	fSounds.Name = "Sounds"
	fSounds.Parent = root

	local cfgFolder = Instance.new("Folder")
	cfgFolder.Name = "VehicleConfig"
	cfgFolder:SetAttribute("Id", "PrimordialVoidDragon")
	cfgFolder:SetAttribute("Rarity", "Primordial")
	cfgFolder:SetAttribute("WheelRadius", WHEEL_RADIUS * sc)
	cfgFolder:SetAttribute("HighSpeedThreshold", 58)
	cfgFolder:SetAttribute("MaxSteerDeg", 28)
	cfgFolder.Parent = root

	-- =========================================================================
	-- 1. CHASSIS & FULL UNDERBODY (Consistent from Bottom, Top & Every Angle!)
	-- =========================================================================
	local rootPart = makeBox(
		mChassis,
		"RootPart",
		Vector3.new(3.8 * sc, 1.4 * sc, 8.4 * sc),
		CFrame.new(0, 1.25 * sc, 0),
		C_CHASSIS,
		Enum.Material.SmoothPlastic,
		1.0
	)
	mChassis.PrimaryPart = rootPart
	root.PrimaryPart = rootPart

	-- Stepped dark void-purple undertray (clean from Bottom orthographic!)
	makeBox(mChassis, "UnderbodyMain", Vector3.new(3.45 * sc, 0.34 * sc, 8.10 * sc), CFrame.new(0, 0.62 * sc, -0.08 * sc), C_CHASSIS_DARK)
	makeBox(mChassis, "UnderbodyNose", Vector3.new(2.45 * sc, 0.30 * sc, 1.65 * sc), CFrame.new(0, 0.66 * sc, -4.45 * sc), C_CHASSIS_DARK)
	-- Underbody transverse ribs (2 crisp structural cross-ribs)
	for idx, rz in ipairs({ -2.0, 2.0 }) do
		makeBox(mChassis, "UnderRib_" .. idx, Vector3.new(3.65 * sc, 0.14 * sc, 0.44 * sc), CFrame.new(0, 0.48 * sc, rz * sc), C_CHASSIS)
	end
	-- Underbody central glowing violet energy conduit spine
	local underSpine = makeBox(
		mChassis,
		"UnderEnergySpine",
		Vector3.new(0.46 * sc, 0.12 * sc, 6.40 * sc),
		CFrame.new(0, 0.45 * sc, -0.15 * sc),
		C_VIOLET,
		Enum.Material.Neon,
		0.08
	)
	underSpine:SetAttribute("PulseCrystal", true)
	-- Front & rear gold skid plates underneath
	makeBox(mChassis, "FrontSkidGold", Vector3.new(2.50 * sc, 0.18 * sc, 0.52 * sc), CFrame.new(0, 0.52 * sc, -4.85 * sc), C_GOLD_DEEP, Enum.Material.Metal)
	makeBox(mChassis, "RearSkidGold", Vector3.new(2.90 * sc, 0.22 * sc, 0.56 * sc), CFrame.new(0, 0.56 * sc, 4.05 * sc), C_GOLD_DEEP, Enum.Material.Metal)

	-- Central purple monocoque tub & wheel-axle housing
	makeBox(mChassis, "CockpitFloor", Vector3.new(3.25 * sc, 0.32 * sc, 4.30 * sc), CFrame.new(0, 0.86 * sc, 0.10 * sc), C_CHASSIS)
	makeBox(mChassis, "FrontAxleBeam", Vector3.new(4.35 * sc, 0.44 * sc, 0.82 * sc), CFrame.new(0, 1.15 * sc, -2.55 * sc), C_CHASSIS_DARK)
	makeBox(mChassis, "RearAxleBeam", Vector3.new(4.45 * sc, 0.52 * sc, 0.94 * sc), CFrame.new(0, 1.15 * sc, 2.45 * sc), C_CHASSIS_DARK)
	-- Side cockpit inner purple bulkheads
	for _, s in ipairs({ -1, 1 }) do
		local tag = if s < 0 then "L" else "R"
		makeBox(mChassis, "CockpitWall_" .. tag, Vector3.new(0.42 * sc, 0.96 * sc, 4.10 * sc), CFrame.new(s * 1.62 * sc, 1.38 * sc, 0.20 * sc), C_CHASSIS)
		makeBox(mChassis, "RearDeckSide_" .. tag, Vector3.new(0.95 * sc, 1.05 * sc, 2.05 * sc), CFrame.new(s * 1.48 * sc, 1.48 * sc, 3.15 * sc), C_CHASSIS)
	end
	-- Rear bulkhead & glowing twin void thrusters
	makeBox(mChassis, "RearBulkhead", Vector3.new(3.40 * sc, 1.32 * sc, 1.45 * sc), CFrame.new(0, 1.48 * sc, 3.55 * sc), C_CHASSIS)
	makeBox(mChassis, "RearDiffuser", Vector3.new(3.10 * sc, 0.52 * sc, 0.56 * sc), CFrame.new(0, 0.88 * sc, 4.28 * sc), C_CHASSIS_DARK)
	for _, s in ipairs({ -1, 1 }) do
		local tag = if s < 0 then "L" else "R"
		local thrust = makeBox(
			mChassis,
			"VoidThruster_" .. tag,
			Vector3.new(0.76 * sc, 0.42 * sc, 0.24 * sc),
			CFrame.new(s * 0.92 * sc, 1.24 * sc, 4.30 * sc),
			C_MAGENTA,
			Enum.Material.Neon
		)
		thrust:SetAttribute("PulseCrystal", true)
	end

	-- =========================================================================
	-- 2. DRAGON HEAD FRONT BODY (Pearl White Scales + Gold Crest + Glowing Eyes)
	-- =========================================================================
	-- Core dark-purple dragon hood foundation & recessed jaw cavity
	makeBox(mDragonHead, "HoodBase", Vector3.new(2.75 * sc, 1.02 * sc, 2.55 * sc), CFrame.new(0, 1.28 * sc, -3.20 * sc), C_CHASSIS)
	makeBox(mDragonHead, "MouthCavity", Vector3.new(1.58 * sc, 0.54 * sc, 0.92 * sc), CFrame.new(0, 0.92 * sc, -4.82 * sc), C_CHASSIS_DARK)

	-- Stepped pearl-white dragon snout & upper muzzle
	makeBox(mDragonHead, "SnoutUpper", Vector3.new(1.88 * sc, 0.62 * sc, 1.56 * sc), CFrame.new(0, 1.36 * sc, -4.65 * sc), C_WHITE)
	makeBox(mDragonHead, "SnoutTip", Vector3.new(1.36 * sc, 0.48 * sc, 0.72 * sc), CFrame.new(0, 1.26 * sc, -5.42 * sc), C_WHITE)
	-- White stepped skull crown behind snout
	makeBox(mDragonHead, "SkullCrown", Vector3.new(2.15 * sc, 0.68 * sc, 1.65 * sc), CFrame.new(0, 1.72 * sc, -3.45 * sc), C_WHITE)
	makeBox(mDragonHead, "HoodRidge", Vector3.new(1.75 * sc, 0.46 * sc, 1.40 * sc), CFrame.new(0, 1.92 * sc, -2.30 * sc), C_WHITE_SHADE)

	-- Golden nose bridge & muzzle tip crest (matches Detail #1!)
	makeBox(mDragonHead, "GoldSnoutCap", Vector3.new(1.32 * sc, 0.34 * sc, 0.92 * sc), CFrame.new(0, 1.68 * sc, -5.12 * sc), C_GOLD, Enum.Material.Metal)
	makeBox(mDragonHead, "GoldNoseBridge", Vector3.new(0.84 * sc, 0.32 * sc, 1.55 * sc), CFrame.new(0, 1.88 * sc, -4.18 * sc), C_GOLD, Enum.Material.Metal)

	-- Dragon fangs, cheeks, glowing eyes, gold brows & swept voxel horns (symmetric L/R)
	for _, s in ipairs({ -1, 1 }) do
		local tag = if s < 0 then "L" else "R"
		-- White front fangs jutting downward
		makeBox(mDragonHead, "FangFront_" .. tag, Vector3.new(0.28 * sc, 0.46 * sc, 0.30 * sc), CFrame.new(s * 0.54 * sc, 0.88 * sc, -5.36 * sc), C_WHITE)
		makeBox(mDragonHead, "FangSide_" .. tag, Vector3.new(0.26 * sc, 0.36 * sc, 0.32 * sc), CFrame.new(s * 0.86 * sc, 0.92 * sc, -4.78 * sc), C_WHITE_SHADE)

		-- Sculpted white cheek armor plates
		makeBox(
			mDragonHead,
			"CheekPlate_" .. tag,
			Vector3.new(0.56 * sc, 0.62 * sc, 1.65 * sc),
			CFrame.new(s * 1.16 * sc, 1.28 * sc, -4.10 * sc) * CFrame.Angles(0, math.rad(s * -10), 0),
			C_WHITE
		)
		-- Fierce swept cheek spines
		makeBox(
			mDragonHead,
			"CheekSpine_" .. tag,
			Vector3.new(0.38 * sc, 0.36 * sc, 1.15 * sc),
			CFrame.new(s * 1.48 * sc, 1.52 * sc, -3.28 * sc) * CFrame.Angles(math.rad(14), math.rad(s * -20), math.rad(s * -10)),
			C_WHITE
		)

		-- Glowing Magenta Dragon Eyes + inner hot core
		local eyeCF = CFrame.new(s * 1.33 * sc, 1.62 * sc, -4.43 * sc)
			* CFrame.Angles(math.rad(14), math.rad(s * -24), 0)
		makeBox(mDragonHead, "EyeSocket_" .. tag, Vector3.new(0.20, 0.39, 0.87) * sc,
			eyeCF, C_CHASSIS_DARK)
		local eyeGlow = makeBox(
			mDragonHead,
			"DragonEye_" .. tag,
			Vector3.new(0.24 * sc, 0.28 * sc, 0.66 * sc),
			eyeCF * CFrame.new(s * 0.025 * sc, 0, 0),
			C_MAGENTA,
			Enum.Material.Neon
		)
		eyeGlow:SetAttribute("DragonEye", true)
		local eyeCore = makeBox(
			mDragonHead,
			"DragonEyeCore_" .. tag,
			Vector3.new(0.26 * sc, 0.14 * sc, 0.34 * sc),
			eyeCF * CFrame.new(s * 0.035 * sc, 0, -0.05 * sc),
			C_CORE_WHITE,
			Enum.Material.Neon
		)
		eyeCore:SetAttribute("DragonEye", true)

		-- Golden fierce brow ridge overhanging eye
		makeBox(
			mDragonHead,
			"GoldBrow_" .. tag,
			Vector3.new(0.44 * sc, 0.32 * sc, 1.42 * sc),
			CFrame.new(s * 0.96 * sc, 1.88 * sc, -4.16 * sc) * CFrame.Angles(math.rad(12), math.rad(s * -12), math.rad(s * -16)),
			C_GOLD,
			Enum.Material.Metal
		)

		-- Swept 2-tier Dragon Horns (gold root -> long pearl-white swept voxel horn!)
		makeBox(
			mDragonHead,
			"HornBase_" .. tag,
			Vector3.new(0.40 * sc, 0.42 * sc, 0.88 * sc),
			CFrame.new(s * 0.92 * sc, 2.24 * sc, -3.55 * sc) * CFrame.Angles(math.rad(32), math.rad(s * -14), math.rad(s * -18)),
			C_GOLD,
			Enum.Material.Metal
		)
		makeBox(
			mDragonHead,
			"HornTip_" .. tag,
			Vector3.new(0.32 * sc, 0.34 * sc, 1.48 * sc),
			CFrame.new(s * 1.24 * sc, 2.74 * sc, -2.65 * sc) * CFrame.Angles(math.rad(36), math.rad(s * -20), math.rad(s * -16)),
			C_WHITE
		)
	end

	-- Dragon mouth attachment for cosmic breath particles
	local mouthAtt = makeAtt(rootPart, "DragonMouthAttachment", Vector3.new(0, -0.35 * sc, -5.25 * sc))
	mouthAtt:SetAttribute("RefTag", "DragonMouth")

	-- =========================================================================
	-- 3. WHITE ARMOR FENDERS, FRONT SPLITTER & SIDE SKIRTS
	-- =========================================================================
	for _, s in ipairs({ -1, 1 }) do
		local tag = if s < 0 then "L" else "R"
		-- Wide low-profile white front splitter winglet flanking front wheels (matches Front & Isometric!)
		makeBox(
			mArmor,
			"FrontSplitter_" .. tag,
			Vector3.new(1.56 * sc, 0.42 * sc, 1.38 * sc),
			CFrame.new(s * 2.18 * sc, 0.72 * sc, -4.32 * sc) * CFrame.Angles(0, math.rad(s * -14), 0),
			C_WHITE
		)
		makeBox(
			mArmor,
			"FrontSplitterStep_" .. tag,
			Vector3.new(1.10 * sc, 0.32 * sc, 0.96 * sc),
			CFrame.new(s * 2.02 * sc, 1.04 * sc, -3.98 * sc) * CFrame.Angles(0, math.rad(s * -12), 0),
			C_WHITE_SHADE
		)
		-- Glowing violet front intake slit beneath splitter
		local intake = makeBox(
			mCrystals,
			"FrontIntakeGlow_" .. tag,
			Vector3.new(1.18 * sc, 0.24 * sc, 0.42 * sc),
			CFrame.new(s * 1.98 * sc, 0.92 * sc, -4.48 * sc) * CFrame.Angles(0, math.rad(s * -14), 0),
			C_VIOLET,
			Enum.Material.Neon
		)
		intake:SetAttribute("PulseCrystal", true)

		-- Stepped pearl-white side skirt rocker panel between front & rear wheels
		makeBox(mArmor, "SideSkirtLower_" .. tag, Vector3.new(0.68 * sc, 0.56 * sc, 3.05 * sc), CFrame.new(s * 2.28 * sc, 0.84 * sc, -0.05 * sc), C_WHITE)
		makeBox(mArmor, "SideSkirtUpper_" .. tag, Vector3.new(0.46 * sc, 0.42 * sc, 2.55 * sc), CFrame.new(s * 2.04 * sc, 1.26 * sc, 0.05 * sc), C_WHITE_SHADE)
		-- Glowing violet energy strip recessed into side flank (matches Left/Right views!)
		local flankGlow = makeBox(
			mCrystals,
			"FlankEnergyBar_" .. tag,
			Vector3.new(0.18 * sc, 0.24 * sc, 2.30 * sc),
			CFrame.new(s * 2.18 * sc, 1.38 * sc, 0.05 * sc),
			C_MAGENTA,
			Enum.Material.Neon
		)
		flankGlow:SetAttribute("PulseCrystal", true)

		-- Rear wheel arch white shoulder fairing
		makeBox(mArmor, "RearArchWhite_" .. tag, Vector3.new(0.76 * sc, 0.58 * sc, 1.92 * sc), CFrame.new(s * 2.18 * sc, 1.72 * sc, 3.22 * sc), C_WHITE)
	end

	-- =========================================================================
	-- 4. ROYAL GOLD TRIM (Cockpit Rails, Fender Caps, Rear Halo Cradle)
	-- =========================================================================
	for _, s in ipairs({ -1, 1 }) do
		local tag = if s < 0 then "L" else "R"
		-- Bold continuous gold side rail along upper cockpit (iconic silhouette in Top & Isometric views!)
		makeBox(mGoldTrim, "CockpitGoldRail_" .. tag, Vector3.new(0.46 * sc, 0.36 * sc, 5.15 * sc), CFrame.new(s * 1.80 * sc, 1.96 * sc, 0.12 * sc), C_GOLD, Enum.Material.Metal)
		-- Gold diagonal fender brow connecting dragon head to cockpit rail
		makeBox(
			mGoldTrim,
			"FrontFenderGold_" .. tag,
			Vector3.new(0.48 * sc, 0.38 * sc, 1.95 * sc),
			CFrame.new(s * 1.76 * sc, 1.74 * sc, -2.95 * sc) * CFrame.Angles(math.rad(-14), math.rad(s * -8), 0),
			C_GOLD,
			Enum.Material.Metal
		)
		-- Gold side skirt bottom accent lip
		makeBox(mGoldTrim, "SkirtGoldLip_" .. tag, Vector3.new(0.24 * sc, 0.20 * sc, 2.95 * sc), CFrame.new(s * 2.58 * sc, 0.68 * sc, -0.05 * sc), C_GOLD_DEEP, Enum.Material.Metal)
		-- Rear halo mounting pillar
		makeBox(
			mGoldTrim,
			"HaloPillar_" .. tag,
			Vector3.new(0.46 * sc, 1.48 * sc, 0.64 * sc),
			CFrame.new(s * 1.62 * sc, 2.48 * sc, 3.18 * sc) * CFrame.Angles(0, 0, math.rad(s * 16)),
			C_GOLD_DEEP,
			Enum.Material.Metal
		)
	end
	-- Rear gold bumper arch & lower halo saddle
	makeBox(mGoldTrim, "RearGoldBumper", Vector3.new(3.50 * sc, 0.34 * sc, 0.44 * sc), CFrame.new(0, 1.68 * sc, 4.22 * sc), C_GOLD, Enum.Material.Metal)
	makeBox(mGoldTrim, "HaloLowerCradle", Vector3.new(2.25 * sc, 0.38 * sc, 0.62 * sc), CFrame.new(0, 2.02 * sc, 3.18 * sc), C_GOLD, Enum.Material.Metal)

	-- =========================================================================
	-- 5. DRIVER SEAT & COCKPIT CONSOLE
	-- =========================================================================
	makeBox(mDriverSeat, "SeatCushion", Vector3.new(2.15 * sc, 0.42 * sc, 2.10 * sc), CFrame.new(0, 1.12 * sc, 0.48 * sc), C_CHASSIS)
	makeBox(mDriverSeat, "SeatBackrest", Vector3.new(1.96 * sc, 1.56 * sc, 0.44 * sc), CFrame.new(0, 1.92 * sc, 1.54 * sc) * CFrame.Angles(math.rad(-12), 0, 0), C_CHASSIS)
	makeBox(mDriverSeat, "SeatHeadrestGold", Vector3.new(1.52 * sc, 0.36 * sc, 0.48 * sc), CFrame.new(0, 2.74 * sc, 1.72 * sc), C_GOLD, Enum.Material.Metal)
	for _, s in ipairs({ -1, 1 }) do
		makeBox(mDriverSeat, if s < 0 then "BolsterL" else "BolsterR", Vector3.new(0.32 * sc, 1.12 * sc, 0.68 * sc), CFrame.new(s * 1.12 * sc, 1.68 * sc, 1.32 * sc), C_GOLD_DEEP, Enum.Material.Metal)
	end
	-- Sleek cockpit steering dash & cosmic core screen
	makeBox(mDriverSeat, "DashConsole", Vector3.new(2.35 * sc, 0.56 * sc, 0.72 * sc), CFrame.new(0, 1.62 * sc, -1.28 * sc), C_CHASSIS_DARK)
	makeBox(mDriverSeat, "DashGoldTrim", Vector3.new(2.42 * sc, 0.16 * sc, 0.76 * sc), CFrame.new(0, 1.92 * sc, -1.28 * sc), C_GOLD, Enum.Material.Metal)
	local dashGlow = makeBox(mDriverSeat, "DashHoloStrip", Vector3.new(1.38 * sc, 0.22 * sc, 0.12 * sc), CFrame.new(0, 1.70 * sc, -0.90 * sc), C_MAGENTA, Enum.Material.Neon)
	dashGlow:SetAttribute("PulseCrystal", true)
	makeAtt(rootPart, "SeatAnchor", Vector3.new(0, 0.18 * sc, 0.48 * sc))

	-- =========================================================================
	-- 6. BODY ENERGY CRYSTALS (Forehead + Hood + Halo Apex Crown Cradle)
	-- =========================================================================
	buildCrystalCluster(mCrystals, "ForeheadCrystal", CFrame.new(0, 2.12 * sc, -4.08 * sc) * CFrame.Angles(math.rad(-18), 0, 0), sc, 0.72)
	buildCrystalCluster(mCrystals, "HoodCrystal", CFrame.new(0, 2.38 * sc, -2.35 * sc) * CFrame.Angles(math.rad(-22), 0, 0), sc, 0.92)

	-- =========================================================================
	-- 7. REAR WINGS (Articulated Left & Right Sub-Models)
	-- =========================================================================
	buildRearWing(mRearWings, "LeftWing", -1, sc)
	buildRearWing(mRearWings, "RightWing", 1, sc)

	-- =========================================================================
	-- 8. FOUR SEPARATE ARTICULATED VOXEL WHEEL ASSEMBLIES
	-- =========================================================================
	buildWheelAssembly(mWheels, "FrontLeft", Vector3.new(-2.54, WHEEL_RADIUS, -2.55), -1, true, sc)
	buildWheelAssembly(mWheels, "FrontRight", Vector3.new(2.54, WHEEL_RADIUS, -2.55), 1, true, sc)
	buildWheelAssembly(mWheels, "RearLeft", Vector3.new(-2.58, WHEEL_RADIUS, 2.45), -1, false, sc)
	buildWheelAssembly(mWheels, "RearRight", Vector3.new(2.58, WHEEL_RADIUS, 2.45), 1, false, sc)

	-- =========================================================================
	-- 9. ANIMATED PRIMORDIAL HALO, GALAXY VORTEX & FLOATING CRYSTALS
	-- =========================================================================
	local haloCenter = Vector3.new(0, 3.68, 3.18) * sc
	local haloPivotCF = CFrame.new(haloCenter)

	-- Rotating octagonal halo with four inset runes.
	local mHalo = Instance.new("Model")
	mHalo.Name = "Halo"
	mHalo.Parent = mAnimations

	local haloPivot = makeBox(mHalo, "HaloPivot", Vector3.new(0.32 * sc, 0.32 * sc, 0.32 * sc), haloPivotCF, C_GOLD, Enum.Material.Metal, 1)
	mHalo.PrimaryPart = haloPivot

	local haloRadius = 1.90 * sc
	for i = 0, 7 do
		local ang = math.rad(i * 45)
		local segCF = haloPivotCF * CFrame.Angles(0, 0, ang) * CFrame.new(0, haloRadius, 0)
		local isNotch = (i % 2 == 0)
		makeBox(
			mHalo,
			"HaloSeg_" .. i,
			Vector3.new(1.38 * sc, (if isNotch then 0.56 else 0.42) * sc, 0.46 * sc),
			segCF,
			if isNotch then C_GOLD else C_GOLD_DEEP,
			Enum.Material.Metal
		)
		-- Cardinal glowing violet rune studs embedded inside the golden halo
		if isNotch then
			local rune = makeBox(
				mHalo,
				"HaloRune_" .. i,
				Vector3.new(0.36 * sc, 0.24 * sc, 0.52 * sc),
				haloPivotCF * CFrame.Angles(0, 0, ang) * CFrame.new(0, haloRadius - 0.14 * sc, 0),
				C_MAGENTA,
				Enum.Material.Neon
			)
			rune:SetAttribute("PulseCrystal", true)
		end
	end
	makeAtt(haloPivot, "HaloArcL", Vector3.new(-1.85 * sc, -0.35 * sc, 0))
	makeAtt(haloPivot, "HaloArcR", Vector3.new(1.85 * sc, -0.35 * sc, 0))

	-- 9B. Counter-Rotating Purple Galaxy Vortex inside the Golden Halo
	local mVortex = Instance.new("Model")
	mVortex.Name = "Vortex"
	mVortex.Parent = mAnimations

	local vortexPivot = makeBox(mVortex, "VortexPivot", Vector3.new(0.32 * sc, 0.32 * sc, 0.32 * sc), haloPivotCF, C_MAGENTA, Enum.Material.Neon, 1)
	mVortex.PrimaryPart = vortexPivot

	-- Glowing translucent galaxy core disk (readable in both ViewportFrame & World!)
	makeCyl(
		mVortex,
		"GalaxyDisc",
		Vector3.new(0.14 * sc, 2.72 * sc, 2.72 * sc),
		haloPivotCF * CFrame.Angles(0, math.rad(90), 0),
		C_CHASSIS,
		Enum.Material.Glass,
		0.36
	)

	makeBox(
		mVortex,
		"GalaxyCore",
		Vector3.new(0.56 * sc, 0.56 * sc, 0.28 * sc),
		haloPivotCF * CFrame.Angles(0, 0, math.rad(45)),
		C_CORE_WHITE,
		Enum.Material.Neon,
		0.05
	)
	-- Tapering pinwheel on both faces. Each chord follows the spiral's tangent.
	for arm = 0, 2 do
		local previous = Vector3.zero
		for step = 1, 6 do
			local t = step / 6
			local angle = arm * math.pi * 2 / 3 + t * 2.65
			local point = Vector3.new(math.cos(angle), math.sin(angle), 0) * (1.27 * sc * t)
			local delta = point - previous
			local cf = haloPivotCF * CFrame.new((point + previous) / 2)
				* CFrame.Angles(0, 0, math.atan2(delta.Y, delta.X))
			makeBox(mVortex, string.format("Spiral_%d_%d", arm, step),
				Vector3.new(delta.Magnitude + 0.04 * sc, (0.20 - 0.11 * t) * sc, 0.21 * sc),
				cf, C_CORE_WHITE:Lerp(C_VIOLET, t), Enum.Material.Neon)
			previous = point
		end
	end

	-- 9C. Floating Cosmic Crystals (Apex Crown Gem + Flanking Orbit Shards)
	local mFloating = Instance.new("Model")
	mFloating.Name = "FloatingCrystals"
	mFloating.Parent = mAnimations

	local floatConfigs = {
		{ name = "FloatCrystal_Crown", pos = Vector3.new(0, 6.02, 3.18), size = 1.18 },
		{ name = "FloatCrystal_HaloL", pos = Vector3.new(-2.45, 4.45, 3.18), size = 0.62 },
		{ name = "FloatCrystal_HaloR", pos = Vector3.new(2.45, 4.45, 3.18), size = 0.62 },
		{ name = "FloatCrystal_RearCenter", pos = Vector3.new(0, 2.38, 4.48), size = 0.52 },
	}
	for idx, fc in ipairs(floatConfigs) do
		local fSub = Instance.new("Model")
		fSub.Name = fc.name
		fSub:SetAttribute("FloatIndex", idx)
		fSub.Parent = mFloating
		local fCF = CFrame.new(fc.pos * sc)
		local fPiv = makeBox(fSub, "FloatPivot", Vector3.new(0.24 * sc, 0.24 * sc, 0.24 * sc), fCF, C_MAGENTA, Enum.Material.Neon, 1)
		fSub.PrimaryPart = fPiv
		-- Iconic golden V-cradle beneath apex crown crystal (matches Detail #2!)
		if idx == 1 then
			makeBox(fSub, "CrownCradleL", Vector3.new(0.24 * sc, 0.72 * sc, 0.42 * sc), fCF * CFrame.new(-0.46 * sc, -0.32 * sc, 0) * CFrame.Angles(0, 0, math.rad(34)), C_GOLD, Enum.Material.Metal)
			makeBox(fSub, "CrownCradleR", Vector3.new(0.24 * sc, 0.72 * sc, 0.42 * sc), fCF * CFrame.new(0.46 * sc, -0.32 * sc, 0) * CFrame.Angles(0, 0, math.rad(-34)), C_GOLD, Enum.Material.Metal)
		end
		buildCrystalCluster(fSub, fc.name, fCF, sc, fc.size, "FloatCrystal", idx == 1)
	end

	-- =========================================================================
	-- 10. MODULAR VFX & SOUND RIG (Skipped on small UI ViewportFrame Thumbnails!)
	-- =========================================================================
	if not forViewport then
		-- 10A. IdleAura: Rotating Purple Magic Circle underneath the vehicle
		local groundAtt = makeAtt(rootPart, "IdleAuraAttachment", Vector3.new(0, -1.16 * sc, 0))
		groundAtt:SetAttribute("VFXGroup", "IdleAura")

		local sigilOuter = Instance.new("ParticleEmitter")
		sigilOuter.Name = "IdleMagicCircleOuter"
		sigilOuter.Texture = TEX_SIGIL_OUTER
		sigilOuter.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
		sigilOuter.EmissionDirection = Enum.NormalId.Top
		sigilOuter.LockedToPart = true
		sigilOuter.Speed = NumberRange.new(0.01, 0.01)
		sigilOuter.SpreadAngle = Vector2.zero
		sigilOuter.Rate = 1.25
		sigilOuter.Lifetime = NumberRange.new(2.2, 2.2)
		sigilOuter.RotSpeed = NumberRange.new(22, 22)
		sigilOuter.LightEmission = 0.85
		sigilOuter.LightInfluence = 0.08
		sigilOuter.ZOffset = -0.05
		sigilOuter.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, C_VIOLET),
			ColorSequenceKeypoint.new(0.5, C_MAGENTA),
			ColorSequenceKeypoint.new(1, C_VIOLET),
		})
		sigilOuter.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 6.2 * sc),
			NumberSequenceKeypoint.new(0.5, 6.8 * sc),
			NumberSequenceKeypoint.new(1, 6.4 * sc),
		})
		sigilOuter.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.2, 0.24),
			NumberSequenceKeypoint.new(0.8, 0.24),
			NumberSequenceKeypoint.new(1, 1),
		})
		sigilOuter.Parent = groundAtt

		local sigilInner = Instance.new("ParticleEmitter")
		sigilInner.Name = "IdleMagicCircleInner"
		sigilInner.Texture = TEX_SIGIL_INNER
		sigilInner.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
		sigilInner.EmissionDirection = Enum.NormalId.Top
		sigilInner.LockedToPart = true
		sigilInner.Speed = NumberRange.new(0.01, 0.01)
		sigilInner.SpreadAngle = Vector2.zero
		sigilInner.Rate = 1.25
		sigilInner.Lifetime = NumberRange.new(2.2, 2.2)
		sigilInner.RotSpeed = NumberRange.new(-36, -36)
		sigilInner.LightEmission = 0.90
		sigilInner.LightInfluence = 0.05
		sigilInner.ZOffset = 0.02
		sigilInner.Color = ColorSequence.new(C_MAGENTA, C_VIOLET)
		sigilInner.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 4.1 * sc),
			NumberSequenceKeypoint.new(0.5, 4.5 * sc),
			NumberSequenceKeypoint.new(1, 4.2 * sc),
		})
		sigilInner.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.2, 0.30),
			NumberSequenceKeypoint.new(0.8, 0.30),
			NumberSequenceKeypoint.new(1, 1),
		})
		sigilInner.Parent = groundAtt

		local idleMotes = Instance.new("ParticleEmitter")
		idleMotes.Name = "IdleCosmicMotes"
		idleMotes.Texture = TEX_SPARK_STAR
		idleMotes.EmissionDirection = Enum.NormalId.Top
		idleMotes.Shape = Enum.ParticleEmitterShape.Cylinder
		idleMotes.ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward
		idleMotes.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
		idleMotes.Rate = if lowVFX then 4 else 12
		idleMotes.Lifetime = NumberRange.new(0.9, 1.6)
		idleMotes.Speed = NumberRange.new(1.4, 3.2)
		idleMotes.SpreadAngle = Vector2.new(28, 28)
		idleMotes.Drag = 1.2
		idleMotes.LightEmission = 0.92
		idleMotes.LightInfluence = 0
		idleMotes.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, C_CORE_WHITE),
			ColorSequenceKeypoint.new(0.4, C_MAGENTA),
			ColorSequenceKeypoint.new(1, C_VIOLET),
		})
		idleMotes.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.16 * sc),
			NumberSequenceKeypoint.new(0.5, 0.32 * sc),
			NumberSequenceKeypoint.new(1, 0),
		})
		idleMotes.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.18, 0.12),
			NumberSequenceKeypoint.new(0.8, 0.55),
			NumberSequenceKeypoint.new(1, 1),
		})
		idleMotes.Parent = groundAtt

		-- 10B. Halo Vortex Galaxy Swirl & Orbiting Cosmic Particles
		local vortexSwirl = Instance.new("ParticleEmitter")
		vortexSwirl.Name = "GalaxyVortexSwirl"
		vortexSwirl.Texture = TEX_SIGIL_INNER
		vortexSwirl.LockedToPart = true
		vortexSwirl.Rate = 2.0
		vortexSwirl.Lifetime = NumberRange.new(1.2, 1.2)
		vortexSwirl.Speed = NumberRange.new(0.01, 0.01)
		vortexSwirl.RotSpeed = NumberRange.new(-120, -120)
		vortexSwirl.LightEmission = 0.95
		vortexSwirl.LightInfluence = 0
		vortexSwirl.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, C_CORE_WHITE),
			ColorSequenceKeypoint.new(0.45, C_MAGENTA),
			ColorSequenceKeypoint.new(1, C_VIOLET),
		})
		vortexSwirl.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 2.2 * sc),
			NumberSequenceKeypoint.new(0.5, 2.6 * sc),
			NumberSequenceKeypoint.new(1, 2.2 * sc),
		})
		vortexSwirl.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.25, 0.20),
			NumberSequenceKeypoint.new(0.75, 0.20),
			NumberSequenceKeypoint.new(1, 1),
		})
		vortexSwirl.Parent = vortexPivot

		local haloOrbit = Instance.new("ParticleEmitter")
		haloOrbit.Name = "HaloOrbitParticles"
		haloOrbit.Texture = TEX_SPARK_STAR
		haloOrbit.LockedToPart = true
		haloOrbit.Rate = if lowVFX then 3 else 10
		haloOrbit.Lifetime = NumberRange.new(0.8, 1.4)
		haloOrbit.Speed = NumberRange.new(0.8, 2.2)
		haloOrbit.SpreadAngle = Vector2.new(180, 180)
		haloOrbit.Drag = 2.5
		haloOrbit.LightEmission = 0.95
		haloOrbit.LightInfluence = 0
		haloOrbit.Color = ColorSequence.new(C_GOLD, C_MAGENTA)
		haloOrbit.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.14 * sc),
			NumberSequenceKeypoint.new(0.5, 0.28 * sc),
			NumberSequenceKeypoint.new(1, 0),
		})
		haloOrbit.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.2, 0.1),
			NumberSequenceKeypoint.new(1, 1),
		})
		haloOrbit.Parent = haloPivot

		-- 10C. Dragon Mouth Cosmic Energy Wisps
		local mouthVfx = Instance.new("ParticleEmitter")
		mouthVfx.Name = "DragonMouthEnergy"
		mouthVfx.Texture = TEX_CORE_GLOW
		mouthVfx.EmissionDirection = Enum.NormalId.Front
		mouthVfx.Rate = if lowVFX then 2 else 7
		mouthVfx.Lifetime = NumberRange.new(0.35, 0.65)
		mouthVfx.Speed = NumberRange.new(1.5, 3.6)
		mouthVfx.SpreadAngle = Vector2.new(26, 20)
		mouthVfx.Drag = 3.0
		mouthVfx.LightEmission = 0.92
		mouthVfx.LightInfluence = 0
		mouthVfx.Color = ColorSequence.new(C_MAGENTA, C_VIOLET)
		mouthVfx.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.22 * sc),
			NumberSequenceKeypoint.new(0.5, 0.42 * sc),
			NumberSequenceKeypoint.new(1, 0),
		})
		mouthVfx.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.2, 0.28),
			NumberSequenceKeypoint.new(1, 1),
		})
		mouthVfx.Parent = mouthAtt

		-- 10D. SpeedTrails: Rear Wheel Purple Trails + Wingtip High-Speed White-Violet Trails
		local function makeRearTrail(
			tName: string,
			a0: Attachment,
			a1: Attachment,
			c0: Color3,
			c1: Color3,
			c2: Color3,
			lifetime: number
		): Trail
			local tr = Instance.new("Trail")
			tr.Name = tName
			tr.Attachment0 = a0
			tr.Attachment1 = a1
			tr.Texture = TEX_ENERGY_TRAIL
			tr.TextureMode = Enum.TextureMode.Stretch
			tr.FaceCamera = true
			tr.Lifetime = lifetime
			tr.MinLength = 0.06
			tr.LightInfluence = 0
			tr.LightEmission = 0.95
			tr.Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, c0),
				ColorSequenceKeypoint.new(0.45, c1),
				ColorSequenceKeypoint.new(1, c2),
			})
			tr.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.14),
				NumberSequenceKeypoint.new(0.55, 0.48),
				NumberSequenceKeypoint.new(1, 1),
			})
			tr.WidthScale = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1.0),
				NumberSequenceKeypoint.new(0.5, 0.65),
				NumberSequenceKeypoint.new(1, 0.0),
			})
			tr.Enabled = false
			tr.Parent = fVFX
			return tr
		end

		-- Rear Wheel Trails attached cleanly to Chassis RootPart behind RearLeft & RearRight (no wheel-spin twisting!)
		local rwLA0 = makeAtt(rootPart, "RearWheelTrailL0", Vector3.new(-2.55 * sc, -0.78 * sc, 3.05 * sc))
		local rwLA1 = makeAtt(rootPart, "RearWheelTrailL1", Vector3.new(-2.55 * sc, -0.08 * sc, 3.05 * sc))
		local rwRA0 = makeAtt(rootPart, "RearWheelTrailR0", Vector3.new(2.55 * sc, -0.78 * sc, 3.05 * sc))
		local rwRA1 = makeAtt(rootPart, "RearWheelTrailR1", Vector3.new(2.55 * sc, -0.08 * sc, 3.05 * sc))
		makeRearTrail("WheelTrailL", rwLA0, rwLA1, C_CORE_WHITE, C_MAGENTA, C_VIOLET, 0.52)
		makeRearTrail("WheelTrailR", rwRA0, rwRA1, C_CORE_WHITE, C_MAGENTA, C_VIOLET, 0.52)

		-- Wingtip High-Speed Ribbons attached to articulated RearWings
		local leftWing = mRearWings:FindFirstChild("LeftWing")
		local rightWing = mRearWings:FindFirstChild("RightWing")
		local lwTip = if leftWing then leftWing:FindFirstChild("WingEnergyEdge") else nil
		local rwTip = if rightWing then rightWing:FindFirstChild("WingEnergyEdge") else nil
		if lwTip and rwTip then
			local l0 = lwTip:FindFirstChild("WingTipTrailA0")
			local l1 = lwTip:FindFirstChild("WingTipTrailA1")
			local r0 = rwTip:FindFirstChild("WingTipTrailA0")
			local r1 = rwTip:FindFirstChild("WingTipTrailA1")
			if l0 and l1 and l0:IsA("Attachment") and l1:IsA("Attachment") then
				makeRearTrail("WingTrailL", l0, l1, C_CORE_WHITE, C_MAGENTA, C_VIOLET, 0.62)
			end
			if r0 and r1 and r0:IsA("Attachment") and r1:IsA("Attachment") then
				makeRearTrail("WingTrailR", r0, r1, C_CORE_WHITE, C_MAGENTA, C_VIOLET, 0.62)
			end

			-- High-speed cosmic lightning arcs bridging Halo <-> Rear Wing Tips
			local hArcL = haloPivot:FindFirstChild("HaloArcL")
			local hArcR = haloPivot:FindFirstChild("HaloArcR")
			local wArcL = lwTip:FindFirstChild("WingArcAttachment")
			local wArcR = rwTip:FindFirstChild("WingArcAttachment")
			local function makeArcBeam(bName: string, a0: Attachment, a1: Attachment)
				local bm = Instance.new("Beam")
				bm.Name = bName
				bm.Attachment0 = a0
				bm.Attachment1 = a1
				bm.Texture = TEX_LIGHTNING_BEAM
				bm.TextureMode = Enum.TextureMode.Stretch
				bm.TextureSpeed = 4.2
				bm.Width0 = 0.55 * sc
				bm.Width1 = 0.38 * sc
				bm.CurveSize0 = 0.45 * sc
				bm.CurveSize1 = -0.35 * sc
				bm.FaceCamera = true
				bm.LightEmission = 1
				bm.LightInfluence = 0
				bm.Color = ColorSequence.new({
					ColorSequenceKeypoint.new(0, C_CORE_WHITE),
					ColorSequenceKeypoint.new(0.5, C_MAGENTA),
					ColorSequenceKeypoint.new(1, C_VIOLET),
				})
				bm.Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 0.15),
					NumberSequenceKeypoint.new(0.5, 0.08),
					NumberSequenceKeypoint.new(1, 0.35),
				})
				bm.Enabled = false
				bm.Parent = fVFX
			end
			if hArcL and wArcL and hArcL:IsA("Attachment") and wArcL:IsA("Attachment") then
				makeArcBeam("RearArcL", hArcL, wArcL)
			end
			if hArcR and wArcR and hArcR:IsA("Attachment") and wArcR:IsA("Attachment") then
				makeArcBeam("RearArcR", hArcR, wArcR)
			end
		end

		-- Rear Driving Ground Sparks & High-Speed Cosmic Energy Streaks
		local rearAtt = makeAtt(rootPart, "RearExhaustAttachment", Vector3.new(0, -0.32 * sc, 4.35 * sc))
		local driveSparks = Instance.new("ParticleEmitter")
		driveSparks.Name = "DriveGroundParticles"
		driveSparks.Texture = TEX_SPARK_STAR
		driveSparks.EmissionDirection = Enum.NormalId.Back
		driveSparks.Rate = 18
		driveSparks.Lifetime = NumberRange.new(0.32, 0.58)
		driveSparks.Speed = NumberRange.new(5, 11)
		driveSparks.SpreadAngle = Vector2.new(32, 18)
		driveSparks.Drag = 2.0
		driveSparks.LightEmission = 0.92
		driveSparks.LightInfluence = 0
		driveSparks.Color = ColorSequence.new(C_MAGENTA, C_VIOLET)
		driveSparks.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.24 * sc),
			NumberSequenceKeypoint.new(1, 0),
		})
		driveSparks.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.1),
			NumberSequenceKeypoint.new(1, 1),
		})
		driveSparks.Enabled = false
		driveSparks.Parent = rearAtt

		local speedStreaks = Instance.new("ParticleEmitter")
		speedStreaks.Name = "HighSpeedStreaks"
		speedStreaks.Texture = TEX_CORE_GLOW
		speedStreaks.Orientation = Enum.ParticleOrientation.VelocityParallel
		speedStreaks.Squash = NumberSequence.new(1.15)
		speedStreaks.EmissionDirection = Enum.NormalId.Back
		speedStreaks.Rate = 24
		speedStreaks.Lifetime = NumberRange.new(0.22, 0.42)
		speedStreaks.Speed = NumberRange.new(14, 26)
		speedStreaks.SpreadAngle = Vector2.new(22, 14)
		speedStreaks.LightEmission = 1
		speedStreaks.LightInfluence = 0
		speedStreaks.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, C_CORE_WHITE),
			ColorSequenceKeypoint.new(0.45, C_MAGENTA),
			ColorSequenceKeypoint.new(1, C_VIOLET),
		})
		speedStreaks.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.34 * sc),
			NumberSequenceKeypoint.new(1, 0),
		})
		speedStreaks.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.08),
			NumberSequenceKeypoint.new(1, 1),
		})
		speedStreaks.Enabled = false
		speedStreaks.Parent = rearAtt

		-- Flowing Chassis Energy Emitter
		local flowAtt = makeAtt(rootPart, "ChassisFlowAttachment", Vector3.new(0, 0.20 * sc, -1.8 * sc))
		local chassisFlow = Instance.new("ParticleEmitter")
		chassisFlow.Name = "ChassisFlowEnergy"
		chassisFlow.Texture = TEX_SPARK_STAR
		chassisFlow.EmissionDirection = Enum.NormalId.Back
		chassisFlow.Rate = 12
		chassisFlow.Lifetime = NumberRange.new(0.35, 0.55)
		chassisFlow.Speed = NumberRange.new(8, 14)
		chassisFlow.SpreadAngle = Vector2.new(18, 12)
		chassisFlow.LightEmission = 0.90
		chassisFlow.LightInfluence = 0
		chassisFlow.Color = ColorSequence.new(C_VIOLET, C_MAGENTA)
		chassisFlow.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.18 * sc),
			NumberSequenceKeypoint.new(1, 0),
		})
		chassisFlow.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.25),
			NumberSequenceKeypoint.new(1, 1),
		})
		chassisFlow.Enabled = false
		chassisFlow.Parent = flowAtt

		-- 10E. Boost Burst Emitter
		local boostBurst = Instance.new("ParticleEmitter")
		boostBurst.Name = "BoostEnergyBurst"
		boostBurst.Texture = TEX_CORE_GLOW
		boostBurst.EmissionDirection = Enum.NormalId.Back
		boostBurst.Rate = 0
		boostBurst.Lifetime = NumberRange.new(0.32, 0.62)
		boostBurst.Speed = NumberRange.new(16, 34)
		boostBurst.SpreadAngle = Vector2.new(55, 45)
		boostBurst.Drag = 2.8
		boostBurst.LightEmission = 1
		boostBurst.LightInfluence = 0
		boostBurst.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, C_CORE_WHITE),
			ColorSequenceKeypoint.new(0.35, C_MAGENTA),
			ColorSequenceKeypoint.new(1, C_VIOLET),
		})
		boostBurst.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.85 * sc),
			NumberSequenceKeypoint.new(0.5, 0.55 * sc),
			NumberSequenceKeypoint.new(1, 0),
		})
		boostBurst.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.05),
			NumberSequenceKeypoint.new(1, 1),
		})
		boostBurst.Parent = rearAtt

		-- 10E2. Twin NOS Afterburner Flame Jets + Turbulent Exhaust Smoke (active strictly during NOS Boost!)
		for _, s in ipairs({ -1, 1 }) do
			local tag = if s < 0 then "L" else "R"
			local nosAtt = makeAtt(rootPart, "NOSExhaust_" .. tag, Vector3.new(s * 0.92 * sc, -0.01 * sc, 4.38 * sc))

			local flame = Instance.new("ParticleEmitter")
			flame.Name = "NOSBoostFlame"
			flame.Texture = TEX_NOS_FLAME_FLIP
			flame.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4
			flame.FlipbookMode = Enum.ParticleFlipbookMode.OneShot
			flame.FlipbookFramerate = NumberRange.new(1, 1)
			flame.EmissionDirection = Enum.NormalId.Back
			flame.Orientation = Enum.ParticleOrientation.VelocityParallel
			flame.Rotation = NumberRange.new(-90, -90)
			flame.LockedToPart = true
			flame.Rate = if lowVFX then 18 else 40
			flame.Lifetime = NumberRange.new(0.52, 0.66)
			flame.Speed = NumberRange.new(8 * sc, 11 * sc)
			flame.SpreadAngle = Vector2.new(10, 10)
			flame.LightEmission = 0.90
			flame.LightInfluence = 0
			flame.Brightness = 1.2
			flame.ZOffset = 1.0
			flame.Color = ColorSequence.new(Color3.new(1, 1, 1))
			flame.Size = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0),
				NumberSequenceKeypoint.new(1, 2.45 * sc),
			})
			flame.Squash = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0),
				NumberSequenceKeypoint.new(1, 3.0),
			})
			flame.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0),
				NumberSequenceKeypoint.new(0.80, 0),
				NumberSequenceKeypoint.new(1, 1),
			})
			flame.Enabled = false
			flame.Parent = nosAtt

			local smoke = Instance.new("ParticleEmitter")
			smoke.Name = "NOSBoostSmoke"
			smoke.Texture = TEX_NOS_SMOKE
			smoke.EmissionDirection = Enum.NormalId.Back
			smoke.Orientation = Enum.ParticleOrientation.FacingCamera
			smoke.Rotation = NumberRange.new(-360, 360)
			smoke.LockedToPart = false
			smoke.Rate = if lowVFX then 10 else 30
			smoke.Lifetime = NumberRange.new(0.55, 0.80)
			smoke.Speed = NumberRange.new(15 * sc, 20 * sc)
			smoke.SpreadAngle = Vector2.new(12, 12)
			smoke.Drag = 1.4
			smoke.LightEmission = 0
			smoke.LightInfluence = 0
			smoke.ZOffset = 0
			smoke.Color = ColorSequence.new(Color3.fromRGB(122, 122, 122))
			smoke.Size = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1.25 * sc),
				NumberSequenceKeypoint.new(1, 1.95 * sc),
			})
			smoke.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.10, 0.12),
				NumberSequenceKeypoint.new(0.50, 0.18),
				NumberSequenceKeypoint.new(1, 1),
			})
			smoke.Enabled = false
			smoke.Parent = nosAtt
		end

		-- 10F. Lighting (Minimal: 2 non-shadow PointLights modulated dynamically & disabled in Low VFX)
		local haloLight = Instance.new("PointLight")
		haloLight.Name = "HaloCosmicLight"
		haloLight.Color = C_MAGENTA
		haloLight.Range = 14 * sc
		haloLight.Brightness = if lowVFX then 0 else 1.25
		haloLight.Shadows = false
		haloLight.Parent = vortexPivot

		local eyeLight = Instance.new("PointLight")
		eyeLight.Name = "DragonEyeLight"
		eyeLight.Color = C_VIOLET
		eyeLight.Range = 9 * sc
		eyeLight.Brightness = if lowVFX then 0 else 0.75
		eyeLight.Shadows = false
		eyeLight.Parent = mouthAtt

		-- 10G. Configurable Sound Instances (always routed to SFXGroup so Settings Volume & Mute apply reliably)
		local sfxGroup = SoundService:FindFirstChild(SoundConfig.GROUPS.SFX)
		if not (sfxGroup and sfxGroup:IsA("SoundGroup")) then
			local sg = Instance.new("SoundGroup")
			sg.Name = SoundConfig.GROUPS.SFX
			sg.Volume = 0.75
			sg.Parent = SoundService
			sfxGroup = sg
		end
		local sndCfg = SoundConfig.VEHICLE_PRIMORDIAL

		local function makeSound(sName: string, assetId: string, looped: boolean, vol: number, speed: number, rollOffMax: number): Sound
			local s = Instance.new("Sound")
			s.Name = sName
			s.SoundId = assetId
			s.Looped = looped
			s.Volume = vol
			s.PlaybackSpeed = speed
			s.RollOffMode = Enum.RollOffMode.InverseTapered
			s.RollOffMinDistance = 14
			s.RollOffMaxDistance = rollOffMax
			if sfxGroup and sfxGroup:IsA("SoundGroup") then
				s.SoundGroup = sfxGroup
			end
			s.Parent = rootPart
			return s
		end

		local idleSnd = makeSound("EngineIdle", sndCfg.EngineIdle, true, 0.0, 0.78, 75)
		local humEq = Instance.new("EqualizerSoundEffect")
		humEq.LowGain = 3
		humEq.MidGain = -2
		humEq.HighGain = -8
		humEq.Parent = idleSnd

		local driveSnd = makeSound("EngineDrive", sndCfg.EngineDrive, true, 0.0, 0.72, 95)
		local driveEq = Instance.new("EqualizerSoundEffect")
		driveEq.LowGain = 4
		driveEq.MidGain = 2
		driveEq.HighGain = -4
		driveEq.Parent = driveSnd

		local energyHum = makeSound("EnergyHum", sndCfg.EnergyHum, true, 0.0, 0.85, 80)
		local energyEq = Instance.new("EqualizerSoundEffect")
		energyEq.LowGain = -6
		energyEq.MidGain = 0
		energyEq.HighGain = -6
		energyEq.Parent = energyHum

		local boostBurnSnd = makeSound("BoostBurn", sndCfg.BoostBurn, true, 0.0, 1.12, 120)
		local boostBurnEq = Instance.new("EqualizerSoundEffect")
		boostBurnEq.LowGain = 4
		boostBurnEq.MidGain = 1
		boostBurnEq.HighGain = -5
		boostBurnEq.Parent = boostBurnSnd

		makeSound("Brake", sndCfg.Brake, false, 0.34, 1.35, 65)
		makeSound("Boost", sndCfg.Boost, false, 0.72, 1.12, 110)
		makeSound("Summon", sndCfg.Summon, false, 0.58, 1.05, 90)
		makeSound("Despawn", sndCfg.Despawn, false, 0.48, 0.85, 90)

		-- Marker object pointers inside VFX / Sounds folders for clean structured inspection
		local function addFolderLink(folder: Instance, linkName: string, target: Instance)
			local ov = Instance.new("ObjectValue")
			ov.Name = linkName
			ov.Value = target
			ov.Parent = folder
		end
		addFolderLink(fVFX, "IdleAura", groundAtt)
		addFolderLink(fVFX, "HaloOrbit", haloOrbit)
		addFolderLink(fVFX, "DragonMouth", mouthVfx)
		addFolderLink(fVFX, "BoostEffect", boostBurst)
		addFolderLink(fVFX, "SpawnEffect", groundAtt)
		addFolderLink(fSounds, "EngineIdle", idleSnd)
		addFolderLink(fSounds, "EngineDrive", driveSnd)
		addFolderLink(fSounds, "EnergyHum", energyHum)
		addFolderLink(fSounds, "BoostBurn", boostBurnSnd)
		addFolderLink(fAttachments, "SeatAnchor", rootPart:FindFirstChild("SeatAnchor") :: Instance)
		addFolderLink(fAttachments, "DragonMouth", mouthAtt)
	end

	-- Keep pivot cleanly at ground center (0, 0, 0) so wheels rest 0.00 studs flush on FloorY == 0
	rootPart.PivotOffset = CFrame.new(0, -1.25 * sc, 0)
	return root
end

return PrimordialVehicleBuilder
