--!strict
local RunService = game:GetService("RunService")

local folder = workspace:WaitForChild("VehicleShowroom")
local exhibitName = "Slot_10_CyberSpeedster"
local slotCenter = Vector3.new(196, 2, 84)

type TrackedGroup = {
	model: Model,
	base: CFrame,
	kind: string,
	side: number,
}

local groups: { TrackedGroup } = {}
local channelNeons: { { part: BasePart, idx: number } } = {}
local visorNeons: { BasePart } = {}
local ventEmitters: { ParticleEmitter } = {}
local speedStreaks: { ParticleEmitter } = {}
local boostBursts: { ParticleEmitter } = {}
local boostLights: { PointLight } = {}
local visorLights: { PointLight } = {}
local wasBoosting = false

local C_CYAN = Color3.fromRGB(38, 242, 255)
local C_MAGENTA = Color3.fromRGB(246, 58, 255)

local function track(model: Instance)
	if model.Name ~= exhibitName or not model:IsA("Model") then
		return
	end
	table.clear(groups)
	table.clear(channelNeons)
	table.clear(visorNeons)
	table.clear(ventEmitters)
	table.clear(speedStreaks)
	table.clear(boostBursts)
	table.clear(boostLights)
	table.clear(visorLights)
	wasBoosting = false

	local wheels = model:FindFirstChild("Wheels")
	if wheels then
		for _, w in ipairs(wheels:GetChildren()) do
			if w:IsA("Model") then
				table.insert(groups, { model = w, base = w:GetPivot(), kind = "Wheel", side = 0 })
			end
		end
	end

	local mBody = model:FindFirstChild("Body")
	local mWings = if mBody then mBody:FindFirstChild("RearWings") else nil
	if mWings then
		for _, fin in ipairs(mWings:GetChildren()) do
			if fin:IsA("Model") then
				local side = tonumber(fin:GetAttribute("WingSide")) or (if fin.Name == "LeftWing" then -1 else 1)
				table.insert(groups, { model = fin, base = fin:GetPivot(), kind = "TailFin", side = side })
			end
		end
	end

	local anims = model:FindFirstChild("Animations")
	if anims then
		local sigil = anims:FindFirstChild("GroundSigil")
		if sigil and sigil:IsA("Model") then
			table.insert(groups, { model = sigil, base = sigil:GetPivot(), kind = "Sigil", side = 0 })
		end
		local engCores = anims:FindFirstChild("EngineCores")
		if engCores then
			for _, e in ipairs(engCores:GetChildren()) do
				if e:IsA("Model") then
					local side = tonumber(e:GetAttribute("EngineSide")) or (if e.Name == "LeftEngineCore" then -1 else 1)
					table.insert(groups, { model = e, base = e:GetPivot(), kind = "Reactor", side = side })
				end
			end
		end
	end

	for _, desc in ipairs(model:GetDescendants()) do
		if desc:IsA("BasePart") then
			if desc:GetAttribute("CoilNeon") == true then
				table.insert(channelNeons, { part = desc, idx = tonumber(desc:GetAttribute("CoilIndex")) or 1 })
			elseif desc:GetAttribute("VisorNeon") == true then
				table.insert(visorNeons, desc)
			end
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
				table.insert(visorLights, desc)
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
	-- Showcase cycle (9s): 0-2.5s Idle -> 2.5-5.5s Driving -> 5.5-7.4s High-Speed -> 7.4-9.0s Cyber Overdrive!
	local phase = elapsed % 9
	local isDriving = phase >= 2.5
	local isHighSpeed = phase >= 5.5
	local isOverdrive = phase >= 7.4

	if isOverdrive and not wasBoosting then
		for _, em in ipairs(boostBursts) do
			em:Emit(14)
		end
	end
	wasBoosting = isOverdrive

	local speedFactor = if isOverdrive then 2.2 elseif isHighSpeed then 1.5 elseif isDriving then 1.0 else 0.15
	local finFlare = if isOverdrive then 1.0 elseif isHighSpeed then 0.7 elseif isDriving then 0.35 else 0.0

	for _, g in ipairs(groups) do
		if g.kind == "Wheel" then
			if isDriving then
				local spin = -elapsed * (if isOverdrive then 8.5 elseif isHighSpeed then 6.0 else 3.8)
				g.model:PivotTo(g.base * CFrame.Angles(spin, 0, 0))
			end
		elseif g.kind == "Reactor" then
			g.model:PivotTo(g.base * CFrame.Angles(g.side * elapsed * (1.2 + speedFactor * 2.4), 0, 0))
		elseif g.kind == "TailFin" then
			g.model:PivotTo(g.base * CFrame.Angles(math.rad(6 * finFlare), g.side * math.rad(4 * finFlare), -g.side * math.rad(5 * finFlare)))
		elseif g.kind == "Sigil" then
			g.model:PivotTo(g.base * CFrame.Angles(0, elapsed * 0.55, 0))
		end
	end

	local waveFreq = 1.8 + speedFactor * 1.8
	for _, cn in ipairs(channelNeons) do
		local w = 0.5 + 0.5 * math.sin(elapsed * waveFreq - cn.idx * 1.6)
		cn.part.Color = C_MAGENTA:Lerp(C_CYAN, w):Lerp(Color3.new(1, 1, 1), if isOverdrive then 0.45 else 0.20)
	end
	for _, vp in ipairs(visorNeons) do
		vp.Color = C_CYAN:Lerp(Color3.new(1, 1, 1), if isOverdrive then 0.65 elseif isDriving then 0.35 else 0.15)
	end

	for _, em in ipairs(ventEmitters) do
		em.Enabled = isDriving
		em.Rate = if isOverdrive then 26 elseif isHighSpeed then 14 else 7
	end
	for _, em in ipairs(speedStreaks) do
		em.Enabled = isHighSpeed
		em.Rate = if isOverdrive then 22 else 10
	end
	for _, lt in ipairs(boostLights) do
		lt.Brightness = if isOverdrive then 2.6 elseif isHighSpeed then 1.6 elseif isDriving then 1.0 else 0.45
	end
	for _, lt in ipairs(visorLights) do
		lt.Brightness = if isOverdrive then 2.4 elseif isDriving then 1.8 else 1.1
	end
end)
