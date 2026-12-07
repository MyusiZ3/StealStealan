--!strict
-- DynamicGateBuilder.luau
-- Builds and animates the 3D Crate Reset Barrier inside SanctuaryGrandGate (Z = 144.5).
-- Stylized translucent energy barrier + grounded emitter pylons + framed countdown plaque.

local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

export type GateTheme = "Wood" | "Ice" | "Lava" | "Cosmic"

type ThemeVisuals = {
	PillarColor: Color3,
	PillarMaterial: Enum.Material,
	BaseColor: Color3,
	BaseMaterial: Enum.Material,
	FrameColor: Color3,
	AccentColor: Color3,
	VeilColor: Color3,
	VeilTransparency: number,
	BadgeBgColor: Color3,
	CardBgColor: Color3,
	TitleColor: Color3,
	CountdownColor: Color3,
	MoteColor: Color3,
	ThemeTag: string,
}

local DynamicGateBuilder = {}

local GATE_DESIGN_VERSION = 3
local GATE_Z = 144.5
local CLOSED_Y = 4.8
local OPEN_Y = -14.0
local OPEN_OFFSET = -16.5 -- Drops peak (Y=11.7) to Y=-4.8, safely under HubFloor (Y=-4..0)
local CRATE_ICON_ASSET = "rbxassetid://99169106570041"

local THEMES: { [GateTheme]: ThemeVisuals } = {
	Wood = {
		PillarColor = Color3.fromRGB(92, 56, 32),
		PillarMaterial = Enum.Material.Wood,
		BaseColor = Color3.fromRGB(78, 82, 92),
		BaseMaterial = Enum.Material.Cobblestone,
		FrameColor = Color3.fromRGB(36, 24, 18),
		AccentColor = Color3.fromRGB(255, 196, 68),
		VeilColor = Color3.fromRGB(90, 224, 146),
		VeilTransparency = 0.72,
		BadgeBgColor = Color3.fromRGB(46, 178, 108),
		CardBgColor = Color3.fromRGB(24, 20, 18),
		TitleColor = Color3.fromRGB(255, 248, 228),
		CountdownColor = Color3.fromRGB(255, 214, 72),
		MoteColor = Color3.fromRGB(145, 255, 185),
		ThemeTag = "SANCTUARY BARRIER",
	},
	Ice = {
		PillarColor = Color3.fromRGB(42, 58, 86),
		PillarMaterial = Enum.Material.SmoothPlastic,
		BaseColor = Color3.fromRGB(72, 96, 132),
		BaseMaterial = Enum.Material.Slate,
		FrameColor = Color3.fromRGB(20, 32, 54),
		AccentColor = Color3.fromRGB(74, 224, 255),
		VeilColor = Color3.fromRGB(88, 206, 255),
		VeilTransparency = 0.70,
		BadgeBgColor = Color3.fromRGB(28, 152, 232),
		CardBgColor = Color3.fromRGB(16, 28, 50),
		TitleColor = Color3.fromRGB(232, 248, 255),
		CountdownColor = Color3.fromRGB(145, 244, 255),
		MoteColor = Color3.fromRGB(170, 242, 255),
		ThemeTag = "FROST BARRIER",
	},
	Lava = {
		PillarColor = Color3.fromRGB(46, 36, 38),
		PillarMaterial = Enum.Material.Slate,
		BaseColor = Color3.fromRGB(28, 22, 24),
		BaseMaterial = Enum.Material.Basalt,
		FrameColor = Color3.fromRGB(32, 18, 18),
		AccentColor = Color3.fromRGB(255, 122, 48),
		VeilColor = Color3.fromRGB(255, 86, 48),
		VeilTransparency = 0.70,
		BadgeBgColor = Color3.fromRGB(224, 72, 34),
		CardBgColor = Color3.fromRGB(28, 16, 16),
		TitleColor = Color3.fromRGB(255, 236, 218),
		CountdownColor = Color3.fromRGB(255, 206, 84),
		MoteColor = Color3.fromRGB(255, 148, 66),
		ThemeTag = "MAGMA BARRIER",
	},
	Cosmic = {
		PillarColor = Color3.fromRGB(36, 28, 62),
		PillarMaterial = Enum.Material.SmoothPlastic,
		BaseColor = Color3.fromRGB(54, 42, 92),
		BaseMaterial = Enum.Material.Slate,
		FrameColor = Color3.fromRGB(22, 18, 42),
		AccentColor = Color3.fromRGB(198, 118, 255),
		VeilColor = Color3.fromRGB(154, 92, 255),
		VeilTransparency = 0.68,
		BadgeBgColor = Color3.fromRGB(146, 72, 236),
		CardBgColor = Color3.fromRGB(18, 15, 36),
		TitleColor = Color3.fromRGB(242, 232, 255),
		CountdownColor = Color3.fromRGB(152, 242, 255),
		MoteColor = Color3.fromRGB(218, 160, 255),
		ThemeTag = "COSMIC BARRIER",
	},
}

