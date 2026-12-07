--!strict
-- Shared EditableMesh geometry decoder, prefab baker, client mesh mounter,
-- chevron belt builder, and custom treadmill controller utility.

local AssetService = game:GetService("AssetService")
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CustomTreadmillMeshUtil = {}
local cacheEvictors: { [string]: () -> () } = {}

function CustomTreadmillMeshUtil.RegisterCacheEvictor(key: string, fn: () -> ())
	cacheEvictors[key] = fn
end

function CustomTreadmillMeshUtil.EvictUnusedCaches()
	for _, fn in cacheEvictors do
		pcall(fn)
	end
end

local B64_LUT = table.create(256, -1)
do
	local alphabet = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
	for i = 1, #alphabet do
		B64_LUT[string.byte(alphabet, i)] = i - 1
	end
end

function CustomTreadmillMeshUtil.DecodeBase64(b64: string): buffer
	local n = #b64
	if n == 0 then
		return buffer.create(0)
	end
	local pad = 0
	if string.sub(b64, n, n) == "=" then
		pad += 1
	end
	if n >= 2 and string.sub(b64, n - 1, n - 1) == "=" then
		pad += 1
	end
	local outLen = math.floor(n / 4) * 3 - pad
	local buf = buffer.create(outLen)
	local outIdx = 0
	for i = 1, n, 4 do
		local c1 = B64_LUT[string.byte(b64, i) or 65]
		local c2 = B64_LUT[string.byte(b64, i + 1) or 65]
		local c3 = B64_LUT[string.byte(b64, i + 2) or 65]
		local c4 = B64_LUT[string.byte(b64, i + 3) or 65]
		local v1 = if c1 >= 0 then c1 else 0
		local v2 = if c2 >= 0 then c2 else 0
		local v3 = if c3 >= 0 then c3 else 0
		local v4 = if c4 >= 0 then c4 else 0
		local triple = v1 * 262144 + v2 * 4096 + v3 * 64 + v4
		if outIdx < outLen then
			buffer.writeu8(buf, outIdx, math.floor(triple / 65536) % 256)
			outIdx += 1
		end
		if outIdx < outLen then
			buffer.writeu8(buf, outIdx, math.floor(triple / 256) % 256)
			outIdx += 1
		end
		if outIdx < outLen then
			buffer.writeu8(buf, outIdx, triple % 256)
			outIdx += 1
		end
	end
	return buf
end

function CustomTreadmillMeshUtil.MakePart(props: { [string]: any }): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = if props.CanCollide ~= nil then props.CanCollide else false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = if props.CastShadow ~= nil then props.CastShadow else false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Size = props.Size or Vector3.new(1, 1, 1)
	p.Color = props.Color or Color3.new(1, 1, 1)
	p.Material = props.Material or Enum.Material.SmoothPlastic
	if props.Shape then
		p.Shape = props.Shape
	end
	if props.Transparency then
		p.Transparency = props.Transparency
	end
	if props.Name then
		p.Name = props.Name
	end
	if props.CFrame then
		p.CFrame = props.CFrame
	end
	p.Parent = props.Parent
	return p
end

