--!strict
-- CyberSpeedsterExhibit.luau
-- Builds Slot_10_CyberSpeedster in PetLab_Showroom directly from the gameplay CyberSpeedsterBuilder.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local VehicleConfig = require(ReplicatedStorage.Config.VehicleConfig)
local CyberSpeedsterBuilder = require(ReplicatedStorage.Modules.CyberSpeedsterBuilder)

local Exhibit = {}
Exhibit.Name = "Slot_10_CyberSpeedster"
-- Placed right next to Slot_09_ThunderRacer (X=174, Z=84), aligned to the exact same 3/4 showroom angle
Exhibit.Origin = CFrame.new(196, 0.0, 84) * CFrame.Angles(0, math.rad(-30), 0)

local function getCyberDef(): any
	for _, v in ipairs(VehicleConfig) do
		if v.id == "CyberSpeedster" then
			return v
		end
	end
	return {
		id = "CyberSpeedster",
		name = "Cyber Speedster",
		rarity = "Epic",
		boostDuration = 0.80,
	}
end

function Exhibit.Build(): Model
	local def = getCyberDef()
	local model = CyberSpeedsterBuilder.Build(def, 1.0, {
		forViewport = false,
		lowVFX = false,
	})
	model.Name = Exhibit.Name
	model:PivotTo(Exhibit.Origin)

	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("PointLight") and d.Name == "BoostExhaustLight" then
			d.Brightness = 1.4
		end
	end

	local signPart = Instance.new("Part")
	signPart.Name = "SlotSign"
	signPart.Size = Vector3.new(0.2, 0.2, 0.2)
	signPart.Transparency = 1
	signPart.Anchored = true
	signPart.CanCollide = false
	signPart.CanQuery = false
	signPart.CanTouch = false
	signPart.CastShadow = false
	signPart.CFrame = Exhibit.Origin * CFrame.new(0, 6.4, 0)
	signPart.Parent = model

	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(268, 46)
	bb.AlwaysOnTop = false
	bb.MaxDistance = 120
	bb.Parent = signPart

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.BackgroundColor3 = Color3.fromRGB(24, 14, 46)
	lbl.BackgroundTransparency = 0.14
	lbl.Text = "SLOT 10 • Cyber Speedster (Epic)"
	lbl.TextColor3 = Color3.fromRGB(220, 252, 255)
	lbl.Font = Enum.Font.GothamBold
	lbl.TextScaled = true
	lbl.Parent = bb

	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 10)
	pad.PaddingRight = UDim.new(0, 10)
	pad.PaddingTop = UDim.new(0, 5)
	pad.PaddingBottom = UDim.new(0, 5)
	pad.Parent = lbl

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = lbl

	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(38, 242, 255)
	stroke.Thickness = 2
	stroke.Parent = lbl

	return model
end

return Exhibit
