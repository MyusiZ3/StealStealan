--!strict
-- CrystalWolfBuilder.luau
-- Builds the Blender Stud-Voxel Singularity Astral Guardian ("Astral Crystal Wolf") with:
--   - Server-side CreateDataModelContentAsync prebuilding into ReplicatedStorage.Prefabs
--   - FixedSize EditableMesh retention fallback for Edit-mode & offline inspection
--   - 8-bone articulated Motor6D quadruped rig (Torso, Head, Jaw, Tail, FrontLeg_L, FrontLeg_R, HindLeg_L, HindLeg_R)
--   - Bioluminescent Neon cyan runes, celestial chest star, glowing crystal tips, PointLights, ParticleEmitters & Ribbon Trails
--   - Mutation tinting + RainbowTarget tagging
--   - Custom StepRig covering all 7 animations & VFX:
--       Idle, Walk, Run (Ride), Fly (Mount), Treadmill, Spawn (HappyJump), Capture (Roar)

local AssetService = game:GetService("AssetService")
local EncodingService = game:GetService("EncodingService")
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Types = require(ReplicatedStorage.Shared.Types)
local RigCore = require(ReplicatedStorage.Modules.VoxelPets.RigCore)

local CrystalWolfBuilder = {}

local TEMPLATE_NAME = "CrystalWolfTemplate"
local READY_ATTR = "CrystalWolfReady"

local TEX_SPARK_STAR = "rbxassetid://14032952906"
local TEX_CORE_GLOW = "rbxassetid://1360388830"
local TEX_ENERGY_TRAIL = "rbxassetid://80274190343663"

local C_INDIGO = Color3.fromRGB(58, 43, 94)
local C_CYAN = Color3.fromRGB(56, 238, 255)
local C_VIOLET = Color3.fromRGB(146, 102, 246)
local C_GOLD = Color3.fromRGB(255, 214, 96)
local C_WHITE = Color3.fromRGB(238, 226, 255)

local BONE_PARENTS: { [string]: { parent: string, joint: string } } = {
	Torso = { parent = "HumanoidRootPart", joint = "RootJoint" },
	Head = { parent = "Torso", joint = "HeadJoint" },
	Jaw = { parent = "Head", joint = "JawJoint" },
	Tail = { parent = "Torso", joint = "TailJoint" },
	FrontLeg_L = { parent = "Torso", joint = "FrontLegLJoint" },
	FrontLeg_R = { parent = "Torso", joint = "FrontLegRJoint" },
	HindLeg_L = { parent = "Torso", joint = "HindLegLJoint" },
	HindLeg_R = { parent = "Torso", joint = "HindLegRJoint" },
}

local BONE_ORDER = {
	"Torso",
	"Head",
	"Jaw",
	"Tail",
	"FrontLeg_L",
	"FrontLeg_R",
	"HindLeg_L",
	"HindLeg_R",
}

local liveEditableMeshes: { EditableMesh } = {}
local decodedCache: { [string]: any }? = nil
local localCachedTemplate: Model? = nil
local isBuildingLocal = false
local localBuildFailed = false

local function getGeometryData(): { [string]: any }
	if decodedCache then
		return decodedCache
	end
	local geomParent: Instance = script.Parent or ReplicatedStorage:WaitForChild("Modules")
	local geomMod = geomParent:WaitForChild("CrystalWolfGeometry") :: ModuleScript
	local rawJson = require(geomMod) :: string
	local parsed = HttpService:JSONDecode(rawJson) :: { [string]: any }
	decodedCache = parsed
	return parsed
end

local function makeAnchorPart(name: string, cf: CFrame, size: Vector3, parent: Instance): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Transparency = 1
	p.Anchored = false
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Massless = true
	p:SetAttribute("BaseTransparency", 1)
	p.Parent = parent
	return p
end

local function buildBucketMeshPart(
	boneName: string,
	bucketKey: string,
	payload: string,
	persistContent: boolean
): MeshPart?
	local buf = EncodingService:Base64Decode(buffer.fromstring(payload))
	local n = buffer.readu32(buf, 0)
	if n == 0 then
		return nil
	end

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
		if ReplicatedStorage:GetAttribute("ServerShuttingDown") == true then
			pcall(function() edit:Destroy() end)
			error("ServerShuttingDown")
		end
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
		table.insert(liveEditableMeshes, retainedEdit)
	end

	local isNeon = (bucketKey == "Neon")
	part.Name = boneName .. "_" .. bucketKey
	part.Color = Color3.new(1, 1, 1)
	part.Material = if isNeon then Enum.Material.Neon else Enum.Material.SmoothPlastic
	part.CastShadow = not isNeon
	part.DoubleSided = true
	part.Anchored = false
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Massless = true
	part.CFrame = CFrame.new(center)
	part:SetAttribute("BaseTransparency", 0)
	part:SetAttribute("BoneCluster", boneName)
	part:SetAttribute("BucketKind", bucketKey)
	return part
