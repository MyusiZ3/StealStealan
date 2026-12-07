--!strict
-- StudVoxelModelBuilder.luau
-- Shared factory for Blender/NumPy Stud-Voxel EditableMesh species:
--   - Server-side CreateDataModelContentAsync prebuild into ReplicatedStorage.Prefabs
--   - FixedSize EditableMesh retention fallback for Edit-mode & local tests
--   - Multi-topology Motor6D animation (Quadruped, Winged, Biped, Leviathan, Mammoth)
--   - Elemental frost/void PointLight, sparkle ParticleEmitter, tail/body trail & spawn portal VFX
--   - Full mutation tinting + RainbowTarget + Highlight support

local AssetService = game:GetService("AssetService")
local EncodingService = game:GetService("EncodingService")
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Types = require(ReplicatedStorage.Shared.Types)
local RigCore = require(ReplicatedStorage.Modules.VoxelPets.RigCore)

local StudVoxelModelBuilder = {}

local TEX_SPARK_STAR = "rbxassetid://14032952906"
local TEX_CORE_GLOW = "rbxassetid://1360388830"
local TEX_ENERGY_TRAIL = "rbxassetid://80274190343663"

export type BoneTopology = "Quadruped" | "Winged" | "Biped" | "Leviathan" | "Mammoth"

export type SpeciesBuilderConfig = {
	speciesId: string,
	topology: BoneTopology,
	mountOffset: Vector3,
	rootSize: Vector3?,
	primaryColor: Color3,
	accentColor: Color3,
	secondaryColor: Color3?,
}

export type SpeciesBuilder = {
	PrebuildServerTemplate: () -> Model?,
	PopulateVoxelModel: (targetModel: Model, sizeRatio: number, ctx: RigCore.MutContext, isStatic: boolean, lowVFX: boolean?) -> RigCore.RigSession,
	StepRig: (model: Model, mode: string, now: number, phase: number?) -> (),
}

local TOPOLOGY_MAPS: { [BoneTopology]: { order: { string }, parents: { [string]: { parent: string, joint: string } } } } = {
	Quadruped = {
		order = { "Torso", "Head", "Jaw", "Tail", "FrontLeg_L", "FrontLeg_R", "HindLeg_L", "HindLeg_R" },
		parents = {
			Torso = { parent = "HumanoidRootPart", joint = "RootJoint" },
			Head = { parent = "Torso", joint = "HeadJoint" },
			Jaw = { parent = "Head", joint = "JawJoint" },
			Tail = { parent = "Torso", joint = "TailJoint" },
			FrontLeg_L = { parent = "Torso", joint = "FrontLegLJoint" },
			FrontLeg_R = { parent = "Torso", joint = "FrontLegRJoint" },
			HindLeg_L = { parent = "Torso", joint = "HindLegLJoint" },
			HindLeg_R = { parent = "Torso", joint = "HindLegRJoint" },
		},
	},
	Winged = {
		order = { "Torso", "Head", "Jaw", "Tail", "Wing_L", "Wing_R", "FrontLeg_L", "FrontLeg_R", "HindLeg_L", "HindLeg_R" },
		parents = {
			Torso = { parent = "HumanoidRootPart", joint = "RootJoint" },
			Head = { parent = "Torso", joint = "HeadJoint" },
			Jaw = { parent = "Head", joint = "JawJoint" },
			Tail = { parent = "Torso", joint = "TailJoint" },
			Wing_L = { parent = "Torso", joint = "WingLJoint" },
			Wing_R = { parent = "Torso", joint = "WingRJoint" },
			FrontLeg_L = { parent = "Torso", joint = "FrontLegLJoint" },
			FrontLeg_R = { parent = "Torso", joint = "FrontLegRJoint" },
			HindLeg_L = { parent = "Torso", joint = "HindLegLJoint" },
			HindLeg_R = { parent = "Torso", joint = "HindLegRJoint" },
		},
	},
	Biped = {
		order = { "Torso", "Head", "Arm_L", "Arm_R", "Leg_L", "Leg_R" },
		parents = {
			Torso = { parent = "HumanoidRootPart", joint = "RootJoint" },
			Head = { parent = "Torso", joint = "HeadJoint" },
			Arm_L = { parent = "Torso", joint = "ArmLJoint" },
			Arm_R = { parent = "Torso", joint = "ArmRJoint" },
			Leg_L = { parent = "Torso", joint = "LegLJoint" },
			Leg_R = { parent = "Torso", joint = "LegRJoint" },
		},
	},
	Leviathan = {
		order = { "Torso", "Jaw", "Fin_L", "Fin_R", "Tail_1", "Tail_2", "Caudal" },
		parents = {
			Torso = { parent = "HumanoidRootPart", joint = "RootJoint" },
			Jaw = { parent = "Torso", joint = "JawJoint" },
			Fin_L = { parent = "Torso", joint = "FinLJoint" },
			Fin_R = { parent = "Torso", joint = "FinRJoint" },
			Tail_1 = { parent = "Torso", joint = "Tail1Joint" },
			Tail_2 = { parent = "Tail_1", joint = "Tail2Joint" },
			Caudal = { parent = "Tail_2", joint = "CaudalJoint" },
		},
	},
	Mammoth = {
		order = { "Torso", "Head", "Trunk", "Tail", "FrontLeg_L", "FrontLeg_R", "HindLeg_L", "HindLeg_R" },
		parents = {
			Torso = { parent = "HumanoidRootPart", joint = "RootJoint" },
			Head = { parent = "Torso", joint = "HeadJoint" },
			Trunk = { parent = "Head", joint = "TrunkJoint" },
			Tail = { parent = "Torso", joint = "TailJoint" },
			FrontLeg_L = { parent = "Torso", joint = "FrontLegLJoint" },
			FrontLeg_R = { parent = "Torso", joint = "FrontLegRJoint" },
			HindLeg_L = { parent = "Torso", joint = "HindLegLJoint" },
			HindLeg_R = { parent = "Torso", joint = "HindLegRJoint" },
		},
	},
}

