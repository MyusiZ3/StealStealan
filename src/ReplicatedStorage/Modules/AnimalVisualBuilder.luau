--!strict
-- AnimalVisualBuilder.luau
-- Builds stylized blocky/cute 3D animal models & buried crates with dynamic sizeRatio & mutation VFX

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(script.Parent.Parent.Shared.Types)
local GameConfig = require(script.Parent.Parent.Config.GameConfig)
local AnimalConfig = require(script.Parent.Parent.Config.AnimalConfig)
local VoxelPets = require(script.Parent.VoxelPets)
local PrimordialCrateBuilder = require(script.Parent.PrimordialCrateBuilder)
local PrimordialVehicleBuilder = require(script.Parent.PrimordialVehicleBuilder)
local VoxelCrateBuilder = require(script.Parent.VoxelCrateBuilder)
local VoxelLassoBuilder = require(script.Parent.VoxelLassoBuilder)

local AnimalVisualBuilder = {}

local function makeBox(name: string, size: Vector3, offset: CFrame, color: Color3, material: Enum.Material, parent: Instance): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = offset
	p.Color = color
	p.Material = material
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Parent = parent
	return p
end

type MutationVisualProfile = {
	primary: Color3?,
	secondary: Color3?,
	material: Enum.Material,
	transparency: number,
	accentNeon: boolean?,
	particleColor: ColorSequence?,
	particleRate: number,
	particleSpeed: NumberRange,
	particleSize: NumberSequence?,
	lightColor: Color3?,
	highlightFill: Color3?,
	highlightOutline: Color3?,
	ornamentStyle: string?,
}

local MUTATION_PROFILES: { [string]: MutationVisualProfile } = {
	None = { material = Enum.Material.SmoothPlastic, transparency = 0, particleRate = 0, particleSpeed = NumberRange.new(1, 2) },
	Albino = {
		primary = Color3.fromRGB(248, 250, 255),
		secondary = Color3.fromRGB(232, 236, 246),
		material = Enum.Material.SmoothPlastic,
		transparency = 0,
		particleColor = ColorSequence.new(Color3.fromRGB(255, 255, 255)),
		particleRate = 4,
		particleSpeed = NumberRange.new(0.8, 1.8),
		highlightFill = Color3.fromRGB(255, 255, 255),
		highlightOutline = Color3.fromRGB(220, 232, 255),
	},
	Silver = {
		primary = Color3.fromRGB(206, 220, 236),
		secondary = Color3.fromRGB(240, 246, 255),
		material = Enum.Material.Metal,
		transparency = 0,
		particleColor = ColorSequence.new(Color3.fromRGB(225, 240, 255), Color3.fromRGB(168, 192, 224)),
		particleRate = 7,
		particleSpeed = NumberRange.new(1.2, 2.5),
		lightColor = Color3.fromRGB(205, 226, 255),
		highlightFill = Color3.fromRGB(190, 215, 245),
		highlightOutline = Color3.fromRGB(255, 255, 255),
	},
	Bloom = {
		primary = Color3.fromRGB(255, 164, 216),
		secondary = Color3.fromRGB(255, 236, 248),
		material = Enum.Material.SmoothPlastic,
		transparency = 0,
		accentNeon = true,
		particleColor = ColorSequence.new(Color3.fromRGB(255, 148, 206), Color3.fromRGB(255, 232, 168)),
		particleRate = 10,
		particleSpeed = NumberRange.new(1.0, 2.8),
		lightColor = Color3.fromRGB(255, 162, 220),
		highlightOutline = Color3.fromRGB(255, 128, 202),
		ornamentStyle = "BloomPetals",
	},
	Golden = {
		primary = Color3.fromRGB(255, 206, 54),
		secondary = Color3.fromRGB(255, 242, 142),
		material = Enum.Material.Metal,
		transparency = 0,
		particleColor = ColorSequence.new(Color3.fromRGB(255, 232, 92), Color3.fromRGB(255, 178, 36)),
		particleRate = 10,
		particleSpeed = NumberRange.new(1.5, 3.6),
		lightColor = Color3.fromRGB(255, 206, 72),
		highlightFill = Color3.fromRGB(255, 212, 62),
		highlightOutline = Color3.fromRGB(255, 248, 180),
	},
	Fractured = {
		primary = Color3.fromRGB(48, 34, 72),
		secondary = Color3.fromRGB(178, 92, 255),
		material = Enum.Material.Slate,
		transparency = 0,
		accentNeon = true,
		particleColor = ColorSequence.new(Color3.fromRGB(186, 98, 255), Color3.fromRGB(92, 228, 255)),
		particleRate = 12,
		particleSpeed = NumberRange.new(2.0, 4.5),
		lightColor = Color3.fromRGB(168, 86, 255),
		highlightFill = Color3.fromRGB(132, 54, 255),
		highlightOutline = Color3.fromRGB(218, 168, 255),
		ornamentStyle = "FractureShards",
	},
	Diamond = {
		primary = Color3.fromRGB(116, 232, 255),
		secondary = Color3.fromRGB(208, 250, 255),
		material = Enum.Material.Ice,
		transparency = 0.16,
		accentNeon = true,
		particleColor = ColorSequence.new(Color3.fromRGB(142, 244, 255), Color3.fromRGB(255, 255, 255)),
		particleRate = 12,
		particleSpeed = NumberRange.new(1.8, 3.8),
		lightColor = Color3.fromRGB(112, 238, 255),
		highlightFill = Color3.fromRGB(82, 218, 255),
		highlightOutline = Color3.fromRGB(224, 252, 255),
	},
	SpiritBloom = {
		primary = Color3.fromRGB(98, 224, 214),
		secondary = Color3.fromRGB(214, 255, 248),
		material = Enum.Material.SmoothPlastic,
		transparency = 0.04,
		accentNeon = true,
		particleColor = ColorSequence.new(Color3.fromRGB(112, 255, 232), Color3.fromRGB(255, 198, 246)),
		particleRate = 14,
		particleSpeed = NumberRange.new(1.8, 4.2),
		lightColor = Color3.fromRGB(118, 255, 236),
		highlightFill = Color3.fromRGB(92, 245, 224),
		highlightOutline = Color3.fromRGB(238, 255, 252),
		ornamentStyle = "SpiritOrbit",
	},
	Parasite = {
		primary = Color3.fromRGB(46, 38, 56),
		secondary = Color3.fromRGB(142, 255, 58),
		material = Enum.Material.Slate,
		transparency = 0,
		accentNeon = true,
		particleColor = ColorSequence.new(Color3.fromRGB(148, 255, 54), Color3.fromRGB(84, 24, 128)),
		particleRate = 15,
		particleSpeed = NumberRange.new(1.4, 3.6),
		lightColor = Color3.fromRGB(142, 255, 58),
		highlightFill = Color3.fromRGB(112, 232, 42),
		highlightOutline = Color3.fromRGB(198, 255, 118),
		ornamentStyle = "ParasiteSpines",
	},
	Neon = {
		primary = Color3.fromRGB(48, 228, 148),
		secondary = Color3.fromRGB(68, 255, 162),
		material = Enum.Material.SmoothPlastic,
		transparency = 0,
		accentNeon = true,
		particleColor = ColorSequence.new(Color3.fromRGB(68, 255, 162), Color3.fromRGB(64, 212, 255)),
		particleRate = 12,
		particleSpeed = NumberRange.new(2.2, 4.5),
		lightColor = Color3.fromRGB(72, 255, 178),
		highlightOutline = Color3.fromRGB(132, 255, 212),
	},
	Scrambled = {
		primary = Color3.fromRGB(255, 232, 82),
		secondary = Color3.fromRGB(255, 68, 198),
		material = Enum.Material.SmoothPlastic,
		transparency = 0,
		accentNeon = true,
		particleColor = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 232, 68)),
			ColorSequenceKeypoint.new(0.5, Color3.fromRGB(68, 236, 255)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 56, 176)),
		}),
		particleRate = 16,
		particleSpeed = NumberRange.new(2.8, 5.5),
		lightColor = Color3.fromRGB(255, 214, 92),
		highlightOutline = Color3.fromRGB(255, 92, 224),
		ornamentStyle = "GlitchCubes",
	},
	Monstrous = {
		primary = Color3.fromRGB(34, 26, 34),
		secondary = Color3.fromRGB(255, 48, 66),
		material = Enum.Material.Slate,
		transparency = 0,
		accentNeon = true,
		particleColor = ColorSequence.new(Color3.fromRGB(255, 68, 42), Color3.fromRGB(22, 12, 18)),
		particleRate = 18,
		particleSpeed = NumberRange.new(2.4, 5.0),
		lightColor = Color3.fromRGB(255, 52, 52),
		highlightFill = Color3.fromRGB(210, 28, 46),
		highlightOutline = Color3.fromRGB(255, 112, 68),
		ornamentStyle = "MonsterHorns",
	},
	Rainbow = {
		primary = Color3.fromRGB(255, 118, 214),
		secondary = Color3.fromRGB(92, 245, 255),
		material = Enum.Material.SmoothPlastic,
		transparency = 0,
		accentNeon = true,
		particleColor = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 82, 118)),
			ColorSequenceKeypoint.new(0.5, Color3.fromRGB(82, 255, 178)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(98, 138, 255)),
		}),
		particleRate = 16,
		particleSpeed = NumberRange.new(2.0, 4.5),
		lightColor = Color3.fromRGB(255, 142, 238),
		highlightOutline = Color3.fromRGB(255, 255, 255),
		ornamentStyle = "OrbitHalo",
	},
	Celestial = {
		primary = Color3.fromRGB(64, 28, 136),
		secondary = Color3.fromRGB(255, 222, 92),
		material = Enum.Material.SmoothPlastic,
		transparency = 0,
		accentNeon = true,
		particleColor = ColorSequence.new(Color3.fromRGB(255, 232, 118), Color3.fromRGB(168, 92, 255)),
		particleRate = 22,
		particleSpeed = NumberRange.new(2.2, 5.2),
		lightColor = Color3.fromRGB(196, 128, 255),
		highlightFill = Color3.fromRGB(142, 72, 255),
		highlightOutline = Color3.fromRGB(255, 232, 122),
		ornamentStyle = "CelestialHalo",
	},
}