end

local function buildRawTemplate(persistContent: boolean): Model
	local data = getGeometryData()
	local model = Instance.new("Model")
	model.Name = TEMPLATE_NAME
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic

	local meshFolder = Instance.new("Folder")
	meshFolder.Name = "MeshGeometry"
	meshFolder.Parent = model

	local rootPart = Instance.new("Part")
	rootPart.Name = "HumanoidRootPart"
	rootPart.Size = Vector3.new(1.8, 2.2, 3.2)
	rootPart.CFrame = CFrame.identity
	rootPart.Transparency = 1
	rootPart.Anchored = true
	rootPart.CanCollide = false
	rootPart.CanQuery = false
	rootPart.CanTouch = false
	rootPart.Massless = false
	rootPart:SetAttribute("BaseTransparency", 1)
	rootPart.Parent = model
	model.PrimaryPart = rootPart

	local bones: { [string]: Part } = {}
	for _, boneName in ipairs(BONE_ORDER) do
		local entry = data[boneName]
		if entry then
			local pArr = entry.p
			local pos = Vector3.new(pArr[1], pArr[2], pArr[3])
			local boneSize = if boneName == "Torso" then Vector3.new(1.2, 1.0, 2.0) else Vector3.new(0.26, 0.26, 0.26)
			local bonePart = makeAnchorPart(boneName, CFrame.new(pos), boneSize, model)
			bonePart:SetAttribute("BoneCluster", boneName)
			bones[boneName] = bonePart

			for bucketKey, payload in pairs(entry.b) do
				local mesh = buildBucketMeshPart(boneName, bucketKey, payload, persistContent)
				if mesh then
					mesh.Parent = meshFolder
					local wc = Instance.new("WeldConstraint")
					wc.Name = mesh.Name .. "_Weld"
					wc.Part0 = bonePart
					wc.Part1 = mesh
					wc.Parent = mesh
				end
			end
		end
	end

	for _, boneName in ipairs(BONE_ORDER) do
		local spec = BONE_PARENTS[boneName]
		local childPart = bones[boneName]
		local parentPart = if spec.parent == "HumanoidRootPart" then rootPart else bones[spec.parent]
		if childPart and parentPart then
			local m = Instance.new("Motor6D")
			m.Name = spec.joint
			m.Part0 = parentPart
			m.Part1 = childPart
			m.C0 = parentPart.CFrame:ToObjectSpace(childPart.CFrame)
			m.C1 = CFrame.identity
			m.Parent = parentPart
		end
	end

	model.WorldPivot = CFrame.identity
	return model
end

local function findLiveReplicatedTemplate(): Model?
	local prefabs = ReplicatedStorage:FindFirstChild("Prefabs")
	if not prefabs then
		return nil
	end
	local m = prefabs:FindFirstChild(TEMPLATE_NAME)
	if
		m
		and m:IsA("Model")
		and m:GetAttribute("BuiltInLiveSession") == true
		and m:FindFirstChild("HumanoidRootPart") ~= nil
		and m:FindFirstChild("Torso") ~= nil
	then
		return m
	end
	return nil
end

function CrystalWolfBuilder.PrebuildServerTemplate(): Model?
	if not (RunService:IsRunning() and RunService:IsServer()) then
		return nil
	end
	local prefabs = ReplicatedStorage:FindFirstChild("Prefabs")
	if not prefabs then
		prefabs = Instance.new("Folder")
		prefabs.Name = "Prefabs"
		prefabs.Parent = ReplicatedStorage
	end

	local existing = prefabs:FindFirstChild(TEMPLATE_NAME)
	if existing then
		if existing:IsA("Model") and existing:GetAttribute("BuiltInLiveSession") == true then
			ReplicatedStorage:SetAttribute(READY_ATTR, true)
			return existing
		end
		existing:Destroy()
	end

	local ok, result = pcall(buildRawTemplate, true)
	decodedCache = nil
	if ok and typeof(result) == "Instance" and result:IsA("Model") then
		result:SetAttribute("BuiltInLiveSession", true)
		result.Parent = prefabs
		localCachedTemplate = result
		ReplicatedStorage:SetAttribute(READY_ATTR, true)
		return result
	else
		warn("[CrystalWolfBuilder] PrebuildServerTemplate failed:", result)
		ReplicatedStorage:SetAttribute(READY_ATTR, false)
		return nil
	end
end