local liveEditableMeshes: { EditableMesh } = {}
local activeBuilders: { [string]: SpeciesBuilder } = {}

local function scaleC0(cf: CFrame, sc: number): CFrame
	if math.abs(sc - 1) < 0.001 then
		return cf
	end
	return (cf - cf.Position) + (cf.Position * sc)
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

local function buildBucketMeshPart(boneName: string, bucketKey: string, payload: string, persistContent: boolean): MeshPart?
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
			pcall(function()
				edit:Destroy()
			end)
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
			pcall(function()
				edit:Destroy()
			end)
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

local function applyMutationStyling(model: Model, ctx: RigCore.MutContext, fallbackAccent: Color3): { BasePart }
	local rainbowParts: { BasePart } = {}
	if not ctx or not ctx.active then
		return rainbowParts
	end
	local tintColor = ctx.mutColor or fallbackAccent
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

type CachedRigHandles = {
	joints: { [string]: { motor: Motor6D, baseC0: CFrame } },
	coreLight: PointLight?,
	corePulse: ParticleEmitter?,
	runTrail: ParticleEmitter?,
	ribbon: Trail?,
	spawnEmitter: ParticleEmitter?,
	portalDisc: BasePart?,
}

local rigHandleCache: { [Model]: CachedRigHandles } = setmetatable({}, { __mode = "k" }) :: any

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
	local coreAtt = model:FindFirstChild("VoxelCoreAnchor", true)
	local wakeAtt = model:FindFirstChild("VoxelWakeAnchor", true)
	local portalAtt = model:FindFirstChild("VoxelPortalAnchor", true)
	local tailPart = model:FindFirstChild("Tail") or model:FindFirstChild("Caudal") or model:FindFirstChild("Torso")
	local vfx = model:FindFirstChild("SpecialEffects")

	local handles: CachedRigHandles = {
		joints = joints,
		coreLight = if coreAtt then coreAtt:FindFirstChild("VoxelCoreLight") :: PointLight? else nil,
		corePulse = if coreAtt then coreAtt:FindFirstChild("VoxelSparkEmitter") :: ParticleEmitter? else nil,
		runTrail = if wakeAtt then wakeAtt:FindFirstChild("VoxelRunTrail") :: ParticleEmitter? else nil,
		ribbon = if tailPart then tailPart:FindFirstChild("VoxelRibbonTrail") :: Trail? else nil,
		spawnEmitter = if portalAtt then portalAtt:FindFirstChild("VoxelPortalParticles") :: ParticleEmitter? else nil,
		portalDisc = if vfx then vfx:FindFirstChild("VoxelSpawnPortalDisc") :: BasePart? else nil,
	}
	rigHandleCache[model] = handles
	return handles
end