local function resolveMutationStyle(spec: Types.AnimalSpeciesDefinition, mutation: Types.AnimalMutation): (Color3, Color3, Enum.Material, number, MutationVisualProfile)
	local prof = MUTATION_PROFILES[mutation] or MUTATION_PROFILES.None
	return prof.primary or spec.bodyColor, prof.secondary or spec.secondaryColor, prof.material, prof.transparency, prof
end

local function attachMutationOrnaments(model: Model, root: Part, s: number, prof: MutationVisualProfile, secondaryCol: Color3)
	local style = prof.ornamentStyle
	if not style then
		return
	end
	if style == "BloomPetals" then
		for i = 1, 4 do
			local ang = (i / 4) * math.pi * 2
			local petal = makeBox(
				"BloomPetal_" .. i,
				Vector3.new(0.55 * s, 0.28 * s, 0.55 * s),
				CFrame.new(math.cos(ang) * 0.48 * s, 3.05 * s, -1.45 * s + math.sin(ang) * 0.48 * s),
				if i % 2 == 0 then secondaryCol else Color3.fromRGB(255, 122, 198),
				Enum.Material.SmoothPlastic,
				model
			)
			petal:SetAttribute("MutationPart", true)
		end
	elseif style == "FractureShards" then
		for i = -1, 1 do
			local shard = makeBox(
				"FractureShard_" .. (i + 2),
				Vector3.new(0.32 * s, 1.05 * s, 0.32 * s),
				CFrame.new(i * 0.65 * s, 2.35 * s, 0.2 * s) * CFrame.Angles(math.rad(18 * i), 0, math.rad(-22 * i)),
				secondaryCol,
				Enum.Material.SmoothPlastic,
				model
			)
			shard:SetAttribute("MutationPart", true)
		end
	elseif style == "ParasiteSpines" then
		for i = 0, 3 do
			local zOff = (-0.6 + i * 0.65) * s
			local spine = makeBox(
				"ParasitePod_" .. i,
				Vector3.new(0.46 * s, 0.72 * s, 0.46 * s),
				CFrame.new(math.sin(i * 1.4) * 0.35 * s, 2.25 * s, zOff) * CFrame.Angles(math.rad(15), 0, math.rad(i * 18 - 25)),
				secondaryCol,
				Enum.Material.SmoothPlastic,
				model
			)
			spine.Shape = Enum.PartType.Ball
			spine:SetAttribute("MutationPart", true)
		end
	elseif style == "MonsterHorns" then
		for _, sx in { -0.78 * s, 0.78 * s } do
			local horn = makeBox(
				"MonsterHorn",
				Vector3.new(0.36 * s, 1.35 * s, 0.36 * s),
				CFrame.new(sx, 3.4 * s, -1.35 * s) * CFrame.Angles(math.rad(-20), 0, math.rad(if sx < 0 then 24 else -24)),
				secondaryCol,
				Enum.Material.SmoothPlastic,
				model
			)
			horn:SetAttribute("MutationPart", true)
		end
		for i = 0, 2 do
			local ridge = makeBox(
				"MonsterSpike_" .. i,
				Vector3.new(0.38 * s, 0.85 * s, 0.42 * s),
				CFrame.new(0, 2.35 * s, (-0.4 + i * 0.75) * s) * CFrame.Angles(math.rad(-25), 0, 0),
				secondaryCol,
				Enum.Material.SmoothPlastic,
				model
			)
			ridge:SetAttribute("MutationPart", true)
		end
	elseif style == "GlitchCubes" then
		local gCols = { Color3.fromRGB(255, 232, 68), Color3.fromRGB(68, 240, 255), Color3.fromRGB(255, 68, 198) }
		for i = 1, 4 do
			local a = (i / 4) * math.pi * 2
			local cub = makeBox(
				"GlitchCube_" .. i,
				Vector3.new(0.42 * s, 0.42 * s, 0.42 * s),
				CFrame.new(math.cos(a) * 1.65 * s, (1.4 + (i % 2) * 0.7) * s, math.sin(a) * 1.65 * s),
				gCols[(i % #gCols) + 1],
				Enum.Material.SmoothPlastic,
				model
			)
			cub:SetAttribute("OrbitRing", true)
			cub:SetAttribute("OrbitRadius", 1.75 * s)
			cub:SetAttribute("OrbitPhase", (i / 4) * math.pi * 2)
			cub:SetAttribute("OrbitY", (1.45 + (i % 2) * 0.65) * s)
		end
	elseif style == "SpiritOrbit" or style == "OrbitHalo" or style == "CelestialHalo" then
		local orbCount = if style == "CelestialHalo" then 6 else 4
		local radius = (if style == "CelestialHalo" then 2.15 else 1.85) * s
		local yH = (if style == "CelestialHalo" then 2.9 else 2.2) * s
		for i = 1, orbCount do
			local a = (i / orbCount) * math.pi * 2
			local col = if style == "OrbitHalo"
				then Color3.fromHSV((i - 1) / orbCount, 0.85, 1)
				elseif style == "CelestialHalo" and i % 2 == 0 then Color3.fromRGB(168, 108, 255)
				else secondaryCol
			local orb = makeBox(
				"OrbitStar_" .. i,
				Vector3.new(0.44 * s, 0.44 * s, 0.44 * s),
				CFrame.new(math.cos(a) * radius, yH, math.sin(a) * radius),
				col,
				Enum.Material.SmoothPlastic,
				model
			)
			orb.Shape = Enum.PartType.Ball
			orb:SetAttribute("OrbitRing", true)
			orb:SetAttribute("OrbitRadius", radius)
			orb:SetAttribute("OrbitPhase", a)
			orb:SetAttribute("OrbitY", yH)
		end
	end
end

local bakedLegacyTemplates: { [string]: Model } = {}
local bakedLegacyOrder: { string } = {}
local MAX_BAKED_LEGACY_TEMPLATES = 96

local function buildFreshLegacyAnimalModel(spec: Types.AnimalSpeciesDefinition, s: number, mutation: Types.AnimalMutation, lowVFX: boolean?): Model
	local primaryCol, secondaryCol, mat, transparency, prof = resolveMutationStyle(spec, mutation)
	local accentMat = if prof.accentNeon then Enum.Material.SmoothPlastic else mat

	local model = Instance.new("Model")
	model.Name = "Animal_" .. spec.id
	model:SetAttribute("SpeciesId", spec.id)
	model:SetAttribute("Mutation", mutation)
	model:SetAttribute("SizeRatio", s)

	-- Root pivot anchored at exact bottom center of the 4 feet (Y = 0) so :PivotTo(groundCF) never sinks legs
	local root = makeBox("Root", Vector3.new(2.2 * s, 1.5 * s, 2.8 * s), CFrame.new(0, 1.3 * s, 0), primaryCol, mat, model)
	root.Transparency = transparency
	root.PivotOffset = CFrame.new(0, -1.3 * s, 0)
	model.PrimaryPart = root
	model.WorldPivot = CFrame.new(0, 0, 0)

	-- 4 Blocky Legs
	local isAnimatedLegacy = (lowVFX ~= true)
	local legNames = { "LegFLJoint", "LegFRJoint", "LegBLJoint", "LegBRJoint" }
	local legOffsets = {
		Vector3.new(-0.7 * s, 0.45 * s, -0.9 * s),
		Vector3.new(0.7 * s, 0.45 * s, -0.9 * s),
		Vector3.new(-0.7 * s, 0.45 * s, 0.9 * s),
		Vector3.new(0.7 * s, 0.45 * s, 0.9 * s),
	}
	local function attachLegacyMotor(jointName: string, p0: BasePart, p1: BasePart, worldPivot: Vector3)
		p1.Anchored = false
		p1.Massless = true
		local pivotCF = CFrame.new(worldPivot)
		local m = Instance.new("Motor6D")
		m.Name = jointName
		m.Part0 = p0
		m.Part1 = p1
		m.C0 = p0.CFrame:ToObjectSpace(pivotCF)
		m.C1 = p1.CFrame:ToObjectSpace(pivotCF)
		m:SetAttribute("BaseC0", m.C0)
		m.Parent = p0
	end
	local function weldLegacyPart(p0: BasePart, p1: BasePart)
		p1.Anchored = false
		p1.Massless = true
		local wc = Instance.new("WeldConstraint")
		wc.Part0 = p0
		wc.Part1 = p1
		wc.Parent = p1
	end

	for idx, off in ipairs(legOffsets) do
		local leg = makeBox("Leg_" .. idx, Vector3.new(0.55 * s, 0.9 * s, 0.55 * s), CFrame.new(off), secondaryCol, accentMat, model)
		leg.Transparency = transparency
		if isAnimatedLegacy then
			attachLegacyMotor(legNames[idx], root, leg, Vector3.new(off.X, 0.88 * s, off.Z))
		end
	end

	-- Head & Snout (facing -Z forward)
	local headSize = if spec.shapeStyle == "Bear" then Vector3.new(2.0 * s, 1.8 * s, 1.8 * s) else Vector3.new(1.7 * s, 1.5 * s, 1.6 * s)
	local head = makeBox("Head", headSize, CFrame.new(0, 2.15 * s, -1.45 * s), primaryCol, mat, model)
	head.Transparency = transparency
	if isAnimatedLegacy then
		attachLegacyMotor("HeadJoint", root, head, Vector3.new(0, 1.78 * s, -1.05 * s))
	end

	local snoutColor = if spec.shapeStyle == "Bird" then Color3.fromRGB(255, 186, 48) else secondaryCol
	local snoutSize = if spec.shapeStyle == "Bird" then Vector3.new(0.6 * s, 0.45 * s, 0.9 * s) else Vector3.new(1.0 * s, 0.65 * s, 0.7 * s)
	local snout = makeBox("Snout", snoutSize, CFrame.new(0, 1.9 * s, -2.35 * s), snoutColor, accentMat, model)
	snout.Transparency = transparency
	if isAnimatedLegacy then
		weldLegacyPart(head, snout)
	end

	-- Cute Eyes
	for _, ex in { -0.45 * s, 0.45 * s } do
		local eye = makeBox("Eye", Vector3.new(0.28 * s, 0.34 * s, 0.2 * s), CFrame.new(ex, 2.35 * s, -2.26 * s), spec.eyeColor, Enum.Material.Neon, model)
		if isAnimatedLegacy then
			weldLegacyPart(head, eye)
		end
	end

	-- Silhouette Details (Ears, Antlers, Wings, or Tail)
	if spec.shapeStyle == "Canine" or spec.shapeStyle == "Feline" or spec.shapeStyle == "Critter" then
		for _, ex in { -0.58 * s, 0.58 * s } do
			local ear = makeBox("Ear", Vector3.new(0.4 * s, 0.65 * s, 0.35 * s), CFrame.new(ex, 3.15 * s, -1.3 * s), secondaryCol, accentMat, model)
			ear.Transparency = transparency
			if isAnimatedLegacy then
				weldLegacyPart(head, ear)
			end
		end
		local tail = makeBox("Tail", Vector3.new(0.55 * s, 0.55 * s, 1.2 * s), CFrame.new(0, 1.6 * s, 1.8 * s) * CFrame.Angles(math.rad(25), 0, 0), secondaryCol, accentMat, model)
		tail.Transparency = transparency
		if isAnimatedLegacy then
			attachLegacyMotor("Tail1Joint", root, tail, Vector3.new(0, 1.45 * s, 1.32 * s))
		end
	elseif spec.shapeStyle == "Hooved" then
		for _, ex in { -0.6 * s, 0.6 * s } do
			local horn = makeBox("Horn", Vector3.new(0.26 * s, 0.95 * s, 0.26 * s), CFrame.new(ex, 3.25 * s, -1.2 * s) * CFrame.Angles(0, 0, math.rad(if ex < 0 then 14 else -14)), secondaryCol, accentMat, model)
			if isAnimatedLegacy then
				weldLegacyPart(head, horn)
			end
		end
	elseif spec.shapeStyle == "Bird" then
		for idx, wx in ipairs({ -1.3 * s, 1.3 * s }) do
			local wing = makeBox("Wing", Vector3.new(0.45 * s, 1.1 * s, 1.8 * s), CFrame.new(wx, 1.45 * s, 0), secondaryCol, accentMat, model)
			wing.Transparency = transparency
			if isAnimatedLegacy then
				attachLegacyMotor(if idx == 1 then "WingLJoint" else "WingRJoint", root, wing, Vector3.new(if idx == 1 then -1.08 * s else 1.08 * s, 1.75 * s, 0))
			end
		end
	elseif spec.shapeStyle == "Reptile" then
		local tail = makeBox("Tail", Vector3.new(0.8 * s, 0.55 * s, 1.9 * s), CFrame.new(0, 1.0 * s, 2.1 * s), secondaryCol, accentMat, model)
		tail.Transparency = transparency
		if isAnimatedLegacy then
			attachLegacyMotor("Tail1Joint", root, tail, Vector3.new(0, 1.05 * s, 1.32 * s))
		end
		for sp = -0.5, 0.7, 0.6 do
			local ridge = makeBox("Ridge", Vector3.new(0.35 * s, 0.4 * s, 0.4 * s), CFrame.new(0, 2.15 * s, sp * s), secondaryCol, accentMat, model)
			if isAnimatedLegacy then
				weldLegacyPart(root, ridge)
			end
		end
	end

	-- Distinct 3D geometric ornaments on body for mutated species (visible in Viewport AND World!)
	attachMutationOrnaments(model, root, s, prof, secondaryCol)
	if isAnimatedLegacy then
		for _, desc in ipairs(model:GetDescendants()) do
			if desc:IsA("BasePart") and desc ~= root and desc.Anchored and desc:GetAttribute("OrbitRing") ~= true then
				weldLegacyPart(root, desc)
			end
		end
		model:SetAttribute("LegacyRig", true)
	end

	-- Subtle Body VFX for world animals (ParticleEmitter + Soft Highlight; no stacking PointLights in pens!)
	if not lowVFX and mutation ~= "None" then
		if prof.particleRate > 0 and prof.particleColor then
			local emitter = Instance.new("ParticleEmitter")
			emitter.Name = "MutationVFX"
			emitter.Rate = math.max(3, math.round(prof.particleRate * 0.55))
			emitter.Lifetime = NumberRange.new(0.75, 1.35)
			emitter.Speed = prof.particleSpeed
			emitter.SpreadAngle = Vector2.new(360, 360)
			emitter.Size = prof.particleSize or NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.34 * s),
				NumberSequenceKeypoint.new(1, 0),
			})
			emitter.LightEmission = 0.22
			emitter.Color = prof.particleColor
			emitter.Parent = root
		end

		if prof.highlightFill or prof.highlightOutline then
			local hl = Instance.new("Highlight")
			hl.Name = "MutationHighlight"
			hl.Adornee = model
			hl.DepthMode = Enum.HighlightDepthMode.Occluded
			hl.FillColor = prof.highlightFill or secondaryCol
			hl.FillTransparency = if prof.highlightFill then 0.88 else 1
			hl.OutlineColor = prof.highlightOutline or secondaryCol
			hl.OutlineTransparency = 0.38
			hl.Parent = model
		end
	end

	return model
