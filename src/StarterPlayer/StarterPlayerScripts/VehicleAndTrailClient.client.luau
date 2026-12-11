--!strict
-- VehicleAndTrailClient.client.luau
-- Manages Speed Multiplier Trail VFX, Drivable Land Vehicle Visuals, Rideable Animal Mounts,
-- Right-Hand Held Pet/Vehicle/Lasso Previews, & Exact Styled Towed Crate Spring Physics.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local AnimalConfig = require(ReplicatedStorage.Config.AnimalConfig)
local AnimalVisualBuilder = require(ReplicatedStorage.Modules.AnimalVisualBuilder)
local PrimordialVehicleController = require(ReplicatedStorage.Modules.PrimordialVehicleController)
local VoxelPets = require(ReplicatedStorage.Modules.VoxelPets)
local LassoConfig = require(ReplicatedStorage.Config.LassoConfig)
local TrailConfig = require(ReplicatedStorage.Config.TrailConfig)
local VehicleConfig = require(ReplicatedStorage.Config.VehicleConfig)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Types = require(ReplicatedStorage.Shared.Types)

local localPlayer = Players.LocalPlayer

local equippedLassoId = "RopeLasso"
local equippedTrailId = "BreezeTrail"
local equippedVehicleId = tostring(localPlayer:GetAttribute("EquippedVehicle") or "StarterATV")
if equippedVehicleId == "" then
	equippedVehicleId = "StarterATV"
end
local isRidingVehicle = false
local lowVFXEnabled = localPlayer:GetAttribute("Setting_lowVFX") == true
local disableVFXEnabled = localPlayer:GetAttribute("Setting_disableVFX") == true
local compactPetSizeEnabled = localPlayer:GetAttribute("Setting_compactPetSize") == true
local petOutlineEnabled = localPlayer:GetAttribute("Setting_petOutline") ~= false
local defaultHipHeight = 2.0

local function syncHeldPetOutline(model: Model?)
	if not model or not model.Parent or model:GetAttribute("_IsHeldCrate") == true then
		return
	end
	local existing = model:FindFirstChild("HeldPetCartoonOutline")
	-- Temporarily disable any competing child aura/mutation Highlight while Pet Cartoon Outline is ON
	-- (especially on 3D MeshPart pets like CrystalWolf, AbyssalShark & StudVoxel species) and restore when OFF.
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("Highlight") and d.Name ~= "HeldPetCartoonOutline" then
			if d:GetAttribute("_OrigHlEnabled") == nil then
				d:SetAttribute("_OrigHlEnabled", d.Enabled)
			end
			if petOutlineEnabled then
				d.Enabled = false
			elseif not disableVFXEnabled then
				d.Enabled = (d:GetAttribute("_OrigHlEnabled") == true)
			end
		end
	end
	if not existing or not existing:IsA("Highlight") then
		local hl = Instance.new("Highlight")
		hl.Name = "HeldPetCartoonOutline"
		hl.FillTransparency = 1
		hl.OutlineColor = Color3.fromRGB(10, 10, 14)
		hl.OutlineTransparency = 0
		hl.DepthMode = Enum.HighlightDepthMode.Occluded
		hl.Adornee = model
		hl.Parent = model
		existing = hl
	end
	if existing and existing:IsA("Highlight") then
		existing.Enabled = petOutlineEnabled
	end
end

local function stripModelVFX(model: Model)
	for _, d in ipairs(model:GetDescendants()) do
		if
			d:IsA("ParticleEmitter")
			or d:IsA("Trail")
			or d:IsA("Beam")
			or d:IsA("Fire")
			or d:IsA("Smoke")
			or d:IsA("Sparkles")
			or d:IsA("PointLight")
			or d:IsA("SpotLight")
			or d:IsA("SurfaceLight")
			or d:IsA("Highlight")
		then
			(d :: any).Enabled = false
		end
	end
end

type PlayerTrailState = {
	trailId: string,
	char: Model?,
	root: BasePart?,
	mainTrail: Trail?,
	coreTrail: Trail?,
	sideTrailL: Trail?,
	sideTrailR: Trail?,
	auraEmitter: ParticleEmitter?,
	runBurstEmitter: ParticleEmitter?,
	light: PointLight?,
	baseLifetime: number,
	baseAuraRate: number,
	isRainbow: boolean,
}

local playerTrailStates: { [Player]: PlayerTrailState } = {}
local playerConns: { [Player]: { RBXScriptConnection } } = {}
local trailUpdateAccum = 0

local activeVehicleModel: Model? = nil
local activeVehicleIsPrimordial = false
local vehicleBotRel = -2.5

type RemoteVehicleState = {
	player: Player,
	vehicleId: string,
	model: Model,
	botRel: number,
	isPrimordial: boolean,
	rayAccum: number,
	cachedGroundY: number?,
}
type RemoteMountState = {
	player: Player,
	uid: string,
	speciesId: string,
	mutation: string,
	sizeRatio: number,
	model: Model,
	botRel: number,
	isWinged: boolean,
	isVoxelRig: boolean,
	flightPhase: number,
	anchor: Attachment?,
	rootJoint: Motor6D?,
	rootRelPivot: CFrame,
	legacyAnchorRelPivot: CFrame,
	lastLook: Vector3,
	smoothPitch: number,
	smoothBank: number,
	rayAccum: number,
	cachedGroundY: number?,
}
local remoteVehicleStates: { [Player]: RemoteVehicleState } = {}
local remoteVehicleGen: { [Player]: number } = {}
local remoteMountStates: { [Player]: RemoteMountState } = {}
local remoteMountGen: { [Player]: number } = {}
type RemoteHeldPetState = {
	player: Player,
	char: Model,
	sig: string,
	speciesId: string,
	mutation: string,
	sizeRatio: number,
	model: Model,
	motor: Motor6D?,
	rSh: Motor6D?,
	lSh: Motor6D?,
	rElb: Motor6D?,
	lElb: Motor6D?,
	isR6: boolean,
}
local remoteHeldPetStates: { [Player]: RemoteHeldPetState } = {}
local remoteHeldPetGen: { [Player]: number } = {}
local remoteSyncReconcileAccum = 0
local lastLocalBoostPress = 0
local activeMountModel: Model? = nil
local mountBotRel = 0
local mountIsWinged = false
local mountFlightPhase = 0
local activeMountAnchor: Attachment? = nil
local activeMountRootJoint: Motor6D? = nil
local activeMountRootRelPivot: CFrame = CFrame.identity
local activeMountLegacyAnchorRelPivot: CFrame = CFrame.identity
local mountLastLook: Vector3 = Vector3.new(0, 0, -1)
local mountSmoothPitch = 0
local mountSmoothBank = 0
local activeHeldModel: Model? = nil
local activeHeldMotor: Motor6D? = nil
local activeHeldOverhead = false
local activeSitTrack: AnimationTrack? = nil
local activeHoldTrack: AnimationTrack? = nil
local cachedHoldAnimator: Animator? = nil
local heldRebuildQueued = false
local towedCrateVisuals: { Model } = {}
local towedCrateMotors: { { model: Model, motor: Motor6D, index: number } } = {}
local lastTowSig = ""

local R15_SIT_ANIM = "rbxassetid://2506281703"
local R6_SIT_ANIM = "rbxassetid://178130996"
local R15_HOLD_ANIM = "rbxassetid://507768375"
local R6_HOLD_ANIM = "rbxassetid://182393478"

local function findTrailDef(id: string): Types.TrailDefinition?
	if id == "" then
		return nil
	end
	for _, t in ipairs(TrailConfig) do
		if t.id == id then
			return t
		end
	end
	return nil
end

local function findVehicleDef(id: string)
	for _, v in ipairs(VehicleConfig) do
		if v.id == id then return v end
	end
	return VehicleConfig[1]
end

local function findLassoDef(id: string)
	for _, l in ipairs(LassoConfig) do
		if l.id == id then return l end
	end
	return LassoConfig[1]
end

local function makeRainbowColorSeq(hueShift: number): ColorSequence
	return ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromHSV((hueShift + 0.00) % 1, 0.92, 1)),
		ColorSequenceKeypoint.new(0.25, Color3.fromHSV((hueShift + 0.21) % 1, 0.92, 1)),
		ColorSequenceKeypoint.new(0.50, Color3.fromHSV((hueShift + 0.42) % 1, 0.92, 1)),
		ColorSequenceKeypoint.new(0.75, Color3.fromHSV((hueShift + 0.63) % 1, 0.92, 1)),
		ColorSequenceKeypoint.new(1, Color3.fromHSV((hueShift + 0.84) % 1, 0.92, 1)),
	})
end

local function makeGradientColorSeq(c1: Color3, c2: Color3): ColorSequence
	local mid = c1:Lerp(Color3.new(1, 1, 1), 0.25):Lerp(c2, 0.45)
	return ColorSequence.new({
		ColorSequenceKeypoint.new(0, c1),
		ColorSequenceKeypoint.new(0.5, mid),
		ColorSequenceKeypoint.new(1, c2),
	})
end

local function clearPlayerTrailFX(p: Player)
	local st = playerTrailStates[p]
	if not st then
		return
	end
	if st.mainTrail then st.mainTrail:Destroy() end
	if st.coreTrail then st.coreTrail:Destroy() end
	if st.sideTrailL then st.sideTrailL:Destroy() end
	if st.sideTrailR then st.sideTrailR:Destroy() end
	if st.auraEmitter then st.auraEmitter:Destroy() end
	if st.runBurstEmitter then st.runBurstEmitter:Destroy() end
	if st.light then st.light:Destroy() end
	playerTrailStates[p] = nil
end

local function resolvePlayerTrailId(p: Player): string
	if p == localPlayer then
		local previewId = tostring(localPlayer:GetAttribute("PreviewTrailId") or "")
		if previewId ~= "" then
			return previewId
		end
		return equippedTrailId
	end
	return tostring(p:GetAttribute("EquippedTrail") or "")
end

local function ensureAttachment(root: BasePart, name: string, pos: Vector3): Attachment
	local att = root:FindFirstChild(name)
	if att and att:IsA("Attachment") then
		att.Position = pos
		return att
	end
	local created = Instance.new("Attachment")
	created.Name = name
	created.Position = pos
	created.Parent = root
	return created
end