local activeTweens: { [Model]: { Tween } } = {}

local function cancelModelTweens(gateModel: Model)
	local list = activeTweens[gateModel]
	if list then
		for _, tw in ipairs(list) do
			tw:Cancel()
		end
		activeTweens[gateModel] = nil
	end
end

local function makeGatePart(name: string, size: Vector3, closedCF: CFrame, parent: Instance): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p:SetAttribute("ClosedY", closedCF.Position.Y)
	p.CFrame = closedCF + Vector3.new(0, OPEN_OFFSET, 0)
	p.Parent = parent
	return p
end

local function buildSignGui(face: Enum.NormalId, parent: Part)
	local gui = Instance.new("SurfaceGui")
	gui.Name = if face == Enum.NormalId.Front then "Sign_Front" else "Sign_Back"
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 50
	gui.LightInfluence = 0
	gui.AlwaysOnTop = false
	gui.ClipsDescendants = true
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = parent

	local card = Instance.new("Frame")
	card.Name = "Card"
	card.Size = UDim2.fromScale(1, 1)
	card.BackgroundColor3 = Color3.fromRGB(16, 28, 50)
	card.BackgroundTransparency = 0.04
	card.BorderSizePixel = 0
	card.Parent = gui

	local cardCorner = Instance.new("UICorner")
	cardCorner.CornerRadius = UDim.new(0, 18)
	cardCorner.Parent = card

	local cardStroke = Instance.new("UIStroke")
	cardStroke.Name = "CardStroke"
	cardStroke.Thickness = 6
	cardStroke.Color = Color3.fromRGB(74, 224, 255)
	cardStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	cardStroke.Parent = card

	local cardGrad = Instance.new("UIGradient")
	cardGrad.Name = "CardGrad"
	cardGrad.Rotation = 90
	cardGrad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(165, 178, 210)),
	})
	cardGrad.Parent = card

	-- Top Status Pill
	local badge = Instance.new("Frame")
	badge.Name = "StatusBadge"
	badge.AnchorPoint = Vector2.new(0.5, 0)
	badge.Position = UDim2.fromScale(0.5, 0.09)
	badge.Size = UDim2.fromScale(0.62, 0.20)
	badge.BackgroundColor3 = Color3.fromRGB(28, 152, 232)
	badge.BorderSizePixel = 0
	badge.Parent = card

	local badgeCorner = Instance.new("UICorner")
	badgeCorner.CornerRadius = UDim.new(1, 0)
	badgeCorner.Parent = badge

	local badgeIcon = Instance.new("ImageLabel")
	badgeIcon.Name = "CrateIcon"
	badgeIcon.AnchorPoint = Vector2.new(0, 0.5)
	badgeIcon.Position = UDim2.new(0, 10, 0.5, 0)
	badgeIcon.Size = UDim2.fromScale(0.75, 0.75)
	badgeIcon.SizeConstraint = Enum.SizeConstraint.RelativeYY
	badgeIcon.BackgroundTransparency = 1
	badgeIcon.Image = CRATE_ICON_ASSET
	badgeIcon.ScaleType = Enum.ScaleType.Fit
	badgeIcon.Parent = badge

	local badgeLabel = Instance.new("TextLabel")
	badgeLabel.Name = "BadgeLabel"
	badgeLabel.BackgroundTransparency = 1
	badgeLabel.Position = UDim2.new(0, 44, 0, 0)
	badgeLabel.Size = UDim2.new(1, -54, 1, 0)
	badgeLabel.Font = Enum.Font.FredokaOne
	badgeLabel.Text = "CRATES RESET IN"
	badgeLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
	badgeLabel.TextScaled = true
	badgeLabel.Parent = badge

	local badgeStroke = Instance.new("UIStroke")
	badgeStroke.Thickness = 2.5
	badgeStroke.Color = Color3.fromRGB(12, 16, 26)
	badgeStroke.Parent = badgeLabel

	-- Main Countdown Label
	local countLbl = Instance.new("TextLabel")
	countLbl.Name = "CountdownLabel"
	countLbl.AnchorPoint = Vector2.new(0.5, 0.5)
	countLbl.Position = UDim2.fromScale(0.5, 0.56)
	countLbl.Size = UDim2.fromScale(0.86, 0.44)
	countLbl.BackgroundTransparency = 1
	countLbl.Font = Enum.Font.FredokaOne
	countLbl.Text = "20s"
	countLbl.TextColor3 = Color3.fromRGB(145, 244, 255)
	countLbl.TextScaled = true
	countLbl.Parent = card

	local countStroke = Instance.new("UIStroke")
	countStroke.Thickness = 5
	countStroke.Color = Color3.fromRGB(10, 14, 24)
	countStroke.Parent = countLbl

	-- Countdown Progress Bar
	local barTrack = Instance.new("Frame")
	barTrack.Name = "ProgressTrack"
	barTrack.AnchorPoint = Vector2.new(0.5, 1)
	barTrack.Position = UDim2.fromScale(0.5, 0.91)
	barTrack.Size = UDim2.fromScale(0.76, 0.085)
	barTrack.BackgroundColor3 = Color3.fromRGB(12, 16, 28)
	barTrack.BackgroundTransparency = 0.25
	barTrack.BorderSizePixel = 0
	barTrack.Parent = card

	local trackCorner = Instance.new("UICorner")
	trackCorner.CornerRadius = UDim.new(1, 0)
	trackCorner.Parent = barTrack

	local barFill = Instance.new("Frame")
	barFill.Name = "ProgressFill"
	barFill.Size = UDim2.fromScale(1, 1)
	barFill.BackgroundColor3 = Color3.fromRGB(74, 224, 255)
	barFill.BorderSizePixel = 0
	barFill.Parent = barTrack

	local fillCorner = Instance.new("UICorner")
	fillCorner.CornerRadius = UDim.new(1, 0)
	fillCorner.Parent = barFill
