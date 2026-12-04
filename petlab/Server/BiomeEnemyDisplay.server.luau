local PetLab = game:GetService("ReplicatedStorage"):WaitForChild("PetLab")
local Exhibit = require(PetLab:WaitForChild("BiomeEnemyExhibit"))

local display = Exhibit.Build()
local old = workspace:FindFirstChild(Exhibit.Name)
if old then
	old:Destroy()
end
display.Parent = workspace