local function applyTrailToPlayer(p: Player, char: Model?)
	clearPlayerTrailFX(p)
	if not char or not char.Parent then
		return
	end
	local trailId = resolvePlayerTrailId(p)
	local def = findTrailDef(trailId)
	if not def then
		return
	end

	local root = char:FindFirstChild("HumanoidRootPart") or char:WaitForChild("HumanoidRootPart", 3)
	if not root or not root:IsA("BasePart") then
		return
	end
	-- Guard against async yield mismatch (respawn or trail change during WaitForChild)
	if p.Character ~= char or resolvePlayerTrailId(p) ~= trailId then
		return
	end

	local a0 = ensureAttachment(root, "TrailAttach0", Vector3.new(0, 0.72, 0.0))
	local a1 = ensureAttachment(root, "TrailAttach1", Vector3.new(0, -0.82, 0.0))
	local ac0 = ensureAttachment(root, "TrailCoreA0", Vector3.new(0, 0.28, 0.0))
	local ac1 = ensureAttachment(root, "TrailCoreA1", Vector3.new(0, -0.28, 0.0))
	local sl0 = ensureAttachment(root, "TrailSideLA0", Vector3.new(-0.72, 0.19, 0.04))
	local sl1 = ensureAttachment(root, "TrailSideLA1", Vector3.new(-0.72, -0.09, 0.04))
	local sr0 = ensureAttachment(root, "TrailSideRA0", Vector3.new(0.72, 0.19, 0.04))
	local sr1 = ensureAttachment(root, "TrailSideRA1", Vector3.new(0.72, -0.09, 0.04))

	local isRainbow = (def.isRainbow == true)
	local baseLifetime = 0.42 + math.min(0.62, def.tier * 0.06)
	local colorSeq = if isRainbow then makeRainbowColorSeq(0) else makeGradientColorSeq(def.colorPrimary, def.colorSecondary)

	local trail = Instance.new("Trail")
	trail.Name = "RangerSpeedTrail"
	trail.Attachment0 = a0
	trail.Attachment1 = a1
	trail.FaceCamera = true
	trail.Lifetime = baseLifetime
	trail.MinLength = 0.04
	trail.LightInfluence = 0
	trail.LightEmission = if def.tier >= 6 then 0.85 elseif def.tier >= 3 then 0.72 else 0.58
	trail.Color = colorSeq
	trail.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0.00, 1.00),
		NumberSequenceKeypoint.new(0.09, 0.56),
		NumberSequenceKeypoint.new(0.22, 0.34),
		NumberSequenceKeypoint.new(0.64, 0.58),
		NumberSequenceKeypoint.new(1.00, 1.00),
	})
	trail.WidthScale = NumberSequence.new({
		NumberSequenceKeypoint.new(0.00, 0.08),
		NumberSequenceKeypoint.new(0.12, 0.86),
		NumberSequenceKeypoint.new(0.28, 1.00),
		NumberSequenceKeypoint.new(0.72, 0.42),
		NumberSequenceKeypoint.new(1.00, 0.00),
	})
	trail.Enabled = false
	trail.Parent = root

	local core: Trail? = nil
	if def.tier >= 2 then
		local c = Instance.new("Trail")
		c.Name = "RangerTrailCore"
		c.Attachment0 = ac0
		c.Attachment1 = ac1
		c.FaceCamera = true
		c.Lifetime = baseLifetime * 0.68
		c.MinLength = 0.04
		c.LightInfluence = 0
		c.LightEmission = 0.92
		c.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)),
			ColorSequenceKeypoint.new(0.45, def.colorPrimary:Lerp(Color3.new(1, 1, 1), 0.35)),
			ColorSequenceKeypoint.new(1, def.colorSecondary),
		})
		c.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0.00, 1.00),
			NumberSequenceKeypoint.new(0.10, 0.54),
			NumberSequenceKeypoint.new(0.24, 0.38),
			NumberSequenceKeypoint.new(0.66, 0.74),
			NumberSequenceKeypoint.new(1.00, 1.00),
		})
		c.WidthScale = NumberSequence.new({
			NumberSequenceKeypoint.new(0.00, 0.04),
			NumberSequenceKeypoint.new(0.14, 0.78),
			NumberSequenceKeypoint.new(0.42, 0.52),
			NumberSequenceKeypoint.new(1.00, 0.00),
		})
		c.Enabled = false
		c.Parent = root
		core = c
	end

	local sideTrailL: Trail? = nil
	local sideTrailR: Trail? = nil
	if def.tier >= 3 and not lowVFXEnabled then
		local function makeSideTrail(tName: string, att0: Attachment, att1: Attachment): Trail
			local st = Instance.new("Trail")
			st.Name = tName
			st.Attachment0 = att0
			st.Attachment1 = att1
			st.FaceCamera = true
			st.Lifetime = baseLifetime * 0.78
			st.MinLength = 0.04
			st.LightInfluence = 0
			st.LightEmission = 0.85
			st.Color = colorSeq
			st.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0.00, 1.00),
				NumberSequenceKeypoint.new(0.10, 0.46),
				NumberSequenceKeypoint.new(0.26, 0.34),
				NumberSequenceKeypoint.new(0.70, 0.70),
				NumberSequenceKeypoint.new(1.00, 1.00),
			})
			st.WidthScale = NumberSequence.new({
				NumberSequenceKeypoint.new(0.00, 0.00),
				NumberSequenceKeypoint.new(0.14, 0.92),
				NumberSequenceKeypoint.new(0.40, 0.72),
				NumberSequenceKeypoint.new(1.00, 0.00),
			})
			st.Enabled = false
			st.Parent = root
			return st
		end
		sideTrailL = makeSideTrail("RangerSideTrailL", sl0, sl1)
		sideTrailR = makeSideTrail("RangerSideTrailR", sr0, sr1)
	end

	local aura: ParticleEmitter? = nil
	local runBurst: ParticleEmitter? = nil
	local lt: PointLight? = nil
	local baseAuraRate = 6 + def.tier * 2.5

	if not lowVFXEnabled then
		local auraParent = char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso") or root
		local em = Instance.new("ParticleEmitter")
		em.Name = "TrailAuraEmitter"
		em.Texture = "rbxassetid://1360388830"
		em.Color = colorSeq
		em.LightInfluence = 0
		em.LightEmission = if def.tier >= 6 then 0.82 else 0.65
		em.ZOffset = -0.35
		em.Lifetime = NumberRange.new(0.45, 0.85 + def.tier * 0.05)
		em.Rate = baseAuraRate
		em.Speed = NumberRange.new(1.5, 4.0 + def.tier * 0.4)
		em.SpreadAngle = Vector2.new(180, 180)
		em.Drag = 2.0
		em.RotSpeed = NumberRange.new(-140, 140)
		em.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.18 + def.tier * 0.03),
			NumberSequenceKeypoint.new(0.5, 0.32 + def.tier * 0.04),
			NumberSequenceKeypoint.new(1, 0),
		})
		em.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1.0),
			NumberSequenceKeypoint.new(0.18, 0.42),
			NumberSequenceKeypoint.new(0.72, 0.70),
			NumberSequenceKeypoint.new(1, 1.0),
		})
		if def.id == "BreezeTrail" then
			em.EmissionDirection = Enum.NormalId.Back
			em.SpreadAngle = Vector2.new(35, 35)
		elseif def.id == "LeafTrail" then
			em.Acceleration = Vector3.new(0, -6, 0)
			em.Rate = 12
		elseif def.id == "HydroTrail" then
			em.Acceleration = Vector3.new(0, -8, 0)
			em.Rate = 14
		elseif def.id == "CrimsonTrail" or def.id == "SparkTrail" then
			em.Acceleration = Vector3.new(0, 12, 0)
			em.Speed = NumberRange.new(3, 8)
		elseif def.id == "FrostTrail" then
			em.Acceleration = Vector3.new(0, -4, 0)
			em.Rate = 18
		elseif def.id == "VoltTrail" or def.id == "PlasmaTrail" then
			em.Speed = NumberRange.new(5, 11)
			em.Lifetime = NumberRange.new(0.2, 0.45)
		elseif def.tier >= 9 then
			em.Rate = 26
			em.Acceleration = Vector3.new(0, 8, 0)
		end
		baseAuraRate = em.Rate
		em.Enabled = false
		em.Parent = auraParent
		aura = em

		-- Rear-streaming velocity-stretched streaks when actively running or training on treadmill
		local rb = Instance.new("ParticleEmitter")
		rb.Name = "TrailRunBurst"
		rb.Texture = "rbxassetid://1360388830"
		rb.Orientation = Enum.ParticleOrientation.VelocityParallel
		rb.Squash = NumberSequence.new(0.62)
		rb.Color = colorSeq
		rb.LightInfluence = 0
		rb.LightEmission = if def.tier >= 5 then 0.88 else 0.72
		rb.ZOffset = -0.25
		rb.EmissionDirection = Enum.NormalId.Back
		rb.SpreadAngle = Vector2.new(14, 14)
		rb.Speed = NumberRange.new(4, 10 + def.tier * 0.6)
		rb.Lifetime = NumberRange.new(0.28, 0.55)
		rb.Rate = 10 + def.tier * 2
		rb.Size = NumberSequence.new(0.26 + def.tier * 0.02, 0)
		rb.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1.0),
			NumberSequenceKeypoint.new(0.14, 0.30),
			NumberSequenceKeypoint.new(0.70, 0.68),
			NumberSequenceKeypoint.new(1, 1.0),
		})
		rb.Enabled = false
		rb.Parent = root
		runBurst = rb

		if def.tier >= 5 then
			local pl = Instance.new("PointLight")
			pl.Name = "TrailBodyGlow"
			pl.Color = def.colorPrimary
			pl.Range = 7
			pl.Brightness = 0.28
			pl.Shadows = false
			pl.Parent = root
			lt = pl
		end
	end

	playerTrailStates[p] = {
		trailId = trailId,
		char = char,
		root = root,
		mainTrail = trail,
		coreTrail = core,
		sideTrailL = sideTrailL,
		sideTrailR = sideTrailR,
		auraEmitter = aura,
		runBurstEmitter = runBurst,
		light = lt,
		baseLifetime = baseLifetime,
		baseAuraRate = baseAuraRate,
		isRainbow = isRainbow,
	}
end

local function applyAllTrackedPlayerTrails()
	for _, p in ipairs(Players:GetPlayers()) do
		if p.Character then
			task.spawn(applyTrailToPlayer, p, p.Character)
		end
	end
end

local function isPrimordialVehicleDef(def: Types.VehicleDefinition): boolean
	return def.modelStyle ~= nil and def.modelStyle ~= ""
end

local function clearRemoteVehicle(p: Player, playDespawn: boolean?)
	remoteVehicleGen[p] = (remoteVehicleGen[p] or 0) + 1
	local rv = remoteVehicleStates[p]
	if not rv then
		return
	end
	remoteVehicleStates[p] = nil
	if rv.isPrimordial then
		PrimordialVehicleController.Unregister(p, playDespawn == true)
	elseif rv.model.Parent then
		rv.model:Destroy()
	end
end

local function clearRemoteMount(p: Player)
	remoteMountGen[p] = (remoteMountGen[p] or 0) + 1
	local rm = remoteMountStates[p]
	if not rm then
		return
	end
	remoteMountStates[p] = nil
	if rm.model.Parent then
		rm.model:Destroy()
	end
end

local function syncRemoteVehicle(p: Player)
	if p == localPlayer then
		return
	end
	local char = p.Character
	local root = if char then char:FindFirstChild("HumanoidRootPart") else nil
	local isRiding = (p:GetAttribute("IsRidingVehicle") == true)
	if not isRiding or not char or not char.Parent or not root or not root:IsA("BasePart") then
		clearRemoteVehicle(p, true)
		return
	end

	local vehId = tostring(p:GetAttribute("EquippedVehicle") or "StarterATV")
	local existing = remoteVehicleStates[p]
	if existing and existing.vehicleId == vehId and existing.model.Parent then
		return
	end

	clearRemoteVehicle(p, false)
	local myGen = (remoteVehicleGen[p] or 0) + 1
	remoteVehicleGen[p] = myGen

	local def = findVehicleDef(vehId)
	local isPrim = isPrimordialVehicleDef(def)
	local m = AnimalVisualBuilder.BuildVehicleModel(def, 1.0, {
		forViewport = false,
		lowVFX = lowVFXEnabled or disableVFXEnabled,
	})
	if disableVFXEnabled then
		stripModelVFX(m)
	end
	-- Guard against yielding BuildVehicleModel finishing after dismount/remount/leave
	local curChar = p.Character
	local curRoot = if curChar then curChar:FindFirstChild("HumanoidRootPart") else nil
	if
		remoteVehicleGen[p] ~= myGen
		or not p.Parent
		or p:GetAttribute("IsRidingVehicle") ~= true
		or not curChar
		or not curChar.Parent
		or not curRoot
		or not curRoot:IsA("BasePart")
	then
		m:Destroy()
		return
	end

	m.Name = "RemoteVehicle_" .. p.Name
	local botRel = if isPrim then 0 else AnimalVisualBuilder.GetModelVerticalBounds(m)
	m.Parent = Workspace

	local flatLook = Vector3.new(curRoot.CFrame.LookVector.X, 0, curRoot.CFrame.LookVector.Z)
	flatLook = if flatLook.Magnitude > 0.05 then flatLook.Unit else Vector3.new(0, 0, -1)
	local hum = curChar:FindFirstChildOfClass("Humanoid")
	local estGroundY = curRoot.Position.Y - ((if hum and hum.HipHeight > 0.2 then hum.HipHeight else 2.2) + curRoot.Size.Y * 0.5)
	local initPos = Vector3.new(curRoot.Position.X, estGroundY - botRel, curRoot.Position.Z)
	local initCF = CFrame.lookAt(initPos, initPos + flatLook)
	if isPrim then
		local seatOffsetZ = tonumber(m:GetAttribute("SeatOffsetZ")) or -0.45
		initCF = initCF * CFrame.new(0, 0, seatOffsetZ)
		PrimordialVehicleController.Register(p, m, initCF)
	else
		m:PivotTo(initCF)
	end

	remoteVehicleStates[p] = {
		player = p,
		vehicleId = vehId,
		model = m,
		botRel = botRel,
		isPrimordial = isPrim,
		rayAccum = 1,
		cachedGroundY = nil,
	}
end

local function syncRemoteMount(p: Player)
	if p == localPlayer then
		return
	end
	local char = p.Character
	local root = if char then char:FindFirstChild("HumanoidRootPart") else nil
	local uid = tostring(p:GetAttribute("MountedAnimalUid") or "")
	if uid == "" or not char or not char.Parent or not root or not root:IsA("BasePart") then
		clearRemoteMount(p)
		return
	end

	local speciesId = tostring(p:GetAttribute("MountedAnimalId") or "Capybara")
	local mutation = tostring(p:GetAttribute("MountedAnimalMutation") or "Normal")
	local sizeRatio = tonumber(p:GetAttribute("MountedAnimalSize")) or 1.0
	local existing = remoteMountStates[p]
	if
		existing
		and existing.uid == uid
		and existing.speciesId == speciesId
		and existing.mutation == mutation
		and math.abs(existing.sizeRatio - sizeRatio) < 0.01
		and existing.model.Parent
	then
		return
	end

	clearRemoteMount(p)
	local myGen = (remoteMountGen[p] or 0) + 1
	remoteMountGen[p] = myGen

	local vpMod = VoxelPets.GetSpeciesModule(speciesId)
	local isColossus = (vpMod ~= nil and vpMod.Archetype == "CataclysmColossus")
	local isWingedVoxel = (
		vpMod ~= nil
		and (
			vpMod.Archetype == "WingedDrake"
			or vpMod.Archetype == "CataclysmColossus"
			or vpMod.Archetype == "EasternSerpent"
			or vpMod.Archetype == "AquaticPlesiosaur"
		)
	)
	local spec = AnimalConfig.GetById(speciesId)
	local keepRig = VoxelPets.IsVoxelRigSpecies(speciesId)
	local isLegacyBird = (not keepRig) and (spec ~= nil and spec.shapeStyle == "Bird")
	local isWinged = isWingedVoxel or isLegacyBird

	local mountScale = if isColossus
		then math.clamp(sizeRatio * 1.15, 1.05, 2.0)
		else math.clamp(sizeRatio * 0.88, 0.80, 1.85)
	local m = AnimalVisualBuilder.BuildAnimalModel(speciesId, mountScale, mutation :: any, false)
	if disableVFXEnabled then
		stripModelVFX(m)
	end
	local curChar = p.Character
	local curRoot = if curChar then curChar:FindFirstChild("HumanoidRootPart") else nil
	if
		remoteMountGen[p] ~= myGen
		or not p.Parent
		or tostring(p:GetAttribute("MountedAnimalUid") or "") ~= uid
		or not curChar
		or not curChar.Parent
		or not curRoot
		or not curRoot:IsA("BasePart")
	then
		m:Destroy()
		return
	end

	m.Name = "RemoteMount_" .. p.Name
	local anchor, _, botRel = AnimalVisualBuilder.AttachMountAnchor(m, isWinged)
	local rJoint = if m.PrimaryPart then m.PrimaryPart:FindFirstChild("RootJoint") else nil
	local rootRelPivot = if m.PrimaryPart then m.PrimaryPart.PivotOffset:Inverse() else CFrame.identity
	local legacyAnchorRelPivot = m:GetPivot():ToObjectSpace(anchor.WorldCFrame)
	m.Parent = Workspace
	syncHeldPetOutline(m)

	local flatLook = Vector3.new(curRoot.CFrame.LookVector.X, 0, curRoot.CFrame.LookVector.Z)
	flatLook = if flatLook.Magnitude > 0.05 then flatLook.Unit else Vector3.new(0, 0, -1)

	remoteMountStates[p] = {
		player = p,
		uid = uid,
		speciesId = speciesId,
		mutation = mutation,
		sizeRatio = sizeRatio,
		model = m,
		botRel = botRel,
		isWinged = isWinged,
		isVoxelRig = (m:GetAttribute("VoxelRig") == true),
		flightPhase = 0,
		anchor = anchor,
		rootJoint = if rJoint and rJoint:IsA("Motor6D") then rJoint else nil,
		rootRelPivot = rootRelPivot,
		legacyAnchorRelPivot = legacyAnchorRelPivot,
		lastLook = flatLook,
		smoothPitch = 0,
		smoothBank = 0,
		rayAccum = 1,
		cachedGroundY = nil,
	}
end

local function computeHeldPetVisualScale(speciesId: string, rawSizeRatio: number): number
	local vpMod = VoxelPets.GetSpeciesModule(speciesId)
	local speciesBaseScale = VoxelPets.GetNormalizedSpeciesScale(speciesId)
	local isColossus = (vpMod ~= nil and vpMod.Archetype == "CataclysmColossus")
	if compactPetSizeEnabled then
		local cappedRatio = math.min(math.max(rawSizeRatio, 0.5), 1.0)
		local cappedSpecies = if isColossus then math.min(speciesBaseScale, 1.15) else math.min(speciesBaseScale, 1.25)
		return cappedRatio * cappedSpecies
	end
	return math.clamp(rawSizeRatio, 0.4, 30.0) * speciesBaseScale
end

