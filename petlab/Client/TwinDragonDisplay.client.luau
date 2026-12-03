--!strict
-- TwinDragonDisplay.client.luau
-- Animates TwinDragon_Showcase inside PetLab_Showroom:
--   Dragon Wings mechanical flap, Floating Void Core bob + spin,
--   Belt chevron scroll + Rollers when player runs/approaches, and Cosmic VFX boost.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local localPlayer = Players.LocalPlayer

type SubPart = {
	model: Model,
	basePivot: CFrame,
}

type BeltSeg = {
	model: Model,
	startFrac: number,
}

type DragonRig = {
	model: Model,
	originCF: CFrame,
	wingL: SubPart?,
	wingR: SubPart?,
	core: SubPart?,
	frontRoller: SubPart?,
	rearRoller: SubPart?,
	beltSegs: { BeltSeg },
	beltPhase: number,
	rollerAngle: number,
	currentSpeed: number,
	lights: { PointLight },
	emitters: { ParticleEmitter },
}

local rigs: { [Model]: DragonRig } = {}

local function capture(parent: Model, name: string): SubPart?
	local ch = parent:FindFirstChild(name)
	if ch and ch:IsA("Model") then
		return { model = ch, basePivot = ch:GetPivot() }
	end
	return nil
end

local function register(m: Instance)
	if not m:IsA("Model") or not m:GetAttribute("TwinDragon") or rigs[m] then
		return
	end
	local beltSegs: { BeltSeg } = {}
	local ba = m:FindFirstChild("BeltArrows")
	if ba then
		for _, ch in ipairs(ba:GetChildren()) do
			if ch:IsA("Model") and string.sub(ch.Name, 1, 8) == "BeltSeg_" then
				table.insert(beltSegs, {
					model = ch,
					startFrac = tonumber(ch:GetAttribute("StartFrac")) or 0,
				})
			end
		end
	end
	local lights: { PointLight } = {}
	local emitters: { ParticleEmitter } = {}
	local sf = m:FindFirstChild("SpecialEffects")
	if sf then
		for _, d in ipairs(sf:GetDescendants()) do
			if d:IsA("PointLight") then
				table.insert(lights, d)
			elseif d:IsA("ParticleEmitter") then
				table.insert(emitters, d)
			end
		end
	end
	local root = m:FindFirstChild("Root")
	local originCF = if root and root:IsA("BasePart") then root.CFrame else m:GetPivot()
	rigs[m] = {
		model = m,
		originCF = originCF,
		wingL = capture(m, "Wing_L"),
		wingR = capture(m, "Wing_R"),
		core = capture(m, "Core"),
		frontRoller = capture(m, "FrontRoller"),
		rearRoller = capture(m, "RearRoller"),
		beltSegs = beltSegs,
		beltPhase = 0,
		rollerAngle = 0,
		currentSpeed = 0,
		lights = lights,
		emitters = emitters,
	}
	m.AncestryChanged:Connect(function(_, parent)
		if not parent then
			rigs[m] = nil
		end
	end)
end

for _, d in ipairs(Workspace:GetDescendants()) do
	if d:IsA("Model") and d:GetAttribute("TwinDragon") then
		register(d)
	end
end
Workspace.DescendantAdded:Connect(register)

local t = 0
RunService.Heartbeat:Connect(function(dt: number)
	t += dt
	local char = if localPlayer then localPlayer.Character else nil
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
	local playerPos = if hrp and hrp:IsA("BasePart") then hrp.Position else nil

	for m, rig in pairs(rigs) do
		if not m.Parent then
			rigs[m] = nil
			continue
		end

		local nearActive = false
		if playerPos and (playerPos - rig.originCF.Position).Magnitude < 12 then
			nearActive = true
		end

		-- Mechanical Dragon Wings subtle breathing flap + faster flap when active
		local flapFreq = if nearActive then 3.2 else 1.6
		local flapAmp = math.rad(if nearActive then 11 else 5)
		local flap = math.sin(t * flapFreq) * flapAmp
		if rig.wingL then
			rig.wingL.model:PivotTo(rig.wingL.basePivot * CFrame.Angles(0, -flap * 0.4, flap))
		end
		if rig.wingR then
			rig.wingR.model:PivotTo(rig.wingR.basePivot * CFrame.Angles(0, flap * 0.4, -flap))
		end

		-- Floating Void Core continuous bob & spin
		local coreSpeed = if nearActive then 1.8 else 0.9
		if rig.core then
			local bobY = math.sin(t * 2.4) * 0.28
			rig.core.model:PivotTo(rig.core.basePivot * CFrame.new(0, bobY, 0) * CFrame.Angles(0, t * coreSpeed, 0))
		end

		-- Animated Belt & Rollers run when player approaches/steps onto the treadmill
		local targetSpeed = if nearActive then 0.85 else 0.0
		rig.currentSpeed += (targetSpeed - rig.currentSpeed) * math.min(1, dt * 8.0)
		if not nearActive and rig.currentSpeed < 0.01 then
			rig.currentSpeed = 0
		end

		if rig.currentSpeed > 0 then
			rig.rollerAngle += dt * rig.currentSpeed * 6.0
			if rig.frontRoller then
				rig.frontRoller.model:PivotTo(rig.frontRoller.basePivot * CFrame.Angles(-rig.rollerAngle, 0, 0))
			end
			if rig.rearRoller then
				rig.rearRoller.model:PivotTo(rig.rearRoller.basePivot * CFrame.Angles(-rig.rollerAngle, 0, 0))
			end
			if #rig.beltSegs > 0 then
				rig.beltPhase = (rig.beltPhase + dt * rig.currentSpeed) % 1
				local zStart = 3.4
				local zEnd = -3.6
				local spanZ = zStart - zEnd
				for _, seg in ipairs(rig.beltSegs) do
					local frac = (seg.startFrac + rig.beltPhase) % 1
					local zLocal = zStart - frac * spanZ
					seg.model:PivotTo(rig.originCF * CFrame.new(0, 1.66, zLocal))
				end
			end
		end

		-- Cosmic VFX intensity ramp
		local targetLight = if nearActive then 2.8 else 1.5
		local targetRate = if nearActive then 30 else 12
		for _, lt in ipairs(rig.lights) do
			lt.Brightness = targetLight
		end
		for _, em in ipairs(rig.emitters) do
			em.Rate = targetRate
		end
	end
end)
