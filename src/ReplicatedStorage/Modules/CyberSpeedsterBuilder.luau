--!strict
-- CyberSpeedsterBuilder.luau
-- Builds the Blender-sculpted Epic Tier Cyberpunk Motorcycle ("Cyber Speedster") with live-session server prebuilding,
-- two functional voxel wheels (FrontWheel / RearWheel) with cyan neon rings & purple cores, visible front/rear suspension,
-- compact side-mounted rotating hexagonal energy reactor, sequential neon energy channels, front LED visor, twin rear tail fins,
-- mobile-first Epic-scaled cyberpunk VFX (max 2 PointLights, zero Beams), and futuristic electric bike SFX via SFXGroup.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")

local SoundConfig = require(ReplicatedStorage.Config.SoundConfig)
local Decoder = require(script.Parent.DragonBlender.BlenderDragonBuilder)
local geometry = script.Parent:WaitForChild("CyberSpeedsterGeometry") :: ModuleScript

local Builder = {}

export type BuildOptions = {
	forViewport: boolean?,
	lowVFX: boolean?,
}

local TEMPLATE_NAME = "CyberSpeedsterTemplate"
local READY_ATTR = "CyberSpeedsterReady"

local TEX_CORE_GLOW = "rbxassetid://1360388830"
local TEX_SPARK_STAR = "rbxassetid://14032952906"
local TEX_ENERGY_TRAIL = "rbxassetid://80274190343663"

local C_WHITE_CYAN = Color3.fromRGB(220, 252, 255)
local C_CYAN = Color3.fromRGB(38, 242, 255)
local C_MAGENTA = Color3.fromRGB(246, 58, 255)
local C_PURPLE = Color3.fromRGB(168, 52, 255)

local localCachedTemplate: Model? = nil
local localBuildFailed = false
local isBuildingLocal = false

local function buildRawCyber(): Model
	local model = Decoder.BuildFromGeometry(geometry)
	model.Name = TEMPLATE_NAME
	model:SetAttribute("VehicleStyle", "CyberSpeedster")
	model:SetAttribute("VehicleRarity", "Epic")
	model:SetAttribute("IsMotorcycle", true)
	model:SetAttribute("IsBlenderMesh", true)
	-- Calibrated to contoured purple saddle cushion (top Y=2.34, center Z=+0.42 -> SeatOffsetZ=-0.42)
	model:SetAttribute("SeatHeightOffset", 2.28)
	model:SetAttribute("SeatOffsetZ", -0.42)
	model:SetAttribute("SeatHipBonusR15", 0.56)
	model:SetAttribute("SeatHipR6", 1.18)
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

	local ok, result = pcall(buildRawCyber)
	if ok and typeof(result) == "Instance" and result:IsA("Model") then
		result:SetAttribute("BuiltInLiveSession", true)
		result.Parent = prefabs
		localCachedTemplate = result
		ReplicatedStorage:SetAttribute(READY_ATTR, true)
		return result
	else
		warn("[CyberSpeedsterBuilder] PrebuildServerTemplate failed:", result)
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
			error("[CyberSpeedsterBuilder] Local template build failed")
		end
	end

	isBuildingLocal = true
	local ok, result = pcall(buildRawCyber)
	isBuildingLocal = false
	if ok and typeof(result) == "Instance" and result:IsA("Model") then
		localCachedTemplate = result
		return result
	else
		localBuildFailed = true
		error("[CyberSpeedsterBuilder] Build failed: " .. tostring(result))
	end
end

local function makeAtt(parent: BasePart, name: string, pos: Vector3): Attachment
	local a = Instance.new("Attachment")
	a.Name = name
	a.Position = pos
	a.Parent = parent
	return a
end

