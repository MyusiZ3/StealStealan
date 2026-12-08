--!strict
-- PrimordialVehicleController.luau
-- Centralized, single-loop animation, wheel physics-sync, dynamic 4-state VFX,
-- Boost shockwave/FOV, Spawn/Despawn summoning, sound, and LOD culling controller
-- for the Primordial Void Dragon vehicle (supports both local driver & remote players).

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local PrimordialVehicleController = {}

local DIVINE_GOLD = Color3.fromRGB(255, 207, 109)
local DIVINE_ICE = Color3.fromRGB(158, 237, 255)
local COSMIC_CYAN = Color3.fromRGB(48, 242, 255)
local COSMIC_VIOLET = Color3.fromRGB(178, 66, 255)
local INFERNO_ORANGE = Color3.fromRGB(255, 108, 18)
local INFERNO_GOLD = Color3.fromRGB(255, 206, 36)
local INFERNO_RED = Color3.fromRGB(228, 34, 24)
local THUNDER_CYAN = Color3.fromRGB(42, 238, 255)
local THUNDER_BLUE = Color3.fromRGB(36, 134, 255)
local THUNDER_YELLOW = Color3.fromRGB(255, 220, 26)
local CYBER_CYAN = Color3.fromRGB(38, 242, 255)
local CYBER_MAGENTA = Color3.fromRGB(246, 58, 255)
local CYBER_PURPLE = Color3.fromRGB(168, 52, 255)
local RALLY_BLUE = Color3.fromRGB(48, 156, 255)
local C_VIOLET = Color3.fromRGB(132, 42, 235)
local C_MAGENTA = Color3.fromRGB(242, 108, 255)
local C_CORE_WHITE = Color3.fromRGB(255, 238, 255)

local TEX_SIGIL_OUTER = "rbxassetid://16618677089"
local TEX_SPARK_STAR = "rbxassetid://14032952906"

type PartOffsetEntry = {
	part: BasePart,
	relCF: CFrame,
	baseTransparency: number,
	slotIndex: number,
}

type AssemblyGroup = {
	restCF: CFrame, -- relative to model ground pivot (Y=0)
	entries: { PartOffsetEntry },
	wheelSide: number?,
	isFront: boolean?,
	spinMult: number?,
	floatIndex: number?,
	ribbonIndex: number?,
}

export type VehicleHandle = {
	subject: Instance,
	model: Model,
	isLocal: boolean,
	isDivine: boolean,
	isCosmic: boolean,
	isInferno: boolean,
	isThunder: boolean,
	isCyber: boolean,
	isRally: boolean,
	isCrawler: boolean,
	isMotorcycle: boolean,
	isBlenderMesh: boolean,
	wingHingeBlenderZ: boolean,
	scale: number,
	wheelRadius: number,
	highSpeedThreshold: number,
	-- Pre-baked BulkMoveTo buffers (single engine call per frame!)
	allParts: { BasePart },
	targetCFrames: { CFrame },
	chassisGroup: AssemblyGroup,
	wheels: { AssemblyGroup },
	wheelCores: { AssemblyGroup },
	engineCores: { AssemblyGroup },
	engineCoils: { AssemblyGroup },
	engineRotorGroup: AssemblyGroup?,
	rearSpoilerGroup: AssemblyGroup?,
	visorGroup: AssemblyGroup?,
	brakeLightsGroup: AssemblyGroup?,
	reverseLightsGroup: AssemblyGroup?,
	suspensionShocks: { AssemblyGroup },
	haloGroup: AssemblyGroup?,
	vortexGroup: AssemblyGroup?,
	wingLGroup: AssemblyGroup?,
	wingRGroup: AssemblyGroup?,
	floatGroups: { AssemblyGroup },
	sigilGroup: AssemblyGroup?,
	boostRibbonGroups: { AssemblyGroup },
	-- Dynamic visual color groups
	crystalParts: { BasePart },
	wheelCoreParts: { BasePart },
	eyeParts: { BasePart },
	meshPulseParts: { BasePart },
	meshWheelCoreParts: { BasePart },
	engineCoilNeonParts: { { part: BasePart, idx: number } },
	visorNeonParts: { BasePart },
	brakeLightParts: { BasePart },
	reverseLightParts: { BasePart },
	-- Bounded skid-mark ring buffer (RallySport only, max 12 parts, auto-fades & destroyed on despawn!)
	skidPool: { { part: BasePart, bornAt: number } },
	skidCursor: number,
	lastSkidAt: number,
	lastGroundCheckAt: number,
	cachedGroundMat: Enum.Material?,
	-- VFX references
	sigilOuter: ParticleEmitter?,
	sigilInner: ParticleEmitter?,
	idleMotes: ParticleEmitter?,
	vortexSwirl: ParticleEmitter?,
	haloOrbit: ParticleEmitter?,
	mouthVfx: ParticleEmitter?,
	driveSparks: ParticleEmitter?,
	speedStreaks: ParticleEmitter?,
	chassisFlow: ParticleEmitter?,
	boostBurst: ParticleEmitter?,
	nosFlameEmitters: { ParticleEmitter },
	nosSmokeEmitters: { ParticleEmitter },
	eyeEmberEmitters: { ParticleEmitter },
	wheelTrails: { Trail },
	wingTrails: { Trail },
	arcBeams: { Beam },
	haloLight: PointLight?,
	eyeLights: { PointLight },
	boostLight: PointLight?,
	-- Audio references
	idleSound: Sound?,
	driveSound: Sound?,
	energyHum: Sound?,
	boostBurnSound: Sound?,
	brakeSound: Sound?,
	boostSound: Sound?,
	summonSound: Sound?,
	despawnSound: Sound?,
	-- Kinematic animation state
	wheelSpin: number,
	wheelCoreSpin: number,
	engineAngleL: number,
	engineAngleR: number,
	engineRotorAngle: number,
	spoilerPitch: number,
	spoilerLift: number,
	bikeLeanAngle: number,
	lastTerrainBiome: string,
	steerAngle: number,
	haloAngle: number,
	vortexAngle: number,
	sigilAngle: number,
	sigilAlpha: number,
	ribbonAlpha: number,
	boostAudioAlpha: number,
	brakeStopAt: number,
	brakeGlowAlpha: number,
	wingFlare: number,
	smoothSpeed: number,
	prevSpeed: number,
	smoothPitch: number,
	smoothRoll: number,
	smoothHeave: number,
	lastPos: Vector3?,
	lastFlatLook: Vector3,
	lastBrakeAt: number,
	lastBoostSeq: number,
	boostLocalEnd: number,
	spawnAlpha: number,
	spawning: boolean,
	lodTick: number,
	skippedTime: number,
	culled: boolean,
	destroyed: boolean,
}

local activeHandles: { [Instance]: VehicleHandle } = {}
local lowVFXMode = false
local baseDriverFov: number? = nil
local activeFovTween: Tween? = nil
local fovBoostActive = false
local groundRayParams = RaycastParams.new()
groundRayParams.FilterType = Enum.RaycastFilterType.Exclude
groundRayParams.IgnoreWater = true

local MAX_SKID_PARTS = 12
local SKID_LIFETIME = 1.8

local function cleanupSkidPool(h: VehicleHandle)
	for _, entry in ipairs(h.skidPool) do
		if entry.part and entry.part.Parent then
			entry.part:Destroy()
		end
	end
	table.clear(h.skidPool)
	h.skidCursor = 0
end

local function spawnSkidPair(h: VehicleHandle, groundCF: CFrame, now: number)
	local sc = h.scale
	for _, side in { -1, 1 } do
		h.skidCursor = (h.skidCursor % MAX_SKID_PARTS) + 1
		local slot = h.skidPool[h.skidCursor]
		local p: BasePart
		if slot and slot.part and slot.part.Parent then
			p = slot.part
			slot.bornAt = now
		else
			local np = Instance.new("Part")
			np.Name = "RallySkidMark"
			np.Anchored = true
			np.CanCollide = false
			np.CanQuery = false
			np.CanTouch = false
			np.CastShadow = false
			np.Massless = true
			np.Material = Enum.Material.SmoothPlastic
			np.Color = Color3.fromRGB(28, 30, 36)
			np.Size = Vector3.new(0.76 * sc, 0.04 * sc, 1.85 * sc)
			np.Parent = Workspace
			p = np
			h.skidPool[h.skidCursor] = { part = p, bornAt = now }
		end
		p.CFrame = groundCF * CFrame.new(side * 2.08 * sc, 0.03 * sc, 2.78 * sc)
		p.Transparency = 0.42
	end
end

local function updateSkidFades(h: VehicleHandle, now: number)
	for _, entry in ipairs(h.skidPool) do
		if entry.part and entry.part.Parent and entry.part.Transparency < 1 then
			local age = now - entry.bornAt
			if age >= SKID_LIFETIME then
				entry.part.Transparency = 1
			else
				entry.part.Transparency = 0.42 + 0.58 * (age / SKID_LIFETIME)
			end
		end
	end
end

local function collectAssemblyGroup(container: Instance, pivotCF: CFrame, modelPivot: CFrame, outParts: { BasePart }): AssemblyGroup
	local entries: { PartOffsetEntry } = {}
	for _, desc in ipairs(container:GetDescendants()) do
		if desc:IsA("BasePart") then
			local relCF = pivotCF:ToObjectSpace(desc.CFrame)
			local baseTr = tonumber(desc:GetAttribute("BaseTransparency"))
			if baseTr == nil then
				baseTr = desc.Transparency
			end
			table.insert(outParts, desc)
			table.insert(entries, {
				part = desc,
				relCF = relCF,
				baseTransparency = baseTr :: number,
				slotIndex = #outParts,
			})
		end
	end
	return {
		restCF = modelPivot:ToObjectSpace(pivotCF),
		entries = entries,
	}
end

