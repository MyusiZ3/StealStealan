--!strict
-- DivineSeraphExhibit.luau
-- Builds Slot_06_DivineSeraph in PetLab_Showroom directly from the gameplay DivineSeraphBuilder.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local VehicleConfig = require(ReplicatedStorage.Config.VehicleConfig)
local DivineSeraphBuilder = require(ReplicatedStorage.Modules.DivineSeraphBuilder)

local Exhibit = {}
Exhibit.Name = "Slot_06_DivineSeraph"
-- Aligned in the VehicleShowroom row right next to Slot_05 (X=86, Z=84), nose (-Z) matching Slot_05's 3/4 angle
Exhibit.Origin = CFrame.new(108, 0.0, 84) * CFrame.Angles(0, math.rad(-30), 0)

local function getSeraphDef(): any
	for _, v in ipairs(VehicleConfig) do
		if v.id == "DivineSeraph" then
			return v
		end
	end
	return {
		id = "DivineSeraph",
		name = "Divine Seraph",
		rarity = "Divine",
		boostDuration = 1.35,
	}
end

function Exhibit.Build(): Model
	local def = getSeraphDef()
	local model = DivineSeraphBuilder.Build(def, 1.0, {
		forViewport = false,
		lowVFX = false,
	})
	model.Name = Exhibit.Name
	model:PivotTo(Exhibit.Origin)

	-- Show boost jet gently in Edit mode preview (client display script cycles it cleanly during Play)
	local nosFlame = model:FindFirstChild("NOSBoostFlame", true)
	if nosFlame and nosFlame:IsA("ParticleEmitter") then
		nosFlame.Enabled = true
	end
	local boostLight = model:FindFirstChild("BoostExhaustLight", true)
	if boostLight and boostLight:IsA("PointLight") then
		boostLight.Brightness = 2.6
	end

	-- Floating showroom placard above the slot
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
	lbl.BackgroundColor3 = Color3.fromRGB(32, 24, 14)
	lbl.BackgroundTransparency = 0.16
	lbl.Text = "SLOT 06 • Divine Seraph (Tier 7)"
	lbl.TextColor3 = Color3.fromRGB(255, 240, 196)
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
	stroke.Color = Color3.fromRGB(154, 240, 255)
	stroke.Thickness = 2
	stroke.Parent = lbl

	return model
end

return Exhibit