end

function AnimalVisualBuilder.BuildAnimalModel(speciesId: string, sizeRatio: number, mutation: Types.AnimalMutation, lowVFX: boolean?): Model
	local spec = AnimalConfig.GetById(speciesId) or AnimalConfig.ALL[1]
	if VoxelPets.IsVoxelRigSpecies(spec.id) then
		return VoxelPets.Build(spec.id, sizeRatio, mutation, lowVFX)
	end
	local s = math.clamp(sizeRatio, 0.42, 50.0)
	if RunService:IsClient() then
		local key = spec.id .. "|" .. tostring(mutation) .. "|" .. (if lowVFX == true then "S" else "D")
		local tpl = bakedLegacyTemplates[key]
		if not tpl then
			tpl = buildFreshLegacyAnimalModel(spec, 1.0, mutation, lowVFX)
			tpl:SetAttribute("BakedTemplate", true)
			cacheTemplateBounded(bakedLegacyTemplates, bakedLegacyOrder, MAX_BAKED_LEGACY_TEMPLATES, key, tpl)
		end
		local cloned = tpl:Clone()
		cloned:SetAttribute("SizeRatio", s)
		if math.abs(s - 1.0) > 0.001 then
			cloned:ScaleTo(s)
		end
		return cloned
	end
	return buildFreshLegacyAnimalModel(spec, s, mutation, lowVFX)
end

type LegacyRigCacheEntry = {
	joints: { [string]: { motor: Motor6D, baseC0: CFrame } },
}
local legacyRigCache: { [Model]: LegacyRigCacheEntry } = setmetatable({}, { __mode = "k" }) :: any

