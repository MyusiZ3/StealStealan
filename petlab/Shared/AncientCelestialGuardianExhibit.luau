--!strict
-- AncientCelestialGuardianExhibit.luau
-- Builds the Ancient Celestial Guardian (Primordial Dragon Pet) in PetLab_Showroom
-- with all 14 articulated Blender bones, cosmic ChestCore/Tail/Spawn VFX, and State badge.

local AssetService = game:GetService("AssetService")
local EncodingService = game:GetService("EncodingService")
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AncientCelestialGuardianExhibit = {}
AncientCelestialGuardianExhibit.Name = "AncientCelestialGuardian_Showcase"
AncientCelestialGuardianExhibit.Origin = CFrame.new(-22, 0.04, 38) * CFrame.Angles(0, math.rad(165), 0)

local liveEditableMeshes: { EditableMesh } = {}

local function resolveMaterial(bucketKey: string): Enum.Material
	if bucketKey == "Neon" then
		return Enum.Material.Neon
	end
	return Enum.Material.SmoothPlastic
end

local function buildMeshPart(bucketKey: string, payload: string, origin: CFrame, persistContent: boolean): MeshPart
	local buf = EncodingService:Base64Decode(buffer.fromstring(payload))
	local n = buffer.readu32(buf, 0)
	local edit = assert(AssetService:CreateEditableMesh())
	local ids: { [number]: number } = {}
	local rawPos: { [number]: Vector3 } = {}
	local colors: { [number]: number } = {}
	local lo = Vector3.one * math.huge
	local hi = -Vector3.one * math.huge

	for i = 0, n - 1 do
		local at = 4 + 6 * i
		local v = Vector3.new(
			buffer.readi16(buf, at),
			buffer.readi16(buf, at + 2),
			buffer.readi16(buf, at + 4)
		) / 1000
		lo = lo:Min(v)
		hi = hi:Max(v)
		rawPos[i] = v
		ids[i] = edit:AddVertex(v)
	end

	local center = (lo + hi) * 0.5
	for i = 0, n - 1 do
		edit:SetPosition(ids[i], rawPos[i] - center)
	end

	local totalLen = buffer.len(buf)
	for at = 4 + 6 * n, totalLen - 9, 9 do
		local i0 = buffer.readu16(buf, at)
		local i1 = buffer.readu16(buf, at + 2)
		local i2 = buffer.readu16(buf, at + 4)
		local v0, v1, v2 = ids[i0], ids[i1], ids[i2]
		if v0 and v1 and v2 and v0 ~= v1 and v1 ~= v2 and v0 ~= v2 then
			local face = edit:AddTriangle(v0, v1, v2)
			local r = buffer.readu8(buf, at + 6)
			local g = buffer.readu8(buf, at + 7)
			local b = buffer.readu8(buf, at + 8)
			local key = r * 65536 + g * 256 + b
			local cid = colors[key]
			if not cid then
				cid = edit:AddColor(Color3.fromRGB(r, g, b), 1)
				colors[key] = cid
			end
			edit:SetFaceColors(face, { cid, cid, cid })
		end
	end

	local content: Content = Content.fromObject(edit)
	if persistContent then
		local res, dmContent = AssetService:CreateDataModelContentAsync(content)
		if res == Enum.CreateContentResult.Success and dmContent then
			content = dmContent
		end
	else
		local okFixed, fixed = pcall(function()
			return AssetService:CreateEditableMeshAsync(content, { FixedSize = true })
		end)
		if okFixed and fixed then
			pcall(function() edit:Destroy() end)
			edit = fixed
			content = Content.fromObject(fixed)
		end
	end

	local part = AssetService:CreateMeshPartAsync(content, {
		CollisionFidelity = Enum.CollisionFidelity.Box,
		RenderFidelity = Enum.RenderFidelity.Precise,
	})
	if persistContent then
		pcall(function() edit:Destroy() end)
	else
		table.insert(liveEditableMeshes, edit)
	end

	part.Name = bucketKey
	part.Color = Color3.new(1, 1, 1)
	part.Material = resolveMaterial(bucketKey)
	part.Reflectance = 0
	part.CastShadow = (bucketKey ~= "Neon")
	part.Anchored = true
	part.DoubleSided = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CFrame = origin * CFrame.new(center)
	return part
end

local function makePart(props: { [string]: any }): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = if props.CanCollide ~= nil then props.CanCollide else false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Size = props.Size or Vector3.new(1, 1, 1)
	p.Color = props.Color or Color3.new(1, 1, 1)
	p.Material = props.Material or Enum.Material.SmoothPlastic
	if props.Shape then p.Shape = props.Shape end
	if props.Transparency then p.Transparency = props.Transparency end
	p.Name = props.Name or "Part"
	p.CFrame = props.CFrame or CFrame.identity
	p.Parent = props.Parent
	return p
