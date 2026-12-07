--!strict
-- AncientCelestialGuardianBuilder.luau
-- Builds the Blender-sculpted Primordial Dragon pet ("Ancient Celestial Guardian") with:
--   - Server-side CreateDataModelContentAsync prebuilding into ReplicatedStorage.Prefabs
--   - FixedSize EditableMesh retention fallback for Edit-mode & offline inspection
--   - 14-bone articulated Motor6D rig (Torso, ChestCore, Head, Jaw, Halo, Shards, Wings, 4 Legs, 2-seg Tail)
--   - Mutation tinting + RainbowTarget tagging
--   - Custom StepRig covering all 7 animations + VFX:
--       Idle, Walk, Run (Ride), Mount (Fly), Treadmill, Spawn (Cosmic Portal), Capture (Resistance Pulse / Roar)

local AssetService = game:GetService("AssetService")
local EncodingService = game:GetService("EncodingService")
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Types = require(ReplicatedStorage.Shared.Types)
local RigCore = require(ReplicatedStorage.Modules.VoxelPets.RigCore)

local AncientCelestialGuardianBuilder = {}

local TEMPLATE_NAME = "AncientCelestialGuardianTemplate"
local READY_ATTR = "AncientCelestialGuardianReady"

-- Exact Roblox-space Halo normal matching Blender Rx(+32 deg) * (0,1,0) via (x, z, -y)
local HALO_NORMAL = Vector3.new(0, 0.529919, -0.848048).Unit

local TEX_SPARK_STAR = "rbxassetid://14032952906"
local TEX_CORE_GLOW = "rbxassetid://1360388830"
local TEX_ENERGY_TRAIL = "rbxassetid://80274190343663"

local C_VIOLET = Color3.fromRGB(165, 42, 255)
local C_MAGENTA = Color3.fromRGB(255, 68, 240)
local C_GOLD = Color3.fromRGB(255, 204, 72)
local C_WHITE = Color3.fromRGB(255, 238, 255)

local BONE_PARENTS: { [string]: { parent: string, joint: string } } = {
	Torso = { parent = "HumanoidRootPart", joint = "RootJoint" },
	ChestCore = { parent = "Torso", joint = "ChestCoreJoint" },
	Head = { parent = "Torso", joint = "HeadJoint" },
	Jaw = { parent = "Head", joint = "JawJoint" },
	Halo = { parent = "Head", joint = "HaloJoint" },
	Shards = { parent = "Head", joint = "ShardsJoint" },
	Wing_L = { parent = "Torso", joint = "WingLJoint" },
	Wing_R = { parent = "Torso", joint = "WingRJoint" },
	Leg_FL = { parent = "Torso", joint = "LegFLJoint" },
	Leg_FR = { parent = "Torso", joint = "LegFRJoint" },
	Leg_BL = { parent = "Torso", joint = "LegBLJoint" },
	Leg_BR = { parent = "Torso", joint = "LegBRJoint" },
	Tail_1 = { parent = "Torso", joint = "Tail1Joint" },
	Tail_2 = { parent = "Tail_1", joint = "Tail2Joint" },
}

