local RunService = game:GetService("RunService")
local folder = workspace:WaitForChild("VehicleShowroom")
local exhibitName = "Slot_05_DraghonCarOptimized"
local groups = {}
local nosFlames: { ParticleEmitter } = {}
local nosSmokes: { ParticleEmitter } = {}
local speedStreaks: { ParticleEmitter } = {}
local boostBursts: { ParticleEmitter } = {}
local boostLights: { PointLight } = {}
local eyeLights: { PointLight } = {}
local wasBoosting = false

local function track(model: Instance)
	if model.Name ~= exhibitName then
		return
	end
	table.clear(groups)
	table.clear(nosFlames)
	table.clear(nosSmokes)
	table.clear(speedStreaks)
	table.clear(boostBursts)
	table.clear(boostLights)
	table.clear(eyeLights)
	wasBoosting = false

	for _, group in ipairs(model:GetChildren()) do
		if group:IsA("Model") then
			local n = group.Name
			if
				string.find(n, "Runic wheel", 1, true)
				or string.find(n, "Golden astrolabe", 1, true)
				or string.find(n, "Living nebula", 1, true)
				or string.find(n, "Apex", 1, true)
				or string.find(n, "Wing", 1, true)
				or string.find(n, "drifting spark", 1, true)
			then
				table.insert(groups, { group, group:GetPivot() })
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
	if not cam or (cam.CFrame.Position - Vector3.new(86, 2, 84)).Magnitude > 200 then
		return
	end
	local t = (workspace:GetServerTimeNow() % 6) / 6
	local boost = math.clamp(math.min((t - 0.31) / 0.18, (0.98 - t) / 0.23), 0, 1)
	local isBoosting = boost > 0.08
	if isBoosting and not wasBoosting then
		for _, em in ipairs(boostBursts) do
			if em.Parent then
				em:Emit(20)
			end
		end
		for _, em in ipairs(nosFlames) do
			if em.Parent then
				em:Emit(6)
			end
		end
	end
	wasBoosting = isBoosting

	for _, em in ipairs(nosFlames) do
		if em.Parent then
			em.Enabled = isBoosting
			if isBoosting then
				em.Rate = 24 + 20 * boost
			end
		end
	end
	for _, em in ipairs(nosSmokes) do
		if em.Parent then
			em.Enabled = isBoosting
			if isBoosting then
				em.Rate = 18 + 14 * boost
			end
		end
	end
	for _, em in ipairs(speedStreaks) do
		if em.Parent then
			em.Enabled = isBoosting
			if isBoosting then
				em.Rate = 18 + 18 * boost
			end
		end
	end
	for _, lt in ipairs(boostLights) do
		if lt.Parent then
			lt.Enabled = isBoosting
			lt.Brightness = 1.6 + 2.4 * boost
		end
	end
	local eyePulse = 3.2 + 0.8 * math.sin(workspace:GetServerTimeNow() * 5) + 1.4 * boost
	for _, lt in ipairs(eyeLights) do
		if lt.Parent then
			lt.Brightness = eyePulse
		end
	end

	for _, item in ipairs(groups) do
		local g: Model = item[1]
		local base: CFrame = item[2]
		if not g.Parent then
			continue
		end
		local n = g.Name
		local rot = CFrame.identity
		if string.find(n, "Runic wheel", 1, true) then
			rot = CFrame.Angles(-math.pi * 8 * math.clamp((t - 0.29) / 0.71, 0, 1) ^ 1.45, 0, 0)
		elseif string.find(n, "Golden astrolabe", 1, true) then
			rot = CFrame.Angles(0, 0, -2 * math.pi * t)
		elseif string.find(n, "Living nebula", 1, true) then
			rot = CFrame.Angles(0, 0, 4 * math.pi * t)
		elseif string.find(n, "Apex", 1, true) then
			rot = CFrame.new(0, 0.16 * (1 - math.cos(4 * math.pi * t)), 0) * CFrame.Angles(0, 2 * math.pi * t, 0)
		elseif string.find(n, "Wing", 1, true) then
			local dir = if string.find(n, ".001", 1, true) then -1 else 1
			rot = CFrame.Angles(0, 0, dir * 0.24 * boost)
		elseif string.find(n, "drifting spark", 1, true) then
			local phase = (tonumber(string.match(n, "(%d+)$")) or 1) * 0.14
			local cyc = (t + phase) % 1
			rot = CFrame.new(0, 0.22 * math.sin(cyc * math.pi * 2), -1.6 * cyc)
		end
		g:PivotTo(base * rot)
	end
end)
