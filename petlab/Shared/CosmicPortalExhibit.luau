--!strict
-- CosmicPortalExhibit.luau
-- Builds the styled CosmicPortal showcase treadmill inside PetLab_Showroom
-- next to PrimordialFang for detailed visual inspection before gameplay integration.

local AssetService = game:GetService("AssetService")
local EncodingService = game:GetService("EncodingService")
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CosmicPortalExhibit = {}
CosmicPortalExhibit.Name = "CosmicPortal_Showcase"
CosmicPortalExhibit.Origin = CFrame.new(-66, 0.04, 30)

local function resolveMaterial(bucketKey: string): Enum.Material
	if string.sub(bucketKey, 1, 5) == "Neon_" then
		return Enum.Material.Neon
	end
	return Enum.Material.SmoothPlastic
end

local function buildMeshPart(bucketKey: string, payload: string, origin: CFrame): MeshPart
	local buf = EncodingService:Base64Decode(buffer.fromstring(payload))
	local n = buffer.readu32(buf, 0)
	local edit = assert(AssetService:CreateEditableMesh())
	local ids: { [number]: number } = {}
	local rawPos: { [number]: Vector3 } = {}
	local colors: { [number]: number } = {}
	local normals: { [number]: number } = {}
	local lo = Vector3.new(math.huge, math.huge, math.huge)
	local hi = Vector3.new(-math.huge, -math.huge, -math.huge)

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

	local center = (lo + hi) / 2
	for i = 0, n - 1 do
		edit:SetPosition(ids[i], rawPos[i] - center)
	end

	local totalLen = buffer.len(buf)
	for at = 4 + 6 * n, totalLen - 9, 9 do
		local i0 = buffer.readu16(buf, at)
		local i1 = buffer.readu16(buf, at + 2)
		local i2 = buffer.readu16(buf, at + 4)
		local face = edit:AddTriangle(ids[i0], ids[i1], ids[i2])

		local p0, p1, p2 = rawPos[i0], rawPos[i1], rawPos[i2]
		local fn = (p1 - p0):Cross(p2 - p0)
		if fn.Magnitude > 1e-6 then
			fn = fn.Unit
			local nKey = string.format("%d,%d,%d", math.round(fn.X * 100), math.round(fn.Y * 100), math.round(fn.Z * 100))
			local nid = normals[nKey]
			if not nid then
				nid = edit:AddNormal(fn)
				normals[nKey] = nid
			end
			edit:SetFaceNormals(face, { nid, nid, nid })
		end

		local r = buffer.readu8(buf, at + 6)
		local g = buffer.readu8(buf, at + 7)
		local b = buffer.readu8(buf, at + 8)
		local cKey = r * 65536 + g * 256 + b
		local cid = colors[cKey]
		if not cid then
			cid = edit:AddColor(Color3.fromRGB(r, g, b), 1)
			colors[cKey] = cid
		end
		edit:SetFaceColors(face, { cid, cid, cid })
	end

	local result, dmContent = AssetService:CreateDataModelContentAsync(Content.fromObject(edit))
	assert(result == Enum.CreateContentResult.Success, "CreateDataModelContentAsync failed: " .. tostring(result))
	local part = AssetService:CreateMeshPartAsync(dmContent, { CollisionFidelity = Enum.CollisionFidelity.Box })
	edit:Destroy()

	local isNeon = string.sub(bucketKey, 1, 5) == "Neon_"
	part.Name = bucketKey
	part.Color = Color3.new(1, 1, 1)
	part.Material = resolveMaterial(bucketKey)
	part.Reflectance = 0
	part.CastShadow = not isNeon
	part.Anchored = true
	part.DoubleSided = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CFrame = origin * CFrame.new(center)
	return part
end

