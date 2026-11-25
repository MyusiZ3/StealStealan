--!strict
-- CosmicNebulaBuilder.luau
-- Builds the Blender-sculpted Cosmic Tier Vehicle ("Cosmic Nebula") with live-session server prebuilding,
-- independent rotating wheel nebula cores, counter-rotating circular Nebula Reactor, articulating rear
-- stabilizer fins, front cosmic crystal, full speed-based cyan-violet VFX, and SFXGroup audio.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")

local SoundConfig = require(ReplicatedStorage.Config.SoundConfig)
local Decoder = require(script.Parent.DragonBlender.BlenderDragonBuilder)
local geometry = script.Parent:WaitForChild("CosmicNebulaGeometry") :: ModuleScript

local Builder = {}

export type BuildOptions = {
	forViewport: boolean?,
	lowVFX: boolean?,
}

local TEMPLATE_NAME = "CosmicNebulaTemplate"
local READY_ATTR = "CosmicNebulaReady"

local TEX_CORE_GLOW = "rbxassetid://1360388830"
local TEX_SPARK_STAR = "rbxassetid://14032952906"
local TEX_LIGHTNING_BEAM = "rbxassetid://136218893343214"
local TEX_ENERGY_TRAIL = "rbxassetid://80274190343663"
local TEX_NOS_FLAME_FLIP = "rbxassetid://12782553831"

local C_CYAN = Color3.fromRGB(48, 242, 255)
local C_VIOLET = Color3.fromRGB(178, 66, 255)
local C_MAGENTA = Color3.fromRGB(224, 96, 255)
local C_WHITE = Color3.fromRGB(238, 252, 255)

local localCachedTemplate: Model? = nil
local localBuildFailed = false
local isBuildingLocal = false

local function buildRawCosmic(): Model
	local model = Decoder.BuildFromGeometry(geometry)
	model.Name = TEMPLATE_NAME
	model:SetAttribute("VehicleStyle", "CosmicNebula")
	model:SetAttribute("VehicleRarity", "Cosmic")
	model:SetAttribute("IsBlenderMesh", true)
	model:SetAttribute("SeatHeightOffset", 1.68)
	model:SetAttribute("SeatOffsetZ", -0.35)
	model:SetAttribute("SeatHipBonusR15", 0.08)
	model:SetAttribute("SeatHipR6", 0.72)
	return model
end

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

	local ok, result = pcall(buildRawCosmic)
	if ok and typeof(result) == "Instance" and result:IsA("Model") then
		result:SetAttribute("BuiltInLiveSession", true)
		result.Parent = prefabs
		localCachedTemplate = result
		ReplicatedStorage:SetAttribute(READY_ATTR, true)
		return result
	else
		warn("[CosmicNebulaBuilder] PrebuildServerTemplate failed:", result)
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
	local liveTpl = findLiveReplicatedTemplate()
	if liveTpl then
		return liveTpl
	end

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

	if localCachedTemplate then
		return localCachedTemplate
	end
	while isBuildingLocal do
		task.wait(0.03)
		if localCachedTemplate then
			return localCachedTemplate
		end
		if localBuildFailed then
			error("[CosmicNebulaBuilder] Local template build failed")
		end
	end

	isBuildingLocal = true
	local ok, result = pcall(buildRawCosmic)
	isBuildingLocal = false
	if ok and typeof(result) == "Instance" and result:IsA("Model") then
		localCachedTemplate = result
		return result
	else
		localBuildFailed = true
		error("[CosmicNebulaBuilder] Build failed: " .. tostring(result))
	end
end

local function makeAtt(parent: BasePart, name: string, pos: Vector3): Attachment
	local a = Instance.new("Attachment")
	a.Name = name
	a.Position = pos
	a.Parent = parent
	return a
end