function AnimalVisualBuilder.StepLegacyRig(model: Model, mode: string, now: number, phase: number?)
	if not model or not model.Parent then
		return
	end
	local entry = legacyRigCache[model]
	if not entry then
		local joints: { [string]: { motor: Motor6D, baseC0: CFrame } } = {}
		local root = model.PrimaryPart
		if root then
			for _, d in ipairs(root:GetChildren()) do
				if d:IsA("Motor6D") then
					local baseAttr = d:GetAttribute("BaseC0")
					joints[d.Name] = {
						motor = d,
						baseC0 = if typeof(baseAttr) == "CFrame" then baseAttr else d.C0,
					}
				end
			end
		end
		entry = { joints = joints }
		legacyRigCache[model] = entry
	end

	local scale = model:GetScale()
	local ph = phase or 0
	local isMove = (mode == "Walk" or mode == "Run" or mode == "Ride")
	local isFast = (mode == "Run" or mode == "Ride")
	local isFly = (mode == "Fly")
	local freq = if isFast then 10.5 elseif mode == "Walk" then 7.2 elseif isFly then 8.0 else 2.4
	local u = now * freq + ph

	local flD = CFrame.identity
	local frD = CFrame.identity
	local blD = CFrame.identity
	local brD = CFrame.identity
	local headD = CFrame.identity
	local tailD = CFrame.identity
	local wingLD = CFrame.identity
	local wingRD = CFrame.identity

	if isMove then
		local amp = if isFast then 0.56 else 0.42
		local sA = math.sin(u) * amp
		local sB = -sA
		flD = CFrame.Angles(sA, 0, 0)
		brD = CFrame.Angles(sA, 0, 0)
		frD = CFrame.Angles(sB, 0, 0)
		blD = CFrame.Angles(sB, 0, 0)
		headD = CFrame.Angles(math.sin(u * 2) * 0.06, math.sin(u) * 0.08, 0)
		tailD = CFrame.Angles(0.08, math.sin(u) * 0.28, 0)
		local wf = math.sin(u * 1.5) * 0.28
		wingLD = CFrame.Angles(0, 0, -0.18 - wf)
		wingRD = CFrame.Angles(0, 0, 0.18 + wf)
	elseif isFly then
		local flap = math.sin(u) * 0.65
		flD = CFrame.Angles(-0.55, 0, 0)
		frD = CFrame.Angles(-0.55, 0, 0)
		blD = CFrame.Angles(-0.62, 0, 0)
		brD = CFrame.Angles(-0.62, 0, 0)
		headD = CFrame.Angles(0.08 + math.sin(u) * 0.05, 0, 0)
		tailD = CFrame.Angles(0.12, math.sin(u * 0.7) * 0.22, 0)
		wingLD = CFrame.Angles(0, 0, -0.25 - flap)
		wingRD = CFrame.Angles(0, 0, 0.25 + flap)
	elseif mode == "Dizzy" then
		local wobble = math.sin(u * 1.4)
		local roll = math.cos(u * 1.4)
		local dangle = math.sin(u * 2.4) * 0.28
		flD = CFrame.Angles(0.24 + dangle, 0, -0.10)
		frD = CFrame.Angles(0.24 - dangle, 0, 0.10)
		blD = CFrame.Angles(-0.22 - dangle, 0, -0.08)
		brD = CFrame.Angles(-0.22 + dangle, 0, 0.08)
		headD = CFrame.Angles(wobble * 0.18, roll * 0.26, math.sin(u * 0.9) * 0.20)
		tailD = CFrame.Angles(0.08, math.sin(u * 2.2) * 0.28, 0)
		local wf = math.sin(u * 2.4) * 0.24
		wingLD = CFrame.Angles(0, 0, -0.14 - wf)
		wingRD = CFrame.Angles(0, 0, 0.14 + wf)
	else
		local br = math.sin(u)
		headD = CFrame.Angles(br * 0.05, math.sin(u * 0.5) * 0.12, 0)
		tailD = CFrame.Angles(0, math.sin(u * 1.1) * 0.16, 0)
		local wf = math.sin(u) * 0.10
		wingLD = CFrame.Angles(0, 0, -wf)
		wingRD = CFrame.Angles(0, 0, wf)
	end

	local deltas: { [string]: CFrame } = {
		LegFLJoint = flD,
		LegFRJoint = frD,
		LegBLJoint = blD,
		LegBRJoint = brD,
		HeadJoint = headD,
		Tail1Joint = tailD,
		WingLJoint = wingLD,
		WingRJoint = wingRD,
	}
	local heldOverhead = (model:GetAttribute("_HeldOverhead") == true)
	for jName, j in pairs(entry.joints) do
		local m = j.motor
		if m.Parent then
			local base = j.baseC0
			local baseScaled = if math.abs(scale - 1) >= 0.001 then (CFrame.new(base.Position * scale) * base.Rotation) else base
			local d = deltas[jName]
			if heldOverhead then
				if m.C0 ~= baseScaled then
					m.C0 = baseScaled
				end
				m.Transform = d or CFrame.identity
			else
				m.C0 = if d then (baseScaled * d) else baseScaled
				if m.Transform ~= CFrame.identity then
					m.Transform = CFrame.identity
				end
			end
		end
	end
end

local viewportAnimalTemplates: { [string]: Model } = {}
local viewportAnimalOrder: { string } = {}
local MAX_VIEWPORT_ANIMAL_TEMPLATES = 320

local viewportCrateTemplates: { [string]: Model } = {}
local viewportCrateOrder: { string } = {}
local MAX_VIEWPORT_CRATE_TEMPLATES = 96

local viewportVehicleTemplates: { [string]: Model } = {}
local viewportVehicleBuilding: { [string]: boolean } = {}
local viewportLassoTemplates: { [string]: Model } = {}

local viewportCameraCache: { [string]: CFrame } = {}
local viewportCameraOrder: { string } = {}
local MAX_VIEWPORT_CAMERA_CACHE = 800

local BLENDER_VEHICLE_PREFAB_BY_KEY: { [string]: string } = {
	RallySport = "RallySportTemplate",
	CyberSpeedster = "CyberSpeedsterTemplate",
	ThunderRacer = "ThunderRacerTemplate",
	InfernoBeast = "InfernoBeastTemplate",
	CosmicNebula = "CosmicNebulaTemplate",
	DivineSeraph = "DivineSeraphTemplate",
	PrimordialVoidDragon = "PrimordialBlenderTemplate",
}

local worldCrateTemplates: { [string]: Model } = {}
local worldCrateOrder: { string } = {}
local MAX_WORLD_CRATE_TEMPLATES = 60

local function cacheCameraBounded(key: string, cf: CFrame)
	if viewportCameraCache[key] == nil then
		table.insert(viewportCameraOrder, key)
		while #viewportCameraOrder > MAX_VIEWPORT_CAMERA_CACHE do
			local oldest = table.remove(viewportCameraOrder, 1)
			if oldest then
				viewportCameraCache[oldest] = nil
			end
		end
	end
	viewportCameraCache[key] = cf
end

local function cacheTemplateBounded(map: { [string]: Model }, order: { string }, maxCount: number, key: string, tpl: Model)
	map[key] = tpl
	table.insert(order, key)
	while #order > maxCount do
		local oldestKey = table.remove(order, 1)
		if oldestKey then
			local oldModel = map[oldestKey]
			map[oldestKey] = nil
			if oldModel then
				oldModel:Destroy()
			end
		end
	end
end

function AnimalVisualBuilder.ComputeVisibleBounds(model: Model, ignoreFloating: boolean?): (Vector3, Vector3)
	local minX, minY, minZ = math.huge, math.huge, math.huge
	local maxX, maxY, maxZ = -math.huge, -math.huge, -math.huge
	local found = false

	for _, desc in ipairs(model:GetDescendants()) do
		if desc:IsA("BasePart") and desc.Transparency < 0.95 then
			if not (ignoreFloating and desc:GetAttribute("AllowFloating") == true) then
				local cf = desc.CFrame
				local half = desc.Size * 0.5
				local _, _, _, r00, r01, r02, r10, r11, r12, r20, r21, r22 = cf:GetComponents()
				local hx = math.abs(r00) * half.X + math.abs(r01) * half.Y + math.abs(r02) * half.Z
				local hy = math.abs(r10) * half.X + math.abs(r11) * half.Y + math.abs(r12) * half.Z
				local hz = math.abs(r20) * half.X + math.abs(r21) * half.Y + math.abs(r22) * half.Z
				local p = cf.Position
				minX = math.min(minX, p.X - hx)
				maxX = math.max(maxX, p.X + hx)
				minY = math.min(minY, p.Y - hy)
				maxY = math.max(maxY, p.Y + hy)
				minZ = math.min(minZ, p.Z - hz)
				maxZ = math.max(maxZ, p.Z + hz)
				found = true
			end
		end
	end

	if not found then
		local cf, sz = model:GetBoundingBox()
		return cf.Position, sz
	end
	local center = Vector3.new((minX + maxX) * 0.5, (minY + maxY) * 0.5, (minZ + maxZ) * 0.5)
	local size = Vector3.new(math.max(0.2, maxX - minX), math.max(0.2, maxY - minY), math.max(0.2, maxZ - minZ))
	return center, size
end

