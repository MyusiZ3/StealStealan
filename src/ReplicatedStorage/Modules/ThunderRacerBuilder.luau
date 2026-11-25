--!strict
-- ThunderRacerBuilder.luau
-- Builds the Blender-sculpted Legendary Tier Electric Muscle Car ("Thunder Racer") with live-session server prebuilding,
-- chunky voxel wheels with rotating cyan lightning emblems, 3 sequential hood electrical engine coils + spinning rotor,
-- active mechanical rear aero spoiler, short controlled electric hood coil arcs, 4-slit rear electrical energy vents,
-- biome-reactive terrain particles, and crisp electric muscle-car SFX routed through SoundService.SFXGroup.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")

local SoundConfig = require(ReplicatedStorage.Config.SoundConfig)
local Decoder = require(script.Parent.DragonBlender.BlenderDragonBuilder)
local geometry = script.Parent:WaitForChild("ThunderRacerGeometry") :: ModuleScript

local Builder = {}

export type BuildOptions = {
	forViewport: boolean?,
	lowVFX: boolean?,
}

local TEMPLATE_NAME = "ThunderRacerTemplate"
local READY_ATTR = "ThunderRacerReady"

local TEX_CORE_GLOW = "rbxassetid://1360388830"
local TEX_SPARK_STAR = "rbxassetid://14032952906"
local TEX_LIGHTNING_BEAM = "rbxassetid://136218893343214"
local TEX_ENERGY_TRAIL = "rbxassetid://80274190343663"

local C_WHITE_CYAN = Color3.fromRGB(224, 252, 255)
local C_CYAN = Color3.fromRGB(42, 238, 255)
local C_BLUE = Color3.fromRGB(34, 134, 255)
local C_YELLOW = Color3.fromRGB(255, 218, 26)
local C_GOLD = Color3.fromRGB(246, 178, 18)

local localCachedTemplate: Model? = nil
local localBuildFailed = false
local isBuildingLocal = false

local function buildRawThunder(): Model
	local model = Decoder.BuildFromGeometry(geometry)
	model.Name = TEMPLATE_NAME
	model:SetAttribute("VehicleStyle", "ThunderRacer")
	model:SetAttribute("VehicleRarity", "Legendary")
	model:SetAttribute("IsBlenderMesh", true)
	model:SetAttribute("SeatHeightOffset", 1.50)
	model:SetAttribute("SeatOffsetZ", -0.34)
	model:SetAttribute("SeatHipBonusR15", 0.08)
	model:SetAttribute("SeatHipR6", 0.68)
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

	local ok, result = pcall(buildRawThunder)
	if ok and typeof(result) == "Instance" and result:IsA("Model") then
		result:SetAttribute("BuiltInLiveSession", true)
		result.Parent = prefabs
		localCachedTemplate = result
		ReplicatedStorage:SetAttribute(READY_ATTR, true)
		return result
	else
		warn("[ThunderRacerBuilder] PrebuildServerTemplate failed:", result)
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
			error("[ThunderRacerBuilder] Local template build failed")
		end
	end

	isBuildingLocal = true
	local ok, result = pcall(buildRawThunder)
	isBuildingLocal = false
	if ok and typeof(result) == "Instance" and result:IsA("Model") then
		localCachedTemplate = result
		return result
	else
		localBuildFailed = true
		error("[ThunderRacerBuilder] Build failed: " .. tostring(result))
	end
end

local function makeAtt(parent: BasePart, name: string, pos: Vector3): Attachment
	local a = Instance.new("Attachment")
	a.Name = name
	a.Position = pos
	a.Parent = parent
	return a
end

