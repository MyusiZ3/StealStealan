--!strict
-- ThunderRacerExhibit.luau
-- Builds Slot_09_ThunderRacer in PetLab_Showroom directly from the gameplay ThunderRacerBuilder.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local VehicleConfig = require(ReplicatedStorage.Config.VehicleConfig)
local ThunderRacerBuilder = require(ReplicatedStorage.Modules.ThunderRacerBuilder)

local Exhibit = {}
Exhibit.Name = "Slot_09_ThunderRacer"
-- Placed right next to Slot_08_InfernoBeast (X=152, Z=84), aligned to the exact same 3/4 showroom angle
Exhibit.Origin = CFrame.new(174, 0.0, 84) * CFrame.Angles(0, math.rad(-30), 0)

local function getThunderDef(): any
	for _, v in ipairs(VehicleConfig) do
		if v.id == "ThunderRacer" then
			return v
		end
	end
	return {
		id = "ThunderRacer",
		name = "Thunder Racer",
		rarity = "Legendary",
		boostDuration = 0.95,
	}
end

function Exhibit.Build(): Model
	local def = getThunderDef()
	local model = ThunderRacerBuilder.Build(def, 1.0, {
		forViewport = false,
		lowVFX = false,
	})
	model.Name = Exhibit.Name
	model:PivotTo(Exhibit.Origin)

	-- Keep hood coil arcs & subtle rear vent light visible in Edit-mode showroom preview
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("Beam") and (d.Name == "RearArcL" or d.Name == "RearArcR") then
			d.Enabled = true
		elseif d:IsA("PointLight") and d.Name == "BoostExhaustLight" then
			d.Brightness = 1.6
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
	signPart.CFrame = Exhibit.Origin * CFrame.new(0, 6.8, 0)
	signPart.Parent = model

	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(268, 46)
	bb.AlwaysOnTop = false
	bb.MaxDistance = 120
	bb.Parent = signPart

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.BackgroundColor3 = Color3.fromRGB(16, 26, 48)
	lbl.BackgroundTransparency = 0.14
	lbl.Text = "SLOT 09 • Thunder Racer (Legendary)"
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
	stroke.Color = Color3.fromRGB(255, 214, 28)
	stroke.Thickness = 2
	stroke.Parent = lbl

	return model
end

return Exhibit
