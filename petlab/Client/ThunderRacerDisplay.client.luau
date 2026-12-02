--!strict
local RunService = game:GetService("RunService")

local folder = workspace:WaitForChild("VehicleShowroom")
local exhibitName = "Slot_09_ThunderRacer"
local slotCenter = Vector3.new(174, 2, 84)

type TrackedGroup = {
	model: Model,
	base: CFrame,
	kind: string,
	idx: number,
}

local groups: { TrackedGroup } = {}
local coilNeons: { { part: BasePart, idx: number } } = {}
local arcBeams: { Beam } = {}
local ventEmitters: { ParticleEmitter } = {}
local speedStreaks: { ParticleEmitter } = {}
local boostBursts: { ParticleEmitter } = {}
local boostLights: { PointLight } = {}
local headLights: { PointLight } = {}
local wasBoosting = false

local C_BLUE = Color3.fromRGB(36, 134, 255)
local C_CYAN = Color3.fromRGB(42, 238, 255)

local function track(model: Instance)
	if model.Name ~= exhibitName or not model:IsA("Model") then
		return
	end
	table.clear(groups)
	table.clear(coilNeons)
	table.clear(arcBeams)
	table.clear(ventEmitters)
	table.clear(speedStreaks)
	table.clear(boostBursts)
	table.clear(boostLights)
	table.clear(headLights)
	wasBoosting = false

	local wheels = model:FindFirstChild("Wheels")
	if wheels then
		for _, w in ipairs(wheels:GetChildren()) do
			if w:IsA("Model") then
				table.insert(groups, { model = w, base = w:GetPivot(), kind = "Wheel", idx = 0 })
			end
		end
	end

	local anims = model:FindFirstChild("Animations")
	if anims then
		local sigil = anims:FindFirstChild("GroundSigil")
		if sigil and sigil:IsA("Model") then
			table.insert(groups, { model = sigil, base = sigil:GetPivot(), kind = "Sigil", idx = 0 })
		end
		local coils = anims:FindFirstChild("EngineCoils")
		if coils then
			for _, c in ipairs(coils:GetChildren()) do
				if c:IsA("Model") then
					local ci = tonumber(c:GetAttribute("CoilIndex")) or 1
					table.insert(groups, { model = c, base = c:GetPivot(), kind = "EngineCoil", idx = ci })
				end
			end
		end
		local rotor = anims:FindFirstChild("EngineRotor")
		if rotor and rotor:IsA("Model") then
			table.insert(groups, { model = rotor, base = rotor:GetPivot(), kind = "EngineRotor", idx = 0 })
		end
		local spoiler = anims:FindFirstChild("RearSpoiler")
		if spoiler and spoiler:IsA("Model") then
			table.insert(groups, { model = spoiler, base = spoiler:GetPivot(), kind = "RearSpoiler", idx = 0 })
		end
	end

	for _, desc in ipairs(model:GetDescendants()) do
		if desc:IsA("BasePart") and desc:GetAttribute("CoilNeon") == true then
			table.insert(coilNeons, {
				part = desc,
				idx = tonumber(desc:GetAttribute("CoilIndex")) or 1,
			})
		elseif desc:IsA("Beam") and (desc.Name == "RearArcL" or desc.Name == "RearArcR") then
			table.insert(arcBeams, desc)
		elseif desc:IsA("ParticleEmitter") then
			if desc.Name == "NOSBoostFlame" then
				table.insert(ventEmitters, desc)
			elseif desc.Name == "HighSpeedStreaks" then
				table.insert(speedStreaks, desc)
			elseif desc.Name == "BoostEnergyBurst" then
				table.insert(boostBursts, desc)
			end
		elseif desc:IsA("PointLight") then
			if desc.Name == "BoostExhaustLight" then
				table.insert(boostLights, desc)
			elseif desc.Name == "DragonEyeLight" then
				table.insert(headLights, desc)
			end
		end
	end
end

local existing = folder:FindFirstChild(exhibitName)
if existing then
	track(existing)
end
folder.ChildAdded:Connect(track)
folder.ChildRemoved:Connect(function(child)
	if child.Name == exhibitName then
		table.clear(groups)
	end
end)