function CustomTreadmillMeshUtil.BuildMeshPart(
	b64: string,
	material: Enum.Material,
	persistContent: boolean,
	liveEditableMeshes: { EditableMesh }
): (MeshPart?, Vector3)
	local buf = CustomTreadmillMeshUtil.DecodeBase64(b64)
	local len = buffer.len(buf)
	if len < 4 then
		return nil, Vector3.zero
	end

	local vCount = buffer.readu32(buf, 0)
	local triStart = 4 + vCount * 6
	if triStart > len then
		return nil, Vector3.zero
	end
	local triCount = math.floor((len - triStart) / 9)

	local rawPositions = table.create(vCount)
	local minX, minY, minZ = math.huge, math.huge, math.huge
	local maxX, maxY, maxZ = -math.huge, -math.huge, -math.huge
	for i = 1, vCount do
		local off = 4 + (i - 1) * 6
		local x = buffer.readi16(buf, off) / 1000
		local y = buffer.readi16(buf, off + 2) / 1000
		local z = buffer.readi16(buf, off + 4) / 1000
		rawPositions[i] = Vector3.new(x, y, z)
		if x < minX then minX = x end
		if y < minY then minY = y end
		if z < minZ then minZ = z end
		if x > maxX then maxX = x end
		if y > maxY then maxY = y end
		if z > maxZ then maxZ = z end
	end

	local bboxCenter = Vector3.new((minX + maxX) * 0.5, (minY + maxY) * 0.5, (minZ + maxZ) * 0.5)
	local okCreate, edit = pcall(function()
		return AssetService:CreateEditableMesh()
	end)
	if not okCreate or not edit then
		return nil, bboxCenter
	end
	local vIds = table.create(vCount)
	for i = 1, vCount do
		vIds[i] = edit:AddVertex(rawPositions[i] - bboxCenter)
	end

	local colorCache: { [number]: number } = {}
	local normalCache: { [string]: number } = {}
	for t = 1, triCount do
		local off = triStart + (t - 1) * 9
		local i0 = buffer.readu16(buf, off) + 1
		local i1 = buffer.readu16(buf, off + 2) + 1
		local i2 = buffer.readu16(buf, off + 4) + 1
		local r = buffer.readu8(buf, off + 6)
		local g = buffer.readu8(buf, off + 7)
		local b = buffer.readu8(buf, off + 8)
		local v0, v1, v2 = vIds[i0], vIds[i1], vIds[i2]
		if v0 and v1 and v2 and v0 ~= v1 and v1 ~= v2 and v0 ~= v2 then
			local fId = edit:AddTriangle(v0, v1, v2)
			local p0, p1, p2 = rawPositions[i0], rawPositions[i1], rawPositions[i2]
			local fn = (p1 - p0):Cross(p2 - p0)
			if fn.Magnitude > 1e-6 then
				fn = fn.Unit
				local nKey = string.format("%d,%d,%d", math.round(fn.X * 100), math.round(fn.Y * 100), math.round(fn.Z * 100))
				local nId = normalCache[nKey]
				if not nId then
					nId = edit:AddNormal(fn)
					normalCache[nKey] = nId
				end
				edit:SetFaceNormals(fId, { nId, nId, nId })
			end
			local key = r * 65536 + g * 256 + b
			local cId = colorCache[key]
			if not cId then
				cId = edit:AddColor(Color3.fromRGB(r, g, b), 1.0)
				colorCache[key] = cId
			end
			edit:SetFaceColors(fId, { cId, cId, cId })
		end
	end

	local retainedEdit: EditableMesh = edit
	local content = Content.fromObject(edit)
	if persistContent then
		local ok, status, baked = pcall(function()
			return AssetService:CreateDataModelContentAsync(content)
		end)
		if ok and status == Enum.CreateContentResult.Success and baked then
			content = baked
		end
	else
		-- Compact dynamic EditableMesh (~5-8 MB) into FixedSize (~0.2 MB) and release dynamic buffer immediately.
		local okFixed, fixedEdit = pcall(function()
			return AssetService:CreateEditableMeshAsync(content, { FixedSize = true })
		end)
		if okFixed and fixedEdit then
			pcall(function()
				edit:Destroy()
			end)
			retainedEdit = fixedEdit
			content = Content.fromObject(fixedEdit)
		end
	end

	local okMp, mp = pcall(function()
		return AssetService:CreateMeshPartAsync(content, {
			CollisionFidelity = Enum.CollisionFidelity.Box,
			RenderFidelity = Enum.RenderFidelity.Precise,
		})
	end)

	if persistContent or not okMp or not mp then
		pcall(function()
			retainedEdit:Destroy()
		end)
	else
		-- Retain compact FixedSize EditableMesh in memory while mounted MeshParts reference it.
		table.insert(liveEditableMeshes, retainedEdit)
	end

	if not okMp or not mp then
		return nil, bboxCenter
	end

	mp.Anchored = true
	mp.CanCollide = false
	mp.CanTouch = false
	mp.CanQuery = false
	mp.CastShadow = true
	mp.Material = material
	mp.Color = Color3.new(1, 1, 1)
	return mp, bboxCenter
end

