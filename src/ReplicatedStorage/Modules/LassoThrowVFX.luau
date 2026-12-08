--!strict
local Workspace = game:GetService("Workspace")

local VFX = {}
VFX.__index = VFX

export type Effect = typeof(setmetatable({} :: {
	tier: number,
	root: Folder,
	parts: { Part },
}, VFX))

local function fxPart(parent: Folder, color: Color3, shape: Enum.PartType, neon: boolean): Part
	local part = Instance.new("Part")
	part.Shape = shape
	part.Color = color
	part.Material = if neon then Enum.Material.Neon else Enum.Material.SmoothPlastic
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
	part.Transparency = 1
	part.Parent = parent
	return part
end

function VFX.new(tier: number, color: Color3, accent: Color3): Effect
	local root = Instance.new("Folder")
	root.Name = "ClientLassoThrowFX"
	root.Parent = Workspace
	local parts = {}
	for i = 1, if tier == 8 then 12 else 16 do
		local blackHole = tier == 7 and i == 1
		local round = blackHole or tier == 9
		local tint = if blackHole then Color3.fromRGB(8, 4, 18)
			elseif tier == 8 and i % 6 ~= 1 then Color3.fromRGB(249, 240, 230)
			elseif i % 3 == 0 then accent else color
		parts[i] = fxPart(root, tint, if round then Enum.PartType.Ball else Enum.PartType.Block, not blackHole and (tier ~= 8 or i % 6 == 1))
	end
	return setmetatable({ tier = tier, root = root, parts = parts }, VFX)
end

local function draw(part: Part, frame: CFrame, size: Vector3, strength: number)
	part.Transparency = 1 - math.clamp(strength, 0, 1)
	if strength > 0 then
		part.Size = size
		part.CFrame = frame
	end
end

local function window(age: number, start: number, peak: number, finish: number): number
	return math.clamp(math.min((age - start) / (peak - start), (finish - age) / (finish - peak)), 0, 1)
end

function VFX.Update(self: Effect, age: number, flight: number, _close: number, retract: number, grip: Vector3, knot: Vector3, loop: CFrame, cage: CFrame, size: Vector3, radius: number)
	local tier = self.tier
	local camera = Workspace.CurrentCamera
	local facing = if camera then camera.CFrame.Rotation else CFrame.identity
	local strength = window(age, 0.22, 0.39, 0.73) * (1 - retract)
	for i, part in self.parts do
		local theta = (i - 1) * math.pi * 2 / #self.parts
		local visibility = strength
		local frame = loop
		local dims = Vector3.one * 0.12
		if tier == 6 then
			local side = if i <= 8 then -1 else 1
			local u = (i - 1) % 8 / 7
			local bend = -1.1 + u * 2.3
			local r = radius + 0.14 + 0.16 * math.sin(age * 24 + u * 3)
			frame = loop * CFrame.new(side * math.cos(bend) * r, 0.10, u * r - 0.58 * r)
				* CFrame.Angles(0, side * bend, 0)
			dims = Vector3.new(0.12, 0.10, 0.28 + 0.23 * math.sin(u * math.pi)) * (0.4 + strength)
		elseif tier == 7 then
			visibility = window(age, 0.22, 0.36, 0.59) * (1 - retract)
			local center = CFrame.new(grip - facing.RightVector * 0.63 + Vector3.yAxis * 0.23) * facing
			local a = theta + age * 9
			if i == 1 then
				frame = center
				dims = Vector3.one * (0.28 + 0.22 * visibility)
			else
				frame = center * CFrame.Angles(0.35, -0.26, 0.31) * CFrame.new(math.cos(a) * 0.45, math.sin(a) * 0.24, 0)
					* CFrame.Angles(0, 0, a + math.pi / 2)
				dims = Vector3.new(0.15, 0.045, 0.055)
			end
		elseif tier == 8 then
			local side = if i <= 6 then -1 else 1
			local u = (i - 1) % 6 / 5
			local open = math.clamp((age - 0.23) / 0.13, 0, 1)
			local flap = math.sin((age - 0.34) * 30) * open
			local hingePos = loop.Position + facing.RightVector * (radius * side)
			local hinge = CFrame.new(hingePos) * facing * CFrame.Angles(0, side * (1.12 * (1 - open) + 0.68 * flap), side * (-0.75 * (1 - open) + 0.63 * flap))
			frame = hinge * CFrame.new(side * (0.24 + 0.26 * u) * open, -0.20 + u * 0.40, 0)
				* CFrame.Angles(0, 0, side * (0.06 + 0.85 * u))
			dims = Vector3.new((0.38 + 0.46 * u) * (0.25 + 0.75 * open), 0.108, 0.11)
		elseif tier == 9 then
			local travel = math.clamp((age - 0.23) / 0.55, 0, 1)
			local joint = grip:Lerp(knot, travel) - Vector3.yAxis * (1 - flight) * 3 * travel * (1 - travel)
			local across = facing.RightVector
			local a = theta + age * 12
			frame = CFrame.new(joint + across * (0.44 * math.sin(a)) + Vector3.yAxis * (0.21 * math.sin(2 * a)))
			dims = Vector3.one * (if i % 5 == 0 then 0.16 else 0.085)
		elseif tier == 10 then
			visibility = window(age, 0.40, 0.67, 0.91) * (1 - retract)
			local a = theta + age * 13
			local r = math.max(0.1, (1 - math.clamp((age - 0.53) / 0.39, 0, 1)) * 1.4)
			local corner = cage:PointToWorldSpace(Vector3.new(size.X * 0.50, size.Y * 0.31, -size.Z * 0.37))
			frame = CFrame.new(corner) * facing * CFrame.new(math.cos(a) * r, math.sin(a) * r * 0.72, 0)
				* CFrame.Angles(0, 0, a + math.pi / 2)
			dims = Vector3.new(0.30, 0.075, 0.12)
		else
			visibility = window(age, 0.65, 0.83, 1.24) * (1 - retract)
			local wave = math.clamp((age - 0.68) / 0.54, 0, 1)
			local edge = 1.02 + wave * 0.71
			frame = cage * CFrame.new(math.cos(theta) * size.X * 0.6 * edge, -size.Y * 0.52 + math.sin(math.pi * wave) * (if i % 2 == 0 then 0.70 else 0.15), math.sin(theta) * size.Z * 0.59 * edge)
				* CFrame.Angles(0, -theta, 0.32 + wave * 0.75)
			dims = Vector3.new(0.30 + wave * 0.20, 0.09 + (if i % 2 == 0 then 0.20 else 0), 0.10)
		end
		draw(part, frame, dims, visibility)
	end
end

function VFX.Destroy(self: Effect)
	self.root:Destroy()
end

return VFX