end

local function attachMotes(name: string, rate: number, parent: Part): ParticleEmitter
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = name
	emitter.Rate = rate
	emitter.Lifetime = NumberRange.new(1.0, 1.8)
	emitter.Speed = NumberRange.new(1.2, 2.8)
	emitter.SpreadAngle = Vector2.new(25, 25)
	emitter.EmissionDirection = Enum.NormalId.Top
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.22),
		NumberSequenceKeypoint.new(0.5, 0.34),
		NumberSequenceKeypoint.new(1, 0),
	})
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.8),
		NumberSequenceKeypoint.new(0.3, 0.15),
		NumberSequenceKeypoint.new(1, 1),
	})
	emitter.LightEmission = 1
	emitter.Parent = parent
	return emitter
end

function DynamicGateBuilder.BuildOrGetGate(hub: Instance): Model
	local existing = hub:FindFirstChild("SanctuaryResetGate3D") :: Model?
	if
		existing
		and existing:IsA("Model")
		and existing:GetAttribute("GateDesignVersion") == GATE_DESIGN_VERSION
		and existing:FindFirstChild("CenterPlaque")
		and existing:FindFirstChild("BarrierPane")
	then
		return existing
	end
	if existing then
		cancelModelTweens(existing)
		existing:Destroy()
	end

	local m = Instance.new("Model")
	m.Name = "SanctuaryResetGate3D"
	m:SetAttribute("GateDesignVersion", GATE_DESIGN_VERSION)
	m:SetAttribute("CurrentTheme", "")
	m:SetAttribute("IsClosed", false)
	m:SetAttribute("TargetY", OPEN_Y)

	-- 1. Side Anchor Pedestals, Columns, Emitters, Caps & Diamond Crystals (X = +-18.45, clear of SanctuaryGrandGate towers)
	for _, side in ipairs({ { key = "L", x = -18.45, innerX = -17.24 }, { key = "R", x = 18.45, innerX = 17.24 } }) do
		makeGatePart("PillarBase" .. side.key, Vector3.new(2.65, 1.50, 2.80), CFrame.new(side.x, 0.85, GATE_Z), m)
		makeGatePart("Pillar" .. side.key, Vector3.new(2.15, 8.40, 2.15), CFrame.new(side.x, 5.80, GATE_Z), m)
		local emitterPart = makeGatePart(
			"Emitter" .. side.key,
			Vector3.new(0.32, 8.00, 0.68),
			CFrame.new(side.innerX, 5.60, GATE_Z),
			m
		)
		emitterPart.Material = Enum.Material.Neon
		attachMotes("ThemeMotes", 0, emitterPart)
		makeGatePart("PillarCap" .. side.key, Vector3.new(2.75, 0.80, 2.75), CFrame.new(side.x, 10.40, GATE_Z), m)
		local crystal = makeGatePart(
			"Crystal" .. side.key,
			Vector3.new(1.05, 1.05, 1.05),
			CFrame.new(side.x, 11.65, GATE_Z) * CFrame.Angles(math.rad(45), math.rad(45), 0),
			m
		)
		crystal.Material = Enum.Material.Neon
	end

	-- 2. Ground Sill & Upper Lintel Frame (top sits cleanly at Y=0.94 above CentralBoulevard Y=0.55; zero road Z-fighting)
	makeGatePart("BottomSill", Vector3.new(34.25, 0.44, 1.50), CFrame.new(0, 0.72, GATE_Z), m)
	makeGatePart("TopHeaderBeam", Vector3.new(34.75, 0.72, 1.30), CFrame.new(0, 9.60, GATE_Z), m)

	-- 3. Translucent Energy Field Curtain (clean sightlines into PineWoods; zero overlap with sill/header/emitters)
	local veil = makeGatePart("BarrierPane", Vector3.new(34.16, 8.30, 0.24), CFrame.new(0, 5.09, GATE_Z), m)
	veil.Material = Enum.Material.SmoothPlastic
	attachMotes("ThemeMotes", 0, veil)

	-- 4. Four Horizontal Neon Energy Laser Rails
	local laserHeights = { 1.75, 3.88, 6.12, 8.20 }
	for i, ly in ipairs(laserHeights) do
		local laser = makeGatePart("LaserBar_" .. tostring(i), Vector3.new(34.16, 0.24, 0.34), CFrame.new(0, ly, GATE_Z), m)
		laser.Material = Enum.Material.Neon
	end

	-- 5. Center Framed Sign Board (zero parts overlapping Front/Back SurfaceGui or coplanar seams!)
	makeGatePart("PlaqueFrame", Vector3.new(14.50, 6.10, 0.95), CFrame.new(0, 5.10, GATE_Z), m)
	local plaqueAccent = makeGatePart("PlaqueAccentTop", Vector3.new(9.60, 0.30, 1.05), CFrame.new(0, 8.32, GATE_Z), m)
	plaqueAccent.Material = Enum.Material.Neon

	local plaque = makeGatePart("CenterPlaque", Vector3.new(13.8, 5.4, 1.25), CFrame.new(0, 5.1, GATE_Z), m)
	plaque.Material = Enum.Material.SmoothPlastic

	buildSignGui(Enum.NormalId.Front, plaque)
	buildSignGui(Enum.NormalId.Back, plaque)

	m.PrimaryPart = plaque
	m.Parent = hub
	m.Destroying:Connect(function()
		cancelModelTweens(m)
	end)

	DynamicGateBuilder.ApplyTheme(m, "Wood")
	return m
