local ReplicatedStorage = game:GetService("ReplicatedStorage")

local shared = ReplicatedStorage:WaitForChild("PetLab")
local exhibit = require(shared:WaitForChild("CyberSpeedsterExhibit"))

local showroom = workspace:FindFirstChild("VehicleShowroom")
if not showroom then
	showroom = Instance.new("Folder")
	showroom.Name = "VehicleShowroom"
	showroom.Parent = workspace
end

local replacement = exhibit.Build()
local old = showroom:FindFirstChild(exhibit.Name)
if old then
	old:Destroy()
end
replacement.Parent = showroom