local BONE_ORDER = {
	"Torso",
	"ChestCore",
	"Head",
	"Jaw",
	"Halo",
	"Shards",
	"Wing_L",
	"Wing_R",
	"Leg_FL",
	"Leg_FR",
	"Leg_BL",
	"Leg_BR",
	"Tail_1",
	"Tail_2",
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
	local geomMod = script.Parent:WaitForChild("AncientCelestialGuardianGeometry") :: ModuleScript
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
	part.Reflectance = if boneName == "Halo" then 0.25 else 0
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
	rootPart.Size = Vector3.new(1.8, 1.5, 2.6)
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
			local boneSize = if boneName == "Torso" then Vector3.new(1.5, 1.2, 2.2) else Vector3.new(0.28, 0.28, 0.28)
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

	-- Wire Motor6D hierarchy at exact JSON bone pivots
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
		and m:FindFirstChild("ChestCore") ~= nil
	then
		return m
	end
	return nil
end

function AncientCelestialGuardianBuilder.PrebuildServerTemplate(): Model?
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
		warn("[AncientCelestialGuardianBuilder] PrebuildServerTemplate failed:", result)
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
			error("[AncientCelestialGuardianBuilder] Local template build failed")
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
		error("[AncientCelestialGuardianBuilder] Build failed: " .. tostring(result))
	end
end

local function attachRuntimeVFX(model: Model, lowVFX: boolean)
	local chestCore = model:FindFirstChild("ChestCore")
	local torso = model:FindFirstChild("Torso")
	local root = model.PrimaryPart

	local vfxFolder = Instance.new("Folder")
	vfxFolder.Name = "SpecialEffects"
	vfxFolder.Parent = model

	-- 1. Chest Core light & pulse emitter (attached to ChestCore bone)
	if chestCore and chestCore:IsA("BasePart") then
		local coreAtt = Instance.new("Attachment")
		coreAtt.Name = "CoreVFXAnchor"
		coreAtt.Position = Vector3.new(0, 0, -0.15)
		coreAtt.Parent = chestCore

		local coreLight = Instance.new("PointLight")
		coreLight.Name = "CoreLight"
		coreLight.Color = Color3.fromRGB(224, 72, 255)
		coreLight.Brightness = 1.8
		coreLight.Range = 9
		coreLight.Parent = coreAtt

		local corePulse = Instance.new("ParticleEmitter")
		corePulse.Name = "CorePulseEmitter"
		corePulse.Texture = TEX_CORE_GLOW
		corePulse.Color = ColorSequence.new(C_MAGENTA, C_WHITE)
		corePulse.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.25),
			NumberSequenceKeypoint.new(0.45, 0.55),
			NumberSequenceKeypoint.new(1, 0),
		})
		corePulse.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.25),
			NumberSequenceKeypoint.new(1, 1),
		})
		corePulse.Lifetime = NumberRange.new(0.45, 0.85)
		corePulse.Speed = NumberRange.new(1.2, 3.0)
		corePulse.SpreadAngle = Vector2.new(35, 35)
		corePulse.Rate = if lowVFX then 3 else 7
		corePulse.LightEmission = 1
		corePulse.Enabled = true
		corePulse.Parent = coreAtt
	end

	-- 2. Run purple energy trail (particles + Ribbon Trail on Torso)
	if torso and torso:IsA("BasePart") then
		local trailAtt = Instance.new("Attachment")
		trailAtt.Name = "RunTrailAnchor"
		trailAtt.Position = Vector3.new(0, -0.05, 0.65)
		trailAtt.Parent = torso

		local runTrail = Instance.new("ParticleEmitter")
		runTrail.Name = "CosmicRunTrail"
		runTrail.Texture = TEX_SPARK_STAR
		runTrail.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, C_WHITE),
			ColorSequenceKeypoint.new(0.4, C_MAGENTA),
			ColorSequenceKeypoint.new(1, C_VIOLET),
		})
		runTrail.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.55),
			NumberSequenceKeypoint.new(0.5, 0.35),
			NumberSequenceKeypoint.new(1, 0),
		})
		runTrail.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.15),
			NumberSequenceKeypoint.new(1, 1),
		})
		runTrail.Lifetime = NumberRange.new(0.45, 0.85)
		runTrail.Speed = NumberRange.new(1.5, 4.5)
		runTrail.SpreadAngle = Vector2.new(36, 22)
		runTrail.EmissionDirection = Enum.NormalId.Back
		runTrail.Rate = if lowVFX then 14 else 28
		runTrail.LightEmission = 0.95
		runTrail.Enabled = false
		runTrail.Parent = trailAtt

		local a0 = Instance.new("Attachment")
		a0.Name = "CosmicRibbonA0"
		a0.Position = Vector3.new(-0.55, 0.15, 0.85)
		a0.Parent = torso

		local a1 = Instance.new("Attachment")
		a1.Name = "CosmicRibbonA1"
		a1.Position = Vector3.new(0.55, 0.15, 0.85)
		a1.Parent = torso

		local ribbon = Instance.new("Trail")
		ribbon.Name = "CosmicRibbonTrail"
		ribbon.Attachment0 = a0
		ribbon.Attachment1 = a1
		ribbon.Texture = TEX_ENERGY_TRAIL
		ribbon.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, C_WHITE),
			ColorSequenceKeypoint.new(0.35, C_MAGENTA),
			ColorSequenceKeypoint.new(1, C_VIOLET),
		})
		ribbon.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.25),
			NumberSequenceKeypoint.new(0.65, 0.55),
			NumberSequenceKeypoint.new(1, 1),
		})
		ribbon.Lifetime = 0.55
		ribbon.MinLength = 0.12
		ribbon.LightEmission = 0.95
		ribbon.FaceCamera = true
		ribbon.Enabled = false
		ribbon.Parent = torso
	end

	-- 3. Cosmic Spawn Portal (active during "Spawn" mode only)
	if root and root:IsA("BasePart") then
		local portalDisc = Instance.new("Part")
		portalDisc.Name = "CosmicSpawnPortalDisc"
		portalDisc.Shape = Enum.PartType.Cylinder
		portalDisc.Size = Vector3.new(0.14, 7.6, 7.6)
		portalDisc.CFrame = root.CFrame * CFrame.new(0, 0.08, 0) * CFrame.Angles(0, 0, math.rad(90))
		portalDisc.Color = Color3.fromRGB(110, 28, 220)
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
		portalAtt.Name = "CosmicSpawnPortalAnchor"
		portalAtt.Position = Vector3.new(0, 0.12, 0)
		portalAtt.Parent = root

		local spawnEmitter = Instance.new("ParticleEmitter")
		spawnEmitter.Name = "CosmicPortalParticles"
		spawnEmitter.Texture = TEX_SPARK_STAR
		spawnEmitter.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, C_MAGENTA),
			ColorSequenceKeypoint.new(0.5, C_VIOLET),
			ColorSequenceKeypoint.new(1, C_GOLD),
		})
		spawnEmitter.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.45),
			NumberSequenceKeypoint.new(0.5, 0.72),
			NumberSequenceKeypoint.new(1, 0),
		})
		spawnEmitter.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.1),
			NumberSequenceKeypoint.new(1, 1),
		})
		spawnEmitter.Lifetime = NumberRange.new(0.7, 1.3)
		spawnEmitter.Speed = NumberRange.new(2.2, 5.2)
		spawnEmitter.SpreadAngle = Vector2.new(35, 35)
		spawnEmitter.Shape = Enum.ParticleEmitterShape.Cylinder
		spawnEmitter.ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward
		spawnEmitter.Rate = if lowVFX then 16 else 36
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
	local tintColor = ctx.mutColor or C_VIOLET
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