local function getOrBuildTemplate(): Model
	local rep = findLiveReplicatedTemplate()
	if rep then
		return rep
	end
	if RunService:IsRunning() and RunService:IsClient() then
		local t0 = os.clock()
		while (os.clock() - t0) < 6.0 do
			local ready = ReplicatedStorage:GetAttribute(READY_ATTR)
			local r = findLiveReplicatedTemplate()
			if r then
				return r
			end
			if ready == false then
				break
			end
			task.wait(0.05)
		end
		local r2 = findLiveReplicatedTemplate()
		if r2 then
			return r2
		end
	end

	if localCachedTemplate then
		return localCachedTemplate
	end
	while isBuildingLocal do
		task.wait(0.03)
		if localCachedTemplate then
			return localCachedTemplate
		end
		if localBuildFailed then
			error("[CrystalWolfBuilder] Local template build failed")
		end
	end

	isBuildingLocal = true
	local persist = RunService:IsRunning() and RunService:IsServer()
	local ok, result = pcall(buildRawTemplate, persist)
	isBuildingLocal = false
	if ok and typeof(result) == "Instance" and result:IsA("Model") then
		localCachedTemplate = result
		return result
	else
		localBuildFailed = true
		error("[CrystalWolfBuilder] Build failed: " .. tostring(result))
	end
end