local function attachVFX(model: Model, origin: CFrame)
	local vfx = Instance.new("Folder")
	vfx.Name = "SpecialEffects"
	vfx.Parent = model

	-- Portal Galaxy Light + Cosmic Dust Emitter (portal sits near local (0, 4.6, 5.35))
	local portalNode = Instance.new("Part")
	portalNode.Name = "CosmicPortalVFX"
	portalNode.Size = Vector3.new(3.2, 3.2, 0.8)
	portalNode.CFrame = origin * CFrame.new(0, 4.6, 5.35)
	portalNode.Transparency = 1
	portalNode.Anchored = true
	portalNode.CanCollide = false
	portalNode.CanQuery = false
	portalNode.CanTouch = false
	portalNode.Parent = vfx

	local portalLight = Instance.new("PointLight")
	portalLight.Name = "PortalLight"
	portalLight.Color = Color3.fromRGB(196, 86, 255)
	portalLight.Brightness = 1.6
	portalLight.Range = 18
	portalLight.Parent = portalNode

	local portalSparks = Instance.new("ParticleEmitter")
	portalSparks.Name = "CosmicSparks"
	portalSparks.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 220, 255)),
		ColorSequenceKeypoint.new(0.5, Color3.fromRGB(210, 74, 255)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 198, 70)),
	})
	portalSparks.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.22),
		NumberSequenceKeypoint.new(0.5, 0.34),
		NumberSequenceKeypoint.new(1, 0),
	})
	portalSparks.Lifetime = NumberRange.new(0.8, 1.5)
	portalSparks.Rate = 14
	portalSparks.Speed = NumberRange.new(0.8, 2.2)
	portalSparks.SpreadAngle = Vector2.new(180, 180)
	portalSparks.LightEmission = 1
	portalSparks.Parent = portalNode

	-- Front Primordial Core Light + Orbiting Sparkles (core sits near local (0, 3.3, -5.93))
	local coreNode = Instance.new("Part")
	coreNode.Name = "PrimordialCoreVFX"
	coreNode.Size = Vector3.new(1.6, 1.8, 1.6)
	coreNode.CFrame = origin * CFrame.new(0, 3.3, -5.93)
	coreNode.Transparency = 1
	coreNode.Anchored = true
	coreNode.CanCollide = false
	coreNode.CanQuery = false
	coreNode.CanTouch = false
	coreNode.Parent = vfx

	local coreLight = Instance.new("PointLight")
	coreLight.Name = "CoreLight"
	coreLight.Color = Color3.fromRGB(224, 96, 255)
	coreLight.Brightness = 1.4
	coreLight.Range = 12
	coreLight.Parent = coreNode

	local coreMist = Instance.new("ParticleEmitter")
	coreMist.Name = "CoreAura"
	coreMist.Color = ColorSequence.new(Color3.fromRGB(228, 108, 255), Color3.fromRGB(140, 48, 255))
	coreMist.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.25),
		NumberSequenceKeypoint.new(1, 0),
	})
	coreMist.Lifetime = NumberRange.new(0.6, 1.1)
	coreMist.Rate = 10
	coreMist.Speed = NumberRange.new(0.6, 1.6)
	coreMist.SpreadAngle = Vector2.new(45, 45)
	coreMist.Acceleration = Vector3.new(0, 1.8, 0)
	coreMist.LightEmission = 1
	coreMist.Parent = coreNode
end

function CosmicPortalExhibit.Build(originCF: CFrame?): Model
	local origin = originCF or CosmicPortalExhibit.Origin
	local petLab = ReplicatedStorage:WaitForChild("PetLab")
	local geomModule = petLab:WaitForChild("CosmicPortalGeometry") :: ModuleScript
	local data = HttpService:JSONDecode(require(geomModule) :: string)

	local model = Instance.new("Model")
	model.Name = CosmicPortalExhibit.Name
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	model:SetAttribute("CosmicPortal", true)

	local root = Instance.new("Part")
	root.Name = "Root"
	root.Size = Vector3.new(1, 1, 1)
	root.Transparency = 1
	root.Anchored = true
	root.CanCollide = false
	root.CanQuery = false
	root.CanTouch = false
	root.CFrame = origin
	root.Parent = model
	model.PrimaryPart = root

	for groupName, group in pairs(data) do
		local assembly = Instance.new("Model")
		assembly.Name = groupName
		local piv = group.p
		for bucketKey, payload in pairs(group.b) do
			local part = buildMeshPart(bucketKey, payload, origin)
			part.Parent = assembly
		end
		assembly.WorldPivot = origin * CFrame.new(piv[1], piv[2], piv[3])
		assembly.Parent = model
	end

	attachVFX(model, origin)
	model.WorldPivot = origin
	return model
end

return CosmicPortalExhibit