function AncientCelestialGuardianBuilder.PopulateVoxelModel(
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
	targetModel:SetAttribute("CustomStepSpecies", "AncientCelestialGuardian")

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

	if ctx.active and not isStatic then
		local hl = Instance.new("Highlight")
		hl.Name = "MutationHighlight"
		hl.Adornee = targetModel
		hl.DepthMode = Enum.HighlightDepthMode.Occluded
		hl.FillColor = ctx.mutColor
		hl.FillTransparency = if ctx.mutation == "Shadow" or ctx.mutation == "Void" then 0.36 else 0.58
		hl.OutlineColor = ctx.mutColor
		hl.OutlineTransparency = 0.14
		if ctx.mutation == "Rainbow" then
			hl:SetAttribute("RainbowHighlight", true)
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
	-- Normalize baseC0 to unscaled 1.0 space so Model:ScaleTo(effScale) is NEVER applied twice!
	local curScale = math.max(0.001, model:GetScale())
	local invScale = 1 / curScale
	local joints: { [string]: { motor: Motor6D, baseC0: CFrame } } = {}
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("Motor6D") then
			joints[d.Name] = { motor = d, baseC0 = scaleC0(d.C0, invScale) }
		end
	end
	local coreAtt = model:FindFirstChild("CoreVFXAnchor", true)
	local runAtt = model:FindFirstChild("RunTrailAnchor", true)
	local portalAtt = model:FindFirstChild("CosmicSpawnPortalAnchor", true)
	local torso = model:FindFirstChild("Torso")
	local vfx = model:FindFirstChild("SpecialEffects")

	local handles: CachedRigHandles = {
		joints = joints,
		lastAppliedScale = curScale,
		coreLight = if coreAtt then coreAtt:FindFirstChild("CoreLight") :: PointLight? else nil,
		corePulse = if coreAtt then coreAtt:FindFirstChild("CorePulseEmitter") :: ParticleEmitter? else nil,
		runTrail = if runAtt then runAtt:FindFirstChild("CosmicRunTrail") :: ParticleEmitter? else nil,
		ribbon = if torso then torso:FindFirstChild("CosmicRibbonTrail") :: Trail? else nil,
		spawnEmitter = if portalAtt then portalAtt:FindFirstChild("CosmicPortalParticles") :: ParticleEmitter? else nil,
		portalDisc = if vfx then vfx:FindFirstChild("CosmicSpawnPortalDisc") :: BasePart? else nil,
	}
	rigHandleCache[model] = handles
	return handles
end

-- Drives all 7 requested animation modes + VoxelPets alias modes cleanly with VFX
function AncientCelestialGuardianBuilder.StepRig(model: Model, mode: string, now: number, phase: number?)
	if not model or not model.Parent then
		return
	end
	local h = getHandles(model)
	local t = now + (phase or 0)
	local modelScale = model:GetScale()

	-- Map standard VoxelPets modes onto Ancient Celestial Guardian's bespoke modes
	local m = mode
	if m == "Ride" then
		m = "Fly"
	elseif m == "Roar" then
		m = "Capture"
	elseif m == "HappyJump" then
		m = "Spawn"
	elseif m == "Sit" or m == "Sleep" or m == "StressTest" then
		m = "Idle"
	end

	local torsoD = CFrame.identity
	local chestD = CFrame.identity
	local headD = CFrame.identity
	local jawD = CFrame.identity
	local wingLD = CFrame.identity
	local wingRD = CFrame.identity
	local flD = CFrame.identity
	local frD = CFrame.identity
	local blD = CFrame.identity
	local brD = CFrame.identity
	local t1D = CFrame.identity
	local t2D = CFrame.identity
	local haloD = CFrame.fromAxisAngle(HALO_NORMAL, t * 1.15)
	local shardsD = CFrame.fromAxisAngle(HALO_NORMAL, -t * 1.65) * CFrame.new(0, math.sin(t * 2.8) * 0.08 * modelScale, 0)

	local showTrail = false
	local showPortal = false
	local portalSpin = t * 2.4
	local portalAlpha = 1
	local coreBrightness = 1.6
	local coreRate = 6

	if m == "Idle" then
		local br = math.sin(t * 2.2)
		torsoD = CFrame.new(0, br * 0.06 * modelScale, 0) * CFrame.Angles(math.rad(br * 1.5), 0, 0)
		chestD = CFrame.new(0, 0, -math.max(0, br) * 0.04 * modelScale)
		headD = CFrame.Angles(math.rad(br * 2.2), math.rad(math.sin(t * 0.9) * 5), 0)
		jawD = CFrame.Angles(math.rad(math.max(0, br) * 3.5), 0, 0)
		t1D = CFrame.Angles(math.rad(br * 3), math.rad(math.sin(t * 1.8) * 9), 0)
		t2D = CFrame.Angles(math.rad(math.cos(t * 1.8) * 5), math.rad(math.sin(t * 1.8 - 0.8) * 14), 0)
		local wf = math.rad(3 + math.sin(t * 2.0) * 4)
		wingLD = CFrame.Angles(0, wf, wf * 0.4)
		wingRD = CFrame.Angles(0, -wf, -wf * 0.4)

	elseif m == "Walk" then
		local g = t * 5.2
		local sFL = math.sin(g)
		local sFR = math.sin(g + math.pi)
		torsoD = CFrame.new(0, math.abs(math.cos(g)) * 0.09 * modelScale, 0) * CFrame.Angles(0, 0, math.rad(sFL * 2.2))
		headD = CFrame.Angles(math.rad(math.sin(g * 2) * 3.5), math.rad(-sFL * 3.5), 0)
		flD = CFrame.new(0, math.max(0, math.cos(g)) * 0.14 * modelScale, 0) * CFrame.Angles(math.rad(sFL * 26), 0, 0)
		frD = CFrame.new(0, math.max(0, math.cos(g + math.pi)) * 0.14 * modelScale, 0) * CFrame.Angles(math.rad(sFR * 26), 0, 0)
		blD = CFrame.new(0, math.max(0, math.cos(g + math.pi)) * 0.14 * modelScale, 0) * CFrame.Angles(math.rad(sFR * 26), 0, 0)
		brD = CFrame.new(0, math.max(0, math.cos(g)) * 0.14 * modelScale, 0) * CFrame.Angles(math.rad(sFL * 26), 0, 0)
		t1D = CFrame.Angles(0, math.rad(math.sin(g) * 11), 0)
		t2D = CFrame.Angles(0, math.rad(math.sin(g - 0.7) * 15), 0)
		local wWalk = math.rad(6 + math.sin(g * 2) * 4)
		wingLD = CFrame.Angles(0, wWalk, 0)
		wingRD = CFrame.Angles(0, -wWalk, 0)

	elseif m == "Run" then
		local g = t * 10.5
		local front = math.sin(g)
		local back = math.sin(g + 0.55)
		torsoD = CFrame.new(0, math.abs(math.sin(g)) * 0.18 * modelScale, 0) * CFrame.Angles(math.rad(math.cos(g) * 7), 0, 0)
		headD = CFrame.Angles(math.rad(-4 + math.cos(g) * 5), 0, 0)
		jawD = CFrame.Angles(math.rad(6 + math.max(0, math.sin(g)) * 5), 0, 0)
		flD = CFrame.new(0, math.max(0, math.cos(g)) * 0.22 * modelScale, 0) * CFrame.Angles(math.rad(front * 38), 0, 0)
		frD = CFrame.new(0, math.max(0, math.cos(g + 0.35)) * 0.22 * modelScale, 0) * CFrame.Angles(math.rad(math.sin(g + 0.35) * 38), 0, 0)
		blD = CFrame.new(0, math.max(0, math.cos(g + math.pi)) * 0.22 * modelScale, 0) * CFrame.Angles(math.rad(-back * 38), 0, 0)
		brD = CFrame.new(0, math.max(0, math.cos(g + math.pi + 0.35)) * 0.22 * modelScale, 0) * CFrame.Angles(math.rad(-math.sin(g + 0.35) * 38), 0, 0)
		t1D = CFrame.Angles(math.rad(-8 + math.sin(g) * 8), math.rad(math.sin(g * 0.5) * 8), 0)
		t2D = CFrame.Angles(math.rad(math.cos(g) * 10), 0, 0)
		local wRun = math.rad(14 + math.sin(g) * 10)
		wingLD = CFrame.Angles(0, wRun, math.rad(8))
		wingRD = CFrame.Angles(0, -wRun, math.rad(-8))
		haloD = CFrame.fromAxisAngle(HALO_NORMAL, t * 2.4)
		shardsD = CFrame.fromAxisAngle(HALO_NORMAL, -t * 3.0)
		showTrail = true
		coreBrightness = 2.4
		coreRate = 16

	elseif m == "Fly" then
		-- Aerial celestial dragon flight with sweeping wingbeats, tucked legs & cosmic trail
		local u = t * 3.2
		local hover = math.sin(u)
		local flap = math.sin(u * 1.6)
		torsoD = CFrame.new(0, (0.45 + hover * 0.22) * modelScale, 0)
			* CFrame.Angles(math.rad(-8 + math.cos(u * 1.6) * 4), math.cos(u * 0.5) * 0.04, math.sin(u * 0.5) * 0.03)
		chestD = CFrame.new(0, 0, -math.max(0, flap) * 0.04 * modelScale)
		headD = CFrame.Angles(math.rad(8 + math.sin(u * 1.6 - 0.5) * 3), math.sin(u * 0.5) * 0.06, 0)
		jawD = CFrame.Angles(math.rad(4 + math.max(0, flap) * 4), 0, 0)
		local wYaw = math.rad(-14 - flap * 8)
		local wRoll = math.rad(-14 - flap * 32)
		wingLD = CFrame.Angles(math.rad(6), wYaw, wRoll)
		wingRD = CFrame.Angles(math.rad(6), -wYaw, -wRoll)
		flD = CFrame.Angles(math.rad(-48) + flap * 0.06, 0, -0.06)
		frD = CFrame.Angles(math.rad(-48) - flap * 0.06, 0, 0.06)
		blD = CFrame.Angles(math.rad(-56) - flap * 0.05, 0, -0.05)
		brD = CFrame.Angles(math.rad(-56) + flap * 0.05, 0, 0.05)
		t1D = CFrame.Angles(math.rad(12) + math.sin(u * 1.6) * 0.10, math.sin(u) * 0.16, 0)
		t2D = CFrame.Angles(math.rad(6) + math.sin(u * 1.6 - 0.7) * 0.14, math.sin(u - 0.7) * 0.22, 0)
		haloD = CFrame.fromAxisAngle(HALO_NORMAL, t * 2.2)
		shardsD = CFrame.fromAxisAngle(HALO_NORMAL, -t * 2.8)
		showTrail = true
		coreBrightness = 2.4
		coreRate = 16

	elseif m == "Mount" then
		-- Wings slightly opened in poised regal mount stance (matching PetLab exact sign convention)
		local breath = math.sin(t * 2.4)
		torsoD = CFrame.new(0, breath * 0.05 * modelScale, 0)
		headD = CFrame.Angles(math.rad(4 + breath * 2), math.rad(math.sin(t * 0.8) * 6), 0)
		local wSpreadYaw = math.rad(-14 + math.sin(t * 2.2) * 3)
		local wSpreadRoll = math.rad(-10 - math.sin(t * 2.2) * 2)
		wingLD = CFrame.Angles(0, wSpreadYaw, wSpreadRoll)
		wingRD = CFrame.Angles(0, -wSpreadYaw, -wSpreadRoll)
		t1D = CFrame.Angles(math.rad(4), math.rad(math.sin(t * 1.4) * 7), 0)
		t2D = CFrame.Angles(math.rad(6), math.rad(math.sin(t * 1.4 - 0.6) * 10), 0)
		coreBrightness = 2.0
		coreRate = 10

	elseif m == "Treadmill" then
		-- Fast treadmill sprint loop with wings folded sleekly back
		local g = t * 12.0
		local sFL = math.sin(g)
		local sFR = math.sin(g + math.pi)
		torsoD = CFrame.new(0, math.abs(math.cos(g)) * 0.12 * modelScale, 0) * CFrame.Angles(math.rad(3), 0, 0)
		headD = CFrame.Angles(math.rad(-3 + math.sin(g * 2) * 2.5), 0, 0)
		flD = CFrame.new(0, math.max(0, math.cos(g)) * 0.20 * modelScale, 0) * CFrame.Angles(math.rad(sFL * 34), 0, 0)
		frD = CFrame.new(0, math.max(0, math.cos(g + math.pi)) * 0.20 * modelScale, 0) * CFrame.Angles(math.rad(sFR * 34), 0, 0)
		blD = CFrame.new(0, math.max(0, math.cos(g + math.pi)) * 0.20 * modelScale, 0) * CFrame.Angles(math.rad(sFR * 34), 0, 0)
		brD = CFrame.new(0, math.max(0, math.cos(g)) * 0.20 * modelScale, 0) * CFrame.Angles(math.rad(sFL * 34), 0, 0)
		wingLD = CFrame.Angles(math.rad(-8), math.rad(28), math.rad(22))
		wingRD = CFrame.Angles(math.rad(-8), math.rad(-28), math.rad(-22))
		t1D = CFrame.Angles(math.rad(-4), math.rad(math.sin(g) * 6), 0)
		t2D = CFrame.Angles(0, math.rad(math.sin(g - 0.5) * 9), 0)
		haloD = CFrame.fromAxisAngle(HALO_NORMAL, t * 2.8)
		shardsD = CFrame.fromAxisAngle(HALO_NORMAL, -t * 3.4)
		coreBrightness = 2.3
		coreRate = 12

	elseif m == "Spawn" then
		local prog = math.clamp((t % 2.6) / 2.2, 0, 1)
		local lift = (1 - prog) * 1.4 * modelScale
		torsoD = CFrame.new(0, lift, 0) * CFrame.Angles(math.rad((1 - prog) * -12), 0, 0)
		local wOpen = math.rad(-20 * (1 - prog) + math.sin(t * 6) * 12 * (1 - prog))
		wingLD = CFrame.Angles(0, wOpen, wOpen * 0.6)
		wingRD = CFrame.Angles(0, -wOpen, -wOpen * 0.6)
		headD = CFrame.Angles(math.rad(14 * (1 - prog)), 0, 0)
		jawD = CFrame.Angles(math.rad(18 * (1 - prog)), 0, 0)
		haloD = CFrame.fromAxisAngle(HALO_NORMAL, t * 3.8)
		shardsD = CFrame.fromAxisAngle(HALO_NORMAL, -t * 4.5)
		showPortal = true
		portalAlpha = if prog < 0.85 then 0.22 else (0.22 + (prog - 0.85) / 0.15 * 0.78)
		coreBrightness = 3.2 - prog * 1.0
		coreRate = 20

	elseif m == "Capture" then
		local thrash = math.sin(t * 14.0)
		local pulse = 0.5 + 0.5 * math.sin(t * 9.0)
		torsoD = CFrame.new(thrash * 0.08 * modelScale, math.abs(math.cos(t * 10)) * 0.12 * modelScale, 0) * CFrame.Angles(math.rad(-8), math.rad(thrash * 6), math.rad(thrash * 5))
		headD = CFrame.Angles(math.rad(10 + math.sin(t * 11) * 9), math.rad(-thrash * 18), math.rad(thrash * 8))
		jawD = CFrame.Angles(math.rad(18 + math.sin(t * 16) * 14), 0, 0)
		local flap = math.rad(-14 + math.sin(t * 15) * 16)
		wingLD = CFrame.Angles(0, flap, flap * 0.5)
		wingRD = CFrame.Angles(0, -flap, -flap * 0.5)
		flD = CFrame.Angles(math.rad(-16), 0, math.rad(-10))
		frD = CFrame.Angles(math.rad(-16), 0, math.rad(10))
		blD = CFrame.Angles(math.rad(14), 0, math.rad(-8))
		brD = CFrame.Angles(math.rad(14), 0, math.rad(8))
		t1D = CFrame.Angles(math.rad(8), math.rad(-thrash * 18), 0)
		t2D = CFrame.Angles(math.rad(12), math.rad(-thrash * 24), 0)
		chestD = CFrame.new(0, 0, -pulse * 0.08 * modelScale)
		haloD = CFrame.fromAxisAngle(HALO_NORMAL, t * (2.6 + 1.8 * pulse))
		shardsD = CFrame.fromAxisAngle(HALO_NORMAL, -t * 3.8)
		coreBrightness = 1.6 + pulse * 3.4
		coreRate = math.floor(14 + pulse * 24)
	end

	local deltas: { [string]: CFrame } = {
		RootJoint = torsoD,
		ChestCoreJoint = chestD,
		HeadJoint = headD,
		JawJoint = jawD,
		HaloJoint = haloD,
		ShardsJoint = shardsD,
		WingLJoint = wingLD,
		WingRJoint = wingRD,
		LegFLJoint = flD,
		LegFRJoint = frD,
		LegBLJoint = blD,
		LegBRJoint = brD,
		Tail1Joint = t1D,
		Tail2Joint = t2D,
	}

	-- Directly drive Motor6D.C0 (with Transform = identity) so rigs without Humanoid/AnimationController
	-- always articulate reliably across Stepped, RenderStepped, and BulkMoveTo without physics sleep!
	local heldOverhead = (model:GetAttribute("_HeldOverhead") == true)
	h.lastAppliedScale = modelScale
	for jName, entry in pairs(h.joints) do
		local m = entry.motor
		if m.Parent then
			local baseScaled = scaleC0(entry.baseC0, modelScale)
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

	if h.coreLight then
		h.coreLight.Brightness = coreBrightness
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

return AncientCelestialGuardianBuilder