end

function DynamicGateBuilder.ApplyTheme(gateModel: Model, theme: GateTheme)
	local t = THEMES[theme] or THEMES.Wood
	gateModel:SetAttribute("CurrentTheme", theme)

	local baseNames = { PillarBaseL = true, PillarBaseR = true }
	local pillarNames = { PillarL = true, PillarR = true }
	local capFrameNames = { PillarCapL = true, PillarCapR = true, BottomSill = true, TopHeaderBeam = true, PlaqueFrame = true, CenterPlaque = true }
	local neonNames = {
		EmitterL = true,
		EmitterR = true,
		CrystalL = true,
		CrystalR = true,
		PlaqueAccentTop = true,
		LaserBar_1 = true,
		LaserBar_2 = true,
		LaserBar_3 = true,
		LaserBar_4 = true,
	}

	for _, child in ipairs(gateModel:GetChildren()) do
		if child:IsA("BasePart") then
			if baseNames[child.Name] then
				child.Color = t.BaseColor
				child.Material = t.BaseMaterial
				child.Transparency = 0
			elseif pillarNames[child.Name] then
				child.Color = t.PillarColor
				child.Material = t.PillarMaterial
				child.Transparency = 0
			elseif capFrameNames[child.Name] then
				child.Color = t.FrameColor
				child.Material = Enum.Material.SmoothPlastic
				child.Transparency = 0
			elseif neonNames[child.Name] then
				child.Color = t.AccentColor
				child.Material = Enum.Material.Neon
				child.Transparency = 0.05
			elseif child.Name == "BarrierPane" then
				child.Color = t.VeilColor
				child.Material = Enum.Material.SmoothPlastic
				child.Transparency = t.VeilTransparency
			end
		end
	end

	for _, emitter in ipairs(gateModel:GetDescendants()) do
		if emitter:IsA("ParticleEmitter") and emitter.Name == "ThemeMotes" then
			emitter.Color = ColorSequence.new(t.MoteColor)
		end
	end

	local plaque = gateModel:FindFirstChild("CenterPlaque")
	if plaque then
		for _, guiName in ipairs({ "Sign_Front", "Sign_Back" }) do
			local gui = plaque:FindFirstChild(guiName) :: SurfaceGui?
			local card = if gui then gui:FindFirstChild("Card") :: Frame? else nil
			if card then
				card.BackgroundColor3 = t.CardBgColor
				local stroke = card:FindFirstChild("CardStroke") :: UIStroke?
				if stroke then
					stroke.Color = t.AccentColor
				end
				local badge = card:FindFirstChild("StatusBadge") :: Frame?
				if badge then
					badge.BackgroundColor3 = t.BadgeBgColor
					local badgeLbl = badge:FindFirstChild("BadgeLabel") :: TextLabel?
					if badgeLbl then
						badgeLbl.TextColor3 = t.TitleColor
					end
				end
				local countLbl = card:FindFirstChild("CountdownLabel") :: TextLabel?
				if countLbl then
					countLbl.TextColor3 = t.CountdownColor
				end
				local track = card:FindFirstChild("ProgressTrack") :: Frame?
				local fill = if track then track:FindFirstChild("ProgressFill") :: Frame? else nil
				if fill then
					fill.BackgroundColor3 = t.AccentColor
				end
			end
		end
	end
