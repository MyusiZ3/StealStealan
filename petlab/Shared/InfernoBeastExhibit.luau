--!strict
-- InfernoBeastExhibit.luau
-- Builds Slot_08_InfernoBeast in PetLab_Showroom directly from the gameplay InfernoBeastBuilder.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local VehicleConfig = require(ReplicatedStorage.Config.VehicleConfig)
local InfernoBeastBuilder = require(ReplicatedStorage.Modules.InfernoBeastBuilder)

local Exhibit = {}
Exhibit.Name = "Slot_08_InfernoBeast"
-- Placed right next to Slot_07_CosmicNebula (X=130, Z=84), aligned to the exact same 3/4 showroom angle
Exhibit.Origin = CFrame.new(152, 0.0, 84) * CFrame.Angles(0, math.rad(-30), 0)

local function getInfernoDef(): any
	for _, v in ipairs(VehicleConfig) do
		if v.id == "InfernoBeast" then
			return v
		end
	end
	return {
		id = "InfernoBeast",
		name = "Inferno Beast",
		rarity = "Mythic",
		boostDuration = 1.1,
	}
end

function Exhibit.Build(): Model
	local def = getInfernoDef()
	local model = InfernoBeastBuilder.Build(def, 1.0, {
		forViewport = false,
		lowVFX = false,
	})
	model.Name = Exhibit.Name
	model:PivotTo(Exhibit.Origin)

	-- Keep twin exhaust flames visible in Edit-mode showroom preview (client display script cycles idle -> overdrive!)
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("ParticleEmitter") and d.Name == "NOSBoostFlame" then
			d.Enabled = true
		elseif d:IsA("PointLight") and d.Name == "BoostExhaustLight" then
			d.Brightness = 2.4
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
	signPart.CFrame = Exhibit.Origin * CFrame.new(0, 7.6, 0)
	signPart.Parent = model

	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(268, 46)
	bb.AlwaysOnTop = false
	bb.MaxDistance = 120
	bb.Parent = signPart

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.BackgroundColor3 = Color3.fromRGB(44, 14, 12)
	lbl.BackgroundTransparency = 0.14
	lbl.Text = "SLOT 08 • Inferno Beast (Mythic)"
	lbl.TextColor3 = Color3.fromRGB(255, 224, 128)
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
	stroke.Color = Color3.fromRGB(255, 108, 18)
	stroke.Thickness = 2
	stroke.Parent = lbl

	return model
end

return Exhibit