local function makeSparks(parent: Instance, name: string, colA: Color3, colB: Color3, sc: number, rate: number): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Name = name
	e.Texture = TEX_SPARK_STAR
	e.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, C_WHITE_CYAN),
		ColorSequenceKeypoint.new(0.45, colA),
		ColorSequenceKeypoint.new(1, colB),
	})
	e.Rate = rate
	e.Speed = NumberRange.new(1.2 * sc, 3.2 * sc)
	e.Lifetime = NumberRange.new(0.32, 0.72)
	e.Rotation = NumberRange.new(-90, 90)
	e.RotSpeed = NumberRange.new(-90, 90)
	e.SpreadAngle = Vector2.new(36, 36)
	e.LightEmission = 0.96
	e.LightInfluence = 0
	e.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.14 * sc),
		NumberSequenceKeypoint.new(0.4, 0.24 * sc),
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

	-- RootPart sits at world Y = 1.32*sc; all attachment offsets are relative to RootPart.
	-- 1. Minimal Legendary Idle Ground Electric Sparks (deliberately cleaner/lighter than Mythic/Cosmic+!)
	local groundAtt = makeAtt(base, "IdleAuraAttachment", Vector3.new(0, -1.24 * sc, 0))
	local idleMotes = makeSparks(groundAtt, "IdleCosmicMotes", C_CYAN, C_YELLOW, sc, if lowVFX then 2 else 7)
	idleMotes.EmissionDirection = Enum.NormalId.Top
	idleMotes.Shape = Enum.ParticleEmitterShape.Cylinder
	idleMotes.ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward
	idleMotes.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
	idleMotes.Drag = 1.5

	-- 2. Exposed Hood Engine Coils (world Y=2.76 -> dy=+1.44, Z=-3.26) — Controlled Electric Sparks & 2 Short Coil Arcs!
	local engineAtt = makeAtt(base, "EngineDeckAttachment", Vector3.new(0, 1.44 * sc, -3.26 * sc))
	local coilSparks = makeSparks(engineAtt, "HaloOrbitParticles", C_CYAN, C_BLUE, sc, if lowVFX then 2 else 7)
	coilSparks.EmissionDirection = Enum.NormalId.Top
	coilSparks.SpreadAngle = Vector2.new(52, 52)
	coilSparks.Speed = NumberRange.new(1.5 * sc, 3.8 * sc)

	-- Two short controlled electrical Beam arcs bridging tightly across the 3 exposed hood coils!
	for _, side in { -1, 1 } do
		local tag = if side < 0 then "L" else "R"
		local a0 = makeAtt(base, "CoilArcA" .. tag, Vector3.new(side * 0.54 * sc, 1.50 * sc, -3.86 * sc))
		local a1 = makeAtt(base, "CoilArcB" .. tag, Vector3.new(side * 0.54 * sc, 1.50 * sc, -2.66 * sc))
		local bm = Instance.new("Beam")
		bm.Name = "RearArc" .. tag
		bm.Attachment0 = a0
		bm.Attachment1 = a1
		bm.Texture = TEX_LIGHTNING_BEAM
		bm.TextureMode = Enum.TextureMode.Stretch
		bm.TextureSpeed = 3.2
		bm.LightEmission = 1
		bm.LightInfluence = 0
		bm.FaceCamera = true
		bm.Segments = 8
		bm.Width0 = 0.14 * sc
		bm.Width1 = 0.14 * sc
		bm.CurveSize0 = 0.16 * sc
		bm.CurveSize1 = -0.16 * sc
		bm.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, C_WHITE_CYAN),
			ColorSequenceKeypoint.new(0.5, C_CYAN),
			ColorSequenceKeypoint.new(1, C_BLUE),
		})
		bm.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.25),
			NumberSequenceKeypoint.new(0.5, 0.05),
			NumberSequenceKeypoint.new(1, 0.25),
		})
		bm.Enabled = not lowVFX
		bm.Parent = base
	end

	-- 3. Flowing Side Door Electric Channel Sparks (activates while driving)
	local flowAtt = makeAtt(base, "ChassisFlowAttachment", Vector3.new(0, 0.20 * sc, -1.35 * sc))
	local chassisFlow = makeSparks(flowAtt, "ChassisFlowEnergy", C_CYAN, C_YELLOW, sc, 7)
	chassisFlow.EmissionDirection = Enum.NormalId.Back
	chassisFlow.Speed = NumberRange.new(7 * sc, 14 * sc)
	chassisFlow.SpreadAngle = Vector2.new(24, 14)
	chassisFlow.Enabled = false

	-- 4. Biome-Reactive Wheel Contact Sparks / Dust / Sand / Snow / Mud (zero-cost cosmetic!)
	local wakeAtt = makeAtt(base, "RearWakeAttachment", Vector3.new(0, -1.04 * sc, 3.45 * sc))
	local terrainSparks = makeSparks(wakeAtt, "DriveGroundParticles", C_CYAN, C_YELLOW, sc, 0)
	terrainSparks.EmissionDirection = Enum.NormalId.Back
	terrainSparks.Speed = NumberRange.new(5 * sc, 11 * sc)
	terrainSparks.SpreadAngle = Vector2.new(36, 22)
	terrainSparks.Enabled = false

	-- 5. Rear 4-Slit Electrical Energy Vent Exhaust (world Y=1.22 -> dy=-0.10, Z=+5.54)
	local rearRig = Instance.new("Part")
	rearRig.Name = "BoostExhaustCenterVFX"
	rearRig.Size = Vector3.new(2.10 * sc, 0.62 * sc, 0.28 * sc)
	rearRig.CFrame = base.CFrame * CFrame.new(0, -0.10 * sc, 5.56 * sc)
	rearRig.Transparency = 1
	rearRig.Anchored = true
	rearRig.CanCollide = false
	rearRig.CanQuery = false
	rearRig.CanTouch = false
	rearRig.Massless = true
	rearRig.CastShadow = false
	rearRig:SetAttribute("BaseTransparency", 1)
	rearRig.Parent = mChassis

	-- Adaptive rear electric plasma vent discharge (light in Drive -> bright in High-Speed -> Thunder Overdrive surge!)
	local ventPlasma = Instance.new("ParticleEmitter")
	ventPlasma.Name = "NOSBoostFlame"
	ventPlasma.Texture = TEX_CORE_GLOW
	ventPlasma.EmissionDirection = Enum.NormalId.Back
	ventPlasma.Orientation = Enum.ParticleOrientation.VelocityParallel
	ventPlasma.LockedToPart = true
	ventPlasma.Rate = 0
	ventPlasma:SetAttribute("BoostRate", 34)
	ventPlasma.Lifetime = NumberRange.new(0.16, 0.26)
	ventPlasma.Speed = NumberRange.new(8 * sc, 14 * sc)
	ventPlasma.SpreadAngle = Vector2.new(10, 8)
	ventPlasma.LightEmission = 1
	ventPlasma.LightInfluence = 0
	ventPlasma.Brightness = 1.4
	ventPlasma.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, C_WHITE_CYAN),
		ColorSequenceKeypoint.new(0.45, C_CYAN),
		ColorSequenceKeypoint.new(1, C_BLUE),
	})
	ventPlasma.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.36 * sc),
		NumberSequenceKeypoint.new(0.5, 0.56 * sc),
		NumberSequenceKeypoint.new(1, 0),
	})
	ventPlasma.Squash = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.2),
		NumberSequenceKeypoint.new(1, 1.4),
	})
	ventPlasma.Transparency = NumberSequence.new(0.06, 1)
	ventPlasma.Enabled = false
	ventPlasma.Parent = rearRig

	-- High-Speed Cyan & Yellow Electric Streaks
	local speedStreaks = Instance.new("ParticleEmitter")
	speedStreaks.Name = "HighSpeedStreaks"
	speedStreaks.Texture = TEX_CORE_GLOW
	speedStreaks.Orientation = Enum.ParticleOrientation.VelocityParallel
	speedStreaks.Squash = NumberSequence.new(1.35)
	speedStreaks.EmissionDirection = Enum.NormalId.Back
	speedStreaks.Rate = 0
	speedStreaks.Lifetime = NumberRange.new(0.20, 0.38)
	speedStreaks.Speed = NumberRange.new(18 * sc, 30 * sc)
	speedStreaks.SpreadAngle = Vector2.new(18, 12)
	speedStreaks.LightEmission = 1
	speedStreaks.LightInfluence = 0
	speedStreaks.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, C_WHITE_CYAN),
		ColorSequenceKeypoint.new(0.45, C_CYAN),
		ColorSequenceKeypoint.new(1, C_YELLOW),
	})
	speedStreaks.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.26 * sc),
		NumberSequenceKeypoint.new(1, 0),
	})
	speedStreaks.Transparency = NumberSequence.new(0.10, 1)
	speedStreaks.Enabled = false
	speedStreaks.Parent = rearRig

	-- Thunder Overdrive Electric Discharge Burst
	local boostBurst = Instance.new("ParticleEmitter")
	boostBurst.Name = "BoostEnergyBurst"
	boostBurst.Texture = TEX_SPARK_STAR
	boostBurst.EmissionDirection = Enum.NormalId.Back
	boostBurst.Rate = 0
	boostBurst.Lifetime = NumberRange.new(0.26, 0.52)
	boostBurst.Speed = NumberRange.new(16 * sc, 30 * sc)
	boostBurst.SpreadAngle = Vector2.new(44, 34)
	boostBurst.Drag = 2.8
	boostBurst.LightEmission = 1
	boostBurst.LightInfluence = 0
	boostBurst.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, C_WHITE_CYAN),
		ColorSequenceKeypoint.new(0.45, C_CYAN),
		ColorSequenceKeypoint.new(1, C_YELLOW),
	})
	boostBurst.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.85 * sc),
		NumberSequenceKeypoint.new(0.5, 0.48 * sc),
		NumberSequenceKeypoint.new(1, 0),
	})
	boostBurst.Transparency = NumberSequence.new(0.05, 1)
	boostBurst.Parent = rearRig

	-- Strictly <= 3 PointLights total for mobile performance: 1 Rear Vent Light + 2 Cyan Headlights (Shadows = false)!
	local boostLight = Instance.new("PointLight")
	boostLight.Name = "BoostExhaustLight"
	boostLight.Color = C_CYAN
	boostLight.Range = 13 * sc
	boostLight.Brightness = if lowVFX then 0 else 0.75
	boostLight.Shadows = false
	boostLight.Parent = rearRig

	for _, side in { -1, 1 } do
		local tag = if side < 0 then "L" else "R"
		local headAtt = makeAtt(base, "Headlight" .. tag, Vector3.new(side * 1.62 * sc, 0.26 * sc, -5.46 * sc))
		local headLight = Instance.new("PointLight")
		headLight.Name = "DragonEyeLight"
		headLight.Color = C_CYAN
		headLight.Range = 12 * sc
		headLight.Brightness = if lowVFX then 0 else 1.85
		headLight.Shadows = false
		headLight.Parent = headAtt
	end

	-- 6. Rear Wheel Electric Cyan-Yellow Trails (world X=±2.38, Y=0.28 -> dy=-1.04, Z=+3.25)
	for _, side in { -1, 1 } do
		local tag = if side < 0 then "L" else "R"
		local wPos = Vector3.new(side * 2.38 * sc, -1.04 * sc, 3.25 * sc)
		local wt0 = makeAtt(base, "WheelTrailA" .. tag, wPos)
		local wt1 = makeAtt(base, "WheelTrailB" .. tag, wPos + Vector3.new(side * 0.28 * sc, 0, 0))
		local wTrail = Instance.new("Trail")
		wTrail.Name = "WheelTrail" .. tag
		wTrail.Attachment0 = wt0
		wTrail.Attachment1 = wt1
		wTrail.Texture = TEX_ENERGY_TRAIL
		wTrail.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, C_WHITE_CYAN),
			ColorSequenceKeypoint.new(0.40, C_CYAN),
			ColorSequenceKeypoint.new(0.75, C_BLUE),
			ColorSequenceKeypoint.new(1, C_GOLD),
		})
		wTrail.Lifetime = 0.42
		wTrail.LightEmission = 0.96
		wTrail.Transparency = NumberSequence.new(0.18, 1)
		wTrail.Enabled = false
		wTrail.Parent = base
	end

	-- 7. Crisp Electric Muscle-Car Audio Suite routed through SoundService.SFXGroup (authorized SoundConfig IDs)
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

	-- Clean electric motor hum + punchy mid-high whine EQ profile (distinct from deep volcanic rumble & cosmic reverb)
	local idleSnd = makeSound("EngineIdle", sndCfg.EngineIdle, true, 0.0, 0.92, 75)
	local idleEq = Instance.new("EqualizerSoundEffect")
	idleEq.LowGain = -2
	idleEq.MidGain = 2
	idleEq.HighGain = 3
	idleEq.Parent = idleSnd

	local driveSnd = makeSound("EngineDrive", sndCfg.EngineDrive, true, 0.0, 0.98, 95)
	local driveEq = Instance.new("EqualizerSoundEffect")
	driveEq.LowGain = 1
	driveEq.MidGain = 3
	driveEq.HighGain = 4
	driveEq.Parent = driveSnd

	local energyHum = makeSound("EnergyHum", sndCfg.EnergyHum, true, 0.0, 1.12, 80)
	local energyEq = Instance.new("EqualizerSoundEffect")
	energyEq.LowGain = -4
	energyEq.MidGain = 2
	energyEq.HighGain = 5
	energyEq.Parent = energyHum

	local boostBurnSnd = makeSound("BoostBurn", sndCfg.BoostBurn, true, 0.0, 1.18, 115)
	local boostBurnEq = Instance.new("EqualizerSoundEffect")
	boostBurnEq.LowGain = 0
	boostBurnEq.MidGain = 3
	boostBurnEq.HighGain = 5
	boostBurnEq.Parent = boostBurnSnd

	makeSound("Brake", sndCfg.Brake, false, 0.34, 1.24, 65)
	makeSound("Boost", sndCfg.Boost, false, 0.68, 1.16, 105)
	makeSound("Summon", sndCfg.Summon, false, 0.56, 1.12, 90)
	makeSound("Despawn", sndCfg.Despawn, false, 0.46, 1.08, 90)

	model:SetAttribute("BoostDuration", def.boostDuration or 0.95)