end

function DynamicGateBuilder.UpdateGate(
	hub: Instance,
	isClosed: boolean,
	remainingSec: number,
	theme: GateTheme
)
	local gateModel = DynamicGateBuilder.BuildOrGetGate(hub)

	if gateModel:GetAttribute("CurrentTheme") ~= theme then
		DynamicGateBuilder.ApplyTheme(gateModel, theme)
	end

	local prevClosed = gateModel:GetAttribute("IsClosed")
	local stateChanged = (prevClosed ~= isClosed)
	gateModel:SetAttribute("IsClosed", isClosed)
	gateModel:SetAttribute("TargetY", if isClosed then CLOSED_Y else OPEN_Y)

	if isClosed then
		local prevMax = tonumber(gateModel:GetAttribute("MaxRemainingSec")) or 0
		if remainingSec > prevMax or prevMax <= 0 then
			gateModel:SetAttribute("MaxRemainingSec", math.max(1, remainingSec))
		end
	else
		gateModel:SetAttribute("MaxRemainingSec", nil)
	end

	local yOffset = if isClosed then 0 else OPEN_OFFSET
	if stateChanged then
		cancelModelTweens(gateModel)
		local tweenList: { Tween } = {}
		local shouldTween = RunService:IsRunning()
		local tweenInfo = TweenInfo.new(
			0.45,
			if isClosed then Enum.EasingStyle.Quad else Enum.EasingStyle.Quad,
			if isClosed then Enum.EasingDirection.Out else Enum.EasingDirection.In
		)

		for _, child in ipairs(gateModel:GetChildren()) do
			if child:IsA("BasePart") then
				local closedY = tonumber(child:GetAttribute("ClosedY"))
				if closedY then
					local curCF = child.CFrame
					local targetCF = (curCF - curCF.Position)
						+ Vector3.new(curCF.Position.X, closedY + yOffset, curCF.Position.Z)
					if shouldTween then
						local tw = TweenService:Create(child, tweenInfo, { CFrame = targetCF })
						tw:Play()
						table.insert(tweenList, tw)
					else
						child.CFrame = targetCF
					end
				end
			end
		end
		if #tweenList > 0 then
			activeTweens[gateModel] = tweenList
		end
	end

	local plaque = gateModel:FindFirstChild("CenterPlaque")
	if plaque then
		local secText = if isClosed then string.format("%ds", math.max(0, math.ceil(remainingSec))) else "OPEN"
		local maxSec = tonumber(gateModel:GetAttribute("MaxRemainingSec")) or math.max(1, remainingSec)
		local fillRatio = if isClosed then math.clamp(remainingSec / math.max(1, maxSec), 0.04, 1) else 1

		for _, guiName in ipairs({ "Sign_Front", "Sign_Back" }) do
			local gui = plaque:FindFirstChild(guiName) :: SurfaceGui?
			local card = if gui then gui:FindFirstChild("Card") :: Frame? else nil
			if card then
				local countLbl = card:FindFirstChild("CountdownLabel") :: TextLabel?
				if countLbl and countLbl.Text ~= secText then
					countLbl.Text = secText
				end
				local track = card:FindFirstChild("ProgressTrack") :: Frame?
				local fill = if track then track:FindFirstChild("ProgressFill") :: Frame? else nil
				if fill then
					fill.Size = UDim2.fromScale(fillRatio, 1)
				end
			end
		end
	end

	for _, emitter in ipairs(gateModel:GetDescendants()) do
		if emitter:IsA("ParticleEmitter") and emitter.Name == "ThemeMotes" then
			local targetRate = if isClosed then 8 else 0
			if emitter.Rate ~= targetRate then
				emitter.Rate = targetRate
			end
		end
	end
end

return DynamicGateBuilder