local function attachRuntimeVFX(model: Model, cfg: SpeciesBuilderConfig, lowVFX: boolean)
	local vfxFolder = Instance.new("Folder")
	vfxFolder.Name = "SpecialEffects"
	vfxFolder.Parent = model

	local torso = model:FindFirstChild("Torso")
	local root = model:FindFirstChild("HumanoidRootPart")
	local tail = model:FindFirstChild("Tail") or model:FindFirstChild("Caudal") or torso
	local secColor = cfg.secondaryColor or Color3.fromRGB(224, 248, 255)

	if torso and torso:IsA("BasePart") then
		local coreAtt = Instance.new("Attachment")
		coreAtt.Name = "VoxelCoreAnchor"
		coreAtt.Position = Vector3.new(0, 0.25, -0.35)
		coreAtt.Parent = torso

		local coreLight = Instance.new("PointLight")
		coreLight.Name = "VoxelCoreLight"
		coreLight.Color = cfg.accentColor
		coreLight.Range = if lowVFX then 9 else 14
		coreLight.Brightness = 1.9
		coreLight.Shadows = false
		coreLight.Parent = coreAtt

		local sparkle = Instance.new("ParticleEmitter")
		sparkle.Name = "VoxelSparkEmitter"
		sparkle.Texture = TEX_SPARK_STAR
		sparkle.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, secColor),
			ColorSequenceKeypoint.new(0.5, cfg.accentColor),
			ColorSequenceKeypoint.new(1, cfg.primaryColor),
		})
		sparkle.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.14),
			NumberSequenceKeypoint.new(0.45, 0.34),
			NumberSequenceKeypoint.new(1, 0),
		})
		sparkle.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.08),
			NumberSequenceKeypoint.new(1, 1),
		})
		sparkle.Lifetime = NumberRange.new(0.65, 1.35)
		sparkle.Speed = NumberRange.new(0.7, 2.1)
		sparkle.SpreadAngle = Vector2.new(180, 180)
		sparkle.Rate = if lowVFX then 5 else 10
		sparkle.LightEmission = 0.9
		sparkle.Parent = coreAtt
	end

	if tail and tail:IsA("BasePart") then
		local wakeAtt = Instance.new("Attachment")
		wakeAtt.Name = "VoxelWakeAnchor"
		wakeAtt.Position = Vector3.new(0, 0.1, 0.4)
		wakeAtt.Parent = tail

		local runTrail = Instance.new("ParticleEmitter")
		runTrail.Name = "VoxelRunTrail"
		runTrail.Texture = TEX_CORE_GLOW
		runTrail.Color = ColorSequence.new(cfg.accentColor, secColor)
		runTrail.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.38),
			NumberSequenceKeypoint.new(1, 0),
		})
		runTrail.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.15),
			NumberSequenceKeypoint.new(1, 1),
		})
		runTrail.Lifetime = NumberRange.new(0.4, 0.75)
		runTrail.Speed = NumberRange.new(1.2, 3.2)
		runTrail.SpreadAngle = Vector2.new(30, 30)
		runTrail.Rate = if lowVFX then 8 else 18
		runTrail.LightEmission = 0.9
		runTrail.Enabled = false
		runTrail.Parent = wakeAtt

		local a0 = Instance.new("Attachment")
		a0.Name = "VoxelRibbonA0"
		a0.Position = Vector3.new(0, 0.42, 0.45)
		a0.Parent = tail

		local a1 = Instance.new("Attachment")
		a1.Name = "VoxelRibbonA1"
		a1.Position = Vector3.new(0, -0.38, 0.45)
		a1.Parent = tail

		local ribbon = Instance.new("Trail")
		ribbon.Name = "VoxelRibbonTrail"
		ribbon.Attachment0 = a0
		ribbon.Attachment1 = a1
		ribbon.Texture = TEX_ENERGY_TRAIL
		ribbon.Color = ColorSequence.new(secColor, cfg.accentColor)
		ribbon.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.22),
			NumberSequenceKeypoint.new(1, 1),
		})
		ribbon.Lifetime = 0.40
		ribbon.MinLength = 0.08
		ribbon.LightEmission = 0.88
		ribbon.Enabled = false
		ribbon.Parent = tail
	end

	if root and root:IsA("BasePart") then
		local portalDisc = Instance.new("Part")
		portalDisc.Name = "VoxelSpawnPortalDisc"
		portalDisc.Shape = Enum.PartType.Cylinder
		portalDisc.Size = Vector3.new(0.14, 6.4, 6.4)
		portalDisc.CFrame = root.CFrame * CFrame.new(0, 0.08, 0) * CFrame.Angles(0, 0, math.rad(90))
		portalDisc.Color = cfg.accentColor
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

		local pw = Instance.new("WeldConstraint")
		pw.Part0 = root
		pw.Part1 = portalDisc
		pw.Parent = portalDisc

		local portalAtt = Instance.new("Attachment")
		portalAtt.Name = "VoxelPortalAnchor"
		portalAtt.Position = Vector3.new(0, 0.14, 0)
		portalAtt.Parent = root

		local spEm = Instance.new("ParticleEmitter")
		spEm.Name = "VoxelPortalParticles"
		spEm.Texture = TEX_SPARK_STAR
		spEm.Color = ColorSequence.new(secColor, cfg.accentColor)
		spEm.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.40),
			NumberSequenceKeypoint.new(0.5, 0.65),
			NumberSequenceKeypoint.new(1, 0),
		})
		spEm.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.12),
			NumberSequenceKeypoint.new(1, 1),
		})
		spEm.Lifetime = NumberRange.new(0.6, 1.1)
		spEm.Speed = NumberRange.new(2.0, 4.4)
		spEm.SpreadAngle = Vector2.new(35, 35)
		spEm.Shape = Enum.ParticleEmitterShape.Cylinder
		spEm.ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward
		spEm.Rate = if lowVFX then 12 else 26
		spEm.LightEmission = 1
		spEm.Enabled = false
		spEm.Parent = portalAtt
	end