local function makeDigitalMotes(parent: Instance, name: string, colA: Color3, colB: Color3, sc: number, rate: number): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Name = name
	e.Texture = TEX_SPARK_STAR
	e.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, C_WHITE_CYAN),
		ColorSequenceKeypoint.new(0.45, colA),
		ColorSequenceKeypoint.new(1, colB),
	})
	e.Rate = rate
	e.Speed = NumberRange.new(1.0 * sc, 2.6 * sc)
	e.Lifetime = NumberRange.new(0.28, 0.62)
	e.Rotation = NumberRange.new(-45, 45)
	e.RotSpeed = NumberRange.new(-60, 60)
	e.SpreadAngle = Vector2.new(34, 34)
	e.LightEmission = 0.96
	e.LightInfluence = 0
	e.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.12 * sc),
		NumberSequenceKeypoint.new(0.4, 0.20 * sc),
		NumberSequenceKeypoint.new(1, 0),
	})
	e.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.15, 0.12),
		NumberSequenceKeypoint.new(0.80, 0.55),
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
	-- 1. Minimal Floating Digital Idle Particles (deliberately leaner & cleaner than Legendary/Mythic+!)
	local groundAtt = makeAtt(base, "IdleAuraAttachment", Vector3.new(0, -1.24 * sc, 0))
	local idleMotes = makeDigitalMotes(groundAtt, "IdleCosmicMotes", C_CYAN, C_MAGENTA, sc, if lowVFX then 2 else 5)
	idleMotes.EmissionDirection = Enum.NormalId.Top
	idleMotes.Shape = Enum.ParticleEmitterShape.Cylinder
	idleMotes.ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward
	idleMotes.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
	idleMotes.Drag = 1.6

	-- 2. Side-Mounted Hexagonal Energy Reactor Controlled Particles (world Y=1.32 -> dy=0, Z=+0.34)
	local reactorAtt = makeAtt(base, "ReactorAttachment", Vector3.new(0, 0.04 * sc, 0.34 * sc))
	local reactorMotes = makeDigitalMotes(reactorAtt, "HaloOrbitParticles", C_MAGENTA, C_CYAN, sc, if lowVFX then 1 else 4)
	reactorMotes.EmissionDirection = Enum.NormalId.Top
	reactorMotes.SpreadAngle = Vector2.new(60, 60)

	-- 3. Rear Wheel Braking Cyan Sparks & Terrain Wake (world Y=0.22 -> dy=-1.10, Z=+3.10)
	local wakeAtt = makeAtt(base, "RearWakeAttachment", Vector3.new(0, -1.10 * sc, 3.10 * sc))
	local wheelSparks = makeDigitalMotes(wakeAtt, "DriveGroundParticles", C_CYAN, C_PURPLE, sc, 0)
	wheelSparks.EmissionDirection = Enum.NormalId.Back
	wheelSparks.Speed = NumberRange.new(5 * sc, 10 * sc)
	wheelSparks.SpreadAngle = Vector2.new(30, 18)
	wheelSparks.Enabled = false

	-- 4. Side-Mounted Energy Exhaust Vents (world X=±0.86, Y=1.44 -> dy=+0.12, Z=+3.06)
	local rearRig = Instance.new("Part")
	rearRig.Name = "BoostExhaustCenterVFX"
	rearRig.Size = Vector3.new(1.75 * sc, 0.42 * sc, 0.24 * sc)
	rearRig.CFrame = base.CFrame * CFrame.new(0, 0.12 * sc, 3.08 * sc)
	rearRig.Transparency = 1
	rearRig.Anchored = true
	rearRig.CanCollide = false
	rearRig.CanQuery = false
	rearRig.CanTouch = false
	rearRig.Massless = true
	rearRig.CastShadow = false
	rearRig:SetAttribute("BaseTransparency", 1)
	rearRig.Parent = mChassis

	-- Short controlled cyan energy exhaust emission (soft idle -> short drive -> stronger high-speed -> brief Overdrive burst!)
	local ventEnergy = Instance.new("ParticleEmitter")
	ventEnergy.Name = "NOSBoostFlame"
	ventEnergy.Texture = TEX_CORE_GLOW
	ventEnergy.EmissionDirection = Enum.NormalId.Back
	ventEnergy.Orientation = Enum.ParticleOrientation.VelocityParallel
	ventEnergy.LockedToPart = true
	ventEnergy.Rate = 0
	ventEnergy:SetAttribute("BoostRate", 26)
	ventEnergy.Lifetime = NumberRange.new(0.14, 0.24)
	ventEnergy.Speed = NumberRange.new(7 * sc, 13 * sc)
	ventEnergy.SpreadAngle = Vector2.new(8, 6)
	ventEnergy.LightEmission = 1
	ventEnergy.LightInfluence = 0
	ventEnergy.Brightness = 1.3
	ventEnergy.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, C_WHITE_CYAN),
		ColorSequenceKeypoint.new(0.45, C_CYAN),
		ColorSequenceKeypoint.new(1, C_MAGENTA),
	})
	ventEnergy.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.28 * sc),
		NumberSequenceKeypoint.new(0.5, 0.44 * sc),
		NumberSequenceKeypoint.new(1, 0),
	})
	ventEnergy.Squash = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.2),
		NumberSequenceKeypoint.new(1, 1.3),
	})
	ventEnergy.Transparency = NumberSequence.new(0.08, 1)
	ventEnergy.Enabled = false
	ventEnergy.Parent = rearRig

	-- High-Speed Digital Cyan & Magenta Streaks
	local speedStreaks = Instance.new("ParticleEmitter")
	speedStreaks.Name = "HighSpeedStreaks"
	speedStreaks.Texture = TEX_CORE_GLOW
	speedStreaks.Orientation = Enum.ParticleOrientation.VelocityParallel
	speedStreaks.Squash = NumberSequence.new(1.3)
	speedStreaks.EmissionDirection = Enum.NormalId.Back
	speedStreaks.Rate = 0
	speedStreaks.Lifetime = NumberRange.new(0.18, 0.34)
	speedStreaks.Speed = NumberRange.new(16 * sc, 26 * sc)
	speedStreaks.SpreadAngle = Vector2.new(14, 10)
	speedStreaks.LightEmission = 1
	speedStreaks.LightInfluence = 0
	speedStreaks.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, C_WHITE_CYAN),
		ColorSequenceKeypoint.new(0.45, C_CYAN),
		ColorSequenceKeypoint.new(1, C_MAGENTA),
	})
	speedStreaks.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.22 * sc),
		NumberSequenceKeypoint.new(1, 0),
	})
	speedStreaks.Transparency = NumberSequence.new(0.12, 1)
	speedStreaks.Enabled = false
	speedStreaks.Parent = rearRig

	-- Cyber Overdrive Brief Digital Energy Burst
	local boostBurst = Instance.new("ParticleEmitter")
	boostBurst.Name = "BoostEnergyBurst"
	boostBurst.Texture = TEX_SPARK_STAR
	boostBurst.EmissionDirection = Enum.NormalId.Back
	boostBurst.Rate = 0
	boostBurst.Lifetime = NumberRange.new(0.22, 0.44)
	boostBurst.Speed = NumberRange.new(14 * sc, 26 * sc)
	boostBurst.SpreadAngle = Vector2.new(38, 30)
	boostBurst.Drag = 3.0
	boostBurst.LightEmission = 1
	boostBurst.LightInfluence = 0
	boostBurst.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, C_WHITE_CYAN),
		ColorSequenceKeypoint.new(0.45, C_CYAN),
		ColorSequenceKeypoint.new(1, C_MAGENTA),
	})
	boostBurst.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.68 * sc),
		NumberSequenceKeypoint.new(0.5, 0.38 * sc),
		NumberSequenceKeypoint.new(1, 0),
	})
	boostBurst.Transparency = NumberSequence.new(0.08, 1)
	boostBurst.Parent = rearRig

	-- Strictly ONLY 2 PointLights total (peak low-end mobile efficiency!): 1 Front LED Visor + 1 Rear Exhaust/Reactor!
	local boostLight = Instance.new("PointLight")
	boostLight.Name = "BoostExhaustLight"
	boostLight.Color = C_CYAN
	boostLight.Range = 11 * sc
	boostLight.Brightness = if lowVFX then 0 else 0.55
	boostLight.Shadows = false
	boostLight.Parent = rearRig

	local visorAtt = makeAtt(base, "VisorLightAtt", Vector3.new(0, 1.54 * sc, -3.72 * sc))
	local visorLight = Instance.new("PointLight")
	visorLight.Name = "DragonEyeLight"
	visorLight.Color = C_CYAN
	visorLight.Range = 11 * sc
	visorLight.Brightness = if lowVFX then 0 else 1.55
	visorLight.Shadows = false
	visorLight.Parent = visorAtt

	-- 5. Dual Narrow Cyan-Purple Neon Trails behind the single RearWheel (disabled when stationary!)
	for _, side in { -1, 1 } do
		local tag = if side < 0 then "L" else "R"
		local wPos = Vector3.new(side * 0.54 * sc, -1.04 * sc, 2.86 * sc)
		local wt0 = makeAtt(base, "WheelTrailA" .. tag, wPos)
		local wt1 = makeAtt(base, "WheelTrailB" .. tag, wPos + Vector3.new(0, 0.22 * sc, 0))
		local wTrail = Instance.new("Trail")
		wTrail.Name = "WheelTrail" .. tag
		wTrail.Attachment0 = wt0
		wTrail.Attachment1 = wt1
		wTrail.Texture = TEX_ENERGY_TRAIL
		wTrail.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, C_WHITE_CYAN),
			ColorSequenceKeypoint.new(0.35, C_CYAN),
			ColorSequenceKeypoint.new(0.75, C_MAGENTA),
			ColorSequenceKeypoint.new(1, C_PURPLE),
		})
		wTrail.Lifetime = 0.36
		wTrail.LightEmission = 0.96
		wTrail.Transparency = NumberSequence.new(0.18, 1)
		wTrail.Enabled = false
		wTrail.Parent = base
	end

	-- 6. Cyberpunk Electric Motorcycle Audio Suite routed through SoundService.SFXGroup (authorized SoundConfig IDs)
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
		s.RollOffMinDistance = 12
		s.RollOffMaxDistance = rollOffMax * sc
		if sfxGroup and sfxGroup:IsA("SoundGroup") then
			s.SoundGroup = sfxGroup
		end
		s.Parent = base
		return s
	end

	-- Crisp futuristic electric superbike EQ (sleek agile high-register whine, lighter bass than cars/trucks!)
	local idleSnd = makeSound("EngineIdle", sndCfg.EngineIdle, true, 0.0, 1.06, 70)
	local idleEq = Instance.new("EqualizerSoundEffect")
	idleEq.LowGain = -4
	idleEq.MidGain = 2
	idleEq.HighGain = 4
	idleEq.Parent = idleSnd

	local driveSnd = makeSound("EngineDrive", sndCfg.EngineDrive, true, 0.0, 1.14, 90)
	local driveEq = Instance.new("EqualizerSoundEffect")
	driveEq.LowGain = -2
	driveEq.MidGain = 3
	driveEq.HighGain = 6
	driveEq.Parent = driveSnd

	local energyHum = makeSound("EnergyHum", sndCfg.EnergyHum, true, 0.0, 1.24, 75)
	local energyEq = Instance.new("EqualizerSoundEffect")
	energyEq.LowGain = -5
	energyEq.MidGain = 1
	energyEq.HighGain = 6
	energyEq.Parent = energyHum

	local boostBurnSnd = makeSound("BoostBurn", sndCfg.BoostBurn, true, 0.0, 1.28, 105)
	local boostBurnEq = Instance.new("EqualizerSoundEffect")
	boostBurnEq.LowGain = -2
	boostBurnEq.MidGain = 3
	boostBurnEq.HighGain = 6
	boostBurnEq.Parent = boostBurnSnd

	makeSound("Brake", sndCfg.Brake, false, 0.30, 1.32, 60)
	makeSound("Boost", sndCfg.Boost, false, 0.62, 1.26, 95)
	makeSound("Summon", sndCfg.Summon, false, 0.52, 1.22, 85)
	makeSound("Despawn", sndCfg.Despawn, false, 0.44, 1.18, 85)

	model:SetAttribute("BoostDuration", def.boostDuration or 0.80)