local function spawnGroundMagicBurst(worldPos: Vector3, scale: number, isDespawn: boolean, isLow: boolean, divine: boolean?, cosmic: boolean?, inferno: boolean?, thunder: boolean?, cyber: boolean?, rally: boolean?)
	-- Rally Sport uses a short, clean digital blue outline + minimal pixel particles (no magical rune circles!)
	if rally then
		if not isLow then
			local outline = Instance.new("Part")
			outline.Name = if isDespawn then "RallyDespawnOutline" else "RallySpawnOutline"
			outline.Anchored, outline.CanCollide, outline.CanTouch, outline.CanQuery = true, false, false, false
			outline.CastShadow = false
			outline.Shape = Enum.PartType.Cylinder
			outline.Material = Enum.Material.Neon
			outline.Color = RALLY_BLUE
			outline.Transparency = 0.72
			outline.Size = Vector3.new(if isDespawn then 2.8 * scale else 3.4 * scale, 5.8 * scale, 5.8 * scale)
			outline.CFrame = CFrame.new(worldPos + Vector3.new(0, 1.6 * scale, 0)) * CFrame.Angles(0, 0, math.rad(90))
			outline.Parent = Workspace

			local motes = Instance.new("ParticleEmitter")
			motes.Texture = TEX_SPARK_STAR
			motes.EmissionDirection = Enum.NormalId.Right
			motes.Shape = Enum.ParticleEmitterShape.Cylinder
			motes.ShapeInOut = if isDespawn then Enum.ParticleEmitterShapeInOut.Outward else Enum.ParticleEmitterShapeInOut.Inward
			motes.Rate = 0
			motes.Lifetime = NumberRange.new(0.20, 0.38)
			motes.Speed = NumberRange.new(3.5, 8.5)
			motes.SpreadAngle = Vector2.new(35, 35)
			motes.LightEmission = 0.92
			motes.LightInfluence = 0
			motes.Color = ColorSequence.new(Color3.fromRGB(228, 246, 255), RALLY_BLUE)
			motes.Size = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.20 * scale),
				NumberSequenceKeypoint.new(1, 0),
			})
			motes.Transparency = NumberSequence.new(0.15, 1)
			motes.Parent = outline
			motes:Emit(6)

			TweenService:Create(outline, TweenInfo.new(0.28, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				Transparency = 1,
				Size = Vector3.new(3.8 * scale, 6.4 * scale, 6.4 * scale),
			}):Play()
			task.delay(0.45, function()
				if outline.Parent then
					outline:Destroy()
				end
			end)
		end
		return
	end

	local ring = Instance.new("Part")
	ring.Name = if isDespawn then "PrimordialDespawnRing" else "PrimordialSpawnRing"
	ring.Anchored = true
	ring.CanCollide = false
	ring.CanQuery = false
	ring.CanTouch = false
	ring.CastShadow = false
	ring.Material = Enum.Material.Neon
	ring.Color = if divine
		then DIVINE_GOLD
		elseif cosmic then (if isDespawn then COSMIC_VIOLET else COSMIC_CYAN)
		elseif inferno then (if isDespawn then INFERNO_RED else INFERNO_ORANGE)
		elseif thunder then (if isDespawn then THUNDER_BLUE else THUNDER_CYAN)
		elseif cyber then (if isDespawn then CYBER_PURPLE else CYBER_CYAN)
		elseif isDespawn then C_VIOLET
		else C_MAGENTA
	ring.Shape = Enum.PartType.Cylinder
	ring.Transparency = 0.28
	local ringScale = if cyber then 0.72 elseif thunder then 0.86 else 1.0
	local startDia = (if isDespawn then 11.5 else 2.2) * scale * ringScale
	local endDia = (if isDespawn then 1.4 else 12.6) * scale * ringScale
	ring.Size = Vector3.new(0.14 * scale, startDia, startDia)
	ring.CFrame = CFrame.new(worldPos + Vector3.new(0, 0.26 * scale, 0)) * CFrame.Angles(0, 0, math.rad(90))
	ring.Parent = Workspace

	-- Cyber Speedster compact holographic digital outline cylinder on Summon!
	if cyber and not isDespawn and not isLow then
		local holo = Instance.new("Part")
		holo.Name = "CyberHoloOutline"
		holo.Anchored, holo.CanCollide, holo.CanTouch, holo.CanQuery = true, false, false, false
		holo.CastShadow = false
		holo.Shape = Enum.PartType.Cylinder
		holo.Material = Enum.Material.Neon
		holo.Color = CYBER_CYAN
		holo.Transparency = 0.68
		holo.Size = Vector3.new(3.6 * scale, 5.4 * scale, 5.4 * scale)
		holo.CFrame = CFrame.new(worldPos + Vector3.new(0, 1.8 * scale, 0)) * CFrame.Angles(0, 0, math.rad(90))
		holo.Parent = Workspace
		TweenService:Create(holo, TweenInfo.new(0.32, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Transparency = 1,
			Size = Vector3.new(4.4 * scale, 6.2 * scale, 6.2 * scale),
		}):Play()
		task.delay(0.36, function()
			if holo.Parent then
				holo:Destroy()
			end
		end)
	end

	if divine and not isDespawn and not isLow then
		local pillar = Instance.new("Part")
		pillar.Name = "SeraphSummonLight"
		pillar.Anchored, pillar.CanCollide, pillar.CanTouch, pillar.CanQuery = true, false, false, false
		pillar.Shape = Enum.PartType.Cylinder
		pillar.Material, pillar.Color = Enum.Material.Neon, C_CORE_WHITE
		pillar.Transparency = .75
		pillar.Size = Vector3.new(7,2,2)*scale
		pillar.CFrame = CFrame.new(worldPos+Vector3.new(0,3.5*scale,0))*CFrame.Angles(0,0,math.pi/2)
		pillar.Parent = Workspace
		TweenService:Create(pillar,TweenInfo.new(.42),{Transparency=1,Size=Vector3.new(7,.1,.1)*scale}):Play()
		game:GetService("Debris"):AddItem(pillar,.5)
	end

	if not isLow then
		local att = Instance.new("Attachment")
		att.Parent = ring

		if not thunder and not cyber then
			local sigil = Instance.new("ParticleEmitter")
			sigil.Texture = TEX_SIGIL_OUTER
			sigil.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
			sigil.EmissionDirection = Enum.NormalId.Right
			sigil.LockedToPart = true
			sigil.Speed = NumberRange.new(0.01, 0.01)
			sigil.Rate = 0
			sigil.Lifetime = NumberRange.new(0.55, 0.55)
			sigil.RotSpeed = NumberRange.new(if isDespawn then -160 else 160, if isDespawn then -160 else 160)
			sigil.LightEmission = 1
			sigil.LightInfluence = 0
			sigil.Color = if divine
				then ColorSequence.new(DIVINE_GOLD, C_CORE_WHITE)
				elseif cosmic then ColorSequence.new(COSMIC_CYAN, COSMIC_VIOLET)
				elseif inferno then ColorSequence.new(INFERNO_GOLD, INFERNO_RED)
				else ColorSequence.new(C_MAGENTA, C_VIOLET)
			sigil.Size = NumberSequence.new({
				NumberSequenceKeypoint.new(0, if isDespawn then 7.2 * scale else 2.4 * scale),
				NumberSequenceKeypoint.new(1, if isDespawn then 1.0 * scale else 8.0 * scale),
			})
			sigil.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.15),
				NumberSequenceKeypoint.new(1, 1),
			})
			sigil.Parent = att
			sigil:Emit(1)
		end

		local motes = Instance.new("ParticleEmitter")
		motes.Texture = TEX_SPARK_STAR
		motes.EmissionDirection = Enum.NormalId.Right
		motes.Shape = Enum.ParticleEmitterShape.Cylinder
		motes.ShapeInOut = if isDespawn then Enum.ParticleEmitterShapeInOut.Outward else Enum.ParticleEmitterShapeInOut.Inward
		motes.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
		motes.Rate = 0
		motes.Lifetime = NumberRange.new(0.24, 0.46)
		motes.Speed = NumberRange.new(4, 11)
		motes.SpreadAngle = Vector2.new(45, 45)
		motes.LightEmission = 1
		motes.LightInfluence = 0
		motes.Color = ColorSequence.new(
			if inferno then INFERNO_GOLD elseif thunder then THUNDER_YELLOW elseif cyber then CYBER_CYAN else C_CORE_WHITE,
			if divine then DIVINE_GOLD elseif cosmic then COSMIC_CYAN elseif inferno then INFERNO_ORANGE elseif thunder then THUNDER_CYAN elseif cyber then CYBER_MAGENTA else C_MAGENTA
		)
		motes.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, (if cyber then 0.26 elseif thunder then 0.34 else 0.42) * scale),
			NumberSequenceKeypoint.new(1, 0),
		})
		motes.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.08),
			NumberSequenceKeypoint.new(1, 1),
		})
		motes.Parent = ring
		motes:Emit(if cyber then 9 elseif thunder then 12 else 18)
	end

	local tw = TweenService:Create(
		ring,
		TweenInfo.new(if cyber then 0.32 elseif thunder then 0.36 else 0.46, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{
			Size = Vector3.new(0.06 * scale, endDia, endDia),
			Transparency = 1,
		}
	)
	tw:Play()
	task.delay(0.75, function()
		if ring.Parent then
			ring:Destroy()
		end
	end)
end

local function spawnBoostShockwave(worldCF: CFrame, scale: number, divine: boolean?, cosmic: boolean?, inferno: boolean?, thunder: boolean?, cyber: boolean?, rally: boolean?)
	-- Rally Sport skips large magical boost shockwaves (uses brief exhaust flame + blue speed streaks instead!)
	if rally then
		return
	end
	local wave = Instance.new("Part")
	wave.Name = "PrimordialBoostShockwave"
	wave.Anchored = true
	wave.CanCollide = false
	wave.CanQuery = false
	wave.CanTouch = false
	wave.CastShadow = false
	wave.Material = Enum.Material.Neon
	wave.Color = if divine then DIVINE_GOLD elseif cosmic then COSMIC_CYAN elseif inferno then INFERNO_ORANGE elseif thunder then THUNDER_CYAN elseif cyber then CYBER_CYAN else C_MAGENTA
	wave.Shape = Enum.PartType.Cylinder
	wave.Transparency = 0.16
	wave.Size = Vector3.new(0.20 * scale, 1.9 * scale, 1.9 * scale)
	-- Align cylinder axis along vehicle forward/back (-Z) so shockwave ring expands perpendicular to velocity!
	wave.CFrame = worldCF * CFrame.new(0, 1.5 * scale, if cyber then 2.8 * scale else 3.8 * scale) * CFrame.Angles(0, math.rad(90), 0)
	wave.Parent = Workspace

	local endSize = if cyber then 9.6 * scale elseif thunder then 11.8 * scale else 15.5 * scale
	local tw = TweenService:Create(
		wave,
		TweenInfo.new(if cyber then 0.30 elseif thunder then 0.34 else 0.42, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{
			Size = Vector3.new(0.06 * scale, endSize, endSize),
			Transparency = 1,
		}
	)
	tw:Play()
	task.delay(0.46, function()
		if wave.Parent then
			wave:Destroy()
		end
	end)

	-- Secondary trailing ring for Cosmic Warp Boost or Inferno Overdrive!
	if (cosmic or inferno) and not lowVFXMode then
		local warp2 = Instance.new("Part")
		warp2.Name = if inferno then "InfernoOverdriveRing" else "CosmicWarpRing"
		warp2.Anchored = true
		warp2.CanCollide = false
		warp2.CanQuery = false
		warp2.CanTouch = false
		warp2.CastShadow = false
		warp2.Material = Enum.Material.Neon
		warp2.Color = if inferno then INFERNO_GOLD else COSMIC_VIOLET
		warp2.Shape = Enum.PartType.Cylinder
		warp2.Transparency = 0.22
		warp2.Size = Vector3.new(0.22 * scale, 2.0 * scale, 2.0 * scale)
		warp2.CFrame = worldCF * CFrame.new(0, 2.2 * scale, 4.6 * scale) * CFrame.Angles(0, math.rad(90), 0)
		warp2.Parent = Workspace

		local tw2 = TweenService:Create(
			warp2,
			TweenInfo.new(0.48, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{
				Size = Vector3.new(0.06 * scale, 12.8 * scale, 12.8 * scale),
				Transparency = 1,
			}
		)
		tw2:Play()
		task.delay(0.52, function()
			if warp2.Parent then
				warp2:Destroy()
			end
		end)
	end
end

local function restoreDriverFov(immediate: boolean?)
	if activeFovTween then
		activeFovTween:Cancel()
		activeFovTween = nil
	end
	if not fovBoostActive then
		return
	end
	fovBoostActive = false
	local cam = Workspace.CurrentCamera
	local targetFov = baseDriverFov or 70
	baseDriverFov = nil
	if cam then
		if immediate then
			cam.FieldOfView = targetFov
		else
			activeFovTween = TweenService:Create(cam, TweenInfo.new(0.55, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				FieldOfView = targetFov,
			})
			activeFovTween:Play()
		end
	end
end

local function triggerDriverBoostFov(duration: number)
	local cam = Workspace.CurrentCamera
	if not cam then
		return
	end
	if not fovBoostActive then
		baseDriverFov = cam.FieldOfView
	end
	fovBoostActive = true
	if activeFovTween then
		activeFovTween:Cancel()
	end
	local origFov = baseDriverFov or 70
	local punchFov = math.clamp(origFov + 11, 72, 92)
	activeFovTween = TweenService:Create(cam, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		FieldOfView = punchFov,
	})
	activeFovTween:Play()

	task.delay(math.max(0.35, duration - 0.35), function()
		if fovBoostActive then
			restoreDriverFov(false)
		end
	end)
end

local function setModelTransparencyScale(h: VehicleHandle, alpha: number)
	-- alpha = 0 -> invisible; alpha = 1 -> original baseTransparency
	local inv = 1 - math.clamp(alpha, 0, 1)
	local function applyGroup(g: AssemblyGroup?)
		if not g then return end
		for _, e in ipairs(g.entries) do
			if e.baseTransparency < 0.99 then
				e.part.Transparency = e.baseTransparency + (1 - e.baseTransparency) * inv
			end
		end
	end
	applyGroup(h.chassisGroup)
	for _, w in ipairs(h.wheels) do applyGroup(w) end
	for _, wc in ipairs(h.wheelCores) do applyGroup(wc) end
	for _, ec in ipairs(h.engineCores) do applyGroup(ec) end
	for _, coil in ipairs(h.engineCoils) do applyGroup(coil) end
	applyGroup(h.engineRotorGroup)
	applyGroup(h.rearSpoilerGroup)
	applyGroup(h.visorGroup)
	applyGroup(h.brakeLightsGroup)
	applyGroup(h.reverseLightsGroup)
	for _, sh in ipairs(h.suspensionShocks) do applyGroup(sh) end
	applyGroup(h.haloGroup)
	applyGroup(h.vortexGroup)
	applyGroup(h.wingLGroup)
	applyGroup(h.wingRGroup)
	for _, f in ipairs(h.floatGroups) do applyGroup(f) end
end

local function setEffectsCulled(h: VehicleHandle, isCulled: boolean)
	if h.culled == isCulled then
		return
	end
	h.culled = isCulled
	if isCulled then
		if h.sigilOuter then h.sigilOuter.Enabled = false end
		if h.sigilInner then h.sigilInner.Enabled = false end
		if h.idleMotes then h.idleMotes.Enabled = false end
		if h.vortexSwirl then h.vortexSwirl.Enabled = false end
		if h.haloOrbit then h.haloOrbit.Enabled = false end
		if h.mouthVfx then h.mouthVfx.Enabled = false end
		if h.driveSparks then h.driveSparks.Enabled = false end
		if h.speedStreaks then h.speedStreaks.Enabled = false end
		if h.chassisFlow then h.chassisFlow.Enabled = false end
		for _, em in ipairs(h.nosFlameEmitters) do em.Enabled = false end
		for _, em in ipairs(h.nosSmokeEmitters) do em.Enabled = false end
		for _, em in ipairs(h.eyeEmberEmitters) do em.Enabled = false end
		for _, tr in ipairs(h.wheelTrails) do tr.Enabled = false end
		for _, tr in ipairs(h.wingTrails) do tr.Enabled = false end
		for _, bm in ipairs(h.arcBeams) do bm.Enabled = false end
		if h.haloLight then h.haloLight.Brightness = 0 end
		for _, lt in ipairs(h.eyeLights) do lt.Brightness = 0 end
		if h.boostLight then h.boostLight.Brightness = 0 end
		if h.idleSound then h.idleSound.Volume = 0 end
		if h.driveSound then h.driveSound.Volume = 0 end
		if h.energyHum then h.energyHum.Volume = 0 end
		if h.boostBurnSound then
			h.boostBurnSound.Volume = 0
			if h.boostBurnSound.IsPlaying then
				h.boostBurnSound:Stop()
			end
		end
		h.boostAudioAlpha = 0
		if h.sigilGroup then
			for _, e in ipairs(h.sigilGroup.entries) do
				if e.baseTransparency < 0.99 then
					e.part.Transparency = 1
				end
			end
		end
		for _, rg in ipairs(h.boostRibbonGroups) do
			for _, e in ipairs(rg.entries) do
				if e.baseTransparency < 0.99 then
					e.part.Transparency = 1
				end
			end
		end
	end
end

function PrimordialVehicleController.SetLowVFX(enabled: boolean)
	lowVFXMode = enabled
end

function PrimordialVehicleController.Register(subject: Instance, model: Model, initialCF: CFrame): VehicleHandle
	-- Clean any stale handle for same player first (prevents duplicate controllers after respawn)
	PrimordialVehicleController.Unregister(subject, false)

	local isLocal = (subject == Players.LocalPlayer)
	local isBlenderMesh = (model:GetAttribute("IsBlenderMesh") == true)
	local wingHingeBlenderZ = (tostring(model:GetAttribute("WingHingeMode") or "") == "BlenderZ")
	local scale = tonumber(model:GetAttribute("VehicleScale")) or 1.0
	local wheelRadius = tonumber(model:GetAttribute("WheelRadius")) or (1.15 * scale)
	local cfgFolder = model:FindFirstChild("VehicleConfig")
	local highSpeedThreshold = if cfgFolder then (tonumber(cfgFolder:GetAttribute("HighSpeedThreshold")) or 58) else 58

	-- Normalize at origin and compute EXACT worst-case spinning wheel radius (accounts for rotating tread corners!)
	model:PivotTo(CFrame.new(0, 0, 0))
	local minWheelY = math.huge
	local exactMinAttr = tonumber(model:GetAttribute("ExactMinWheelY"))
	if isBlenderMesh and exactMinAttr ~= nil then
		-- Vertex-exact spinning wheel bottom computed directly from decoded Blender mesh geometry
		local mWheelsExact = model:FindFirstChild("Wheels")
		local refHub = if mWheelsExact then (mWheelsExact:FindFirstChild("FrontLeft") or mWheelsExact:FindFirstChild("RearWheel") or mWheelsExact:FindFirstChild("FrontWheel")) else nil
		local hubY = if refHub and refHub:IsA("Model") and refHub.PrimaryPart then refHub.PrimaryPart.Position.Y else (1.32 * scale)
		minWheelY = hubY - wheelRadius
	else
		local mWheelsBounds = model:FindFirstChild("Wheels")
		if mWheelsBounds then
			for _, wMod in ipairs(mWheelsBounds:GetChildren()) do
				if wMod:IsA("Model") and wMod.PrimaryPart then
					local hubY = wMod.PrimaryPart.Position.Y
					local hubCF = wMod.PrimaryPart.CFrame
					for _, d in ipairs(wMod:GetDescendants()) do
						if d:IsA("BasePart") and d.Transparency < 0.95 then
							local localCF = hubCF:ToObjectSpace(d.CFrame)
							local h = d.Size * 0.5
							if d:IsA("MeshPart") then
								local r = math.max(h.Y, h.Z)
								local bottomY = hubY - r
								if bottomY < minWheelY then
									minWheelY = bottomY
								end
							else
								-- True max radial distance in wheel YZ spin plane across all 4 YZ corners
								for sy = -1, 1, 2 do
									for sz = -1, 1, 2 do
										local pt = localCF:PointToWorldSpace(Vector3.new(0, sy * h.Y, sz * h.Z))
										local r = math.sqrt(pt.Y * pt.Y + pt.Z * pt.Z)
										local bottomY = hubY - r
										if bottomY < minWheelY then
											minWheelY = bottomY
										end
									end
								end
							end
						end
					end
				end
			end
		end
	end
	if minWheelY == math.huge then
		minWheelY = 0
	end
	-- Add tiny clearance so rotating wheel edges kiss the road surface cleanly without clipping
	local clearance = if isBlenderMesh then 0.01 * scale else 0.02 * scale
	local modelPivot = CFrame.new(0, minWheelY - clearance, 0)

	local allParts: { BasePart } = {}
	local wheelGroups: { AssemblyGroup } = {}
	local wheelCoreGroups: { AssemblyGroup } = {}
	local engineCoreGroups: { AssemblyGroup } = {}
	local engineCoilGroups: { AssemblyGroup } = {}
	local engineRotorGroup: AssemblyGroup? = nil
	local rearSpoilerGroup: AssemblyGroup? = nil
	local visorGroup: AssemblyGroup? = nil
	local brakeLightsGroup: AssemblyGroup? = nil
	local reverseLightsGroup: AssemblyGroup? = nil
	local suspensionGroups: { AssemblyGroup } = {}
	local floatGroups: { AssemblyGroup } = {}
	local boostRibbonGroups: { AssemblyGroup } = {}
	local sigilGroup: AssemblyGroup? = nil
	local ownedSet: { [BasePart]: boolean } = {}

	local function registerOwned(g: AssemblyGroup)
		for _, e in ipairs(g.entries) do
			ownedSet[e.part] = true
		end
	end

	-- 1. Four Wheels, Motorcycle Wheels, or Tracked Crawler Bogie Wheels
	local mWheels = model:FindFirstChild("Wheels")
	if mWheels then
		for _, wMod in ipairs(mWheels:GetChildren()) do
			local wName = wMod.Name
			local isStandard = (wName == "FrontLeft" or wName == "FrontRight" or wName == "RearLeft" or wName == "RearRight" or wName == "FrontWheel" or wName == "RearWheel" or string.sub(wName, 1, 5) == "Bogie")
			if isStandard and wMod:IsA("Model") and wMod.PrimaryPart then
				local g = collectAssemblyGroup(wMod, wMod.PrimaryPart.CFrame, modelPivot, allParts)
				g.wheelSide = tonumber(wMod:GetAttribute("WheelSide")) or 0
				g.isFront = (wMod:GetAttribute("IsFrontWheel") == true)
				g.spinMult = tonumber(wMod:GetAttribute("WheelSpinMult")) or 1
				registerOwned(g)
				table.insert(wheelGroups, g)
			end
		end
	end

	-- 2. Halo, Vortex, FloatingCrystals
	local haloGroup: AssemblyGroup? = nil
	local vortexGroup: AssemblyGroup? = nil
	local mAnim = model:FindFirstChild("Animations")
	if mAnim then
		local mHalo = mAnim:FindFirstChild("Halo")
		if mHalo and mHalo:IsA("Model") and mHalo.PrimaryPart then
			local g = collectAssemblyGroup(mHalo, mHalo.PrimaryPart.CFrame, modelPivot, allParts)
			registerOwned(g)
			haloGroup = g
		end
		local mVortex = mAnim:FindFirstChild("Vortex")
		if mVortex and mVortex:IsA("Model") and mVortex.PrimaryPart then
			local g = collectAssemblyGroup(mVortex, mVortex.PrimaryPart.CFrame, modelPivot, allParts)
			registerOwned(g)
			vortexGroup = g
		end
		local mFloat = mAnim:FindFirstChild("FloatingCrystals")
		if mFloat then
			for _, fSub in ipairs(mFloat:GetChildren()) do
				if fSub:IsA("Model") and fSub.PrimaryPart then
					local g = collectAssemblyGroup(fSub, fSub.PrimaryPart.CFrame, modelPivot, allParts)
					g.floatIndex = tonumber(fSub:GetAttribute("FloatIndex")) or (#floatGroups + 1)
					registerOwned(g)
					table.insert(floatGroups, g)
				end
			end
		end
		local mSigil = mAnim:FindFirstChild("GroundSigil")
		if mSigil and mSigil:IsA("Model") and mSigil.PrimaryPart then
			local g = collectAssemblyGroup(mSigil, mSigil.PrimaryPart.CFrame, modelPivot, allParts)
			registerOwned(g)
			sigilGroup = g
		end
		local mRibbons = mAnim:FindFirstChild("BoostRibbons")
		if mRibbons then
			for _, rSub in ipairs(mRibbons:GetChildren()) do
				if rSub:IsA("Model") and rSub.PrimaryPart then
					local g = collectAssemblyGroup(rSub, rSub.PrimaryPart.CFrame, modelPivot, allParts)
					g.ribbonIndex = tonumber(rSub:GetAttribute("RibbonIndex")) or (#boostRibbonGroups + 1)
					registerOwned(g)
					table.insert(boostRibbonGroups, g)
				end
			end
		end
		local mWheelCores = mAnim:FindFirstChild("WheelCores")
		if mWheelCores then
			for _, wName in ipairs({ "FrontLeft", "FrontRight", "RearLeft", "RearRight" }) do
				local cMod = mWheelCores:FindFirstChild(wName)
				if cMod and cMod:IsA("Model") and cMod.PrimaryPart then
					local g = collectAssemblyGroup(cMod, cMod.PrimaryPart.CFrame, modelPivot, allParts)
					g.wheelSide = tonumber(cMod:GetAttribute("WheelSide")) or 1
					g.isFront = (cMod:GetAttribute("IsFrontWheel") == true)
					registerOwned(g)
					table.insert(wheelCoreGroups, g)
				end
			end
		end
		local mEngineCores = mAnim:FindFirstChild("EngineCores")
		if mEngineCores then
			for _, eName in ipairs({ "LeftEngineCore", "RightEngineCore" }) do
				local eMod = mEngineCores:FindFirstChild(eName)
				if eMod and eMod:IsA("Model") and eMod.PrimaryPart then
					local g = collectAssemblyGroup(eMod, eMod.PrimaryPart.CFrame, modelPivot, allParts)
					g.wheelSide = tonumber(eMod:GetAttribute("EngineSide")) or (if eName == "LeftEngineCore" then -1 else 1)
					registerOwned(g)
					table.insert(engineCoreGroups, g)
				end
			end
		end
		local mSuspension = mAnim:FindFirstChild("Suspension")
		if mSuspension then
			for _, sName in ipairs({ "FrontLeft", "FrontRight", "RearLeft", "RearRight", "FrontSuspension", "RearSuspension" }) do
				local sMod = mSuspension:FindFirstChild(sName)
				if sMod and sMod:IsA("Model") and sMod.PrimaryPart then
					local g = collectAssemblyGroup(sMod, sMod.PrimaryPart.CFrame, modelPivot, allParts)
					g.wheelSide = tonumber(sMod:GetAttribute("WheelSide")) or 0
					g.isFront = (sMod:GetAttribute("IsFrontWheel") == true)
					registerOwned(g)
					table.insert(suspensionGroups, g)
				end
			end
		end
		local mVisor = mAnim:FindFirstChild("LEDVisor")
		if mVisor and mVisor:IsA("Model") and mVisor.PrimaryPart then
			local g = collectAssemblyGroup(mVisor, mVisor.PrimaryPart.CFrame, modelPivot, allParts)
			registerOwned(g)
			visorGroup = g
		end
		local mBrake = mAnim:FindFirstChild("BrakeLights")
		if mBrake and mBrake:IsA("Model") and mBrake.PrimaryPart then
			local g = collectAssemblyGroup(mBrake, mBrake.PrimaryPart.CFrame, modelPivot, allParts)
			registerOwned(g)
			brakeLightsGroup = g
		end
		local mRev = mAnim:FindFirstChild("ReverseLights")
		if mRev and mRev:IsA("Model") and mRev.PrimaryPart then
			local g = collectAssemblyGroup(mRev, mRev.PrimaryPart.CFrame, modelPivot, allParts)
			registerOwned(g)
			reverseLightsGroup = g
		end
		local mCoils = mAnim:FindFirstChild("EngineCoils")
		if mCoils then
			for _, cSub in ipairs(mCoils:GetChildren()) do
				if cSub:IsA("Model") and cSub.PrimaryPart then
					local g = collectAssemblyGroup(cSub, cSub.PrimaryPart.CFrame, modelPivot, allParts)
					g.floatIndex = tonumber(cSub:GetAttribute("CoilIndex")) or (#engineCoilGroups + 1)
					registerOwned(g)
					table.insert(engineCoilGroups, g)
				end
			end
		end
		local mRotor = mAnim:FindFirstChild("EngineRotor")
		if mRotor and mRotor:IsA("Model") and mRotor.PrimaryPart then
			local g = collectAssemblyGroup(mRotor, mRotor.PrimaryPart.CFrame, modelPivot, allParts)
			registerOwned(g)
			engineRotorGroup = g
		end
		local mSpoiler = mAnim:FindFirstChild("RearSpoiler")
		if mSpoiler and mSpoiler:IsA("Model") and mSpoiler.PrimaryPart then
			local g = collectAssemblyGroup(mSpoiler, mSpoiler.PrimaryPart.CFrame, modelPivot, allParts)
			registerOwned(g)
			rearSpoilerGroup = g
		end
	end

	-- 3. Rear Wings
	local wingLGroup: AssemblyGroup? = nil
	local wingRGroup: AssemblyGroup? = nil
	local mBody = model:FindFirstChild("Body")
	local mWings = if mBody then mBody:FindFirstChild("RearWings") else nil
	if mWings then
		local wL = mWings:FindFirstChild("LeftWing")
		if wL and wL:IsA("Model") and wL.PrimaryPart then
			local g = collectAssemblyGroup(wL, wL.PrimaryPart.CFrame, modelPivot, allParts)
			registerOwned(g)
			wingLGroup = g
		end
		local wR = mWings:FindFirstChild("RightWing")
		if wR and wR:IsA("Model") and wR.PrimaryPart then
			local g = collectAssemblyGroup(wR, wR.PrimaryPart.CFrame, modelPivot, allParts)
			registerOwned(g)
			wingRGroup = g
		end
	end

	-- 4. Chassis + Remaining Rigid Body Parts (DragonHead, Armor, GoldTrim, Crystals, DriverSeat)
	local chassisEntries: { PartOffsetEntry } = {}
	for _, desc in ipairs(model:GetDescendants()) do
		if desc:IsA("BasePart") and not ownedSet[desc] then
			local baseTr = tonumber(desc:GetAttribute("BaseTransparency"))
			if baseTr == nil then
				baseTr = desc.Transparency
			end
			table.insert(allParts, desc)
			table.insert(chassisEntries, {
				part = desc,
				relCF = modelPivot:ToObjectSpace(desc.CFrame),
				baseTransparency = baseTr :: number,
				slotIndex = #allParts,
			})
		end
	end
	local chassisGroup: AssemblyGroup = {
		restCF = CFrame.identity,
		entries = chassisEntries,
	}

	-- 5. Collect Dynamic Visual Color Parts & VFX / Sound References
	local crystalParts: { BasePart } = {}
	local wheelCoreParts: { BasePart } = {}
	local eyeParts: { BasePart } = {}
	local meshPulseParts: { BasePart } = {}
	local meshWheelCoreParts: { BasePart } = {}
	local engineCoilNeonParts: { { part: BasePart, idx: number } } = {}
	local visorNeonParts: { BasePart } = {}
	local brakeLightParts: { BasePart } = {}
	local reverseLightParts: { BasePart } = {}
	local nosFlameEmitters: { ParticleEmitter } = {}
	local nosSmokeEmitters: { ParticleEmitter } = {}
	local eyeEmberEmitters: { ParticleEmitter } = {}
	local wheelTrails: { Trail } = {}
	local wingTrails: { Trail } = {}
	local arcBeams: { Beam } = {}

	local sigilOuter: ParticleEmitter? = nil
	local sigilInner: ParticleEmitter? = nil
	local idleMotes: ParticleEmitter? = nil
	local vortexSwirl: ParticleEmitter? = nil
	local haloOrbit: ParticleEmitter? = nil
	local mouthVfx: ParticleEmitter? = nil
	local driveSparks: ParticleEmitter? = nil
	local speedStreaks: ParticleEmitter? = nil
	local chassisFlow: ParticleEmitter? = nil
	local boostBurst: ParticleEmitter? = nil
	local haloLight: PointLight? = nil
	local eyeLights: { PointLight } = {}
	local boostLight: PointLight? = nil
	local idleSound: Sound? = nil
	local driveSound: Sound? = nil
	local energyHum: Sound? = nil
	local boostBurnSound: Sound? = nil
	local brakeSound: Sound? = nil
	local boostSound: Sound? = nil
	local summonSound: Sound? = nil
	local despawnSound: Sound? = nil

	for _, desc in ipairs(model:GetDescendants()) do
		if desc:IsA("BasePart") then
			if desc:GetAttribute("PulseCrystal") == true then
				table.insert(crystalParts, desc)
			end
			if desc:GetAttribute("WheelCore") == true then
				table.insert(wheelCoreParts, desc)
			end
			if desc:GetAttribute("DragonEye") == true then
				table.insert(eyeParts, desc)
			end
			if desc:GetAttribute("MeshPulse") == true then
				table.insert(meshPulseParts, desc)
			end
			if desc:GetAttribute("MeshWheelCore") == true then
				table.insert(meshWheelCoreParts, desc)
			end
			if desc:GetAttribute("CoilNeon") == true then
				table.insert(engineCoilNeonParts, {
					part = desc,
					idx = tonumber(desc:GetAttribute("CoilIndex")) or (#engineCoilNeonParts + 1),
				})
			end
			if desc:GetAttribute("VisorNeon") == true then
				table.insert(visorNeonParts, desc)
			end
			if desc:GetAttribute("BrakeLightPart") == true then
				table.insert(brakeLightParts, desc)
			end
			if desc:GetAttribute("ReverseLightPart") == true then
				table.insert(reverseLightParts, desc)
			end
		elseif desc:IsA("ParticleEmitter") then
			local n = desc.Name
			if n == "IdleMagicCircleOuter" then sigilOuter = desc
			elseif n == "IdleMagicCircleInner" then sigilInner = desc
			elseif n == "IdleCosmicMotes" then idleMotes = desc
			elseif n == "GalaxyVortexSwirl" then vortexSwirl = desc
			elseif n == "HaloOrbitParticles" then haloOrbit = desc
			elseif n == "DragonMouthEnergy" then mouthVfx = desc
			elseif n == "DriveGroundParticles" then driveSparks = desc
			elseif n == "HighSpeedStreaks" then speedStreaks = desc
			elseif n == "ChassisFlowEnergy" then chassisFlow = desc
			elseif n == "BoostEnergyBurst" then boostBurst = desc
			elseif n == "NOSBoostFlame" then table.insert(nosFlameEmitters, desc)
			elseif n == "NOSBoostSmoke" then table.insert(nosSmokeEmitters, desc)
			elseif n == "EyeEmberVFX" then table.insert(eyeEmberEmitters, desc) end
		elseif desc:IsA("Trail") then
			if desc.Name == "WheelTrailL" or desc.Name == "WheelTrailR" then
				table.insert(wheelTrails, desc)
			elseif desc.Name == "WingTrailL" or desc.Name == "WingTrailR" then
				table.insert(wingTrails, desc)
			end
		elseif desc:IsA("Beam") then
			if desc.Name == "RearArcL" or desc.Name == "RearArcR" then
				table.insert(arcBeams, desc)
			end
		elseif desc:IsA("PointLight") then
			if desc.Name == "HaloCosmicLight" then haloLight = desc
			elseif desc.Name == "DragonEyeLight" then table.insert(eyeLights, desc)
			elseif desc.Name == "BoostExhaustLight" then boostLight = desc end
		elseif desc:IsA("Sound") then
			local n = desc.Name
			if n == "EngineIdle" then idleSound = desc
			elseif n == "EngineDrive" then driveSound = desc
			elseif n == "EnergyHum" then energyHum = desc
			elseif n == "BoostBurn" then boostBurnSound = desc
			elseif n == "Brake" then brakeSound = desc
			elseif n == "Boost" then boostSound = desc
			elseif n == "Summon" then summonSound = desc
			elseif n == "Despawn" then despawnSound = desc end
		end
	end

	local targetCFrames = table.create(#allParts, CFrame.identity)
	local handle: VehicleHandle = {
		subject = subject,
		model = model,
		isLocal = isLocal,
		isDivine = model:GetAttribute("VehicleStyle") == "DivineSeraph",
		isCosmic = model:GetAttribute("VehicleStyle") == "CosmicNebula",
		isInferno = model:GetAttribute("VehicleStyle") == "InfernoBeast",
		isThunder = model:GetAttribute("VehicleStyle") == "ThunderRacer",
		isCyber = model:GetAttribute("VehicleStyle") == "CyberSpeedster",
		isRally = model:GetAttribute("VehicleStyle") == "RallySport",
		isCrawler = model:GetAttribute("IsTrackedCrawler") == true,
		isMotorcycle = model:GetAttribute("IsMotorcycle") == true,
		isBlenderMesh = isBlenderMesh,
		wingHingeBlenderZ = wingHingeBlenderZ,
		scale = scale,
		wheelRadius = wheelRadius,
		highSpeedThreshold = highSpeedThreshold,
		allParts = allParts,
		targetCFrames = targetCFrames,
		chassisGroup = chassisGroup,
		wheels = wheelGroups,
		wheelCores = wheelCoreGroups,
		engineCores = engineCoreGroups,
		engineCoils = engineCoilGroups,
		engineRotorGroup = engineRotorGroup,
		rearSpoilerGroup = rearSpoilerGroup,
		visorGroup = visorGroup,
		brakeLightsGroup = brakeLightsGroup,
		reverseLightsGroup = reverseLightsGroup,
		suspensionShocks = suspensionGroups,
		haloGroup = haloGroup,
		vortexGroup = vortexGroup,
		wingLGroup = wingLGroup,
		wingRGroup = wingRGroup,
		floatGroups = floatGroups,
		sigilGroup = sigilGroup,
		boostRibbonGroups = boostRibbonGroups,
		crystalParts = crystalParts,
		wheelCoreParts = wheelCoreParts,
		eyeParts = eyeParts,
		meshPulseParts = meshPulseParts,
		meshWheelCoreParts = meshWheelCoreParts,
		engineCoilNeonParts = engineCoilNeonParts,
		visorNeonParts = visorNeonParts,
		brakeLightParts = brakeLightParts,
		reverseLightParts = reverseLightParts,
		skidPool = {},
		skidCursor = 0,
		lastSkidAt = 0,
		lastGroundCheckAt = 0,
		cachedGroundMat = nil,
		sigilOuter = sigilOuter,
		sigilInner = sigilInner,
		idleMotes = idleMotes,
		vortexSwirl = vortexSwirl,
		haloOrbit = haloOrbit,
		mouthVfx = mouthVfx,
		driveSparks = driveSparks,
		speedStreaks = speedStreaks,
		chassisFlow = chassisFlow,
		boostBurst = boostBurst,
		nosFlameEmitters = nosFlameEmitters,
		nosSmokeEmitters = nosSmokeEmitters,
		eyeEmberEmitters = eyeEmberEmitters,
		wheelTrails = wheelTrails,
		wingTrails = wingTrails,
		arcBeams = arcBeams,
		haloLight = haloLight,
		eyeLights = eyeLights,
		boostLight = boostLight,
		idleSound = idleSound,
		driveSound = driveSound,
		energyHum = energyHum,
		boostBurnSound = boostBurnSound,
		brakeSound = brakeSound,
		boostSound = boostSound,
		summonSound = summonSound,
		despawnSound = despawnSound,
		wheelSpin = 0,
		wheelCoreSpin = 0,
		engineAngleL = 0,
		engineAngleR = 0,
		engineRotorAngle = 0,
		spoilerPitch = 0,
		spoilerLift = 0,
		bikeLeanAngle = 0,
		lastTerrainBiome = "",
		steerAngle = 0,
		haloAngle = 0,
		vortexAngle = 0,
		sigilAngle = 0,
		sigilAlpha = 0,
		ribbonAlpha = 0,
		boostAudioAlpha = 0,
		brakeStopAt = 0,
		brakeGlowAlpha = 0,
		wingFlare = 0,
		smoothSpeed = 0,
		prevSpeed = 0,
		smoothPitch = 0,
		smoothRoll = 0,
		smoothHeave = 0,
		lastPos = initialCF.Position,
		lastFlatLook = Vector3.new(initialCF.LookVector.X, 0, initialCF.LookVector.Z).Unit,
		lastBrakeAt = 0,
		lastBoostSeq = tonumber(subject:GetAttribute("VehicleBoostSeq")) or 0,
		boostLocalEnd = 0,
		spawnAlpha = 0,
		spawning = true,
		lodTick = 0,
		skippedTime = 0,
		culled = false,
		destroyed = false,
	}

	activeHandles[subject] = handle

	-- Position immediately & start smooth summoning materialization
	model:PivotTo(initialCF)
	setModelTransparencyScale(handle, 0.05)
	spawnGroundMagicBurst(initialCF.Position, scale, false, lowVFXMode, handle.isDivine, handle.isCosmic, handle.isInferno, handle.isThunder, handle.isCyber, handle.isRally)
	if handle.isRally and not lowVFXMode then
		-- Small startup exhaust smoke burst when Rally Sport spawns!
		for _, em in ipairs(handle.nosSmokeEmitters) do
			em:Emit(6)
		end
	end

	if summonSound then
		summonSound.Volume = if isLocal then 0.58 else 0.26
		summonSound:Play()
	end
	if idleSound then
		idleSound:Play()
	end
	if driveSound then
		driveSound:Play()
	end
	if energyHum then
		energyHum:Play()
	end

	return handle
end

function PrimordialVehicleController.TriggerBoostVisual(subject: Instance, duration: number?)
	local h = activeHandles[subject]
	if not h or h.destroyed then
		return
	end
	local dur = duration or 1.6
	local now = os.clock()
	h.boostLocalEnd = math.max(h.boostLocalEnd, now + dur)

	local rootPart = h.model.PrimaryPart
	if rootPart then
		local baseCF = h.model:GetPivot()
		spawnBoostShockwave(baseCF, h.scale, h.isDivine, h.isCosmic, h.isInferno, h.isThunder, h.isCyber, h.isRally)
	end
	if h.boostBurst then
		h.boostBurst:Emit(if lowVFXMode then 10 else 26)
	end
	if not h.culled then
		local flameKick = if lowVFXMode then 4 else 8
		for _, em in ipairs(h.nosFlameEmitters) do
			em.Enabled = true
			em:Emit(flameKick)
		end
		if not lowVFXMode then
			for _, em in ipairs(h.nosSmokeEmitters) do
				em.Enabled = true
				em:Emit(5)
			end
		end
	end
	if h.boostSound then
		h.boostSound.Volume = if h.isLocal then 0.72 else 0.32
		h.boostSound.TimePosition = 0
		h.boostSound:Play()
	end
	if h.boostBurnSound then
		h.boostAudioAlpha = 1.0
		h.boostBurnSound.TimePosition = 0.05
		h.boostBurnSound.Volume = if h.isLocal then 0.64 else 0.28
		if not h.boostBurnSound.IsPlaying then
			h.boostBurnSound:Play()
		end
	end
	if h.isLocal then
		triggerDriverBoostFov(dur)
	end
end

function PrimordialVehicleController.Unregister(subject: Instance, playDespawnEffect: boolean?)
	local h = activeHandles[subject]
	if not h then
		return
	end
	activeHandles[subject] = nil
	h.destroyed = true

	if h.isLocal then
		restoreDriverFov(false)
	end

	if playDespawnEffect and h.model.Parent then
		local pos = h.lastPos or h.model:GetPivot().Position
		spawnGroundMagicBurst(pos, h.scale, true, lowVFXMode, h.isDivine, h.isCosmic, h.isInferno, h.isThunder, h.isCyber, h.isRally)
		if h.isRally then
			-- Turn off rally lights cleanly on despawn!
			for _, vp in ipairs(h.visorNeonParts) do
				vp.Material = Enum.Material.SmoothPlastic
				vp.Color = Color3.fromRGB(48, 54, 66)
			end
			for _, bp in ipairs(h.brakeLightParts) do
				bp.Material = Enum.Material.SmoothPlastic
				bp.Color = Color3.fromRGB(64, 34, 38)
			end
			for _, rp in ipairs(h.reverseLightParts) do
				rp.Material = Enum.Material.SmoothPlastic
				rp.Color = Color3.fromRGB(58, 62, 72)
			end
		end
		if h.despawnSound and h.despawnSound.SoundId ~= "" then
			-- Play brief despawn SFX on a short-lived world anchor so destroying model doesn't clip audio
			local sndAnchor = Instance.new("Part")
			sndAnchor.Name = "PrimordialDespawnSFX"
			sndAnchor.Anchored = true
			sndAnchor.CanCollide = false
			sndAnchor.CanQuery = false
			sndAnchor.CanTouch = false
			sndAnchor.Transparency = 1
			sndAnchor.Size = Vector3.new(0.2, 0.2, 0.2)
			sndAnchor.Position = pos
			sndAnchor.Parent = Workspace
			local sClone = h.despawnSound:Clone()
			sClone.Parent = sndAnchor
			sClone:Play()
			task.delay(1.2, function()
				if sndAnchor.Parent then
					sndAnchor:Destroy()
				end
			end)
		end
	end

	if h.idleSound then h.idleSound:Stop() end
	if h.driveSound then h.driveSound:Stop() end
	if h.energyHum then h.energyHum:Stop() end
	if h.boostBurnSound then h.boostBurnSound:Stop() end
	if h.brakeSound then h.brakeSound:Stop() end
	cleanupSkidPool(h)
	if playDespawnEffect and h.model.Parent and not h.culled then
		setEffectsCulled(h, true)
		local opacity = Instance.new("NumberValue")
		opacity.Value = if h.spawning then h.spawnAlpha else 1
		local folds = {}
		if h.isDivine then
			local mBody = h.model:FindFirstChild("Body")
			local mWings = if mBody then mBody:FindFirstChild("RearWings") else nil
			if mWings then
				for _, wing in ipairs(mWings:GetChildren()) do
					if wing:IsA("Model") then
						table.insert(folds, {
							wing = wing,
							base = wing:GetPivot(),
							side = tonumber(wing:GetAttribute("WingSide")) or 0,
						})
					end
				end
			end
		end
		local changed = opacity.Changed:Connect(function(value)
			for _, fold in folds do
				fold.wing:PivotTo(fold.base*CFrame.Angles(0,0,fold.side*(1-value)*.47))
			end
			setModelTransparencyScale(h, value)
		end)
		local fade = TweenService:Create(opacity, TweenInfo.new(0.32), {Value = 0})
		fade.Completed:Once(function()
			changed:Disconnect()
			opacity:Destroy()
			h.model:Destroy()
		end)
		fade:Play()
	elseif h.model.Parent then
		h.model:Destroy()
	end
end

function PrimordialVehicleController.GetHandle(subject: Instance): VehicleHandle?
	return activeHandles[subject]
end

-- Steps ONE vehicle handle inside the centralized RenderStepped loop
function PrimordialVehicleController.StepHandle(
	h: VehicleHandle,
	dt: number,
	groundBaseCF: CFrame,
	horizVel: Vector3,
	moveDir: Vector3,
	camPos: Vector3
)
	if h.destroyed or not h.model.Parent then
		return
	end

	local now = os.clock()
	local pos = groundBaseCF.Position
	local distToCam = (pos - camPos).Magnitude

	-- Distance-based VFX & Animation Culling (critical for multiplayer & mobile!)
	if distToCam > 220 then
		setEffectsCulled(h, true)
		h.model:PivotTo(groundBaseCF)
		h.lastPos = pos
		return
	end
	local isMidLOD = (distToCam > 110)
	if isMidLOD then
		h.lodTick += 1
		if (h.lodTick % 2) == 1 then
			h.skippedTime = dt
			return
		end
	end
	dt += h.skippedTime
	h.skippedTime = 0
	setEffectsCulled(h, false)

	-- Detect replicated server boost trigger for BOTH local & remote players
	local repSeq = tonumber(h.subject:GetAttribute("VehicleBoostSeq")) or 0
	if repSeq ~= h.lastBoostSeq then
		h.lastBoostSeq = repSeq
		if repSeq > 0 then
			PrimordialVehicleController.TriggerBoostVisual(h.subject, tonumber(h.model:GetAttribute("BoostDuration")) or 1.6)
		end
	end

	-- Smooth Primordial materialization fade-in on spawn (0.42s)
	if h.spawning then
		h.spawnAlpha = math.min(1, h.spawnAlpha + dt * 2.5)
		setModelTransparencyScale(h, h.spawnAlpha)
		if h.spawnAlpha >= 1 then
			h.spawning = false
		end
	end

	local flatLook = Vector3.new(groundBaseCF.LookVector.X, 0, groundBaseCF.LookVector.Z)
	if flatLook.Magnitude < 0.05 then
		flatLook = h.lastFlatLook
	else
		flatLook = flatLook.Unit
	end
	local flatRight = Vector3.new(-flatLook.Z, 0, flatLook.X)

	-- Signed forward/reverse velocity (accurate even on remote players using displacement fallback)
	local signedFwdSpeed = horizVel:Dot(flatLook)
	local horizSpeed = horizVel.Magnitude
	if h.lastPos and horizSpeed < 0.2 and not h.isLocal then
		local disp = pos - h.lastPos
		local flatDisp = Vector3.new(disp.X, 0, disp.Z)
		local estSpeed = flatDisp.Magnitude / math.max(dt, 0.016)
		if estSpeed > 0.5 then
			horizSpeed = estSpeed
			signedFwdSpeed = flatDisp:Dot(flatLook) / math.max(dt, 0.016)
		end
	end
	h.lastPos = pos

	local smoothAlpha = math.min(1, dt * 10)
	h.prevSpeed = h.smoothSpeed
	h.smoothSpeed += (horizSpeed - h.smoothSpeed) * smoothAlpha
	local accel = (h.smoothSpeed - h.prevSpeed) / math.max(dt, 0.016)

	-- 1. EXACT WHEEL ROTATION (forward & reverse, synced to velocity & wheel radius; stops cleanly at standstill!)
	if math.abs(signedFwdSpeed) > 0.35 then
		h.wheelSpin -= (signedFwdSpeed * dt) / math.max(0.25, h.wheelRadius)
		if h.wheelSpin > math.pi * 200 or h.wheelSpin < -math.pi * 200 then
			h.wheelSpin = h.wheelSpin % (math.pi * 2)
		end
	end

	-- 2. SMOOTH FRONT-WHEEL STEERING (blends actual yaw rate + driver lateral input for PC/Mobile/Gamepad!)
	local crossY = h.lastFlatLook:Cross(flatLook).Y
	h.lastFlatLook = flatLook
	local yawRate = crossY / math.max(dt, 0.016)
	local inputSteer = 0
	if h.isLocal and moveDir.Magnitude > 0.1 then
		-- Negative right-dot => turning left (+steerAngle), Positive right-dot => turning right (-steerAngle)
		inputSteer = -moveDir:Dot(flatRight) * math.rad(24)
	end
	local yawSteer = math.clamp(yawRate * 0.22, -math.rad(28), math.rad(28))
	local targetSteer = math.clamp(yawSteer * 0.72 + inputSteer * 0.45, -math.rad(28), math.rad(28))
	h.steerAngle += (targetSteer - h.steerAngle) * math.min(1, dt * 11)

	-- 3. SUBTLE SUSPENSION HEAVE, ACCEL SQUAT / BRAKE DIVE & CORNERING ROLL
	local isBoosting = (now < h.boostLocalEnd)
	local speedNorm = math.clamp(h.smoothSpeed / math.max(20, h.highSpeedThreshold), 0, 1.4)
	local targetPitch = math.clamp(accel * (if h.isInferno then 0.0020 elseif h.isRally then 0.0018 elseif h.isThunder then 0.0016 else 0.0014), -math.rad(4.6), math.rad(5.2))
	if isBoosting then
		targetPitch += math.rad(if h.isInferno then 3.2 elseif h.isThunder then 2.6 elseif h.isRally then 2.0 else 2.4)
	end
	local targetRoll = if h.isMotorcycle
		then 0
		else math.clamp(-h.steerAngle * (if h.isInferno then 0.22 elseif h.isRally then 0.18 elseif h.isThunder then 0.14 else 0.16) * math.min(1, speedNorm), -math.rad(5.5), math.rad(5.5))
	local engineRumble = if h.isInferno
		then math.sin(now * 34) * (0.014 * h.scale)
		elseif h.isThunder then math.sin(now * 44) * (0.008 * h.scale * (0.35 + speedNorm * 0.65))
		elseif h.isRally then math.sin(now * 32) * (0.007 * h.scale * (0.45 + math.clamp(math.max(0, accel) / 45, 0, 0.75)))
		else 0
	local roadRipple = (if h.smoothSpeed > 2.5
		then math.sin(now * (10 + speedNorm * 12)) * ((if h.isInferno then 0.068 elseif h.isRally then 0.056 elseif h.isThunder or h.isCyber then 0.038 else 0.045) * h.scale * math.min(1, speedNorm))
		else math.sin(now * 2.2) * ((if h.isRally then 0.008 elseif h.isThunder or h.isCyber then 0.014 else 0.025) * h.scale)) + engineRumble
	local spawnLift = if h.spawning then (1 - h.spawnAlpha) * (if h.isCyber or h.isRally then 0.42 * h.scale else 0.75 * h.scale) else 0

	local suspResp = if h.isInferno then 6.5 elseif h.isThunder or h.isCyber then 9.5 else 8
	h.smoothPitch += (targetPitch - h.smoothPitch) * math.min(1, dt * suspResp)
	h.smoothRoll += (targetRoll - h.smoothRoll) * math.min(1, dt * suspResp)
	h.smoothHeave += (roadRipple - h.smoothHeave) * math.min(1, dt * 12)

	-- Motorcycle balance stabilization & smooth cornering lean around tire contact line!
	-- Upright when stationary, straight, or braking; leans cleanly INTO turns scaled by steer & velocity!
	local leanBaseCF = groundBaseCF
	if h.isMotorcycle then
		local leanVelFactor = math.clamp((h.smoothSpeed - 2.0) / 28, 0, 1.0) * (1 - h.brakeGlowAlpha * 0.85)
		local targetLean = math.clamp(h.steerAngle * 0.90 * leanVelFactor, -math.rad(24), math.rad(24))
		h.bikeLeanAngle += (targetLean - h.bikeLeanAngle) * math.min(1, dt * 8.5)
		leanBaseCF = groundBaseCF * CFrame.Angles(0, 0, h.bikeLeanAngle)
	end

	-- Chassis body CFrame with subtle spring suspension (wheels remain planted flush on ground!)
	local chassisBodyCF = leanBaseCF * CFrame.new(0, h.smoothHeave + spawnLift, 0) * CFrame.Angles(h.smoothPitch, 0, h.smoothRoll)

	-- 4. HALO/REACTOR/TURBINE ROTATION, INDEPENDENT VORTEX & WHEEL CORE SPIN, SIGIL ORBIT & DYNAMIC WINGS/FINS
	local haloSpeed = 0.55 + speedNorm * 2.6 + (if isBoosting then 2.6 else 0)
	local vortexSpeed = 1.25 + speedNorm * 4.4 + (if isBoosting then 3.8 else 0)
	h.haloAngle = (h.haloAngle + dt * haloSpeed) % (math.pi * 2)
	h.vortexAngle = (h.vortexAngle + dt * vortexSpeed) % (math.pi * 2)
	h.wheelCoreSpin = (h.wheelCoreSpin + dt * (1.8 + speedNorm * 5.2 + (if isBoosting then 4.5 else 0))) % (math.pi * 2)
	-- Independent rotating engine / side hexagonal reactor cores (slower refined rotation on Cyber Speedster!)
	local engRpm = if h.isCyber
		then (1.05 + speedNorm * 3.8 + math.clamp(math.max(0, accel) * 0.05, 0, 2.2) + (if isBoosting then 3.2 else 0))
		else (1.6 + speedNorm * 6.8 + (if isBoosting then 5.5 else 0))
	h.engineAngleL = (h.engineAngleL + dt * engRpm) % (math.pi * 2)
	h.engineAngleR = (h.engineAngleR + dt * (if h.isCyber then engRpm else (engRpm * 1.12))) % (math.pi * 2)
	local rotorRpm = 2.4 + speedNorm * 8.5 + math.clamp(math.max(0, accel) * 0.08, 0, 4.5) + (if isBoosting then 7.0 else 0)
	h.engineRotorAngle = (h.engineRotorAngle + dt * rotorRpm) % (math.pi * 2)
	h.sigilAngle = (h.sigilAngle + dt * (0.55 + speedNorm * 0.45)) % (math.pi * 2)
	local targetBrakeGlow = if (accel < -14 and h.smoothSpeed > 5) then 1 else 0
	local brakeRate = if targetBrakeGlow > h.brakeGlowAlpha then 11 else 4.5
	h.brakeGlowAlpha += (targetBrakeGlow - h.brakeGlowAlpha) * math.min(1, dt * brakeRate)

	local isHighSpeed = (h.smoothSpeed >= h.highSpeedThreshold) or isBoosting
	local isDriving = (h.smoothSpeed >= 3.0) or isBoosting
	if h.rearSpoilerGroup then
		local basePitchDeg = if isBoosting then 16 elseif isHighSpeed then 11 elseif isDriving then (3.5 + speedNorm * 5.0) else 0
		local baseLift = if isBoosting then 0.20 elseif isHighSpeed then 0.13 elseif isDriving then (0.04 + speedNorm * 0.05) else 0
		-- Smooth air-brake forward tilt when decelerating sharply!
		local brakeT = math.clamp(h.brakeGlowAlpha, 0, 1)
		local tgtPitch = math.rad(basePitchDeg * (1 - brakeT) + (-15) * brakeT)
		local tgtLift = (baseLift * (1 - brakeT) + 0.16 * brakeT) * h.scale
		h.spoilerPitch += (tgtPitch - h.spoilerPitch) * math.min(1, dt * 7.5)
		h.spoilerLift += (tgtLift - h.spoilerLift) * math.min(1, dt * 7.5)
	end
	local targetWing = 0
	if isBoosting then
		targetWing = 1.0
	elseif isHighSpeed then
		targetWing = 0.78
	elseif isDriving then
		targetWing = math.clamp(0.18 + math.max(0, accel) * 0.008 + speedNorm * 0.32, 0.12, 0.62)
	end
	h.wingFlare += (targetWing - h.wingFlare) * math.min(1, dt * 6)

	local targetSigilAlpha = 0
	if not isHighSpeed and not isMidLOD then
		if not isDriving then
			targetSigilAlpha = if lowVFXMode then 0.55 else 0.94
		elseif not lowVFXMode then
			targetSigilAlpha = 0.24
		end
	end
	targetSigilAlpha *= h.spawnAlpha
	h.sigilAlpha += (targetSigilAlpha - h.sigilAlpha) * math.min(1, dt * 7)

	local targetRibbonAlpha = 0
	if not (lowVFXMode and isMidLOD) then
		if isBoosting then
			targetRibbonAlpha = 1.0
		elseif isHighSpeed then
			targetRibbonAlpha = 0.78
		elseif isDriving then
			targetRibbonAlpha = math.clamp(0.22 + speedNorm * 0.32, 0.18, 0.55)
		end
	end
	targetRibbonAlpha *= h.spawnAlpha
	h.ribbonAlpha += (targetRibbonAlpha - h.ribbonAlpha) * math.min(1, dt * 8)

	-- 5. SINGLE-CALL BulkMoveTo ACROSS ALL VEHICLE PARTS (Indexed strictly by e.slotIndex -> immune to group-order mismatch!)
	local written = 0
	local targetCFs = h.targetCFrames

	local function writeGroup(group: AssemblyGroup, asmCF: CFrame)
		for _, e in ipairs(group.entries) do
			written += 1
			targetCFs[e.slotIndex] = asmCF * e.relCF
		end
	end

	-- Wheels stay planted on groundBaseCF (or leanBaseCF for motorcycles!) with upward-only suspension travel
	for wIdx, wg in ipairs(h.wheels) do
		local wSusp = if h.smoothSpeed > 2.5
			then (0.5 + 0.5 * math.sin(now * 14 + wIdx * 1.9)) * (0.045 * h.scale * math.min(1, speedNorm))
			else 0
		local wSteer = if wg.isFront and not h.isCrawler then h.steerAngle else 0
		local spinRot = h.wheelSpin * (wg.spinMult or 1)
		local wheelCF = leanBaseCF
			* CFrame.new(0, spawnLift + wSusp, 0)
			* wg.restCF
			* CFrame.Angles(0, wSteer, 0)
			* CFrame.Angles(spinRot, 0, 0)
		writeGroup(wg, wheelCF)
	end

	-- Independent Rotating Inner Wheel Nebula / Molten Lava Cores (tracks suspension + steering!)
	local suspAmp = if h.isInferno then 0.068 elseif h.isRally then 0.058 else 0.045
	for cIdx, cg in ipairs(h.wheelCores) do
		local wSusp = if h.smoothSpeed > 2.5
			then (0.5 + 0.5 * math.sin(now * 14 + cIdx * 1.9)) * (suspAmp * h.scale * math.min(1, speedNorm))
			else 0
		local wSteer = if cg.isFront then h.steerAngle else 0
		local coreCF = leanBaseCF
			* CFrame.new(0, spawnLift + wSusp, 0)
			* cg.restCF
			* CFrame.Angles(0, wSteer, 0)
			* CFrame.Angles(h.wheelCoreSpin, 0, 0)
		writeGroup(cg, coreCF)
	end

	-- Rotating Engine Turbine Cores / Side-Mounted Hexagonal Energy Reactors
	for _, eg in ipairs(h.engineCores) do
		local side = eg.wheelSide or 1
		local spinA = if side < 0 then h.engineAngleL else -h.engineAngleR
		local vibY = if h.isCyber then 0 else math.sin(now * 38 + side * 1.7) * (0.015 * h.scale * (0.4 + speedNorm))
		writeGroup(eg, chassisBodyCF * eg.restCF * CFrame.new(0, vibY, 0) * CFrame.Angles(spinA, 0, 0))
	end

	-- Thunder Racer Exposed Hood Coils / Cyber Speedster Sequential Side Energy Channels
	for _, cg in ipairs(h.engineCoils) do
		local cIdx = cg.floatIndex or 1
		local vibY = if h.isCyber then 0 else math.sin(now * 44 + cIdx * 1.45) * ((0.006 + speedNorm * 0.010 + (if isBoosting then 0.010 else 0)) * h.scale)
		writeGroup(cg, chassisBodyCF * cg.restCF * CFrame.new(0, vibY, 0))
	end
	if h.engineRotorGroup then
		writeGroup(h.engineRotorGroup, chassisBodyCF * h.engineRotorGroup.restCF * CFrame.Angles(0, 0, h.engineRotorAngle))
	end
	-- Mechanical Active Rear Aero Wing Spoiler (speed lift + overdrive pitch + braking air-brake!)
	if h.rearSpoilerGroup then
		writeGroup(
			h.rearSpoilerGroup,
			chassisBodyCF * h.rearSpoilerGroup.restCF * CFrame.new(0, h.spoilerLift, 0) * CFrame.Angles(h.spoilerPitch, 0, 0)
		)
	end
	-- Cyber Speedster Front LED Visor / Rally Sport Lights (Headlights + Rally Lights, Brake Lights, Reverse Lights)
	if h.visorGroup then
		writeGroup(h.visorGroup, chassisBodyCF * h.visorGroup.restCF)
	end
	if h.brakeLightsGroup then
		writeGroup(h.brakeLightsGroup, chassisBodyCF * h.brakeLightsGroup.restCF)
	end
	if h.reverseLightsGroup then
		writeGroup(h.reverseLightsGroup, chassisBodyCF * h.reverseLightsGroup.restCF)
	end

	-- Visible Animated Suspension Shocks / Motorcycle Front Forks & Rear Mono-Shock!
	for sIdx, sg in ipairs(h.suspensionShocks) do
		local side = sg.wheelSide or 0
		local wSusp = if h.smoothSpeed > 2.5
			then (0.5 + 0.5 * math.sin(now * 14 + sIdx * 1.9)) * (suspAmp * h.scale * math.min(1, speedNorm))
			else 0
		if h.isMotorcycle then
			local forkSteer = if sg.isFront then (h.steerAngle * 0.65) else 0
			local compY = (wSusp + h.smoothHeave) * 0.55
			writeGroup(sg, leanBaseCF * CFrame.new(0, spawnLift + compY, 0) * sg.restCF * CFrame.Angles(0, forkSteer, 0))
		else
			local compTilt = side * (wSusp - h.smoothHeave) * 0.65
			writeGroup(sg, groundBaseCF * CFrame.new(0, spawnLift + (wSusp + h.smoothHeave) * 0.5, 0) * sg.restCF * CFrame.Angles(0, 0, compTilt))
		end
	end

	-- Halo / Outer Reactor Ring & independent counter-rotating Galaxy Vortex
	if h.haloGroup then
		writeGroup(h.haloGroup, chassisBodyCF * h.haloGroup.restCF * (if h.isDivine then CFrame.Angles(0, h.haloAngle, 0) else CFrame.Angles(0, 0, h.haloAngle)))
	end
	if h.vortexGroup then
		writeGroup(h.vortexGroup, chassisBodyCF * h.vortexGroup.restCF * (if h.isDivine then CFrame.Angles(0, -h.vortexAngle, 0) else CFrame.Angles(0, 0, -h.vortexAngle)))
	end

	-- Floating decorative crystals (embedded hood crystal on Cosmic Nebula / Inferno Beast pulses in place without detaching!)
	for _, fg in ipairs(h.floatGroups) do
		if h.isCosmic or h.isInferno then
			writeGroup(fg, chassisBodyCF * fg.restCF)
		elseif h.isCrawler then
			local bobY = math.sin(now * 2.8) * (0.14 * h.scale)
			local spinY = (now * (1.45 + speedNorm * 2.8 + (if isBoosting then 3.8 else 0))) % (math.pi * 2)
			local tiltZ = math.sin(now * 1.9) * 0.08
			writeGroup(fg, chassisBodyCF * fg.restCF * CFrame.new(0, bobY, 0) * CFrame.Angles(0, spinY, tiltZ))
		else
			local phase = (fg.floatIndex or 1) * 1.65
			local bobY = math.sin(now * 2.7 + phase) * (0.16 * h.scale)
			local spinY = if fg.floatIndex == 1 then math.sin(now * 1.4) * 0.14 else (now * 1.2 + phase)
			writeGroup(fg, chassisBodyCF * fg.restCF * CFrame.new(0, bobY, 0) * CFrame.Angles(0, spinY, 0))
		end
	end

	-- 3D Sculpted Ground Magic Circle (planted flush on road, rotates in Idle, fades smoothly at speed)
	if h.sigilGroup then
		writeGroup(h.sigilGroup, groundBaseCF * CFrame.new(0, 0.03 * h.scale, 0) * h.sigilGroup.restCF * CFrame.Angles(0, h.sigilAngle, 0))
		local sigilTr = if h.sigilAlpha < 0.02 then 1 else math.clamp(1 - h.sigilAlpha, 0.04, 1)
		for _, e in ipairs(h.sigilGroup.entries) do
			if e.baseTransparency < 0.99 then
				e.part.Transparency = sigilTr
			end
		end
	end

	-- 3D Sculpted Rear Boost Energy Ribbons (hidden in Idle, stream out dynamically in Driving/High-Speed/Boost)
	for _, rg in ipairs(h.boostRibbonGroups) do
		local rIdx = rg.ribbonIndex or 1
		local shimmer = 0.88 + 0.12 * math.sin(now * 18 + rIdx * 1.15)
		local vis = h.ribbonAlpha * shimmer
		local retractZ = -(1 - h.ribbonAlpha) * 2.0 * h.scale
		local waveZ = if h.ribbonAlpha > 0.05 then math.sin(now * 15 + rIdx * 0.9) * (0.16 * h.scale * h.ribbonAlpha) else 0
		writeGroup(rg, chassisBodyCF * rg.restCF * CFrame.new(0, 0, retractZ + waveZ))
		local ribTr = if vis < 0.02 then 1 else math.clamp(1 - vis, 0.02, 1)
		for _, e in ipairs(rg.entries) do
			if e.baseTransparency < 0.99 then
				e.part.Transparency = ribTr
			end
		end
	end

	-- Articulated Rear Wings / Cosmic Stabilizer Fins / Cyber Rear Tail Fins (subtle speed angle!)
	if h.wingLGroup then
		local rotCF = if h.isDivine
			then CFrame.Angles(0, 0, 0.52 * h.wingFlare + 0.028 * math.sin(now * 1.8))
			elseif h.isCosmic then CFrame.new(-0.18 * h.scale * h.wingFlare, 0, 0.16 * h.scale * h.wingFlare)
				* CFrame.Angles(math.rad(6 * h.wingFlare), math.rad(7 * h.wingFlare), 0.14 * h.wingFlare + h.steerAngle * 0.22)
			elseif h.isCyber then CFrame.Angles(math.rad(6 * h.wingFlare), math.rad(-4 * h.wingFlare), math.rad(6 * h.wingFlare))
			elseif h.wingHingeBlenderZ then CFrame.Angles(math.rad(4 * h.wingFlare), math.rad(7 * h.wingFlare), 0.26 * h.wingFlare)
			else CFrame.Angles(math.rad(8 * h.wingFlare), math.rad(14 * h.wingFlare), math.rad(14 * h.wingFlare) * 0.7)
		writeGroup(h.wingLGroup, chassisBodyCF * h.wingLGroup.restCF * rotCF)
	end
	if h.wingRGroup then
		local rotCF = if h.isDivine
			then CFrame.Angles(0, 0, -0.52 * h.wingFlare - 0.028 * math.sin(now * 1.8))
			elseif h.isCosmic then CFrame.new(0.18 * h.scale * h.wingFlare, 0, 0.16 * h.scale * h.wingFlare)
				* CFrame.Angles(math.rad(6 * h.wingFlare), -math.rad(7 * h.wingFlare), -0.14 * h.wingFlare + h.steerAngle * 0.22)
			elseif h.isCyber then CFrame.Angles(math.rad(6 * h.wingFlare), math.rad(4 * h.wingFlare), math.rad(-6 * h.wingFlare))
			elseif h.wingHingeBlenderZ then CFrame.Angles(math.rad(4 * h.wingFlare), -math.rad(7 * h.wingFlare), -0.26 * h.wingFlare)
			else CFrame.Angles(math.rad(8 * h.wingFlare), -math.rad(14 * h.wingFlare), -math.rad(14 * h.wingFlare) * 0.7)
		writeGroup(h.wingRGroup, chassisBodyCF * h.wingRGroup.restCF * rotCF)
	end

	-- Chassis + rigid body armor + dragon head + seat
	writeGroup(h.chassisGroup, chassisBodyCF)

	if written == #h.allParts then
		Workspace:BulkMoveTo(h.allParts, targetCFs, Enum.BulkMoveMode.FireCFrameChanged)
	end

	-- 6. ENERGY CRYSTAL PULSE, WHEEL CORE BRIGHTNESS & DRAGON EYE ACCELERATION GLOW
	local pulseWave = 0.5 + 0.5 * math.sin(now * (2.6 + speedNorm * 2.0))
	local crystalCol = C_VIOLET:Lerp(C_MAGENTA, 0.25 + pulseWave * 0.75)
	if isBoosting then
		crystalCol = crystalCol:Lerp(C_CORE_WHITE, 0.35)
	end
	for _, p in ipairs(h.crystalParts) do
		p.Color = crystalCol
	end

	local wheelGlowT = math.clamp(0.22 + pulseWave * 0.25 + speedNorm * 0.42 + (if isBoosting then 0.30 else 0), 0, 1)
	local wheelCol = C_VIOLET:Lerp(C_MAGENTA, wheelGlowT):Lerp(C_CORE_WHITE, if isBoosting then 0.32 else (speedNorm * 0.12))
	for _, p in ipairs(h.wheelCoreParts) do
		if p.Name ~= "EnergyCoreWhite" then
			p.Color = wheelCol
		end
	end

	local accelGlow = math.clamp(math.max(0, accel) * 0.025 + speedNorm * 0.45 + (if isBoosting then 0.55 else 0), 0, 1)
	local eyeCol = C_MAGENTA:Lerp(C_CORE_WHITE, accelGlow * 0.65)
	for _, p in ipairs(h.eyeParts) do
		if p.Name:find("Core", 1, true) == nil then
			p.Color = eyeCol
		end
	end

	-- Vertex-color-preserving Neon pulse for Blender MeshParts (tints gently around pure white!)
	if #h.meshPulseParts > 0 then
		local tintT = math.clamp(0.25 + pulseWave * 0.55 + accelGlow * 0.35, 0, 1)
		local baseTint = if h.isDivine
			then DIVINE_ICE:Lerp(DIVINE_GOLD, pulseWave * 0.6)
			elseif h.isCosmic then COSMIC_VIOLET:Lerp(COSMIC_CYAN, pulseWave)
			elseif h.isInferno then INFERNO_RED:Lerp(INFERNO_GOLD, math.clamp(0.25 + pulseWave * 0.5 + speedNorm * 0.35, 0, 1))
			elseif h.isThunder then THUNDER_BLUE:Lerp(THUNDER_CYAN, math.clamp(0.40 + pulseWave * 0.45 + accelGlow * 0.30, 0, 1))
			elseif h.isCyber then CYBER_PURPLE:Lerp(CYBER_CYAN, math.clamp(0.30 + pulseWave * 0.50 + speedNorm * 0.25, 0, 1))
			else Color3.fromRGB(218, 194, 255)
		local meshPulseCol = baseTint:Lerp(Color3.new(1, 1, 1), if h.isCyber then math.clamp(0.18 + speedNorm * 0.45 + (if isBoosting then 0.35 else 0), 0, 0.90) else tintT)
		for _, p in ipairs(h.meshPulseParts) do
			p.Color = meshPulseCol
		end
	end
	-- Sequential illumination wave (Thunder hood coils OR Cyber subtle smooth side neon channels!)
	if #h.engineCoilNeonParts > 0 then
		if h.isCyber then
			-- Smooth low-frequency cyberpunk channel wave (avoids rapid flashing; dims smoothly when stationary!)
			local chFreq = 1.6 + speedNorm * 2.4 + (if isBoosting then 1.8 else 0)
			local chBright = math.clamp(0.22 + speedNorm * 0.48 + accelGlow * 0.25 + (if isBoosting then 0.30 else 0), 0.18, 0.92)
			for _, cn in ipairs(h.engineCoilNeonParts) do
				local seqWave = 0.5 + 0.5 * math.sin(now * chFreq - cn.idx * 1.6)
				local cCol = CYBER_MAGENTA:Lerp(CYBER_CYAN, seqWave):Lerp(Color3.new(1, 1, 1), seqWave * chBright * 0.65)
				cn.part.Color = cCol
			end
		else
			local coilFreq = 2.4 + speedNorm * 5.2 + accelGlow * 2.8 + (if isBoosting then 4.0 else 0)
			local hotMix = math.clamp(0.22 + speedNorm * 0.30 + accelGlow * 0.35 + (if isBoosting then 0.35 else 0), 0, 0.92)
			for _, cn in ipairs(h.engineCoilNeonParts) do
				local seqWave = 0.5 + 0.5 * math.sin(now * coilFreq - cn.idx * 1.45)
				local cCol = THUNDER_BLUE:Lerp(THUNDER_CYAN, 0.25 + seqWave * 0.75):Lerp(Color3.new(1, 1, 1), seqWave * hotMix)
				cn.part.Color = cCol
			end
		end
	end
	-- Front LED Visor / Rally Headlights + Working Brake & Reverse Lights!
	if #h.visorNeonParts > 0 then
		if h.isRally then
			-- Keep Rally headlights + 3 front + 4 roof rally lamps crisp & consistent (preserve cyan-white & warm-yellow colors!)
			local rallyOn = h.spawnAlpha >= 0.35
			for _, vp in ipairs(h.visorNeonParts) do
				vp.Material = if rallyOn then Enum.Material.Neon else Enum.Material.SmoothPlastic
				vp.Color = if rallyOn then Color3.new(1, 1, 1) else Color3.fromRGB(90, 96, 110)
			end
		else
			local visT = math.clamp((0.20 + accelGlow * 0.55 + (if isBoosting then 0.35 else 0)) * h.spawnAlpha, 0, 1)
			local visCol = CYBER_CYAN:Lerp(Color3.new(1, 1, 1), visT)
			for _, vp in ipairs(h.visorNeonParts) do
				vp.Color = visCol
			end
		end
	end
	if #h.brakeLightParts > 0 then
		local brakeActive = (h.brakeGlowAlpha > 0.15)
		for _, bp in ipairs(h.brakeLightParts) do
			bp.Material = if brakeActive then Enum.Material.Neon else Enum.Material.SmoothPlastic
			bp.Color = if brakeActive then Color3.new(1, 1, 1) else Color3.fromRGB(165, 58, 58)
		end
	end
	if #h.reverseLightParts > 0 then
		local revActive = (signedFwdSpeed < -1.2)
		for _, rp in ipairs(h.reverseLightParts) do
			rp.Material = if revActive then Enum.Material.Neon else Enum.Material.SmoothPlastic
			rp.Color = if revActive then Color3.new(1, 1, 1) else Color3.fromRGB(92, 98, 112)
		end
	end
	if #h.meshWheelCoreParts > 0 then
		local wheelTint = if h.isDivine
			then DIVINE_ICE
			elseif h.isCosmic then COSMIC_VIOLET:Lerp(COSMIC_CYAN, math.clamp(0.45 + speedNorm * 0.35 + h.brakeGlowAlpha * 0.55, 0, 1))
			elseif h.isInferno then INFERNO_ORANGE:Lerp(INFERNO_GOLD, math.clamp(0.35 + speedNorm * 0.45 + (if isBoosting then 0.35 else 0), 0, 1))
			elseif h.isThunder then THUNDER_BLUE:Lerp(THUNDER_CYAN, math.clamp(0.50 + speedNorm * 0.35 + (if isBoosting then 0.30 else 0), 0, 1))
			elseif h.isCyber then CYBER_PURPLE:Lerp(CYBER_CYAN, math.clamp(0.45 + speedNorm * 0.40 + (if isBoosting then 0.25 else 0), 0, 1))
			else Color3.fromRGB(205, 182, 255)
		local meshWheelCol = wheelTint:Lerp(Color3.new(1, 1, 1), math.clamp(wheelGlowT + h.brakeGlowAlpha * 0.35, 0, 1))
		for _, p in ipairs(h.meshWheelCoreParts) do
			p.Color = meshWheelCol
		end
	end

	-- 7. DYNAMIC 4-STATE VFX TRANSITIONS (Idle -> Driving -> High-Speed -> Boost)
	local vfxScale = if lowVFXMode then 0.32 elseif isMidLOD then 0.55 else 1.0

	-- Idle ground magic circle dims smoothly when driving for clear road visibility
	local showIdleAura = (not isDriving) and not (lowVFXMode and isMidLOD)
	if h.sigilOuter then
		h.sigilOuter.Enabled = showIdleAura or (not isHighSpeed and not lowVFXMode)
		h.sigilOuter.Rate = if not isDriving then 1.25 else 0.45
	end
	if h.sigilInner then
		h.sigilInner.Enabled = showIdleAura
	end
	if h.idleMotes then
		h.idleMotes.Enabled = not isHighSpeed
		h.idleMotes.Rate = (if not isDriving then 12 else 5) * vfxScale
	end

	-- Halo & Vortex energy intensity increases on acceleration/speed
	if h.vortexSwirl then
		h.vortexSwirl.Enabled = not isMidLOD
		h.vortexSwirl.RotSpeed = NumberRange.new(-100 - speedNorm * 160, -100 - speedNorm * 160)
	end
	if h.haloOrbit then
		h.haloOrbit.Enabled = not lowVFXMode
		h.haloOrbit.Rate = (8 + speedNorm * 12 + (if isBoosting then 10 else 0)) * vfxScale
	end
	if h.mouthVfx then
		h.mouthVfx.Enabled = not isMidLOD
		h.mouthVfx.Rate = (5 + accelGlow * 14) * vfxScale
	end

	-- Driving & High-Speed Trails (gradually shrink during braking on Cyber Speedster!)
	local wheelTrailLife = if h.isCyber
		then (if isBoosting then 0.68 elseif isHighSpeed then 0.52 else 0.32) * (1 - h.brakeGlowAlpha * 0.65)
		elseif isBoosting then 0.92 elseif isHighSpeed then 0.76 else 0.48
	for _, tr in ipairs(h.wheelTrails) do
		tr.Enabled = isDriving
		tr.Lifetime = math.max(0.08, wheelTrailLife)
	end
	local wingTrailLife = if isBoosting then 0.96 else 0.68
	for _, tr in ipairs(h.wingTrails) do
		tr.Enabled = isHighSpeed and (not isMidLOD)
		tr.Lifetime = wingTrailLife
	end

	-- Rear Ground Particles (Terrain-Based Wheel Dust for Rally Sport + Biome-Reactive Sparks for Inferno/Thunder!)
	if h.driveSparks then
		local terrainMult = 1.0
		if h.isRally then
			-- Detect real Roblox ground Material (throttled 5 Hz on local driver) + biome Z fallback across 7 terrain types!
			if h.isLocal and (now - h.lastGroundCheckAt) >= 0.20 then
				h.lastGroundCheckAt = now
				groundRayParams.FilterDescendantsInstances = { h.model }
				local ray = Workspace:Raycast(pos + Vector3.new(0, 2.0, 0), Vector3.new(0, -6.5, 0), groundRayParams)
				h.cachedGroundMat = if ray then ray.Material else nil
			end
			local mat = h.cachedGroundMat
			local z = pos.Z
			local tKey: string
			if mat == Enum.Material.Concrete or mat == Enum.Material.Asphalt or mat == Enum.Material.Pavement or mat == Enum.Material.SmoothPlastic then
				tKey = if z <= 165 then "Road" else (if z > 2900 then "Lava" elseif z > 2100 then "Snow" elseif z > 1350 then "Desert" elseif z > 650 then "Mud" else "Jungle")
			elseif mat == Enum.Material.Snow or mat == Enum.Material.Ice or mat == Enum.Material.Glacier then
				tKey = "Snow"
			elseif mat == Enum.Material.Sand or mat == Enum.Material.Sandstone then
				tKey = "Desert"
			elseif mat == Enum.Material.Mud or mat == Enum.Material.Ground then
				tKey = "Mud"
			elseif mat == Enum.Material.Rock or mat == Enum.Material.Slate or mat == Enum.Material.Cobblestone or mat == Enum.Material.Basalt or mat == Enum.Material.Limestone then
				tKey = "Rocky"
			elseif mat == Enum.Material.CrackedLava then
				tKey = "Lava"
			elseif mat == Enum.Material.Grass or mat == Enum.Material.LeafyGrass then
				tKey = "Jungle"
			else
				tKey = if z > 2900 then "Lava" elseif z > 2100 then "Snow" elseif z > 1350 then "Desert" elseif z > 650 then "Mud" elseif z > 165 then "Jungle" else "Road"
			end
			if tKey ~= h.lastTerrainBiome then
				h.lastTerrainBiome = tKey
				if tKey == "Road" then
					h.driveSparks.Color = ColorSequence.new(Color3.fromRGB(192, 194, 198), Color3.fromRGB(142, 146, 154))
				elseif tKey == "Jungle" then
					h.driveSparks.Color = ColorSequence.new(Color3.fromRGB(154, 112, 70), Color3.fromRGB(102, 74, 46))
				elseif tKey == "Desert" then
					h.driveSparks.Color = ColorSequence.new(Color3.fromRGB(242, 212, 144), Color3.fromRGB(196, 152, 92))
				elseif tKey == "Snow" then
					h.driveSparks.Color = ColorSequence.new(Color3.fromRGB(244, 250, 255), Color3.fromRGB(194, 224, 248))
				elseif tKey == "Mud" then
					h.driveSparks.Color = ColorSequence.new(Color3.fromRGB(104, 76, 48), Color3.fromRGB(58, 42, 28))
				elseif tKey == "Rocky" then
					h.driveSparks.Color = ColorSequence.new(Color3.fromRGB(176, 180, 188), Color3.fromRGB(118, 122, 132))
				else -- Lava
					h.driveSparks.Color = ColorSequence.new(Color3.fromRGB(132, 102, 92), Color3.fromRGB(72, 58, 56))
				end
			end
			terrainMult = if tKey == "Road" then 0.35 elseif tKey == "Mud" or tKey == "Desert" then 1.15 else 0.85
		elseif h.isInferno or h.isThunder then
			local z = pos.Z
			local bKey = if z > 2900 then "Lava" elseif z > 2100 then "Snow" elseif z > 1350 then "Savanna" elseif z > 650 then "Mud" elseif z > 160 then "Jungle" else "Normal"
			if bKey ~= h.lastTerrainBiome then
				h.lastTerrainBiome = bKey
				if bKey == "Lava" then
					h.driveSparks.Color = if h.isThunder then ColorSequence.new(THUNDER_CYAN, INFERNO_ORANGE) else ColorSequence.new(INFERNO_GOLD, INFERNO_RED)
				elseif bKey == "Snow" then
					h.driveSparks.Color = ColorSequence.new(Color3.fromRGB(240, 250, 255), Color3.fromRGB(168, 214, 245))
				elseif bKey == "Savanna" then
					h.driveSparks.Color = ColorSequence.new(Color3.fromRGB(248, 212, 134), Color3.fromRGB(184, 132, 68))
				elseif bKey == "Mud" then
					h.driveSparks.Color = ColorSequence.new(Color3.fromRGB(118, 92, 62), Color3.fromRGB(64, 48, 32))
				elseif bKey == "Jungle" then
					h.driveSparks.Color = if h.isThunder then ColorSequence.new(Color3.fromRGB(196, 186, 152), Color3.fromRGB(118, 132, 86)) else ColorSequence.new(INFERNO_ORANGE, Color3.fromRGB(132, 92, 58))
				else
					h.driveSparks.Color = if h.isThunder then ColorSequence.new(THUNDER_CYAN, THUNDER_YELLOW) else ColorSequence.new(INFERNO_ORANGE, Color3.fromRGB(132, 92, 58))
				end
			end
			if bKey == "Lava" then
				terrainMult = 1.45
			elseif h.isThunder then
				terrainMult = 0.78
			end
		end
		h.driveSparks.Enabled = if h.isCyber
			then (h.brakeGlowAlpha > 0.15 and not lowVFXMode)
			else ((isDriving or ((h.isInferno or h.isThunder or h.isRally) and h.brakeGlowAlpha > 0.15)) and (not lowVFXMode))
		h.driveSparks.Rate = (if h.isDivine then 5 + math.clamp(-accel * 0.18, 0, 15) elseif h.isCyber then 14 * h.brakeGlowAlpha elseif h.isRally then (8 + speedNorm * 10 + h.brakeGlowAlpha * 6) * terrainMult else (14 + speedNorm * 14) * terrainMult) * vfxScale
	end
	-- Bounded Self-Cleaning Rally Skid Marks on Hard Braking / Lateral Slip!
	if h.isRally then
		if #h.skidPool > 0 then
			updateSkidFades(h, now)
		end
		local slipping = ((h.brakeGlowAlpha > 0.35 and h.smoothSpeed > 12) or (math.abs(h.steerAngle) > math.rad(16) and h.smoothSpeed > 30))
		if slipping and (now - h.lastSkidAt) >= 0.09 and not lowVFXMode and not isMidLOD then
			h.lastSkidAt = now
			spawnSkidPair(h, groundBaseCF, now)
		end
	end
	if h.chassisFlow then
		h.chassisFlow.Enabled = isDriving and (not lowVFXMode) and (not isMidLOD)
		h.chassisFlow.Rate = (if h.isThunder then (6 + speedNorm * 7) else (10 + speedNorm * 10)) * vfxScale
	end
	if h.speedStreaks then
		h.speedStreaks.Enabled = isHighSpeed and (not isMidLOD)
		h.speedStreaks.Rate = (if h.isRally then (if isBoosting then 16 else 8) elseif h.isCyber then (if isBoosting then 20 else 10) elseif h.isThunder then (if isBoosting then 28 else 16) elseif isBoosting then 38 else 24) * vfxScale
	end
	for _, em in ipairs(h.nosFlameEmitters) do
		if h.isInferno then
			-- Adaptive volcanic twin flame exhaust: small flame in Idle -> roaring flame in Drive/High-Speed -> Overdrive burst!
			em.Enabled = not (lowVFXMode and isMidLOD)
			local baseRate = tonumber(em:GetAttribute("BoostRate")) or 44
			local flameLevel = if isBoosting then 1.0 elseif isHighSpeed then 0.72 elseif isDriving then 0.48 else 0.24
			flameLevel *= (1 - h.brakeGlowAlpha * 0.45)
			em.Rate = math.max(4, baseRate * flameLevel * vfxScale)
			local spdLo = (4.5 + flameLevel * 9.5) * h.scale
			local spdHi = (7.0 + flameLevel * 12.0) * h.scale
			em.Speed = NumberRange.new(spdLo, spdHi)
			em.Lifetime = NumberRange.new(0.20 + flameLevel * 0.24, 0.30 + flameLevel * 0.28)
		elseif h.isThunder or h.isCyber then
			-- Side/Rear electrical energy exhaust vents: off in Idle -> short stream in Drive -> Overdrive burst (dims on braking!)
			em.Enabled = isDriving and (h.brakeGlowAlpha < 0.65) and not (lowVFXMode and isMidLOD)
			if em.Enabled then
				local baseRate = tonumber(em:GetAttribute("BoostRate")) or 30
				local ventLvl = (if isBoosting then 1.0 elseif isHighSpeed then 0.60 else 0.30) * (1 - h.brakeGlowAlpha * 0.65)
				em.Rate = math.max(3, baseRate * ventLvl * vfxScale)
				em.Speed = NumberRange.new((6.5 + ventLvl * 10) * h.scale, (10.5 + ventLvl * 13) * h.scale)
			end
		else
			em.Enabled = isBoosting
			if isBoosting then
				local baseRate = tonumber(em:GetAttribute("BoostRate")) or 40
				em.Rate = baseRate * vfxScale
			end
		end
	end
	local showNosSmoke = (if h.isRally then true else (isBoosting or (h.isInferno and h.brakeGlowAlpha > 0.15))) and (not lowVFXMode) and (not isMidLOD)
	for _, em in ipairs(h.nosSmokeEmitters) do
		em.Enabled = showNosSmoke
		if showNosSmoke then
			local baseRate = tonumber(em:GetAttribute("BoostRate")) or 30
			if h.isRally then
				local smokeLvl = if isBoosting then 0.90 elseif isHighSpeed then 0.72 elseif isDriving then (0.42 + accelGlow * 0.30) else 0.24
				smokeLvl *= (1 - h.brakeGlowAlpha * 0.55)
				em.Rate = math.max(3, baseRate * smokeLvl * vfxScale)
			else
				em.Rate = baseRate * (if isBoosting then 1.0 else 0.55) * vfxScale
			end
		end
	end
	local showEyeEmbers = (not lowVFXMode) and (not isMidLOD)
	for _, em in ipairs(h.eyeEmberEmitters) do
		em.Enabled = showEyeEmbers
		if showEyeEmbers then
			em.Rate = (8 + (if isBoosting then 6 else 0)) * vfxScale
		end
	end
	local showArcs = (if h.isThunder then true else isHighSpeed) and (not lowVFXMode) and (not isMidLOD)
	for aIdx, bm in ipairs(h.arcBeams) do
		bm.Enabled = showArcs
		if showArcs then
			if h.isThunder then
				-- Short, controlled hood coil electrical arcs (gentle in idle -> snappy crackling on accel/overdrive!)
				local arcAmp = (0.10 + speedNorm * 0.08 + accelGlow * 0.08) * h.scale
				local jitter = math.sin(now * (24 + speedNorm * 16) + aIdx * 3.1) * arcAmp
				bm.CurveSize0 = 0.12 * h.scale + jitter
				bm.CurveSize1 = -0.12 * h.scale - jitter * 0.75
				local w = (if isBoosting then 0.32 elseif isHighSpeed then 0.22 elseif isDriving then 0.15 else 0.08) * h.scale
				bm.Width0 = w
				bm.Width1 = w
				bm.TextureSpeed = 2.6 + speedNorm * 3.2 + (if isBoosting then 3.0 else 0)
			else
				local jitter = math.sin(now * 28 + aIdx * 3.1) * 0.55 * h.scale
				bm.CurveSize0 = 0.45 * h.scale + jitter
				bm.CurveSize1 = -0.35 * h.scale - jitter * 0.7
				bm.Width0 = (if h.isDivine then (if isBoosting then 0.22 else 0.10) elseif isBoosting then 0.78 else 0.52) * h.scale
			end
		end
	end

	-- Dynamic Lights (disabled on Low VFX)
	if h.haloLight then
		h.haloLight.Brightness = if lowVFXMode then 0 else (2.0 + speedNorm * 0.9 + (if isBoosting then 1.0 else 0))
	end
	local eyeBright = if lowVFXMode then 0 elseif h.isRally then (1.45 * h.spawnAlpha) elseif h.isDivine or h.isCosmic or h.isThunder or h.isCyber then ((if h.isCyber then 1.35 else 1.7) + accelGlow * 0.85 + (if isBoosting then 0.55 else 0)) * h.spawnAlpha else (2.8 + accelGlow * 1.4 + (if isBoosting then 0.8 else 0))
	for _, lt in ipairs(h.eyeLights) do
		lt.Brightness = eyeBright
	end
	if h.boostLight then
		if lowVFXMode then
			h.boostLight.Brightness = 0
		elseif h.isCosmic or h.isInferno or h.isThunder or h.isCyber then
			-- Soft thruster/vent glow while idle, rising with speed & surging on Boost / Overdrive!
			h.boostLight.Brightness = if isBoosting then (if h.isCyber then 2.4 elseif h.isThunder then 3.0 else 3.6) else ((if h.isInferno then 1.05 elseif h.isCyber then 0.45 elseif h.isThunder then 0.55 else 0.75) + speedNorm * (if h.isCyber then 0.90 else 1.15)) * (1 - h.brakeGlowAlpha * 0.45)
		else
			h.boostLight.Brightness = if isBoosting then 3.4 else 0
		end
	end

	-- 8. SPEED-SYNCHRONIZED 3-LAYER AUDIO (Idle Hover + Driving Turbine + Cosmic Hum + NOS Afterburner + Air-Brake)
	local distVol = if h.isLocal then 1.0 else math.clamp(1 - (distToCam / 90), 0, 1)
	local driverFactor = if h.isLocal then 1.0 else 0.40
	local spawnMix = if h.spawning then h.spawnAlpha else 1.0
	local driveAlpha = math.clamp((h.smoothSpeed - 1.5) / 22, 0, 1)
	local accelSurge = math.clamp(math.max(0, accel) / 60, 0, 0.25)

	if h.idleSound then
		if not h.idleSound.IsPlaying and distVol > 0.01 then
			h.idleSound:Play()
		end
		h.idleSound.PlaybackSpeed = math.clamp(0.76 + driveAlpha * 0.24 + speedNorm * 0.14, 0.72, 1.25)
		h.idleSound.Volume = (0.36 * (1 - driveAlpha * 0.45)) * distVol * driverFactor * spawnMix
	end
	if h.driveSound then
		if not h.driveSound.IsPlaying and distVol > 0.01 then
			h.driveSound:Play()
		end
		-- Sporty rally gear-shift sawtooth RPM modulation for Rally Sport
		local gearMod = if h.isRally then ((speedNorm * 3.0) % 1.0) * 0.22 - 0.10 else 0
		h.driveSound.PlaybackSpeed = math.clamp(
			0.68 + speedNorm * 0.68 + gearMod + accelSurge * 0.45 + (if isBoosting then 0.34 else 0),
			0.65,
			1.92
		)
		h.driveSound.Volume = (
			driveAlpha * (0.24 + math.min(1.2, speedNorm) * 0.30)
			+ accelSurge * 0.16
			+ (if isBoosting then 0.14 else 0)
		) * distVol * driverFactor * spawnMix
	end
	if h.energyHum then
		if not h.energyHum.IsPlaying and distVol > 0.01 then
			h.energyHum:Play()
		end
		h.energyHum.PlaybackSpeed = math.clamp(0.82 + speedNorm * 0.42 + (if isBoosting then 0.30 else 0), 0.78, 1.60)
		h.energyHum.Volume = (0.14 + speedNorm * 0.14 + (if isBoosting then 0.14 else 0)) * distVol * driverFactor * spawnMix
	end
	if h.boostBurnSound then
		local targetBoostAudio = if isBoosting then 1.0 else 0.0
		local boostRate = if isBoosting then 14 else 4.5
		h.boostAudioAlpha += (targetBoostAudio - h.boostAudioAlpha) * math.min(1, dt * boostRate)
		if h.boostAudioAlpha > 0.015 and distVol > 0.01 then
			if not h.boostBurnSound.IsPlaying then
				h.boostBurnSound.TimePosition = 0.05
				h.boostBurnSound:Play()
			end
			h.boostBurnSound.PlaybackSpeed = math.clamp(1.08 + speedNorm * 0.22 + h.boostAudioAlpha * 0.14, 1.0, 1.65)
			h.boostBurnSound.Volume = (0.64 * h.boostAudioAlpha) * distVol * driverFactor
		elseif h.boostBurnSound.IsPlaying then
			h.boostBurnSound.Volume = 0
			h.boostBurnSound:Stop()
		end
	end
	if h.brakeSound then
		if h.brakeStopAt > 0 and now >= h.brakeStopAt then
			h.brakeStopAt = 0
			if h.brakeSound.IsPlaying then
				h.brakeSound:Stop()
			end
		end
		if accel < -36 and h.prevSpeed > 22 and (now - h.lastBrakeAt) > 0.85 and distVol > 0.05 then
			h.lastBrakeAt = now
			h.brakeStopAt = now + 0.52
			h.brakeSound.TimePosition = 0.08
			h.brakeSound.Volume = 0.34 * distVol * driverFactor
			h.brakeSound:Play()
		end
	end
end

function PrimordialVehicleController.CleanupAll()
	for p in pairs(activeHandles) do
		PrimordialVehicleController.Unregister(p, false)
	end
	restoreDriverFov(true)
end

return PrimordialVehicleController
