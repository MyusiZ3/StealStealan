--!strict
-- DynamicGateBuilder.luau
-- 3D Dynamic Biome/Event Gate Barrier with 4 Themed Visuals (Wood, Ice, Lava, Cosmic)
-- Features:
--   - Extremely low part count (under 12 parts total, zero physics overhead)
--   - Smooth raise/lower transitions between OPEN and RESETTING states
--   - Crisp dual-sided countdown SurfaceGui on the center Paw emblem plaque
--   - 4 Dynamic Themes:
--       * Wood: Classic Sanctuary timber beam, bronze brackets, golden paw
--       * Ice: Glacial ice beam, frost crystal spires, cyan neon paw, frost motes
--       * Lava: Volcanic basalt beam, glowing magma veins, fiery paw, flame motes
--       * Cosmic: Void indigo beam, starlight neon trim, celestial paw, star motes

local TweenService = game:GetService("TweenService")

local DynamicGateBuilder = {}

export type GateTheme = "Wood" | "Ice" | "Lava" | "Cosmic"

export type ThemeConfig = {
	title: string,
	mainColor: Color3,
	mainMaterial: Enum.Material,
	railColor: Color3,
	railMaterial: Enum.Material,
	bracketColor: Color3,
	bracketMaterial: Enum.Material,
	plaqueColor: Color3,
	plaqueMaterial: Enum.Material,
	pawColor: Color3,
	pawMaterial: Enum.Material,
	accentColor: Color3,
	accentMaterial: Enum.Material,
	titleColor: Color3,
	textColor: Color3,
	strokeColor: Color3,
	cdColor: Color3,
	particleTexture: string?,
	particleColor: Color3?,
}

local THEMES: { [GateTheme]: ThemeConfig } = {
	Wood = {
		title = "SANCTUARY GATE",
		mainColor = Color3.fromRGB(118, 68, 38),
		mainMaterial = Enum.Material.Wood,
		railColor = Color3.fromRGB(78, 44, 26),
		railMaterial = Enum.Material.Wood,
		bracketColor = Color3.fromRGB(58, 52, 48),
		bracketMaterial = Enum.Material.Cobblestone,
		plaqueColor = Color3.fromRGB(92, 54, 30),
		plaqueMaterial = Enum.Material.Wood,
		pawColor = Color3.fromRGB(246, 198, 72),
		pawMaterial = Enum.Material.Neon,
		accentColor = Color3.fromRGB(224, 168, 74),
		accentMaterial = Enum.Material.SmoothPlastic,
		titleColor = Color3.fromRGB(255, 232, 178),
		textColor = Color3.fromRGB(255, 248, 235),
		strokeColor = Color3.fromRGB(54, 28, 12),
		cdColor = Color3.fromRGB(255, 218, 92),
		particleTexture = nil,
		particleColor = nil,
	},
	Ice = {
		title = "GLACIAL FROST GATE",
		mainColor = Color3.fromRGB(120, 205, 245),
		mainMaterial = Enum.Material.Ice,
		railColor = Color3.fromRGB(180, 235, 255),
		railMaterial = Enum.Material.SmoothPlastic,
		bracketColor = Color3.fromRGB(74, 155, 208),
		bracketMaterial = Enum.Material.Cobblestone,
		plaqueColor = Color3.fromRGB(42, 118, 178),
		plaqueMaterial = Enum.Material.Ice,
		pawColor = Color3.fromRGB(168, 245, 255),
		pawMaterial = Enum.Material.Neon,
		accentColor = Color3.fromRGB(80, 238, 255),
		accentMaterial = Enum.Material.Neon,
		titleColor = Color3.fromRGB(178, 238, 255),
		textColor = Color3.fromRGB(224, 250, 255),
		strokeColor = Color3.fromRGB(20, 54, 86),
		cdColor = Color3.fromRGB(132, 238, 255),
		particleTexture = "rbxassetid://14032952906",
		particleColor = Color3.fromRGB(142, 238, 255),
	},
	Lava = {
		title = "VOLCANIC MAGMA GATE",
		mainColor = Color3.fromRGB(38, 28, 30),
		mainMaterial = Enum.Material.Basalt,
		railColor = Color3.fromRGB(68, 36, 34),
		railMaterial = Enum.Material.Cobblestone,
		bracketColor = Color3.fromRGB(52, 24, 26),
		bracketMaterial = Enum.Material.Basalt,
		plaqueColor = Color3.fromRGB(34, 20, 22),
		plaqueMaterial = Enum.Material.Basalt,
		pawColor = Color3.fromRGB(255, 138, 32),
		pawMaterial = Enum.Material.Neon,
		accentColor = Color3.fromRGB(255, 64, 18),
		accentMaterial = Enum.Material.Neon,
		titleColor = Color3.fromRGB(255, 188, 118),
		textColor = Color3.fromRGB(255, 236, 210),
		strokeColor = Color3.fromRGB(72, 16, 12),
		cdColor = Color3.fromRGB(255, 154, 46),
		particleTexture = "rbxassetid://14032952906",
		particleColor = Color3.fromRGB(255, 84, 24),
	},
	Cosmic = {
		title = "COSMIC VOID GATE",
		mainColor = Color3.fromRGB(28, 20, 54),
		mainMaterial = Enum.Material.SmoothPlastic,
		railColor = Color3.fromRGB(72, 46, 128),
		railMaterial = Enum.Material.Neon,
		bracketColor = Color3.fromRGB(48, 32, 88),
		bracketMaterial = Enum.Material.Cobblestone,
		plaqueColor = Color3.fromRGB(38, 24, 74),
		plaqueMaterial = Enum.Material.SmoothPlastic,
		pawColor = Color3.fromRGB(248, 182, 255),
		pawMaterial = Enum.Material.Neon,
		accentColor = Color3.fromRGB(198, 112, 255),
		accentMaterial = Enum.Material.Neon,
		titleColor = Color3.fromRGB(238, 182, 255),
		textColor = Color3.fromRGB(246, 228, 255),
		strokeColor = Color3.fromRGB(48, 16, 76),
		cdColor = Color3.fromRGB(224, 148, 255),
		particleTexture = "rbxassetid://14032952906",
		particleColor = Color3.fromRGB(214, 148, 255),
	},
}

