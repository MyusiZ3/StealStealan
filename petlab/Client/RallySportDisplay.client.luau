--!strict
local RunService = game:GetService("RunService")

local folder = workspace:WaitForChild("VehicleShowroom")
local exhibitName = "Slot_11_RallySport"
local slotCenter = Vector3.new(218, 2, 84)

type TrackedGroup = {
	model: Model,
	base: CFrame,
	kind: string,
	side: number,
}

local groups: { TrackedGroup } = {}
local brakeParts: { BasePart } = {}
local reverseParts: { BasePart } = {}
local smokeEmitters: { ParticleEmitter } = {}
local flameEmitters: { ParticleEmitter } = {}
local dustEmitters: { ParticleEmitter } = {}
local streakEmitters: { ParticleEmitter } = {}
local boostBursts: { ParticleEmitter } = {}
local wasBoosting = false

local function track(model: Instance)
	if model.Name ~= exhibitName or not model:IsA("Model") then
		return
	end
	table.clear(groups)
	table.clear(brakeParts)
	table.clear(reverseParts)
	table.clear(smokeEmitters)
	table.clear(flameEmitters)
	table.clear(dustEmitters)
	table.clear(streakEmitters)
	table.clear(boostBursts)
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
		if desc:IsA("BasePart") then
			if desc:GetAttribute("BrakeLightPart") == true then
				table.insert(brakeParts, desc)
			elseif desc:GetAttribute("ReverseLightPart") == true then
				table.insert(reverseParts, desc)
			end
		elseif desc:IsA("ParticleEmitter") then
			if desc.Name == "NOSBoostSmoke" then
				table.insert(smokeEmitters, desc)
			elseif desc.Name == "NOSBoostFlame" then
				table.insert(flameEmitters, desc)
			elseif desc.Name == "DriveGroundParticles" then
				table.insert(dustEmitters, desc)
			elseif desc.Name == "HighSpeedStreaks" then
				table.insert(streakEmitters, desc)
			elseif desc.Name == "BoostEnergyBurst" then
				table.insert(boostBursts, desc)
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
	-- Showcase cycle (10s): 0-2.2s Idle -> 2.2-5.0s Driving -> 5.0-6.8s Rally Boost -> 6.8-8.4s Braking -> 8.4-10.0s Reversing!
	local phase = elapsed % 10
	local isDriving = phase >= 2.2 and phase < 6.8
	local isBoost = phase >= 5.0 and phase < 6.8
	local isBraking = phase >= 6.8 and phase < 8.4
	local isReversing = phase >= 8.4

	if isBoost and not wasBoosting then
		for _, em in ipairs(boostBursts) do
			em:Emit(10)
		end
	end
	wasBoosting = isBoost

	for idx, g in ipairs(groups) do
		if g.kind == "Wheel" then
			if isDriving then
				local spin = -elapsed * (if isBoost then 8.0 else 4.2)
				g.model:PivotTo(g.base * CFrame.Angles(spin, 0, 0))
			elseif isReversing then
				g.model:PivotTo(g.base * CFrame.Angles(elapsed * 2.4, 0, 0))
			end
		elseif g.kind == "Shock" then
			local comp = if isDriving then math.sin(elapsed * 12 + idx) * 0.04 else 0
			g.model:PivotTo(g.base * CFrame.new(0, comp, 0))
		end
	end

	for _, bp in ipairs(brakeParts) do
		bp.Material = if isBraking then Enum.Material.Neon else Enum.Material.SmoothPlastic
		bp.Color = if isBraking then Color3.new(1, 1, 1) else Color3.fromRGB(160, 56, 56)
	end
	for _, rp in ipairs(reverseParts) do
		rp.Material = if isReversing then Enum.Material.Neon else Enum.Material.SmoothPlastic
		rp.Color = if isReversing then Color3.new(1, 1, 1) else Color3.fromRGB(96, 104, 118)
	end

	for _, em in ipairs(smokeEmitters) do
		em.Enabled = true
		em.Rate = if isBoost then 18 elseif isDriving then 11 elseif isBraking then 4 else 6
	end
	for _, em in ipairs(flameEmitters) do
		em.Enabled = isBoost
		em.Rate = if isBoost then 22 else 0
	end
	for _, em in ipairs(dustEmitters) do
		em.Enabled = isDriving or isBraking
		em.Rate = if isBoost then 14 elseif isDriving then 9 else 6
	end
	for _, em in ipairs(streakEmitters) do
		em.Enabled = isBoost
		em.Rate = if isBoost then 12 else 0
	end
end)