function CustomTreadmillMeshUtil.BuildChevronArrows(
	parentModel: Model,
	origin: CFrame,
	yTop: number,
	zMin: number,
	zMax: number,
	count: number,
	armHalfW: number,
	armThick: number,
	primaryCol: Color3,
	trimCol: Color3
): Model
	local arrowsModel = Instance.new("Model")
	arrowsModel.Name = "BeltArrows"
	arrowsModel.Parent = parentModel

	local span = zMax - zMin
	local armLen = armHalfW * 1.18
	local wingAngle = math.rad(28)

	for i = 1, count do
		local frac = (i - 0.5) / count
		local zPos = zMin + frac * span
		local segCF = origin * CFrame.new(0, yTop, zPos)

		local seg = Instance.new("Model")
		seg.Name = string.format("BeltSeg_%d", i)
		seg.Parent = arrowsModel

		local anchor = CustomTreadmillMeshUtil.MakePart({
			Name = "Anchor",
			Size = Vector3.new(0.2, 0.04, 0.2),
			Transparency = 1,
			CFrame = segCF,
			Parent = seg,
		})
		seg.PrimaryPart = anchor
		seg.WorldPivot = segCF

		for _, side in { -1, 1 } do
			-- Swept back toward +Z so tip points toward -Z (direction of belt motion).
			local wingCF = segCF
				* CFrame.new(side * armHalfW * 0.44, 0, 0.22)
				* CFrame.Angles(0, side * wingAngle, 0)
			CustomTreadmillMeshUtil.MakePart({
				Name = string.format("ChevNeon_%d", side),
				Size = Vector3.new(armLen, armThick, 0.24),
				Color = primaryCol,
				Material = Enum.Material.Neon,
				CFrame = wingCF,
				Parent = seg,
			})
			CustomTreadmillMeshUtil.MakePart({
				Name = string.format("ChevTrim_%d", side),
				Size = Vector3.new(armLen + 0.08, armThick * 0.75, 0.09),
				Color = trimCol,
				Material = Enum.Material.SmoothPlastic,
				CFrame = wingCF * CFrame.new(0, -0.005, 0.14),
				Parent = seg,
			})
		end
	end

	return arrowsModel
end

export type TreadmillConfig = {
	PrefabName: string,
	GeometryModuleName: string,
	FreshJsonGlobal: string,
	YLift: number,
	Attributes: { [string]: any },
	AddExtras: (model: Model, origin: CFrame) -> (),
}

