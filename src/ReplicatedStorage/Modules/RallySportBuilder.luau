--!strict
-- RallySportBuilder.luau
-- Builds the Blender-sculpted Rare Tier Off-Road Rally Hatchback ("Rally Sport") with live-session server prebuilding,
-- 4 chunky off-road wheels with metallic blue rims, 4 animated blue-spring suspension shocks, working headlights + 3 front
-- + 4 roof rally lights, dynamic red brake & white reverse lights, dual exhaust smoke + brief rally boost flame,
-- 7-terrain wheel dust particles, zero magical auras, max 1 PointLight (mobile-first), and sporty rally SFX via SFXGroup.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")

local SoundConfig = require(ReplicatedStorage.Config.SoundConfig)
local Decoder = require(script.Parent.DragonBlender.BlenderDragonBuilder)
local geometry = script.Parent:WaitForChild("RallySportGeometry") :: ModuleScript

local Builder = {}

export type BuildOptions = {
	forViewport: boolean?,
	lowVFX: boolean?,
}

local TEMPLATE_NAME = "RallySportTemplate"
local READY_ATTR = "RallySportReady"

local TEX_CORE_GLOW = "rbxassetid://1360388830"
local TEX_ENERGY_TRAIL = "rbxassetid://80274190343663"
local TEX_NOS_FLAME_FLIP = "rbxassetid://12782553831"
local TEX_NOS_SMOKE = "rbxassetid://17087884204"

local C_BLUE = Color3.fromRGB(48, 168, 255)
local C_LIGHT_BLUE = Color3.fromRGB(168, 232, 255)
local C_WHITE = Color3.fromRGB(240, 248, 255)
local C_FLAME_HOT = Color3.fromRGB(255, 224, 118)
local C_FLAME_ORANGE = Color3.fromRGB(255, 134, 34)
local C_DUST_ROAD = Color3.fromRGB(186, 184, 178)
local C_SMOKE = Color3.fromRGB(178, 184, 194)

local localCachedTemplate: Model? = nil
local localBuildFailed = false
local isBuildingLocal = false

local function buildRawRally(): Model
	local model = Decoder.BuildFromGeometry(geometry)
	model.Name = TEMPLATE_NAME
	model:SetAttribute("VehicleStyle", "RallySport")
	model:SetAttribute("VehicleRarity", "Rare")
	model:SetAttribute("IsBlenderMesh", true)
	-- Calibrated to rally hatchback bucket seat (cushion top Y=1.38, center Z=+0.18 -> SeatOffsetZ=-0.18)
	model:SetAttribute("SeatHeightOffset", 1.38)
	model:SetAttribute("SeatOffsetZ", -0.18)
	model:SetAttribute("SeatHipBonusR15", 0.04)
	model:SetAttribute("SeatHipR6", 0.62)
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

	local ok, result = pcall(buildRawRally)
	if ok and typeof(result) == "Instance" and result:IsA("Model") then
		result:SetAttribute("BuiltInLiveSession", true)
		result.Parent = prefabs
		localCachedTemplate = result
		ReplicatedStorage:SetAttribute(READY_ATTR, true)
		return result
	else
		warn("[RallySportBuilder] PrebuildServerTemplate failed:", result)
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
			error("[RallySportBuilder] Local template build failed")
		end
	end

	isBuildingLocal = true
	local ok, result = pcall(buildRawRally)
	isBuildingLocal = false
	if ok and typeof(result) == "Instance" and result:IsA("Model") then
		localCachedTemplate = result
		return result
	else
		localBuildFailed = true
		error("[RallySportBuilder] Build failed: " .. tostring(result))
	end
end

local function makeAtt(parent: BasePart, name: string, pos: Vector3): Attachment
	local a = Instance.new("Attachment")
	a.Name = name
	a.Position = pos
	a.Parent = parent
	return a
end