local function makeStardust(parent: Instance, name: string, colA: Color3, colB: Color3, sc: number, rate: number): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Name = name
	e.Texture = TEX_SPARK_STAR
	e.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, C_WHITE),
		ColorSequenceKeypoint.new(0.42, colA),
		ColorSequenceKeypoint.new(1, colB),
	})
	e.Rate = rate
	e.Speed = NumberRange.new(0.7 * sc, 2.2 * sc)
	e.Lifetime = NumberRange.new(0.55, 1.1)
	e.Rotation = NumberRange.new(-45, 45)
	e.RotSpeed = NumberRange.new(-55, 55)
	e.SpreadAngle = Vector2.new(30, 30)
	e.LightEmission = 0.95
	e.LightInfluence = 0
	e.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.14 * sc),
		NumberSequenceKeypoint.new(0.45, 0.25 * sc),
		NumberSequenceKeypoint.new(1, 0),
	})
	e.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.16, 0.10),
		NumberSequenceKeypoint.new(0.80, 0.50),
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

	-- RootPart center sits at Y = 1.32*sc; all attachment coordinates below are local to RootPart.
	local groundAtt = makeAtt(base, "IdleAuraAttachment", Vector3.new(0, -1.24 * sc, 0))
	local idleMotes = makeStardust(groundAtt, "IdleCosmicMotes", C_CYAN, C_VIOLET, sc, if lowVFX then 4 else 11)
	idleMotes.EmissionDirection = Enum.NormalId.Top
	idleMotes.Shape = Enum.ParticleEmitterShape.Cylinder
	idleMotes.ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward
	idleMotes.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
	idleMotes.Drag = 1.1

	-- Front Hood Cosmic Crystal particles (world Y=2.25 -> dy=+0.93, Z=-4.62)
	local crystalAtt = makeAtt(base, "FrontCrystalAttachment", Vector3.new(0, 0.93 * sc, -4.62 * sc))
	local crystalMotes = makeStardust(crystalAtt, "DragonMouthEnergy", C_VIOLET, C_CYAN, sc, if lowVFX then 2 else 6)
	crystalMotes.EmissionDirection = Enum.NormalId.Top
	crystalMotes.Speed = NumberRange.new(0.6 * sc, 1.8 * sc)
	crystalMotes.SpreadAngle = Vector2.new(45, 45)

	-- Galaxy Chassis Flowing Energy along sidepods & hood
	local flowAtt = makeAtt(base, "ChassisFlowAttachment", Vector3.new(0, 0.56 * sc, -3.10 * sc))
	local chassisFlow = makeStardust(flowAtt, "ChassisFlowEnergy", C_CYAN, C_VIOLET, sc, 10)
	chassisFlow.EmissionDirection = Enum.NormalId.Back
	chassisFlow.Speed = NumberRange.new(7 * sc, 13 * sc)
	chassisFlow.SpreadAngle = Vector2.new(22, 12)
	chassisFlow.Enabled = false

	-- Rear wheel stardust wake
	local wakeAtt = makeAtt(base, "RearWakeAttachment", Vector3.new(0, -0.78 * sc, 4.50 * sc))
	local driveSparks = makeStardust(wakeAtt, "DriveGroundParticles", C_CYAN, C_VIOLET, sc, 0)
	driveSparks.EmissionDirection = Enum.NormalId.Back
	driveSparks.Speed = NumberRange.new(5 * sc, 11 * sc)
	driveSparks.Enabled = false

	-- Central Circular Nebula Rear Thruster Rig (tucked cleanly at rear exhaust Y=2.64 -> dy=+1.32, Z=+5.20)
	local boostRig = Instance.new("Part")
	boostRig.Name = "BoostExhaustVFX"
	boostRig.Size = Vector3.new(1.85 * sc, 1.10 * sc, 0.36 * sc)
	boostRig.CFrame = base.CFrame * CFrame.new(0, 1.32 * sc, 5.20 * sc)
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
	speedStreaks.Texture = TEX_CORE_GLOW
	speedStreaks.Orientation = Enum.ParticleOrientation.VelocityParallel
	speedStreaks.Squash = NumberSequence.new(1.2)
	speedStreaks.EmissionDirection = Enum.NormalId.Back
	speedStreaks.Rate = 0
	speedStreaks.Lifetime = NumberRange.new(0.24, 0.46)
	speedStreaks.Speed = NumberRange.new(16 * sc, 28 * sc)
	speedStreaks.SpreadAngle = Vector2.new(18, 12)
	speedStreaks.LightEmission = 1
	speedStreaks.LightInfluence = 0
	speedStreaks.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, C_WHITE),
		ColorSequenceKeypoint.new(0.45, C_CYAN),
		ColorSequenceKeypoint.new(1, C_VIOLET),
	})
	speedStreaks.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.34 * sc),
		NumberSequenceKeypoint.new(1, 0),
	})
	speedStreaks.Transparency = NumberSequence.new(0.10, 1)
	speedStreaks.Enabled = false
	speedStreaks.Parent = boostRig

	local boostBurst = Instance.new("ParticleEmitter")
	boostBurst.Name = "BoostEnergyBurst"
	boostBurst.Texture = TEX_CORE_GLOW
	boostBurst.EmissionDirection = Enum.NormalId.Back
	boostBurst.Rate = 0
	boostBurst.Lifetime = NumberRange.new(0.32, 0.60)
	boostBurst.Speed = NumberRange.new(16 * sc, 34 * sc)
	boostBurst.SpreadAngle = Vector2.new(44, 34)
	boostBurst.Drag = 2.6
	boostBurst.LightEmission = 1
	boostBurst.LightInfluence = 0
	boostBurst.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, C_WHITE),
		ColorSequenceKeypoint.new(0.38, C_CYAN),
		ColorSequenceKeypoint.new(1, C_VIOLET),
	})
	boostBurst.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1.0 * sc),
		NumberSequenceKeypoint.new(0.5, 0.62 * sc),
		NumberSequenceKeypoint.new(1, 0),
	})
	boostBurst.Transparency = NumberSequence.new(0.05, 1)
	boostBurst.Parent = boostRig

	-- Electric Cyan-Violet Warp Thruster Jet (active during Warp Boost!)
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
	flame.Rate = if lowVFX then 20 else 46
	flame:SetAttribute("BoostRate", 46)
	flame.Lifetime = NumberRange.new(0.42, 0.56)
	flame.Speed = NumberRange.new(11 * sc, 15 * sc)
	flame.SpreadAngle = Vector2.new(8, 6)
	flame.LightEmission = 1.0
	flame.LightInfluence = 0
	flame.Brightness = 1.4
	flame.ZOffset = 1.0
	flame.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, C_WHITE),
		ColorSequenceKeypoint.new(0.32, C_CYAN),
		ColorSequenceKeypoint.new(0.75, C_VIOLET),
		ColorSequenceKeypoint.new(1, C_MAGENTA),
	})
	flame.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.88 * sc),
		NumberSequenceKeypoint.new(0.35, 2.05 * sc),
		NumberSequenceKeypoint.new(1, 2.85 * sc),
	})
	flame.Squash = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.34),
		NumberSequenceKeypoint.new(1, 2.25),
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
	boostLight.Color = Color3.fromRGB(92, 220, 255)
	boostLight.Range = 15 * sc
	boostLight.Brightness = if lowVFX then 0 else 0.9
	boostLight.Shadows = false
	boostLight.Parent = boostRig

	-- Aggressive Front Cyan LED Headlight Glow (world Y=1.05 -> dy=-0.27, X=±1.55, Z=-5.70)
	for _, side in { -1, 1 } do
		local tag = if side < 0 then "L" else "R"
		local headAtt = makeAtt(base, "Headlight" .. tag, Vector3.new(side * 1.55 * sc, -0.22 * sc, -5.70 * sc))
		local headLight = Instance.new("PointLight")
		headLight.Name = "DragonEyeLight"
		headLight.Color = C_CYAN
		headLight.Range = 12 * sc
		headLight.Brightness = if lowVFX then 0 else 1.8
		headLight.Shadows = false
		headLight.Parent = headAtt
	end

	-- Circular Nebula Reactor Orbiting Stardust & Synchronized Core Light
	local mAnim = model:FindFirstChild("Animations")
	local mHalo = if mAnim then mAnim:FindFirstChild("Halo") else model:FindFirstChild("Halo", true)
	local haloPivot = if mHalo and mHalo:IsA("Model") then mHalo.PrimaryPart else nil
	local mVortex = if mAnim then mAnim:FindFirstChild("Vortex") else model:FindFirstChild("Vortex", true)
	local vortexPivot = if mVortex and mVortex:IsA("Model") then mVortex.PrimaryPart else nil

	if haloPivot then
		local orbitAtt = makeAtt(haloPivot, "ReactorOrbit", Vector3.new(0, 0, 0))
		local ho = makeStardust(orbitAtt, "HaloOrbitParticles", C_CYAN, C_VIOLET, sc, if lowVFX then 3 else 10)
		ho.LockedToPart = true
		ho.Shape = Enum.ParticleEmitterShape.Cylinder
		ho.ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward
		ho.SpreadAngle = Vector2.new(180, 180)
		ho.Drag = 2.2
	end

	if vortexPivot then
		local swirl = Instance.new("ParticleEmitter")
		swirl.Name = "GalaxyVortexSwirl"
		swirl.Texture = TEX_CORE_GLOW
		swirl.LockedToPart = true
		swirl.Rate = if lowVFX then 2 else 6
		swirl.Lifetime = NumberRange.new(0.65, 1.1)
		swirl.Speed = NumberRange.new(0.15 * sc, 0.5 * sc)
		swirl.RotSpeed = NumberRange.new(-140, -100)
		swirl.LightEmission = 0.95
		swirl.LightInfluence = 0
		swirl.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, C_WHITE),
			ColorSequenceKeypoint.new(0.45, C_CYAN),
			ColorSequenceKeypoint.new(1, C_VIOLET),
		})
		swirl.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1.8 * sc),
			NumberSequenceKeypoint.new(1, 0.8 * sc),
		})
		swirl.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.86),
			NumberSequenceKeypoint.new(0.5, 0.72),
			NumberSequenceKeypoint.new(1, 1),
		})
		swirl.Parent = vortexPivot

		local reactorLight = Instance.new("PointLight")
		reactorLight.Name = "HaloCosmicLight"
		reactorLight.Color = Color3.fromRGB(132, 186, 255)
		reactorLight.Range = 16 * sc
		reactorLight.Brightness = if lowVFX then 0 else 2.2
		reactorLight.Shadows = false
		reactorLight.Parent = vortexPivot
	end

	-- Rear Wheel Cyan-Violet Nebula Trails, Stabilizer Fin Trails & Reactor Energy Arcs
	local mBody = model:FindFirstChild("Body")
	local mWings = if mBody then mBody:FindFirstChild("RearWings") else nil
	for _, side in { -1, 1 } do
		local tag = if side < 0 then "L" else "R"
		local wPos = Vector3.new(side * 2.53 * sc, -0.82 * sc, 3.85 * sc)
		local wt0 = makeAtt(base, "WheelTrailA" .. tag, wPos)
		local wt1 = makeAtt(base, "WheelTrailB" .. tag, wPos + Vector3.new(side * 0.28 * sc, 0, 0))
		local wTrail = Instance.new("Trail")
		wTrail.Name = "WheelTrail" .. tag
		wTrail.Attachment0 = wt0
		wTrail.Attachment1 = wt1
		wTrail.Texture = TEX_ENERGY_TRAIL
		wTrail.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, C_WHITE),
			ColorSequenceKeypoint.new(0.35, C_CYAN),
			ColorSequenceKeypoint.new(1, C_VIOLET),
		})
		wTrail.Lifetime = 0.52
		wTrail.LightEmission = 0.96
		wTrail.Transparency = NumberSequence.new(0.14, 1)
		wTrail.Enabled = false
		wTrail.Parent = base

		local finName = if side < 0 then "LeftWing" else "RightWing"
		local finMod = if mWings then mWings:FindFirstChild(finName) else model:FindFirstChild(finName, true)
		local finPivot = if finMod and finMod:IsA("Model") then finMod.PrimaryPart else nil
		if finPivot then
			local tip0 = makeAtt(finPivot, "FinTipA" .. tag, Vector3.new(side * 1.15 * sc, 1.85 * sc, 2.25 * sc))
			local tip1 = makeAtt(finPivot, "FinTipB" .. tag, Vector3.new(side * 1.15 * sc, 1.45 * sc, 2.25 * sc))
			local finTrail = Instance.new("Trail")
			finTrail.Name = "WingTrail" .. tag
			finTrail.Attachment0 = tip0
			finTrail.Attachment1 = tip1
			finTrail.Texture = TEX_ENERGY_TRAIL
			finTrail.Color = ColorSequence.new(C_CYAN, C_VIOLET)
			finTrail.Lifetime = 0.68
			finTrail.LightEmission = 0.95
			finTrail.Transparency = NumberSequence.new(0.16, 1)
			finTrail.Enabled = false
			finTrail.Parent = finPivot

			if haloPivot then
				local beam = Instance.new("Beam")
				beam.Name = "RearArc" .. tag
				beam.Attachment0 = makeAtt(haloPivot, "ReactorArc" .. tag, Vector3.new(side * 1.45 * sc, 0.35 * sc, 0))
				beam.Attachment1 = makeAtt(finPivot, "FinArc" .. tag, Vector3.new(side * 0.75 * sc, 1.35 * sc, 1.50 * sc))
				beam.Texture = TEX_LIGHTNING_BEAM
				beam.Width0 = 0.14 * sc
				beam.Width1 = 0.06 * sc
				beam.Color = ColorSequence.new(C_CYAN, C_VIOLET)
				beam.LightEmission = 1
				beam.FaceCamera = true
				beam.Enabled = false
				beam.Parent = finPivot
			end
		end
	end

	-- Futuristic Cosmic Audio Suite routed cleanly through SoundService.SFXGroup (reuses authorized project SoundConfig IDs)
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

	local idleSnd = makeSound("EngineIdle", sndCfg.EngineIdle, true, 0.0, 1.04, 75)
	local idleEq = Instance.new("EqualizerSoundEffect")
	idleEq.LowGain = -2
	idleEq.MidGain = 2
	idleEq.HighGain = -2
	idleEq.Parent = idleSnd

	local driveSnd = makeSound("EngineDrive", sndCfg.EngineDrive, true, 0.0, 0.96, 95)
	local driveEq = Instance.new("EqualizerSoundEffect")
	driveEq.LowGain = 0
	driveEq.MidGain = 3
	driveEq.HighGain = 0
	driveEq.Parent = driveSnd

	local energyHum = makeSound("EnergyHum", sndCfg.EnergyHum, true, 0.0, 1.18, 80)
	local energyEq = Instance.new("EqualizerSoundEffect")
	energyEq.LowGain = -6
	energyEq.MidGain = 3
	energyEq.HighGain = 1
	energyEq.Parent = energyHum

	local boostBurnSnd = makeSound("BoostBurn", sndCfg.BoostBurn, true, 0.0, 1.32, 120)
	local boostBurnEq = Instance.new("EqualizerSoundEffect")
	boostBurnEq.LowGain = 1
	boostBurnEq.MidGain = 3
	boostBurnEq.HighGain = -1
	boostBurnEq.Parent = boostBurnSnd

	makeSound("Brake", sndCfg.Brake, false, 0.30, 1.48, 65)
	makeSound("Boost", sndCfg.Boost, false, 0.66, 1.32, 110)
	makeSound("Summon", sndCfg.Summon, false, 0.56, 1.24, 90)
	makeSound("Despawn", sndCfg.Despawn, false, 0.46, 1.02, 90)

	model:SetAttribute("BoostDuration", def.boostDuration or 1.2)
