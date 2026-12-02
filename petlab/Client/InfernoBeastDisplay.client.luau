--!strict
local RunService = game:GetService("RunService")

local folder = workspace:WaitForChild("VehicleShowroom")
local exhibitName = "Slot_08_InfernoBeast"
local slotCenter = Vector3.new(152, 2, 84)

type TrackedGroup = {
	model: Model,
	base: CFrame,
	kind: string,
	side: number,
}

local groups: { TrackedGroup } = {}
local nosFlames: { ParticleEmitter } = {}
local nosSmokes: { ParticleEmitter } = {}
local speedStreaks: { ParticleEmitter } = {}
local boostBursts: { ParticleEmitter } = {}
local boostLights: { PointLight } = {}
local eyeLights: { PointLight } = {}
local engineLights: { PointLight } = {}
local wasBoosting = false

local function track(model: Instance)
	if model.Name ~= exhibitName or not model:IsA("Model") then
		return
	end
	table.clear(groups)
	table.clear(nosFlames)
	table.clear(nosSmokes)
	table.clear(speedStreaks)
	table.clear(boostBursts)
	table.clear(boostLights)
	table.clear(eyeLights)
	table.clear(engineLights)
	wasBoosting = false

	local wheels = model:FindFirstChild("Wheels")
	if wheels then
		for _, w in ipairs(wheels:GetChildren()) do
			if w:IsA("Model") then
				table.insert(groups, { model = w, base = w:GetPivot(), kind = "Wheel", side = 0 })
			end
		end
	end

	local anims = model:FindFirstChild("Animations")
	if anims then
		local sigil = anims:FindFirstChild("GroundSigil")
		if sigil and sigil:IsA("Model") then
			table.insert(groups, { model = sigil, base = sigil:GetPivot(), kind = "Sigil", side = 0 })
		end
		local cores = anims:FindFirstChild("WheelCores")
		if cores then
			for _, c in ipairs(cores:GetChildren()) do
				if c:IsA("Model") then
					table.insert(groups, { model = c, base = c:GetPivot(), kind = "WheelCore", side = 0 })
				end
			end
		end
		local engCores = anims:FindFirstChild("EngineCores")
		if engCores then
			for _, e in ipairs(engCores:GetChildren()) do
				if e:IsA("Model") then
					local side = tonumber(e:GetAttribute("EngineSide")) or (if e.Name == "LeftEngineCore" then -1 else 1)
					table.insert(groups, { model = e, base = e:GetPivot(), kind = "EngineCore", side = side })
				end
			end
		end
		local shocks = anims:FindFirstChild("Suspension")
		if shocks then
			for _, s in ipairs(shocks:GetChildren()) do
				if s:IsA("Model") then
					local side = tonumber(s:GetAttribute("WheelSide")) or 1
					table.insert(groups, { model = s, base = s:GetPivot(), kind = "Shock", side = side })
				end
			end
		end
	end

	for _, desc in ipairs(model:GetDescendants()) do
		if desc:IsA("ParticleEmitter") then
			if desc.Name == "NOSBoostFlame" then
				table.insert(nosFlames, desc)
			elseif desc.Name == "NOSBoostSmoke" then
				table.insert(nosSmokes, desc)
			elseif desc.Name == "HighSpeedStreaks" then
				table.insert(speedStreaks, desc)
			elseif desc.Name == "BoostEnergyBurst" then
				table.insert(boostBursts, desc)
			end
		elseif desc:IsA("PointLight") then
			if desc.Name == "BoostExhaustLight" then
				table.insert(boostLights, desc)
			elseif desc.Name == "DragonEyeLight" then
				table.insert(eyeLights, desc)
			elseif desc.Name == "HaloCosmicLight" then
				table.insert(engineLights, desc)
			end
		end
	end
end

folder.ChildAdded:Connect(track)
local initial = folder:FindFirstChild(exhibitName)
if initial then
	track(initial)
end

local elapsed = 0
RunService.RenderStepped:Connect(function(dt)
	elapsed += dt
	if elapsed < 1 / 30 then
		return
	end
	elapsed = 0

	local cam = workspace.CurrentCamera
	if not cam or (cam.CFrame.Position - slotCenter).Magnitude > 200 then
		return
	end

	local now = workspace:GetServerTimeNow()
	local t = (now % 6) / 6
	local boost = math.clamp(math.min((t - 0.31) / 0.18, (0.98 - t) / 0.23), 0, 1)
	local isBoosting = boost > 0.08

	if isBoosting and not wasBoosting then
		for _, em in ipairs(boostBursts) do
			if em.Parent then em:Emit(22) end
		end
	end
	wasBoosting = isBoosting

	for _, em in ipairs(nosFlames) do
		if em.Parent then
			em.Enabled = true
			em.Rate = 12 + 34 * boost
			em.Speed = NumberRange.new(5 + 9 * boost, 8 + 11 * boost)
			em.Lifetime = NumberRange.new(0.22 + 0.22 * boost, 0.32 + 0.24 * boost)
		end
	end
	for _, em in ipairs(nosSmokes) do
		if em.Parent then
			em.Enabled = isBoosting
			if isBoosting then em.Rate = 12 + 12 * boost end
		end
	end
	for _, em in ipairs(speedStreaks) do
		if em.Parent then
			em.Enabled = isBoosting
			if isBoosting then em.Rate = 16 + 18 * boost end
		end
	end
	for _, lt in ipairs(boostLights) do
		if lt.Parent then lt.Brightness = 1.0 + 2.6 * boost end
	end
	local eyePulse = 2.0 + 0.6 * math.sin(now * 5.0) + 1.0 * boost
	for _, lt in ipairs(eyeLights) do
		if lt.Parent then lt.Brightness = eyePulse end
	end
	local engPulse = 2.0 + 0.7 * math.sin(now * 4.2) + 1.2 * boost
	for _, lt in ipairs(engineLights) do
		if lt.Parent then lt.Brightness = engPulse end
	end

	for _, item in ipairs(groups) do
		if not item.model.Parent then
			continue
		end
		local rot = CFrame.identity
		if item.kind == "Wheel" then
			rot = CFrame.Angles(-math.pi * 8 * math.clamp((t - 0.29) / 0.71, 0, 1) ^ 1.45, 0, 0)
		elseif item.kind == "WheelCore" then
			rot = CFrame.Angles(math.pi * 6 * t, 0, 0)
		elseif item.kind == "EngineCore" then
			local vib = math.sin(now * 36 + item.side) * 0.015
			rot = CFrame.new(0, vib, 0) * CFrame.Angles(item.side * math.pi * 8 * t, 0, 0)
		elseif item.kind == "Shock" then
			local comp = math.sin(now * 9 + item.side) * 0.04 * boost
			rot = CFrame.new(0, comp, 0) * CFrame.Angles(0, 0, item.side * comp * 0.8)
		elseif item.kind == "Sigil" then
			rot = CFrame.Angles(0, 0.5 * math.pi * t, 0)
		end
		item.model:PivotTo(item.base * rot)
	end
end)