local function attachRuntimeVFXAndSounds(model: Model, def: any, sc: number, lowVFX: boolean)
	local base = model.PrimaryPart
	if not base then
		return
	end

	local mChassis = model:FindFirstChild("Chassis") or model

	-- RootPart center sits at world Y = 1.32*sc; all attachment offsets below are relative to RootPart.
	-- NO continuous magical aura on Rare tier! Only grounded terrain dust, dual exhaust smoke & brief rally boost effects.

	-- 1. Terrain-Based Off-Road Wheel Dust (disabled at Idle; adapts across 7 ground materials & biomes!)
	local wakeAtt = makeAtt(base, "RearWakeAttachment", Vector3.new(0, -1.02 * sc, 3.05 * sc))
	local wheelDust = Instance.new("ParticleEmitter")
	wheelDust.Name = "DriveGroundParticles"
	wheelDust.Texture = TEX_NOS_SMOKE
	wheelDust.EmissionDirection = Enum.NormalId.Back
	wheelDust.Orientation = Enum.ParticleOrientation.FacingCamera
	wheelDust.Rotation = NumberRange.new(-180, 180)
	wheelDust.RotSpeed = NumberRange.new(-60, 60)
	wheelDust.Rate = 0
	wheelDust.Lifetime = NumberRange.new(0.40, 0.72)
	wheelDust.Speed = NumberRange.new(4.5 * sc, 9.5 * sc)
	wheelDust.SpreadAngle = Vector2.new(38, 22)
	wheelDust.Drag = 2.4
	wheelDust.LightEmission = 0
	wheelDust.LightInfluence = 0.85
	wheelDust.Color = ColorSequence.new(C_DUST_ROAD)
	wheelDust.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.42 * sc),
		NumberSequenceKeypoint.new(0.5, 0.92 * sc),
		NumberSequenceKeypoint.new(1, 1.35 * sc),
	})
	wheelDust.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.65),
		NumberSequenceKeypoint.new(0.25, 0.42),
		NumberSequenceKeypoint.new(1, 1),
	})
	wheelDust.Enabled = false
	wheelDust.Parent = wakeAtt

	-- 2. Dual Rear Exhaust Pipes (world X=±0.42, Y=0.88 -> dy=-0.44, Z=+4.92)
	local exhaustRig = Instance.new("Part")
	exhaustRig.Name = "BoostExhaustCenterVFX"
	exhaustRig.Size = Vector3.new(1.12 * sc, 0.34 * sc, 0.22 * sc)
	exhaustRig.CFrame = base.CFrame * CFrame.new(0, -0.44 * sc, 4.92 * sc)
	exhaustRig.Transparency = 1
	exhaustRig.Anchored = true
	exhaustRig.CanCollide = false
	exhaustRig.CanQuery = false
	exhaustRig.CanTouch = false
	exhaustRig.Massless = true
	exhaustRig.CastShadow = false
	exhaustRig:SetAttribute("BaseTransparency", 1)
	exhaustRig.Parent = mChassis

	-- Subtle idle exhaust smoke -> stronger on accel -> short bursts at high speed!
	local exhaustSmoke = Instance.new("ParticleEmitter")
	exhaustSmoke.Name = "NOSBoostSmoke"
	exhaustSmoke.Texture = TEX_NOS_SMOKE
	exhaustSmoke.EmissionDirection = Enum.NormalId.Back
	exhaustSmoke.Orientation = Enum.ParticleOrientation.FacingCamera
	exhaustSmoke.Rotation = NumberRange.new(-180, 180)
	exhaustSmoke.Rate = if lowVFX then 3 else 7
	exhaustSmoke:SetAttribute("BoostRate", 20)
	exhaustSmoke.Lifetime = NumberRange.new(0.32, 0.56)
	exhaustSmoke.Speed = NumberRange.new(2.2 * sc, 4.5 * sc)
	exhaustSmoke.SpreadAngle = Vector2.new(14, 12)
	exhaustSmoke.Drag = 2.6
	exhaustSmoke.LightEmission = 0
	exhaustSmoke.LightInfluence = 0.85
	exhaustSmoke.Color = ColorSequence.new(C_SMOKE)
	exhaustSmoke.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.28 * sc),
		NumberSequenceKeypoint.new(1, 0.82 * sc),
	})
	exhaustSmoke.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.68),
		NumberSequenceKeypoint.new(0.3, 0.48),
		NumberSequenceKeypoint.new(1, 1),
	})
	exhaustSmoke.Enabled = not lowVFX
	exhaustSmoke.Parent = exhaustRig

	-- Brief crisp exhaust flame ONLY during supported Rally Boost!
	local exhaustFlame = Instance.new("ParticleEmitter")
	exhaustFlame.Name = "NOSBoostFlame"
	exhaustFlame.Texture = TEX_NOS_FLAME_FLIP
	exhaustFlame.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4
	exhaustFlame.FlipbookMode = Enum.ParticleFlipbookMode.OneShot
	exhaustFlame.FlipbookFramerate = NumberRange.new(1, 1)
	exhaustFlame.EmissionDirection = Enum.NormalId.Back
	exhaustFlame.Orientation = Enum.ParticleOrientation.VelocityParallel
	exhaustFlame.Rotation = NumberRange.new(-90, -90)
	exhaustFlame.LockedToPart = true
	exhaustFlame.Rate = 0
	exhaustFlame:SetAttribute("BoostRate", 24)
	exhaustFlame.Lifetime = NumberRange.new(0.14, 0.22)
	exhaustFlame.Speed = NumberRange.new(7 * sc, 11 * sc)
	exhaustFlame.SpreadAngle = Vector2.new(8, 8)
	exhaustFlame.LightEmission = 0.95
	exhaustFlame.LightInfluence = 0
	exhaustFlame.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, C_WHITE),
		ColorSequenceKeypoint.new(0.35, C_BLUE),
		ColorSequenceKeypoint.new(0.75, C_FLAME_HOT),
		ColorSequenceKeypoint.new(1, C_FLAME_ORANGE),
	})
	exhaustFlame.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.28 * sc),
		NumberSequenceKeypoint.new(0.5, 0.48 * sc),
		NumberSequenceKeypoint.new(1, 0.12 * sc),
	})
	exhaustFlame.Squash = NumberSequence.new(0.2, 1.3)
	exhaustFlame.Transparency = NumberSequence.new(0.05, 1)
	exhaustFlame.Enabled = false
	exhaustFlame.Parent = exhaustRig

	-- Optional Subtle Blue Aerodynamic Speed Streaks at High Speed & Rally Boost
	local speedStreaks = Instance.new("ParticleEmitter")
	speedStreaks.Name = "HighSpeedStreaks"
	speedStreaks.Texture = TEX_CORE_GLOW
	speedStreaks.Orientation = Enum.ParticleOrientation.VelocityParallel
	speedStreaks.Squash = NumberSequence.new(1.25)
	speedStreaks.EmissionDirection = Enum.NormalId.Back
	speedStreaks.Rate = 0
	speedStreaks.Lifetime = NumberRange.new(0.16, 0.30)
	speedStreaks.Speed = NumberRange.new(14 * sc, 24 * sc)
	speedStreaks.SpreadAngle = Vector2.new(16, 10)
	speedStreaks.LightEmission = 0.92
	speedStreaks.LightInfluence = 0
	speedStreaks.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, C_WHITE),
		ColorSequenceKeypoint.new(0.45, C_LIGHT_BLUE),
		ColorSequenceKeypoint.new(1, C_BLUE),
	})
	speedStreaks.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.18 * sc),
		NumberSequenceKeypoint.new(1, 0),
	})
	speedStreaks.Transparency = NumberSequence.new(0.22, 1)
	speedStreaks.Enabled = false
	speedStreaks.Parent = exhaustRig

	-- Small Sporty Exhaust Pop / Acceleration Burst on Rally Boost (NO large magical shockwaves!)
	local boostBurst = Instance.new("ParticleEmitter")
	boostBurst.Name = "BoostEnergyBurst"
	boostBurst.Texture = TEX_CORE_GLOW
	boostBurst.EmissionDirection = Enum.NormalId.Back
	boostBurst.Rate = 0
	boostBurst.Lifetime = NumberRange.new(0.18, 0.34)
	boostBurst.Speed = NumberRange.new(10 * sc, 20 * sc)
	boostBurst.SpreadAngle = Vector2.new(28, 22)
	boostBurst.Drag = 3.2
	boostBurst.LightEmission = 0.92
	boostBurst.LightInfluence = 0
	boostBurst.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, C_WHITE),
		ColorSequenceKeypoint.new(0.5, C_BLUE),
		ColorSequenceKeypoint.new(1, C_FLAME_ORANGE),
	})
	boostBurst.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.45 * sc),
		NumberSequenceKeypoint.new(1, 0),
	})
	boostBurst.Transparency = NumberSequence.new(0.12, 1)
	boostBurst.Parent = exhaustRig

	-- Strictly ONLY 1 PointLight total (peak mobile performance for high-usage Rare tier!): Front Rally Headlight Beam!
	local headAtt = makeAtt(base, "HeadlightBeamAtt", Vector3.new(0, 0.46 * sc, -4.96 * sc))
	local headLight = Instance.new("PointLight")
	headLight.Name = "DragonEyeLight"
	headLight.Color = Color3.fromRGB(224, 246, 255)
	headLight.Range = 14 * sc
	headLight.Brightness = if lowVFX then 0 else 1.5
	headLight.Shadows = false
	headLight.Parent = headAtt

	-- Brief Subtle Blue Speed Trails behind rear corners (ONLY active at High-Speed & Rally Boost, never while stationary!)
	for _, side in { -1, 1 } do
		local tag = if side < 0 then "L" else "R"
		local wPos = Vector3.new(side * 2.02 * sc, 2.46 * sc, 4.42 * sc)
		local wt0 = makeAtt(base, "WingTrailA" .. tag, wPos)
		local wt1 = makeAtt(base, "WingTrailB" .. tag, wPos + Vector3.new(0, 0.16 * sc, 0))
		local wTrail = Instance.new("Trail")
		wTrail.Name = "WingTrail" .. tag
		wTrail.Attachment0 = wt0
		wTrail.Attachment1 = wt1
		wTrail.Texture = TEX_ENERGY_TRAIL
		wTrail.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, C_WHITE),
			ColorSequenceKeypoint.new(0.45, C_LIGHT_BLUE),
			ColorSequenceKeypoint.new(1, C_BLUE),
		})
		wTrail.Lifetime = 0.28
		wTrail.LightEmission = 0.88
		wTrail.Transparency = NumberSequence.new(0.32, 1)
		wTrail.Enabled = false
		wTrail.Parent = base
	end

	-- 3. Sporty Off-Road Rally Audio Suite routed strictly through SoundService.SFXGroup (authorized SoundConfig IDs)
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

	-- Punchy turbo-rally boxer EQ (grounded mechanical tone, crisp braking & exhaust pop!)
	local idleSnd = makeSound("EngineIdle", sndCfg.EngineIdle, true, 0.0, 0.80, 68)
	local idleEq = Instance.new("EqualizerSoundEffect")
	idleEq.LowGain = 3
	idleEq.MidGain = 3
	idleEq.HighGain = -4
	idleEq.Parent = idleSnd

	local driveSnd = makeSound("EngineDrive", sndCfg.EngineDrive, true, 0.0, 0.84, 88)
	local driveEq = Instance.new("EqualizerSoundEffect")
	driveEq.LowGain = 3
	driveEq.MidGain = 5
	driveEq.HighGain = -2
	driveEq.Parent = driveSnd

	local boostBurnSnd = makeSound("BoostBurn", sndCfg.BoostBurn, true, 0.0, 1.04, 100)
	local boostBurnEq = Instance.new("EqualizerSoundEffect")
	boostBurnEq.LowGain = 2
	boostBurnEq.MidGain = 4
	boostBurnEq.HighGain = -2
	boostBurnEq.Parent = boostBurnSnd

	makeSound("Brake", sndCfg.Brake, false, 0.34, 1.18, 65)
	makeSound("Boost", sndCfg.Boost, false, 0.58, 1.08, 90)
	makeSound("Summon", sndCfg.Summon, false, 0.46, 1.04, 80)
	makeSound("Despawn", sndCfg.Despawn, false, 0.40, 0.96, 80)

	model:SetAttribute("BoostDuration", def.boostDuration or 0.65)