end

local function loadGeomStr(): string
	if type((_G :: any)._ACG_FRESH_JSON) == "string" and #((_G :: any)._ACG_FRESH_JSON) > 0 then
		return (_G :: any)._ACG_FRESH_JSON
	end
	local petLab = ReplicatedStorage:WaitForChild("PetLab")
	return (require :: any)(petLab:WaitForChild("AncientCelestialGuardianGeometry"))
end

function AncientCelestialGuardianExhibit.Build(originCF: CFrame?, persistContent: boolean?): Model
	local origin = originCF or AncientCelestialGuardianExhibit.Origin
	local doPersist = if persistContent ~= nil then persistContent else true
	local data = HttpService:JSONDecode(loadGeomStr())

	local model = Instance.new("Model")
	model.Name = AncientCelestialGuardianExhibit.Name
	model:SetAttribute("AncientCelestialGuardian", true)
	model:SetAttribute("AnimState", "Auto")

	local root = makePart({
		Name = "Root",
		Size = Vector3.new(1, 1, 1),
		Transparency = 1,
		CFrame = origin,
		Parent = model,
	})
	model.PrimaryPart = root
	model.WorldPivot = origin

	-- Build all 14 articulated bone assemblies
	for groupName, group in pairs(data) do
		local assembly = Instance.new("Model")
		assembly.Name = groupName
		local piv = Vector3.new(group.p[1], group.p[2], group.p[3])
		assembly.WorldPivot = origin * CFrame.new(piv)
		for bucketKey, payload in pairs(group.b) do
			local ok, part = pcall(buildMeshPart, bucketKey, payload, origin, doPersist)
			if ok and part then
				part.PivotOffset = CFrame.new((origin * CFrame.new(piv)).Position - part.Position)
				part.Parent = assembly
				if not assembly.PrimaryPart then
					assembly.PrimaryPart = part
				end
			else
				warn("[AncientCelestialGuardianExhibit] Failed bucket", groupName, bucketKey, part)
			end
		end
		assembly.Parent = model
	end

	-- Special Effects Folder (Spawn Portal, Core Pulse Light, Run Trail Particles, Floating State Plaque)
	local vfx = Instance.new("Folder")
	vfx.Name = "SpecialEffects"
	vfx.Parent = model

	-- Cosmic Spawn Portal Disc & Ring
	local portalModel = Instance.new("Model")
	portalModel.Name = "CosmicSpawnPortal"
	portalModel.Parent = vfx
	local portalDisc = makePart({
		Name = "PortalDisc",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.08, 7.6, 7.6),
		Color = Color3.fromRGB(142, 24, 232),
		Material = Enum.Material.Neon,
		Transparency = 1,
		CFrame = origin * CFrame.new(0, 0.08, 0) * CFrame.Angles(0, 0, math.pi * 0.5),
		Parent = portalModel,
	})
	portalModel.PrimaryPart = portalDisc
	portalModel.WorldPivot = origin * CFrame.new(0, 0.08, 0)

	local portalRim = makePart({
		Name = "PortalRim",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.12, 8.4, 8.4),
		Color = Color3.fromRGB(246, 178, 36),
		Material = Enum.Material.Neon,
		Transparency = 1,
		CFrame = origin * CFrame.new(0, 0.05, 0) * CFrame.Angles(0, 0, math.pi * 0.5),
		Parent = portalModel,
	})

	local spawnEmitter = Instance.new("ParticleEmitter")
	spawnEmitter.Name = "SpawnMagicBurst"
	spawnEmitter.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 208, 86)),
		ColorSequenceKeypoint.new(0.5, Color3.fromRGB(214, 56, 255)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(98, 22, 198)),
	})
	spawnEmitter.LightEmission = 0.95
	spawnEmitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.25),
		NumberSequenceKeypoint.new(0.5, 0.35),
		NumberSequenceKeypoint.new(1, 0),
	})
	spawnEmitter.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 1) })
	spawnEmitter.Lifetime = NumberRange.new(0.7, 1.3)
	spawnEmitter.Speed = NumberRange.new(2.2, 4.8)
	spawnEmitter.Rate = 0
	spawnEmitter.Parent = portalDisc

	-- Core Pulse Light & Energy Trail Emitter
	local coreAnchor = makePart({
		Name = "CoreVFXAnchor",
		Size = Vector3.new(0.8, 0.8, 0.8),
		Transparency = 1,
		CFrame = origin * CFrame.new(0, 1.62, -1.26),
		Parent = vfx,
	})
	local coreLight = Instance.new("PointLight")
	coreLight.Name = "CoreLight"
	coreLight.Color = Color3.fromRGB(218, 52, 255)
	coreLight.Brightness = 1.6
	coreLight.Range = 14
	coreLight.Parent = coreAnchor

	local corePulse = Instance.new("ParticleEmitter")
	corePulse.Name = "EnergyPulse"
	corePulse.Color = ColorSequence.new(Color3.fromRGB(228, 68, 255), Color3.fromRGB(246, 178, 36))
	corePulse.LightEmission = 0.92
	corePulse.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.14), NumberSequenceKeypoint.new(1, 0) })
	corePulse.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) })
	corePulse.Lifetime = NumberRange.new(0.5, 1.0)
	corePulse.Speed = NumberRange.new(0.8, 2.6)
	corePulse.SpreadAngle = Vector2.new(180, 180)
	corePulse.Rate = 10
	corePulse.Parent = coreAnchor

	local trailAnchor = makePart({
		Name = "RunTrailAnchor",
		Size = Vector3.new(1.6, 0.6, 0.6),
		Transparency = 1,
		CFrame = origin * CFrame.new(0, 0.7, 0.8),
		Parent = vfx,
	})
	local runTrail = Instance.new("ParticleEmitter")
	runTrail.Name = "CosmicRunTrail"
	runTrail.Color = ColorSequence.new(Color3.fromRGB(186, 42, 255), Color3.fromRGB(115, 18, 212))
	runTrail.LightEmission = 0.9
	runTrail.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 0) })
	runTrail.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) })
	runTrail.Lifetime = NumberRange.new(0.45, 0.85)
	runTrail.Speed = NumberRange.new(1.5, 3.5)
	runTrail.EmissionDirection = Enum.NormalId.Back
	runTrail.Rate = 0
	runTrail.Parent = trailAnchor

	-- Interactive Animation State Selector Sign + Billboard
	local signAnchor = makePart({
		Name = "StatePlaqueAnchor",
		Size = Vector3.new(0.6, 0.6, 0.6),
		Transparency = 1,
		CFrame = origin * CFrame.new(0, 6.2, 0),
		Parent = vfx,
	})
	local bb = Instance.new("BillboardGui")
	bb.Name = "DragonStateBillboard"
	bb.Size = UDim2.fromOffset(300, 74)
	bb.MaxDistance = 120
	bb.AlwaysOnTop = false
	bb.Parent = signAnchor

	local title = Instance.new("TextLabel")
	title.Name = "TitleLabel"
	title.Size = UDim2.new(1, 0, 0.52, 0)
	title.BackgroundTransparency = 1
	title.Font = Enum.Font.FredokaOne
	title.Text = "ANCIENT CELESTIAL GUARDIAN [PRIMORDIAL]"
	title.TextColor3 = Color3.fromRGB(246, 178, 36)
	title.TextScaled = true
	title.Parent = bb
	local st1 = Instance.new("UIStroke")
	st1.Thickness = 2.6
	st1.Color = Color3.fromRGB(16, 8, 28)
	st1.Parent = title

	local stateLbl = Instance.new("TextLabel")
	stateLbl.Name = "StateLabel"
	stateLbl.Size = UDim2.new(1, 0, 0.48, 0)
	stateLbl.Position = UDim2.fromScale(0, 0.52)
	stateLbl.BackgroundTransparency = 1
	stateLbl.Font = Enum.Font.FredokaOne
	stateLbl.Text = "STATE: IDLE (Press E to Switch)"
	stateLbl.TextColor3 = Color3.fromRGB(224, 96, 255)
	stateLbl.TextScaled = true
	stateLbl.Parent = bb
	local st2 = Instance.new("UIStroke")
	st2.Thickness = 2.4
	st2.Color = Color3.fromRGB(16, 8, 28)
	st2.Parent = stateLbl

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "CycleAnimPrompt"
	prompt.ActionText = "Cycle Animation State"
	prompt.ObjectText = "Ancient Celestial Guardian"
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 16
	prompt.Parent = coreAnchor

	return model
end

function AncientCelestialGuardianExhibit.MountClientMeshes(targetModel: Model): boolean
	if targetModel:GetAttribute("_ClientMounted") then
		return true
	end
	targetModel:SetAttribute("_ClientMounted", true)
	local fresh = AncientCelestialGuardianExhibit.Build(targetModel:GetPivot(), false)
	for _, grpName in {
		"Torso", "ChestCore", "Head", "Jaw", "Halo", "Shards",
		"Wing_L", "Wing_R", "Leg_FL", "Leg_FR", "Leg_BL", "Leg_BR", "Tail_1", "Tail_2",
	} do
		local oldG = targetModel:FindFirstChild(grpName)
		local newG = fresh:FindFirstChild(grpName)
		if newG then
			if oldG then oldG:Destroy() end
			newG.Parent = targetModel
		end
	end
	fresh:Destroy()
	return true
end

return AncientCelestialGuardianExhibit