end

function Builder.Build(def: any, scaleFactor: number?, opts: BuildOptions?): Model
	local sc = scaleFactor or 1.0
	local forViewport = (opts ~= nil and opts.forViewport == true) or (sc < 0.6)
	local lowVFX = (opts ~= nil and opts.lowVFX == true)

	local model = getOrBuildTemplate():Clone()
	model.Name = def.id or "ThunderRacer"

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

	local baseWheelR = tonumber(model:GetAttribute("BaseWheelRadius")) or 1.26
	local baseMinY = tonumber(model:GetAttribute("ExactMinWheelY")) or 0
	model:SetAttribute("VehicleStyle", "ThunderRacer")
	model:SetAttribute("VehicleRarity", "Legendary")
	model:SetAttribute("VehicleScale", sc)
	model:SetAttribute("WheelRadius", baseWheelR * sc)
	model:SetAttribute("ExactMinWheelY", baseMinY * sc)
	model:SetAttribute("SeatHeightOffset", 1.50 * sc)
	model:SetAttribute("SeatOffsetZ", -0.34 * sc)
	model:SetAttribute("SeatHipBonusR15", 0.08)
	model:SetAttribute("SeatHipR6", 0.68)

	local cfgFolder = Instance.new("Folder")
	cfgFolder.Name = "VehicleConfig"
	cfgFolder:SetAttribute("Id", def.id or "ThunderRacer")
	cfgFolder:SetAttribute("Rarity", "Legendary")
	cfgFolder:SetAttribute("WheelRadius", baseWheelR * sc)
	cfgFolder:SetAttribute("HighSpeedThreshold", 52)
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
