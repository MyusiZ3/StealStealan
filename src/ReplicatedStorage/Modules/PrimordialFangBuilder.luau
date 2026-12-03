--!strict
-- PrimordialFangBuilder.luau
-- Builds the Level 12 (Primordial MAX) Apex Primal Beast voxel treadmill from
-- Blender EditableMesh geometry (PrimordialFang.blend) with Neon glow accents,
-- articulated sub-assemblies (Body, Belt, Jaw, Lids, Roller, Tail), and head VFX.

local AssetService = game:GetService("AssetService")
local EncodingService = game:GetService("EncodingService")
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local CustomTreadmillMeshUtil = require(script.Parent:WaitForChild("CustomTreadmillMeshUtil"))

local PrimordialFangBuilder = {}
PrimordialFangBuilder.PREFAB_NAME = "PrimordialFangPrefab"
local liveEditableMeshes: { EditableMesh } = {}
local activeModels: { [Model]: boolean } = {}

local function resolveMaterial(bucketKey: string): Enum.Material
	if string.sub(bucketKey, 1, 5) == "Neon_" then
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

	local retainedEdit: EditableMesh = edit
	local content: Content
	if persistContent then
		local result, dmContent = AssetService:CreateDataModelContentAsync(Content.fromObject(edit))
		assert(result == Enum.CreateContentResult.Success, "CreateDataModelContentAsync failed: " .. tostring(result))
		content = dmContent
	else
		local okFixed, fixedEdit = pcall(function()
			return AssetService:CreateEditableMeshAsync(Content.fromObject(edit), { FixedSize = true })
		end)
		if okFixed and fixedEdit then
			pcall(function() edit:Destroy() end)
			retainedEdit = fixedEdit
		end
		content = Content.fromObject(retainedEdit)
	end

	local part = AssetService:CreateMeshPartAsync(content, { CollisionFidelity = Enum.CollisionFidelity.Box })
	if persistContent then
		retainedEdit:Destroy()
	else
		-- Keep compact FixedSize EditableMesh alive in memory while MeshPart references Content.fromObject
		table.insert(liveEditableMeshes, retainedEdit)
	end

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

local function attachHeadVFX(model: Model, origin: CFrame)
	local vfxFolder = Instance.new("Folder")
	vfxFolder.Name = "SpecialEffects"
	vfxFolder.Parent = model

	-- Head VFX anchor (beast head sits around local (0, 8.8, 5.2))
	local headAnchor = Instance.new("Part")
	headAnchor.Name = "PrimordialHeadVFX"
	headAnchor.Size = Vector3.new(4.2, 3.2, 3.2)
	headAnchor.CFrame = origin * CFrame.new(0, 9.0, 5.2)
	headAnchor.Transparency = 1
	headAnchor.Anchored = true
	headAnchor.CanCollide = false
	headAnchor.CanQuery = false
	headAnchor.CanTouch = false
	headAnchor.Parent = vfxFolder

	local goldLight = Instance.new("PointLight")
	goldLight.Name = "MoltenGoldLight"
	goldLight.Color = Color3.fromRGB(255, 184, 42)
	goldLight.Brightness = 1.6
	goldLight.Range = 20
	goldLight.Parent = headAnchor

	local violetLight = Instance.new("PointLight")
	violetLight.Name = "PrimalVioletLight"
	violetLight.Color = Color3.fromRGB(176, 76, 255)
	violetLight.Brightness = 1.2
	violetLight.Range = 16
	violetLight.Parent = headAnchor

	local flames = Instance.new("ParticleEmitter")
	flames.Name = "PrimalFlames"
	flames.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 240, 160)),
		ColorSequenceKeypoint.new(0.45, Color3.fromRGB(255, 106, 30)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(176, 24, 8)),
	})
	flames.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.45),
		NumberSequenceKeypoint.new(0.4, 0.95),
		NumberSequenceKeypoint.new(1, 0),
	})
	flames.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.2),
		NumberSequenceKeypoint.new(0.65, 0.45),
		NumberSequenceKeypoint.new(1, 1),
	})
	flames.Lifetime = NumberRange.new(0.65, 1.15)
	flames.Rate = 18
	flames.Speed = NumberRange.new(1.5, 3.5)
	flames.SpreadAngle = Vector2.new(25, 25)
	flames.Acceleration = Vector3.new(0, 3.5, 0)
	flames.LightEmission = 0.9
	flames.Parent = headAnchor

	local embers = Instance.new("ParticleEmitter")
	embers.Name = "PrimalEmbers"
	embers.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 216, 74)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(176, 76, 255)),
	})
	embers.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.25),
		NumberSequenceKeypoint.new(1, 0),
	})
	embers.Lifetime = NumberRange.new(0.8, 1.5)
	embers.Rate = 16
	embers.Speed = NumberRange.new(2.0, 4.5)
	embers.SpreadAngle = Vector2.new(45, 45)
	embers.Acceleration = Vector3.new(0, 2.5, 0)
	embers.LightEmission = 1
	embers.Parent = headAnchor
