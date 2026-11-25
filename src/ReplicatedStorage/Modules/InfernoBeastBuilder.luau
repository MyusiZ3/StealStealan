--!strict
-- InfernoBeastBuilder.luau
-- Builds the Blender-sculpted Mythic Tier Monster Truck ("Inferno Beast") with live-session server prebuilding,
-- oversized monster wheels + molten lava wheel cores, animated heavy-duty suspension shocks, twin rotating rear
-- volcanic engine turbines, twin tilted flame exhausts, biome-reactive terrain sparks, and deep monster-truck SFX.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")

local SoundConfig = require(ReplicatedStorage.Config.SoundConfig)
local Decoder = require(script.Parent.DragonBlender.BlenderDragonBuilder)
local geometry = script.Parent:WaitForChild("InfernoBeastGeometry") :: ModuleScript

local Builder = {}

export type BuildOptions = {
	forViewport: boolean?,
	lowVFX: boolean?,
}

local TEMPLATE_NAME = "InfernoBeastTemplate"
local READY_ATTR = "InfernoBeastReady"

local TEX_CORE_GLOW = "rbxassetid://1360388830"
local TEX_SPARK_STAR = "rbxassetid://14032952906"
local TEX_ENERGY_TRAIL = "rbxassetid://80274190343663"
local TEX_NOS_FLAME_FLIP = "rbxassetid://12782553831"
local TEX_NOS_SMOKE = "rbxassetid://17087884204"

local C_YELLOW = Color3.fromRGB(255, 236, 118)
local C_GOLD = Color3.fromRGB(255, 194, 34)
local C_ORANGE = Color3.fromRGB(255, 96, 18)
local C_RED = Color3.fromRGB(218, 32, 24)
local C_SMOKE = Color3.fromRGB(84, 72, 68)

local localCachedTemplate: Model? = nil
local localBuildFailed = false
local isBuildingLocal = false

local function buildRawInferno(): Model
	local model = Decoder.BuildFromGeometry(geometry)
	model.Name = TEMPLATE_NAME
	model:SetAttribute("VehicleStyle", "InfernoBeast")
	model:SetAttribute("VehicleRarity", "Mythic")
	model:SetAttribute("IsBlenderMesh", true)
	model:SetAttribute("SeatHeightOffset", 2.04)
	model:SetAttribute("SeatOffsetZ", -0.14)
	model:SetAttribute("SeatHipBonusR15", 0.30)
	model:SetAttribute("SeatHipR6", 0.94)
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

	local ok, result = pcall(buildRawInferno)
	if ok and typeof(result) == "Instance" and result:IsA("Model") then
		result:SetAttribute("BuiltInLiveSession", true)
		result.Parent = prefabs
		localCachedTemplate = result
		ReplicatedStorage:SetAttribute(READY_ATTR, true)
		return result
	else
		warn("[InfernoBeastBuilder] PrebuildServerTemplate failed:", result)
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
			error("[InfernoBeastBuilder] Local template build failed")
		end
	end

	isBuildingLocal = true
	local ok, result = pcall(buildRawInferno)
	isBuildingLocal = false
	if ok and typeof(result) == "Instance" and result:IsA("Model") then
		localCachedTemplate = result
		return result
	else
		localBuildFailed = true
		error("[InfernoBeastBuilder] Build failed: " .. tostring(result))
	end
end

local function makeAtt(parent: BasePart, name: string, pos: Vector3): Attachment
	local a = Instance.new("Attachment")
	a.Name = name
	a.Position = pos
	a.Parent = parent
	return a
end

