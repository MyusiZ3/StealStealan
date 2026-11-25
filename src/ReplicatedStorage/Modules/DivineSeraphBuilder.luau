--!strict
-- DivineSeraphBuilder.luau
-- Builds the Blender-sculpted Divine Tier Vehicle ("Divine Seraph") with live-session server prebuilding,
-- safe client replication wait/fallback, calibrated 1.32x roadster geometry, celestial gold/ice VFX, and SFXGroup audio.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")

local SoundConfig = require(ReplicatedStorage.Config.SoundConfig)
local Decoder = require(script.Parent.DragonBlender.BlenderDragonBuilder)
local geometry = script.Parent:WaitForChild("DivineSeraphGeometry") :: ModuleScript

local Builder = {}

export type BuildOptions = {
	forViewport: boolean?,
	lowVFX: boolean?,
}

local TEMPLATE_NAME = "DivineSeraphTemplate"
local READY_ATTR = "DivineSeraphReady"

local TEX_CORE_GLOW = "rbxassetid://1360388830"
local TEX_SPARK_STAR = "rbxassetid://14032952906"
local TEX_LIGHTNING_BEAM = "rbxassetid://136218893343214"
local TEX_ENERGY_TRAIL = "rbxassetid://80274190343663"
local TEX_NOS_FLAME_FLIP = "rbxassetid://12782553831"

local C_GOLD = Color3.fromRGB(255, 206, 98)
local C_ICE = Color3.fromRGB(154, 240, 255)
local C_WHITE = Color3.fromRGB(255, 250, 236)
local C_AMBER = Color3.fromRGB(255, 168, 52)

local localCachedTemplate: Model? = nil
local localBuildFailed = false
local isBuildingLocal = false

local function buildRawSeraph(): Model
	local model = Decoder.BuildSeraphTemplate(geometry)
	model.Name = TEMPLATE_NAME
	model:SetAttribute("VehicleStyle", "DivineSeraph")
	model:SetAttribute("VehicleRarity", "Divine")
	model:SetAttribute("IsBlenderMesh", true)
	model:SetAttribute("SeatHeightOffset", 1.98)
	model:SetAttribute("SeatOffsetZ", -0.52)
	model:SetAttribute("SeatHipBonusR15", 0.20)
	model:SetAttribute("SeatHipR6", 0.88)
	return model
end

-- Server-side live-session startup prebuild: builds fresh session-scoped DataModelContent once and replicates via ReplicatedStorage.Prefabs.
function Builder.PrebuildServerTemplate(): Model?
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

	-- Clean up any legacy root-level template
	local legacy = ReplicatedStorage:FindFirstChild(TEMPLATE_NAME)
	if legacy then
		legacy:Destroy()
	end

	local ok, result = pcall(buildRawSeraph)
	if ok and typeof(result) == "Instance" and result:IsA("Model") then
		result:SetAttribute("BuiltInLiveSession", true)
		result.Parent = prefabs
		localCachedTemplate = result
		ReplicatedStorage:SetAttribute(READY_ATTR, true)
		return result
	else
		warn("[DivineSeraphBuilder] PrebuildServerTemplate failed:", result)
		ReplicatedStorage:SetAttribute(READY_ATTR, false)
		return nil
	end
end

local function findLiveReplicatedTemplate(): Model?
	local prefabs = ReplicatedStorage:FindFirstChild("Prefabs")
	local replicated = if prefabs then prefabs:FindFirstChild(TEMPLATE_NAME) else nil
	if replicated and replicated:IsA("Model") and replicated:GetAttribute("BuiltInLiveSession") == true then
		return replicated
	end
	return nil
end