local function attachPetOverheadToCharacter(char: Model, model: Model, modelName: string, motorName: string, isCrate: boolean?): Motor6D?
	local attachRoot = char:FindFirstChild("HumanoidRootPart")
	local primary = model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart", true)
	if not attachRoot or not attachRoot:IsA("BasePart") or not primary then
		model:Destroy()
		return nil
	end
	model.PrimaryPart = primary

	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") then
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.Massless = true
			d.CastShadow = false
		elseif d:IsA("PointLight") or d:IsA("SpotLight") or d:IsA("SurfaceLight") then
			d:Destroy()
		end
	end

	-- Measure exact visible bottom bounds so feet/belly or crate base sit right on top of raised 2-hand carry height (3.05 studs)
	local pivY = model:GetPivot().Position.Y
	local botRel: number
	if isCrate then
		local bbCF, bbSize = model:GetBoundingBox()
		botRel = (bbCF.Position.Y - bbSize.Y * 0.5) - pivY
	else
		local visCenter, visSize = AnimalVisualBuilder.ComputeVisibleBounds(model, true)
		botRel = (visCenter.Y - visSize.Y * 0.5) - pivY
	end
	local targetPivotY = 3.05 - botRel

	local baseOffset = CFrame.new(0, targetPivotY, -0.20)
	model:PivotTo(attachRoot.CFrame * baseOffset)
	local relC1 = primary.CFrame:ToObjectSpace(model:GetPivot())

	-- Keep articulated Motor6Ds alive for VoxelRig/LegacyRig pets so they can animate while held overhead;
	-- only static non-rig models need every BasePart welded directly to primary.
	local keepRig = (not isCrate) and ((model:GetAttribute("VoxelRig") == true) or (model:GetAttribute("LegacyRig") == true))
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("Motor6D") then
			if not keepRig then
				d.Enabled = false
			end
		elseif d:IsA("BasePart") then
			if not keepRig and d ~= primary then
				local wc = Instance.new("WeldConstraint")
				wc.Part0 = primary
				wc.Part1 = d
				wc.Parent = primary
			end
			d.Anchored = false
		end
	end
	model:SetAttribute("_HeldOverhead", true)
	if isCrate then
		model:SetAttribute("_IsHeldCrate", true)
	end
	model.Name = modelName
	model.Parent = char
	if not isCrate then
		syncHeldPetOutline(model)
	end

	local motor = Instance.new("Motor6D")
	motor.Name = motorName
	motor.Part0 = attachRoot
	motor.Part1 = primary
	motor.C0 = baseOffset
	motor.C1 = relC1
	motor.Parent = attachRoot
	return motor
end

local function stepHeldPetModel(model: Model, motor: Motor6D?, now: number, phase: number)
	if not model.Parent then
		return
	end
	if motor and motor.Parent then
		local t = now + phase
		motor.Transform = CFrame.new(0, math.sin(t * 2.2) * 0.05, 0)
	end
	if model:GetAttribute("VoxelRig") == true then
		VoxelPets.StepRig(model, "Idle", now, phase)
	elseif model:GetAttribute("LegacyRig") == true then
		AnimalVisualBuilder.StepLegacyRig(model, "Idle", now, phase)
	end
end

local function clearRemoteHeldPet(p: Player)
	remoteHeldPetGen[p] = (remoteHeldPetGen[p] or 0) + 1
	local st = remoteHeldPetStates[p]
	if st then
		if st.motor then
			st.motor:Destroy()
		end
		if st.model then
			st.model:Destroy()
		end
		remoteHeldPetStates[p] = nil
	end
end

local function computeRemoteHeldSig(p: Player): (string, string)
	local onTread = (p:GetAttribute("OnTreadmill") == true)
	if onTread then
		return "", ""
	end
	local towedCount = tonumber(p:GetAttribute("TowedCrateCount")) or 0
	if towedCount > 0 then
		local rawJson = tostring(p:GetAttribute("TowedCratesJson") or "[]")
		return "TowedCrates", "Towed:" .. rawJson .. "|" .. tostring(towedCount)
	end
	local hType = tostring(p:GetAttribute("HeldItemType") or "")
	if hType == "Crate" then
		local biomeId = tostring(p:GetAttribute("HeldItemBiome") or "PineWoods")
		local rarity = tostring(p:GetAttribute("HeldItemRarity") or "Common")
		local scale = tonumber(p:GetAttribute("HeldItemScale")) or 1.0
		local isMerged = (p:GetAttribute("HeldItemMerged") == true)
		return "Crate", string.format("Crate:%s|%s|%.2f|%s", biomeId, rarity, scale, tostring(isMerged))
	end
	local mountedNow = tostring(p:GetAttribute("MountedAnimalUid") or "")
	if hType == "Pet" and mountedNow == "" then
		local speciesId = tostring(p:GetAttribute("HeldItemSpecies") or "")
		if speciesId ~= "" then
			local mutation = tostring(p:GetAttribute("HeldItemMutation") or "None")
			local sizeRatio = tonumber(p:GetAttribute("HeldItemScale")) or 1.0
			return "Pet", string.format("Pet:%s|%s|%.2f", speciesId, mutation, sizeRatio)
		end
	end
	return "", ""
end