-- Geometry Constants
local GATE_Z = 144.5
local CLOSED_Y = 4.8
local OPEN_Y = -14.0

local function makeGatePart(name: string, size: Vector3, parent: Instance): Part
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
	p.Parent = parent
	return p
end

local function buildSignGui(plaque: Part, face: Enum.NormalId, themeCfg: ThemeConfig): (SurfaceGui, TextLabel, TextLabel)
	local guiName = "Sign_" .. face.Name
	local existing = plaque:FindFirstChild(guiName) :: SurfaceGui?
	if existing then
		existing:Destroy()
	end

	local sg = Instance.new("SurfaceGui")
	sg.Name = guiName
	sg.Face = face
	sg.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	sg.CanvasSize = Vector2.new(500, 240)
	sg.LightInfluence = 0
	sg.Brightness = 1.15
	sg.Parent = plaque

	local rootFrame = Instance.new("Frame")
	rootFrame.Name = "RootFrame"
	rootFrame.Size = UDim2.fromScale(1, 1)
	rootFrame.BackgroundTransparency = 1
	rootFrame.Parent = sg

	local titleLbl = Instance.new("TextLabel")
	titleLbl.Name = "TitleLabel"
	titleLbl.Size = UDim2.new(1, 0, 0.28, 0)
	titleLbl.Position = UDim2.new(0, 0, 0.08, 0)
	titleLbl.BackgroundTransparency = 1
	titleLbl.Text = "CRATES RESET IN"
	titleLbl.TextColor3 = themeCfg.titleColor
	titleLbl.Font = Enum.Font.FredokaOne
	titleLbl.TextScaled = true
	titleLbl.Parent = rootFrame

	local s1 = Instance.new("UIStroke")
	s1.Name = "TitleStroke"
	s1.Thickness = 3.2
	s1.Color = themeCfg.strokeColor
	s1.Parent = titleLbl

	local cdLbl = Instance.new("TextLabel")
	cdLbl.Name = "CountdownLabel"
	cdLbl.Size = UDim2.new(1, 0, 0.52, 0)
	cdLbl.Position = UDim2.new(0, 0, 0.40, 0)
	cdLbl.BackgroundTransparency = 1
	cdLbl.Text = "30s"
	cdLbl.TextColor3 = themeCfg.cdColor
	cdLbl.Font = Enum.Font.FredokaOne
	cdLbl.TextScaled = true
	cdLbl.Parent = rootFrame

	local s2 = Instance.new("UIStroke")
	s2.Name = "CdStroke"
	s2.Thickness = 5.0
	s2.Color = themeCfg.strokeColor
	s2.Parent = cdLbl

	return sg, titleLbl, cdLbl
end

