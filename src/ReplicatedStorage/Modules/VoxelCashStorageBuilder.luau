--!strict
-- VoxelCashStorageBuilder.luau
-- Builds & updates the compact Voxel Wooden Cash Storage Pad (~6.0 x 4.8 x 5.6 studs)
-- matching Wild Rescue visual style: stone foundation with corner lanterns & greenery,
-- open wooden treasure chest with paw medallion & dynamic gold coins + sparkles/glow,
-- and wooden signboard post with hanging lantern, golden paw crest, and live dark display.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local CashStationMesh = require(script.Parent.CashStationMesh)

local FormatUtil = require(ReplicatedStorage.Modules.FormatUtil)

local VoxelCashStorageBuilder = {}

-- Warm Wild Rescue Voxel Palette
local WOOD_HIGHLIGHT = Color3.fromRGB(216, 134, 58)
local WOOD_MAIN = Color3.fromRGB(186, 106, 44)
local WOOD_MID = Color3.fromRGB(152, 82, 32)
local WOOD_DARK = Color3.fromRGB(102, 54, 22)
local WOOD_DEEP = Color3.fromRGB(64, 34, 14)

local STONE_LIGHT = Color3.fromRGB(174, 178, 190)
local STONE_MID = Color3.fromRGB(134, 138, 152)
local STONE_DARK = Color3.fromRGB(88, 92, 106)
local IRON_DARK = Color3.fromRGB(48, 52, 62)

local GOLD_BRIGHT = Color3.fromRGB(255, 222, 68)
local GOLD_MID = Color3.fromRGB(242, 178, 34)
local GOLD_DARK = Color3.fromRGB(186, 114, 22)

local LANTERN_GLOW = Color3.fromRGB(255, 226, 98)
local RAY_GLOW = Color3.fromRGB(255, 232, 78)

local LEAF_BRIGHT = Color3.fromRGB(122, 214, 58)
local LEAF_MID = Color3.fromRGB(78, 174, 48)
local WHITE = Color3.fromRGB(252, 250, 246)
local DISPLAY_SLATE = Color3.fromRGB(30, 34, 44)

local LEGACY_CASH_NAMES = {
	"CashCollectorPad",
	"CashCollectorPad_Visual",
	"CashCollectorPad_Plinth",
	"CashCollectorPad_NeonRim",
	"CashCollectorPad_Halo",
	"CashCollectorPad_Corner_1",
	"CashCollectorPad_Corner_2",
	"CashCollectorPad_Corner_3",
	"CashCollectorPad_Corner_4",
	"CashCollectorPad_CornerGlow_1",
	"CashCollectorPad_CornerGlow_2",
	"CashCollectorPad_CornerGlow_3",
	"CashCollectorPad_CornerGlow_4",
	"VoxelCashPile",
}

local function makeVisPart(props: {
	name: string,
	size: Vector3,
	cframe: CFrame,
	color: Color3,
	material: Enum.Material?,
	shape: Enum.PartType?,
	transparency: number?,
	castShadow: boolean?,
	parent: Instance,
}): Part
	local p = Instance.new("Part")
	p.Name = props.name
	p.Size = props.size
	p.CFrame = props.cframe
	p.Color = props.color
	p.Material = props.material or Enum.Material.SmoothPlastic
	if props.shape then
		p.Shape = props.shape
	end
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = if props.castShadow ~= nil then props.castShadow else true
	p.Transparency = props.transparency or 0
	p.Parent = props.parent
	return p
end

-- Maps viewer-relative coords (viewerX < 0 left, + right; frontDist > 0 toward player) to groundedCF.
local function viewerCF(groundedCF: CFrame, viewerX: number, y: number, frontDist: number): CFrame
	return groundedCF * CFrame.new(-viewerX, y, -frontDist)
end

local function buildVoxelPaw(parent: Instance, originCF: CFrame, s: number, color: Color3, prefix: string)
	makeVisPart({
		name = prefix .. "_Palm",
		size = Vector3.new(1.24 * s, 0.90 * s, 0.16 * s),
		cframe = originCF * CFrame.new(0, -0.24 * s, 0),
		color = color,
		castShadow = false,
		parent = parent,
	})
	makeVisPart({
		name = prefix .. "_PalmTop",
		size = Vector3.new(0.88 * s, 0.34 * s, 0.16 * s),
		cframe = originCF * CFrame.new(0, 0.28 * s, 0),
		color = color,
		castShadow = false,
		parent = parent,
	})
	for idx, off in ipairs({
		Vector3.new(-0.74, 0.42, 0),
		Vector3.new(-0.26, 0.78, 0),
		Vector3.new(0.26, 0.78, 0),
		Vector3.new(0.74, 0.42, 0),
	}) do
		makeVisPart({
			name = prefix .. "_Toe" .. idx,
			size = Vector3.new(0.36 * s, 0.40 * s, 0.16 * s),
			cframe = originCF * CFrame.new(off * s),
			color = color,
			castShadow = false,
			parent = parent,
		})
	end
end

local function buildBushCluster(parent: Instance, baseCF: CFrame, scale: number, tag: string)
	makeVisPart({
		name = tag .. "_Main",
		size = Vector3.new(0.62, 0.50, 0.62) * scale,
		cframe = baseCF * CFrame.new(0, 0.25 * scale, 0),
		color = LEAF_MID,
		parent = parent,
	})
	makeVisPart({
		name = tag .. "_Top",
		size = Vector3.new(0.46, 0.34, 0.46) * scale,
		cframe = baseCF * CFrame.new(0.06 * scale, 0.56 * scale, -0.04 * scale),
		color = LEAF_BRIGHT,
		parent = parent,
	})
