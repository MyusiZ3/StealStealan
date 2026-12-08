--!strict
-- CustomBlenderVehicleFactory.luau
-- Shared factory module for stylized Blender voxel vehicles using BlenderDragonBuilder.BuildFromGeometry.
-- Handles server-side template prebuilding, client replication wait, scaling, grounded seat calibration,
-- optional motorcycle flag, wheel dust / speed trail VFX, headlight, and SoundGroup-routed SFX.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")

local SoundConfig = require(ReplicatedStorage.Config.SoundConfig)
local Decoder = require(script.Parent.DragonBlender.BlenderDragonBuilder)

local CustomBlenderVehicleFactory = {}

export type BuildOptions = {
	forViewport: boolean?,
	lowVFX: boolean?,
}

export type VehicleSpec = {
	modelStyle: string,
	templateName: string,
	readyAttr: string,
	rarity: string,
	geometryModule: ModuleScript,
	isMotorcycle: boolean?,
	seatHeightOffset: number,
	seatOffsetZ: number,
	seatHipBonusR15: number,
	seatHipR6: number,
	trailColor: Color3,
	lightColor: Color3,
	exhaustY: number,
	exhaustZ: number,
	exhaustSpreadX: number?,
	idleSpeed: number,
	driveSpeed: number,
	eqLow: number,
	eqMid: number,
	eqHigh: number,
	highSpeedThreshold: number?,
	maxSteerDeg: number?,
}

local TEX_CORE_GLOW = "rbxassetid://1360388830"
local TEX_ENERGY_TRAIL = "rbxassetid://80274190343663"
local TEX_NOS_SMOKE = "rbxassetid://17087884204"
local C_DUST_ROAD = Color3.fromRGB(186, 184, 178)

local function makeAtt(parent: BasePart, name: string, pos: Vector3): Attachment
	local a = Instance.new("Attachment")
	a.Name = name
	a.Position = pos
	a.Parent = parent
	return a
end