function DynamicGateBuilder.BuildOrGetGate(hub: Instance): Model
	local existing = hub:FindFirstChild("SanctuaryResetGate3D") :: Model?
	if existing and existing:FindFirstChild("MainBeam") then
		return existing
	end
	if existing then
		existing:Destroy()
	end

	local m = Instance.new("Model")
	m.Name = "SanctuaryResetGate3D"
	m:SetAttribute("CurrentTheme", "Wood")
	m:SetAttribute("IsClosed", false)
	m:SetAttribute("TargetY", OPEN_Y)

	-- 1. Main Spanning Barrier Beam (Span 41.5 studs across archway)
	local mainBeam = makeGatePart("MainBeam", Vector3.new(41.6, 4.4, 2.0), m)
	mainBeam.CFrame = CFrame.new(0, OPEN_Y, GATE_Z)

	-- 2. Top & Bottom Rails
	local topRail = makeGatePart("TopRail", Vector3.new(42.4, 0.75, 2.5), m)
	topRail.CFrame = CFrame.new(0, OPEN_Y + 2.5, GATE_Z)

	local botRail = makeGatePart("BottomRail", Vector3.new(42.4, 0.75, 2.5), m)
	botRail.CFrame = CFrame.new(0, OPEN_Y - 2.5, GATE_Z)

	-- 3. Left & Right Pillar End Caps
	local leftCap = makeGatePart("LeftCap", Vector3.new(3.0, 5.8, 3.0), m)
	leftCap.CFrame = CFrame.new(-20.8, OPEN_Y, GATE_Z)

	local rightCap = makeGatePart("RightCap", Vector3.new(3.0, 5.8, 3.0), m)
	rightCap.CFrame = CFrame.new(20.8, OPEN_Y, GATE_Z)

	-- 4. Left & Right Themed Accents
	local leftAcc = makeGatePart("LeftAccent", Vector3.new(2.2, 2.6, 2.2), m)
	leftAcc.CFrame = CFrame.new(-20.8, OPEN_Y + 3.2, GATE_Z)

	local rightAcc = makeGatePart("RightAccent", Vector3.new(2.2, 2.6, 2.2), m)
	rightAcc.CFrame = CFrame.new(20.8, OPEN_Y + 3.2, GATE_Z)

	-- 5. Center Paw Plaque
	local plaque = makeGatePart("CenterPlaque", Vector3.new(12.0, 5.6, 2.7), m)
	plaque.CFrame = CFrame.new(0, OPEN_Y, GATE_Z)

	-- 6. Front & Back Paw Pads (Neon Emblems)
	local pawFront = makeGatePart("PawPadFront", Vector3.new(2.4, 1.8, 0.25), m)
	pawFront.CFrame = CFrame.new(0, OPEN_Y + 0.85, GATE_Z - 1.4)

	local pawBack = makeGatePart("PawPadBack", Vector3.new(2.4, 1.8, 0.25), m)
	pawBack.CFrame = CFrame.new(0, OPEN_Y + 0.85, GATE_Z + 1.4)

	-- 7. Plaque Motes Attachment
	local att = Instance.new("Attachment")
	att.Name = "MotesAttachment"
	att.Position = Vector3.new(0, 2.8, 0)
	att.Parent = plaque

	local motes = Instance.new("ParticleEmitter")
	motes.Name = "ThemeMotes"
	motes.Rate = 0
	motes.Lifetime = NumberRange.new(1.0, 1.6)
	motes.Speed = NumberRange.new(1.5, 3.0)
	motes.SpreadAngle = Vector2.new(15, 15)
	motes.EmissionDirection = Enum.NormalId.Top
	motes.Acceleration = Vector3.new(0, 1.2, 0)
	motes.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0.0, 0.35),
		NumberSequenceKeypoint.new(0.5, 0.55),
		NumberSequenceKeypoint.new(1.0, 0.0),
	})
	motes.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0.0, 1.0),
		NumberSequenceKeypoint.new(0.2, 0.2),
		NumberSequenceKeypoint.new(0.8, 0.35),
		NumberSequenceKeypoint.new(1.0, 1.0),
	})
	motes.LightEmission = 1.0
	motes.LightInfluence = 0
	motes.Parent = att

	m.PrimaryPart = mainBeam
	m.Parent = hub

	DynamicGateBuilder.ApplyTheme(m, "Wood")
	return m
end