function CustomTreadmillMeshUtil.CreateController(cfg: TreadmillConfig)
	local controller = {}
	local liveEditableMeshes: { EditableMesh } = {}
	local clientTemplateCache: { [string]: { MeshPart } }? = nil
	local activeModels: { [Model]: boolean } = {}
	local cachedGeom: { [string]: { p: { number }, b: { [string]: string } } }? = nil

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
			for _, parts in clientTemplateCache do
				for _, p in parts do
					pcall(function() p:Destroy() end)
				end
			end
			clientTemplateCache = nil
		end
		for _, em in liveEditableMeshes do
			pcall(function() em:Destroy() end)
		end
		table.clear(liveEditableMeshes)
	end

	CustomTreadmillMeshUtil.RegisterCacheEvictor(cfg.PrefabName, pruneAndEvictIfUnused)

	local function loadGeometry(): { [string]: { p: { number }, b: { [string]: string } } }
		local freshJson = (_G :: any)[cfg.FreshJsonGlobal]
		if type(freshJson) == "string" and #freshJson > 0 then
			return HttpService:JSONDecode(freshJson)
		end
		if cachedGeom then
			return cachedGeom
		end
		local modules = ReplicatedStorage:WaitForChild("Modules")
		local geomStr = (require :: any)(modules:WaitForChild(cfg.GeometryModuleName))
		local decoded = HttpService:JSONDecode(geomStr)
		cachedGeom = decoded
		return decoded
	end

	local function buildMeshGroups(parentModel: Model, origin: CFrame, persistContent: boolean)
		local geom = loadGeometry()
		local yLiftVec = Vector3.new(0, cfg.YLift, 0)
		for groupName, gData in geom do
			local pivLocal = Vector3.new(gData.p[1], gData.p[2], gData.p[3]) + yLiftVec
			local groupModel = Instance.new("Model")
			groupModel.Name = groupName
			groupModel.WorldPivot = origin * CFrame.new(pivLocal)
			groupModel.Parent = parentModel

			for bucketKey, b64 in gData.b do
				local mat = if bucketKey == "Neon" then Enum.Material.Neon else Enum.Material.SmoothPlastic
				local mp, bboxCenter = CustomTreadmillMeshUtil.BuildMeshPart(b64, mat, persistContent, liveEditableMeshes)
				if mp then
					mp.Name = bucketKey
					local partOffset = bboxCenter + yLiftVec
					mp.CFrame = origin * CFrame.new(partOffset)
					mp.PivotOffset = CFrame.new(pivLocal - partOffset)
					mp.Parent = groupModel
					if not groupModel.PrimaryPart then
						groupModel.PrimaryPart = mp
					end
				end
			end
		end
	end

	local function applyAttributesAndRoot(model: Model, origin: CFrame)
		for k, v in cfg.Attributes do
			model:SetAttribute(k, v)
		end
		local rootPart = model:FindFirstChild("Root")
		if not (rootPart and rootPart:IsA("BasePart")) then
			rootPart = CustomTreadmillMeshUtil.MakePart({
				Name = "Root",
				Size = Vector3.new(1, 1, 1),
				Transparency = 1,
				CFrame = origin,
				Parent = model,
			})
		end
		if rootPart and rootPart:IsA("BasePart") then
			model.PrimaryPart = rootPart
			model.WorldPivot = origin
		end
	end

	local function buildScratch(origin: CFrame, persistContent: boolean): Model
		local model = Instance.new("Model")
		model.Name = cfg.PrefabName
		model.WorldPivot = origin

		applyAttributesAndRoot(model, origin)
		buildMeshGroups(model, origin, persistContent)
		cfg.AddExtras(model, origin)
		return model
	end

	function controller.BakePrefab(): Model
		local prefabs = ReplicatedStorage:FindFirstChild("Prefabs")
		if not prefabs then
			local f = Instance.new("Folder")
			f.Name = "Prefabs"
			f.Parent = ReplicatedStorage
			prefabs = f
		end
		local existing = prefabs:FindFirstChild(cfg.PrefabName)
		if existing then
			existing:Destroy()
		end
		cachedGeom = nil
		local baked = buildScratch(CFrame.identity, true)
		baked.Name = cfg.PrefabName
		baked.Parent = prefabs
		return baked
	end

	function controller.Build(originCF: CFrame?): Model
		local origin = originCF or CFrame.identity
		local prefabs = ReplicatedStorage:FindFirstChild("Prefabs")
		local prefab = if prefabs then prefabs:FindFirstChild(cfg.PrefabName) else nil
		if prefab and prefab:IsA("Model") then
			local cloned = prefab:Clone()
			cloned:PivotTo(origin)
			for k, v in cfg.Attributes do
				cloned:SetAttribute(k, v)
			end
			return cloned
		end
		return buildScratch(origin, false)
	end

	function controller.MountClientMeshes(targetModel: Model): boolean
		if targetModel:GetAttribute("ClientMeshesMounted") then
			return true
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

		if not clientTemplateCache then
			CustomTreadmillMeshUtil.EvictUnusedCaches()
			local cache: { [string]: { MeshPart } } = {}
			local tempEdits: { EditableMesh } = {}
			local geom = loadGeometry()
			local yLiftVec = Vector3.new(0, cfg.YLift, 0)
			local allBuilt = true
			for groupName, gData in geom do
				local parts: { MeshPart } = {}
				for bucketKey, b64 in gData.b do
					local mat = if bucketKey == "Neon" then Enum.Material.Neon else Enum.Material.SmoothPlastic
					local mp, bboxCenter = CustomTreadmillMeshUtil.BuildMeshPart(b64, mat, false, tempEdits)
					if mp then
						mp.Name = bucketKey
						mp:SetAttribute("_RestPartOffset", bboxCenter + yLiftVec)
						table.insert(parts, mp)
					else
						allBuilt = false
					end
				end
				cache[groupName] = parts
			end
			if not allBuilt then
				for _, parts in cache do
					for _, p in parts do pcall(function() p:Destroy() end) end
				end
				for _, em in tempEdits do pcall(function() em:Destroy() end) end
				return false
			end
			for _, em in tempEdits do
				table.insert(liveEditableMeshes, em)
			end
			clientTemplateCache = cache
		end

		local cache = clientTemplateCache :: { [string]: { MeshPart } }
		local expectedCount = 0
		local mountedCount = 0
		for groupName, tmplParts in cache do
			local groupInst = targetModel:FindFirstChild(groupName)
			for _, tmpl in tmplParts do
				expectedCount += 1
				local oldPart = if groupInst then groupInst:FindFirstChild(tmpl.Name) else nil
				if oldPart and oldPart:IsA("MeshPart") then
					if oldPart:GetAttribute("_ClientMounted") == true then
						mountedCount += 1
					else
						local clone = tmpl:Clone()
						clone.Name = oldPart.Name
						clone.CFrame = oldPart.CFrame
						clone.Size = oldPart.Size
						clone.PivotOffset = oldPart.PivotOffset
						clone.Transparency = 0
						clone.LocalTransparencyModifier = 0
						clone:SetAttribute("_ClientMounted", true)
						clone.Parent = groupInst
						if groupInst:IsA("Model") and groupInst.PrimaryPart == oldPart then
							groupInst.PrimaryPart = clone
						end
						oldPart:Destroy()
						mountedCount += 1
					end
				end
			end
		end

		local allMounted = expectedCount > 0 and mountedCount >= expectedCount
		if allMounted then
			targetModel:SetAttribute("ClientMeshesMounted", true)
		end
		return allMounted
	end

	return controller
end

return CustomTreadmillMeshUtil
