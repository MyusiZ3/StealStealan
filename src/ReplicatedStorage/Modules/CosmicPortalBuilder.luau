--!strict
-- Lv. 10 ("Infinity") CosmicPortal Treadmill Builder

local Util = require(script.Parent:WaitForChild("CustomTreadmillMeshUtil"))

local function addExtras(model: Model, origin: CFrame)
	-- Belt chevron arrows sitting slightly above baked belt slats (y ~ 1.59)
	Util.BuildChevronArrows(
		model,
		origin,
		1.615,
		-3.4,
		3.4,
		4,
		1.38,
		0.055,
		Color3.fromRGB(218, 72, 255),
		Color3.fromRGB(255, 208, 72)
	)

	-- Dynamic Cosmic VFX anchors
	local vfxFolder = Instance.new("Folder")
	vfxFolder.Name = "SpecialEffects"
	vfxFolder.Parent = model

	local portalAnchor = Util.MakePart({
		Name = "CosmicPortalVFX",
		Size = Vector3.new(2.2, 2.2, 0.5),
		Transparency = 1,
		CFrame = origin * CFrame.new(0, 4.6, 5.35),
		Parent = vfxFolder,
	})
	local portalLight = Instance.new("PointLight")
	portalLight.Name = "PortalLight"
	portalLight.Color = Color3.fromRGB(195, 92, 255)
	portalLight.Brightness = 1.8
	portalLight.Range = 18
	portalLight.Shadows = false
	portalLight.Parent = portalAnchor

	local cosmicSparks = Instance.new("ParticleEmitter")
	cosmicSparks.Name = "CosmicSparks"
	cosmicSparks.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 212, 92)),
		ColorSequenceKeypoint.new(0.5, Color3.fromRGB(214, 72, 255)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(115, 28, 225)),
	})
	cosmicSparks.LightEmission = 0.9
	cosmicSparks.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.14),
		NumberSequenceKeypoint.new(0.4, 0.24),
		NumberSequenceKeypoint.new(1, 0),
	})
	cosmicSparks.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.15),
		NumberSequenceKeypoint.new(1, 1),
	})
	cosmicSparks.Lifetime = NumberRange.new(0.7, 1.35)
	cosmicSparks.Rate = 16
	cosmicSparks.Speed = NumberRange.new(1.2, 3.2)
	cosmicSparks.SpreadAngle = Vector2.new(55, 55)
	cosmicSparks.Acceleration = Vector3.new(0, 2.2, 0)
	cosmicSparks.Parent = portalAnchor

	local coreAnchor = Util.MakePart({
		Name = "PrimordialCoreVFX",
		Size = Vector3.new(1.2, 1.2, 1.2),
		Transparency = 1,
		CFrame = origin * CFrame.new(0, 3.33, -5.93),
		Parent = vfxFolder,
	})
	local coreLight = Instance.new("PointLight")
	coreLight.Name = "CoreLight"
	coreLight.Color = Color3.fromRGB(228, 108, 255)
	coreLight.Brightness = 1.5
	coreLight.Range = 12
	coreLight.Shadows = false
	coreLight.Parent = coreAnchor

	local coreAura = Instance.new("ParticleEmitter")
	coreAura.Name = "CoreAura"
	coreAura.Color = ColorSequence.new(Color3.fromRGB(235, 118, 255), Color3.fromRGB(255, 206, 86))
	coreAura.LightEmission = 0.95
	coreAura.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.1),
		NumberSequenceKeypoint.new(1, 0),
	})
	coreAura.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.2),
		NumberSequenceKeypoint.new(1, 1),
	})
	coreAura.Lifetime = NumberRange.new(0.55, 1.0)
	coreAura.Rate = 12
	coreAura.Speed = NumberRange.new(0.8, 2.1)
	coreAura.SpreadAngle = Vector2.new(180, 180)
	coreAura.Parent = coreAnchor
end

return Util.CreateController({
	PrefabName = "CosmicPortalPrefab",
	GeometryModuleName = "CosmicPortalGeometry",
	FreshJsonGlobal = "_CP_FRESH_JSON",
	YLift = 0,
	Attributes = {
		Level = 10,
		Tier = "Infinity",
		VoxelTreadmill = true,
		CosmicPortal = true,
	},
	AddExtras = addExtras,
})