local function buildRemoteTowedCratesOverhead(char: Model, p: Player): (Model?, Motor6D?)
	local attachRoot = char:FindFirstChild("HumanoidRootPart")
	if not attachRoot or not attachRoot:IsA("BasePart") then
		return nil, nil
	end
	local rawJson = tostring(p:GetAttribute("TowedCratesJson") or "[]")
	local count = tonumber(p:GetAttribute("TowedCrateCount")) or 0
	local parsed: { { b: string?, r: string?, s: number?, v: number? } } = {}
	local okDec, decoded = pcall(function()
		return HttpService:JSONDecode(rawJson)
	end)
	if okDec and type(decoded) == "table" then
		parsed = decoded
	end
	local targetCount = if count <= 0 then 0 else math.max(#parsed, count)
	if targetCount <= 0 then
		return nil, nil
	end

	local container = Instance.new("Model")
	container.Name = "RemoteCarriedCrates_" .. p.Name
	container:SetAttribute("_HeldOverhead", true)
	container:SetAttribute("_IsHeldCrate", true)

	local anchor = Instance.new("Part")
	anchor.Name = "StackAnchor"
	anchor.Size = Vector3.new(0.2, 0.2, 0.2)
	anchor.Transparency = 1
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.Massless = true
	anchor.CastShadow = false
	anchor.Anchored = false
	anchor.CFrame = attachRoot.CFrame
	anchor.Parent = container
	container.PrimaryPart = anchor

	local stackBottomY = 3.05
	for i = 1, targetCount do
		local entry = parsed[i]
		local biomeId = if entry and entry.b then tostring(entry.b) else "PineWoods"
		local rarity = (if entry and entry.r then tostring(entry.r) else "Common") :: any
		local scale = if entry and type(entry.s) == "number" then entry.s else 1.0
		local variantIdx = if entry and type(entry.v) == "number" then entry.v else nil

		local okBuild, built = pcall(function()
			return AnimalVisualBuilder.BuildCrateModel(rarity, biomeId, math.clamp(scale, 0.55, 3.25), {
				isBuried = false,
				canCollide = false,
				showBeacon = false,
				variant = variantIdx,
				lowDetail = true,
			})
		end)
		if okBuild and built then
			local cm = built :: Model
			if disableVFXEnabled then
				stripModelVFX(cm)
			end
			for _, d in ipairs(cm:GetDescendants()) do
				if d:IsA("BasePart") then
					d.CanCollide = false
					d.CanQuery = false
					d.CanTouch = false
					d.Massless = true
					d.CastShadow = false
				elseif d:IsA("PointLight") or d:IsA("SpotLight") or d:IsA("SurfaceLight") then
					d:Destroy()
				end
			end
			local bbCF, bbSize = cm:GetBoundingBox()
			local pivY = cm:GetPivot().Position.Y
			local botRel = (bbCF.Position.Y - bbSize.Y * 0.5) - pivY
			local targetPivotY = stackBottomY - botRel
			stackBottomY += bbSize.Y + 0.16

			cm:PivotTo(attachRoot.CFrame * CFrame.new(0, targetPivotY, -0.20))
			for _, d in ipairs(cm:GetDescendants()) do
				if d:IsA("BasePart") then
					local wc = Instance.new("WeldConstraint")
					wc.Part0 = anchor
					wc.Part1 = d
					wc.Parent = anchor
					d.Anchored = false
				end
			end
			cm.Parent = container
		end
	end

	container.Parent = char
	local motor = Instance.new("Motor6D")
	motor.Name = "RemoteCarriedCratesMotor_" .. p.UserId
	motor.Part0 = attachRoot
	motor.Part1 = anchor
	motor.C0 = CFrame.identity
	motor.C1 = CFrame.identity
	motor.Parent = attachRoot
	return container, motor
end

local function syncRemoteHeldPet(p: Player)
	if p == localPlayer then
		return
	end
	local char = p.Character
	if not char then
		clearRemoteHeldPet(p)
		return
	end
	local mode, sig = computeRemoteHeldSig(p)
	if mode == "" then
		clearRemoteHeldPet(p)
		return
	end
	local existing = remoteHeldPetStates[p]
	if existing and existing.model.Parent and existing.char == char and existing.sig == sig then
		return
	end

	clearRemoteHeldPet(p)
	local myGen = (remoteHeldPetGen[p] or 0) + 1
	remoteHeldPetGen[p] = myGen

	local builtModel: Model? = nil
	local motor: Motor6D? = nil
	local speciesId = ""
	local mutation = "None"
	local sizeRatio = 1.0

	if mode == "TowedCrates" then
		builtModel, motor = buildRemoteTowedCratesOverhead(char, p)
	elseif mode == "Crate" then
		local biomeId = tostring(p:GetAttribute("HeldItemBiome") or "PineWoods")
		local rarity = tostring(p:GetAttribute("HeldItemRarity") or "Common") :: any
		sizeRatio = tonumber(p:GetAttribute("HeldItemScale")) or 1.0
		local ok, built = pcall(function()
			return AnimalVisualBuilder.BuildCrateModel(rarity, biomeId, math.clamp(sizeRatio, 0.55, 3.25), {
				isBuried = false,
				canCollide = false,
				showBeacon = false,
				lowDetail = true,
			})
		end)
		if ok and built then
			local m = built :: Model
			if disableVFXEnabled then
				stripModelVFX(m)
			end
			motor = attachPetOverheadToCharacter(char, m, "RemoteHeldCrate_" .. p.Name, "RemoteHeldCrateMotor_" .. p.UserId, true)
			if motor then
				builtModel = m
			end
		end
	elseif mode == "Pet" then
		speciesId = tostring(p:GetAttribute("HeldItemSpecies") or "")
		mutation = tostring(p:GetAttribute("HeldItemMutation") or "None")
		sizeRatio = tonumber(p:GetAttribute("HeldItemScale")) or 1.0
		local visualScale = computeHeldPetVisualScale(speciesId, sizeRatio)
		local ok, built = pcall(function()
			return AnimalVisualBuilder.BuildAnimalModel(speciesId, visualScale, mutation :: any, false)
		end)
		if ok and built then
			local m = built :: Model
			if disableVFXEnabled then
				stripModelVFX(m)
			end
			motor = attachPetOverheadToCharacter(char, m, "RemoteHeldPet_" .. p.Name, "RemoteHeldPetMotor_" .. p.UserId, false)
			if motor then
				builtModel = m
			end
		end
	end

	if not builtModel or not motor then
		return
	end
	local curMode, curSig = computeRemoteHeldSig(p)
	if not p.Parent or remoteHeldPetGen[p] ~= myGen or p.Character ~= char or curMode ~= mode or curSig ~= sig then
		motor:Destroy()
		builtModel:Destroy()
		return
	end

	local hum = char:FindFirstChildOfClass("Humanoid")
	local isR6 = (hum ~= nil and hum.RigType == Enum.HumanoidRigType.R6)
	local function findMotor(partName: string, jointName: string): Motor6D?
		local bp = char:FindFirstChild(partName)
		local j = if bp then bp:FindFirstChild(jointName) else nil
		return if j and j:IsA("Motor6D") then j else nil
	end
	remoteHeldPetStates[p] = {
		player = p,
		char = char,
		sig = sig,
		speciesId = speciesId,
		mutation = mutation,
		sizeRatio = sizeRatio,
		model = builtModel,
		motor = motor,
		rSh = findMotor(if isR6 then "Torso" else "RightUpperArm", if isR6 then "Right Shoulder" else "RightShoulder"),
		lSh = findMotor(if isR6 then "Torso" else "LeftUpperArm", if isR6 then "Left Shoulder" else "LeftShoulder"),
		rElb = if isR6 then nil else findMotor("RightLowerArm", "RightElbow"),
		lElb = if isR6 then nil else findMotor("LeftLowerArm", "LeftElbow"),
		isR6 = isR6,
	}
end

local function cleanupPlayerTracking(p: Player)
	clearPlayerTrailFX(p)
	clearRemoteVehicle(p, false)
	clearRemoteMount(p)
	clearRemoteHeldPet(p)
	remoteVehicleGen[p] = nil
	remoteMountGen[p] = nil
	remoteHeldPetGen[p] = nil
	local conns = playerConns[p]
	if conns then
		for _, c in ipairs(conns) do
			c:Disconnect()
		end
		playerConns[p] = nil
	end
end

local function setupPlayerTracking(p: Player)
	if playerConns[p] then
		return
	end
	local conns: { RBXScriptConnection } = {}
	playerConns[p] = conns

	table.insert(conns, p.CharacterAdded:Connect(function(ch)
		task.wait(0.15)
		if p.Parent and p.Character == ch then
			applyTrailToPlayer(p, ch)
			if p ~= localPlayer then
				task.spawn(syncRemoteVehicle, p)
				task.spawn(syncRemoteMount, p)
				task.spawn(syncRemoteHeldPet, p)
			end
		end
	end))
	table.insert(conns, p.CharacterRemoving:Connect(function()
		clearPlayerTrailFX(p)
		if p ~= localPlayer then
			clearRemoteVehicle(p, false)
			clearRemoteMount(p)
			clearRemoteHeldPet(p)
		end
	end))
	if p ~= localPlayer then
		table.insert(conns, p:GetAttributeChangedSignal("EquippedTrail"):Connect(function()
			if p.Character then
				applyTrailToPlayer(p, p.Character)
			end
		end))
		table.insert(conns, p:GetAttributeChangedSignal("IsRidingVehicle"):Connect(function()
			task.spawn(syncRemoteVehicle, p)
		end))
		table.insert(conns, p:GetAttributeChangedSignal("EquippedVehicle"):Connect(function()
			task.spawn(syncRemoteVehicle, p)
		end))
		for _, attrName in ipairs({ "MountedAnimalUid", "MountedAnimalId", "MountedAnimalMutation", "MountedAnimalSize" }) do
			table.insert(conns, p:GetAttributeChangedSignal(attrName):Connect(function()
				task.spawn(syncRemoteMount, p)
				if attrName == "MountedAnimalUid" then
					task.spawn(syncRemoteHeldPet, p)
				end
			end))
		end
		for _, attrName in ipairs({ "HeldItemType", "HeldItemId", "HeldItemSpecies", "HeldItemMutation", "HeldItemBiome", "HeldItemRarity", "HeldItemScale", "HeldItemMerged", "TowedCrateCount", "TowedCratesJson", "OnTreadmill" }) do
			table.insert(conns, p:GetAttributeChangedSignal(attrName):Connect(function()
				task.spawn(syncRemoteHeldPet, p)
			end))
		end
	end
	if p.Character then
		task.spawn(applyTrailToPlayer, p, p.Character)
		if p ~= localPlayer then
			task.spawn(syncRemoteVehicle, p)
			task.spawn(syncRemoteMount, p)
			task.spawn(syncRemoteHeldPet, p)
		end
	end
end

for _, p in ipairs(Players:GetPlayers()) do
	setupPlayerTracking(p)
end
Players.PlayerAdded:Connect(setupPlayerTracking)
Players.PlayerRemoving:Connect(cleanupPlayerTracking)

localPlayer:GetAttributeChangedSignal("PreviewTrailId"):Connect(function()
	if localPlayer.Character then
		applyTrailToPlayer(localPlayer, localPlayer.Character)
	end
end)

local function captureDefaultHipHeight(char: Model)
	local hum = char:FindFirstChildOfClass("Humanoid")
	if hum then
		if hum.RigType == Enum.HumanoidRigType.R15 then
			defaultHipHeight = if hum.HipHeight > 0.5 then hum.HipHeight else 2.2
		else
			defaultHipHeight = 0
		end
		localPlayer:SetAttribute("StandingHipHeight", defaultHipHeight)
	end
end

local function setSitAnimation(active: boolean)
	if activeSitTrack then
		pcall(function()
			activeSitTrack:Stop(0.12)
			activeSitTrack:Destroy()
		end)
		activeSitTrack = nil
	end
	if not active then
		return
	end
	local char = localPlayer.Character
	local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
	if not hum then
		return
	end
	local animator = hum:FindFirstChildOfClass("Animator")
	if not animator then
		animator = Instance.new("Animator")
		animator.Parent = hum
	end
	local anim = Instance.new("Animation")
	anim.AnimationId = if hum.RigType == Enum.HumanoidRigType.R15 then R15_SIT_ANIM else R6_SIT_ANIM
	local ok, track = pcall(function()
		return (animator :: Animator):LoadAnimation(anim)
	end)
	anim:Destroy()
	if ok and track then
		track.Priority = Enum.AnimationPriority.Action4
		track.Looped = true
		track:Play(0.15)
		activeSitTrack = track
	end
end

local function setHoldAnimation(active: boolean)
	if not active then
		if activeHoldTrack and activeHoldTrack.IsPlaying then
			pcall(function()
				activeHoldTrack:Stop(0.1)
			end)
		end
		return
	end
	local char = localPlayer.Character
	local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
	if not hum then
		return
	end
	local animator = hum:FindFirstChildOfClass("Animator")
	if not animator then
		animator = Instance.new("Animator")
		animator.Parent = hum
	end
	if activeHoldTrack and cachedHoldAnimator == animator then
		if not activeHoldTrack.IsPlaying then
			pcall(function()
				activeHoldTrack:Play(0.12)
			end)
		end
		return
	end
	if activeHoldTrack then
		pcall(function()
			activeHoldTrack:Stop(0.05)
			activeHoldTrack:Destroy()
		end)
		activeHoldTrack = nil
	end
	cachedHoldAnimator = animator
	local anim = Instance.new("Animation")
	anim.AnimationId = if hum.RigType == Enum.HumanoidRigType.R15 then R15_HOLD_ANIM else R6_HOLD_ANIM
	local ok, track = pcall(function()
		return (animator :: Animator):LoadAnimation(anim)
	end)
	anim:Destroy()
	if ok and track then
		track.Priority = Enum.AnimationPriority.Action
		track.Looped = true
		track:Play(0.12)
		activeHoldTrack = track
	end
end

local function clearHeldVisual()
	if activeHeldMotor then
		activeHeldMotor:Destroy()
		activeHeldMotor = nil
	end
	if activeHeldModel then
		activeHeldModel:Destroy()
		activeHeldModel = nil
	end
	activeHeldOverhead = false
	if #towedCrateVisuals == 0 then
		setHoldAnimation(false)
	end
end

local function attachModelToRightHand(model: Model, localHandOffset: CFrame, usePivotGrip: boolean?)
	local char = localPlayer.Character
	if not char then
		model:Destroy()
		return
	end
	local hand = char:FindFirstChild("RightHand") or char:FindFirstChild("Right Arm") or char:WaitForChild("RightHand", 1)
	if not hand or not hand:IsA("BasePart") then
		model:Destroy()
		return
	end
	local primary = model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart", true)
	if not primary then
		model:Destroy()
		return
	end
	model.PrimaryPart = primary

	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") then
			d.Anchored = false
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.Massless = true
			if d ~= primary then
				local w = Instance.new("WeldConstraint")
				w.Part0 = primary
				w.Part1 = d
				w.Parent = primary
			end
		end
	end

	-- R6 Right Arm center is at elbow, so shift grip down into the hand palm (-0.82 studs)
	local effectiveOffset = if hand.Name == "Right Arm"
		then CFrame.new(0, if usePivotGrip then -0.82 else -0.45, 0) * localHandOffset
		else localHandOffset

	-- Either grip directly by PrimaryPart (Handle) or center bounding-box cleanly in front of hand
	if usePivotGrip then
		model:PivotTo(hand.CFrame * effectiveOffset)
	else
		local bbCF = model:GetBoundingBox()
		local pivToCenter = model:GetPivot():ToObjectSpace(bbCF)
		model:PivotTo(hand.CFrame * effectiveOffset * pivToCenter:Inverse())
	end

	local gripWeld = Instance.new("WeldConstraint")
	gripWeld.Name = "HeldItemGripWeld"
	gripWeld.Part0 = hand
	gripWeld.Part1 = primary
	gripWeld.Parent = primary

	model.Name = "ClientHeldItemModel"
	model.Parent = char
	activeHeldModel = model
	local mountedNow = tostring(localPlayer:GetAttribute("MountedAnimalUid") or "")
	if not isRidingVehicle and mountedNow == "" then
		setHoldAnimation(true)
	end
end

local function rebuildHeldVisual()
	clearHeldVisual()

	local mountedUid = tostring(localPlayer:GetAttribute("MountedAnimalUid") or "")
	local onTreadmill = localPlayer:GetAttribute("OnTreadmill") == true
	local isPulling = localPlayer:GetAttribute("ClientPullingCrate") == true
	if onTreadmill then
		return
	end

	local hType = tostring(localPlayer:GetAttribute("HeldItemType") or "")

	-- Always equip visible Lasso in Right Hand while actively pulling a crate (even inside a vehicle, on a pet mount, or carrying crates!)
	if isPulling then
		local lassoId = if hType == "Lasso" then tostring(localPlayer:GetAttribute("HeldItemId") or equippedLassoId) else equippedLassoId
		local lDef = findLassoDef(lassoId)
		local m = AnimalVisualBuilder.BuildLassoModel(lDef, 0.85, lowVFXEnabled)
		attachModelToRightHand(m, CFrame.new(0, -0.08, -0.18) * CFrame.Angles(math.rad(-78), math.rad(10), math.rad(8)), true)
		return
	end

	-- Stop holding item in hand when carrying crate overhead or nothing selected; allow Lasso/Crate/Pet while mounted
	if #towedCrateVisuals > 0 or hType == "" then
		return
	end

	if (isRidingVehicle or mountedUid ~= "") and hType == "Vehicle" then
		return
	end

	if hType == "Pet" then
		if mountedUid ~= "" then
			return
		end
		local char = localPlayer.Character
		if not char then return end
		local speciesId = tostring(localPlayer:GetAttribute("HeldItemSpecies") or "RustyFox")
		local mutation = tostring(localPlayer:GetAttribute("HeldItemMutation") or "None") :: any
		local rawSizeRatio = tonumber(localPlayer:GetAttribute("HeldItemScale")) or 1.0
		local visualScale = computeHeldPetVisualScale(speciesId, rawSizeRatio)
		local m = AnimalVisualBuilder.BuildAnimalModel(speciesId, visualScale, mutation, false)
		if disableVFXEnabled then
			stripModelVFX(m)
		end
		local motor = attachPetOverheadToCharacter(char, m, "ClientHeldItemModel", "ClientHeldPetMotor")
		if motor then
			activeHeldModel = m
			activeHeldMotor = motor
			activeHeldOverhead = true
			local mountedNow = tostring(localPlayer:GetAttribute("MountedAnimalUid") or "")
			if not isRidingVehicle and mountedNow == "" then
				setHoldAnimation(true)
			end
		end
	elseif hType == "Crate" then
		local char = localPlayer.Character
		if not char then return end
		local biomeId = tostring(localPlayer:GetAttribute("HeldItemBiome") or "PineWoods")
		local rarity = tostring(localPlayer:GetAttribute("HeldItemRarity") or "Common") :: any
		local scale = tonumber(localPlayer:GetAttribute("HeldItemScale")) or 1.0
		local isMerged = localPlayer:GetAttribute("HeldItemMerged") == true
		-- Match true 1:1 world/carried crate scale (same as rebuildTowedCrateVisuals) and hold overhead with 2 hands
		local m = AnimalVisualBuilder.BuildCrateModel(rarity, biomeId, math.clamp(scale, 0.55, 3.25), {
			isBuried = false,
			canCollide = false,
			showBeacon = false,
			lowDetail = true,
		})
		if isMerged and m.PrimaryPart then
			local hl = Instance.new("Highlight")
			hl.Name = "MergeHandHighlight"
			hl.Adornee = m
			hl.FillColor = Color3.fromRGB(92, 232, 255)
			hl.FillTransparency = 0.78
			hl.OutlineColor = Color3.fromRGB(255, 224, 92)
			hl.OutlineTransparency = 0.1
			hl.Parent = m

			local bb = Instance.new("BillboardGui")
			bb.Size = UDim2.fromOffset(148, 30)
			bb.StudsOffset = Vector3.new(0, 2.6, 0)
			bb.AlwaysOnTop = false
			bb.Parent = m.PrimaryPart
			local lbl = Instance.new("TextLabel")
			lbl.Size = UDim2.fromScale(1, 1)
			lbl.BackgroundTransparency = 1
			lbl.Text = "MERGE CRATE"
			lbl.TextColor3 = Color3.fromRGB(118, 240, 255)
			lbl.Font = Enum.Font.FredokaOne
			lbl.TextScaled = true
			lbl.Parent = bb
			local st = Instance.new("UIStroke")
			st.Thickness = 2
			st.Color = Color3.fromRGB(12, 16, 24)
			st.Parent = lbl
		end
		local motor = attachPetOverheadToCharacter(char, m, "ClientHeldItemModel", "ClientHeldCrateMotor", true)
		if motor then
			activeHeldModel = m
			activeHeldMotor = motor
			activeHeldOverhead = true
			local mountedNow = tostring(localPlayer:GetAttribute("MountedAnimalUid") or "")
			if not isRidingVehicle and mountedNow == "" then
				setHoldAnimation(true)
			end
		end
	elseif hType == "Vehicle" then
		local vehId = tostring(localPlayer:GetAttribute("HeldItemId") or equippedVehicleId)
		local m = AnimalVisualBuilder.BuildVehicleModel(findVehicleDef(vehId), 0.30, { forViewport = true })
		attachModelToRightHand(m, CFrame.new(0, 0.52, -0.45) * CFrame.Angles(0, math.rad(110), 0))
	elseif hType == "Lasso" then
		local lassoId = tostring(localPlayer:GetAttribute("HeldItemId") or equippedLassoId)
		local lDef = findLassoDef(lassoId)
		local m = AnimalVisualBuilder.BuildLassoModel(lDef, 0.85, lowVFXEnabled)
		attachModelToRightHand(m, CFrame.new(0, -0.08, -0.18) * CFrame.Angles(math.rad(-78), math.rad(10), math.rad(8)), true)
	end
end

local function scheduleHeldRebuild()
	if heldRebuildQueued then return end
	heldRebuildQueued = true
	task.defer(function()
		heldRebuildQueued = false
		pcall(rebuildHeldVisual)
	end)
end

require(ReplicatedStorage.Modules.VoxelLassoBuilder).MeshReady:Connect(function(tier: number)
	local heldId = localPlayer:GetAttribute("HeldItemId")
	local def = findLassoDef(if localPlayer:GetAttribute("HeldItemType") == "Lasso" and type(heldId) == "string"
		then heldId else equippedLassoId)
	if def.tier == tier then scheduleHeldRebuild() end
end)

local function restoreStandingState()
	setSitAnimation(false)
	local char = localPlayer.Character
	local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
	local root = if char then char:FindFirstChild("HumanoidRootPart") else nil
	local onTread = localPlayer:GetAttribute("OnTreadmill") == true
	if hum then
		hum.HipHeight = defaultHipHeight
	end
	if not onTread and root and root:IsA("BasePart") then
		root.CFrame = root.CFrame + Vector3.new(0, 0.8, 0)
	end
	if hum and not onTread then
		pcall(function()
			hum:ChangeState(Enum.HumanoidStateType.Running)
		end)
	end
end

local function destroyLocalVehicleVisual(playDespawn: boolean)
	if activeVehicleIsPrimordial then
		PrimordialVehicleController.Unregister(localPlayer, playDespawn)
		activeVehicleModel = nil
		activeVehicleIsPrimordial = false
	elseif activeVehicleModel then
		activeVehicleModel:Destroy()
		activeVehicleModel = nil
		activeVehicleIsPrimordial = false
	end
end

local function buildVehicleVisual(): Model
	local def = findVehicleDef(equippedVehicleId)
	local isPrim = isPrimordialVehicleDef(def)
	local m = AnimalVisualBuilder.BuildVehicleModel(def, 1.0, {
		forViewport = false,
		lowVFX = lowVFXEnabled or disableVFXEnabled,
	})
	if disableVFXEnabled then
		stripModelVFX(m)
	end
	m.Name = if isPrim then def.id else "ActiveRangerVehicle"
	activeVehicleIsPrimordial = isPrim
	vehicleBotRel = if isPrim then 0 else AnimalVisualBuilder.GetModelVerticalBounds(m)
	m.Parent = Workspace

	if isPrim then
		local char = localPlayer.Character
		local root = if char then char:FindFirstChild("HumanoidRootPart") else nil
		local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
		local seatOffsetZ = tonumber(m:GetAttribute("SeatOffsetZ")) or -0.45
		local initCF = CFrame.new(0, 0, 0)
		if root and root:IsA("BasePart") then
			local flatLook = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
			flatLook = if flatLook.Magnitude > 0.05 then flatLook.Unit else Vector3.new(0, 0, -1)
			local estY = root.Position.Y - ((if hum then hum.HipHeight else defaultHipHeight) + root.Size.Y * 0.5)
			local basePos = Vector3.new(root.Position.X, estY, root.Position.Z)
			initCF = CFrame.lookAt(basePos, basePos + flatLook) * CFrame.new(0, 0, seatOffsetZ)
		end
		PrimordialVehicleController.Register(localPlayer, m, initCF)
	end
	return m
end

local function rebuildMountVisual()
	if activeMountModel then
		activeMountModel:Destroy()
		activeMountModel = nil
	end
	activeMountAnchor = nil
	activeMountRootJoint = nil
	activeMountRootRelPivot = CFrame.identity
	activeMountLegacyAnchorRelPivot = CFrame.identity
	mountSmoothPitch = 0
	mountSmoothBank = 0

	local uid = tostring(localPlayer:GetAttribute("MountedAnimalUid") or "")
	local char = localPlayer.Character
	local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
	if uid == "" then
		mountIsWinged = false
		mountFlightPhase = 0
		if not isRidingVehicle then
			restoreStandingState()
		end
		pcall(rebuildHeldVisual)
		return
	end

	pcall(rebuildHeldVisual)
	local speciesId = tostring(localPlayer:GetAttribute("MountedAnimalId") or "Capybara")
	local mutation = tostring(localPlayer:GetAttribute("MountedAnimalMutation") or "Normal")
	local sizeRatio = tonumber(localPlayer:GetAttribute("MountedAnimalSize")) or 1.0
	local vpMod = VoxelPets.GetSpeciesModule(speciesId)
	local isColossus = (vpMod ~= nil and vpMod.Archetype == "CataclysmColossus")
	local isWingedVoxel = (
		vpMod ~= nil
		and (
			vpMod.Archetype == "WingedDrake"
			or vpMod.Archetype == "CataclysmColossus"
			or vpMod.Archetype == "EasternSerpent"
			or vpMod.Archetype == "AquaticPlesiosaur"
		)
	)
	local spec = AnimalConfig.GetById(speciesId)
	local keepRig = VoxelPets.IsVoxelRigSpecies(speciesId)
	local isLegacyBird = (not keepRig) and (spec ~= nil and spec.shapeStyle == "Bird")
	mountIsWinged = isWingedVoxel or isLegacyBird
	mountFlightPhase = 0

	local mountScale = if isColossus
		then math.clamp(sizeRatio * 1.15, 1.05, 2.0)
		else math.clamp(sizeRatio * 0.88, 0.80, 1.85)
	local m = AnimalVisualBuilder.BuildAnimalModel(speciesId, mountScale, mutation :: any, false)
	if disableVFXEnabled then
		stripModelVFX(m)
	end
	m.Name = "MountedAnimal"
	local anchor, anchorAboveFeet, botRel = AnimalVisualBuilder.AttachMountAnchor(m, mountIsWinged)
	mountBotRel = botRel
	activeMountAnchor = anchor
	local rJoint = if m.PrimaryPart then m.PrimaryPart:FindFirstChild("RootJoint") else nil
	activeMountRootJoint = if rJoint and rJoint:IsA("Motor6D") then rJoint else nil
	activeMountRootRelPivot = if m.PrimaryPart then m.PrimaryPart.PivotOffset:Inverse() else CFrame.identity
	activeMountLegacyAnchorRelPivot = m:GetPivot():ToObjectSpace(anchor.WorldCFrame)
	m.Parent = Workspace
	activeMountModel = m
	syncHeldPetOutline(m)

	if hum then
		local root = if char then char:FindFirstChild("HumanoidRootPart") else nil
		local rootHalfY = if root and root:IsA("BasePart") then root.Size.Y * 0.5 else 1.0
		local legBase = if hum.RigType == Enum.HumanoidRigType.R6 then 2.0 else 0.0
		local seatDropY = 1.05
		local hoverClearance = if mountIsWinged then math.clamp(1.25 + 0.30 * mountScale, 1.35, 2.5) else 0.0
		hum.HipHeight = math.max(defaultHipHeight + 0.35, anchorAboveFeet + hoverClearance + seatDropY - legBase - rootHalfY)
	end
	setSitAnimation(true)
end

local function setRidingVehicle(state: boolean)
	local wasRiding = isRidingVehicle
	isRidingVehicle = state
	localPlayer:SetAttribute("IsRidingVehicle", state)
	if state and tostring(localPlayer:GetAttribute("MountedAnimalUid") or "") ~= "" then
		Remotes.Get("MountAnimal"):FireServer("")
		if activeMountModel then
			activeMountModel:Destroy()
			activeMountModel = nil
		end
	end
	Remotes.Get("SetMovementState"):FireServer("IsRidingVehicle", state)

	local char = localPlayer.Character
	local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil

	destroyLocalVehicleVisual(not state and wasRiding)
	if state then
		if not char or not hum or hum.Health <= 0 then
			isRidingVehicle = false
			localPlayer:SetAttribute("IsRidingVehicle", false)
			return
		end
		pcall(rebuildHeldVisual)
		local def = findVehicleDef(equippedVehicleId)
		local isPrim = isPrimordialVehicleDef(def)
		setSitAnimation(true)
		activeVehicleModel = buildVehicleVisual()
		if hum then
			if isPrim then
				local r6Hip = if activeVehicleModel then (tonumber(activeVehicleModel:GetAttribute("SeatHipR6")) or 0.55) else 0.55
				local r15Bonus = if activeVehicleModel then (tonumber(activeVehicleModel:GetAttribute("SeatHipBonusR15")) or 0.06) else 0.06
				hum.HipHeight = if hum.RigType == Enum.HumanoidRigType.R6 then r6Hip else (defaultHipHeight + r15Bonus)
			else
				hum.HipHeight = defaultHipHeight + 0.35
			end
		end
	elseif wasRiding and tostring(localPlayer:GetAttribute("MountedAnimalUid") or "") == "" then
		restoreStandingState()
		pcall(rebuildHeldVisual)
	else
		pcall(rebuildHeldVisual)
	end
end

local function rebuildTowedCrateVisuals()
	local rawJson = tostring(localPlayer:GetAttribute("TowedCratesJson") or "[]")
	local count = tonumber(localPlayer:GetAttribute("TowedCrateCount")) or 0
	local sig = rawJson .. "|" .. tostring(count)
	if sig == lastTowSig then
		return
	end
	lastTowSig = sig

	for _, entry in ipairs(towedCrateMotors) do
		if entry.motor and entry.motor.Parent then
			entry.motor:Destroy()
		end
	end
	table.clear(towedCrateMotors)
	for _, m in ipairs(towedCrateVisuals) do
		if m then m:Destroy() end
	end
	table.clear(towedCrateVisuals)

	local parsed: { { b: string?, r: string?, s: number?, v: number? } } = {}
	local ok, decoded = pcall(function()
		return HttpService:JSONDecode(rawJson)
	end)
	if ok and type(decoded) == "table" then
		parsed = decoded
	end

	local char = localPlayer.Character
	local root = if char then char:FindFirstChild("HumanoidRootPart") else nil
	local attachRoot: BasePart? = if root and root:IsA("BasePart") then root else nil

	local targetCount = if count <= 0 then 0 else math.max(#parsed, count)
	-- Track running vertical stack height above raised hands so FULL-SIZE crates (tiny Micro up to huge Colossal!) never shrink or clip into head/each other
	local stackBottomY = 3.05
	for i = 1, targetCount do
		local entry = parsed[i]
		local biomeId = if entry and entry.b then tostring(entry.b) else "PineWoods"
		local rarity = (if entry and entry.r then tostring(entry.r) else "Common") :: any
		local scale = if entry and type(entry.s) == "number" then entry.s else 1.0
		local variantIdx = if entry and type(entry.v) == "number" then entry.v else nil

		-- Preserve true 1:1 world crate size (no artificial 0.52x shrink!), lowDetail + Motor6D weld for zero 60 FPS BVH cost
		local m = AnimalVisualBuilder.BuildCrateModel(rarity, biomeId, math.clamp(scale, 0.55, 3.25), {
			isBuried = false,
			canCollide = false,
			showBeacon = false,
			variant = variantIdx,
			lowDetail = true,
		})
		local primary = m.PrimaryPart or m:FindFirstChildWhichIsA("BasePart", true)
		if primary and not m.PrimaryPart then
			m.PrimaryPart = primary
		end
		for _, d in ipairs(m:GetDescendants()) do
			if d:IsA("BasePart") then
				d.CanCollide = false
				d.CanQuery = false
				d.CanTouch = false
				d.Massless = true
				d.CastShadow = false
			elseif d:IsA("PointLight") or d:IsA("SpotLight") or d:IsA("SurfaceLight") then
				d:Destroy()
			end
		end
		m.Name = "ClientCarriedCrate_" .. i

		if attachRoot and char and primary then
			-- Measure exact crate vertical bounds so its bottom rests cleanly at stackBottomY above hands/previous crate
			local bbCF, bbSize = m:GetBoundingBox()
			local pivY = m:GetPivot().Position.Y
			local botRel = (bbCF.Position.Y - bbSize.Y * 0.5) - pivY
			local targetPivotY = stackBottomY - botRel
			stackBottomY += bbSize.Y + 0.16

			local baseOffset = CFrame.new(0, targetPivotY, -0.20)
			m:PivotTo(attachRoot.CFrame * baseOffset)
			local relC1 = primary.CFrame:ToObjectSpace(m:GetPivot())
			for _, d in ipairs(m:GetDescendants()) do
				if d:IsA("BasePart") and d ~= primary then
					local wc = Instance.new("WeldConstraint")
					wc.Part0 = primary
					wc.Part1 = d
					wc.Parent = primary
					d.Anchored = false
				end
			end
			primary.Anchored = false
			m.Parent = char

			local motor = Instance.new("Motor6D")
			motor.Name = "CarriedCrateMotor_" .. i
			motor.Part0 = attachRoot
			motor.Part1 = primary
			motor.C0 = baseOffset
			motor.C1 = relC1
			motor.Parent = attachRoot
			table.insert(towedCrateMotors, { model = m, motor = motor, index = i })
		else
			m.Parent = Workspace
		end
		table.insert(towedCrateVisuals, m)
	end

	if targetCount > 0 and localPlayer:GetAttribute("OnTreadmill") ~= true then
		scheduleHeldRebuild()
		local mountedNow = tostring(localPlayer:GetAttribute("MountedAnimalUid") or "")
		if not isRidingVehicle and mountedNow == "" then
			setHoldAnimation(true)
		end
	elseif not activeHeldModel then
		setHoldAnimation(false)
		scheduleHeldRebuild()
	end
end

local function refreshAllMountsAndVehiclesForSettings()
	if tostring(localPlayer:GetAttribute("MountedAnimalUid") or "") ~= "" then
		rebuildMountVisual()
	end
	if isRidingVehicle then
		setRidingVehicle(true)
	end
	pcall(rebuildHeldVisual)
	for _, rp in ipairs(Players:GetPlayers()) do
		if rp ~= localPlayer then
			if remoteMountStates[rp] then
				clearRemoteMount(rp)
				task.spawn(syncRemoteMount, rp)
			end
			if remoteVehicleStates[rp] then
				clearRemoteVehicle(rp, false)
				task.spawn(syncRemoteVehicle, rp)
			end
			if remoteHeldPetStates[rp] then
				clearRemoteHeldPet(rp)
				task.spawn(syncRemoteHeldPet, rp)
			end
		end
	end
end

local function applyClientVFXAndSizeSettings(nextLow: boolean, nextDisable: boolean, nextCompact: boolean)
	local vfxChanged = (nextLow ~= lowVFXEnabled) or (nextDisable ~= disableVFXEnabled)
	local sizeChanged = (nextCompact ~= compactPetSizeEnabled)
	lowVFXEnabled = nextLow
	disableVFXEnabled = nextDisable
	compactPetSizeEnabled = nextCompact
	if vfxChanged then
		PrimordialVehicleController.SetLowVFX(lowVFXEnabled or disableVFXEnabled)
		applyAllTrackedPlayerTrails()
		scheduleHeldRebuild()
	end
	if vfxChanged or sizeChanged then
		refreshAllMountsAndVehiclesForSettings()
	end
end

localPlayer:GetAttributeChangedSignal("LocalOverride_compactPetSize"):Connect(function()
	local ov = localPlayer:GetAttribute("LocalOverride_compactPetSize")
	if type(ov) == "boolean" then
		applyClientVFXAndSizeSettings(lowVFXEnabled, disableVFXEnabled, ov)
	end
end)

localPlayer:GetAttributeChangedSignal("LocalOverride_disableVFX"):Connect(function()
	local ov = localPlayer:GetAttribute("LocalOverride_disableVFX")
	if type(ov) == "boolean" then
		applyClientVFXAndSizeSettings(lowVFXEnabled or ov, ov, compactPetSizeEnabled)
	end
end)

localPlayer:GetAttributeChangedSignal("Setting_compactPetSize"):Connect(function()
	if localPlayer:GetAttribute("LocalOverride_compactPetSize") == nil then
		local v = localPlayer:GetAttribute("Setting_compactPetSize") == true
		applyClientVFXAndSizeSettings(lowVFXEnabled, disableVFXEnabled, v)
	end
end)

localPlayer:GetAttributeChangedSignal("Setting_disableVFX"):Connect(function()
	if localPlayer:GetAttribute("LocalOverride_disableVFX") == nil then
		local v = localPlayer:GetAttribute("Setting_disableVFX") == true
		applyClientVFXAndSizeSettings(lowVFXEnabled or v, v, compactPetSizeEnabled)
	end
end)

local function refreshAllHeldPetOutlines()
	if activeHeldModel and activeHeldOverhead then
		syncHeldPetOutline(activeHeldModel)
	end
	if activeMountModel and activeMountModel.Parent then
		syncHeldPetOutline(activeMountModel)
	end
	for _, st in pairs(remoteHeldPetStates) do
		if st.model and st.model.Parent then
			syncHeldPetOutline(st.model)
		end
	end
	for _, mst in pairs(remoteMountStates) do
		if mst.model and mst.model.Parent then
			syncHeldPetOutline(mst.model)
		end
	end
end

localPlayer:GetAttributeChangedSignal("LocalOverride_petOutline"):Connect(function()
	local ov = localPlayer:GetAttribute("LocalOverride_petOutline")
	if type(ov) == "boolean" then
		petOutlineEnabled = ov
		refreshAllHeldPetOutlines()
	end
end)

localPlayer:GetAttributeChangedSignal("Setting_petOutline"):Connect(function()
	if localPlayer:GetAttribute("LocalOverride_petOutline") == nil then
		petOutlineEnabled = localPlayer:GetAttribute("Setting_petOutline") ~= false
		refreshAllHeldPetOutlines()
	end
end)

Remotes.Get("ProfileSync").OnClientEvent:Connect(function(profile)
	if type(profile) ~= "table" then return end
	if type(profile.settings) == "table" then
		local nowClk = os.clock()
		local function pickSettingBool(key: string, defaultTrue: boolean): boolean
			local srvVal = if defaultTrue then ((profile.settings :: any)[key] ~= false) else ((profile.settings :: any)[key] == true)
			local ov = localPlayer:GetAttribute("LocalOverride_" .. key)
			if type(ov) == "boolean" then
				local ovAt = tonumber(localPlayer:GetAttribute("LocalOverrideAt_" .. key)) or 0
				if ov ~= srvVal and (ovAt == 0 or (nowClk - ovAt) < 2.5) then
					return ov
				end
			end
			return srvVal
		end
		petOutlineEnabled = pickSettingBool("petOutline", true)
		refreshAllHeldPetOutlines()
		local nextDisable = pickSettingBool("disableVFX", false)
		local nextCompact = pickSettingBool("compactPetSize", false)
		local nextLow = (profile.settings.lowVFX == true) or (profile.settings.graphicsQuality == "Low") or nextDisable
		applyClientVFXAndSizeSettings(nextLow, nextDisable, nextCompact)
	end
	if profile.equippedLasso and profile.equippedLasso ~= equippedLassoId then
		equippedLassoId = profile.equippedLasso
		scheduleHeldRebuild()
	end
	local nextTrail = tostring(profile.equippedTrail or "")
	if nextTrail ~= equippedTrailId then
		equippedTrailId = nextTrail
		if localPlayer.Character then
			applyTrailToPlayer(localPlayer, localPlayer.Character)
		end
	end
	if profile.equippedVehicle ~= equippedVehicleId then
		equippedVehicleId = profile.equippedVehicle
		if isRidingVehicle then
			setRidingVehicle(true)
		else
			scheduleHeldRebuild()
		end
	end
end)

Remotes.Get("SpawnVehicle").OnClientEvent:Connect(function(forceState)
	setRidingVehicle(if type(forceState) == "boolean" then forceState else not isRidingVehicle)
end)

local function tryTriggerVehicleBoost()
	if not isRidingVehicle then
		return
	end
	local def = findVehicleDef(equippedVehicleId)
	if not def.boostDuration or def.boostDuration <= 0 then
		return
	end
	local now = os.clock()
	if (now - lastLocalBoostPress) < 0.35 then
		return
	end
	lastLocalBoostPress = now
	Remotes.Get("VehicleBoost"):FireServer()
end

localPlayer.AttributeChanged:Connect(function(attrName)
	if attrName == "TowedCrateCount" or attrName == "TowedCratesJson" then
		rebuildTowedCrateVisuals()
	elseif attrName == "ToggleVehicleRequest" then
		setRidingVehicle(not isRidingVehicle)
	elseif attrName == "TriggerVehicleBoostRequest" then
		tryTriggerVehicleBoost()
	elseif attrName == "EquippedVehicle" then
		local nextVeh = tostring(localPlayer:GetAttribute("EquippedVehicle") or "")
		if nextVeh ~= "" and nextVeh ~= equippedVehicleId then
			equippedVehicleId = nextVeh
			if isRidingVehicle then
				setRidingVehicle(true)
			else
				scheduleHeldRebuild()
			end
		end
	elseif attrName == "ClientPullingCrate" or attrName == "HeldItemType" or attrName == "HeldItemId" or attrName == "HeldItemSpecies" or attrName == "HeldItemMutation" or attrName == "HeldItemBiome" or attrName == "HeldItemRarity" or attrName == "HeldItemScale" or attrName == "HeldItemMerged" or attrName == "OnTreadmill" then
		scheduleHeldRebuild()
		if attrName == "OnTreadmill" then
			if localPlayer:GetAttribute("OnTreadmill") == true then
				setHoldAnimation(false)
			elseif #towedCrateVisuals > 0 then
				setHoldAnimation(true)
			end
		end
	elseif attrName == "MountedAnimalUid" or attrName == "MountedAnimalId" or attrName == "MountedAnimalMutation" or attrName == "MountedAnimalSize" then
		if tostring(localPlayer:GetAttribute("MountedAnimalUid") or "") ~= "" and isRidingVehicle then
			isRidingVehicle = false
			destroyLocalVehicleVisual(false)
		end
		rebuildMountVisual()
		if attrName == "MountedAnimalUid" then
			scheduleHeldRebuild()
		end
	end
end)

UserInputService.InputBegan:Connect(function(input, gp)
	if gp then return end
	if input.KeyCode == Enum.KeyCode.V then
		setRidingVehicle(not isRidingVehicle)
	elseif
		input.KeyCode == Enum.KeyCode.LeftShift
		or input.KeyCode == Enum.KeyCode.RightShift
		or input.KeyCode == Enum.KeyCode.ButtonL2
	then
		tryTriggerVehicleBoost()
	end
end)

localPlayer.CharacterRemoving:Connect(function()
	clearHeldVisual()
	destroyLocalVehicleVisual(false)
	if activeMountModel then
		activeMountModel:Destroy()
		activeMountModel = nil
	end
	for _, m in ipairs(towedCrateVisuals) do
		if m.Parent then m:Destroy() end
	end
	table.clear(towedCrateVisuals)
	table.clear(towedCrateMotors)
	lastTowSig = ""
	if activeSitTrack then
		pcall(function() activeSitTrack:Stop(0); activeSitTrack:Destroy() end)
		activeSitTrack = nil
	end
	if activeHoldTrack then
		pcall(function() activeHoldTrack:Stop(0); activeHoldTrack:Destroy() end)
		activeHoldTrack = nil
	end
	cachedHoldAnimator = nil
end)

local function bindCharacterDeathCleanup(char: Model)
	local hum = char:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.Died:Connect(function()
			destroyLocalVehicleVisual(false)
		end)
	end
end

localPlayer.CharacterAdded:Connect(function(char)
	bindCharacterDeathCleanup(char)
	task.wait(0.2)
	captureDefaultHipHeight(char)
	if (tonumber(localPlayer:GetAttribute("TowedCrateCount")) or 0) > 0 then
		lastTowSig = ""
		rebuildTowedCrateVisuals()
	end
	if isRidingVehicle then
		setRidingVehicle(true)
	elseif tostring(localPlayer:GetAttribute("MountedAnimalUid") or "") ~= "" then
		rebuildMountVisual()
	else
		pcall(rebuildHeldVisual)
	end
end)
if localPlayer.Character then
	bindCharacterDeathCleanup(localPlayer.Character)
	captureDefaultHipHeight(localPlayer.Character)
	if tostring(localPlayer:GetAttribute("MountedAnimalUid") or "") ~= "" then
		rebuildMountVisual()
	else
		pcall(rebuildHeldVisual)
	end
end

local groundRayParams = RaycastParams.new()
groundRayParams.FilterType = Enum.RaycastFilterType.Exclude
groundRayParams.IgnoreWater = true
local rayIgnoreList: { Instance } = {}
local lastFilterChar: Model? = nil
local lastFilterVeh: Model? = nil
local lastFilterMount: Model? = nil
local lastFilterTowCount = -1
local lastFilterRemoteCount = -1

local remoteRayParams = RaycastParams.new()
remoteRayParams.FilterType = Enum.RaycastFilterType.Exclude
remoteRayParams.IgnoreWater = true
local remoteRayList: { Instance } = {}

local POSE_CARRY_RSH = CFrame.Angles(math.rad(165), 0, math.rad(-12))
local POSE_CARRY_LSH = CFrame.Angles(math.rad(165), 0, math.rad(12))
local POSE_CARRY_ELB = CFrame.Angles(math.rad(20), 0, 0)
local POSE_HOLD_RSH = CFrame.Angles(math.rad(72), 0, math.rad(-6))
local POSE_HOLD_RELB = CFrame.Angles(math.rad(22), 0, 0)

local cachedJointChar: Model? = nil
local cachedRootJoint: any = nil
local cachedRSh: any = nil
local cachedLSh: any = nil
local cachedRElb: any = nil
local cachedLElb: any = nil
local cachedWaist: any = nil
local cachedNeck: any = nil
local cachedRHip: any = nil
local cachedLHip: any = nil
local cachedRKnee: any = nil
local cachedLKnee: any = nil
local lastSeenLassoTapAt = 0
local lassoTapCount = 0

local function findJoint(char: Model, r15Name: string, r6Name: string): any
	for _, d in ipairs(char:GetDescendants()) do
		if (d:IsA("Motor6D") or d:IsA("AnimationConstraint")) and (d.Name == r15Name or d.Name == r6Name) then
			return d
		end
	end
	return nil
end

local function refreshJointCache(char: Model)
	cachedJointChar = char
	cachedRootJoint = findJoint(char, "Root", "RootJoint")
	cachedRSh = findJoint(char, "RightShoulder", "Right Shoulder")
	cachedLSh = findJoint(char, "LeftShoulder", "Left Shoulder")
	cachedRElb = findJoint(char, "RightElbow", "RightElbow")
	cachedLElb = findJoint(char, "LeftElbow", "LeftElbow")
	cachedWaist = findJoint(char, "Waist", "Waist")
	cachedNeck = findJoint(char, "Neck", "Neck")
	cachedRHip = findJoint(char, "RightHip", "Right Hip")
	cachedLHip = findJoint(char, "LeftHip", "Left Hip")
	cachedRKnee = findJoint(char, "RightKnee", "RightKnee")
	cachedLKnee = findJoint(char, "LeftKnee", "LeftKnee")
end

RunService.RenderStepped:Connect(function(dt: number)
	local char = localPlayer.Character
	local root = if char then char:FindFirstChild("HumanoidRootPart") else nil
	local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
	if not char or not root or not root:IsA("BasePart") then return end

	local function resolveGroundAndLook(sampleWheelSpan: number?): (number, Vector3)
		local remoteCount = 0
		for _, rv in pairs(remoteVehicleStates) do
			if rv.model.Parent then
				remoteCount += 1
			end
		end
		for _, rm in pairs(remoteMountStates) do
			if rm.model.Parent then
				remoteCount += 1
			end
		end
		if
			char ~= lastFilterChar
			or activeVehicleModel ~= lastFilterVeh
			or activeMountModel ~= lastFilterMount
			or #towedCrateVisuals ~= lastFilterTowCount
			or remoteCount ~= lastFilterRemoteCount
		then
			lastFilterChar = char
			lastFilterVeh = activeVehicleModel
			lastFilterMount = activeMountModel
			lastFilterTowCount = #towedCrateVisuals
			lastFilterRemoteCount = remoteCount
			table.clear(rayIgnoreList)
			table.insert(rayIgnoreList, char)
			if activeVehicleModel then table.insert(rayIgnoreList, activeVehicleModel) end
			if activeMountModel then table.insert(rayIgnoreList, activeMountModel) end
			for _, cm in ipairs(towedCrateVisuals) do table.insert(rayIgnoreList, cm) end
			for _, rv in pairs(remoteVehicleStates) do
				if rv.model.Parent then table.insert(rayIgnoreList, rv.model) end
			end
			for _, rm in pairs(remoteMountStates) do
				if rm.model.Parent then table.insert(rayIgnoreList, rm.model) end
			end
			groundRayParams.FilterDescendantsInstances = rayIgnoreList
		end

		local flatLook = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
		if flatLook.Magnitude < 0.05 then
			flatLook = Vector3.new(0, 0, -1)
		else
			flatLook = flatLook.Unit
		end

		local r6Leg = if hum and hum.RigType == Enum.HumanoidRigType.R6 then 2.0 else 0
		local feetY = root.Position.Y - ((if hum then hum.HipHeight else defaultHipHeight) + root.Size.Y * 0.5 + r6Leg)
		local res = Workspace:Raycast(root.Position + Vector3.new(0, 2.0, 0), Vector3.new(0, -18, 0), groundRayParams)
		local groundY = if res then res.Position.Y else feetY

		-- Multi-point footprint sampling for vehicles so wheels straddling road curbs / trails never sink into higher paving
		if sampleWheelSpan and sampleWheelSpan > 0 then
			local flatRight = Vector3.new(-flatLook.Z, 0, flatLook.X)
			local maxAllowedY = groundY + 0.85
			for _, side in ipairs({ -1, 1 }) do
				local sidePos = root.Position + flatRight * (side * sampleWheelSpan)
				local sRes = Workspace:Raycast(sidePos + Vector3.new(0, 2.0, 0), Vector3.new(0, -18, 0), groundRayParams)
				if sRes and sRes.Instance.CanCollide and sRes.Position.Y > groundY and sRes.Position.Y <= maxAllowedY then
					groundY = sRes.Position.Y
				end
			end
		end

		-- If player jumps while riding a vehicle, lift the vehicle with the avatar instead of leaving tires behind
		if sampleWheelSpan and feetY > groundY + 0.35 then
			groundY = feetY
		end

		return groundY, flatLook
	end

	if activeMountModel and activeMountModel.PrimaryPart then
		local now = os.clock()
		local vel = root.AssemblyLinearVelocity
		local horizSpeed = Vector3.new(vel.X, 0, vel.Z).Magnitude
		local isVoxelRig = (activeMountModel:GetAttribute("VoxelRig") == true)
		if isVoxelRig then
			local mountSp = activeMountModel:GetAttribute("SpeciesId")
			local onTread = (localPlayer:GetAttribute("OnTreadmill") == true)
			if (activeMountModel:GetAttribute("IsBlenderMesh") == true or mountSp == "AncientCelestialGuardian" or mountSp == "AbyssalShark" or mountSp == "CrystalWolf") and onTread then
				VoxelPets.StepRig(activeMountModel, "Treadmill" :: any, now, 0)
			elseif mountIsWinged then
				mountFlightPhase += dt * (if horizSpeed > 2 then 1.40 else 0.92)
				VoxelPets.StepRig(activeMountModel, "Fly", mountFlightPhase, 0)
			else
				VoxelPets.StepRig(activeMountModel, if horizSpeed > 2 then "Ride" else "Idle", now, 0)
			end
		elseif activeMountModel:GetAttribute("LegacyRig") == true then
			AnimalVisualBuilder.StepLegacyRig(
				activeMountModel,
				if mountIsWinged then "Fly" elseif horizSpeed > 2 then "Ride" else "Idle",
				now,
				0
			)
		end

		local groundY, flatLook = resolveGroundAndLook()
		local signedCrossY = mountLastLook:Cross(flatLook).Y
		mountLastLook = flatLook

		local targetExtraPitch = if isVoxelRig
			then (if mountIsWinged and horizSpeed > 2 then math.clamp(-horizSpeed * 0.0022, -0.18, -0.05) else 0)
			elseif mountIsWinged then (-0.24 + (if horizSpeed > 2 then -0.08 else math.sin(now * 3) * 0.04))
			elseif horizSpeed > 2 then math.sin(now * 11) * 0.1
			else 0
		local targetBank = if mountIsWinged
			then math.clamp(-signedCrossY / math.max(dt, 0.016) * 0.06, -0.26, 0.26)
			else 0

		local alpha = math.min(1, dt * 8)
		mountSmoothPitch += (targetExtraPitch - mountSmoothPitch) * alpha
		mountSmoothBank += (targetBank - mountSmoothBank) * alpha

		local mountRot = CFrame.lookAt(Vector3.zero, flatLook) * CFrame.Angles(mountSmoothPitch, 0, mountSmoothBank)
		local anchorOffsetWorld: Vector3
		if isVoxelRig and activeMountRootJoint and activeMountAnchor then
			local anchorRelPivot = activeMountRootRelPivot * (activeMountRootJoint.C0 * activeMountRootJoint.Transform * activeMountRootJoint.C1:Inverse()) * activeMountAnchor.CFrame
			anchorOffsetWorld = (mountRot * anchorRelPivot).Position
		elseif activeMountAnchor then
			anchorOffsetWorld = (mountRot * activeMountLegacyAnchorRelPivot).Position
		else
			local hoverBob = if mountIsWinged then math.sin(now * 3.5) * 0.22 else 0
			anchorOffsetWorld = Vector3.new(0, -mountBotRel - hoverBob, 0)
		end

		local seatDropY = 1.05
		local targetSeatPos = Vector3.new(root.Position.X, root.Position.Y - seatDropY, root.Position.Z)
		local pivotPos = targetSeatPos - anchorOffsetWorld
		if not mountIsWinged then
			pivotPos = Vector3.new(pivotPos.X, math.max(pivotPos.Y, groundY - mountBotRel - 0.15), pivotPos.Z)
		end
		activeMountModel:PivotTo(CFrame.new(pivotPos) * mountRot)
	end

	local camNow = Workspace.CurrentCamera
	local activeCamPos = if camNow then camNow.CFrame.Position else root.Position

	if isRidingVehicle and activeVehicleModel then
		-- Multi-point ground raycast keeps all 4 tires planted 0.00 studs flush on roads, curbs & terrain!
		local groundY, flatLook = resolveGroundAndLook(if activeVehicleIsPrimordial then 3.2 else 1.5)
		local wheelGroundPos = Vector3.new(root.Position.X, groundY - vehicleBotRel, root.Position.Z)
		local baseCF = CFrame.lookAt(wheelGroundPos, wheelGroundPos + flatLook)
		if activeVehicleIsPrimordial then
			local primHandle = PrimordialVehicleController.GetHandle(localPlayer)
			if primHandle then
				local vel = root.AssemblyLinearVelocity
				local horizVel = Vector3.new(vel.X, 0, vel.Z)
				local moveDir = if hum then hum.MoveDirection else Vector3.zero
				local seatOffsetZ = tonumber(activeVehicleModel:GetAttribute("SeatOffsetZ")) or -0.45
				PrimordialVehicleController.StepHandle(primHandle, dt, baseCF * CFrame.new(0, 0, seatOffsetZ), horizVel, moveDir, activeCamPos)
			end
		else
			activeVehicleModel:PivotTo(baseCF)
		end
	end

	-- Centralized multiplayer vehicle visuals & Primordial Void Dragon animations for remote players
	for rp, rv in pairs(remoteVehicleStates) do
		local rChar = rp.Character
		local rRoot = if rChar then rChar:FindFirstChild("HumanoidRootPart") else nil
		if not rp.Parent or not rChar or not rRoot or not rRoot:IsA("BasePart") or not rv.model.Parent then
			clearRemoteVehicle(rp, false)
			continue
		end
		local rHum = rChar:FindFirstChildOfClass("Humanoid")
		local rLook = Vector3.new(rRoot.CFrame.LookVector.X, 0, rRoot.CFrame.LookVector.Z)
		rLook = if rLook.Magnitude > 0.05 then rLook.Unit else Vector3.new(0, 0, -1)
		local r6Leg = if rHum and rHum.RigType == Enum.HumanoidRigType.R6 then 2.0 else 0
		local rHip = if rHum and rHum.HipHeight > 0.2 then rHum.HipHeight else 2.2
		local rGroundY = rRoot.Position.Y - (rHip + rRoot.Size.Y * 0.5 + r6Leg)
		if (rRoot.Position - activeCamPos).Magnitude <= 120 then
			rv.rayAccum += dt
			if rv.rayAccum >= 0.065 or rv.cachedGroundY == nil then
				rv.rayAccum = 0
				remoteRayList[1] = rChar
				remoteRayList[2] = rv.model
				remoteRayParams.FilterDescendantsInstances = remoteRayList
				local rRes = Workspace:Raycast(rRoot.Position + Vector3.new(0, 2.0, 0), Vector3.new(0, -16, 0), remoteRayParams)
				if rRes and rRes.Instance.CanCollide then
					rv.cachedGroundY = rRes.Position.Y
				else
					rv.cachedGroundY = nil
				end
			end
			if rv.cachedGroundY ~= nil then
				rGroundY = math.max(rv.cachedGroundY, rGroundY)
			end
		end
		local rBasePos = Vector3.new(rRoot.Position.X, rGroundY - rv.botRel, rRoot.Position.Z)
		local rBaseCF = CFrame.lookAt(rBasePos, rBasePos + rLook)
		if rv.isPrimordial then
			local rHandle = PrimordialVehicleController.GetHandle(rp)
			if rHandle then
				local rVel = rRoot.AssemblyLinearVelocity
				local rSeatZ = tonumber(rv.model:GetAttribute("SeatOffsetZ")) or -0.45
				PrimordialVehicleController.StepHandle(rHandle, dt, rBaseCF * CFrame.new(0, 0, rSeatZ), Vector3.new(rVel.X, 0, rVel.Z), Vector3.zero, activeCamPos)
			end
		else
			rv.model:PivotTo(rBaseCF)
		end
	end

	-- Centralized multiplayer mounted pet visuals & animations for remote players
	local nowRemote = os.clock()
	for rp, rm in pairs(remoteMountStates) do
		local rChar = rp.Character
		local rRoot = if rChar then rChar:FindFirstChild("HumanoidRootPart") else nil
		if not rp.Parent or not rChar or not rRoot or not rRoot:IsA("BasePart") or not rm.model.Parent then
			clearRemoteMount(rp)
			continue
		end
		local rHum = rChar:FindFirstChildOfClass("Humanoid")
		local rVel = rRoot.AssemblyLinearVelocity
		local rHorizSpeed = Vector3.new(rVel.X, 0, rVel.Z).Magnitude
		if rm.isVoxelRig then
			local onTread = (rp:GetAttribute("OnTreadmill") == true)
			if (rm.model:GetAttribute("IsBlenderMesh") == true or rm.speciesId == "AncientCelestialGuardian" or rm.speciesId == "AbyssalShark" or rm.speciesId == "CrystalWolf") and onTread then
				VoxelPets.StepRig(rm.model, "Treadmill" :: any, nowRemote, 0)
			elseif rm.isWinged then
				rm.flightPhase += dt * (if rHorizSpeed > 2 then 1.40 else 0.92)
				VoxelPets.StepRig(rm.model, "Fly", rm.flightPhase, 0)
			else
				VoxelPets.StepRig(rm.model, if rHorizSpeed > 2 then "Ride" else "Idle", nowRemote, 0)
			end
		elseif rm.model:GetAttribute("LegacyRig") == true then
			AnimalVisualBuilder.StepLegacyRig(
				rm.model,
				if rm.isWinged then "Fly" elseif rHorizSpeed > 2 then "Ride" else "Idle",
				nowRemote,
				0
			)
		end

		local rLook = Vector3.new(rRoot.CFrame.LookVector.X, 0, rRoot.CFrame.LookVector.Z)
		rLook = if rLook.Magnitude > 0.05 then rLook.Unit else rm.lastLook
		local signedCrossY = rm.lastLook:Cross(rLook).Y
		rm.lastLook = rLook

		local targetPitch = if rm.isVoxelRig
			then (if rm.isWinged and rHorizSpeed > 2 then math.clamp(-rHorizSpeed * 0.0022, -0.18, -0.05) else 0)
			elseif rm.isWinged then (-0.24 + (if rHorizSpeed > 2 then -0.08 else math.sin(nowRemote * 3) * 0.04))
			elseif rHorizSpeed > 2 then math.sin(nowRemote * 11) * 0.1
			else 0
		local targetBank = if rm.isWinged
			then math.clamp(-signedCrossY / math.max(dt, 0.016) * 0.06, -0.26, 0.26)
			else 0
		local rAlpha = math.min(1, dt * 8)
		rm.smoothPitch += (targetPitch - rm.smoothPitch) * rAlpha
		rm.smoothBank += (targetBank - rm.smoothBank) * rAlpha

		local rMountRot = CFrame.lookAt(Vector3.zero, rLook) * CFrame.Angles(rm.smoothPitch, 0, rm.smoothBank)
		local anchorOffWorld: Vector3
		if rm.isVoxelRig and rm.rootJoint and rm.anchor then
			local anchorRelPivot = rm.rootRelPivot * (rm.rootJoint.C0 * rm.rootJoint.Transform * rm.rootJoint.C1:Inverse()) * rm.anchor.CFrame
			anchorOffWorld = (rMountRot * anchorRelPivot).Position
		elseif rm.anchor then
			anchorOffWorld = (rMountRot * rm.legacyAnchorRelPivot).Position
		else
			local hoverBob = if rm.isWinged then math.sin(nowRemote * 3.5) * 0.22 else 0
			anchorOffWorld = Vector3.new(0, -rm.botRel - hoverBob, 0)
		end

		local seatDropY = 1.05
		local targetSeatPos = Vector3.new(rRoot.Position.X, rRoot.Position.Y - seatDropY, rRoot.Position.Z)
		local pivotPos = targetSeatPos - anchorOffWorld
		if not rm.isWinged then
			local r6Leg = if rHum and rHum.RigType == Enum.HumanoidRigType.R6 then 2.0 else 0
			local rHip = if rHum and rHum.HipHeight > 0.2 then rHum.HipHeight else 2.2
			local rGroundY = rRoot.Position.Y - (rHip + rRoot.Size.Y * 0.5 + r6Leg)
			if (rRoot.Position - activeCamPos).Magnitude <= 120 then
				rm.rayAccum += dt
				if rm.rayAccum >= 0.08 or rm.cachedGroundY == nil then
					rm.rayAccum = 0
					remoteRayList[1] = rChar
					remoteRayList[2] = rm.model
					remoteRayParams.FilterDescendantsInstances = remoteRayList
					local rRes = Workspace:Raycast(rRoot.Position + Vector3.new(0, 2.0, 0), Vector3.new(0, -16, 0), remoteRayParams)
					if rRes and rRes.Instance.CanCollide then
						rm.cachedGroundY = rRes.Position.Y
					else
						rm.cachedGroundY = nil
					end
				end
				if rm.cachedGroundY ~= nil then
					rGroundY = math.max(rm.cachedGroundY, rGroundY)
				end
			end
			pivotPos = Vector3.new(pivotPos.X, math.max(pivotPos.Y, rGroundY - rm.botRel - 0.15), pivotPos.Z)
		end
		rm.model:PivotTo(CFrame.new(pivotPos) * rMountRot)
	end

	-- Held overhead pets are stepped inside RunService.Stepped below using Motor6D.Transform so joints stay synchronized while running.

	-- Self-healing 2 Hz reconciliation for remote vehicles & mounted pets (handles StreamingEnabled stream-in & join races)
	remoteSyncReconcileAccum += dt
	if remoteSyncReconcileAccum >= 0.5 then
		remoteSyncReconcileAccum = 0
		for _, rp in ipairs(Players:GetPlayers()) do
			if rp ~= localPlayer then
				local rChar = rp.Character
				local rRoot = if rChar then rChar:FindFirstChild("HumanoidRootPart") else nil
				if rChar and rChar.Parent and rRoot and rRoot:IsA("BasePart") then
					if rp:GetAttribute("IsRidingVehicle") == true then
						local vehId = tostring(rp:GetAttribute("EquippedVehicle") or "StarterATV")
						local rv = remoteVehicleStates[rp]
						if not rv or not rv.model.Parent or rv.vehicleId ~= vehId then
							task.spawn(syncRemoteVehicle, rp)
						end
					elseif remoteVehicleStates[rp] then
						clearRemoteVehicle(rp, false)
					end

					local mUid = tostring(rp:GetAttribute("MountedAnimalUid") or "")
					if mUid ~= "" then
						local rm = remoteMountStates[rp]
						if not rm or not rm.model.Parent or rm.uid ~= mUid then
							task.spawn(syncRemoteMount, rp)
						end
					elseif remoteMountStates[rp] then
						clearRemoteMount(rp)
					end

					local mode, sig = computeRemoteHeldSig(rp)
					if mode ~= "" then
						local rh = remoteHeldPetStates[rp]
						if not rh or not rh.model.Parent or rh.sig ~= sig or rh.char ~= rChar then
							task.spawn(syncRemoteHeldPet, rp)
						end
					elseif remoteHeldPetStates[rp] then
						clearRemoteHeldPet(rp)
					end
				end
			end
		end
	end

	-- Position grabbed crates OVERHEAD via zero-cost Motor6D.Transform (no 60 FPS Model:PivotTo BVH thrashing!)
	local isTread = localPlayer:GetAttribute("OnTreadmill") == true
	if #towedCrateMotors > 0 then
		local swayCF = if not isTread then CFrame.Angles(0, 0, math.sin(os.clock() * 6.5) * 0.04) else CFrame.identity
		for _, entry in ipairs(towedCrateMotors) do
			if entry.motor.Parent then
				entry.motor.Transform = swayCF
			end
		end
	elseif #towedCrateVisuals > 0 then
		-- Fallback only if character spawned right after crate pickup; rebind to Motor6D immediately
		lastTowSig = ""
		rebuildTowedCrateVisuals()
	end

	-- Throttled (~15 Hz) running-only Trail VFX toggle, speed scaling, and Rainbow hue shift
	trailUpdateAccum += dt
	if trailUpdateAccum >= 0.065 then
		trailUpdateAccum = 0
		local cam = Workspace.CurrentCamera
		local camPos = if cam then cam.CFrame.Position else root.Position
		local nowSec = os.clock()
		for p, st in pairs(playerTrailStates) do
			local stRoot = st.root
			if not stRoot or not stRoot.Parent then
				continue
			end
			local dist = (stRoot.Position - camPos).Magnitude
			local trailMoving = false
			local isRunning = false
			if (not disableVFXEnabled) and dist <= 160 then
				local v = stRoot.AssemblyLinearVelocity
				local horizSpeed = math.sqrt(v.X * v.X + v.Z * v.Z)
				local onTread = p:GetAttribute("OnTreadmill") == true
				trailMoving = (horizSpeed > 1.8)
				isRunning = trailMoving or onTread
				if trailMoving then
					local lifeScale = math.clamp(0.78 + horizSpeed / 65, 0.78, 1.55)
					local rSeq = if st.isRainbow then makeRainbowColorSeq((nowSec * 0.45) % 1) else nil
					if st.mainTrail then
						st.mainTrail.Lifetime = st.baseLifetime * lifeScale
						if rSeq then
							st.mainTrail.Color = rSeq
						end
					end
					if st.coreTrail then
						st.coreTrail.Lifetime = st.baseLifetime * 0.68 * lifeScale
						if st.isRainbow then
							local hueShift = (nowSec * 0.45) % 1
							st.coreTrail.Color = ColorSequence.new({
								ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)),
								ColorSequenceKeypoint.new(0.45, Color3.fromHSV((hueShift + 0.15) % 1, 0.45, 1)),
								ColorSequenceKeypoint.new(1, Color3.fromHSV((hueShift + 0.55) % 1, 0.80, 1)),
							})
						end
					end
					if st.sideTrailL then
						st.sideTrailL.Lifetime = st.baseLifetime * 0.78 * lifeScale
						if rSeq then
							st.sideTrailL.Color = rSeq
						end
					end
					if st.sideTrailR then
						st.sideTrailR.Lifetime = st.baseLifetime * 0.78 * lifeScale
						if rSeq then
							st.sideTrailR.Color = rSeq
						end
					end
				end
				if isRunning and st.auraEmitter then
					st.auraEmitter.Rate = st.baseAuraRate * math.clamp(0.8 + horizSpeed / 45, 0.8, 2.2)
				end
			end
			if st.mainTrail then st.mainTrail.Enabled = trailMoving end
			if st.coreTrail then st.coreTrail.Enabled = trailMoving end
			if st.sideTrailL then st.sideTrailL.Enabled = trailMoving end
			if st.sideTrailR then st.sideTrailR.Enabled = trailMoving end
			if st.auraEmitter then st.auraEmitter.Enabled = isRunning end
			if st.runBurstEmitter then st.runBurstEmitter.Enabled = isRunning end
		end
	end
end)