local function attachRuntimeVFXAndSounds(model: Model, def: any, spec: VehicleSpec, sc: number, lowVFX: boolean)
	local base = model.PrimaryPart
	if not base then
		return
	end

	-- 1. Terrain-Based Wheel Dust (controlled dynamically at drive speed by PrimordialVehicleController)
	local wakeAtt = makeAtt(base, "RearWakeAttachment", Vector3.new(0, -1.02 * sc, (spec.exhaustZ - 0.9) * sc))
	local wheelDust = Instance.new("ParticleEmitter")
	wheelDust.Name = "DriveGroundParticles"
	wheelDust.Texture = TEX_NOS_SMOKE
	wheelDust.EmissionDirection = Enum.NormalId.Back
	wheelDust.Orientation = Enum.ParticleOrientation.FacingCamera
	wheelDust.Rotation = NumberRange.new(-180, 180)
	wheelDust.RotSpeed = NumberRange.new(-60, 60)
	wheelDust.Rate = 0
	wheelDust.Lifetime = NumberRange.new(0.38, 0.68)
	wheelDust.Speed = NumberRange.new(4.2 * sc, 9.0 * sc)
	wheelDust.SpreadAngle = Vector2.new(34, 20)
	wheelDust.Drag = 2.4
	wheelDust.LightEmission = 0
	wheelDust.LightInfluence = 0.85
	wheelDust.Color = ColorSequence.new(C_DUST_ROAD)
	wheelDust.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.36 * sc),
		NumberSequenceKeypoint.new(0.5, 0.78 * sc),
		NumberSequenceKeypoint.new(1, 1.15 * sc),
	})
	wheelDust.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.68),
		NumberSequenceKeypoint.new(0.25, 0.45),
		NumberSequenceKeypoint.new(1, 1),
	})
	wheelDust.Enabled = false
	wheelDust.Parent = wakeAtt

	-- 2. Subtle Front Headlight + High-Speed Rear Trails
	local headAtt = makeAtt(base, "HeadlightAttachment", Vector3.new(0, 0.55 * sc, -spec.exhaustZ * sc))
	local headLight = Instance.new("PointLight")
	headLight.Name = "DragonEyeLight"
	headLight.Color = spec.lightColor
	headLight.Range = 13 * sc
	headLight.Brightness = if lowVFX then 0 else 1.35
	headLight.Shadows = false
	headLight.Parent = headAtt

	local spread = spec.exhaustSpreadX or 1.45
	local sides: { number } = if spec.isMotorcycle then { 0 } else { -1, 1 }
	for _, side in ipairs(sides) do
		local tag = if side < 0 then "L" elseif side > 0 then "R" else "C"
		local wPos = Vector3.new(side * spread * sc, spec.exhaustY * sc, spec.exhaustZ * sc)
		local wt0 = makeAtt(base, "WingTrailA" .. tag, wPos)
		local wt1 = makeAtt(base, "WingTrailB" .. tag, wPos + Vector3.new(0, 0.14 * sc, 0))
		local wTrail = Instance.new("Trail")
		wTrail.Name = "WingTrail" .. tag
		wTrail.Attachment0 = wt0
		wTrail.Attachment1 = wt1
		wTrail.Texture = TEX_ENERGY_TRAIL
		wTrail.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)),
			ColorSequenceKeypoint.new(0.45, spec.trailColor),
			ColorSequenceKeypoint.new(1, spec.lightColor),
		})
		wTrail.Lifetime = 0.24
		wTrail.LightEmission = 0.85
		wTrail.Transparency = NumberSequence.new(0.38, 1)
		wTrail.Enabled = false
		wTrail.Parent = base
	end

	-- Optional subtle exhaust glow halo on tail
	local exPart = Instance.new("Part")
	exPart.Name = "BoostExhaustCenterVFX"
	exPart.Size = Vector3.new(0.8 * sc, 0.28 * sc, 0.2 * sc)
	exPart.CFrame = base.CFrame * CFrame.new(0, (spec.exhaustY - 1.32) * sc, spec.exhaustZ * sc)
	exPart.Transparency = 1
	exPart.Anchored = true
	exPart.CanCollide = false
	exPart.CanQuery = false
	exPart.CanTouch = false
	exPart.Massless = true
	exPart.CastShadow = false
	exPart:SetAttribute("BaseTransparency", 1)
	exPart.Parent = model:FindFirstChild("Chassis") or model

	local glowAtt = makeAtt(exPart, "ExhaustGlow", Vector3.new(0, 0, 0))
	local glowP = Instance.new("ParticleEmitter")
	glowP.Name = "TailEmberGlow"
	glowP.Texture = TEX_CORE_GLOW
	glowP.Color = ColorSequence.new(spec.trailColor)
	glowP.Rate = 0
	glowP.Lifetime = NumberRange.new(0.18, 0.28)
	glowP.Speed = NumberRange.new(2 * sc, 4 * sc)
	glowP.LightEmission = 0.8
	glowP.Size = NumberSequence.new(0.4 * sc, 0.1 * sc)
	glowP.Transparency = NumberSequence.new(0.4, 1)
	glowP.Enabled = false
	glowP.Parent = glowAtt

	-- 3. SoundGroup-routed Audio Suite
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

	local function attachEQ(s: Sound, low: number, mid: number, high: number)
		local eq = Instance.new("EqualizerSoundEffect")
		eq.LowGain = low
		eq.MidGain = mid
		eq.HighGain = high
		eq.Parent = s
	end

	local idleSnd = makeSound("EngineIdle", sndCfg.EngineIdle, true, 0.0, spec.idleSpeed, 64)
	attachEQ(idleSnd, spec.eqLow, spec.eqMid, spec.eqHigh)

	local driveSnd = makeSound("EngineDrive", sndCfg.EngineDrive, true, 0.0, spec.driveSpeed, 84)
	attachEQ(driveSnd, spec.eqLow, spec.eqMid + 2, spec.eqHigh + 1)

	local boostBurnSnd = makeSound("BoostBurn", sndCfg.BoostBurn, true, 0.0, 1.0, 96)
	attachEQ(boostBurnSnd, spec.eqLow, spec.eqMid, spec.eqHigh)

	makeSound("Brake", sndCfg.Brake, false, 0.30, 1.15, 60)
	makeSound("Boost", sndCfg.Boost, false, 0.50, 1.05, 84)
	makeSound("Summon", sndCfg.Summon, false, 0.42, 1.04, 72)
	makeSound("Despawn", sndCfg.Despawn, false, 0.36, 0.96, 72)

	model:SetAttribute("BoostDuration", def.boostDuration or 0.55)
end

