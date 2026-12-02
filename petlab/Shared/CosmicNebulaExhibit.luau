--!strict
-- CosmicNebulaExhibit.luau
-- Builds Slot_07_CosmicNebula in PetLab_Showroom directly from the gameplay CosmicNebulaBuilder.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local VehicleConfig = require(ReplicatedStorage.Config.VehicleConfig)
local CosmicNebulaBuilder = require(ReplicatedStorage.Modules.CosmicNebulaBuilder)

local Exhibit = {}
Exhibit.Name = "Slot_07_CosmicNebula"
-- Placed right next to Slot_06_DivineSeraph (X=108, Z=84), aligned to the exact same 3/4 showroom angle
Exhibit.Origin = CFrame.new(130, 0.0, 84) * CFrame.Angles(0, math.rad(-30), 0)

local function getCosmicDef(): any
	for _, v in ipairs(VehicleConfig) do
		if v.id == "CosmicNebula" then
			return v
		end
	end
	return {
		id = "CosmicNebula",
		name = "Cosmic Nebula",
		rarity = "Cosmic",
		boostDuration = 1.2,
	}
end

function Exhibit.Build(): Model
	local def = getCosmicDef()
	local model = CosmicNebulaBuilder.Build(def, 1.0, {
		forViewport = false,
		lowVFX = false,
	})
	model.Name = Exhibit.Name
	model:PivotTo(Exhibit.Origin)

	-- Keep thruster glow & jet visible for Edit-mode showroom preview (client script cycles cleanly during Play)
	local nosFlame = model:FindFirstChild("NOSBoostFlame", true)
	if nosFlame and nosFlame:IsA("ParticleEmitter") then
		nosFlame.Enabled = true
	end
	local boostLight = model:FindFirstChild("BoostExhaustLight", true)
	if boostLight and boostLight:IsA("PointLight") then
		boostLight.Brightness = 2.6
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
	lbl.BackgroundColor3 = Color3.fromRGB(14, 20, 48)
	lbl.BackgroundTransparency = 0.16
	lbl.Text = "SLOT 07 • Cosmic Nebula (Tier 7)"
	lbl.TextColor3 = Color3.fromRGB(168, 248, 255)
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
	stroke.Color = Color3.fromRGB(178, 66, 255)
	stroke.Thickness = 2
	stroke.Parent = lbl

	return model
end

return Exhibit