local function prepareViewportTemplate(built: Model, locked: boolean?, cacheKey: string?): Model
	local toDestroy: { Instance } = {}
	for _, desc in ipairs(built:GetDescendants()) do
		if desc:IsA("BasePart") then
			if desc.Transparency >= 0.99 and desc ~= built.PrimaryPart then
				table.insert(toDestroy, desc)
			else
				desc.Anchored = true
				desc.CanCollide = false
				desc.CanTouch = false
				desc.CanQuery = false
				desc.CastShadow = false
				if locked then
					desc.Color = Color3.fromRGB(14, 16, 22)
					desc.Material = Enum.Material.SmoothPlastic
				end
			end
		elseif
			desc:IsA("JointInstance")
			or desc:IsA("WeldConstraint")
			or desc:IsA("ParticleEmitter")
			or desc:IsA("Beam")
			or desc:IsA("Trail")
			or desc:IsA("Highlight")
			or desc:IsA("PointLight")
			or desc:IsA("SurfaceLight")
			or desc:IsA("SpotLight")
			or desc:IsA("BillboardGui")
			or desc:IsA("AnimationController")
			or desc:IsA("Sound")
			or desc:IsA("Attachment")
			or desc:IsA("Sparkles")
			or desc:IsA("Fire")
			or desc:IsA("Smoke")
			or desc:IsA("BaseScript")
			or (desc:IsA("Folder") and (desc.Name == "VehicleConfig" or desc.Name == "VFX" or desc.Name == "Sounds" or desc.Name == "Attachments"))
		then
			table.insert(toDestroy, desc)
		end
	end
	for _, inst in ipairs(toDestroy) do
		if inst.Parent then
			inst:Destroy()
		end
	end
	local center, size = AnimalVisualBuilder.ComputeVisibleBounds(built, true)
	built:PivotTo(built:GetPivot() - center)
	built:SetAttribute("_ViewportCentered", true)
	built:SetAttribute("_ViewportBoundsSize", size)
	if cacheKey and cacheKey ~= "" then
		built:SetAttribute("_ViewportCacheKey", cacheKey)
	end
	return built
end

function AnimalVisualBuilder.FrameViewportCamera(
	vp: ViewportFrame,
	model: Model,
	opts: { fov: number?, yawDeg: number?, pitchDeg: number?, fill: number?, aspect: number? }?
): Camera
	local fov = if opts and opts.fov then opts.fov else 30
	local yawDeg = if opts and opts.yawDeg then opts.yawDeg else 30
	local pitchDeg = if opts and opts.pitchDeg then opts.pitchDeg else 16
	local yaw = math.rad(yawDeg)
	local pitch = math.rad(pitchDeg)
	local fill = math.clamp(if opts and opts.fill then opts.fill else 0.94, 0.4, 0.98)

	-- Viewport aspect ratio (width / height) for exact perspective fitting
	local aspect = 1.0
	if opts and opts.aspect and opts.aspect > 0.2 then
		aspect = math.clamp(opts.aspect, 0.45, 2.4)
	else
		local absSz = vp.AbsoluteSize
		if absSz.X > 2 and absSz.Y > 2 then
			aspect = math.clamp(absSz.X / absSz.Y, 0.45, 2.4)
		else
			local parentObj = vp.Parent
			if parentObj and parentObj:IsA("GuiObject") then
				local pSz = parentObj.AbsoluteSize
				if pSz.X > 2 and pSz.Y > 2 then
					aspect = math.clamp(pSz.X / pSz.Y, 0.45, 2.4)
				end
			end
		end
	end

	-- O(1) fast path: reuse exact precomputed tight-fit Camera CFrame for cached viewport templates
	local modelCacheKey = model:GetAttribute("_ViewportCacheKey")
	local camCacheKey: string? = nil
	if type(modelCacheKey) == "string" and modelCacheKey ~= "" then
		camCacheKey = string.format(
			"%s|%d|%d|%d|%d|%d",
			modelCacheKey,
			math.round(fov * 10),
			math.round(yawDeg * 10),
			math.round(pitchDeg * 10),
			math.round(fill * 100),
			math.round(aspect * 100)
		)
		local cachedCF = viewportCameraCache[camCacheKey :: string]
		if cachedCF then
			local cam = Instance.new("Camera")
			cam.FieldOfView = fov
			cam.CFrame = cachedCF
			cam.Parent = vp
			vp.CurrentCamera = cam
			return cam
		end
	end

	-- Camera looks toward model from front-right 3/4 hero angle (-Z is front of all VoxelPets)
	local dir = Vector3.new(math.sin(yaw) * math.cos(pitch), math.sin(pitch), -math.cos(yaw) * math.cos(pitch)).Unit
	local testCamCF = CFrame.lookAt(dir * 10, Vector3.zero)
	local rightV = testCamCF.RightVector
	local upV = testCamCF.UpVector

	-- Pass 1: collect exact tight camera-space extents across every visible oriented BasePart
	-- (Eliminates inflated empty AABB corners around winged dragons/pegasus & centers silhouette truly)
	local partsP: { Vector3 } = {}
	local partsAx: { Vector3 } = {}
	local partsAy: { Vector3 } = {}
	local partsAz: { Vector3 } = {}
	local partCount = 0

	local minU, maxU = math.huge, -math.huge
	local minV, maxV = math.huge, -math.huge
	local minW, maxW = math.huge, -math.huge

	local function collectParts(ignoreFloating: boolean)
		for _, desc in ipairs(model:GetDescendants()) do
			if desc:IsA("BasePart") and desc.Transparency < 0.95 then
				if not (ignoreFloating and desc:GetAttribute("AllowFloating") == true) then
					local cf = desc.CFrame
					local half = desc.Size * 0.5
					local p = cf.Position
					local ax = cf.RightVector * half.X
					local ay = cf.UpVector * half.Y
					local az = cf.LookVector * half.Z

					local cu = p:Dot(rightV)
					local cv = p:Dot(upV)
					local cw = p:Dot(dir)
					local eu = math.abs(ax:Dot(rightV)) + math.abs(ay:Dot(rightV)) + math.abs(az:Dot(rightV))
					local ev = math.abs(ax:Dot(upV)) + math.abs(ay:Dot(upV)) + math.abs(az:Dot(upV))
					local ew = math.abs(ax:Dot(dir)) + math.abs(ay:Dot(dir)) + math.abs(az:Dot(dir))

					if cu - eu < minU then minU = cu - eu end
					if cu + eu > maxU then maxU = cu + eu end
					if cv - ev < minV then minV = cv - ev end
					if cv + ev > maxV then maxV = cv + ev end
					if cw - ew < minW then minW = cw - ew end
					if cw + ew > maxW then maxW = cw + ew end

					partCount += 1
					partsP[partCount] = p
					partsAx[partCount] = ax
					partsAy[partCount] = ay
					partsAz[partCount] = az
				end
			end
		end
	end

	collectParts(true)
	if partCount == 0 then
		collectParts(false)
	end

	local tanHalfV = math.tan(math.rad(fov * 0.5)) * fill
	local tanHalfH = tanHalfV * aspect
	local target = Vector3.zero
	local dist = 6.0

	if partCount > 0 then
		local midU = (minU + maxU) * 0.5
		local midV = (minV + maxV) * 0.5
		local midW = (minW + maxW) * 0.5
		target = rightV * midU + upV * midV + dir * midW

		-- Pass 2: exact perspective-tight camera distance over all 8 oriented corners of every visible part
		-- Guarantees zero edge clipping while maximizing thumbnail silhouette size!
		local maxDist = 0.6
		for i = 1, partCount do
			local rp = partsP[i] - target
			local ax = partsAx[i]
			local ay = partsAy[i]
			local az = partsAz[i]

			local ru = rp:Dot(rightV)
			local rv = rp:Dot(upV)
			local rw = rp:Dot(dir)
			local xu = ax:Dot(rightV)
			local xv = ax:Dot(upV)
			local xw = ax:Dot(dir)
			local yu = ay:Dot(rightV)
			local yv = ay:Dot(upV)
			local yw = ay:Dot(dir)
			local zu = az:Dot(rightV)
			local zv = az:Dot(upV)
			local zw = az:Dot(dir)

			for sx = -1, 1, 2 do
				local ux = ru + sx * xu
				local vx = rv + sx * xv
				local wx = rw + sx * xw
				for sy = -1, 1, 2 do
					local uxy = ux + sy * yu
					local vxy = vx + sy * yv
					local wxy = wx + sy * yw
					for sz = -1, 1, 2 do
						local cu = math.abs(uxy + sz * zu)
						local cv = math.abs(vxy + sz * zv)
						local cw = wxy + sz * zw
						local reqD = cw + math.max(cu / tanHalfH, cv / tanHalfV)
						if reqD > maxDist then
							maxDist = reqD
						end
						if cw + 0.35 > maxDist then
							maxDist = cw + 0.35
						end
					end
				end
			end
		end
		dist = maxDist
	else
		local center, size = AnimalVisualBuilder.ComputeVisibleBounds(model, true)
		target = center
		local radius = math.max(size.X, size.Y, size.Z, 0.5) * 0.5
		dist = radius / math.min(tanHalfH, tanHalfV) + radius * 0.5
	end

	local camCF = CFrame.lookAt(target + dir * dist, target)
	if camCacheKey then
		cacheCameraBounded(camCacheKey, camCF)
	end

	local cam = Instance.new("Camera")
	cam.FieldOfView = fov
	cam.CFrame = camCF
	cam.Parent = vp
	vp.CurrentCamera = cam
	return cam
end