local elapsed = 0
RunService.Heartbeat:Connect(function(dt: number)
	if #groups == 0 then
		return
	end
	local cam = workspace.CurrentCamera
	if cam and (cam.CFrame.Position - slotCenter).Magnitude > 140 then
		return
	end

	elapsed += dt
	-- Showcase cycle (10s): 0-2.5s Idle -> 2.5-5.2s Driving -> 5.2-7.2s High-Speed -> 7.2-8.7s Thunder Overdrive -> 8.7-10.0s Air-Brake!
	local phase = elapsed % 10
	local isDriving = phase >= 2.5 and phase < 8.7
	local isHighSpeed = phase >= 5.2 and phase < 8.7
	local isOverdrive = phase >= 7.2 and phase < 8.7
	local isBraking = phase >= 8.7

	if isOverdrive and not wasBoosting then
		for _, em in ipairs(boostBursts) do
			em:Emit(18)
		end
	end
	wasBoosting = isOverdrive

	local speedFactor = if isOverdrive then 2.4 elseif isHighSpeed then 1.6 elseif isDriving then 1.0 else 0.12
	local targetSpoilerDeg = if isBraking then -15 elseif isOverdrive then 16 elseif isHighSpeed then 11 elseif isDriving then 5 else 0
	local targetSpoilerLift = if isBraking then 0.16 elseif isOverdrive then 0.20 elseif isHighSpeed then 0.13 elseif isDriving then 0.06 else 0

	for _, g in ipairs(groups) do
		if g.kind == "Wheel" then
			if isDriving or isBraking then
				local spin = -elapsed * (if isOverdrive then 8.5 elseif isHighSpeed then 6.0 elseif isBraking then 1.8 else 3.8)
				g.model:PivotTo(g.base * CFrame.Angles(spin, 0, 0))
			end
		elseif g.kind == "EngineCoil" then
			local vib = math.sin(elapsed * 42 + g.idx * 1.4) * (0.010 * speedFactor)
			g.model:PivotTo(g.base * CFrame.new(0, vib, 0))
		elseif g.kind == "EngineRotor" then
			g.model:PivotTo(g.base * CFrame.Angles(0, 0, elapsed * (2.6 + speedFactor * 3.8)))
		elseif g.kind == "RearSpoiler" then
			g.model:PivotTo(g.base * CFrame.new(0, targetSpoilerLift, 0) * CFrame.Angles(math.rad(targetSpoilerDeg), 0, 0))
		elseif g.kind == "Sigil" then
			g.model:PivotTo(g.base * CFrame.Angles(0, elapsed * 0.65, 0))
		end
	end

	-- Sequential cyan energy pulse wave across EngineCoils 1 -> 2 -> 3
	local waveFreq = 2.6 + speedFactor * 3.6
	for _, cn in ipairs(coilNeons) do
		local w = 0.5 + 0.5 * math.sin(elapsed * waveFreq - cn.idx * 1.45)
		cn.part.Color = C_BLUE:Lerp(C_CYAN, 0.35 + w * 0.65):Lerp(Color3.new(1, 1, 1), w * (if isOverdrive then 0.65 else 0.35))
	end

	for aIdx, bm in ipairs(arcBeams) do
		bm.Enabled = true
		local jitter = math.sin(elapsed * 32 + aIdx * 2.9) * 0.18
		bm.CurveSize0 = 0.14 + jitter
		bm.CurveSize1 = -0.14 - jitter * 0.8
		local w = if isOverdrive then 0.30 elseif isHighSpeed then 0.22 elseif isDriving then 0.16 else 0.09
		bm.Width0 = w
		bm.Width1 = w
	end

	for _, em in ipairs(ventEmitters) do
		em.Enabled = isDriving
		em.Rate = if isOverdrive then 34 elseif isHighSpeed then 20 else 10
	end
	for _, em in ipairs(speedStreaks) do
		em.Enabled = isHighSpeed
		em.Rate = if isOverdrive then 28 else 14
	end
	for _, lt in ipairs(boostLights) do
		lt.Brightness = if isOverdrive then 3.2 elseif isHighSpeed then 2.0 elseif isDriving then 1.2 else 0.5
	end
	for _, lt in ipairs(headLights) do
		lt.Brightness = if isOverdrive then 2.8 else 1.8
	end
end)