end

function Builder.Build(def: any, scaleFactor: number?, opts: BuildOptions?): Model
	local sc = scaleFactor or 1.0
	local forViewport = (opts ~= nil and opts.forViewport == true) or (sc < 0.6)
	local lowVFX = (opts ~= nil and opts.lowVFX == true)

	local model = getOrBuildTemplate():Clone()
	model.Name = def.id or "RallySport"

	if math.abs(sc - 1.0) > 0.001 then
		model:ScaleTo(sc)
	end

	local baseWheelR = tonumber(model:GetAttribute("BaseWheelRadius")) or 1.18
	local baseMinY = tonumber(model:GetAttribute("ExactMinWheelY")) or 0
	model:SetAttribute("VehicleStyle", "RallySport")
	model:SetAttribute("VehicleRarity", "Rare")
	model:SetAttribute("VehicleScale", sc)
	model:SetAttribute("WheelRadius", baseWheelR * sc)
	model:SetAttribute("ExactMinWheelY", baseMinY * sc)
	model:SetAttribute("SeatHeightOffset", 1.38 * sc)
	model:SetAttribute("SeatOffsetZ", -0.18 * sc)
	model:SetAttribute("SeatHipBonusR15", 0.04)
	model:SetAttribute("SeatHipR6", 0.62)

	local cfgFolder = Instance.new("Folder")
	cfgFolder.Name = "VehicleConfig"
	cfgFolder:SetAttribute("Id", def.id or "RallySport")
	cfgFolder:SetAttribute("Rarity", "Rare")
	cfgFolder:SetAttribute("WheelRadius", baseWheelR * sc)
	cfgFolder:SetAttribute("HighSpeedThreshold", 38)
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