end

local function buildFlower(parent: Instance, baseCF: CFrame, tag: string)
	makeVisPart({
		name = tag .. "_Stem",
		size = Vector3.new(0.10, 0.18, 0.10),
		cframe = baseCF * CFrame.new(0, 0.09, 0),
		color = LEAF_MID,
		castShadow = false,
		parent = parent,
	})
	makeVisPart({
		name = tag .. "_Petals",
		size = Vector3.new(0.28, 0.08, 0.28),
		cframe = baseCF * CFrame.new(0, 0.20, 0),
		color = WHITE,
		castShadow = false,
		parent = parent,
	})
	makeVisPart({
		name = tag .. "_Center",
		size = Vector3.new(0.12, 0.10, 0.12),
		cframe = baseCF * CFrame.new(0, 0.21, 0),
		color = GOLD_BRIGHT,
		castShadow = false,
		parent = parent,
	})
end

local function attachHeaderGui(headerBoard: Part)
	local gui = Instance.new("SurfaceGui")
	gui.Name = "HeaderGui"
	gui.Face = Enum.NormalId.Front
	gui.Active = false
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 76
	gui.LightInfluence = 0
	gui.Parent = headerBoard

	local root = Instance.new("Frame")
	root.Size = UDim2.fromScale(1, 1)
	root.BackgroundTransparency = 1
	root.BorderSizePixel = 0
	root.Parent = gui

	local topLbl = Instance.new("TextLabel")
	topLbl.Name = "TopTitle"
	topLbl.Size = UDim2.fromScale(0.92, 0.38)
	topLbl.Position = UDim2.fromScale(0.04, 0.06)
	topLbl.BackgroundTransparency = 1
	topLbl.Text = "COLLECT"
	topLbl.TextColor3 = Color3.fromRGB(255, 255, 255)
	topLbl.Font = Enum.Font.FredokaOne
	topLbl.TextScaled = true
	topLbl.ZIndex = 2
	topLbl.Parent = root
	local topStroke = Instance.new("UIStroke")
	topStroke.Thickness = 5
	topStroke.Color = Color3.fromRGB(38, 20, 8)
	topStroke.Parent = topLbl

	local botLbl = Instance.new("TextLabel")
	botLbl.Name = "BottomTitle"
	botLbl.Size = UDim2.fromScale(0.94, 0.54)
	botLbl.Position = UDim2.fromScale(0.03, 0.42)
	botLbl.BackgroundTransparency = 1
	botLbl.Text = "CASH"
	botLbl.TextColor3 = Color3.fromRGB(255, 214, 52)
	botLbl.Font = Enum.Font.FredokaOne
	botLbl.TextScaled = true
	botLbl.ZIndex = 2
	botLbl.Parent = root
	local botStroke = Instance.new("UIStroke")
	botStroke.Thickness = 6
	botStroke.Color = Color3.fromRGB(38, 20, 8)
	botStroke.Parent = botLbl
end

local function attachDisplayGui(displayScreen: Part, transparentPanel: boolean?)
	local gui = Instance.new("SurfaceGui")
	gui.Name = "SignGui"
	gui.Face = Enum.NormalId.Front
	gui.Active = false
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 84
	gui.LightInfluence = 0
	gui.Parent = displayScreen

	local frame = Instance.new("Frame")
	frame.Name = "PanelFrame"
	frame.Size = UDim2.fromScale(1, 1)
	frame.BackgroundColor3 = Color3.fromRGB(30, 34, 44)
	frame.BackgroundTransparency = if transparentPanel then 1 else 0
	frame.BorderSizePixel = 0
	frame.Parent = gui

	local panelStroke = Instance.new("UIStroke")
	panelStroke.Thickness = 4
	panelStroke.Color = Color3.fromRGB(16, 18, 24)
	panelStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	panelStroke.Enabled = not transparentPanel
	panelStroke.Parent = frame

	local amountLbl = Instance.new("TextLabel")
	amountLbl.Name = "AmountLabel"
	amountLbl.Size = UDim2.fromScale(0.92, 0.36)
	amountLbl.Position = UDim2.fromScale(0.04, 0.06)
	amountLbl.BackgroundTransparency = 1
	amountLbl.Text = "$0"
	amountLbl.TextColor3 = Color3.fromRGB(190, 198, 212)
	amountLbl.Font = Enum.Font.FredokaOne
	amountLbl.TextScaled = true
	amountLbl.ZIndex = 2
	amountLbl.Parent = frame
	local amountStroke = Instance.new("UIStroke")
	amountStroke.Thickness = 3.2
	amountStroke.Color = Color3.fromRGB(10, 12, 16)
	amountStroke.Parent = amountLbl

	local rateLbl = Instance.new("TextLabel")
	rateLbl.Name = "RateLabel"
	rateLbl.Size = UDim2.fromScale(0.90, 0.16)
	rateLbl.Position = UDim2.fromScale(0.05, 0.41)
	rateLbl.BackgroundTransparency = 1
	rateLbl.Text = "$0/s"
	rateLbl.TextColor3 = Color3.fromRGB(160, 238, 178)
	rateLbl.Font = Enum.Font.FredokaOne
	rateLbl.TextScaled = true
	rateLbl.ZIndex = 2
	rateLbl.Parent = frame
	local rateStroke = Instance.new("UIStroke")
	rateStroke.Thickness = 2.0
	rateStroke.Color = Color3.fromRGB(10, 12, 16)
	rateStroke.Parent = rateLbl

	local collectBtn = Instance.new("Frame")
	collectBtn.Name = "CollectButton"
	collectBtn.Size = UDim2.fromScale(0.84, 0.32)
	collectBtn.Position = UDim2.fromScale(0.08, 0.61)
	collectBtn.BackgroundColor3 = Color3.new(1, 1, 1)
	collectBtn.BorderSizePixel = 0
	collectBtn.ZIndex = 2
	collectBtn.Parent = frame
	Instance.new("UICorner", collectBtn).CornerRadius = UDim.new(0.28, 0)

	local btnStroke = Instance.new("UIStroke")
	btnStroke.Thickness = 3.2
	btnStroke.Color = Color3.fromRGB(46, 26, 6)
	btnStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	btnStroke.Parent = collectBtn

	local grad = Instance.new("UIGradient")
	grad.Name = "ButtonGradient"
	grad.Rotation = 90
	grad.Color = ColorSequence.new(Color3.fromRGB(110, 92, 64), Color3.fromRGB(82, 68, 46))
	grad.Parent = collectBtn

	local collectLbl = Instance.new("TextLabel")
	collectLbl.Name = "CollectLabel"
	collectLbl.Size = UDim2.fromScale(0.90, 0.80)
	collectLbl.Position = UDim2.fromScale(0.05, 0.10)
	collectLbl.BackgroundTransparency = 1
	collectLbl.Text = "Collect"
	collectLbl.TextColor3 = Color3.fromRGB(255, 255, 255)
	collectLbl.Font = Enum.Font.FredokaOne
	collectLbl.TextScaled = true
	collectLbl.ZIndex = 3
	collectLbl.Parent = collectBtn
	local collectStroke = Instance.new("UIStroke")
	collectStroke.Thickness = 2.6
	collectStroke.Color = Color3.fromRGB(46, 26, 6)
	collectStroke.Parent = collectLbl