function DynamicGateBuilder.ApplyTheme(gateModel: Model, theme: GateTheme)
	local cfg = THEMES[theme] or THEMES.Wood
	gateModel:SetAttribute("CurrentTheme", theme)

	local mainBeam = gateModel:FindFirstChild("MainBeam") :: Part?
	if mainBeam then
		mainBeam.Color = cfg.mainColor
		mainBeam.Material = cfg.mainMaterial
	end

	local topRail = gateModel:FindFirstChild("TopRail") :: Part?
	if topRail then
		topRail.Color = cfg.railColor
		topRail.Material = cfg.railMaterial
	end

	local botRail = gateModel:FindFirstChild("BottomRail") :: Part?
	if botRail then
		botRail.Color = cfg.railColor
		botRail.Material = cfg.railMaterial
	end

	for _, capName in ipairs({ "LeftCap", "RightCap" }) do
		local cap = gateModel:FindFirstChild(capName) :: Part?
		if cap then
			cap.Color = cfg.bracketColor
			cap.Material = cfg.bracketMaterial
		end
	end

	for _, accName in ipairs({ "LeftAccent", "RightAccent" }) do
		local acc = gateModel:FindFirstChild(accName) :: Part?
		if acc then
			acc.Color = cfg.accentColor
			acc.Material = cfg.accentMaterial
		end
	end

	local plaque = gateModel:FindFirstChild("CenterPlaque") :: Part?
	if plaque then
		plaque.Color = cfg.plaqueColor
		plaque.Material = cfg.plaqueMaterial

		for _, face in ipairs({ Enum.NormalId.Front, Enum.NormalId.Back }) do
			buildSignGui(plaque, face, cfg)
		end

		local att = plaque:FindFirstChild("MotesAttachment")
		local motes = if att then att:FindFirstChild("ThemeMotes") :: ParticleEmitter? else nil
		if motes then
			if cfg.particleTexture and cfg.particleColor then
				motes.Texture = cfg.particleTexture
				motes.Color = ColorSequence.new(cfg.particleColor)
			else
				motes.Rate = 0
			end
		end
	end

	for _, pawName in ipairs({ "PawPadFront", "PawPadBack" }) do
		local paw = gateModel:FindFirstChild(pawName) :: Part?
		if paw then
			paw.Color = cfg.pawColor
			paw.Material = cfg.pawMaterial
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
	local curTheme = gateModel:GetAttribute("CurrentTheme")
	if curTheme ~= theme then
		DynamicGateBuilder.ApplyTheme(gateModel, theme)
	end

	local cfg = THEMES[theme] or THEMES.Wood
	local targetY = if isClosed then CLOSED_Y else OPEN_Y
	local oldClosed = gateModel:GetAttribute("IsClosed") == true
	gateModel:SetAttribute("IsClosed", isClosed)
	gateModel:SetAttribute("TargetY", targetY)

	-- Update Y positions of all gate parts
	local plaque = gateModel:FindFirstChild("CenterPlaque") :: Part?
	local mainBeam = gateModel:FindFirstChild("MainBeam") :: Part?
	local topRail = gateModel:FindFirstChild("TopRail") :: Part?
	local botRail = gateModel:FindFirstChild("BottomRail") :: Part?
	local leftCap = gateModel:FindFirstChild("LeftCap") :: Part?
	local rightCap = gateModel:FindFirstChild("RightCap") :: Part?
	local leftAcc = gateModel:FindFirstChild("LeftAccent") :: Part?
	local rightAcc = gateModel:FindFirstChild("RightAccent") :: Part?
	local pawFront = gateModel:FindFirstChild("PawPadFront") :: Part?
	local pawBack = gateModel:FindFirstChild("PawPadBack") :: Part?

	if mainBeam then mainBeam.CFrame = CFrame.new(0, targetY, GATE_Z) end
	if topRail then topRail.CFrame = CFrame.new(0, targetY + 2.5, GATE_Z) end
	if botRail then botRail.CFrame = CFrame.new(0, targetY - 2.5, GATE_Z) end
	if leftCap then leftCap.CFrame = CFrame.new(-20.8, targetY, GATE_Z) end
	if rightCap then rightCap.CFrame = CFrame.new(20.8, targetY, GATE_Z) end
	if leftAcc then leftAcc.CFrame = CFrame.new(-20.8, targetY + 3.2, GATE_Z) end
	if rightAcc then rightAcc.CFrame = CFrame.new(20.8, targetY + 3.2, GATE_Z) end
	if plaque then plaque.CFrame = CFrame.new(0, targetY, GATE_Z) end
	if pawFront then pawFront.CFrame = CFrame.new(0, targetY + 0.85, GATE_Z - 1.4) end
	if pawBack then pawBack.CFrame = CFrame.new(0, targetY + 0.85, GATE_Z + 1.4) end

	-- Update countdown label & motes
	local sec = math.max(0, math.floor(remainingSec + 0.5))
	local cdText = if sec < 60
		then string.format("%ds", sec)
		else string.format("%dm %02ds", math.floor(sec / 60), sec % 60)

	if plaque then
		for _, face in ipairs({ Enum.NormalId.Front, Enum.NormalId.Back }) do
			local sg = plaque:FindFirstChild("Sign_" .. face.Name) :: SurfaceGui?
			if sg then
				sg.Enabled = isClosed
				local root = sg:FindFirstChild("RootFrame")
				if root then
					local cd = root:FindFirstChild("CountdownLabel") :: TextLabel?
					if cd then
						cd.Text = cdText
					end
				end
			end
		end

		local att = plaque:FindFirstChild("MotesAttachment")
		local motes = if att then att:FindFirstChild("ThemeMotes") :: ParticleEmitter? else nil
		if motes and cfg.particleTexture then
			motes.Rate = if isClosed then 3.0 else 0
		end
	end
end

return DynamicGateBuilder