end

function Builder.Build(def: any, scaleFactor: number?, opts: BuildOptions?): Model
	local sc = scaleFactor or 1.0
	local forViewport = (opts ~= nil and opts.forViewport == true) or (sc < 0.6)
	local lowVFX = (opts ~= nil and opts.lowVFX == true)

	local model = getOrBuildTemplate():Clone()
	model.Name = def.id or "CyberSpeedster"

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

	local baseWheelR = tonumber(model:GetAttribute("BaseWheelRadius")) or 1.44
	local baseMinY = tonumber(model:GetAttribute("ExactMinWheelY")) or 0
	model:SetAttribute("VehicleStyle", "CyberSpeedster")
	model:SetAttribute("VehicleRarity", "Epic")
	model:SetAttribute("IsMotorcycle", true)
	model:SetAttribute("VehicleScale", sc)
	model:SetAttribute("WheelRadius", baseWheelR * sc)
	model:SetAttribute("ExactMinWheelY", baseMinY * sc)
	model:SetAttribute("SeatHeightOffset", 2.28 * sc)
	model:SetAttribute("SeatOffsetZ", -0.42 * sc)
	model:SetAttribute("SeatHipBonusR15", 0.56)
	model:SetAttribute("SeatHipR6", 1.18)

	local cfgFolder = Instance.new("Folder")
	cfgFolder.Name = "VehicleConfig"
	cfgFolder:SetAttribute("Id", def.id or "CyberSpeedster")
	cfgFolder:SetAttribute("Rarity", "Epic")
	cfgFolder:SetAttribute("WheelRadius", baseWheelR * sc)
	cfgFolder:SetAttribute("HighSpeedThreshold", 44)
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