end

function Builder.Build(def: any, scaleFactor: number?, opts: BuildOptions?): Model
	local sc = scaleFactor or 1.0
	local forViewport = (opts ~= nil and opts.forViewport == true) or (sc < 0.6)
	local lowVFX = (opts ~= nil and opts.lowVFX == true)

	local model = getOrBuildTemplate():Clone()
	model.Name = def.id or "CosmicNebula"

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

	local baseWheelR = tonumber(model:GetAttribute("BaseWheelRadius")) or 1.21
	local baseMinY = tonumber(model:GetAttribute("ExactMinWheelY")) or 0
	model:SetAttribute("VehicleStyle", "CosmicNebula")
	model:SetAttribute("VehicleRarity", "Cosmic")
	model:SetAttribute("VehicleScale", sc)
	model:SetAttribute("WheelRadius", baseWheelR * sc)
	model:SetAttribute("ExactMinWheelY", baseMinY * sc)
	model:SetAttribute("SeatHeightOffset", 1.68 * sc)
	model:SetAttribute("SeatOffsetZ", -0.35 * sc)
	model:SetAttribute("SeatHipBonusR15", 0.08)
	model:SetAttribute("SeatHipR6", 0.72)

	local cfgFolder = Instance.new("Folder")
	cfgFolder.Name = "VehicleConfig"
	cfgFolder:SetAttribute("Id", def.id or "CosmicNebula")
	cfgFolder:SetAttribute("Rarity", "Cosmic")
	cfgFolder:SetAttribute("WheelRadius", baseWheelR * sc)
	cfgFolder:SetAttribute("HighSpeedThreshold", 52)
	cfgFolder:SetAttribute("MaxSteerDeg", 28)
	cfgFolder.Parent = model

	if not forViewport then
		attachRuntimeVFXAndSounds(model, def, sc, lowVFX)
	end

	local rp = model.PrimaryPart
	if rp then
		rp.PivotOffset = CFrame.new(0, (baseMinY * sc) - rp.Position.Y, 0)
	end

	return model
end

return Builder
