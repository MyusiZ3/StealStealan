--!strict
-- TwinDragonExhibit.luau
-- Builds the styled TwinDragon showcase treadmill inside PetLab_Showroom
-- with mechanical Dragon Wings, Floating Void Core, scrolling Belt Arrows, and Cosmic VFX.

local AssetService = game:GetService("AssetService")
local EncodingService = game:GetService("EncodingService")
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local TwinDragonExhibit = {}
TwinDragonExhibit.Name = "TwinDragon_Showcase"
TwinDragonExhibit.Origin = CFrame.new(-50, 0.04, 30)

local function resolveMaterial(bucketKey: string): Enum.Material
	if string.sub(bucketKey, 1, 5) == "Neon_" or string.sub(bucketKey, 1, 8) == "Crystal_" then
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

	local isNeon = string.sub(bucketKey, 1, 5) == "Neon_" or string.sub(bucketKey, 1, 8) == "Crystal_"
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

local function makeScrollArrowSeg(origin: CFrame, idx: number, zc: number, startFrac: number): Model
	local seg = Instance.new("Model")
	seg.Name = "BeltSeg_" .. idx
	seg:SetAttribute("StartFrac", startFrac)
	local yTop = 1.66
	for _, s in ipairs({ -1, 1 }) do
		local frame = Instance.new("Part")
		frame.Name = "GoldWing_" .. s
		frame.Size = Vector3.new(1.32, 0.06, 0.34)
		frame.CFrame = origin * CFrame.new(s * 0.48, yTop, zc) * CFrame.Angles(0, s * math.rad(-40), 0)
		frame.Color = Color3.fromRGB(244, 174, 34)
		frame.Material = Enum.Material.SmoothPlastic
		frame.Anchored = true
		frame.CanCollide = false
		frame.CanQuery = false
		frame.CanTouch = false
		frame.Parent = seg

		local glow = Instance.new("Part")
		glow.Name = "VioletCore_" .. s
		glow.Size = Vector3.new(1.16, 0.07, 0.17)
		glow.CFrame = origin * CFrame.new(s * 0.44, yTop + 0.015, zc - 0.02) * CFrame.Angles(0, s * math.rad(-40), 0)
		glow.Color = Color3.fromRGB(206, 48, 255)
		glow.Material = Enum.Material.Neon
		glow.CastShadow = false
		glow.Anchored = true
		glow.CanCollide = false
		glow.CanQuery = false
		glow.CanTouch = false
		glow.Parent = seg
	end
	seg.WorldPivot = origin * CFrame.new(0, yTop, zc)
	return seg
end

local function attachCosmicVFX(model: Model, origin: CFrame)
	local vfx = Instance.new("Folder")
	vfx.Name = "SpecialEffects"
	vfx.Parent = model

	-- Void Core Light & Cosmic Vortex Particles (above rear wings at local (0, 5.9, 4.3))
	local coreAnchor = Instance.new("Part")
	coreAnchor.Name = "VoidCoreVFX"
	coreAnchor.Size = Vector3.new(2.2, 2.8, 2.2)
	coreAnchor.CFrame = origin * CFrame.new(0, 5.93, 4.28)
	coreAnchor.Transparency = 1
	coreAnchor.Anchored = true
	coreAnchor.CanCollide = false
	coreAnchor.CanQuery = false
	coreAnchor.CanTouch = false
	coreAnchor.Parent = vfx

	local coreLight = Instance.new("PointLight")
	coreLight.Name = "VoidCoreLight"
	coreLight.Color = Color3.fromRGB(196, 54, 255)
	coreLight.Brightness = 1.8
	coreLight.Range = 20
	coreLight.Parent = coreAnchor

	local magicSparks = Instance.new("ParticleEmitter")
	magicSparks.Name = "CosmicMagicSparks"
	magicSparks.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 224, 255)),
		ColorSequenceKeypoint.new(0.5, Color3.fromRGB(198, 52, 255)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 198, 62)),
	})
	magicSparks.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.24),
		NumberSequenceKeypoint.new(0.45, 0.36),
		NumberSequenceKeypoint.new(1, 0),
	})
	magicSparks.Lifetime = NumberRange.new(0.8, 1.5)
	magicSparks.Rate = 16
	magicSparks.Speed = NumberRange.new(1.0, 2.6)
	magicSparks.SpreadAngle = Vector2.new(180, 180)
	magicSparks.LightEmission = 1
	magicSparks.Parent = coreAnchor

	-- Twin Dragon Head Aura Emitters (front left & right heads)
	for _, side in ipairs({ -1, 1 }) do
		local headNode = Instance.new("Part")
		headNode.Name = "DragonHeadVFX_" .. (if side == 1 then "R" else "L")
		headNode.Size = Vector3.new(1.4, 1.2, 1.4)
		headNode.CFrame = origin * CFrame.new(side * 2.4, 2.1, -4.7)
		headNode.Transparency = 1
		headNode.Anchored = true
		headNode.CanCollide = false
		headNode.CanQuery = false
		headNode.CanTouch = false
		headNode.Parent = vfx

		local breath = Instance.new("ParticleEmitter")
		breath.Name = "VoidEmbers"
		breath.Color = ColorSequence.new(Color3.fromRGB(218, 72, 255), Color3.fromRGB(120, 24, 220))
		breath.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.18),
			NumberSequenceKeypoint.new(1, 0),
		})
		breath.Lifetime = NumberRange.new(0.5, 1.0)
		breath.Rate = 8
		breath.Speed = NumberRange.new(0.8, 1.8)
		breath.SpreadAngle = Vector2.new(35, 35)
		breath.Acceleration = Vector3.new(0, 2.0, 0)
		breath.LightEmission = 1
		breath.Parent = headNode
	end
end

function TwinDragonExhibit.Build(originCF: CFrame?): Model
	local origin = originCF or TwinDragonExhibit.Origin
	local petLab = ReplicatedStorage:WaitForChild("PetLab")
	local geomModule = petLab:WaitForChild("TwinDragonGeometry") :: ModuleScript
	local data = HttpService:JSONDecode(require(geomModule) :: string)

	local model = Instance.new("Model")
	model.Name = TwinDragonExhibit.Name
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	model:SetAttribute("TwinDragon", true)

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
		-- Use scrolling BeltSeg_1..4 instead of static BeltArrows mesh so belt animates smoothly!
		if groupName == "BeltArrows" then
			continue
		end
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

	-- Animated Scrolling Chevron Arrows on the belt
	local beltFolder = Instance.new("Model")
	beltFolder.Name = "BeltArrows"
	local zPositions = { -3.2, -1.05, 1.1, 3.25 }
	for i, zc in ipairs(zPositions) do
		local seg = makeScrollArrowSeg(origin, i, zc, (i - 1) / #zPositions)
		seg.Parent = beltFolder
	end
	beltFolder.WorldPivot = origin * CFrame.new(0, 1.66, 0)
	beltFolder.Parent = model

	attachCosmicVFX(model, origin)
	model.WorldPivot = origin
	return model
end

return TwinDragonExhibit