function CustomBlenderVehicleFactory.NewBuilder(spec: VehicleSpec)
	local Builder = {}
	local localCachedTemplate: Model? = nil
	local localBuildFailed = false
	local isBuildingLocal = false

	local function buildRaw(): Model
		local model = Decoder.BuildFromGeometry(spec.geometryModule)
		model.Name = spec.templateName
		model:SetAttribute("VehicleStyle", spec.modelStyle)
		model:SetAttribute("VehicleRarity", spec.rarity)
		model:SetAttribute("IsBlenderMesh", true)
		if spec.isMotorcycle then
			model:SetAttribute("IsMotorcycle", true)
		end
		model:SetAttribute("SeatHeightOffset", spec.seatHeightOffset)
		model:SetAttribute("SeatOffsetZ", spec.seatOffsetZ)
		model:SetAttribute("SeatHipBonusR15", spec.seatHipBonusR15)
		model:SetAttribute("SeatHipR6", spec.seatHipR6)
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

		local existing = prefabs:FindFirstChild(spec.templateName)
		if existing then
			if existing:IsA("Model") and existing:GetAttribute("BuiltInLiveSession") == true then
				ReplicatedStorage:SetAttribute(spec.readyAttr, true)
				return existing
			end
			existing:Destroy()
		end

		local ok, result = pcall(buildRaw)
		if ok and typeof(result) == "Instance" and result:IsA("Model") then
			result:SetAttribute("BuiltInLiveSession", true)
			result.Parent = prefabs
			localCachedTemplate = result
			ReplicatedStorage:SetAttribute(spec.readyAttr, true)
			return result
		else
			warn("[" .. spec.modelStyle .. "Builder] PrebuildServerTemplate failed:", result)
			ReplicatedStorage:SetAttribute(spec.readyAttr, false)
			return nil
		end
	end

	local function findLiveReplicatedTemplate(): Model?
		local prefabs = ReplicatedStorage:FindFirstChild("Prefabs")
		local replicated = if prefabs then prefabs:FindFirstChild(spec.templateName) else nil
		if replicated and replicated:IsA("Model") and replicated:GetAttribute("BuiltInLiveSession") == true then
			return replicated
		end
		return nil
	end

	function Builder.IsViewportReady(): boolean
		return findLiveReplicatedTemplate() ~= nil or localCachedTemplate ~= nil
	end

	local function getOrBuildTemplate(): Model
		local liveTpl = findLiveReplicatedTemplate()
		if liveTpl then
			return liveTpl
		end

		if RunService:IsRunning() and RunService:IsClient() then
			if ReplicatedStorage:GetAttribute(spec.readyAttr) == nil then
				local deadline = os.clock() + 6.0
				while os.clock() < deadline do
					local r = findLiveReplicatedTemplate()
					if r then
						return r
					end
					if ReplicatedStorage:GetAttribute(spec.readyAttr) ~= nil then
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
				error("[" .. spec.modelStyle .. "Builder] Local template build failed")
			end
		end

		isBuildingLocal = true
		local ok, result = pcall(buildRaw)
		isBuildingLocal = false
		if ok and typeof(result) == "Instance" and result:IsA("Model") then
			localCachedTemplate = result
			return result
		else
			localBuildFailed = true
			error("[" .. spec.modelStyle .. "Builder] Build failed: " .. tostring(result))
		end
	end

	function Builder.Build(def: any, scaleFactor: number?, opts: BuildOptions?): Model
		local sc = scaleFactor or 1.0
		local forViewport = (opts ~= nil and opts.forViewport == true) or (sc < 0.6)
		local lowVFX = (opts ~= nil and opts.lowVFX == true)

		local model = getOrBuildTemplate():Clone()
		model.Name = def.id or spec.modelStyle

		if math.abs(sc - 1.0) > 0.001 then
			model:ScaleTo(sc)
		end

		local baseWheelR = tonumber(model:GetAttribute("BaseWheelRadius")) or 1.15
		local baseMinY = tonumber(model:GetAttribute("ExactMinWheelY")) or 0
		model:SetAttribute("VehicleStyle", spec.modelStyle)
		model:SetAttribute("VehicleRarity", spec.rarity)
		model:SetAttribute("VehicleScale", sc)
		model:SetAttribute("WheelRadius", baseWheelR * sc)
		model:SetAttribute("ExactMinWheelY", baseMinY * sc)
		if spec.isMotorcycle then
			model:SetAttribute("IsMotorcycle", true)
		end
		model:SetAttribute("SeatHeightOffset", spec.seatHeightOffset * sc)
		model:SetAttribute("SeatOffsetZ", spec.seatOffsetZ * sc)
		model:SetAttribute("SeatHipBonusR15", spec.seatHipBonusR15)
		model:SetAttribute("SeatHipR6", spec.seatHipR6)

		local cfgFolder = Instance.new("Folder")
		cfgFolder.Name = "VehicleConfig"
		cfgFolder:SetAttribute("Id", def.id or spec.modelStyle)
		cfgFolder:SetAttribute("Rarity", spec.rarity)
		cfgFolder:SetAttribute("WheelRadius", baseWheelR * sc)
		cfgFolder:SetAttribute("HighSpeedThreshold", spec.highSpeedThreshold or 34)
		cfgFolder:SetAttribute("MaxSteerDeg", spec.maxSteerDeg or 28)
		cfgFolder.Parent = model

		if not forViewport then
			attachRuntimeVFXAndSounds(model, def, spec, sc, lowVFX)
		end

		local rp = model.PrimaryPart
		if rp then
			rp.PivotOffset = CFrame.new(0, (baseMinY * sc) - rp.Position.Y, 0)
		end

		return model
	end

	return Builder
end

return CustomBlenderVehicleFactory
