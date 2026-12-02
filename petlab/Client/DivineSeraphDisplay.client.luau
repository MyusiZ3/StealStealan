--!strict
local RunService = game:GetService("RunService")

local folder = workspace:WaitForChild("VehicleShowroom")
local exhibitName = "Slot_06_DivineSeraph"
local slotCenter = Vector3.new(108, 2, 84)

type TrackedGroup = {
	model: Model,
	base: CFrame,
	kind: string,
	side: number,
}

local groups: { TrackedGroup } = {}
local nosFlames: { ParticleEmitter } = {}
local speedStreaks: { ParticleEmitter } = {}
local boostBursts: { ParticleEmitter } = {}
local boostLights: { PointLight } = {}
local eyeLights: { PointLight } = {}
local haloLights: { PointLight } = {}
local arcBeams: { Beam } = {}
local wasBoosting = false

local function track(model: Instance)
	if model.Name ~= exhibitName or not model:IsA("Model") then
		return
	end
	table.clear(groups)
	table.clear(nosFlames)
	table.clear(speedStreaks)
	table.clear(boostBursts)
	table.clear(boostLights)
	table.clear(eyeLights)
	table.clear(haloLights)
	table.clear(arcBeams)
	wasBoosting = false

	local wheels = model:FindFirstChild("Wheels")
	if wheels then
		for _, w in ipairs(wheels:GetChildren()) do
			if w:IsA("Model") then
				table.insert(groups, { model = w, base = w:GetPivot(), kind = "Wheel", side = 0 })
			end
		end
	end

	local body = model:FindFirstChild("Body")
	local wings = if body then body:FindFirstChild("RearWings") else nil
	if wings then
		for _, wing in ipairs(wings:GetChildren()) do
			if wing:IsA("Model") then
				local side = tonumber(wing:GetAttribute("WingSide")) or (if wing.Name == "LeftWing" then -1 else 1)
				table.insert(groups, { model = wing, base = wing:GetPivot(), kind = "Wing", side = side })
			end
		end
	end

	local anims = model:FindFirstChild("Animations")
	if anims then
		local halo = anims:FindFirstChild("Halo")
		if halo and halo:IsA("Model") then
			table.insert(groups, { model = halo, base = halo:GetPivot(), kind = "Halo", side = 0 })
		end
		local vortex = anims:FindFirstChild("Vortex")
		if vortex and vortex:IsA("Model") then
			table.insert(groups, { model = vortex, base = vortex:GetPivot(), kind = "Vortex", side = 0 })
		end
		local sigil = anims:FindFirstChild("GroundSigil")
		if sigil and sigil:IsA("Model") then
			table.insert(groups, { model = sigil, base = sigil:GetPivot(), kind = "Sigil", side = 0 })
		end
		local floats = anims:FindFirstChild("FloatingCrystals")
		if floats then
			for _, f in ipairs(floats:GetChildren()) do
				if f:IsA("Model") then
					table.insert(groups, { model = f, base = f:GetPivot(), kind = "Crystal", side = 0 })
				end
			end
		end
	end

	for _, desc in ipairs(model:GetDescendants()) do
		if desc:IsA("ParticleEmitter") then
			if desc.Name == "NOSBoostFlame" then
				table.insert(nosFlames, desc)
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
				table.insert(haloLights, desc)
			end
		elseif desc:IsA("Beam") and (desc.Name == "RearArcL" or desc.Name == "RearArcR") then
			table.insert(arcBeams, desc)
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
				em.Rate = 24 + 24 * boost
			end
		end
	end
	for _, em in ipairs(speedStreaks) do
		if em.Parent then
			em.Enabled = isBoosting
			if isBoosting then
				em.Rate = 16 + 18 * boost
			end
		end
	end
	for _, lt in ipairs(boostLights) do
		if lt.Parent then
			lt.Enabled = isBoosting
			lt.Brightness = 1.4 + 2.2 * boost
		end
	end
	local eyePulse = 1.8 + 0.5 * math.sin(now * 4.5) + 0.9 * boost
	for _, lt in ipairs(eyeLights) do
		if lt.Parent then
			lt.Brightness = eyePulse
		end
	end
	local haloPulse = 2.0 + 0.6 * math.sin(now * 3.0) + 1.0 * boost
	for _, lt in ipairs(haloLights) do
		if lt.Parent then
			lt.Brightness = haloPulse
		end
	end
	for _, bm in ipairs(arcBeams) do
		if bm.Parent then
			bm.Enabled = isBoosting
			bm.Width0 = 0.12 + 0.10 * boost
		end
	end

	for _, item in ipairs(groups) do
		if not item.model.Parent then
			continue
		end
		local rot = CFrame.identity
		if item.kind == "Wheel" then
			rot = CFrame.Angles(-math.pi * 8 * math.clamp((t - 0.29) / 0.71, 0, 1) ^ 1.45, 0, 0)
		elseif item.kind == "Halo" then
			rot = CFrame.Angles(0, 2 * math.pi * t, 0)
		elseif item.kind == "Vortex" then
			rot = CFrame.Angles(0, -4 * math.pi * t, 0)
		elseif item.kind == "Sigil" then
			rot = CFrame.Angles(0, 0.5 * math.pi * t, 0)
		elseif item.kind == "Crystal" then
			rot = CFrame.new(0, 0.18 * (1 - math.cos(4 * math.pi * t)), 0) * CFrame.Angles(0, 2 * math.pi * t, 0)
		elseif item.kind == "Wing" then
			-- Symmetrical outward wing flare on boost + gentle celestial idle breathing
			rot = CFrame.Angles(0, 0, -item.side * (0.42 * boost + 0.03 * math.sin(now * 1.8)))
		end
		item.model:PivotTo(item.base * rot)
	end
end)