local function attachRuntimeVFX(model: Model, lowVFX: boolean)
	local torso = model:FindFirstChild("Torso")
	local tail = model:FindFirstChild("Tail")
	local head = model:FindFirstChild("Head")
	local root = model.PrimaryPart

	local vfxFolder = Instance.new("Folder")
	vfxFolder.Name = "SpecialEffects"
	vfxFolder.Parent = model

	-- 1. Astral Chest Star Core Light & Floating Crystal Dust Aura (on Torso)
	if torso and torso:IsA("BasePart") then
		local coreAtt = Instance.new("Attachment")
		coreAtt.Name = "AstralCoreAnchor"
		coreAtt.Position = Vector3.new(0, 0.12, -1.02)
		coreAtt.Parent = torso

		local coreLight = Instance.new("PointLight")
		coreLight.Name = "AstralCoreLight"
		coreLight.Color = C_CYAN
		coreLight.Brightness = 1.9
		coreLight.Range = 11
		coreLight.Shadows = false
		coreLight.Parent = coreAtt

		local corePulse = Instance.new("ParticleEmitter")
		corePulse.Name = "AstralStarlightEmitter"
		corePulse.Texture = TEX_SPARK_STAR
		corePulse.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, C_WHITE),
			ColorSequenceKeypoint.new(0.45, C_CYAN),
			ColorSequenceKeypoint.new(1, C_VIOLET),
		})
		corePulse.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.18),
			NumberSequenceKeypoint.new(0.45, 0.44),
			NumberSequenceKeypoint.new(1, 0),
		})
		corePulse.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.18),
			NumberSequenceKeypoint.new(1, 1),
		})
		corePulse.Lifetime = NumberRange.new(0.55, 1.05)
		corePulse.Speed = NumberRange.new(0.9, 2.4)
		corePulse.SpreadAngle = Vector2.new(180, 180)
		corePulse.RotSpeed = NumberRange.new(-120, 120)
		corePulse.Rate = if lowVFX then 4 else 10
		corePulse.LightEmission = 0.92
		corePulse.Enabled = true
		corePulse.Parent = coreAtt
	end

	-- 2. Crown Antler Crystal Shimmer (on Head)
	if head and head:IsA("BasePart") then
		local crownAtt = Instance.new("Attachment")
		crownAtt.Name = "AstralCrownAnchor"
		crownAtt.Position = Vector3.new(0, 1.15, 0.18)
		crownAtt.Parent = head

		local crownGlow = Instance.new("PointLight")
		crownGlow.Name = "AstralCrownLight"
		crownGlow.Color = C_VIOLET
		crownGlow.Brightness = 1.35
		crownGlow.Range = 9
		crownGlow.Shadows = false
		crownGlow.Parent = crownAtt

		local crownSparks = Instance.new("ParticleEmitter")
		crownSparks.Name = "AstralCrownSparks"
		crownSparks.Texture = TEX_CORE_GLOW
		crownSparks.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, C_CYAN),
			ColorSequenceKeypoint.new(0.55, C_VIOLET),
			ColorSequenceKeypoint.new(1, C_GOLD),
		})
		crownSparks.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.16),
			NumberSequenceKeypoint.new(0.5, 0.34),
			NumberSequenceKeypoint.new(1, 0),
		})
		crownSparks.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.25),
			NumberSequenceKeypoint.new(1, 1),
		})
		crownSparks.Lifetime = NumberRange.new(0.5, 0.9)
		crownSparks.Speed = NumberRange.new(0.6, 1.8)
		crownSparks.SpreadAngle = Vector2.new(65, 65)
		crownSparks.Rate = if lowVFX then 3 else 7
		crownSparks.LightEmission = 0.9
		crownSparks.Enabled = true
		crownSparks.Parent = crownAtt
	end

	-- 3. Crystal Plume Tail Wake Particles & Starlight Ribbon (on Tail)
	if tail and tail:IsA("BasePart") then
		local tailAtt = Instance.new("Attachment")
		tailAtt.Name = "AstralWakeAnchor"
		tailAtt.Position = Vector3.new(0, 0.05, 0.95)
		tailAtt.Parent = tail

		local runTrail = Instance.new("ParticleEmitter")
		runTrail.Name = "AstralRunTrail"
		runTrail.Texture = TEX_SPARK_STAR
		runTrail.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, C_CYAN),
			ColorSequenceKeypoint.new(0.45, C_VIOLET),
			ColorSequenceKeypoint.new(1, C_GOLD),
		})
		runTrail.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.48),
			NumberSequenceKeypoint.new(0.5, 0.30),
			NumberSequenceKeypoint.new(1, 0),
		})
		runTrail.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.12),
			NumberSequenceKeypoint.new(1, 1),
		})
		runTrail.Lifetime = NumberRange.new(0.42, 0.80)
		runTrail.Speed = NumberRange.new(1.4, 3.8)
		runTrail.SpreadAngle = Vector2.new(30, 26)
		runTrail.EmissionDirection = Enum.NormalId.Back
		runTrail.Rate = if lowVFX then 10 else 24
		runTrail.LightEmission = 0.95
		runTrail.Enabled = false
		runTrail.Parent = tailAtt

		local a0 = Instance.new("Attachment")
		a0.Name = "AstralRibbonA0"
		a0.Position = Vector3.new(0, 0.52, 0.85)
		a0.Parent = tail

		local a1 = Instance.new("Attachment")
		a1.Name = "AstralRibbonA1"
		a1.Position = Vector3.new(0, -0.45, 0.85)
		a1.Parent = tail

		local ribbon = Instance.new("Trail")
		ribbon.Name = "AstralRibbonTrail"
		ribbon.Attachment0 = a0
		ribbon.Attachment1 = a1
		ribbon.Texture = TEX_ENERGY_TRAIL
		ribbon.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, C_WHITE),
			ColorSequenceKeypoint.new(0.4, C_CYAN),
			ColorSequenceKeypoint.new(1, C_VIOLET),
		})
		ribbon.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.18),
			NumberSequenceKeypoint.new(0.65, 0.55),
			NumberSequenceKeypoint.new(1, 1),
		})
		ribbon.Lifetime = 0.42
		ribbon.MinLength = 0.08
		ribbon.LightEmission = 0.92
		ribbon.Enabled = false
		ribbon.Parent = tail
	end

	-- 4. Astral Rift Spawn Portal (active during "Spawn" mode)
	if root and root:IsA("BasePart") then
		local portalDisc = Instance.new("Part")
		portalDisc.Name = "AstralSpawnPortalDisc"
		portalDisc.Shape = Enum.PartType.Cylinder
		portalDisc.Size = Vector3.new(0.14, 6.8, 6.8)
		portalDisc.CFrame = root.CFrame * CFrame.new(0, 0.08, 0) * CFrame.Angles(0, 0, math.rad(90))
		portalDisc.Color = C_VIOLET
		portalDisc.Material = Enum.Material.Neon
		portalDisc.Transparency = 1
		portalDisc.Anchored = false
		portalDisc.CanCollide = false
		portalDisc.CanQuery = false
		portalDisc.CanTouch = false
		portalDisc.CastShadow = false
		portalDisc.Massless = true
		portalDisc:SetAttribute("BaseTransparency", 1)
		portalDisc.Parent = vfxFolder

		local pWeld = Instance.new("WeldConstraint")
		pWeld.Part0 = root
		pWeld.Part1 = portalDisc
		pWeld.Parent = portalDisc

		local portalAtt = Instance.new("Attachment")
		portalAtt.Name = "AstralPortalAnchor"
		portalAtt.Position = Vector3.new(0, 0.14, 0)
		portalAtt.Parent = root

		local spawnEmitter = Instance.new("ParticleEmitter")
		spawnEmitter.Name = "AstralPortalParticles"
		spawnEmitter.Texture = TEX_SPARK_STAR
		spawnEmitter.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, C_GOLD),
			ColorSequenceKeypoint.new(0.45, C_CYAN),
			ColorSequenceKeypoint.new(1, C_VIOLET),
		})
		spawnEmitter.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.42),
			NumberSequenceKeypoint.new(0.5, 0.70),
			NumberSequenceKeypoint.new(1, 0),
		})
		spawnEmitter.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.10),
			NumberSequenceKeypoint.new(1, 1),
		})
		spawnEmitter.Lifetime = NumberRange.new(0.6, 1.2)
		spawnEmitter.Speed = NumberRange.new(2.0, 4.8)
		spawnEmitter.SpreadAngle = Vector2.new(35, 35)
		spawnEmitter.Shape = Enum.ParticleEmitterShape.Cylinder
		spawnEmitter.ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward
		spawnEmitter.Rate = if lowVFX then 14 else 32
		spawnEmitter.LightEmission = 1
		spawnEmitter.Enabled = false
		spawnEmitter.Parent = portalAtt
	end