local function getOrBuildTemplate(): Model
	-- 1. Fast path: server-replicated master template in ReplicatedStorage.Prefabs
	local liveTpl = findLiveReplicatedTemplate()
	if liveTpl then
		return liveTpl
	end

	-- 2. On live client, wait cleanly while server finishes startup prebuild
	if RunService:IsRunning() and RunService:IsClient() then
		if ReplicatedStorage:GetAttribute(READY_ATTR) == nil then
			local deadline = os.clock() + 6.0
			while os.clock() < deadline do
				local r = findLiveReplicatedTemplate()
				if r then
					return r
				end
				if ReplicatedStorage:GetAttribute(READY_ATTR) ~= nil then
					break
				end
				task.wait(0.05)
			end
			local r2 = findLiveReplicatedTemplate()
			if r2 then
				return r2
			end
		end
	end

	-- 3. Local cached fallback (Edit mode audits, or client local build if server prebuild was unavailable)
	if localCachedTemplate then
		return localCachedTemplate
	end
	while isBuildingLocal do
		task.wait(0.03)
		if localCachedTemplate then
			return localCachedTemplate
		end
		if localBuildFailed then
			error("[DivineSeraphBuilder] Local template build failed")
		end
	end

	isBuildingLocal = true
	local ok, result = pcall(buildRawSeraph)
	isBuildingLocal = false
	if ok and typeof(result) == "Instance" and result:IsA("Model") then
		localCachedTemplate = result
		return result
	else
		localBuildFailed = true
		error("[DivineSeraphBuilder] Build failed: " .. tostring(result))
	end
end

local function makeAtt(parent: BasePart, name: string, pos: Vector3): Attachment
	local a = Instance.new("Attachment")
	a.Name = name
	a.Position = pos
	a.Parent = parent
	return a
end

local function makeMotes(parent: Instance, name: string, color: Color3, sc: number, rate: number): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Name = name
	e.Texture = TEX_SPARK_STAR
	e.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, C_WHITE),
		ColorSequenceKeypoint.new(0.45, color),
		ColorSequenceKeypoint.new(1, C_GOLD),
	})
	e.Rate = rate
	e.Speed = NumberRange.new(0.8 * sc, 2.2 * sc)
	e.Lifetime = NumberRange.new(0.55, 1.05)
	e.Rotation = NumberRange.new(-45, 45)
	e.RotSpeed = NumberRange.new(-40, 40)
	e.SpreadAngle = Vector2.new(28, 28)
	e.LightEmission = 0.92
	e.LightInfluence = 0
	e.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.14 * sc),
		NumberSequenceKeypoint.new(0.45, 0.24 * sc),
		NumberSequenceKeypoint.new(1, 0),
	})
	e.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.18, 0.12),
		NumberSequenceKeypoint.new(0.82, 0.55),
		NumberSequenceKeypoint.new(1, 1),
	})
	e.Parent = parent
	return e
end

