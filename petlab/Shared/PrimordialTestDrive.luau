--!strict
-- This bay is also built in Edit mode so the art can be inspected before Play.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Builder = require(ReplicatedStorage.Modules.PrimordialVehicleBuilder)

local Bay = {
	Name = "Slot_03_PrimordialTestDrive",
	Home = CFrame.new(44, 0.36, 84) * CFrame.Angles(0, math.rad(-32), 0),
	SeatHeight = 1.36,
	Acceleration = 42,
	Braking = 68,
	ReverseSpeed = 22,
	TurnRate = math.rad(82),
	-- Critically damped vertical spring using an acceleration per stud and per stud/s.
	Spring = 165,
	Damping = 26,
}

function Bay.Build(): Model
	local showroom = workspace:FindFirstChild("VehicleShowroom")
	if not showroom then
		showroom = Instance.new("Folder")
		showroom.Name = "VehicleShowroom"
		showroom.Parent = workspace
	end
	local existing = showroom:FindFirstChild(Bay.Name)
	if existing and existing:IsA("Model") then return existing end

	local bay = Instance.new("Model")
	bay.Name = Bay.Name
	bay.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	local function disc(name: string, y: number, thickness: number, diameter: number, color: Color3, material: Enum.Material)
		local p = Instance.new("Part")
		p.Name = name
		p.Shape = Enum.PartType.Cylinder
		p.Size = Vector3.new(thickness, diameter, diameter)
		p.CFrame = CFrame.new(Bay.Home.X, y, Bay.Home.Z) * CFrame.Angles(0, 0, math.pi / 2)
		p.Color = color
		p.Material = material
		p.Anchored = true
		p.Parent = bay
	end
	disc("Plinth", 0.10, 0.20, 17, Color3.fromRGB(39, 25, 55), Enum.Material.Slate)
	disc("VioletInlay", 0.22, 0.04, 16.7, Color3.fromRGB(173, 72, 238), Enum.Material.Neon)
	disc("Deck", 0.30, 0.12, 16.35, Color3.fromRGB(50, 38, 68), Enum.Material.Slate)
	local display = Builder.Build(1)
	display:PivotTo(Bay.Home)
	display.Parent = bay
	bay.Parent = showroom
	return bay
end

return Bay