end

local function applyMutationStyling(model: Model, ctx: RigCore.MutContext): { BasePart }
	local rainbowParts: { BasePart } = {}
	if not ctx or not ctx.active then
		return rainbowParts
	end
	local tintColor = ctx.mutColor or C_CYAN
	for _, desc in ipairs(model:GetDescendants()) do
		if desc:IsA("MeshPart") then
			local bucketKind = desc:GetAttribute("BucketKind")
			if bucketKind == "Plastic" then
				table.insert(rainbowParts, desc)
				if ctx.mutation == "Rainbow" then
					desc:SetAttribute("RainbowTarget", true)
					desc.Color = Color3.new(1, 1, 1):Lerp(tintColor, 0.35)
				elseif ctx.mat == Enum.Material.Glass or ctx.mat == Enum.Material.Ice or ctx.mat == Enum.Material.ForceField then
					desc.Color = Color3.new(1, 1, 1):Lerp(tintColor, 0.65)
					desc.Material = ctx.mat
					if ctx.transparency > 0 then
						desc.Transparency = math.min(0.45, ctx.transparency)
						desc:SetAttribute("BaseTransparency", desc.Transparency)
					end
				else
					desc.Color = Color3.new(1, 1, 1):Lerp(tintColor, 0.58)
					if ctx.mat == Enum.Material.Metal or ctx.mat == Enum.Material.Foil then
						desc.Material = ctx.mat
					end
				end
			elseif bucketKind == "Neon" then
				if ctx.mutation == "Rainbow" then
					table.insert(rainbowParts, desc)
					desc:SetAttribute("RainbowTarget", true)
				else
					desc.Color = Color3.new(1, 1, 1):Lerp(tintColor, 0.45)
				end
			end
		end
	end
	return rainbowParts
end

function CrystalWolfBuilder.PopulateVoxelModel(
	targetModel: Model,
	sizeRatio: number,
	ctx: RigCore.MutContext,
	isStatic: boolean,
	lowVFX: boolean?
): RigCore.RigSession
	local template = getOrBuildTemplate()
	local clone = template:Clone()

	for _, child in ipairs(clone:GetChildren()) do
		child.Parent = targetModel
	end
	local rootPart = (targetModel:FindFirstChild("HumanoidRootPart") or targetModel:FindFirstChildWhichIsA("BasePart", true)) :: Part
	if rootPart then
		targetModel.PrimaryPart = rootPart
	end
	clone:Destroy()

	targetModel:SetAttribute("IsBlenderMesh", true)
	targetModel:SetAttribute("CustomStepSpecies", "CrystalWolf")
	-- Explicit saddle anchor in Torso-local unscaled space (armored back behind mane, in front of dorsal crystals)
	targetModel:SetAttribute("CustomMountLocalOffset", Vector3.new(0, 0.28, 0.14))

	local effScale = math.clamp(sizeRatio or 1.0, 0.42, 50.0)
	if math.abs(effScale - 1.0) > 0.001 then
		targetModel:ScaleTo(effScale)
	end

	if isStatic then
		for _, d in ipairs(targetModel:GetDescendants()) do
			if d:IsA("BasePart") then
				d.Anchored = true
			elseif d:IsA("Motor6D") or d:IsA("WeldConstraint") then
				d:Destroy()
			end
		end
	else
		attachRuntimeVFX(targetModel, lowVFX == true)
	end

	local rainbowParts = applyMutationStyling(targetModel, ctx)

	if not isStatic then
		local hl = Instance.new("Highlight")
		hl.Name = if ctx.active then "MutationHighlight" else "AstralAuraHighlight"
		hl.Adornee = targetModel
		hl.DepthMode = Enum.HighlightDepthMode.Occluded
		if ctx.active then
			hl.FillColor = ctx.mutColor
			hl.FillTransparency = if ctx.mutation == "Shadow" or ctx.mutation == "Void" then 0.36 else 0.58
			hl.OutlineColor = ctx.mutColor
			hl.OutlineTransparency = 0.14
			if ctx.mutation == "Rainbow" then
				hl:SetAttribute("RainbowHighlight", true)
			end
		else
			hl.FillColor = C_INDIGO
			hl.FillTransparency = 1.0
			hl.OutlineColor = C_CYAN
			hl.OutlineTransparency = 0.36
		end
		hl.Parent = targetModel
	end

	local boneSet: { [string]: boolean } = { Root = true }
	for _, bName in ipairs(BONE_ORDER) do
		boneSet[bName] = true
	end

	return {
		Model = targetModel,
		Scale = effScale,
		Ctx = ctx,
		IsStatic = isStatic,
		Root = rootPart,
		BoneSet = boneSet,
		RainbowParts = rainbowParts,
	} :: any