end

local function makePart(name: string, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material, parent: Instance, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = mat
	if shape then
		p.Shape = shape
	end
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CastShadow = (mat ~= Enum.Material.Neon)
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Parent = parent
	return p
end

local function buildNativeParts(model: Model, origin: CFrame)
	-- 1. Belt: dark obsidian bed + violet edge strips + 4 crisp backward-pointing (-Z) chevron arrows
	local belt = Instance.new("Model")
	belt.Name = "Belt"
	makePart("BeltBed", Vector3.new(3.75, 0.24, 10.3), origin * CFrame.new(0, 0.76, 0.05), Color3.fromRGB(18, 19, 25), Enum.Material.SmoothPlastic, belt)
	for _, s in ipairs({ -1, 1 }) do
		makePart("VioletTrim_" .. tostring(s), Vector3.new(0.22, 0.06, 10.1), origin * CFrame.new(s * 1.72, 0.88, 0.05), Color3.fromRGB(154, 92, 255), Enum.Material.Neon, belt)
	end
	-- 4 backward-pointing (-Z) chevron arrows matching LV11 Singularity direction (each in its own sub-model for smooth scrolling)
	local chevronZs = { -3.5, -1.1, 1.3, 3.7 }
	for i, zc in ipairs(chevronZs) do
		local seg = Instance.new("Model")
		seg.Name = "BeltSeg_" .. i
		for _, s in ipairs({ -1, 1 }) do
			-- Outer crimson-lava wing
			local wingCF = origin
				* CFrame.new(s * 0.58, 0.895, zc)
				* CFrame.Angles(0, s * math.rad(-42), 0)
			makePart("ChevLava_" .. s, Vector3.new(1.55, 0.05, 0.34), wingCF, Color3.fromRGB(255, 68, 24), Enum.Material.Neon, seg)
			-- Inner bright molten-gold core
			local coreCF = origin
				* CFrame.new(s * 0.50, 0.91, zc - 0.02)
				* CFrame.Angles(0, s * math.rad(-42), 0)
			makePart("ChevGold_" .. s, Vector3.new(1.32, 0.05, 0.16), coreCF, Color3.fromRGB(255, 208, 70), Enum.Material.Neon, seg)
		end
		seg.WorldPivot = origin * CFrame.new(0, 0.9, zc)
		seg:SetAttribute("StartFrac", (i - 1) / #chevronZs)
		seg.Parent = belt
	end
	belt.WorldPivot = origin * CFrame.new(0, 0.8, 0.05)
	belt.Parent = model

	-- 2. Front Roller at entry end (-Z = -5.54) — Roblox Cylinder is already along X!
	local roller = Instance.new("Model")
	roller.Name = "Roller"
	local rollCF = origin * CFrame.new(0, 0.65, -5.54)
	makePart("RollerCore", Vector3.new(4.15, 1.12, 1.12), rollCF, Color3.fromRGB(36, 37, 46), Enum.Material.SmoothPlastic, roller, Enum.PartType.Cylinder)
	makePart("RollerGlow", Vector3.new(4.24, 0.72, 0.72), rollCF, Color3.fromRGB(255, 200, 60), Enum.Material.Neon, roller, Enum.PartType.Cylinder)
	for _, s in ipairs({ -1, 1 }) do
		makePart("RollerCap_" .. s, Vector3.new(0.26, 1.24, 1.24), origin * CFrame.new(s * 2.02, 0.65, -5.54), Color3.fromRGB(224, 154, 30), Enum.Material.SmoothPlastic, roller, Enum.PartType.Cylinder)
	end
	roller.WorldPivot = rollCF
	roller.Parent = model

	-- 3. Blink Eyelids (hidden at rest, flashed briefly during blink)
	local lids = Instance.new("Model")
	lids.Name = "Lids"
	for _, s in ipairs({ -1, 1 }) do
		local lid = makePart("Lid_" .. s, Vector3.new(1.15, 0.95, 0.28), origin * CFrame.new(s * 1.15, 9.0, 4.1), Color3.fromRGB(24, 25, 32), Enum.Material.SmoothPlastic, lids)
		lid.Transparency = 1
	end
	lids.WorldPivot = origin * CFrame.new(0, 9.0, 4.1)
	lids.Parent = model
end

local function buildFresh(originCF: CFrame, persistContent: boolean): Model
	local mods = ReplicatedStorage:WaitForChild("Modules")
	local geomModule = mods:WaitForChild("PrimordialFangGeometry") :: ModuleScript
	local data = HttpService:JSONDecode(require(geomModule) :: string)

	local model = Instance.new("Model")
	model.Name = "Treadmill_LV12_Primordial"
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	model:SetAttribute("Level", 12)
	model:SetAttribute("Tier", "Primordial MAX")
	model:SetAttribute("VoxelTreadmill", true)
	model:SetAttribute("PrimordialFang", true)

	local root = Instance.new("Part")
	root.Name = "Root"
	root.Size = Vector3.new(1, 1, 1)
	root.Transparency = 1
	root.Anchored = true
	root.CanCollide = false
	root.CanQuery = false
	root.CanTouch = false
	root.CFrame = originCF
	root.Parent = model
	model.PrimaryPart = root

	for groupName, group in pairs(data) do
		local assembly = Instance.new("Model")
		assembly.Name = groupName
		local piv = group.p
		for bucketKey, payload in pairs(group.b) do
			local ok, part = pcall(buildMeshPart, bucketKey, payload, originCF, persistContent)
			if ok and part then
				part.Parent = assembly
			else
				warn("[PrimordialFangBuilder] Failed bucket", groupName, bucketKey, part)
			end
		end
		assembly.WorldPivot = originCF * CFrame.new(piv[1], piv[2], piv[3])
		assembly.Parent = model
	end

	buildNativeParts(model, originCF)
	attachHeadVFX(model, originCF)
	model.WorldPivot = originCF
	return model
end

function PrimordialFangBuilder.BakePrefab(prefabsFolder: Instance?): Model
	local targetFolder = prefabsFolder
	if not targetFolder then
		local existing = ReplicatedStorage:FindFirstChild("Prefabs")
		if existing then
			targetFolder = existing
		else
			local f = Instance.new("Folder")
			f.Name = "Prefabs"
			f.Parent = ReplicatedStorage
			targetFolder = f
		end
	end
	assert(targetFolder, "Missing Prefabs folder")

	local old = targetFolder:FindFirstChild(PrimordialFangBuilder.PREFAB_NAME)
	if old then
		old:Destroy()
	end

	local prefab = buildFresh(CFrame.new(), true)
	prefab.Name = PrimordialFangBuilder.PREFAB_NAME
	prefab.Parent = targetFolder
	return prefab
end

function PrimordialFangBuilder.Build(originCF: CFrame?): Model
	local cf = originCF or CFrame.new()
	local prefabs = ReplicatedStorage:FindFirstChild("Prefabs")
	local prefab = if prefabs then prefabs:FindFirstChild(PrimordialFangBuilder.PREFAB_NAME) else nil
	if prefab and prefab:IsA("Model") then
		local clone = prefab:Clone()
		clone.Name = "Treadmill_LV12_Primordial"
		clone:SetAttribute("Level", 12)
		clone:SetAttribute("Tier", "Primordial MAX")
		clone:SetAttribute("VoxelTreadmill", true)
		clone:SetAttribute("PrimordialFang", true)
		clone:PivotTo(cf)
		return clone
	end

	local isEdit = RunService:IsStudio() and not RunService:IsRunning()
	return buildFresh(cf, isEdit)
end

local clientTemplateCache: Model? = nil

local function pruneAndEvictIfUnused()
	for m in activeModels do
		if not m.Parent then
			activeModels[m] = nil
		end
	end
	if next(activeModels) ~= nil then
		return
	end
	if clientTemplateCache then
		pcall(function() (clientTemplateCache :: Model):Destroy() end)
		clientTemplateCache = nil
	end
	for _, em in liveEditableMeshes do
		pcall(function() em:Destroy() end)
	end
	table.clear(liveEditableMeshes)
end

CustomTreadmillMeshUtil.RegisterCacheEvictor(PrimordialFangBuilder.PREFAB_NAME, pruneAndEvictIfUnused)

-- Rebuilds EditableMesh MeshParts locally on the Client using Content.fromObject(edit)
-- so dynamic server-cloned PrimordialFang treadmills always render crisply in Play mode.
function PrimordialFangBuilder.MountClientMeshes(targetModel: Model)
	if targetModel:GetAttribute("_ClientMeshesMounted") then
		return
	end

	if not activeModels[targetModel] then
		activeModels[targetModel] = true
		targetModel.AncestryChanged:Connect(function(_, parent)
			if not parent then
				activeModels[targetModel] = nil
				task.defer(pruneAndEvictIfUnused)
			end
		end)
	end

	local scale = tonumber(targetModel:GetAttribute("TreadScale")) or 0.84
	local root = targetModel:FindFirstChild("Root") or targetModel:WaitForChild("Root", 5)
	local originCF = if root and root:IsA("BasePart") then root.CFrame else targetModel:GetPivot()

	if not clientTemplateCache then
		CustomTreadmillMeshUtil.EvictUnusedCaches()
		local built = buildFresh(CFrame.new(), false)
		local meshCount = 0
		for _, d in ipairs(built:GetDescendants()) do
			if d:IsA("MeshPart") then
				meshCount += 1
			end
		end
		if meshCount < 4 then
			built:Destroy()
			for _, em in liveEditableMeshes do pcall(function() em:Destroy() end) end
			table.clear(liveEditableMeshes)
			return
		end
		clientTemplateCache = built
	end
	local tmpl = clientTemplateCache
	if not tmpl then
		return
	end
	targetModel:SetAttribute("_ClientMeshesMounted", true)

	-- Only swap the 3 EditableMesh assemblies (4 meshes total); native Part Belt/Roller/Lids already replicate cleanly!
	for _, groupName in ipairs({ "Body", "Jaw", "Tail" }) do
		local old = targetModel:FindFirstChild(groupName)
		if old then
			old:Destroy()
		end
	end

	local clone = tmpl:Clone()
	clone:PivotTo(originCF)
	pcall(function()
		clone:ScaleTo(scale)
	end)

	for _, groupName in ipairs({ "Body", "Jaw", "Tail" }) do
		local grp = clone:FindFirstChild(groupName)
		if grp then
			for _, d in ipairs(grp:GetDescendants()) do
				if d:IsA("BasePart") then
					d.Anchored = true
					d.CanCollide = false
					d.CanQuery = false
					d.CanTouch = false
				end
			end
			grp.Parent = targetModel
		end
	end
	clone:Destroy()
end

return PrimordialFangBuilder