local function makeEmbers(parent: Instance, name: string, colA: Color3, colB: Color3, sc: number, rate: number): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Name = name
	e.Texture = TEX_SPARK_STAR
	e.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, C_YELLOW),
		ColorSequenceKeypoint.new(0.45, colA),
		ColorSequenceKeypoint.new(1, colB),
	})
	e.Rate = rate
	e.Speed = NumberRange.new(1.0 * sc, 2.8 * sc)
	e.Lifetime = NumberRange.new(0.50, 1.05)
	e.Rotation = NumberRange.new(-60, 60)
	e.RotSpeed = NumberRange.new(-70, 70)
	e.SpreadAngle = Vector2.new(32, 32)
	e.LightEmission = 0.96
	e.LightInfluence = 0
	e.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.16 * sc),
		NumberSequenceKeypoint.new(0.45, 0.28 * sc),
		NumberSequenceKeypoint.new(1, 0),
	})
	e.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.15, 0.08),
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

	local mChassis = model:FindFirstChild("Chassis") or model

	-- RootPart center sits at world Y = 1.32*sc; all attachment offsets below are relative to RootPart.
	local groundAtt = makeAtt(base, "IdleAuraAttachment", Vector3.new(0, -1.24 * sc, 0))
	local idleMotes = makeEmbers(groundAtt, "IdleCosmicMotes", C_ORANGE, C_RED, sc, if lowVFX then 4 else 11)
	idleMotes.EmissionDirection = Enum.NormalId.Top
	idleMotes.Shape = Enum.ParticleEmitterShape.Cylinder
	idleMotes.ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward
	idleMotes.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
	idleMotes.Drag = 1.2

	-- Front Beast Grille / Jaw Embers & Subtle Volcanic Heat (world Y=1.45 -> dy=+0.13, Z=-5.45)
	local grilleAtt = makeAtt(base, "BeastGrilleAttachment", Vector3.new(0, 0.13 * sc, -5.45 * sc))
	local grilleEmbers = makeEmbers(grilleAtt, "DragonMouthEnergy", C_ORANGE, C_RED, sc, if lowVFX then 2 else 6)
	grilleEmbers.EmissionDirection = Enum.NormalId.Top
	grilleEmbers.Speed = NumberRange.new(1.0 * sc, 2.5 * sc)
	grilleEmbers.SpreadAngle = Vector2.new(45, 45)

	-- Magma Armor Flowing Molten Sparks along hood & fenders
	local flowAtt = makeAtt(base, "ChassisFlowAttachment", Vector3.new(0, 1.30 * sc, -2.80 * sc))
	local chassisFlow = makeEmbers(flowAtt, "ChassisFlowEnergy", C_GOLD, C_ORANGE, sc, 9)
	chassisFlow.EmissionDirection = Enum.NormalId.Back
	chassisFlow.Speed = NumberRange.new(6 * sc, 12 * sc)
	chassisFlow.SpreadAngle = Vector2.new(26, 16)
	chassisFlow.Enabled = false

	-- Biome-Reactive Terrain Particles / Wheel Contact Sparks (cosmetic color/rate adapts to Lava/Snow/Mud/Jungle!)
	local wakeAtt = makeAtt(base, "RearWakeAttachment", Vector3.new(0, -1.04 * sc, 3.85 * sc))
	local terrainSparks = makeEmbers(wakeAtt, "DriveGroundParticles", C_ORANGE, C_RED, sc, 0)
	terrainSparks.EmissionDirection = Enum.NormalId.Back
	terrainSparks.Speed = NumberRange.new(5 * sc, 12 * sc)
	terrainSparks.SpreadAngle = Vector2.new(40, 26)
	terrainSparks.Enabled = false

	-- Rear Volcanic Engine Deck Core Light & Controlled Embers (world Y=3.35 -> dy=+2.03, Z=+3.20)
	local engineAtt = makeAtt(base, "EngineDeckAttachment", Vector3.new(0, 2.03 * sc, 3.20 * sc))
	local engineEmbers = makeEmbers(engineAtt, "HaloOrbitParticles", C_GOLD, C_ORANGE, sc, if lowVFX then 3 else 9)
	engineEmbers.EmissionDirection = Enum.NormalId.Top
	engineEmbers.SpreadAngle = Vector2.new(55, 55)

	local engineLight = Instance.new("PointLight")
	engineLight.Name = "HaloCosmicLight"
	engineLight.Color = Color3.fromRGB(255, 134, 34)
	engineLight.Range = 16 * sc
	engineLight.Brightness = if lowVFX then 0 else 2.2
	engineLight.Shadows = false
	engineLight.Parent = engineAtt

	-- TWIN TILTED REAR FLAME EXHAUSTS (world X=±1.18, Y=3.78 -> dy=+2.46, Z=+5.48, tilted upward 18 deg!)
	local primaryExhaustRig: Part? = nil
	for _, side in { -1, 1 } do
		local tag = if side < 0 then "L" else "R"
		local rig = Instance.new("Part")
		rig.Name = "BoostExhaustVFX_" .. tag
		rig.Size = Vector3.new(0.74 * sc, 0.74 * sc, 0.32 * sc)
		-- Tilt +18 deg around X so NormalId.Back points cleanly upward & backward along the angled exhaust pipes!
		rig.CFrame = base.CFrame * CFrame.new(side * 1.18 * sc, 2.46 * sc, 5.45 * sc) * CFrame.Angles(math.rad(-18), 0, 0)
		rig.Transparency = 1
		rig.Anchored = true
		rig.CanCollide = false
		rig.CanQuery = false
		rig.CanTouch = false
		rig.Massless = true
		rig.CastShadow = false
		rig:SetAttribute("BaseTransparency", 1)
		rig.Parent = mChassis
		if not primaryExhaustRig then
			primaryExhaustRig = rig
		end

		-- Always-alive adaptive fire exhaust (small flame at Idle -> longer in Drive -> roaring burst in Overdrive!)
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
		flame.Rate = if lowVFX then 8 else 16
		flame:SetAttribute("BoostRate", 44)
		flame.Lifetime = NumberRange.new(0.24, 0.34)
		flame.Speed = NumberRange.new(5.5 * sc, 8.5 * sc)
		flame.SpreadAngle = Vector2.new(9, 9)
		flame.LightEmission = 0.96
		flame.LightInfluence = 0
		flame.Brightness = 1.35
		flame.ZOffset = 1.0
		flame.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, C_YELLOW),
			ColorSequenceKeypoint.new(0.35, C_GOLD),
			ColorSequenceKeypoint.new(0.75, C_ORANGE),
			ColorSequenceKeypoint.new(1, C_RED),
		})
		flame.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.56 * sc),
			NumberSequenceKeypoint.new(0.4, 1.15 * sc),
			NumberSequenceKeypoint.new(1, 1.65 * sc),
		})
		flame.Squash = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.25),
			NumberSequenceKeypoint.new(1, 1.85),
		})
		flame.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(0.76, 0.08),
			NumberSequenceKeypoint.new(1, 1),
		})
		flame.Enabled = true
		flame.Parent = rig

		-- Controlled exhaust smoke & volcanic ash (activates during Overdrive & Braking!)
		local smoke = Instance.new("ParticleEmitter")
		smoke.Name = "NOSBoostSmoke"
		smoke.Texture = TEX_NOS_SMOKE
		smoke.EmissionDirection = Enum.NormalId.Back
		smoke.Orientation = Enum.ParticleOrientation.FacingCamera
		smoke.Rotation = NumberRange.new(-360, 360)
		smoke.LockedToPart = false
		smoke.Rate = if lowVFX then 6 else 16
		smoke:SetAttribute("BoostRate", 20)
		smoke.Lifetime = NumberRange.new(0.45, 0.72)
		smoke.Speed = NumberRange.new(8 * sc, 13 * sc)
		smoke.SpreadAngle = Vector2.new(16, 14)
		smoke.Drag = 1.8
		smoke.LightEmission = 0
		smoke.LightInfluence = 0
		smoke.Color = ColorSequence.new(C_SMOKE)
		smoke.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.85 * sc),
			NumberSequenceKeypoint.new(1, 1.65 * sc),
		})
		smoke.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.72),
			NumberSequenceKeypoint.new(0.2, 0.35),
			NumberSequenceKeypoint.new(1, 1),
		})
		smoke.Enabled = false
		smoke.Parent = rig
	end

	-- Shared Rear Overdrive Burst, High-Speed Ember Streaks & Rear Flame Light (centered between twin pipes!)
	local rearCenterRig = Instance.new("Part")
	rearCenterRig.Name = "BoostExhaustCenterVFX"
	rearCenterRig.Size = Vector3.new(2.2 * sc, 0.8 * sc, 0.3 * sc)
	rearCenterRig.CFrame = base.CFrame * CFrame.new(0, 2.42 * sc, 5.50 * sc) * CFrame.Angles(math.rad(-14), 0, 0)
	rearCenterRig.Transparency = 1
	rearCenterRig.Anchored = true
	rearCenterRig.CanCollide = false
	rearCenterRig.CanQuery = false
	rearCenterRig.CanTouch = false
	rearCenterRig.Massless = true
	rearCenterRig.CastShadow = false
	rearCenterRig:SetAttribute("BaseTransparency", 1)
	rearCenterRig.Parent = mChassis

	local speedStreaks = Instance.new("ParticleEmitter")
	speedStreaks.Name = "HighSpeedStreaks"
	speedStreaks.Texture = TEX_CORE_GLOW
	speedStreaks.Orientation = Enum.ParticleOrientation.VelocityParallel
	speedStreaks.Squash = NumberSequence.new(1.2)
	speedStreaks.EmissionDirection = Enum.NormalId.Back
	speedStreaks.Rate = 0
	speedStreaks.Lifetime = NumberRange.new(0.25, 0.45)
	speedStreaks.Speed = NumberRange.new(15 * sc, 26 * sc)
	speedStreaks.SpreadAngle = Vector2.new(20, 14)
	speedStreaks.LightEmission = 1
	speedStreaks.LightInfluence = 0
	speedStreaks.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, C_YELLOW),
		ColorSequenceKeypoint.new(0.45, C_ORANGE),
		ColorSequenceKeypoint.new(1, C_RED),
	})
	speedStreaks.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.34 * sc),
		NumberSequenceKeypoint.new(1, 0),
	})
	speedStreaks.Transparency = NumberSequence.new(0.10, 1)
	speedStreaks.Enabled = false
	speedStreaks.Parent = rearCenterRig

	local boostBurst = Instance.new("ParticleEmitter")
	boostBurst.Name = "BoostEnergyBurst"
	boostBurst.Texture = TEX_CORE_GLOW
	boostBurst.EmissionDirection = Enum.NormalId.Back
	boostBurst.Rate = 0
	boostBurst.Lifetime = NumberRange.new(0.32, 0.62)
	boostBurst.Speed = NumberRange.new(16 * sc, 32 * sc)
	boostBurst.SpreadAngle = Vector2.new(46, 36)
	boostBurst.Drag = 2.6
	boostBurst.LightEmission = 1
	boostBurst.LightInfluence = 0
	boostBurst.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, C_YELLOW),
		ColorSequenceKeypoint.new(0.4, C_ORANGE),
		ColorSequenceKeypoint.new(1, C_RED),
	})
	boostBurst.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1.05 * sc),
		NumberSequenceKeypoint.new(0.5, 0.62 * sc),
		NumberSequenceKeypoint.new(1, 0),
	})
	boostBurst.Transparency = NumberSequence.new(0.05, 1)
	boostBurst.Parent = rearCenterRig

	local boostLight = Instance.new("PointLight")
	boostLight.Name = "BoostExhaustLight"
	boostLight.Color = Color3.fromRGB(255, 126, 28)
	boostLight.Range = 15 * sc
	boostLight.Brightness = if lowVFX then 0 else 1.1
	boostLight.Shadows = false
	boostLight.Parent = rearCenterRig

	-- Fierce Glowing Red-Orange Beast Eyes (world Y=2.20 -> dy=+0.88, X=±1.05, Z=-5.15)
	for _, side in { -1, 1 } do
		local tag = if side < 0 then "L" else "R"
		local eyeAtt = makeAtt(base, "BeastEye" .. tag, Vector3.new(side * 1.05 * sc, 0.88 * sc, -5.15 * sc))
		local eyeLight = Instance.new("PointLight")
		eyeLight.Name = "DragonEyeLight"
		eyeLight.Color = Color3.fromRGB(255, 92, 18)
		eyeLight.Range = 12 * sc
		eyeLight.Brightness = if lowVFX then 0 else 2.2
		eyeLight.Shadows = false
		eyeLight.Parent = eyeAtt
	end

	-- Rear Wheel Orange-Red Fire Trails (world X=±2.68, Y=0.35 -> dy=-0.97, Z=+3.60)
	for _, side in { -1, 1 } do
		local tag = if side < 0 then "L" else "R"
		local wPos = Vector3.new(side * 2.68 * sc, -0.97 * sc, 3.60 * sc)
		local wt0 = makeAtt(base, "WheelTrailA" .. tag, wPos)
		local wt1 = makeAtt(base, "WheelTrailB" .. tag, wPos + Vector3.new(side * 0.36 * sc, 0, 0))
		local wTrail = Instance.new("Trail")
		wTrail.Name = "WheelTrail" .. tag
		wTrail.Attachment0 = wt0
		wTrail.Attachment1 = wt1
		wTrail.Texture = TEX_ENERGY_TRAIL
		wTrail.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, C_YELLOW),
			ColorSequenceKeypoint.new(0.35, C_ORANGE),
			ColorSequenceKeypoint.new(1, C_RED),
		})
		wTrail.Lifetime = 0.48
		wTrail.LightEmission = 0.96
		wTrail.Transparency = NumberSequence.new(0.14, 1)
		wTrail.Enabled = false
		wTrail.Parent = base
	end

	-- Heavy Volcanic Monster-Truck Audio Suite routed strictly through SoundService.SFXGroup (authorized SoundConfig IDs)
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

	-- Deep, rumbling low-register monster truck EQ profile
	local idleSnd = makeSound("EngineIdle", sndCfg.EngineIdle, true, 0.0, 0.62, 80)
	local idleEq = Instance.new("EqualizerSoundEffect")
	idleEq.LowGain = 6
	idleEq.MidGain = 0
	idleEq.HighGain = -10
	idleEq.Parent = idleSnd

	local driveSnd = makeSound("EngineDrive", sndCfg.EngineDrive, true, 0.0, 0.58, 100)
	local driveEq = Instance.new("EqualizerSoundEffect")
	driveEq.LowGain = 7
	driveEq.MidGain = 2
	driveEq.HighGain = -6
	driveEq.Parent = driveSnd

	local energyHum = makeSound("EnergyHum", sndCfg.EnergyHum, true, 0.0, 0.68, 85)
	local energyEq = Instance.new("EqualizerSoundEffect")
	energyEq.LowGain = 4
	energyEq.MidGain = -2
	energyEq.HighGain = -8
	energyEq.Parent = energyHum

	local boostBurnSnd = makeSound("BoostBurn", sndCfg.BoostBurn, true, 0.0, 0.90, 125)
	local boostBurnEq = Instance.new("EqualizerSoundEffect")
	boostBurnEq.LowGain = 6
	boostBurnEq.MidGain = 2
	boostBurnEq.HighGain = -5
	boostBurnEq.Parent = boostBurnSnd

	makeSound("Brake", sndCfg.Brake, false, 0.36, 1.10, 70)
	makeSound("Boost", sndCfg.Boost, false, 0.74, 0.88, 115)
	makeSound("Summon", sndCfg.Summon, false, 0.62, 0.82, 95)
	makeSound("Despawn", sndCfg.Despawn, false, 0.50, 0.72, 95)

	model:SetAttribute("BoostDuration", def.boostDuration or 1.1)