end

export type CachedRigHandles = {
	joints: { [string]: { motor: Motor6D, baseC0: CFrame } },
	lastAppliedScale: number,
	coreLight: PointLight?,
	crownLight: PointLight?,
	corePulse: ParticleEmitter?,
	runTrail: ParticleEmitter?,
	ribbon: Trail?,
	spawnEmitter: ParticleEmitter?,
	portalDisc: BasePart?,
}

local rigHandleCache: { [Model]: CachedRigHandles } = setmetatable({}, { __mode = "k" }) :: any

local function scaleC0(cf: CFrame, sc: number): CFrame
	if math.abs(sc - 1) < 0.001 then
		return cf
	end
	return (cf - cf.Position) + (cf.Position * sc)
end

local function getHandles(model: Model): CachedRigHandles
	local existing = rigHandleCache[model]
	if existing then
		return existing
	end
	local curScale = math.max(0.001, model:GetScale())
	local invScale = 1 / curScale
	local joints: { [string]: { motor: Motor6D, baseC0: CFrame } } = {}
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("Motor6D") then
			joints[d.Name] = { motor = d, baseC0 = scaleC0(d.C0, invScale) }
		end
	end

	local coreAtt = model:FindFirstChild("AstralCoreAnchor", true)
	local crownAtt = model:FindFirstChild("AstralCrownAnchor", true)
	local wakeAtt = model:FindFirstChild("AstralWakeAnchor", true)
	local portalAtt = model:FindFirstChild("AstralPortalAnchor", true)
	local tail = model:FindFirstChild("Tail")
	local vfx = model:FindFirstChild("SpecialEffects")

	local handles: CachedRigHandles = {
		joints = joints,
		lastAppliedScale = curScale,
		coreLight = if coreAtt then coreAtt:FindFirstChild("AstralCoreLight") :: PointLight? else nil,
		crownLight = if crownAtt then crownAtt:FindFirstChild("AstralCrownLight") :: PointLight? else nil,
		corePulse = if coreAtt then coreAtt:FindFirstChild("AstralStarlightEmitter") :: ParticleEmitter? else nil,
		runTrail = if wakeAtt then wakeAtt:FindFirstChild("AstralRunTrail") :: ParticleEmitter? else nil,
		ribbon = if tail then tail:FindFirstChild("AstralRibbonTrail") :: Trail? else nil,
		spawnEmitter = if portalAtt then portalAtt:FindFirstChild("AstralPortalParticles") :: ParticleEmitter? else nil,
		portalDisc = if vfx then vfx:FindFirstChild("AstralSpawnPortalDisc") :: BasePart? else nil,
	}
	rigHandleCache[model] = handles
	return handles
end