function AnimalVisualBuilder.BuildViewportAnimalClone(speciesId: string, mutation: Types.AnimalMutation?, locked: boolean?): Model
	local spec = AnimalConfig.GetById(speciesId) or AnimalConfig.ALL[1]
	local isLocked = (locked == true)
	local mut: Types.AnimalMutation = if isLocked then "None" else ((mutation or "None") :: Types.AnimalMutation)
	local key = if isLocked then (spec.id .. "|LOCKED") else (spec.id .. "|" .. tostring(mut))
	local tpl = viewportAnimalTemplates[key]
	if not tpl then
		local built = AnimalVisualBuilder.BuildAnimalModel(spec.id, 1.0, mut, true)
		tpl = prepareViewportTemplate(built, isLocked, "Animal:" .. key)
		cacheTemplateBounded(viewportAnimalTemplates, viewportAnimalOrder, MAX_VIEWPORT_ANIMAL_TEMPLATES, key, tpl)
	end
	return tpl:Clone()
end

function AnimalVisualBuilder.BuildViewportCrateClone(rarity: Types.AnimalRarity, biomeId: string, variantIndex: number?): Model
	local bId = biomeId or "PineWoods"
	local vIdx = variantIndex or 1
	local key = tostring(rarity) .. "|" .. bId .. "|" .. tostring(vIdx)
	local tpl = viewportCrateTemplates[key]
	if not tpl then
		local built = VoxelCrateBuilder.Build(rarity, bId, 1.0, {
			isBuried = false,
			canCollide = false,
			showBeacon = false,
			variant = vIdx,
			lowDetail = true,
			iconMode = true,
		})
		tpl = prepareViewportTemplate(built, false, "Crate:" .. key)
		cacheTemplateBounded(viewportCrateTemplates, viewportCrateOrder, MAX_VIEWPORT_CRATE_TEMPLATES, key, tpl)
	end
	return tpl:Clone()
end

function AnimalVisualBuilder.IsVehicleViewportReady(def: Types.VehicleDefinition): boolean
	if viewportVehicleTemplates[def.id] ~= nil then
		return true
	end
	local prefabName = BLENDER_VEHICLE_PREFAB_BY_KEY[def.id] or (if def.modelStyle then BLENDER_VEHICLE_PREFAB_BY_KEY[def.modelStyle] else nil)
	if not prefabName then
		return true
	end
	local prefabs = ReplicatedStorage:FindFirstChild("Prefabs")
	local replicated = if prefabs then prefabs:FindFirstChild(prefabName) else nil
	return replicated ~= nil and replicated:IsA("Model") and replicated:GetAttribute("BuiltInLiveSession") == true
end

function AnimalVisualBuilder.BuildViewportVehicleClone(def: Types.VehicleDefinition): Model
	local id = def.id
	local cached = viewportVehicleTemplates[id]
	if cached then
		return cached:Clone()
	end
	while viewportVehicleBuilding[id] do
		task.wait(0.03)
		local ready = viewportVehicleTemplates[id]
		if ready then
			return ready:Clone()
		end
	end

	viewportVehicleBuilding[id] = true
	local ok, built = pcall(function()
		return AnimalVisualBuilder.BuildVehicleModel(def, 1.0, { forViewport = true, lowVFX = true })
	end)
	if not ok or not built then
		viewportVehicleBuilding[id] = nil
		return AnimalVisualBuilder.BuildVehicleModel(def, 1.0, { forViewport = true, lowVFX = true })
	end

	local isBlenderStyle = (BLENDER_VEHICLE_PREFAB_BY_KEY[id] ~= nil)
		or (def.modelStyle ~= nil and BLENDER_VEHICLE_PREFAB_BY_KEY[def.modelStyle] ~= nil)
	local cacheKey = "Vehicle:" .. id
	local prepped = prepareViewportTemplate(built, false, if (not isBlenderStyle or built:GetAttribute("IsBlenderMesh") == true) then cacheKey else nil)
	if not isBlenderStyle or prepped:GetAttribute("IsBlenderMesh") == true then
		viewportVehicleTemplates[id] = prepped
		viewportVehicleBuilding[id] = nil
		return prepped:Clone()
	end
	viewportVehicleBuilding[id] = nil
	return prepped
end

function AnimalVisualBuilder.BuildViewportLassoClone(lassoOrColor: any): Model
	local key = if type(lassoOrColor) == "table" and type(lassoOrColor.id) == "string" then lassoOrColor.id else nil
	if key then
		local cached = viewportLassoTemplates[key]
		if cached then
			return cached:Clone()
		end
		local built = VoxelLassoBuilder.Build(lassoOrColor, 1.2, true)
		local prepped = prepareViewportTemplate(built, false, "Lasso:" .. key)
		viewportLassoTemplates[key] = prepped
		return prepped:Clone()
	end
	local built = VoxelLassoBuilder.Build(lassoOrColor, 1.2, true)
	return prepareViewportTemplate(built, false, nil)
end

local BIOME_CRATE_VARIANTS: { [string]: { string } } = {
	PineWoods = { "Pine Crate", "Timber Chest", "Forest Relic" },
	MangroveSwamp = { "Bamboo Cage", "Mire Chest", "Lotus Pod" },
	SavannaCamp = { "Safari Crate", "Bone Trunk", "Sun Totem" },
	AlpinePeaks = { "Frost Chest", "Glacier Vault", "Crystal Pod" },
	VolcanicJungle = { "Basalt Coffer", "Magma Vault", "Obsidian Pod" },
}