local function attachRuntimeVFXAndSounds(model: Model, def: any, sc: number, lowVFX: boolean)
	local base = model.PrimaryPart
	if not base then
		return
	end

	-- RootPart center is at world Y = 1.32*sc; all attachment offsets below are local to RootPart.
	local groundAtt = makeAtt(base, "IdleAuraAttachment", Vector3.new(0, -1.22 * sc, 0))
	local idleMotes = makeMotes(groundAtt, "IdleCosmicMotes", C_GOLD, sc, if lowVFX then 4 else 11)
	idleMotes.EmissionDirection = Enum.NormalId.Top
	idleMotes.Shape = Enum.ParticleEmitterShape.Cylinder
	idleMotes.ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward
	idleMotes.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
	idleMotes.Drag = 1.2

	-- Hood celestial crystal streaming energy
	local hoodAtt = makeAtt(base, "ChassisFlowAttachment", Vector3.new(0, 0.58 * sc, -4.15 * sc))
	local chassisFlow = makeMotes(hoodAtt, "ChassisFlowEnergy", C_ICE, sc, 10)
	chassisFlow.EmissionDirection = Enum.NormalId.Back
	chassisFlow.Speed = NumberRange.new(7 * sc, 12 * sc)
	chassisFlow.SpreadAngle = Vector2.new(16, 10)
	chassisFlow.Enabled = false

	-- Rear wheel wake sparks
	local wakeAtt = makeAtt(base, "RearWakeAttachment", Vector3.new(0, -0.82 * sc, 4.35 * sc))
	local driveSparks = makeMotes(wakeAtt, "DriveGroundParticles", C_GOLD, sc, 0)
	driveSparks.EmissionDirection = Enum.NormalId.Back
	driveSparks.Speed = NumberRange.new(4 * sc, 9 * sc)
	driveSparks.Enabled = false

	-- Dedicated Celestial Boost Exhaust Rig tucked inside the rear Ice Blue thruster slot (X=[-0.84..0.84], worldY=1.28, Z=+5.10)
	local boostRig = Instance.new("Part")
	boostRig.Name = "BoostExhaustVFX"
	boostRig.Size = Vector3.new(1.65 * sc, 0.44 * sc, 0.34 * sc)
	boostRig.CFrame = base.CFrame * CFrame.new(0, -0.04 * sc, 5.05 * sc)
	boostRig.Transparency = 1
	boostRig.Anchored = true
	boostRig.CanCollide = false
	boostRig.CanQuery = false
	boostRig.CanTouch = false
	boostRig.Massless = true
	boostRig.CastShadow = false
	boostRig:SetAttribute("BaseTransparency", 1)
	boostRig.Parent = model:FindFirstChild("Chassis") or model

	local speedStreaks = Instance.new("ParticleEmitter")
	speedStreaks.Name = "HighSpeedStreaks"
	speedStreaks.Texture = TEX_SPARK_STAR
	speedStreaks.EmissionDirection = Enum.NormalId.Back
	speedStreaks.Rate = 0
	speedStreaks.Lifetime = NumberRange.new(0.25, 0.48)
	speedStreaks.Speed = NumberRange.new(14 * sc, 24 * sc)
	speedStreaks.SpreadAngle = Vector2.new(22, 16)
	speedStreaks.LightEmission = 1
	speedStreaks.LightInfluence = 0
	speedStreaks.Color = ColorSequence.new(C_WHITE, C_ICE)
	speedStreaks.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.22 * sc),
		NumberSequenceKeypoint.new(1, 0),
	})
	speedStreaks.Transparency = NumberSequence.new(0.15, 1)
	speedStreaks.Enabled = false
	speedStreaks.Parent = boostRig

	local boostBurst = Instance.new("ParticleEmitter")
	boostBurst.Name = "BoostEnergyBurst"
	boostBurst.Texture = TEX_CORE_GLOW
	boostBurst.EmissionDirection = Enum.NormalId.Back
	boostBurst.Rate = 0
	boostBurst.Lifetime = NumberRange.new(0.30, 0.58)
	boostBurst.Speed = NumberRange.new(16 * sc, 32 * sc)
	boostBurst.SpreadAngle = Vector2.new(40, 30)
	boostBurst.Drag = 2.6
	boostBurst.LightEmission = 1
	boostBurst.LightInfluence = 0
	boostBurst.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, C_WHITE),
		ColorSequenceKeypoint.new(0.4, C_GOLD),
		ColorSequenceKeypoint.new(1, C_ICE),
	})
	boostBurst.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.92 * sc),
		NumberSequenceKeypoint.new(0.5, 0.54 * sc),
		NumberSequenceKeypoint.new(1, 0),
	})
	boostBurst.Transparency = NumberSequence.new(0.05, 1)
	boostBurst.Parent = boostRig

	-- Golden-celestial impulse afterburner jet (strictly active during Divine Boost!)
	local flame = Instance.new("ParticleEmitter")
	flame.Name = "NOSBoostFlame"
	flame.Texture = TEX_NOS_FLAME_FLIP
	flame.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4
	flame.FlipbookMode = Enum.ParticleFlipbookMode.OneShot
	flame.FlipbookFramerate = NumberRange.new(1, 1)
	flame.EmissionDirection = Enum.NormalId.Back
	flame.Orientation = Enum.ParticleOrientation.VelocityParallel
	flame.Rotation = NumberRange.new(-90, -90)
	flame.LockedToPart = true
	flame.Rate = if lowVFX then 20 else 48
	flame:SetAttribute("BoostRate", 48)
	flame.Lifetime = NumberRange.new(0.42, 0.56)
	flame.Speed = NumberRange.new(10 * sc, 14 * sc)
	flame.SpreadAngle = Vector2.new(7, 5)
	flame.LightEmission = 0.96
	flame.LightInfluence = 0
	flame.Brightness = 1.35
	flame.ZOffset = 1.0
	flame.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, C_WHITE),
		ColorSequenceKeypoint.new(0.35, C_GOLD),
		ColorSequenceKeypoint.new(0.8, C_AMBER),
		ColorSequenceKeypoint.new(1, C_ICE),
	})
	flame.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.82 * sc),
		NumberSequenceKeypoint.new(0.35, 1.95 * sc),
		NumberSequenceKeypoint.new(1, 2.75 * sc),
	})
	flame.Squash = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.32),
		NumberSequenceKeypoint.new(1, 2.2),
	})
	flame.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.75, 0.05),
		NumberSequenceKeypoint.new(1, 1),
	})
	flame.Enabled = false
	flame.Parent = boostRig

	local boostLight = Instance.new("PointLight")
	boostLight.Name = "BoostExhaustLight"
	boostLight.Color = C_GOLD
	boostLight.Range = 14 * sc
	boostLight.Brightness = 0
	boostLight.Shadows = false
	boostLight.Parent = boostRig

	-- Crisp Front Crystal Headlight Glow (scales subtly on acceleration/boost)
	for _, side in { -1, 1 } do
		local tag = if side < 0 then "L" else "R"
		local headAtt = makeAtt(base, "Headlight" .. tag, Vector3.new(side * 1.12 * sc, 0.48 * sc, -5.05 * sc))
		local headLight = Instance.new("PointLight")
		headLight.Name = "DragonEyeLight"
		headLight.Color = C_ICE
		headLight.Range = 11 * sc
		headLight.Brightness = if lowVFX then 0 else 1.8
		headLight.Shadows = false
		headLight.Parent = headAtt
	end

	-- Halo Orbit Sparkles & Celestial Crown Light (guarded against missing submodels)
	local mAnim = model:FindFirstChild("Animations")
	local mHalo = if mAnim then mAnim:FindFirstChild("Halo") else model:FindFirstChild("Halo", true)
	local haloPivot = if mHalo and mHalo:IsA("Model") then mHalo.PrimaryPart else nil
	local mVortex = if mAnim then mAnim:FindFirstChild("Vortex") else model:FindFirstChild("Vortex", true)
	local vortexPivot = if mVortex and mVortex:IsA("Model") then mVortex.PrimaryPart else nil

	if haloPivot then
		local orbitAtt = makeAtt(haloPivot, "Orbit", Vector3.new(1.32 * sc, 0, 0))
		local ho = makeMotes(orbitAtt, "HaloOrbitParticles", C_GOLD, sc, if lowVFX then 3 else 10)
		ho.LockedToPart = true
		ho.SpreadAngle = Vector2.new(180, 180)
		ho.Drag = 2.4
	end

	local lightHost = vortexPivot or haloPivot
	if lightHost then
		local haloLight = Instance.new("PointLight")
		haloLight.Name = "HaloCosmicLight"
		haloLight.Color = Color3.fromRGB(255, 224, 138)
		haloLight.Range = 14 * sc
		haloLight.Brightness = if lowVFX then 0 else 2.0
		haloLight.Shadows = false
		haloLight.Parent = lightHost
	end

	-- Rear Wheel Trails, Wing-Tip High-Speed Trails & Halo-to-Wing Golden Arc Filaments
	local mBody = model:FindFirstChild("Body")
	local mWings = if mBody then mBody:FindFirstChild("RearWings") else nil
	for _, side in { -1, 1 } do
		local tag = if side < 0 then "L" else "R"
		local wPos = Vector3.new(side * 2.11 * sc, -0.78 * sc, 3.45 * sc)
		local wt0 = makeAtt(base, "WheelTrailA" .. tag, wPos)
		local wt1 = makeAtt(base, "WheelTrailB" .. tag, wPos + Vector3.new(side * 0.24 * sc, 0, 0))
		local wTrail = Instance.new("Trail")
		wTrail.Name = "WheelTrail" .. tag
		wTrail.Attachment0 = wt0
		wTrail.Attachment1 = wt1
		wTrail.Texture = TEX_ENERGY_TRAIL
		wTrail.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, C_WHITE),
			ColorSequenceKeypoint.new(0.45, C_GOLD),
			ColorSequenceKeypoint.new(1, C_ICE),
		})
		wTrail.Lifetime = 0.48
		wTrail.LightEmission = 0.92
		wTrail.Transparency = NumberSequence.new(0.18, 1)
		wTrail.Enabled = false
		wTrail.Parent = base

		local wingName = if side < 0 then "LeftWing" else "RightWing"
		local wingMod = if mWings then mWings:FindFirstChild(wingName) else model:FindFirstChild(wingName, true)
		local wingPivot = if wingMod and wingMod:IsA("Model") then wingMod.PrimaryPart else nil
		if wingPivot then
			-- Wing tip trail (active at high speed & boost)
			local tip0 = makeAtt(wingPivot, "WingTipA" .. tag, Vector3.new(side * 1.95 * sc, 2.85 * sc, 2.45 * sc))
			local tip1 = makeAtt(wingPivot, "WingTipB" .. tag, Vector3.new(side * 1.95 * sc, 2.45 * sc, 2.45 * sc))
			local wingTrail = Instance.new("Trail")
			wingTrail.Name = "WingTrail" .. tag
			wingTrail.Attachment0 = tip0
			wingTrail.Attachment1 = tip1
			wingTrail.Texture = TEX_ENERGY_TRAIL
			wingTrail.Color = ColorSequence.new(C_WHITE, C_GOLD)
			wingTrail.Lifetime = 0.65
			wingTrail.LightEmission = 0.95
			wingTrail.Transparency = NumberSequence.new(0.15, 1)
			wingTrail.Enabled = false
			wingTrail.Parent = wingPivot

			if haloPivot then
				local beam = Instance.new("Beam")
				beam.Name = "RearArc" .. tag
				beam.Attachment0 = makeAtt(haloPivot, "HaloArc" .. tag, Vector3.new(side * 1.05 * sc, 0, 0))
				beam.Attachment1 = makeAtt(wingPivot, "QuillArc" .. tag, Vector3.new(side * 1.12 * sc, 2.35 * sc, 1.85 * sc))
				beam.Texture = TEX_LIGHTNING_BEAM
				beam.Width0 = 0.10 * sc
				beam.Width1 = 0.04 * sc
				beam.Color = ColorSequence.new(C_WHITE, C_GOLD)
				beam.LightEmission = 1
				beam.FaceCamera = true
				beam.Enabled = false
				beam.Parent = wingPivot
			end
		end
	end

	-- Audio suite routed cleanly through SoundService.SFXGroup so player Settings Volume & Mute work
	local sfxGroup = SoundService:FindFirstChild(SoundConfig.GROUPS.SFX)
	if not (sfxGroup and sfxGroup:IsA("SoundGroup")) then
		local sg = Instance.new("SoundGroup")
		sg.Name = SoundConfig.GROUPS.SFX
		sg.Volume = 0.75
		sg.Parent = SoundService
		sfxGroup = sg
	end
	local sndCfg = SoundConfig.VEHICLE_PRIMORDIAL

	local function makeSound(sName: string, assetId: string, looped: boolean, vol: number, speed: number, rollOffMax: number): Sound
		local s = Instance.new("Sound")
		s.Name = sName
		s.SoundId = assetId
		s.Looped = looped
		s.Volume = vol
		s.PlaybackSpeed = speed
		s.RollOffMode = Enum.RollOffMode.InverseTapered
		s.RollOffMinDistance = 14
		s.RollOffMaxDistance = rollOffMax * sc
		if sfxGroup and sfxGroup:IsA("SoundGroup") then
			s.SoundGroup = sfxGroup
		end
		s.Parent = base
		return s
	end

	local idleSnd = makeSound("EngineIdle", sndCfg.EngineIdle, true, 0.0, 0.94, 75)
	local idleEq = Instance.new("EqualizerSoundEffect")
	idleEq.LowGain = 0
	idleEq.MidGain = 1
	idleEq.HighGain = -4
	idleEq.Parent = idleSnd

	local driveSnd = makeSound("EngineDrive", sndCfg.EngineDrive, true, 0.0, 0.88, 95)
	local driveEq = Instance.new("EqualizerSoundEffect")
	driveEq.LowGain = 1
	driveEq.MidGain = 2
	driveEq.HighGain = -2
	driveEq.Parent = driveSnd

	local energyHum = makeSound("EnergyHum", sndCfg.EnergyHum, true, 0.0, 1.08, 80)
	local energyEq = Instance.new("EqualizerSoundEffect")
	energyEq.LowGain = -5
	energyEq.MidGain = 2
	energyEq.HighGain = -2
	energyEq.Parent = energyHum

	local boostBurnSnd = makeSound("BoostBurn", sndCfg.BoostBurn, true, 0.0, 1.24, 120)
	local boostBurnEq = Instance.new("EqualizerSoundEffect")
	boostBurnEq.LowGain = 2
	boostBurnEq.MidGain = 2
	boostBurnEq.HighGain = -3
	boostBurnEq.Parent = boostBurnSnd

	makeSound("Brake", sndCfg.Brake, false, 0.32, 1.42, 65)
	makeSound("Boost", sndCfg.Boost, false, 0.68, 1.24, 110)
	makeSound("Summon", sndCfg.Summon, false, 0.56, 1.18, 90)
	makeSound("Despawn", sndCfg.Despawn, false, 0.46, 0.96, 90)

	model:SetAttribute("BoostDuration", def.boostDuration or 1.35)
