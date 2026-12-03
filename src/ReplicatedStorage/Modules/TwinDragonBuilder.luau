--!strict
-- Lv. 11 ("Singularity") TwinDragon Treadmill Builder

local Util = require(script.Parent:WaitForChild("CustomTreadmillMeshUtil"))

local Y_LIFT = 0.47 -- Keeps gold claws resting cleanly at Y=0 on plot surface

local function buildRoller(parentModel: Instance, name: string, centerCF: CFrame)
	local roller = Instance.new("Model")
	roller.Name = name
	roller.Parent = parentModel

	local core = Util.MakePart({
		Name = "RollerCore",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(3.65, 0.70, 0.70),
		Color = Color3.fromRGB(36, 15, 62),
		Material = Enum.Material.SmoothPlastic,
		CFrame = centerCF,
		Parent = roller,
	})
	roller.PrimaryPart = core
	roller.WorldPivot = centerCF

	-- Neon violet rotation bar so roller spin is unmistakable while running
	Util.MakePart({
		Name = "RollerGlow",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(3.72, 0.73, 0.22),
		Color = Color3.fromRGB(206, 58, 255),
		Material = Enum.Material.Neon,
		CFrame = centerCF,
		Parent = roller,
	})

	for _, side in { -1, 1 } do
		Util.MakePart({
			Name = string.format("RollerCap_%d", side),
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(0.24, 0.84, 0.84),
			Color = Color3.fromRGB(244, 174, 34),
			Material = Enum.Material.SmoothPlastic,
			CFrame = centerCF * CFrame.new(side * 1.84, 0, 0),
			Parent = roller,
		})
	end
end

local function addExtras(model: Model, origin: CFrame)
	-- Belt chevron arrows sitting cleanly above baked belt slats (1.66 + Y_LIFT)
	Util.BuildChevronArrows(
		model,
		origin,
		1.66 + Y_LIFT,
		-3.2,
		3.25,
		4,
		1.35,
		0.055,
		Color3.fromRGB(206, 58, 255),
		Color3.fromRGB(244, 174, 34)
	)

	-- Native spinning Front/Rear rollers
	local rollersFolder = Instance.new("Folder")
	rollersFolder.Name = "Rollers"
	rollersFolder.Parent = model
	buildRoller(rollersFolder, "FrontRoller", origin * CFrame.new(0, 1.43 + Y_LIFT, -4.67))
	buildRoller(rollersFolder, "RearRoller", origin * CFrame.new(0, 1.43 + Y_LIFT, 4.47))

	-- Cosmic VFX anchors (Void Core + Twin Dragon Heads)
	local vfxFolder = Instance.new("Folder")
	vfxFolder.Name = "SpecialEffects"
	vfxFolder.Parent = model

	local voidCoreAnchor = Util.MakePart({
		Name = "VoidCoreVFX",
		Size = Vector3.new(1.4, 1.8, 1.4),
		Transparency = 1,
		CFrame = origin * CFrame.new(0, 5.93 + Y_LIFT, 4.28),
		Parent = vfxFolder,
	})
	local coreLight = Instance.new("PointLight")
	coreLight.Name = "VoidCoreLight"
	coreLight.Color = Color3.fromRGB(204, 72, 255)
	coreLight.Brightness = 2.0
	coreLight.Range = 18
	coreLight.Shadows = false
	coreLight.Parent = voidCoreAnchor

	local voidSparks = Instance.new("ParticleEmitter")
	voidSparks.Name = "CosmicMagicSparks"
	voidSparks.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 196, 72)),
		ColorSequenceKeypoint.new(0.45, Color3.fromRGB(206, 58, 255)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(98, 20, 195)),
	})
	voidSparks.LightEmission = 0.92
	voidSparks.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.14),
		NumberSequenceKeypoint.new(0.5, 0.25),
		NumberSequenceKeypoint.new(1, 0),
	})
	voidSparks.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.15),
		NumberSequenceKeypoint.new(1, 1),
	})
	voidSparks.Lifetime = NumberRange.new(0.7, 1.4)
	voidSparks.Rate = 20
	voidSparks.Speed = NumberRange.new(1.1, 3.0)
	voidSparks.SpreadAngle = Vector2.new(180, 180)
	voidSparks.Acceleration = Vector3.new(0, 2.4, 0)
	voidSparks.Parent = voidCoreAnchor

	for _, side in { -1, 1 } do
		local headAnchor = Util.MakePart({
			Name = if side < 0 then "DragonHeadVFX_L" else "DragonHeadVFX_R",
			Size = Vector3.new(0.8, 0.8, 0.8),
			Transparency = 1,
			CFrame = origin * CFrame.new(side * 2.4, 2.1 + Y_LIFT, -4.7),
			Parent = vfxFolder,
		})
		local headLight = Instance.new("PointLight")
		headLight.Name = "HeadEyeLight"
		headLight.Color = Color3.fromRGB(198, 56, 255)
		headLight.Brightness = 0.85
		headLight.Range = 8
		headLight.Shadows = false
		headLight.Parent = headAnchor

		local embers = Instance.new("ParticleEmitter")
		embers.Name = "VoidEmbers"
		embers.Color = ColorSequence.new(Color3.fromRGB(206, 62, 255), Color3.fromRGB(244, 174, 34))
		embers.LightEmission = 0.9
		embers.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.12),
			NumberSequenceKeypoint.new(1, 0),
		})
		embers.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.25),
			NumberSequenceKeypoint.new(1, 1),
		})
		embers.Lifetime = NumberRange.new(0.5, 1.0)
		embers.Rate = 9
		embers.Speed = NumberRange.new(0.8, 2.0)
		embers.SpreadAngle = Vector2.new(45, 45)
		embers.Acceleration = Vector3.new(0, 1.6, 0)
		embers.Parent = headAnchor
	end
end

return Util.CreateController({
	PrefabName = "TwinDragonPrefab",
	GeometryModuleName = "TwinDragonGeometry",
	FreshJsonGlobal = "_TD_FRESH_JSON",
	YLift = Y_LIFT,
	Attributes = {
		Level = 11,
		Tier = "Singularity",
		VoxelTreadmill = true,
		TwinDragon = true,
	},
	AddExtras = addExtras,
})