-- Apply shoulder/arm procedural poses and held-pet Transform animation on Stepped (after Animator & before physics solver)
RunService.Stepped:Connect(function()
	local nowStep = os.clock()
	local camStep = Workspace.CurrentCamera
	local camPosStep = if camStep then camStep.CFrame.Position else nil
	if activeHeldModel and activeHeldModel.Parent and activeHeldOverhead then
		stepHeldPetModel(activeHeldModel, activeHeldMotor, nowStep, 0)
	end
	for rp, st in pairs(remoteHeldPetStates) do
		if st.model.Parent and st.char.Parent then
			local rRoot = st.char:FindFirstChild("HumanoidRootPart")
			if not camPosStep or (rRoot and rRoot:IsA("BasePart") and (rRoot.Position - camPosStep).Magnitude <= 140) then
				stepHeldPetModel(st.model, st.motor, nowStep, (rp.UserId % 7) * 0.9)
			end
		end
	end

	local char = localPlayer.Character
	if not char then return end
	local isTread = localPlayer:GetAttribute("OnTreadmill") == true
	if isTread then
		return
	end

	local isPulling = localPlayer:GetAttribute("ClientPullingCrate") == true
	local carryingOverhead = (#towedCrateVisuals > 0) or (activeHeldModel ~= nil and activeHeldOverhead)
	local isMotorcycleRide = isRidingVehicle
		and activeVehicleModel ~= nil
		and activeVehicleModel:GetAttribute("IsMotorcycle") == true

	-- Also apply 2-hand raised-arms pose on nearby remote players holding a full-size Pet overhead
	local cam = Workspace.CurrentCamera
	local camPos = if cam then cam.CFrame.Position else nil
	for rp, st in pairs(remoteHeldPetStates) do
		if not rp.Parent or not st.model.Parent or rp.Character ~= st.char then
			clearRemoteHeldPet(rp)
		else
			local rRoot = st.char:FindFirstChild("HumanoidRootPart")
			if not camPos or (rRoot and rRoot:IsA("BasePart") and (rRoot.Position - camPos).Magnitude <= 165) then
				if st.isR6 then
					if st.rSh and st.rSh.Parent then st.rSh.Transform = CFrame.Angles(0, 0, math.rad(165)) end
					if st.lSh and st.lSh.Parent then st.lSh.Transform = CFrame.Angles(0, 0, math.rad(-165)) end
				else
					if st.rSh and st.rSh.Parent then st.rSh.Transform = POSE_CARRY_RSH end
					if st.lSh and st.lSh.Parent then st.lSh.Transform = POSE_CARRY_LSH end
					if st.rElb and st.rElb.Parent then st.rElb.Transform = POSE_CARRY_ELB end
					if st.lElb and st.lElb.Parent then st.lElb.Transform = POSE_CARRY_ELB end
				end
			end
		end
	end

	if not isPulling and not carryingOverhead and not activeHeldModel and not isMotorcycleRide then
		return
	end

	if cachedJointChar ~= char then
		refreshJointCache(char)
	end
	local hum = char:FindFirstChildOfClass("Humanoid")
	local isR6 = (hum ~= nil and hum.RigType == Enum.HumanoidRigType.R6)
	local rootJoint = cachedRootJoint
	local rSh = cachedRSh
	local lSh = cachedLSh
	local rElb = cachedRElb
	local lElb = cachedLElb
	local waist = cachedWaist
	local neck = cachedNeck
	local rHip = cachedRHip
	local lHip = cachedLHip
	local rKnee = cachedRKnee
	local lKnee = cachedLKnee

	-- Non-destructive motorcycle rider pose (.Transform only -> 100% auto-restored on dismount!)
	-- Seats hips cleanly on saddle, aligns hands with handlebars, tucks feet onto footrests, and leans with the bike!
	if isMotorcycleRide then
		local h = PrimordialVehicleController.GetHandle(localPlayer)
		local bikeLean = if h then (h.bikeLeanAngle or 0) else 0
		local bikePitch = if h then (h.smoothPitch or 0) else 0
		local bikeSteer = if h then (h.steerAngle or 0) else 0
		local speedNorm = if h then math.clamp(h.smoothSpeed / 44, 0, 1.2) else 0
		-- Subtle forward aero tuck during acceleration, slight lean back when braking
		local bodyTuck = -math.rad(14) - speedNorm * math.rad(7) - math.clamp(bikePitch * 1.4, -math.rad(10), math.rad(8))

		if isR6 then
			if rootJoint then
				rootJoint.Transform = CFrame.Angles(bodyTuck * 0.45, 0, bikeLean * 0.85)
			end
			-- Straddle legs cleanly onto side footrests
			if rHip then rHip.Transform = CFrame.Angles(math.rad(-14), math.rad(18), math.rad(-26)) end
			if lHip then lHip.Transform = CFrame.Angles(math.rad(-14), math.rad(-18), math.rad(26)) end
		else
			if rootJoint then
				rootJoint.Transform = CFrame.Angles(bodyTuck * 0.35, 0, bikeLean * 0.85)
			end
			if waist and not isPulling then
				waist.Transform = CFrame.Angles(bodyTuck * 0.65, -bikeSteer * 0.22, bikeLean * 0.14)
			end
			-- Straddle hips & bend knees onto side footrest pegs without clipping fairing
			if rHip then rHip.Transform = CFrame.Angles(math.rad(24), math.rad(-12), math.rad(16)) end
			if lHip then lHip.Transform = CFrame.Angles(math.rad(24), math.rad(12), math.rad(-16)) end
			if rKnee then rKnee.Transform = CFrame.Angles(math.rad(-68), 0, 0) end
			if lKnee then lKnee.Transform = CFrame.Angles(math.rad(-68), 0, 0) end
		end

		-- Hands grip handlebars cleanly whenever player is not pulling a Lasso or carrying crates overhead!
		if not isPulling and not carryingOverhead then
			if isR6 then
				if rSh then rSh.Transform = CFrame.Angles(0, math.rad(16) - bikeSteer * 0.25, math.rad(68)) end
				if lSh then lSh.Transform = CFrame.Angles(0, math.rad(-16) - bikeSteer * 0.25, math.rad(-68)) end
			else
				if rSh then rSh.Transform = CFrame.Angles(math.rad(66) - bikeSteer * 0.18, math.rad(-12), math.rad(16)) end
				if lSh then lSh.Transform = CFrame.Angles(math.rad(66) + bikeSteer * 0.18, math.rad(12), math.rad(-16)) end
				if rElb then rElb.Transform = CFrame.Angles(math.rad(28), 0, 0) end
				if lElb then lElb.Transform = CFrame.Angles(math.rad(28), 0, 0) end
			end
		end
	end

	if isPulling then
		local now = os.clock()
		local age = now - (tonumber(localPlayer:GetAttribute("ClientLassoCastAt")) or now)
		local rawTapAt = tonumber(localPlayer:GetAttribute("LastLassoTapAt")) or 0
		if rawTapAt > lastSeenLassoTapAt + 0.001 then
			lastSeenLassoTapAt = rawTapAt
			lassoTapCount += 1
		end
		local tapAge = now - rawTapAt
		local reelAt = tonumber(localPlayer:GetAttribute("ClientLassoReelAt"))
		local function ease(t: number): number
			t = math.clamp(t, 0, 1)
			return t * t * (3 - 2 * t)
		end

		local rAngle, lAngle, rYaw, lYaw, rRoll, lRoll
		local elbow, leftElbow, torsoYaw, torsoRoll, lean, headPitch
		local stanceDepth = 0
		if reelAt then
			-- Phase 4: Satisfying two-handed final haul as crate breaks free
			local retract = ease((now - reelAt) / 0.32)
			rAngle, lAngle = 92 - 62 * retract, 84 - 56 * retract
			rYaw, lYaw = -10 * retract, 10 * retract
			rRoll, lRoll = -16, 16
			elbow, leftElbow = 34 + 62 * retract, 30 + 58 * retract
			torsoYaw, torsoRoll = -12 * retract, 0
			lean = -0.18 - 0.22 * math.sin(retract * math.pi)
			headPitch = 0.14 * math.sin(retract * math.pi)
			stanceDepth = 0.25 * (1 - retract)
		elseif age < 0.24 then
			-- Phase 1: Overhead lasso wind-up with slight circular whip
			local wind = ease(age / 0.24)
			local twirl = math.sin(wind * math.pi * 2) * 14
			rAngle, lAngle = 72 + 88 * wind, 34 + 24 * wind
			rYaw, lYaw = -22 * wind + twirl, 14 * wind
			rRoll, lRoll = -18 - 10 * wind, 22
			elbow, leftElbow = 20 + 58 * wind, 22 + 16 * wind
			torsoYaw, torsoRoll = -28 * wind, -0.08 * wind
			lean = -0.22 * wind
			headPitch = 0.08 * wind
			stanceDepth = 0.16 * wind
		elseif age < 0.42 then
			-- Phase 2: Snappy forward whip cast & left-hand rope catch
			local snap = ease((age - 0.24) / 0.10)
			local settle = ease((age - 0.34) / 0.08)
			rAngle, lAngle = 160 - 92 * snap + 16 * settle, 58 + 34 * snap - 6 * settle
			rYaw, lYaw = -22 + 34 * snap - 10 * settle, 14 - 20 * snap
			rRoll, lRoll = -28 + 14 * snap, 22 - 4 * snap
			elbow, leftElbow = 78 - 66 * snap + 18 * settle, 38 - 18 * snap + 14 * settle
			torsoYaw, torsoRoll = -28 + 46 * snap - 18 * settle, -0.08 + 0.14 * snap - 0.06 * settle
			lean = -0.22 + 0.44 * snap - 0.28 * settle
			headPitch = -0.06 * snap
			stanceDepth = 0.16 + 0.12 * snap
		else
			-- Phase 3: Active tug-of-war with continuous hand-over-hand rope hauling + alternating tap yanks!
			local brace = ease((age - 0.42) / 0.22)
			local tapSide = if (lassoTapCount % 2 == 1) then 1 else -1
			local impulse = if rawTapAt > 0 and tapAge >= 0 and tapAge < 0.36
				then ease(tapAge / 0.065) * (1 - ease((tapAge - 0.065) / 0.295))
				else 0

			-- Continuous alternating hand-over-hand hauling rhythm + micro rope tension tremor
			local haulCycle = math.sin((age - 0.42) * 5.6) * brace
			local tremor = math.sin(now * 30) * (1.8 + 2.4 * impulse) * brace

			-- Combine continuous hand-over-hand swing with sharp alternating tap yank
			local rPull = math.clamp(-haulCycle * 0.55 + (if tapSide == 1 then impulse else -impulse * 0.42), -1, 1.25)
			local lPull = math.clamp(haulCycle * 0.55 + (if tapSide == -1 then impulse else -impulse * 0.42), -1, 1.25)

			-- Pulling hand yanks back toward ribs (lower shoulder angle, deep elbow bend); off-hand reaches forward
			rAngle = 86 - 38 * rPull + tremor
			lAngle = 86 - 38 * lPull - tremor
			rYaw = -12 - 18 * rPull
			lYaw = 12 + 18 * lPull
			rRoll = -16 - 10 * math.max(0, rPull)
			lRoll = 16 + 10 * math.max(0, lPull)

			elbow = 26 + 14 * brace + 62 * math.max(0, rPull) - 10 * math.max(0, -rPull)
			leftElbow = 26 + 14 * brace + 62 * math.max(0, lPull) - 10 * math.max(0, -lPull)

			torsoYaw = (-14 * haulCycle + tapSide * 22 * impulse) * brace
			torsoRoll = (0.07 * haulCycle - tapSide * 0.11 * impulse) * brace
			lean = (-0.22 - 0.06 * math.abs(haulCycle) - 0.26 * impulse) * brace
			headPitch = (0.12 + 0.14 * impulse) * brace
			stanceDepth = (0.28 + 0.16 * impulse) * brace
		end

		if isR6 then
			if rSh then rSh.Transform = CFrame.Angles(0, math.rad(rYaw + torsoYaw * 0.45), math.rad(rAngle)) end
			if lSh then lSh.Transform = CFrame.Angles(0, math.rad(lYaw + torsoYaw * 0.45), -math.rad(lAngle)) end
			if rootJoint and not isMotorcycleRide then
				rootJoint.Transform = CFrame.new(0, 0, -stanceDepth * 0.9) * CFrame.Angles(lean * 0.65, torsoRoll, math.rad(torsoYaw * 0.55))
			end
			if not isMotorcycleRide then
				if rHip then rHip.Transform = CFrame.Angles(0, math.rad(-10), math.rad(-22 - stanceDepth * 28)) end
				if lHip then lHip.Transform = CFrame.Angles(0, math.rad(10), math.rad(-14 - stanceDepth * 18)) end
			end
		else
			if rSh then rSh.Transform = CFrame.Angles(math.rad(rAngle), math.rad(rYaw), math.rad(rRoll)) end
			if lSh then lSh.Transform = CFrame.Angles(math.rad(lAngle), math.rad(lYaw), math.rad(lRoll)) end
			if rElb then rElb.Transform = CFrame.Angles(math.rad(elbow), 0, 0) end
			if lElb then lElb.Transform = CFrame.Angles(math.rad(leftElbow), 0, 0) end
			if waist then waist.Transform = CFrame.Angles(lean, math.rad(torsoYaw), torsoRoll) end
			if neck then neck.Transform = CFrame.Angles(headPitch, math.rad(-torsoYaw * 0.45), 0) end
			-- Grounded staggered tug-of-war leg brace when pulling on foot
			if not isMotorcycleRide and stanceDepth > 0.01 then
				if rootJoint then
					rootJoint.Transform = CFrame.new(0, -stanceDepth, 0) * CFrame.Angles(lean * 0.35, 0, 0)
				end
				if lHip then lHip.Transform = CFrame.Angles(math.rad(24 + stanceDepth * 26), math.rad(8), math.rad(-6)) end
				if lKnee then lKnee.Transform = CFrame.Angles(math.rad(-32 - stanceDepth * 34), 0, 0) end
				if rHip then rHip.Transform = CFrame.Angles(math.rad(-16 - stanceDepth * 16), math.rad(-10), math.rad(8)) end
				if rKnee then rKnee.Transform = CFrame.Angles(math.rad(-24 - stanceDepth * 28), 0, 0) end
			end
		end
	elseif carryingOverhead then
		if isR6 then
			if rSh then rSh.Transform = CFrame.Angles(0, 0, math.rad(165)) end
			if lSh then lSh.Transform = CFrame.Angles(0, 0, math.rad(-165)) end
		else
			if rSh then rSh.Transform = POSE_CARRY_RSH end
			if lSh then lSh.Transform = POSE_CARRY_LSH end
			if rElb then rElb.Transform = POSE_CARRY_ELB end
			if lElb then lElb.Transform = POSE_CARRY_ELB end
		end
	elseif activeHeldModel then
		if isR6 then
			if rSh then rSh.Transform = CFrame.Angles(0, 0, math.rad(76)) end
		else
			if rSh then rSh.Transform = POSE_HOLD_RSH end
			if rElb then rElb.Transform = POSE_HOLD_RELB end
		end
	end
end)