end

function Builder.Build(def: any, scaleFactor: number?, opts: BuildOptions?): Model
	local sc = scaleFactor or 1.0
	local forViewport = (opts ~= nil and opts.forViewport == true) or (sc < 0.6)
	local lowVFX = (opts ~= nil and opts.lowVFX == true)

	local model = getOrBuildTemplate():Clone()
	model.Name = def.id or "DivineSeraph"

	-- Strip ground sigil & rear boost trail ribbons in Shop/Backpack/Hotbar viewports so framing stays crisp
	if forViewport then
		local mAnim = model:FindFirstChild("Animations")
		if mAnim then
			local sigil = mAnim:FindFirstChild("GroundSigil")
			if sigil then
				sigil:Destroy()
			end
			local ribbons = mAnim:FindFirstChild("BoostRibbons")
			if ribbons then
				ribbons:Destroy()
			end
		end
	end

	if math.abs(sc - 1.0) > 0.001 then
		model:ScaleTo(sc)
	end

	local baseWheelR = tonumber(model:GetAttribute("BaseWheelRadius")) or 1.10
	local baseMinY = tonumber(model:GetAttribute("ExactMinWheelY")) or 0
	model:SetAttribute("VehicleStyle", "DivineSeraph")
	model:SetAttribute("VehicleRarity", "Divine")
	model:SetAttribute("VehicleScale", sc)
	model:SetAttribute("WheelRadius", baseWheelR * sc)
	model:SetAttribute("ExactMinWheelY", baseMinY * sc)
	model:SetAttribute("SeatHeightOffset", 1.98 * sc)
	model:SetAttribute("SeatOffsetZ", -0.52 * sc)
	model:SetAttribute("SeatHipBonusR15", 0.20)
	model:SetAttribute("SeatHipR6", 0.88)

	local cfgFolder = Instance.new("Folder")
	cfgFolder.Name = "VehicleConfig"
	cfgFolder:SetAttribute("Id", def.id or "DivineSeraph")
	cfgFolder:SetAttribute("Rarity", "Divine")
	cfgFolder:SetAttribute("WheelRadius", baseWheelR * sc)
	cfgFolder:SetAttribute("HighSpeedThreshold", 56)
	cfgFolder:SetAttribute("MaxSteerDeg", 28)
	cfgFolder.Parent = model

	if not forViewport then
		attachRuntimeVFXAndSounds(model, def, sc, lowVFX)
	end

	-- Re-ensure ground pivot sits strictly flush with bottom of tires after optional ScaleTo
	local rp = model.PrimaryPart
	if rp then
		rp.PivotOffset = CFrame.new(0, (baseMinY * sc) - rp.Position.Y, 0)
	end

	return model
end

return Builder