function AnimalVisualBuilder.GetCrateVariantInfo(biomeId: string, rarity: Types.AnimalRarity?, variantIndex: number?): (string, number)
	if rarity then
		local title = VoxelCrateBuilder.GetTitle(rarity)
		if title then
			return title, 1
		end
	end
	local list = BIOME_CRATE_VARIANTS[biomeId] or BIOME_CRATE_VARIANTS.PineWoods
	local idx = ((math.max(1, math.floor(variantIndex or 1)) - 1) % #list) + 1
	return list[idx], idx
end

function AnimalVisualBuilder.BuildCrateModel(
	rarity: Types.AnimalRarity,
	biomeId: string,
	sizeScale: number?,
	opts: { isBuried: boolean?, canCollide: boolean?, showBeacon: boolean?, variant: number?, lowDetail: boolean? }?
): Model
	local sc = math.clamp(sizeScale or 1.0, 0.3, 4.0)
	local bId = biomeId or "PineWoods"
	local isBuried = if opts and opts.isBuried ~= nil then opts.isBuried else false
	local canCollide = if opts and opts.canCollide ~= nil then opts.canCollide else false
	local showBeacon = if opts and opts.showBeacon ~= nil then opts.showBeacon else isBuried
	local variant = if opts and opts.variant ~= nil then opts.variant else 1
	local lowDetail = if opts and opts.lowDetail ~= nil then opts.lowDetail else false

	-- Quantize scale to 0.10 steps + omit unused variant from cache key (VoxelCrateBuilder geometry is variant-invariant -> 3x fewer templates!)
	local scKey = math.round(sc * 10)
	local key = string.format(
		"%s|%s|%d|%d|%d|%d",
		tostring(rarity),
		bId,
		if isBuried then 1 else 0,
		if showBeacon then 1 else 0,
		if lowDetail then 1 else 0,
		scKey
	)
	local tpl = worldCrateTemplates[key]
	if not tpl then
		tpl = VoxelCrateBuilder.Build(rarity, bId, scKey / 10, {
			isBuried = isBuried,
			canCollide = false,
			showBeacon = showBeacon,
			variant = 1,
			lowDetail = lowDetail,
		})
		cacheTemplateBounded(worldCrateTemplates, worldCrateOrder, MAX_WORLD_CRATE_TEMPLATES, key, tpl)
	end

	local cloned = tpl:Clone()
	cloned:SetAttribute("CrateVariant", variant)
	if canCollide and cloned.PrimaryPart then
		cloned.PrimaryPart.CanCollide = true
	end
	return cloned
end

function AnimalVisualBuilder.BuildBuriedCrate(rarity: Types.AnimalRarity, biomeId: string, sizeScale: number?, variantIndex: number?): Model
	return AnimalVisualBuilder.BuildCrateModel(rarity, biomeId, sizeScale, {
		isBuried = true,
		canCollide = false,
		showBeacon = true,
		variant = variantIndex,
	})
end

function AnimalVisualBuilder.BuildVehicleModel(
	def: Types.VehicleDefinition,
	scaleFactor: number?,
	opts: { forViewport: boolean?, lowVFX: boolean? }?
): Model
	local sc = scaleFactor or 1.0
	if def.id == "RallySport" or def.modelStyle == "RallySport" then
		local forVp = if opts and opts.forViewport ~= nil then opts.forViewport else true
		local lowVfx = if opts and opts.lowVFX == true then true else false
		return require(script.Parent.RallySportBuilder).Build(def, sc, {
			forViewport = forVp,
			lowVFX = lowVfx,
		})
	end
	if def.id == "CyberSpeedster" or def.modelStyle == "CyberSpeedster" then
		local forVp = if opts and opts.forViewport ~= nil then opts.forViewport else true
		local lowVfx = if opts and opts.lowVFX == true then true else false
		return require(script.Parent.CyberSpeedsterBuilder).Build(def, sc, {
			forViewport = forVp,
			lowVFX = lowVfx,
		})
	end
	if def.id == "ThunderRacer" or def.modelStyle == "ThunderRacer" then
		local forVp = if opts and opts.forViewport ~= nil then opts.forViewport else true
		local lowVfx = if opts and opts.lowVFX == true then true else false
		return require(script.Parent.ThunderRacerBuilder).Build(def, sc, {
			forViewport = forVp,
			lowVFX = lowVfx,
		})
	end
	if def.id == "InfernoBeast" or def.modelStyle == "InfernoBeast" then
		local forVp = if opts and opts.forViewport ~= nil then opts.forViewport else true
		local lowVfx = if opts and opts.lowVFX == true then true else false
		return require(script.Parent.InfernoBeastBuilder).Build(def, sc, {
			forViewport = forVp,
			lowVFX = lowVfx,
		})
	end
	if def.id == "CosmicNebula" or def.modelStyle == "CosmicNebula" then
		local forVp = if opts and opts.forViewport ~= nil then opts.forViewport else true
		local lowVfx = if opts and opts.lowVFX == true then true else false
		return require(script.Parent.CosmicNebulaBuilder).Build(def, sc, {
			forViewport = forVp,
			lowVFX = lowVfx,
		})
	end
	if def.id == "DivineSeraph" or def.modelStyle == "DivineSeraph" then
		local forVp = if opts and opts.forViewport ~= nil then opts.forViewport else true
		local lowVfx = if opts and opts.lowVFX == true then true else false
		return require(script.Parent.DivineSeraphBuilder).Build(def, sc, {
			forViewport = forVp,
			lowVFX = lowVfx,
		})
	end
	if def.id == "PrimordialVoidDragon" or def.modelStyle == "PrimordialVoidDragon" then
		local forVp = if opts and opts.forViewport ~= nil then opts.forViewport else true
		local lowVfx = if opts and opts.lowVFX == true then true else false
		return PrimordialVehicleBuilder.Build(sc, {
			forViewport = forVp,
			lowVFX = lowVfx,
		})
	end
	local ca = ReplicatedStorage:FindFirstChild("CuratedAssets")
	local tpl = if ca then ca:FindFirstChild("Hero_SafariATV") else nil
	if tpl and tpl:IsA("Model") then
		local m = tpl:Clone()
		m.Name = "VehicleVisual_" .. def.id
		if sc ~= 1.0 then
			pcall(function()
				m:ScaleTo(m:GetScale() * sc)
			end)
		end
		for _, d in ipairs(m:GetDescendants()) do
			if d:IsA("BasePart") then
				d.Anchored = true
				d.CanCollide = false
				d.CanQuery = false
				d.CanTouch = false
				if def.tier > 1 then
					if d.Name == "frame_geom" then
						if d:IsA("MeshPart") then
							d.TextureID = ""
						end
						d.Color = def.primaryColor
					elseif d.Name == "front fork_geom" or d.Name == "handlebars_geom" then
						d.Color = def.accentColor
					end
				end
			elseif d:IsA("BaseScript") then
				d:Destroy()
			end
		end
		if not m.PrimaryPart then
			local firstPart = m:FindFirstChildWhichIsA("BasePart", true)
			if firstPart then
				m.PrimaryPart = firstPart
			end
		end
		return m
	end

	local m = Instance.new("Model")
	m.Name = "VehicleVisual_" .. def.id
	local body = makeBox("Body", Vector3.new(3.6 * sc, 1.4 * sc, 5.2 * sc), CFrame.new(), def.primaryColor, Enum.Material.SmoothPlastic, m)
	m.PrimaryPart = body
	makeBox("Accent", Vector3.new(2.8 * sc, 0.8 * sc, 2.2 * sc), CFrame.new(0, 1.0 * sc, 0.4 * sc), def.accentColor, Enum.Material.Neon, m)
	return m
end

function AnimalVisualBuilder.GetModelVerticalBounds(model: Model): (number, number)
	local pivY = model:GetPivot().Position.Y
	local minY = math.huge
	local maxY = -math.huge
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") and d.Transparency < 1 then
			local b = d.Position.Y - d.Size.Y * 0.5
			local t = d.Position.Y + d.Size.Y * 0.5
			if b < minY then minY = b end
			if t > maxY then maxY = t end
		end
	end
	if minY == math.huge then
		local cf, sz = model:GetBoundingBox()
		return (cf.Position.Y - sz.Y * 0.5) - pivY, (cf.Position.Y + sz.Y * 0.5) - pivY
	end
	return minY - pivY, maxY - pivY
end

local function getTransformedPartBounds(partCF: CFrame, sz: Vector3): (number, number, number, number, number, number)
	local hx, hy, hz = sz.X * 0.5, sz.Y * 0.5, sz.Z * 0.5
	local minX, maxX = math.huge, -math.huge
	local minY, maxY = math.huge, -math.huge
	local minZ, maxZ = math.huge, -math.huge
	for sx = -1, 1, 2 do
		for sy = -1, 1, 2 do
			for szSign = -1, 1, 2 do
				local pt = partCF:PointToWorldSpace(Vector3.new(sx * hx, sy * hy, szSign * hz))
				if pt.X < minX then minX = pt.X end
				if pt.X > maxX then maxX = pt.X end
				if pt.Y < minY then minY = pt.Y end
				if pt.Y > maxY then maxY = pt.Y end
				if pt.Z < minZ then minZ = pt.Z end
				if pt.Z > maxZ then maxZ = pt.Z end
			end
		end
	end
	return minX, maxX, minY, maxY, minZ, maxZ
end

local EXCLUDED_BONE_CLUSTERS: { [string]: boolean } = {
	WingL = true,
	WingR = true,
	WingTipL = true,
	WingTipR = true,
	Head = true,
	Neck = true,
	Tail1 = true,
	Tail2 = true,
	Tail3 = true,
	EarL = true,
	EarR = true,
	Jaw = true,
}

function AnimalVisualBuilder.AttachMountAnchor(model: Model, isFlying: boolean?): (Attachment, number, number)
	model:PivotTo(CFrame.identity)
	local restMinY, _ = AnimalVisualBuilder.GetModelVerticalBounds(model)

	local torsoInst = model:FindFirstChild("Torso")
	if model:GetAttribute("VoxelRig") == true and torsoInst and torsoInst:IsA("BasePart") then
		local root = model.PrimaryPart
		local torso = torsoInst :: BasePart
		local s = math.max(0.42, tonumber(model:GetAttribute("SizeRatio")) or 1.0)
		local torsoRestCF = torso.CFrame
		local rootRestCF = if root then root.CFrame else CFrame.identity

		VoxelPets.StepRig(model, if isFlying then "Fly" else "Idle", 0, 0)

		local rootJoint = if root then root:FindFirstChild("RootJoint") else nil
		local torsoPoseCF = if rootJoint and rootJoint:IsA("Motor6D")
			then (rootRestCF * rootJoint.C0 * rootJoint.C1:Inverse())
			else torsoRestCF

		local customOffset = model:GetAttribute("CustomMountLocalOffset")
		if typeof(customOffset) == "Vector3" then
			local modelScale = model:GetScale()
			local localAnchorPos = (customOffset :: Vector3) * modelScale
			local posedAnchorWorld = torsoPoseCF:PointToWorldSpace(localAnchorPos)

			local existing = torso:FindFirstChild("MountAnchor")
			if existing then
				existing:Destroy()
			end
			local mountAnchor = Instance.new("Attachment")
			mountAnchor.Name = "MountAnchor"
			mountAnchor.CFrame = CFrame.new(localAnchorPos)
			mountAnchor.Parent = torso

			local anchorHeightAboveFeet = math.max(1.0, posedAnchorWorld.Y - restMinY)
			if not isFlying then
				VoxelPets.ResetRig(model)
			end
			model:SetAttribute("MountAnchorHeight", anchorHeightAboveFeet)
			return mountAnchor, anchorHeightAboveFeet, restMinY
		end

		local candidateParts: { BasePart } = {}
		local fallbackParts: { BasePart } = {}
		for _, d in ipairs(model:GetDescendants()) do
			if d:IsA("BasePart") and d.Transparency < 1 and d ~= root and d ~= torso then
				local bc = d:GetAttribute("BoneCluster")
				if bc == "Torso" then
					table.insert(candidateParts, d)
				elseif bc == nil or not EXCLUDED_BONE_CLUSTERS[tostring(bc)] then
					if not string.find(d.Name, "Wing", 1, true) and not string.find(d.Name, "Tail", 1, true) then
						table.insert(fallbackParts, d)
					end
				end
			end
		end
		if #candidateParts == 0 then
			candidateParts = fallbackParts
		end
		if #candidateParts == 0 then
			table.insert(candidateParts, torso)
		end

		local corePart = candidateParts[1]
		local maxVol = -1
		for _, p in ipairs(candidateParts) do
			local vol = p.Size.X * p.Size.Y * p.Size.Z
			if vol > maxVol then
				maxVol = vol
				corePart = p
			end
		end
		local coreRestRel = torsoRestCF:ToObjectSpace(corePart.CFrame)
		local coreLocalMinX, coreLocalMaxX, _, coreLocalMaxY, coreLocalMinZ, coreLocalMaxZ = getTransformedPartBounds(coreRestRel, corePart.Size)
		local coreSizeZ = math.max(0.5 * s, coreLocalMaxZ - coreLocalMinZ)
		local coreVol = math.max(0.01, maxVol)

		type PosedBound = {
			minX: number,
			maxX: number,
			minY: number,
			maxY: number,
			minZ: number,
			maxZ: number,
			centerZ: number,
			vol: number,
		}
		local retained: { PosedBound } = {}
		local zVolSum = 0
		local volSum = 0
		local globalMaxY = -math.huge

		for _, p in ipairs(candidateParts) do
			local restRel = torsoRestCF:ToObjectSpace(p.CFrame)
			local _, _, localMinY, localMaxY, _, _ = getTransformedPartBounds(restRel, p.Size)
			local vol = math.max(0.01, p.Size.X * p.Size.Y * p.Size.Z)
			local isCrestHaloOrSpire = (localMinY > coreLocalMaxY + 0.25 * s)
				or (localMaxY > coreLocalMaxY + 0.45 * s and vol < 0.45 * coreVol)
			if not isCrestHaloOrSpire then
				local poseCF = torsoPoseCF * restRel
				local minX, maxX, minY, maxY, minZ, maxZ = getTransformedPartBounds(poseCF, p.Size)
				local centerZ = (minZ + maxZ) * 0.5
				table.insert(retained, {
					minX = minX,
					maxX = maxX,
					minY = minY,
					maxY = maxY,
					minZ = minZ,
					maxZ = maxZ,
					centerZ = centerZ,
					vol = vol,
				})
				zVolSum += centerZ * vol
				volSum += vol
				if maxY > globalMaxY then
					globalMaxY = maxY
				end
			end
		end

		local saddleZ = if volSum > 0 then (zVolSum / volSum) else torsoPoseCF.Position.Z
		local maxBackY = -math.huge
		local spanZ = math.max(0.45 * s, coreSizeZ * 0.42)
		local spanX = math.max(0.45 * s, (coreLocalMaxX - coreLocalMinX) * 0.50)
		for _, rb in ipairs(retained) do
			if rb.maxZ >= (saddleZ - spanZ) and rb.minZ <= (saddleZ + spanZ) and rb.maxX >= -spanX and rb.minX <= spanX then
				if rb.maxY > maxBackY then
					maxBackY = rb.maxY
				end
			end
		end
		if maxBackY == -math.huge then
			maxBackY = if globalMaxY ~= -math.huge then globalMaxY else torsoPoseCF.Position.Y
		end

		local clearance = math.clamp(0.16 * s, 0.14, 0.35)
		local posedAnchorWorld = Vector3.new(0, maxBackY + clearance, saddleZ)
		local localAnchorPos = torsoPoseCF:PointToObjectSpace(posedAnchorWorld)

		local existing = torso:FindFirstChild("MountAnchor")
		if existing then
			existing:Destroy()
		end
		local mountAnchor = Instance.new("Attachment")
		mountAnchor.Name = "MountAnchor"
		mountAnchor.CFrame = CFrame.new(localAnchorPos)
		mountAnchor.Parent = torso

		local anchorHeightAboveFeet = math.max(1.0, posedAnchorWorld.Y - restMinY)
		if not isFlying then
			VoxelPets.ResetRig(model)
		end
		model:SetAttribute("MountAnchorHeight", anchorHeightAboveFeet)
		return mountAnchor, anchorHeightAboveFeet, restMinY
	end

	-- Legacy non-VoxelRig model fallback
	local anchorPart = (model:FindFirstChild("Body") or model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart", true)) :: BasePart
	local zVolSum = 0
	local volSum = 0
	type LegacyBound = { minY: number, maxY: number, minZ: number, maxZ: number }
	local legacyBounds: { LegacyBound } = {}
	local LEGACY_EXCLUDED_PATTERNS = {
		"Wing", "Tail", "Horn", "Antler", "Ear", "Halo", "Crest",
		"Head", "Neck", "Snout", "Muzzle", "Eye", "Jaw", "Beak",
		"Leg", "Paw", "Foot", "Orbit", "Bloom", "Fracture", "Parasite", "Monster",
	}
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") and d.Transparency < 1 and d:GetAttribute("MutationPart") ~= true and d:GetAttribute("OrbitRing") ~= true then
			local n = d.Name
			local excluded = false
			for _, pat in ipairs(LEGACY_EXCLUDED_PATTERNS) do
				if string.find(n, pat, 1, true) then
					excluded = true
					break
				end
			end
			if not excluded then
				local _, _, minY, maxY, minZ, maxZ = getTransformedPartBounds(d.CFrame, d.Size)
				local vol = math.max(0.01, d.Size.X * d.Size.Y * d.Size.Z)
				zVolSum += ((minZ + maxZ) * 0.5) * vol
				volSum += vol
				table.insert(legacyBounds, { minY = minY, maxY = maxY, minZ = minZ, maxZ = maxZ })
			end
		end
	end

	local saddleZ = if volSum > 0 then (zVolSum / volSum) else anchorPart.Position.Z
	local maxBodyTopY = -math.huge
	for _, lb in ipairs(legacyBounds) do
		if lb.maxZ >= (saddleZ - 1.2) and lb.minZ <= (saddleZ + 1.2) then
			if lb.maxY > maxBodyTopY then
				maxBodyTopY = lb.maxY
			end
		end
	end
	if maxBodyTopY == -math.huge then
		for _, lb in ipairs(legacyBounds) do
			if lb.maxY > maxBodyTopY then
				maxBodyTopY = lb.maxY
			end
		end
	end
	if maxBodyTopY == -math.huge then
		maxBodyTopY = anchorPart.Position.Y + anchorPart.Size.Y * 0.5
	end

	local anchorWorld = Vector3.new(0, maxBodyTopY + 0.18, saddleZ)
	local existing = anchorPart:FindFirstChild("MountAnchor")
	if existing then
		existing:Destroy()
	end
	local mountAnchor = Instance.new("Attachment")
	mountAnchor.Name = "MountAnchor"
	mountAnchor.CFrame = CFrame.new(anchorPart.CFrame:PointToObjectSpace(anchorWorld))
	mountAnchor.Parent = anchorPart

	local anchorHeightAboveFeet = math.max(1.0, anchorWorld.Y - restMinY)
	model:SetAttribute("MountAnchorHeight", anchorHeightAboveFeet)
	return mountAnchor, anchorHeightAboveFeet, restMinY
end

function AnimalVisualBuilder.BuildLassoModel(lassoOrColor: any, scaleFactor: number?, lowVFX: boolean?): Model
	return VoxelLassoBuilder.Build(lassoOrColor, scaleFactor, lowVFX)
end

-- Stylized Running Silhouette + Sweeping Cape Ribbon for Trails Shop ViewportFrame (Image 6 style)
function AnimalVisualBuilder.BuildTrailRunnerPreview(colorPrimary: Color3, colorSecondary: Color3, isRainbow: boolean?): Model
	local m = Instance.new("Model")
	m.Name = "TrailRunnerPreview"
	local leanCF = CFrame.new(0, 0.3, 0) * CFrame.Angles(math.rad(-14), math.rad(16), math.rad(-6))
	local torso = makeBox("Torso", Vector3.new(1.5, 1.85, 0.85), leanCF, colorPrimary, Enum.Material.Neon, m)
	m.PrimaryPart = torso

	makeBox("Head", Vector3.new(1.05, 1.05, 1.05), leanCF * CFrame.new(0, 1.55, -0.08), colorPrimary:Lerp(Color3.new(1, 1, 1), 0.25), Enum.Material.Neon, m)
	makeBox("ArmL", Vector3.new(0.55, 1.55, 0.55), leanCF * CFrame.new(-1.1, 0.15, -0.35) * CFrame.Angles(math.rad(-42), 0, math.rad(10)), colorPrimary, Enum.Material.SmoothPlastic, m)
	makeBox("ArmR", Vector3.new(0.55, 1.55, 0.55), leanCF * CFrame.new(1.1, -0.1, 0.38) * CFrame.Angles(math.rad(48), 0, math.rad(-10)), colorSecondary, Enum.Material.Neon, m)
	makeBox("LegL", Vector3.new(0.62, 1.65, 0.62), leanCF * CFrame.new(-0.42, -1.65, -0.45) * CFrame.Angles(math.rad(-35), 0, 0), colorSecondary, Enum.Material.SmoothPlastic, m)
	makeBox("LegR", Vector3.new(0.62, 1.65, 0.62), leanCF * CFrame.new(0.42, -1.55, 0.52) * CFrame.Angles(math.rad(42), 0, 0), colorPrimary, Enum.Material.Neon, m)

	-- Sweeping Cape Trail Ribbon fanning backwards behind shoulders
	for idx = 1, 4 do
		local t = idx / 4
		local col = if isRainbow then Color3.fromHSV((idx - 1) / 4, 0.92, 1) else colorPrimary:Lerp(colorSecondary, t)
		local seg = makeBox(
			"CapeTrail_" .. idx,
			Vector3.new(1.6 + idx * 0.22, 0.16, 1.15),
			leanCF * CFrame.new(0, 0.35 - idx * 0.32, 0.8 + idx * 0.72) * CFrame.Angles(math.rad(16 - idx * 5), 0, math.rad(idx * 4)),
			col,
			Enum.Material.Neon,
			m
		)
		seg.Transparency = 0.08 * idx
	end
	return m
end

return AnimalVisualBuilder
