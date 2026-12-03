--!strict
-- CosmicPortalDisplay.client.luau
-- Animates CosmicPortal_Showcase inside PetLab_Showroom:
--   Core levitation + spin, PortalRing rotation, Floating Runes orbit, and Dynamic VFX proximity boost.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local localPlayer = Players.LocalPlayer

type SubPart = {
	model: Model,
	basePivot: CFrame,
}

type PortalRig = {
	model: Model,
	originPos: Vector3,
	core: SubPart?,
	portalRing: SubPart?,
	runes: SubPart?,
	lights: { PointLight },
	emitters: { ParticleEmitter },
}

local rigs: { [Model]: PortalRig } = {}

local function capture(parent: Model, name: string): SubPart?
	local ch = parent:FindFirstChild(name)
	if ch and ch:IsA("Model") then
		return { model = ch, basePivot = ch:GetPivot() }
	end
	return nil
end

local function register(m: Instance)
	if not m:IsA("Model") or not m:GetAttribute("CosmicPortal") or rigs[m] then
		return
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
	rigs[m] = {
		model = m,
		originPos = m:GetPivot().Position,
		core = capture(m, "Core"),
		portalRing = capture(m, "PortalRing"),
		runes = capture(m, "Runes"),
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
	if d:IsA("Model") and d:GetAttribute("CosmicPortal") then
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

		-- Check proximity for Dynamic VFX intensity ramp
		local nearActive = false
		if playerPos and (playerPos - rig.originPos).Magnitude < 14 then
			nearActive = true
		end
		local speedMul = if nearActive then 2.2 else 1.0

		if rig.core then
			local bobY = math.sin(t * 2.6 * speedMul) * 0.24
			rig.core.model:PivotTo(rig.core.basePivot * CFrame.new(0, bobY, 0) * CFrame.Angles(0, t * 1.1 * speedMul, 0))
		end
		if rig.portalRing then
			rig.portalRing.model:PivotTo(rig.portalRing.basePivot * CFrame.Angles(0, 0, t * 0.95 * speedMul))
		end
		if rig.runes then
			-- Orbit gently around the tilted halo plane
			rig.runes.model:PivotTo(rig.runes.basePivot * CFrame.Angles(math.rad(-16), 0, math.rad(-22)) * CFrame.Angles(0, t * 0.7 * speedMul, 0) * CFrame.Angles(math.rad(-16), 0, math.rad(-22)):Inverse())
		end

		local targetLight = if nearActive then 2.8 else 1.5
		local targetRate = if nearActive then 28 else 12
		for _, lt in ipairs(rig.lights) do
			lt.Brightness = targetLight
		end
		for _, em in ipairs(rig.emitters) do
			em.Rate = targetRate
		end
	end
end)