end

local function buildChestAnchor(visual: Model, gCF: CFrame, chestX: number, chestZ: number, y: number): Part
	local sparkleAnchor = makeVisPart({
		name = "ChestSparkleAnchor",
		size = Vector3.new(1.4, 0.4, 1.0),
		cframe = viewerCF(gCF, chestX, y, chestZ),
		color = GOLD_BRIGHT,
		transparency = 1,
		castShadow = false,
		parent = visual,
	})

	local glowLight = Instance.new("PointLight")
	glowLight.Name = "ChestGlowLight"
	glowLight.Color = Color3.fromRGB(255, 212, 72)
	glowLight.Range = 10
	glowLight.Brightness = 0
	glowLight.Enabled = false
	glowLight:SetAttribute("_ActiveEnabled", false)
	glowLight:SetAttribute("_BaseBrightness", 0)
	glowLight.Parent = sparkleAnchor

	local sparkles = Instance.new("ParticleEmitter")
	sparkles.Name = "CoinSparkles"
	sparkles.Color = ColorSequence.new(Color3.fromRGB(255, 246, 160), Color3.fromRGB(255, 198, 42))
	sparkles.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.14),
		NumberSequenceKeypoint.new(0.5, 0.22),
		NumberSequenceKeypoint.new(1, 0),
	})
	sparkles.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.15),
		NumberSequenceKeypoint.new(0.75, 0.25),
		NumberSequenceKeypoint.new(1, 1),
	})
	sparkles.Lifetime = NumberRange.new(0.65, 1.15)
	sparkles.Speed = NumberRange.new(0.9, 1.8)
	sparkles.SpreadAngle = Vector2.new(38, 38)
	sparkles.Acceleration = Vector3.new(0, 1.2, 0)
	sparkles.LightEmission = 0.9
	sparkles.Rate = 0
	sparkles.Enabled = false
	sparkles:SetAttribute("_ActiveEnabled", false)
	sparkles.Parent = sparkleAnchor

	return sparkleAnchor
end

local function mountBlenderStation(template: Model, visual: Model, cashPad: Part, gCF: CFrame)
	local anchor = buildChestAnchor(visual, gCF, -1.41, 0.38, 1.55)
	local coins = Instance.new("Model")
	coins.Name = "CoinsGroup"
	coins.Parent = visual
	for _, source in ipairs(template:GetChildren()) do
		if not source:IsA("BasePart") then continue end
		local part = source:Clone()
		part.CFrame = gCF * source.CFrame
		if part.Name == "Coins" then
			local fullOffset = anchor.CFrame:ToObjectSpace(part.CFrame)
			part:SetAttribute("CashCoinFullOffset", fullOffset)
			part.CFrame -= anchor.CFrame.UpVector * 0.75
			part.CastShadow = false
			part.Parent = coins
		else
			part.Parent = visual
		end
	end

	-- Screen text is live and the button has its own 3D click target.
	local display = makeVisPart({
		name = "DisplayScreen",
		size = Vector3.new(2.13, 1.64, 0.012),
		cframe = viewerCF(gCF, 1.28, 1.65, -0.360),
		color = DISPLAY_SLATE,
		transparency = 1,
		castShadow = false,
		parent = visual,
	})
	attachDisplayGui(display, true)
	local button = makeVisPart({
		name = "CashCollectButtonHitbox",
		size = Vector3.new(1.79, 0.525, 0.014),
		cframe = viewerCF(gCF, 1.28, 1.207, -0.344),
		color = GOLD_BRIGHT,
		transparency = 1,
		castShadow = false,
		parent = visual,
	})
	button.CanQuery = true
	local click = Instance.new("ClickDetector")
	click.Name = "CollectCashPrompt_Click"
	click.MaxActivationDistance = 24
	click.Parent = button
	-- Keep the step-on volume and keyboard prompt while allowing rays to reach the button.
	cashPad.CanQuery = false
	local broadClick = cashPad:FindFirstChildOfClass("ClickDetector")
	if broadClick then broadClick:Destroy() end
	visual:SetAttribute("BlenderCashStation", true)