end

function Builder.Build(def: any, scaleFactor: number?, opts: BuildOptions?): Model
	local sc = scaleFactor or 1.0
	local forViewport = (opts ~= nil and opts.forViewport == true) or (sc < 0.6)
	local lowVFX = (opts ~= nil and opts.lowVFX == true)

	local model = getOrBuildTemplate():Clone()
	model.Name = def.id or "InfernoBeast"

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

	local baseWheelR = tonumber(model:GetAttribute("BaseWheelRadius")) or 1.56
	local baseMinY = tonumber(model:GetAttribute("ExactMinWheelY")) or 0
	model:SetAttribute("VehicleStyle", "InfernoBeast")
	model:SetAttribute("VehicleRarity", "Mythic")
	model:SetAttribute("VehicleScale", sc)
	model:SetAttribute("WheelRadius", baseWheelR * sc)
	model:SetAttribute("ExactMinWheelY", baseMinY * sc)
	model:SetAttribute("SeatHeightOffset", 2.04 * sc)
	model:SetAttribute("SeatOffsetZ", -0.14 * sc)
	model:SetAttribute("SeatHipBonusR15", 0.30)
	model:SetAttribute("SeatHipR6", 0.94)

	local cfgFolder = Instance.new("Folder")
	cfgFolder.Name = "VehicleConfig"
	cfgFolder:SetAttribute("Id", def.id or "InfernoBeast")
	cfgFolder:SetAttribute("Rarity", "Mythic")
	cfgFolder:SetAttribute("WheelRadius", baseWheelR * sc)
	cfgFolder:SetAttribute("HighSpeedThreshold", 48)
	cfgFolder:SetAttribute("MaxSteerDeg", 26)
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