function CrystalWolfBuilder.StepRig(model: Model, mode: string, now: number, phase: number?)
	if not model or not model.Parent then
		return
	end
	local h = getHandles(model)
	local t = now + (phase or 0)
	local modelScale = model:GetScale()

	local m = mode
	if m == "Ride" then
		m = "Run"
	elseif m == "Roar" then
		m = "Capture"
	elseif m == "HappyJump" then
		m = "Spawn"
	elseif m == "Sit" or m == "Sleep" or m == "StressTest" then
		m = "Idle"
	end

	local torsoD = CFrame.identity
	local headD = CFrame.identity
	local jawD = CFrame.identity
	local tailD = CFrame.identity
	local flD = CFrame.identity
	local frD = CFrame.identity
	local blD = CFrame.identity
	local brD = CFrame.identity

	local showTrail = false
	local showPortal = false
	local portalSpin = t * 2.4
	local portalAlpha = 1
	local coreBrightness = 1.9
	local coreRate = 9

	if m == "Idle" then
		local br = math.sin(t * 2.2)
		torsoD = CFrame.new(0, br * 0.04 * modelScale, 0) * CFrame.Angles(math.rad(br * 1.4), 0, 0)
		headD = CFrame.Angles(math.rad(-br * 2.0 + math.sin(t * 1.1) * 1.5), math.rad(math.sin(t * 0.8) * 6.5), math.rad(math.sin(t * 0.8) * 2.2))
		jawD = CFrame.Angles(math.rad(-1.5 - math.max(0, br) * 4.0), 0, 0)
		tailD = CFrame.Angles(math.rad(math.sin(t * 2.2) * 3.5), math.rad(math.sin(t * 2.8) * 11), 0)
		coreBrightness = 1.7 + 0.45 * (0.5 + 0.5 * br)

	elseif m == "Walk" then
		local sw = t * 6.4
		local sA = math.sin(sw) * 26
		local sB = -sA
		local bob = math.abs(math.cos(sw)) * 0.08 * modelScale
		torsoD = CFrame.new(0, bob, 0) * CFrame.Angles(math.rad(math.cos(sw * 2) * 2.2), math.rad(math.sin(sw) * 2.5), math.rad(math.sin(sw) * 1.8))
		headD = CFrame.Angles(math.rad(math.sin(sw * 2) * 3.0), math.rad(-math.sin(sw) * 3.5), 0)
		jawD = CFrame.Angles(math.rad(-3 - math.max(0, math.sin(t * 3)) * 5), 0, 0)
		tailD = CFrame.Angles(math.rad(4 + math.sin(sw * 2) * 4), math.rad(math.sin(sw) * 14), 0)
		flD = CFrame.Angles(math.rad(sA), 0, 0)
		brD = CFrame.Angles(math.rad(sA), 0, 0)
		frD = CFrame.Angles(math.rad(sB), 0, 0)
		blD = CFrame.Angles(math.rad(sB), 0, 0)
		coreBrightness = 2.15
		coreRate = 11

	elseif m == "Run" then
		local sw = t * 10.8
		local fPhase = math.sin(sw)
		local bPhase = math.sin(sw - 0.75)
		local boundY = math.max(0, math.sin(sw + 0.4)) * 0.24 * modelScale
		torsoD = CFrame.new(0, boundY, 0) * CFrame.Angles(math.rad(math.cos(sw) * 7.5 - 2.0), math.rad(math.sin(sw) * 2.5), 0)
		headD = CFrame.Angles(math.rad(-math.cos(sw) * 5.0 - 4.0), 0, 0)
		jawD = CFrame.Angles(math.rad(-8 - math.max(0, fPhase) * 8), 0, 0)
		tailD = CFrame.Angles(math.rad(-6 + math.cos(sw) * 10), math.rad(math.sin(sw * 0.5) * 8), 0)
		flD = CFrame.Angles(math.rad(fPhase * 38), 0, 0)
		frD = CFrame.Angles(math.rad(math.sin(sw + 0.35) * 38), 0, 0)
		blD = CFrame.Angles(math.rad(bPhase * 40), 0, 0)
		brD = CFrame.Angles(math.rad(math.sin(sw - 0.4) * 40), 0, 0)
		showTrail = true
		coreBrightness = 2.85
		coreRate = 18

	elseif m == "Fly" or m == "Mount" then
		local sw = t * 5.2
		local hover = math.sin(t * 2.8)
		torsoD = CFrame.new(0, (0.28 + hover * 0.14) * modelScale, 0) * CFrame.Angles(math.rad(-3 + math.cos(t * 2.8) * 3.5), 0, 0)
		headD = CFrame.Angles(math.rad(4 + hover * 3.5), math.rad(math.sin(t * 1.4) * 5), 0)
		jawD = CFrame.Angles(math.rad(-5 - math.max(0, hover) * 5), 0, 0)
		tailD = CFrame.Angles(math.rad(6 + math.sin(sw) * 8), math.rad(math.sin(sw * 0.7) * 12), 0)
		flD = CFrame.Angles(math.rad(-22 + math.sin(sw) * 14), 0, 0)
		frD = CFrame.Angles(math.rad(-22 - math.sin(sw) * 14), 0, 0)
		blD = CFrame.Angles(math.rad(20 - math.sin(sw) * 14), 0, 0)
		brD = CFrame.Angles(math.rad(20 + math.sin(sw) * 14), 0, 0)
		showTrail = true
		coreBrightness = 2.6
		coreRate = 15

	elseif m == "Treadmill" then
		local sw = t * 12.2
		local sA = math.sin(sw) * 40
		local sB = -sA
		torsoD = CFrame.new(0, math.abs(math.cos(sw)) * 0.14 * modelScale, 0) * CFrame.Angles(math.rad(-4), 0, 0)
		headD = CFrame.Angles(math.rad(3 + math.sin(sw * 2) * 3), 0, 0)
		jawD = CFrame.Angles(math.rad(-8 - math.max(0, math.sin(t * 6)) * 8), 0, 0)
		tailD = CFrame.Angles(math.rad(-4), math.rad(math.sin(sw) * 14), 0)
		flD = CFrame.Angles(math.rad(sA), 0, 0)
		brD = CFrame.Angles(math.rad(sA), 0, 0)
		frD = CFrame.Angles(math.rad(sB), 0, 0)
		blD = CFrame.Angles(math.rad(sB), 0, 0)
		showTrail = true
		coreBrightness = 2.8
		coreRate = 17

	elseif m == "Spawn" then
		local prog = math.clamp((t % 2.6) / 2.2, 0, 1)
		local lift = (1 - prog) * 1.3 * modelScale
		local rear = (1 - prog)
		torsoD = CFrame.new(0, lift, 0) * CFrame.Angles(math.rad(rear * 14), 0, 0)
		headD = CFrame.Angles(math.rad(rear * 18 + math.sin(t * 4) * 4 * rear), 0, 0)
		jawD = CFrame.Angles(math.rad(-18 * rear), 0, 0)
		tailD = CFrame.Angles(math.rad(10 * rear), math.rad(math.sin(t * 7) * 14), 0)
		flD = CFrame.Angles(math.rad(-26 * rear), 0, 0)
		frD = CFrame.Angles(math.rad(-20 * rear), 0, 0)
		blD = CFrame.Angles(math.rad(12 * rear), 0, 0)
		brD = CFrame.Angles(math.rad(12 * rear), 0, 0)
		showPortal = true
		portalAlpha = if prog < 0.85 then 0.22 else (0.22 + (prog - 0.85) / 0.15 * 0.78)
		coreBrightness = 3.5 - prog * 1.2
		coreRate = 22

	elseif m == "Capture" then
		local thr = math.sin(t * 11.0)
		local pulse = 0.5 + 0.5 * math.sin(t * 9.0)
		torsoD = CFrame.new(0, math.abs(math.cos(t * 9)) * 0.14 * modelScale, 0) * CFrame.Angles(math.rad(8 + thr * 4), math.rad(thr * 6), 0)
		headD = CFrame.Angles(math.rad(16 + thr * 5), math.rad(-thr * 8), 0)
		jawD = CFrame.Angles(math.rad(-22 - math.max(0, math.sin(t * 14)) * 10), 0, 0)
		tailD = CFrame.Angles(math.rad(8), math.rad(-thr * 22), 0)
		flD = CFrame.Angles(math.rad(-24 + thr * 18), 0, 0)
		frD = CFrame.Angles(math.rad(-24 - thr * 18), 0, 0)
		blD = CFrame.Angles(math.rad(14), 0, 0)
		brD = CFrame.Angles(math.rad(14), 0, 0)
		coreBrightness = 2.0 + pulse * 3.2
		coreRate = math.floor(14 + pulse * 22)
	end

	local deltas: { [string]: CFrame } = {
		RootJoint = torsoD,
		HeadJoint = headD,
		JawJoint = jawD,
		TailJoint = tailD,
		FrontLegLJoint = flD,
		FrontLegRJoint = frD,
		HindLegLJoint = blD,
		HindLegRJoint = brD,
	}

	local heldOverhead = (model:GetAttribute("_HeldOverhead") == true)
	h.lastAppliedScale = modelScale
	for jName, entry in pairs(h.joints) do
		local mot = entry.motor
		if mot.Parent then
			local baseScaled = scaleC0(entry.baseC0, modelScale)
			local d = deltas[jName]
			if heldOverhead then
				if mot.C0 ~= baseScaled then
					mot.C0 = baseScaled
				end
				mot.Transform = d or CFrame.identity
			else
				mot.C0 = if d then (baseScaled * d) else baseScaled
				if mot.Transform ~= CFrame.identity then
					mot.Transform = CFrame.identity
				end
			end
		end
	end

	if h.coreLight then
		h.coreLight.Brightness = coreBrightness
	end
	if h.crownLight then
		h.crownLight.Brightness = coreBrightness * 0.72
	end
	if h.corePulse then
		h.corePulse.Rate = coreRate
	end
	if h.runTrail then
		h.runTrail.Enabled = showTrail
	end
	if h.ribbon then
		h.ribbon.Enabled = showTrail
	end
	if h.spawnEmitter then
		h.spawnEmitter.Enabled = showPortal
	end
	if h.portalDisc then
		h.portalDisc.Transparency = if showPortal then portalAlpha else 1
		local root = model.PrimaryPart
		if root and showPortal then
			local baseP = root.Position + Vector3.new(0, 0.08 * modelScale, 0)
			h.portalDisc.CFrame = CFrame.new(baseP) * CFrame.Angles(0, portalSpin, math.rad(90))
		end
	end
end

return CrystalWolfBuilder