end

export type BuildOptions = {
	groundedCF: CFrame,
	plotIndex: number,
	parent: Instance,
}

function VoxelCashStorageBuilder.Build(opts: BuildOptions): Part
	local mesh = CashStationMesh.GetTemplate()
	for _, oldName in ipairs(LEGACY_CASH_NAMES) do
		local existing = opts.parent:FindFirstChild(oldName)
		if existing then
			existing:Destroy()
		end
	end

	local gCF = opts.groundedCF

	-- Transparent interaction volume aligned flush over the ~6.0 x 4.9 x 5.2 storage station
	local cashPad = makeVisPart({
		name = "CashCollectorPad",
		size = Vector3.new(6.0, 5.2, 4.9),
		cframe = gCF * CFrame.new(0, 2.6, 0),
		color = Color3.fromRGB(255, 212, 64),
		transparency = 1,
		castShadow = false,
		parent = opts.parent,
	})
	cashPad.CanQuery = true
	cashPad:SetAttribute("PlotIndex", opts.plotIndex)

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "CollectCashPrompt"
	prompt.ActionText = "Collect Cash"
	prompt.ObjectText = ""
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 13
	prompt.RequiresLineOfSight = false
	prompt.Parent = cashPad

	local clickDetector = Instance.new("ClickDetector")
	clickDetector.Name = "CollectCashPrompt_Click"
	clickDetector.MaxActivationDistance = 24
	clickDetector.Parent = cashPad

	-- Sibling Model keeps all SurfaceGuis outside any BasePart ancestor
	local visual = Instance.new("Model")
	visual.Name = "CashCollectorPad_Visual"
	visual:SetAttribute("HasCash", false)
	visual:SetAttribute("BundleCount", 0)
	visual:SetAttribute("FillRatio", 0)
	visual:SetAttribute("PlotIndex", opts.plotIndex)
	visual.Parent = opts.parent

	if mesh then
		mountBlenderStation(mesh, visual, cashPad, gCF)
		return cashPad
	end

	-- =========================================================================
	-- A. Stone-Brick Perimeter Foundation & Wood Plank Floor (6.0 x 4.8 studs)
	-- =========================================================================
	local frontBlocks = {
		{ x = -1.92, w = 0.96, col = STONE_MID },
		{ x = -0.96, w = 0.96, col = STONE_LIGHT },
		{ x = 0.00, w = 0.96, col = STONE_DARK },
		{ x = 0.96, w = 0.96, col = STONE_LIGHT },
		{ x = 1.92, w = 0.96, col = STONE_MID },
	}
	for i, blk in ipairs(frontBlocks) do
		makeVisPart({
			name = "StoneCurbFront_" .. i,
			size = Vector3.new(blk.w, 0.42, 0.64),
			cframe = viewerCF(gCF, blk.x, 0.21, 2.08),
			color = blk.col,
			parent = visual,
		})
	end
	makeVisPart({
		name = "StoneCurbBack",
		size = Vector3.new(6.00, 0.42, 0.64),
		cframe = viewerCF(gCF, 0, 0.21, -2.08),
		color = STONE_MID,
		parent = visual,
	})
	makeVisPart({
		name = "StoneCurbLeft",
		size = Vector3.new(0.64, 0.42, 3.56),
		cframe = viewerCF(gCF, -2.68, 0.21, 0),
		color = STONE_LIGHT,
		parent = visual,
	})
	makeVisPart({
		name = "StoneCurbRight",
		size = Vector3.new(0.64, 0.42, 3.56),
		cframe = viewerCF(gCF, 2.68, 0.21, 0),
		color = STONE_MID,
		parent = visual,
	})

	-- Dark seam bed + 4 horizontal warm wooden floor planks inside the stone rim
	makeVisPart({
		name = "WoodDeckBed",
		size = Vector3.new(4.76, 0.24, 3.56),
		cframe = viewerCF(gCF, 0, 0.14, 0),
		color = WOOD_DEEP,
		parent = visual,
	})
	for i = 1, 4 do
		local frontD = 1.29 - (i - 1) * 0.86
		makeVisPart({
			name = "WoodPlank_" .. i,
			size = Vector3.new(4.72, 0.14, 0.78),
			cframe = viewerCF(gCF, 0, 0.29, frontD),
			color = if i % 2 == 1 then WOOD_MAIN else WOOD_MID,
			parent = visual,
		})
	end

	-- =========================================================================
	-- B. Corner Lantern Bollards, Voxel Bushes & Tiny Flower
	-- =========================================================================
	for idx, sideX in ipairs({ -2.56, 2.56 }) do
		makeVisPart({
			name = "CornerBollardBase_" .. idx,
			size = Vector3.new(0.84, 0.56, 0.84),
			cframe = viewerCF(gCF, sideX, 0.28, 1.98),
			color = STONE_MID,
			parent = visual,
		})
		makeVisPart({
			name = "CornerBollardCap_" .. idx,
			size = Vector3.new(0.70, 0.14, 0.70),
			cframe = viewerCF(gCF, sideX, 0.63, 1.98),
			color = STONE_LIGHT,
			parent = visual,
		})
		makeVisPart({
			name = "CornerLantern_" .. idx,
			size = Vector3.new(0.46, 0.46, 0.46),
			cframe = viewerCF(gCF, sideX, 0.93, 1.98),
			color = LANTERN_GLOW,
			material = Enum.Material.Neon,
			castShadow = false,
			parent = visual,
		})
	end

	buildBushCluster(visual, viewerCF(gCF, -2.42, 0.36, 1.12), 0.92, "BushLF")
	buildBushCluster(visual, viewerCF(gCF, -2.52, 0.36, -0.35), 1.05, "BushLB")
	buildBushCluster(visual, viewerCF(gCF, 1.96, 0.36, 1.56), 0.78, "BushRF")
	buildBushCluster(visual, viewerCF(gCF, 2.58, 0.36, 1.02), 0.88, "BushRS")
	buildFlower(visual, viewerCF(gCF, -0.02, 0.36, 0.28), "DeckFlower")

	-- =========================================================================
	-- C. Left Side: Compact Open Wooden Treasure Chest + Dynamic Coins
	-- =========================================================================
	local chestX = -1.26
	local chestZ = 0.18

	-- Hollow wooden box shell
	makeVisPart({
		name = "ChestFloor",
		size = Vector3.new(1.88, 0.24, 1.38),
		cframe = viewerCF(gCF, chestX, 0.48, chestZ),
		color = WOOD_DARK,
		parent = visual,
	})
	makeVisPart({
		name = "ChestWallFront",
		size = Vector3.new(2.04, 1.32, 0.22),
		cframe = viewerCF(gCF, chestX, 1.04, chestZ + 0.72),
		color = WOOD_MAIN,
		parent = visual,
	})
	makeVisPart({
		name = "ChestWallBack",
		size = Vector3.new(2.04, 1.32, 0.22),
		cframe = viewerCF(gCF, chestX, 1.04, chestZ - 0.72),
		color = WOOD_MID,
		parent = visual,
	})
	makeVisPart({
		name = "ChestWallLeft",
		size = Vector3.new(0.22, 1.32, 1.44),
		cframe = viewerCF(gCF, chestX - 0.94, 1.04, chestZ),
		color = WOOD_MID,
		parent = visual,
	})
	makeVisPart({
		name = "ChestWallRight",
		size = Vector3.new(0.22, 1.32, 1.44),
		cframe = viewerCF(gCF, chestX + 0.94, 1.04, chestZ),
		color = WOOD_HIGHLIGHT,
		parent = visual,
	})

	-- Dark-gray stone/iron corner brackets & open-chest upper rim
	for cIdx, offset in ipairs({
		Vector2.new(-0.98, 0.76),
		Vector2.new(0.98, 0.76),
		Vector2.new(-0.98, -0.76),
		Vector2.new(0.98, -0.76),
	}) do
		makeVisPart({
			name = "ChestCornerBracket_" .. cIdx,
			size = Vector3.new(0.28, 1.44, 0.28),
			cframe = viewerCF(gCF, chestX + offset.X, 1.08, chestZ + offset.Y),
			color = STONE_MID,
			parent = visual,
		})
	end
	makeVisPart({
		name = "ChestRimFront",
		size = Vector3.new(2.26, 0.24, 0.28),
		cframe = viewerCF(gCF, chestX, 1.76, chestZ + 0.76),
		color = STONE_LIGHT,
		parent = visual,
	})
	makeVisPart({
		name = "ChestRimBack",
		size = Vector3.new(2.26, 0.36, 0.34),
		cframe = viewerCF(gCF, chestX, 1.82, chestZ - 0.76),
		color = STONE_DARK,
		parent = visual,
	})
	makeVisPart({
		name = "ChestRimLeft",
		size = Vector3.new(0.28, 0.24, 1.56),
		cframe = viewerCF(gCF, chestX - 0.98, 1.76, chestZ),
		color = STONE_MID,
		parent = visual,
	})
	makeVisPart({
		name = "ChestRimRight",
		size = Vector3.new(0.28, 0.24, 1.56),
		cframe = viewerCF(gCF, chestX + 0.98, 1.76, chestZ),
		color = STONE_MID,
		parent = visual,
	})

	-- Front circular paw medallion on chest
	local chestMedCF = viewerCF(gCF, chestX, 1.06, chestZ + 0.88)
	makeVisPart({
		name = "ChestMedallionRim",
		size = Vector3.new(0.16, 0.92, 0.92),
		cframe = chestMedCF * CFrame.Angles(0, math.rad(90), 0),
		color = STONE_LIGHT,
		shape = Enum.PartType.Cylinder,
		parent = visual,
	})
	makeVisPart({
		name = "ChestMedallionCore",
		size = Vector3.new(0.20, 0.74, 0.74),
		cframe = chestMedCF * CFrame.Angles(0, math.rad(90), 0),
		color = IRON_DARK,
		shape = Enum.PartType.Cylinder,
		parent = visual,
	})
	buildVoxelPaw(visual, viewerCF(gCF, chestX, 1.05, chestZ + 1.00), 0.22, WHITE, "ChestPaw")

	-- Warm deep coin bed inside chest cavity + anchor for dynamic coin fill, glow, & sparkles
	makeVisPart({
		name = "ChestInnerGoldBed",
		size = Vector3.new(1.62, 0.26, 1.12),
		cframe = viewerCF(gCF, chestX, 0.74, chestZ),
		color = GOLD_DARK,
		castShadow = false,
		parent = visual,
	})

	local sparkleAnchor = buildChestAnchor(visual, gCF, chestX, chestZ, 1.88)

	-- Dynamic coins group (moves smoothly via Y offsets relative to ChestSparkleAnchor; Transparency stays 0 for PlotPrivacy!)
	local coinsGroup = Instance.new("Model")
	coinsGroup.Name = "CoinsGroup"
	coinsGroup.Parent = visual

	local coinSpecs = {
		{ name = "CoinMound", sz = Vector3.new(1.56, 0.44, 1.06), col = GOLD_MID, shape = Enum.PartType.Block, rx = 0, ry = 0, rz = 0, relX = 0, relZ = 0, emptyY = -1.04, fullY = -0.18 },
		{ name = "GoldCoin_1", sz = Vector3.new(0.16, 0.66, 0.66), col = GOLD_BRIGHT, shape = Enum.PartType.Cylinder, rx = 0, ry = 82, rz = 12, relX = -0.34, relZ = -0.10, emptyY = -1.02, fullY = 0.10 },
		{ name = "GoldCoin_2", sz = Vector3.new(0.16, 0.64, 0.64), col = GOLD_BRIGHT, shape = Enum.PartType.Cylinder, rx = 8, ry = 95, rz = -8, relX = 0.28, relZ = -0.14, emptyY = -1.02, fullY = 0.08 },
		{ name = "GoldCoin_3", sz = Vector3.new(0.16, 0.68, 0.68), col = GOLD_BRIGHT, shape = Enum.PartType.Cylinder, rx = -6, ry = 88, rz = 6, relX = -0.02, relZ = 0.12, emptyY = -1.02, fullY = 0.14 },
		{ name = "GoldCoin_4", sz = Vector3.new(0.15, 0.56, 0.56), col = GOLD_MID, shape = Enum.PartType.Cylinder, rx = 14, ry = 104, rz = -12, relX = 0.48, relZ = 0.08, emptyY = -1.02, fullY = 0.02 },
	}
	for _, spec in ipairs(coinSpecs) do
		local cPart = makeVisPart({
			name = spec.name,
			size = spec.sz,
			cframe = sparkleAnchor.CFrame
				* CFrame.new(spec.relX, spec.emptyY, spec.relZ)
				* CFrame.Angles(math.rad(spec.rx), math.rad(spec.ry), math.rad(spec.rz)),
			color = spec.col,
			shape = spec.shape,
			castShadow = false,
			parent = coinsGroup,
		})
		cPart:SetAttribute("RelX", spec.relX)
		cPart:SetAttribute("RelZ", spec.relZ)
		cPart:SetAttribute("EmptyY", spec.emptyY)
		cPart:SetAttribute("FullY", spec.fullY)
		cPart:SetAttribute("RotX", spec.rx)
		cPart:SetAttribute("RotY", spec.ry)
		cPart:SetAttribute("RotZ", spec.rz)
	end

	-- =========================================================================
	-- D. Right Side: Wooden Signpost, Hanging Lantern, Medallion, Header & Dark Panel
	-- =========================================================================
	local signCenterX = 1.36
	local signFrontD = -0.74

	-- Main vertical wooden support post on viewer's left of signboard + cap
	makeVisPart({
		name = "SignPostMain",
		size = Vector3.new(0.54, 4.70, 0.54),
		cframe = viewerCF(gCF, -0.02, 2.71, signFrontD),
		color = WOOD_MAIN,
		parent = visual,
	})
	makeVisPart({
		name = "SignPostCap",
		size = Vector3.new(0.66, 0.20, 0.66),
		cframe = viewerCF(gCF, -0.02, 5.14, signFrontD),
		color = WOOD_HIGHLIGHT,
		parent = visual,
	})
	makeVisPart({
		name = "SignPostStoneFoot",
		size = Vector3.new(0.70, 0.44, 0.70),
		cframe = viewerCF(gCF, -0.02, 0.58, signFrontD),
		color = STONE_MID,
		parent = visual,
	})

	-- Hanging lantern on iron bracket above chest
	makeVisPart({
		name = "LanternBracketArm",
		size = Vector3.new(0.84, 0.14, 0.14),
		cframe = viewerCF(gCF, -0.58, 4.72, signFrontD + 0.10),
		color = IRON_DARK,
		parent = visual,
	})
	makeVisPart({
		name = "LanternHook",
		size = Vector3.new(0.14, 0.24, 0.14),
		cframe = viewerCF(gCF, -0.88, 4.54, signFrontD + 0.10),
		color = IRON_DARK,
		parent = visual,
	})
	makeVisPart({
		name = "HangingLanternTop",
		size = Vector3.new(0.64, 0.16, 0.64),
		cframe = viewerCF(gCF, -0.88, 4.34, signFrontD + 0.10),
		color = WOOD_MAIN,
		parent = visual,
	})
	makeVisPart({
		name = "HangingLanternCore",
		size = Vector3.new(0.46, 0.54, 0.46),
		cframe = viewerCF(gCF, -0.88, 3.99, signFrontD + 0.10),
		color = LANTERN_GLOW,
		material = Enum.Material.Neon,
		castShadow = false,
		parent = visual,
	})
	makeVisPart({
		name = "HangingLanternBot",
		size = Vector3.new(0.56, 0.14, 0.56),
		cframe = viewerCF(gCF, -0.88, 3.65, signFrontD + 0.10),
		color = WOOD_DARK,
		parent = visual,
	})

	-- Golden Coin Paw Medallion atop signboard + 2 bright yellow rays
	local crestCF = viewerCF(gCF, signCenterX, 4.92, signFrontD)
	makeVisPart({
		name = "CrestCoinRim",
		size = Vector3.new(0.22, 1.38, 1.38),
		cframe = crestCF * CFrame.Angles(0, math.rad(90), 0),
		color = GOLD_MID,
		shape = Enum.PartType.Cylinder,
		parent = visual,
	})
	makeVisPart({
		name = "CrestCoinInner",
		size = Vector3.new(0.26, 1.10, 1.10),
		cframe = crestCF * CFrame.Angles(0, math.rad(90), 0),
		color = GOLD_BRIGHT,
		shape = Enum.PartType.Cylinder,
		parent = visual,
	})
	buildVoxelPaw(visual, crestCF * CFrame.new(0, 0, -0.14), 0.32, WHITE, "CrestPawF")
	buildVoxelPaw(visual, crestCF * CFrame.new(0, 0, 0.14), 0.32, WHITE, "CrestPawB")

	makeVisPart({
		name = "CrestRay_L",
		size = Vector3.new(0.18, 0.52, 0.14),
		cframe = viewerCF(gCF, signCenterX - 0.96, 4.96, signFrontD) * CFrame.Angles(0, 0, math.rad(-32)),
		color = RAY_GLOW,
		material = Enum.Material.Neon,
		castShadow = false,
		parent = visual,
	})
	makeVisPart({
		name = "CrestRay_R",
		size = Vector3.new(0.18, 0.52, 0.14),
		cframe = viewerCF(gCF, signCenterX + 0.96, 4.96, signFrontD) * CFrame.Angles(0, 0, math.rad(32)),
		color = RAY_GLOW,
		material = Enum.Material.Neon,
		castShadow = false,
		parent = visual,
	})

	-- Upper Wooden Plank Signboard ("COLLECT CASH")
	local headerBoard = makeVisPart({
		name = "HeaderBoard",
		size = Vector3.new(2.74, 1.54, 0.42),
		cframe = viewerCF(gCF, signCenterX, 3.55, signFrontD),
		color = WOOD_MAIN,
		parent = visual,
	})
	makeVisPart({
		name = "HeaderTopBeam",
		size = Vector3.new(2.96, 0.30, 0.48),
		cframe = viewerCF(gCF, signCenterX, 4.24, signFrontD),
		color = WOOD_HIGHLIGHT,
		parent = visual,
	})
	for rIdx, rx in ipairs({ -1.16, 1.16 }) do
		makeVisPart({
			name = "HeaderStud_" .. rIdx,
			size = Vector3.new(0.16, 0.16, 0.52),
			cframe = viewerCF(gCF, signCenterX + rx, 4.24, signFrontD),
			color = IRON_DARK,
			castShadow = false,
			parent = visual,
		})
	end
	attachHeaderGui(headerBoard)

	-- Lower Dark Display Panel + Wooden Frame + Stone Foot Blocks
	makeVisPart({
		name = "DisplayStileL",
		size = Vector3.new(0.24, 2.38, 0.44),
		cframe = viewerCF(gCF, signCenterX - 1.24, 1.62, signFrontD),
		color = WOOD_MAIN,
		parent = visual,
	})
	makeVisPart({
		name = "DisplayStileR",
		size = Vector3.new(0.24, 2.38, 0.44),
		cframe = viewerCF(gCF, signCenterX + 1.24, 1.62, signFrontD),
		color = WOOD_MAIN,
		parent = visual,
	})
	makeVisPart({
		name = "DisplayBottomSill",
		size = Vector3.new(2.72, 0.26, 0.44),
		cframe = viewerCF(gCF, signCenterX, 0.49, signFrontD),
		color = WOOD_DARK,
		parent = visual,
	})
	makeVisPart({
		name = "DisplayStoneFoot",
		size = Vector3.new(0.68, 0.50, 0.62),
		cframe = viewerCF(gCF, signCenterX + 1.26, 0.61, signFrontD),
		color = STONE_MID,
		parent = visual,
	})

	local displayScreen = makeVisPart({
		name = "DisplayScreen",
		size = Vector3.new(2.24, 2.16, 0.30),
		cframe = viewerCF(gCF, signCenterX, 1.70, signFrontD + 0.04),
		color = DISPLAY_SLATE,
		castShadow = false,
		parent = visual,
	})
	attachDisplayGui(displayScreen)

	return cashPad