end

function StudVoxelModelBuilder.CreateSpeciesBuilder(cfg: SpeciesBuilderConfig): SpeciesBuilder
	if activeBuilders[cfg.speciesId] then
		return activeBuilders[cfg.speciesId]
	end

	local topo = TOPOLOGY_MAPS[cfg.topology]
	assert(topo, "[StudVoxelModelBuilder] Unknown topology: " .. tostring(cfg.topology))

	local templateName = cfg.speciesId .. "Template"
	local readyAttr = cfg.speciesId .. "Ready"
	local geomModuleName = cfg.speciesId .. "Geometry"

	local decodedCache: { [string]: any }? = nil
	local localCachedTemplate: Model? = nil
	local isBuildingLocal = false
	local localBuildFailed = false

	local function getGeometryData(): { [string]: any }
		if decodedCache then
			return decodedCache
		end
		local geomParent: Instance = script.Parent or ReplicatedStorage:WaitForChild("Modules")
		local geomMod = geomParent:WaitForChild(geomModuleName) :: ModuleScript
		local rawJson = require(geomMod) :: string
		local parsed = HttpService:JSONDecode(rawJson) :: { [string]: any }
		decodedCache = parsed
		return parsed
	end

	local function buildRawTemplate(persistContent: boolean): Model
		local data = getGeometryData()
		local model = Instance.new("Model")
		model.Name = templateName
		model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic

		local meshFolder = Instance.new("Folder")
		meshFolder.Name = "MeshGeometry"
		meshFolder.Parent = model

		local rootPart = Instance.new("Part")
		rootPart.Name = "HumanoidRootPart"
		rootPart.Size = cfg.rootSize or Vector3.new(2.0, 2.2, 3.0)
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
		for _, boneName in ipairs(topo.order) do
			local entry = data[boneName]
			if entry then
				local pArr = entry.p
				local pos = Vector3.new(pArr[1], pArr[2], pArr[3])
				local boneSize = if boneName == "Torso" then Vector3.new(1.2, 1.0, 1.8) else Vector3.new(0.26, 0.26, 0.26)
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

		for _, boneName in ipairs(topo.order) do
			local spec = topo.parents[boneName]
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
		local m = prefabs:FindFirstChild(templateName)
		if m and m:IsA("Model") and m:GetAttribute("BuiltInLiveSession") == true and m:FindFirstChild("HumanoidRootPart") ~= nil and m:FindFirstChild("Torso") ~= nil then
			return m
		end
		return nil
	end

	local builder: SpeciesBuilder = {} :: any

	function builder.PrebuildServerTemplate(): Model?
		local existing = findLiveReplicatedTemplate()
		if existing then
			return existing
		end
		local prefabs = ReplicatedStorage:FindFirstChild("Prefabs")
		if not prefabs then
			local pf = Instance.new("Folder")
			pf.Name = "Prefabs"
			pf.Parent = ReplicatedStorage
			prefabs = pf
		end
		local stale = (prefabs :: Instance):FindFirstChild(templateName)
		if stale then
			stale:Destroy()
		end
		local ok, result = pcall(function()
			return buildRawTemplate(true)
		end)
		if ok and result then
			local m = result :: Model
			m:SetAttribute("BuiltInLiveSession", true)
			m.Parent = prefabs
			ReplicatedStorage:SetAttribute(readyAttr, true)
			return m
		end
		warn("[" .. cfg.speciesId .. "Builder] PrebuildServerTemplate failed:", result)
		return nil
	end

	local function getOrBuildTemplate(): Model
		if localCachedTemplate and localCachedTemplate.Parent == nil then
			return localCachedTemplate
		end
		local rep = findLiveReplicatedTemplate()
		if rep then
			return rep
		end
		if RunService:IsServer() and RunService:IsRunning() then
			local built = builder.PrebuildServerTemplate()
			if built then
				return built
			end
		elseif RunService:IsClient() and RunService:IsRunning() then
			local t0 = os.clock()
			while (os.clock() - t0) < 3.0 do
				local ready = findLiveReplicatedTemplate()
				if ready then
					return ready
				end
				task.wait(0.05)
			end
		end
		while isBuildingLocal do
			task.wait()
		end
		if localCachedTemplate then
			return localCachedTemplate
		end
		if localBuildFailed then
			error("[" .. cfg.speciesId .. "Builder] Local template build failed")
		end
		isBuildingLocal = true
		local ok, result = pcall(function()
			return buildRawTemplate(false)
		end)
		isBuildingLocal = false
		if not ok then
			localBuildFailed = true
			error("[" .. cfg.speciesId .. "Builder] Build failed: " .. tostring(result))
		end
		localCachedTemplate = result :: Model
		return localCachedTemplate :: Model
	end

	function builder.PopulateVoxelModel(targetModel: Model, sizeRatio: number, ctx: RigCore.MutContext, isStatic: boolean, lowVFX: boolean?): RigCore.RigSession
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
		targetModel:SetAttribute("CustomStepSpecies", cfg.speciesId)
		targetModel:SetAttribute("CustomMountLocalOffset", cfg.mountOffset)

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
			attachRuntimeVFX(targetModel, cfg, lowVFX == true)
		end

		local rainbowParts = applyMutationStyling(targetModel, ctx, cfg.accentColor)
		if not isStatic then
			local hl = Instance.new("Highlight")
			hl.Name = if ctx.active then "MutationHighlight" else "VoxelAuraHighlight"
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
				hl.FillColor = cfg.primaryColor
				hl.FillTransparency = 1.0
				hl.OutlineColor = cfg.accentColor
				hl.OutlineTransparency = 0.36
			end
			hl.Parent = targetModel
		end

		local boneSet: { [string]: boolean } = { Root = true }
		for _, bName in ipairs(topo.order) do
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

	function builder.StepRig(model: Model, mode: string, now: number, phase: number?)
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

		local d: { [string]: CFrame } = {}
		local showTrail = false
		local showPortal = false
		local portalAlpha = 1.0
		local portalSpin = t * 2.4
		local coreBrightness = 1.9
		local coreRate = 9

		if m == "Idle" then
			local br = math.sin(t * 2.2)
			d.RootJoint = CFrame.new(0, br * 0.04 * modelScale, 0) * CFrame.Angles(math.rad(br * 1.4), 0, 0)
			d.HeadJoint = CFrame.Angles(math.rad(-br * 2.0 + math.sin(t * 1.1) * 1.4), math.rad(math.sin(t * 0.8) * 6.0), 0)
			d.JawJoint = CFrame.Angles(math.rad(-1.5 - math.max(0, br) * 4.0), 0, 0)
			d.TrunkJoint = CFrame.Angles(math.rad(math.sin(t * 1.6) * 8.0), math.rad(math.sin(t * 1.1) * 6.0), 0)
			d.WingLJoint = CFrame.Angles(0, math.rad(-8), math.rad(-10 + br * 8))
			d.WingRJoint = CFrame.Angles(0, math.rad(8), math.rad(10 - br * 8))
			d.FinLJoint = CFrame.Angles(0, 0, math.rad(-6 + br * 5))
			d.FinRJoint = CFrame.Angles(0, 0, math.rad(6 - br * 5))
			d.TailJoint = CFrame.Angles(math.rad(math.sin(t * 2.2) * 3.5), math.rad(math.sin(t * 2.8) * 10), 0)
			d.Tail1Joint = CFrame.Angles(0, math.rad(math.sin(t * 2.5) * 8), 0)
			d.Tail2Joint = CFrame.Angles(0, math.rad(math.sin(t * 2.5 - 0.8) * 11), 0)
			d.CaudalJoint = CFrame.Angles(0, math.rad(math.sin(t * 2.5 - 1.5) * 14), 0)
			coreBrightness = 1.7 + 0.4 * (0.5 + 0.5 * br)
		elseif m == "Walk" then
			local sw = t * 6.4
			local sA = math.sin(sw) * 24
			local sB = -sA
			local bob = math.abs(math.cos(sw)) * 0.08 * modelScale
			d.RootJoint = CFrame.new(0, bob, 0) * CFrame.Angles(math.rad(math.cos(sw * 2) * 2.0), math.rad(math.sin(sw) * 2.5), math.rad(math.sin(sw) * 1.8))
			d.HeadJoint = CFrame.Angles(math.rad(math.sin(sw * 2) * 3.0), math.rad(-math.sin(sw) * 3.5), 0)
			d.JawJoint = CFrame.Angles(math.rad(-3 - math.max(0, math.sin(t * 3)) * 5), 0, 0)
			d.TrunkJoint = CFrame.Angles(math.rad(8 + math.sin(sw) * 10), math.rad(math.sin(sw * 0.5) * 7), 0)
			d.FrontLegLJoint = CFrame.Angles(math.rad(sA), 0, 0)
			d.HindLegRJoint = CFrame.Angles(math.rad(sA), 0, 0)
			d.FrontLegRJoint = CFrame.Angles(math.rad(sB), 0, 0)
			d.HindLegLJoint = CFrame.Angles(math.rad(sB), 0, 0)
			d.ArmLJoint = CFrame.Angles(math.rad(sA * 0.9), 0, 0)
			d.ArmRJoint = CFrame.Angles(math.rad(sB * 0.9), 0, 0)
			d.LegLJoint = CFrame.Angles(math.rad(sB), 0, 0)
			d.LegRJoint = CFrame.Angles(math.rad(sA), 0, 0)
			d.WingLJoint = CFrame.Angles(0, math.rad(-10), math.rad(-14 + math.sin(sw) * 10))
			d.WingRJoint = CFrame.Angles(0, math.rad(10), math.rad(14 - math.sin(sw) * 10))
			d.FinLJoint = CFrame.Angles(0, 0, math.rad(-8 + math.sin(sw) * 10))
			d.FinRJoint = CFrame.Angles(0, 0, math.rad(8 - math.sin(sw) * 10))
			d.TailJoint = CFrame.Angles(math.rad(4), math.rad(math.sin(sw) * 13), 0)
			d.Tail1Joint = CFrame.Angles(0, math.rad(math.sin(sw) * 13), 0)
			d.Tail2Joint = CFrame.Angles(0, math.rad(math.sin(sw - 0.9) * 18), 0)
			d.CaudalJoint = CFrame.Angles(0, math.rad(math.sin(sw - 1.7) * 22), 0)
			coreBrightness = 2.15
			coreRate = 11
		elseif m == "Run" or m == "Treadmill" then
			local sw = t * (if m == "Treadmill" then 11.8 else 10.4)
			local fPhase = math.sin(sw)
			local bPhase = math.sin(sw - 0.7)
			local boundY = math.max(0, math.sin(sw + 0.4)) * 0.22 * modelScale
			d.RootJoint = CFrame.new(0, boundY, 0) * CFrame.Angles(math.rad(math.cos(sw) * 6.5 - 2.0), math.rad(math.sin(sw) * 2.5), 0)
			d.HeadJoint = CFrame.Angles(math.rad(-math.cos(sw) * 4.5 - 3.0), 0, 0)
			d.JawJoint = CFrame.Angles(math.rad(-8 - math.max(0, fPhase) * 8), 0, 0)
			d.TrunkJoint = CFrame.Angles(math.rad(16 + math.sin(sw) * 14), 0, 0)
			d.FrontLegLJoint = CFrame.Angles(math.rad(fPhase * 36), 0, 0)
			d.FrontLegRJoint = CFrame.Angles(math.rad(math.sin(sw + 0.35) * 36), 0, 0)
			d.HindLegLJoint = CFrame.Angles(math.rad(bPhase * 38), 0, 0)
			d.HindLegRJoint = CFrame.Angles(math.rad(math.sin(sw - 0.4) * 38), 0, 0)
			d.ArmLJoint = CFrame.Angles(math.rad(fPhase * 38), 0, 0)
			d.ArmRJoint = CFrame.Angles(math.rad(-fPhase * 38), 0, 0)
			d.LegLJoint = CFrame.Angles(math.rad(-fPhase * 36), 0, 0)
			d.LegRJoint = CFrame.Angles(math.rad(fPhase * 36), 0, 0)
			d.WingLJoint = CFrame.Angles(0, math.rad(-12), math.rad(-8 + math.sin(sw) * 30))
			d.WingRJoint = CFrame.Angles(0, math.rad(12), math.rad(8 - math.sin(sw) * 30))
			d.FinLJoint = CFrame.Angles(0, 0, math.rad(-6 + math.sin(sw) * 16))
			d.FinRJoint = CFrame.Angles(0, 0, math.rad(6 - math.sin(sw) * 16))
			d.TailJoint = CFrame.Angles(math.rad(-5), math.rad(math.sin(sw * 0.8) * 12), 0)
			d.Tail1Joint = CFrame.Angles(0, math.rad(math.sin(sw) * 18), 0)
			d.Tail2Joint = CFrame.Angles(0, math.rad(math.sin(sw - 0.9) * 24), 0)
			d.CaudalJoint = CFrame.Angles(0, math.rad(math.sin(sw - 1.7) * 30), 0)
			showTrail = true
			coreBrightness = 2.8
			coreRate = 17
		elseif m == "Fly" or m == "Mount" then
			local sw = t * 5.6
			local hover = math.sin(t * 2.8)
			d.RootJoint = CFrame.new(0, (0.28 + hover * 0.14) * modelScale, 0) * CFrame.Angles(math.rad(-3 + math.cos(t * 2.8) * 3.5), 0, 0)
			d.HeadJoint = CFrame.Angles(math.rad(4 + hover * 3.5), math.rad(math.sin(t * 1.4) * 5), 0)
			d.JawJoint = CFrame.Angles(math.rad(-5 - math.max(0, hover) * 5), 0, 0)
			d.WingLJoint = CFrame.Angles(0.08, math.rad(-10), math.rad(-12 + math.sin(sw) * 38))
			d.WingRJoint = CFrame.Angles(0.08, math.rad(10), math.rad(12 - math.sin(sw) * 38))
			d.FinLJoint = CFrame.Angles(0, 0, math.rad(-8 + math.sin(sw) * 22))
			d.FinRJoint = CFrame.Angles(0, 0, math.rad(8 - math.sin(sw) * 22))
			d.FrontLegLJoint = CFrame.Angles(math.rad(-20 + math.sin(sw) * 12), 0, 0)
			d.FrontLegRJoint = CFrame.Angles(math.rad(-20 - math.sin(sw) * 12), 0, 0)
			d.HindLegLJoint = CFrame.Angles(math.rad(18 - math.sin(sw) * 12), 0, 0)
			d.HindLegRJoint = CFrame.Angles(math.rad(18 + math.sin(sw) * 12), 0, 0)
			d.TailJoint = CFrame.Angles(math.rad(6), math.rad(math.sin(sw * 0.7) * 12), 0)
			d.Tail1Joint = CFrame.Angles(0, math.rad(math.sin(sw) * 14), 0)
			d.Tail2Joint = CFrame.Angles(0, math.rad(math.sin(sw - 0.9) * 18), 0)
			d.CaudalJoint = CFrame.Angles(0, math.rad(math.sin(sw - 1.6) * 24), 0)
			showTrail = true
			coreBrightness = 2.6
			coreRate = 15
		elseif m == "Spawn" then
			local prog = math.clamp((t % 2.6) / 2.2, 0, 1)
			local rear = 1 - prog
			d.RootJoint = CFrame.new(0, rear * 1.2 * modelScale, 0) * CFrame.Angles(math.rad(rear * 14), 0, 0)
			d.HeadJoint = CFrame.Angles(math.rad(rear * 16 + math.sin(t * 4) * 4 * rear), 0, 0)
			d.JawJoint = CFrame.Angles(math.rad(-16 * rear), 0, 0)
			d.WingLJoint = CFrame.Angles(0, 0, math.rad(-18 - math.sin(t * 8) * 28))
			d.WingRJoint = CFrame.Angles(0, 0, math.rad(18 + math.sin(t * 8) * 28))
			d.TailJoint = CFrame.Angles(0, math.rad(math.sin(t * 7) * 14), 0)
			showPortal = true
			portalAlpha = if prog < 0.85 then 0.25 else (0.25 + (prog - 0.85) / 0.15 * 0.75)
			coreBrightness = 3.2 - prog * 1.1
			coreRate = 20
		elseif m == "Capture" then
			local thr = math.sin(t * 11.0)
			local pulse = 0.5 + 0.5 * math.sin(t * 9.0)
			d.RootJoint = CFrame.new(0, math.abs(thr) * 0.14 * modelScale, 0) * CFrame.Angles(math.rad(14 + thr * 6), 0, math.rad(thr * 4))
			d.HeadJoint = CFrame.Angles(math.rad(20 + pulse * 6), math.rad(thr * 8), 0)
			d.JawJoint = CFrame.Angles(math.rad(-26 - pulse * 10), 0, 0)
			d.ArmLJoint = CFrame.Angles(math.rad(-42 - pulse * 16), 0, math.rad(-14))
			d.ArmRJoint = CFrame.Angles(math.rad(-42 - pulse * 16), 0, math.rad(14))
			d.WingLJoint = CFrame.Angles(0, 0, math.rad(-22 - pulse * 20))
			d.WingRJoint = CFrame.Angles(0, 0, math.rad(22 + pulse * 20))
			showTrail = true
			coreBrightness = 3.4
			coreRate = 22
		elseif m == "Dizzy" then
			local kick = t * 9.5
			local wobble = math.sin(t * 4.2)
			d.RootJoint = CFrame.new(0, math.abs(math.sin(kick * 0.5)) * 0.08 * modelScale, 0)
				* CFrame.Angles(math.rad(wobble * 8), math.rad(math.sin(t * 2.8) * 12), math.rad(math.cos(t * 3.5) * 10))
			d.HeadJoint = CFrame.Angles(math.rad(math.sin(t * 6.0) * 14), math.rad(math.cos(t * 5.2) * 16), math.rad(math.sin(t * 4.5) * 18))
			d.JawJoint = CFrame.Angles(math.rad(-14 - math.max(0, math.sin(t * 5.0)) * 10), 0, 0)
			d.FrontLegLJoint = CFrame.Angles(math.rad(26 + math.sin(kick) * 28), 0, math.rad(-10))
			d.FrontLegRJoint = CFrame.Angles(math.rad(26 - math.sin(kick) * 28), 0, math.rad(10))
			d.HindLegLJoint = CFrame.Angles(math.rad(-24 - math.sin(kick) * 28), 0, math.rad(-10))
			d.HindLegRJoint = CFrame.Angles(math.rad(-24 + math.sin(kick) * 28), 0, math.rad(10))
			d.ArmLJoint = CFrame.Angles(math.rad(-32 + math.sin(kick) * 32), 0, math.rad(-24))
			d.ArmRJoint = CFrame.Angles(math.rad(-32 - math.sin(kick) * 32), 0, math.rad(24))
			d.WingLJoint = CFrame.Angles(0, 0, math.rad(-16 + math.sin(kick) * 28))
			d.WingRJoint = CFrame.Angles(0, 0, math.rad(16 - math.sin(kick) * 28))
			d.FinLJoint = CFrame.Angles(0, 0, math.rad(-12 + math.sin(kick) * 24))
			d.FinRJoint = CFrame.Angles(0, 0, math.rad(12 - math.sin(kick) * 24))
			d.TailJoint = CFrame.Angles(math.rad(10), math.rad(math.sin(kick) * 24), 0)
			d.CaudalJoint = CFrame.Angles(0, math.rad(math.sin(kick) * 28), 0)
			coreBrightness = 2.0
		end

		local heldOverhead = (model:GetAttribute("_HeldOverhead") == true)
		for jName, j in pairs(h.joints) do
			if j.motor.Parent then
				local delta = d[jName]
				local targetC0 = scaleC0(j.baseC0, modelScale)
				if heldOverhead then
					if j.motor.C0 ~= targetC0 then
						j.motor.C0 = targetC0
					end
					j.motor.Transform = delta or CFrame.identity
				else
					j.motor.C0 = if delta then (targetC0 * delta) else targetC0
					if j.motor.Transform ~= CFrame.identity then
						j.motor.Transform = CFrame.identity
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
			h.portalDisc:SetAttribute("BaseTransparency", h.portalDisc.Transparency)
			if showPortal then
				local root = model.PrimaryPart
				if root then
					h.portalDisc.CFrame = root.CFrame * CFrame.new(0, 0.08 * modelScale, 0) * CFrame.Angles(0, portalSpin, math.rad(90))
				end
			end
		end
	end

	activeBuilders[cfg.speciesId] = builder
	return builder
end

function StudVoxelModelBuilder.GetRegisteredBuilders(): { [string]: SpeciesBuilder }
	return activeBuilders
end

return StudVoxelModelBuilder