end

function VoxelCashStorageBuilder.UpgradeExisting(plot: Model)
	local currentVisual = plot:FindFirstChild("CashCollectorPad_Visual")
	if currentVisual and currentVisual:GetAttribute("BlenderCashStation") == true then return end
	local pad = plot:FindFirstChild("CashCollectorPad")
	if not pad or not pad:IsA("BasePart") or not CashStationMesh.GetTemplate() then return end
	VoxelCashStorageBuilder.Build({
		groundedCF = pad.CFrame * CFrame.new(0, -pad.Size.Y / 2, 0),
		plotIndex = tonumber(plot:GetAttribute("PlotIndex")) or 0,
		parent = plot,
	})
end

local coinTweens: { [BasePart]: Tween } = setmetatable({}, { __mode = "k" })

function VoxelCashStorageBuilder.UpdateState(plotModel: Model, unclaimedCoins: number, incomePerSec: number): number
	local visual = plotModel:FindFirstChild("CashCollectorPad_Visual")
	if not visual or not visual:IsA("Model") then
		return 0
	end

	local amount = math.max(0, math.floor(tonumber(unclaimedCoins) or 0))
	local perSec = math.max(0, tonumber(incomePerSec) or 0)
	local hasCash = (amount >= 1)

	local fillRatio = 0
	local bundleCount = 0
	if hasCash then
		local refFull = math.max(25, perSec * 15)
		fillRatio = math.clamp(0.28 + 0.72 * math.min(1, amount / refFull), 0.28, 1.0)
		bundleCount = math.clamp(math.floor(5 + 10 * fillRatio + 0.5), 5, 16)
	end

	-- Update live DisplayScreen SurfaceGui
	local screen = visual:FindFirstChild("DisplayScreen")
	local gui = if screen then screen:FindFirstChild("SignGui") else nil
	local frame = if gui then gui:FindFirstChild("PanelFrame") else nil
	if frame then
		local amountLbl = frame:FindFirstChild("AmountLabel")
		if amountLbl and amountLbl:IsA("TextLabel") then
			amountLbl.Text = "$" .. FormatUtil.Number(amount)
			amountLbl.TextColor3 = if hasCash then Color3.fromRGB(255, 255, 255) else Color3.fromRGB(190, 198, 212)
		end

		local rateLbl = frame:FindFirstChild("RateLabel")
		if rateLbl and rateLbl:IsA("TextLabel") then
			rateLbl.Text = if perSec > 0 then ("+$" .. FormatUtil.Number(perSec) .. "/s") else "$0/s"
		end

		local collectBtn = frame:FindFirstChild("CollectButton")
		local grad = if collectBtn then collectBtn:FindFirstChild("ButtonGradient") else nil
		if grad and grad:IsA("UIGradient") then
			grad.Color = if hasCash
				then ColorSequence.new(Color3.fromRGB(255, 196, 54), Color3.fromRGB(237, 146, 16))
				else ColorSequence.new(Color3.fromRGB(110, 92, 64), Color3.fromRGB(82, 68, 46))
		end
	end

	-- Move chest coins smoothly by offset (keeps Transparency untouched for RoamingPenClient privacy)
	local anchor = visual:FindFirstChild("ChestSparkleAnchor")
	if anchor and anchor:IsA("BasePart") then
		local coinsGroup = visual:FindFirstChild("CoinsGroup")
		if coinsGroup and coinsGroup:IsA("Model") then
			for _, child in ipairs(coinsGroup:GetChildren()) do
				if child:IsA("BasePart") then
					local fullOffset = child:GetAttribute("CashCoinFullOffset")
					if typeof(fullOffset) == "CFrame" then
						local depth = -0.75 * (1 - fillRatio)
						local lastDepth = child:GetAttribute("CashCoinDepth")
						if type(lastDepth) ~= "number" or math.abs(depth - lastDepth) >= 0.025 or (not hasCash and lastDepth ~= depth) then
							local previous = coinTweens[child]
							if previous then previous:Cancel() end
							child:SetAttribute("CashCoinDepth", depth)
							local tween = TweenService:Create(child, TweenInfo.new(if hasCash then 0.24 else 0.19, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
								CFrame = anchor.CFrame * CFrame.new(0, depth, 0) * fullOffset,
							})
							coinTweens[child] = tween
							tween.Completed:Once(function()
								if coinTweens[child] == tween then coinTweens[child] = nil end
								tween:Destroy()
							end)
							tween:Play()
						end
						continue
					end
					local emptyY = tonumber(child:GetAttribute("EmptyY"))
					local fullY = tonumber(child:GetAttribute("FullY"))
					if emptyY ~= nil and fullY ~= nil then
						local relX = tonumber(child:GetAttribute("RelX")) or 0
						local relZ = tonumber(child:GetAttribute("RelZ")) or 0
						local rx = tonumber(child:GetAttribute("RotX")) or 0
						local ry = tonumber(child:GetAttribute("RotY")) or 0
						local rz = tonumber(child:GetAttribute("RotZ")) or 0
						local y = emptyY + (fullY - emptyY) * fillRatio
						child.CFrame = anchor.CFrame
							* CFrame.new(relX, y, relZ)
							* CFrame.Angles(math.rad(rx), math.rad(ry), math.rad(rz))
					end
				end
			end
		end

		local glowLight = anchor:FindFirstChild("ChestGlowLight")
		if glowLight and glowLight:IsA("PointLight") then
			local baseBright = if hasCash then (0.75 + 0.65 * fillRatio) else 0
			glowLight.Brightness = baseBright
			glowLight.Enabled = hasCash
			glowLight:SetAttribute("_ActiveEnabled", hasCash)
			glowLight:SetAttribute("_BaseBrightness", baseBright)
		end

		local sparkles = anchor:FindFirstChild("CoinSparkles")
		if sparkles and sparkles:IsA("ParticleEmitter") then
			sparkles.Rate = if hasCash then math.floor(3 + 4 * fillRatio) else 0
			sparkles.Enabled = hasCash
			sparkles:SetAttribute("_ActiveEnabled", hasCash)
		end
	end

	visual:SetAttribute("HasCash", hasCash)
	visual:SetAttribute("BundleCount", bundleCount)
	visual:SetAttribute("FillRatio", fillRatio)
	return bundleCount
end

function VoxelCashStorageBuilder.RebuildInPlot(plotModel: Model): Part?
	local base = plotModel:FindFirstChild("PlotBase") or plotModel.PrimaryPart
	if not base or not base:IsA("BasePart") then
		return nil
	end
	local plotCF = base.CFrame
	local pIdx = tonumber(plotModel:GetAttribute("PlotIndex")) or 0
	local pad = VoxelCashStorageBuilder.Build({
		groundedCF = plotCF * CFrame.new(-8, base.Size.Y * 0.5, -15.5),
		plotIndex = pIdx,
		parent = plotModel,
	})
	VoxelCashStorageBuilder.UpdateState(plotModel, 0, 0)
	return pad
end

return VoxelCashStorageBuilder
