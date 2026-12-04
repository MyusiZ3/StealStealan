--!strict
-- OwnerBalancePanel.client.luau (PROVISIONED SERVER-SIDE ONLY via ServerScriptService.Services.OwnerUI)
-- Server-cloned into PlayerGui exclusively for verified Rank >= 3 (Owner) players.
-- Standalone Speed & Biome Balance Tuner completely separate from AdminPanel.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local BiomeConfig = require(ReplicatedStorage.Config.BiomeConfig)
local GameConfig = require(ReplicatedStorage.Config.GameConfig)
local FormatUtil = require(ReplicatedStorage.Modules.FormatUtil)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local localPlayer = Players.LocalPlayer
local playerGui = localPlayer:WaitForChild("PlayerGui")

local C = {
	ModalBg = Color3.fromRGB(16, 18, 28),
	PanelBg = Color3.fromRGB(11, 13, 21),
	CardBg = Color3.fromRGB(24, 29, 44),
	CardStroke = Color3.fromRGB(64, 74, 102),
	InputBg = Color3.fromRGB(13, 16, 26),
	Gold = Color3.fromRGB(244, 190, 52),
	GoldDark = Color3.fromRGB(168, 114, 18),
	Green = Color3.fromRGB(24, 168, 78),
	Red = Color3.fromRGB(196, 46, 58),
	Cyan = Color3.fromRGB(56, 189, 248),
	TextMain = Color3.fromRGB(244, 247, 252),
	TextMuted = Color3.fromRGB(156, 168, 192),
}

local function addStroke(inst: Instance, thickness: number, color: Color3): UIStroke
	local s = Instance.new("UIStroke")
	s.Thickness = thickness
	s.Color = color
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = inst
	return s
end

local function addPad(inst: Instance, px: number, py: number?)
	local p = Instance.new("UIPadding")
	p.PaddingLeft = UDim.new(0, px)
	p.PaddingRight = UDim.new(0, px)
	if py and py > 0 then
		p.PaddingTop = UDim.new(0, py)
		p.PaddingBottom = UDim.new(0, py)
	end
	p.Parent = inst
end

local gui: ScreenGui
if script.Parent and script.Parent:IsA("ScreenGui") then
	gui = script.Parent
	gui.ScreenInsets = Enum.ScreenInsets.None
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 22
else
	gui = Instance.new("ScreenGui")
	gui.Name = "OwnerBalanceGui"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.ScreenInsets = Enum.ScreenInsets.None
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = 22
	gui.Parent = playerGui
end

-- Standalone Toggle Button positioned cleanly left of OWNER (F2) button
local toggleBtn = Instance.new("ImageButton")
toggleBtn.Name = "OwnerBalanceToggleBtn"
toggleBtn.AnchorPoint = Vector2.new(1, 0)
toggleBtn.Size = UDim2.fromOffset(146, 46)
toggleBtn.Position = UDim2.new(1, -166, 0, 8)
toggleBtn.BackgroundTransparency = 1
toggleBtn.Image = "rbxassetid://129141966442408"
toggleBtn.ScaleType = Enum.ScaleType.Fit
toggleBtn.AutoButtonColor = true
toggleBtn.Parent = gui
local toggleScale = Instance.new("UIScale")
toggleScale.Name = "ResponsiveScale"
toggleScale.Parent = toggleBtn

-- Main Modal Frame
local frame = Instance.new("Frame")
frame.Name = "OwnerBalanceModal"
frame.AnchorPoint = Vector2.new(0.5, 0.5)
frame.Size = UDim2.fromOffset(720, 540)
frame.Position = UDim2.fromScale(0.5, 0.5)
frame.BackgroundColor3 = C.ModalBg
frame.Visible = false
frame.Parent = gui
Instance.new("UICorner", frame).CornerRadius = UDim.new(0, 12)
addStroke(frame, 2.2, C.GoldDark)
local frameScale = Instance.new("UIScale")
frameScale.Name = "ResponsiveScale"
frameScale.Parent = frame

local frameDragged = false
local toggleBtnDragged = false
local suppressToggleClickUntil = 0

local function clampFrameToViewport()
	local vp = gui.AbsoluteSize
	if vp.X < 100 or vp.Y < 100 then return end
	local halfW = frame.AbsoluteSize.X * 0.5
	local halfH = frame.AbsoluteSize.Y * 0.5
	local curX = frame.Position.X.Scale * vp.X + frame.Position.X.Offset
	local curY = frame.Position.Y.Scale * vp.Y + frame.Position.Y.Offset
	local minX = math.min(halfW + 6, vp.X * 0.5)
	local maxX = math.max(vp.X - halfW - 6, vp.X * 0.5)
	local minY = halfH + 6
	local maxY = math.max(minY, vp.Y - 46 + halfH)
	frame.Position = UDim2.fromOffset(math.round(math.clamp(curX, minX, maxX)), math.round(math.clamp(curY, minY, maxY)))
end

local function clampToggleToViewport()
	local vp = gui.AbsoluteSize
	if vp.X < 100 or vp.Y < 100 then return end
	local w = math.max(32, toggleBtn.AbsoluteSize.X)
	local h = math.max(20, toggleBtn.AbsoluteSize.Y)
	local curX = toggleBtn.Position.X.Scale * vp.X + toggleBtn.Position.X.Offset
	local curY = toggleBtn.Position.Y.Scale * vp.Y + toggleBtn.Position.Y.Offset
	local nx = math.clamp(curX, w + 6, math.max(w + 6, vp.X - 6))
	local ny = math.clamp(curY, 6, math.max(6, vp.Y - h - 6))
	toggleBtn.Position = UDim2.fromOffset(math.round(nx), math.round(ny))
end

do
	local vpConn: RBXScriptConnection? = nil
	local function updateScale()
		local cam = Workspace.CurrentCamera
		local vp = gui.AbsoluteSize
		if vp.X < 100 or vp.Y < 100 then
			vp = if cam then cam.ViewportSize else Vector2.new(1280, 720)
		end
		if vp.X < 100 or vp.Y < 100 then
			vp = Vector2.new(1280, 720)
		end
		local tScale = math.clamp(math.min(vp.X / 1100, vp.Y / 560), 0.56, 1.05)
		toggleScale.Scale = tScale
		if not toggleBtnDragged then
			toggleBtn.Position = UDim2.new(1, -math.round(154 * tScale) - 12, 0, 8)
		else
			task.defer(clampToggleToViewport)
		end
		frameScale.Scale = math.clamp(math.min((vp.X - 24) / 740, (vp.Y - 24) / 560), 0.45, 1.12)
		if frameDragged then
			task.defer(clampFrameToViewport)
		end
	end
	local function bindCam()
		if vpConn then vpConn:Disconnect() vpConn = nil end
		local cam = Workspace.CurrentCamera
		if cam then
			vpConn = cam:GetPropertyChangedSignal("ViewportSize"):Connect(updateScale)
		end
		updateScale()
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(updateScale)
	Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(bindCam)
	bindCam()
	task.defer(updateScale)
end

-- Drag support for floating toggleBtn (drag > 6px moves button; tap <= 6px toggles modal)
do
	local dragging = false
	local dragInput: InputObject? = nil
	local dragStart = Vector2.zero
	local startX = 0
	local startY = 0
	local moved = false

	toggleBtn.InputBegan:Connect(function(input)
		if input.UserInputType ~= Enum.UserInputType.MouseButton1 and input.UserInputType ~= Enum.UserInputType.Touch then
			return
		end
		local vp = gui.AbsoluteSize
		dragging = true
		dragInput = input
		dragStart = Vector2.new(input.Position.X, input.Position.Y)
		startX = toggleBtn.Position.X.Scale * vp.X + toggleBtn.Position.X.Offset
		startY = toggleBtn.Position.Y.Scale * vp.Y + toggleBtn.Position.Y.Offset
		moved = false
	end)

	UserInputService.InputChanged:Connect(function(input)
		if not dragging then return end
		if input.UserInputType ~= Enum.UserInputType.MouseMovement and input ~= dragInput then return end
		local cur = Vector2.new(input.Position.X, input.Position.Y)
		local delta = cur - dragStart
		if not moved and delta.Magnitude > 6 then
			moved = true
			toggleBtnDragged = true
		end
		if moved then
			local vp = gui.AbsoluteSize
			local w = math.max(32, toggleBtn.AbsoluteSize.X)
			local h = math.max(20, toggleBtn.AbsoluteSize.Y)
			local nx = math.clamp(startX + delta.X, w + 6, math.max(w + 6, vp.X - 6))
			local ny = math.clamp(startY + delta.Y, 6, math.max(6, vp.Y - h - 6))
			toggleBtn.Position = UDim2.fromOffset(math.round(nx), math.round(ny))
		end
	end)

	UserInputService.InputEnded:Connect(function(input)
		if not dragging then return end
		if input == dragInput or input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			if moved then
				suppressToggleClickUntil = os.clock() + 0.18
			end
			dragging = false
			dragInput = nil
		end
	end)
end

-- Header + Drag Handle
local headerDragHandle = Instance.new("TextButton")
headerDragHandle.Name = "HeaderDragHandle"
headerDragHandle.Size = UDim2.new(1, -50, 0, 52)
headerDragHandle.Position = UDim2.fromOffset(0, 0)
headerDragHandle.BackgroundTransparency = 1
headerDragHandle.Text = ""
headerDragHandle.AutoButtonColor = false
headerDragHandle.ZIndex = 3
headerDragHandle.Parent = frame

do
	local dragging = false
	local dragInput: InputObject? = nil
	local dragStart = Vector2.zero
	local startX = 0
	local startY = 0

	headerDragHandle.InputBegan:Connect(function(input)
		if input.UserInputType ~= Enum.UserInputType.MouseButton1 and input.UserInputType ~= Enum.UserInputType.Touch then
			return
		end
		local vp = gui.AbsoluteSize
		dragging = true
		dragInput = input
		dragStart = Vector2.new(input.Position.X, input.Position.Y)
		startX = frame.Position.X.Scale * vp.X + frame.Position.X.Offset
		startY = frame.Position.Y.Scale * vp.Y + frame.Position.Y.Offset
		frameDragged = true
	end)

	UserInputService.InputChanged:Connect(function(input)
		if not dragging then return end
		if input.UserInputType ~= Enum.UserInputType.MouseMovement and input ~= dragInput then return end
		local cur = Vector2.new(input.Position.X, input.Position.Y)
		local delta = cur - dragStart
		frame.Position = UDim2.fromOffset(math.round(startX + delta.X), math.round(startY + delta.Y))
		clampFrameToViewport()
	end)

	UserInputService.InputEnded:Connect(function(input)
		if not dragging then return end
		if input == dragInput or input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = false
			dragInput = nil
		end
	end)
end

local titleLbl = Instance.new("TextLabel")
titleLbl.Size = UDim2.new(1, -60, 0, 28)
titleLbl.Position = UDim2.fromOffset(14, 8)
titleLbl.BackgroundTransparency = 1
titleLbl.TextXAlignment = Enum.TextXAlignment.Left
titleLbl.Text = "⚖️ OWNER BALANCE TUNER"
titleLbl.TextColor3 = C.Gold
titleLbl.Font = Enum.Font.FredokaOne
titleLbl.TextSize = 18
titleLbl.ZIndex = 2
titleLbl.Parent = frame

local subLbl = Instance.new("TextLabel")
subLbl.Size = UDim2.new(1, -60, 0, 16)
subLbl.Position = UDim2.fromOffset(14, 34)
subLbl.BackgroundTransparency = 1
subLbl.TextXAlignment = Enum.TextXAlignment.Left
subLbl.Text = "Server-Verified Owner Only • Perubahan langsung berlaku live & tersimpan ke semua server"
subLbl.TextColor3 = C.TextMuted
subLbl.Font = Enum.Font.Gotham
subLbl.TextSize = 11
subLbl.ZIndex = 2
subLbl.Parent = frame

local closeBtn = Instance.new("TextButton")
closeBtn.Size = UDim2.fromOffset(28, 28)
closeBtn.Position = UDim2.new(1, -40, 0, 10)
closeBtn.BackgroundColor3 = C.Red
closeBtn.Text = "X"
closeBtn.TextColor3 = Color3.new(1, 1, 1)
closeBtn.Font = Enum.Font.FredokaOne
closeBtn.TextSize = 15
closeBtn.ZIndex = 5
closeBtn.Parent = frame
Instance.new("UICorner", closeBtn).CornerRadius = UDim.new(0, 7)
closeBtn.MouseButton1Click:Connect(function()
	frame.Visible = false
end)

-- Tab Bar
local tabBar = Instance.new("Frame")
tabBar.Size = UDim2.new(1, -28, 0, 30)
tabBar.Position = UDim2.fromOffset(14, 56)
tabBar.BackgroundTransparency = 1
tabBar.Parent = frame

local tabLayout = Instance.new("UIListLayout")
tabLayout.FillDirection = Enum.FillDirection.Horizontal
tabLayout.Padding = UDim.new(0, 6)
tabLayout.SortOrder = Enum.SortOrder.LayoutOrder
tabLayout.Parent = tabBar

-- Scrollable Body
local body = Instance.new("ScrollingFrame")
body.Size = UDim2.new(1, -28, 1, -144)
body.Position = UDim2.fromOffset(14, 92)
body.BackgroundColor3 = C.PanelBg
body.BorderSizePixel = 0
body.ScrollBarThickness = 6
body.AutomaticCanvasSize = Enum.AutomaticSize.Y
body.CanvasSize = UDim2.fromScale(0, 0)
body.Parent = frame
Instance.new("UICorner", body).CornerRadius = UDim.new(0, 10)
addPad(body, 10, 10)

local bodyLayout = Instance.new("UIListLayout")
bodyLayout.Padding = UDim.new(0, 8)
bodyLayout.SortOrder = Enum.SortOrder.LayoutOrder
bodyLayout.Parent = body

local activeBalanceTab = "SpeedBiome"
local tabContainers: { [string]: Frame } = {}
local tabButtons: { [string]: { btn: TextButton, stroke: UIStroke } } = {}

local function makeTabContainer(tabId: string): Frame
	local cont = Instance.new("Frame")
	cont.Name = "Tab_" .. tabId
	cont.Size = UDim2.fromScale(1, 0)
	cont.AutomaticSize = Enum.AutomaticSize.Y
	cont.BackgroundTransparency = 1
	cont.Visible = (tabId == activeBalanceTab)
	cont.Parent = body
	local lay = Instance.new("UIListLayout")
	lay.Padding = UDim.new(0, 8)
	lay.SortOrder = Enum.SortOrder.LayoutOrder
	lay.Parent = cont
	tabContainers[tabId] = cont
	return cont
end

local function selectBalanceTab(tabId: string)
	activeBalanceTab = tabId
	for id, cont in pairs(tabContainers) do
		cont.Visible = (id == tabId)
	end
	for id, refs in pairs(tabButtons) do
		local sel = (id == tabId)
		refs.btn.BackgroundColor3 = if sel then C.GoldDark else C.CardBg
		refs.btn.TextColor3 = if sel then Color3.new(1, 1, 1) else C.TextMuted
		refs.stroke.Color = if sel then C.Gold else C.CardStroke
	end
	body.CanvasPosition = Vector2.zero
end

local TAB_DEFS = {
	{ id = "SpeedBiome", label = "⚡ Speed & Biome" },
	{ id = "Economy", label = "💰 Economy & Rebirth" },
	{ id = "Hatch", label = "🥚 Hatch Cage" },
}
for i, def in ipairs(TAB_DEFS) do
	makeTabContainer(def.id)
	local btn = Instance.new("TextButton")
	btn.LayoutOrder = i
	btn.Size = UDim2.new(1 / #TAB_DEFS, -4, 1, 0)
	btn.BackgroundColor3 = if def.id == activeBalanceTab then C.GoldDark else C.CardBg
	btn.Text = def.label
	btn.TextColor3 = if def.id == activeBalanceTab then Color3.new(1, 1, 1) else C.TextMuted
	btn.Font = Enum.Font.FredokaOne
	btn.TextSize = 13
	btn.Parent = tabBar
	Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 7)
	local st = addStroke(btn, 1.3, if def.id == activeBalanceTab then C.Gold else C.CardStroke)
	tabButtons[def.id] = { btn = btn, stroke = st }
	btn.MouseButton1Click:Connect(function()
		selectBalanceTab(def.id)
	end)
end

local speedBiomeTab = tabContainers.SpeedBiome
local economyTab = tabContainers.Economy
local hatchTab = tabContainers.Hatch

-- Footer Action Bar
local footer = Instance.new("Frame")
footer.Size = UDim2.new(1, -28, 0, 38)
footer.Position = UDim2.new(0, 14, 1, -46)
footer.BackgroundTransparency = 1
footer.Parent = frame

local saveBtn = Instance.new("TextButton")
saveBtn.Size = UDim2.new(0.62, -6, 1, 0)
saveBtn.Position = UDim2.fromOffset(0, 0)
saveBtn.BackgroundColor3 = C.Green
saveBtn.Text = "💾 Save & Apply Live (All Servers)"
saveBtn.TextColor3 = Color3.new(1, 1, 1)
saveBtn.Font = Enum.Font.FredokaOne
saveBtn.TextSize = 15
saveBtn.Parent = footer
Instance.new("UICorner", saveBtn).CornerRadius = UDim.new(0, 8)
addStroke(saveBtn, 1.4, Color3.fromRGB(10, 14, 20))

local resetBtn = Instance.new("TextButton")
resetBtn.Size = UDim2.new(0.38, 0, 1, 0)
resetBtn.Position = UDim2.fromScale(0.62, 0)
resetBtn.BackgroundColor3 = C.Red
resetBtn.Text = "↺ Reset Default"
resetBtn.TextColor3 = Color3.new(1, 1, 1)
resetBtn.Font = Enum.Font.FredokaOne
resetBtn.TextSize = 14
resetBtn.Parent = footer
Instance.new("UICorner", resetBtn).CornerRadius = UDim.new(0, 8)
addStroke(resetBtn, 1.4, Color3.fromRGB(10, 14, 20))

-- Input State
type BiomeInputRefs = {
	recBox: TextBox,
	penBox: TextBox,
	guardBox: TextBox,
	bossBox: TextBox,
	patrolBox: TextBox,
	returnBox: TextBox,
	previewLbl: TextLabel,
}

local hatchBoxes: { [string]: TextBox } = {}
local lastHatchSeconds: { [string]: number } = {}
local globalBoxes: { [string]: TextBox } = {}
local ecoBoxes: { [string]: TextBox } = {}
local ecoPreviewLbl: TextLabel? = nil
local biomeBoxes: { [string]: BiomeInputRefs } = {}
local useChaseRatioCap = GameConfig.SPEED.USE_CHASE_RATIO_CAP == true
local capToggleBtn: TextButton? = nil

local function mkField(parent: Instance, labelText: string, defaultText: string, widthScale: number, isPureDots: boolean, onEdit: (() -> ())?): TextBox
	local wrap = Instance.new("Frame")
	wrap.Size = UDim2.new(widthScale, -4, 0, 44)
	wrap.BackgroundTransparency = 1
	wrap.Parent = parent

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.new(1, 0, 0, 16)
	lbl.BackgroundTransparency = 1
	lbl.Text = labelText
	lbl.TextColor3 = C.TextMuted
	lbl.Font = Enum.Font.GothamBold
	lbl.TextSize = 10
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	lbl.TextTruncate = Enum.TextTruncate.AtEnd
	lbl.Parent = wrap

	local tb = Instance.new("TextBox")
	tb.Size = UDim2.new(1, 0, 0, 26)
	tb.Position = UDim2.fromOffset(0, 18)
	tb.BackgroundColor3 = C.InputBg
	tb.Text = defaultText
	tb.ClearTextOnFocus = false
	tb.TextColor3 = C.TextMain
	tb.Font = Enum.Font.GothamBold
	tb.TextSize = 12
	tb.Parent = wrap
	Instance.new("UICorner", tb).CornerRadius = UDim.new(0, 6)
	addStroke(tb, 1.1, C.CardStroke)

	local formatting = false
	tb:GetPropertyChangedSignal("Text"):Connect(function()
		if formatting then return end
		formatting = true
		if isPureDots then
			local fmt = FormatUtil.WithThousandDots(tb.Text)
			if tb.Text ~= fmt then
				tb.Text = fmt
				if tb:IsFocused() then
					tb.CursorPosition = #fmt + 1
				end
			end
		end
		formatting = false
		if onEdit then onEdit() end
	end)
	return tb
end

local function parseDecimal(raw: string, fallback: number): number
	local cleaned = string.gsub(raw, ",", ".")
	local n = tonumber(cleaned)
	if not n or n ~= n or n == math.huge or n == -math.huge then
		return fallback
	end
	return n
end

local function refreshCapToggleVisual()
	if capToggleBtn then
		capToggleBtn.BackgroundColor3 = if useChaseRatioCap then C.GoldDark else Color3.fromRGB(36, 44, 68)
		capToggleBtn.Text = if useChaseRatioCap then "🔒 Auto-Cap Chase by %Rec: ON" else "⚡ Direct Chase Speed: ON (No Cap)"
	end
	if globalBoxes.guardChasePct then
		globalBoxes.guardChasePct.TextTransparency = if useChaseRatioCap then 0 else 0.5
	end
	if globalBoxes.bossChasePct then
		globalBoxes.bossChasePct.TextTransparency = if useChaseRatioCap then 0 else 0.5
	end
end

local function computeLivePreview()
	local baseW = math.clamp(parseDecimal(globalBoxes.baseWalkSpeed.Text, GameConfig.SPEED.BASE_WALK_SPEED), 10, 60)
	local logSc = math.clamp(parseDecimal(globalBoxes.logScale.Text, GameConfig.SPEED.STAT_TO_WALKSPEED_LOG_SCALE), 2, 25)
	local maxW = math.clamp(parseDecimal(globalBoxes.maxWalkSpeed.Text, GameConfig.SPEED.MAX_EFFECTIVE_WALKSPEED), 60, 450)
	local gRatio = math.clamp(parseDecimal(globalBoxes.guardChasePct.Text, 72) / 100, 0.25, 1.50)
	local bRatio = math.clamp(parseDecimal(globalBoxes.bossChasePct.Text, 80) / 100, 0.25, 1.60)

	local function calcWalk(statVal: number, penFrac: number): number
		local sb = if statVal > 0 then math.log10(1 + statVal) * logSc else 0
		return math.clamp((baseW + sb) * (1 - penFrac), 6, maxW)
	end

	if ecoPreviewLbl and ecoBoxes.petIncomeMult then
		local petMult = math.clamp(parseDecimal(ecoBoxes.petIncomeMult.Text, 1), 0.0001, 1000)
		local treadMult = math.clamp(parseDecimal(ecoBoxes.treadmillCostMult.Text, 1), 0.01, 1e15)
		local penMult = math.clamp(parseDecimal(ecoBoxes.penCostMult.Text, 1), 0.01, 1e15)
		local rebBase = math.clamp(parseDecimal(ecoBoxes.rebirthBaseCoins.Text, GameConfig.ECONOMY.REBIRTH_BASE_COINS), 100, 1e27)
		local rebGrowth = math.clamp(parseDecimal(ecoBoxes.rebirthGrowth.Text, GameConfig.ECONOMY.REBIRTH_GROWTH), 1.2, 100)
		local lv12Base = GameConfig.TREADMILL.LEVEL_COSTS[GameConfig.TREADMILL.MAX_LEVEL] or 5e25
		local pen20Base = GameConfig.PEN.CAPACITY_COSTS[#GameConfig.PEN.CAPACITY_COSTS] or 1e26
		ecoPreviewLbl.Text = string.format(
			"Sim → Pet $/s: %.2fx | Tread Lv.12: $%s | Pen Cap 20: $%s | Reb 1: $%s | Reb 3: $%s",
			petMult,
			FormatUtil.Number(math.round(lv12Base * treadMult)),
			FormatUtil.Number(math.round(pen20Base * penMult)),
			FormatUtil.Number(math.round(rebBase)),
			FormatUtil.Number(math.round(rebBase * math.pow(rebGrowth, 2)))
		)
	end

	for _, b in ipairs(BiomeConfig) do
		local refs = biomeBoxes[b.id]
		if refs then
			local rec = math.max(1, FormatUtil.ParsePureInteger(refs.recBox.Text) or b.recommendedSpeed)
			local penFrac = math.clamp(parseDecimal(refs.penBox.Text, b.speedPenalty * 100) / 100, 0, 0.75)
			local gRaw = math.clamp(parseDecimal(refs.guardBox.Text, b.poacherSpeed), 6, 350)
			local bRaw = math.clamp(parseDecimal(refs.bossBox.Text, b.bossSpeed), 6, 380)
			local pSpd = math.clamp(parseDecimal(refs.patrolBox.Text, tonumber(b.patrolSpeed) or math.floor(b.poacherSpeed * 0.65 + 0.5)), 4, 250)
			local rSpd = math.clamp(parseDecimal(refs.returnBox.Text, tonumber(b.returnSpeed) or math.floor(b.bossSpeed * 1.55 + 0.5)), 8, 450)

			local wRec = calcWalk(rec, penFrac)
			local gChase = if useChaseRatioCap then math.min(gRaw, wRec * gRatio) else gRaw
			local bChase = if useChaseRatioCap then math.min(bRaw, wRec * bRatio) else bRaw
			local warnTag = if gChase >= wRec then " ⚠️ Guard ≥ Player!" elseif bChase >= wRec then " ⚠️ Boss ≥ Player!" else ""
			refs.previewLbl.TextColor3 = if gChase >= wRec
				then Color3.fromRGB(255, 108, 108)
				elseif bChase >= wRec then Color3.fromRGB(255, 206, 72)
				else Color3.fromRGB(132, 244, 164)
			refs.previewLbl.Text = string.format(
				"Sim → Player @Rec (%s): %.1f | Guard Chase: %.1f | Boss Chase: %.1f | Patrol: %.0f | Base: %.0f%s",
				FormatUtil.Number(rec),
				wRec,
				gChase,
				bChase,
				pSpd,
				rSpd,
				warnTag
			)
		end
	end
end

-- Build Section 1: Global Speed Curve
do
	local sec = Instance.new("TextLabel")
	sec.LayoutOrder = 1
	sec.Size = UDim2.new(1, 0, 0, 20)
	sec.BackgroundTransparency = 1
	sec.Text = "GLOBAL PLAYER SPEED CURVE & ENEMY CHASE MODE"
	sec.TextColor3 = C.Gold
	sec.Font = Enum.Font.GothamBlack
	sec.TextSize = 11
	sec.TextXAlignment = Enum.TextXAlignment.Left
	sec.Parent = speedBiomeTab

	local card = Instance.new("Frame")
	card.LayoutOrder = 2
	card.Size = UDim2.new(1, 0, 0, 164)
	card.BackgroundColor3 = C.CardBg
	card.Parent = speedBiomeTab
	Instance.new("UICorner", card).CornerRadius = UDim.new(0, 9)
	addStroke(card, 1.2, C.CardStroke)
	addPad(card, 8, 8)

	local row1 = Instance.new("Frame")
	row1.Size = UDim2.new(1, 0, 0, 44)
	row1.BackgroundTransparency = 1
	row1.Parent = card
	local rl1 = Instance.new("UIListLayout")
	rl1.FillDirection = Enum.FillDirection.Horizontal
	rl1.Padding = UDim.new(0, 6)
	rl1.Parent = row1

	globalBoxes.baseWalkSpeed = mkField(row1, "Base Walk (10-60)", tostring(GameConfig.SPEED.BASE_WALK_SPEED), 0.333, false, computeLivePreview)
	globalBoxes.logScale = mkField(row1, "Log10 Scale (2-25)", tostring(GameConfig.SPEED.STAT_TO_WALKSPEED_LOG_SCALE), 0.333, false, computeLivePreview)
	globalBoxes.maxWalkSpeed = mkField(row1, "Master Cap (60-450)", tostring(GameConfig.SPEED.MAX_EFFECTIVE_WALKSPEED), 0.333, false, computeLivePreview)

	local row2 = Instance.new("Frame")
	row2.Size = UDim2.new(1, 0, 0, 46)
	row2.Position = UDim2.fromOffset(0, 50)
	row2.BackgroundTransparency = 1
	row2.Parent = card
	local rl2 = Instance.new("UIListLayout")
	rl2.FillDirection = Enum.FillDirection.Horizontal
	rl2.Padding = UDim.new(0, 6)
	rl2.VerticalAlignment = Enum.VerticalAlignment.Bottom
	rl2.Parent = row2

	local toggleWrap = Instance.new("Frame")
	toggleWrap.Size = UDim2.new(0.52, -4, 0, 44)
	toggleWrap.BackgroundTransparency = 1
	toggleWrap.Parent = row2
	local tLbl = Instance.new("TextLabel")
	tLbl.Size = UDim2.new(1, 0, 0, 16)
	tLbl.BackgroundTransparency = 1
	tLbl.Text = "Mode Kecepatan Ngejar Enemy"
	tLbl.TextColor3 = C.TextMuted
	tLbl.Font = Enum.Font.GothamBold
	tLbl.TextSize = 10
	tLbl.TextXAlignment = Enum.TextXAlignment.Left
	tLbl.Parent = toggleWrap
	local tBtn = Instance.new("TextButton")
	tBtn.Size = UDim2.new(1, 0, 0, 26)
	tBtn.Position = UDim2.fromOffset(0, 18)
	tBtn.TextColor3 = Color3.new(1, 1, 1)
	tBtn.Font = Enum.Font.GothamBold
	tBtn.TextSize = 11
	tBtn.Parent = toggleWrap
	Instance.new("UICorner", tBtn).CornerRadius = UDim.new(0, 6)
	addStroke(tBtn, 1.1, C.Gold)
	capToggleBtn = tBtn
	tBtn.MouseButton1Click:Connect(function()
		useChaseRatioCap = not useChaseRatioCap
		refreshCapToggleVisual()
		computeLivePreview()
	end)

	globalBoxes.guardChasePct = mkField(row2, "Cap Guard %Rec", tostring(math.floor(((tonumber(GameConfig.SPEED.GUARD_CHASE_RATIO) or 0.72) * 100) + 0.5)), 0.24, false, computeLivePreview)
	globalBoxes.bossChasePct = mkField(row2, "Cap Boss %Rec", tostring(math.floor(((tonumber(GameConfig.SPEED.BOSS_CHASE_RATIO) or 0.80) * 100) + 0.5)), 0.24, false, computeLivePreview)
	refreshCapToggleVisual()

	local row3 = Instance.new("Frame")
	row3.Size = UDim2.new(1, 0, 0, 44)
	row3.Position = UDim2.fromOffset(0, 102)
	row3.BackgroundTransparency = 1
	row3.Parent = card
	local rl3 = Instance.new("UIListLayout")
	rl3.FillDirection = Enum.FillDirection.Horizontal
	rl3.Padding = UDim.new(0, 6)
	rl3.Parent = row3

	globalBoxes.biomeDragStrength = mkField(row3, "Biome Drag (0.1-1.5)", tostring(GameConfig.SPEED.BIOME_DRAG_STRENGTH), 0.333, false, computeLivePreview)
	globalBoxes.biomeDragMinPct = mkField(row3, "Drag Floor % (10-80)", tostring(math.floor(((tonumber(GameConfig.SPEED.BIOME_DRAG_MIN_MULT) or 0.24) * 100) + 0.5)), 0.333, false, computeLivePreview)
	globalBoxes.maxTowWeightPct = mkField(row3, "Max Crate Slow % (15-80)", tostring(math.floor(((tonumber(GameConfig.SPEED.MAX_TOW_WEIGHT_PENALTY) or 0.62) * 100) + 0.5)), 0.333, false, computeLivePreview)
end

-- Build Section 2: Economy & Upgrade Balance
do
	local sec = Instance.new("TextLabel")
	sec.LayoutOrder = 1
	sec.Size = UDim2.new(1, 0, 0, 20)
	sec.BackgroundTransparency = 1
	sec.Text = "ECONOMY & UPGRADE BALANCE (ANTI-INSTANT-MAX TUNER)"
	sec.TextColor3 = C.Gold
	sec.Font = Enum.Font.GothamBlack
	sec.TextSize = 11
	sec.TextXAlignment = Enum.TextXAlignment.Left
	sec.Parent = economyTab

	local card = Instance.new("Frame")
	card.LayoutOrder = 2
	card.Size = UDim2.new(1, 0, 0, 128)
	card.BackgroundColor3 = C.CardBg
	card.Parent = economyTab
	Instance.new("UICorner", card).CornerRadius = UDim.new(0, 9)
	addStroke(card, 1.2, C.GoldDark)
	addPad(card, 8, 8)

	local row1 = Instance.new("Frame")
	row1.Size = UDim2.new(1, 0, 0, 44)
	row1.BackgroundTransparency = 1
	row1.Parent = card
	local rl1 = Instance.new("UIListLayout")
	rl1.FillDirection = Enum.FillDirection.Horizontal
	rl1.Padding = UDim.new(0, 6)
	rl1.Parent = row1

	ecoBoxes.petIncomeMult = mkField(row1, "Pet Income Mult (0.0001-1000)", tostring(GameConfig.ECONOMY_TUNING.PET_INCOME_MULT), 0.333, false, computeLivePreview)
	ecoBoxes.treadmillCostMult = mkField(row1, "Treadmill Cost Mult (0.01-1e15)", tostring(GameConfig.ECONOMY_TUNING.TREADMILL_COST_MULT), 0.333, false, computeLivePreview)
	ecoBoxes.penCostMult = mkField(row1, "Pen Slot Cost Mult (0.01-1e15)", tostring(GameConfig.ECONOMY_TUNING.PEN_COST_MULT), 0.333, false, computeLivePreview)

	local row2 = Instance.new("Frame")
	row2.Size = UDim2.new(1, 0, 0, 44)
	row2.Position = UDim2.fromOffset(0, 50)
	row2.BackgroundTransparency = 1
	row2.Parent = card
	local rl2 = Instance.new("UIListLayout")
	rl2.FillDirection = Enum.FillDirection.Horizontal
	rl2.Padding = UDim.new(0, 6)
	rl2.Parent = row2

	ecoBoxes.rebirthBaseCoins = mkField(row2, "Rebirth Base Cash", tostring(GameConfig.ECONOMY.REBIRTH_BASE_COINS), 0.25, false, computeLivePreview)
	ecoBoxes.rebirthGrowth = mkField(row2, "Reb Cash Growth", tostring(GameConfig.ECONOMY.REBIRTH_GROWTH), 0.25, false, computeLivePreview)
	ecoBoxes.rebirthBaseSpeed = mkField(row2, "Reb Base Speed", tostring(GameConfig.ECONOMY.REBIRTH_BASE_SPEED), 0.25, false, computeLivePreview)
	ecoBoxes.rebirthIncomeBonus = mkField(row2, "Reb +Inc/Reb", tostring(GameConfig.ECONOMY.REBIRTH_INCOME_BONUS), 0.25, false, computeLivePreview)

	local prevLbl = Instance.new("TextLabel")
	prevLbl.Size = UDim2.new(1, 0, 0, 16)
	prevLbl.Position = UDim2.fromOffset(0, 98)
	prevLbl.BackgroundTransparency = 1
	prevLbl.Text = ""
	prevLbl.TextColor3 = Color3.fromRGB(132, 244, 164)
	prevLbl.Font = Enum.Font.GothamBold
	prevLbl.TextSize = 11
	prevLbl.TextXAlignment = Enum.TextXAlignment.Left
	prevLbl.TextTruncate = Enum.TextTruncate.AtEnd
	prevLbl.Parent = card
	ecoPreviewLbl = prevLbl
end

-- Build Section 3: Per-Biome Cards
do
	local sec = Instance.new("TextLabel")
	sec.LayoutOrder = 3
	sec.Size = UDim2.new(1, 0, 0, 20)
	sec.BackgroundTransparency = 1
	sec.Text = "PER-BIOME: CHASE (NGEJAR CRATE), PATROL (JALAN), & BACK TO BASE (STUD/S)"
	sec.TextColor3 = C.Cyan
	sec.Font = Enum.Font.GothamBlack
	sec.TextSize = 11
	sec.TextXAlignment = Enum.TextXAlignment.Left
	sec.Parent = speedBiomeTab

	for idx, b in ipairs(BiomeConfig) do
		local card = Instance.new("Frame")
		card.LayoutOrder = 3 + idx
		card.Size = UDim2.new(1, 0, 0, 140)
		card.BackgroundColor3 = C.CardBg
		card.Parent = speedBiomeTab
		Instance.new("UICorner", card).CornerRadius = UDim.new(0, 9)
		addStroke(card, 1.3, b.accentColor)
		addPad(card, 10, 6)

		local header = Instance.new("TextLabel")
		header.Size = UDim2.new(1, 0, 0, 18)
		header.BackgroundTransparency = 1
		header.Text = string.format("%d. %s (%s)", idx, b.name, b.id)
		header.TextColor3 = b.accentColor:Lerp(Color3.new(1, 1, 1), 0.45)
		header.Font = Enum.Font.FredokaOne
		header.TextSize = 14
		header.TextXAlignment = Enum.TextXAlignment.Left
		header.Parent = card

		local rowA = Instance.new("Frame")
		rowA.Size = UDim2.new(1, 0, 0, 44)
		rowA.Position = UDim2.fromOffset(0, 20)
		rowA.BackgroundTransparency = 1
		rowA.Parent = card
		local rlA = Instance.new("UIListLayout")
		rlA.FillDirection = Enum.FillDirection.Horizontal
		rlA.Padding = UDim.new(0, 6)
		rlA.Parent = rowA

		local recBox = mkField(rowA, "Recommended Speed (Angka Murni)", FormatUtil.WithThousandDots(b.recommendedSpeed), 0.68, true, computeLivePreview)
		local penBox = mkField(rowA, "Terrain Slow % (0-75)", tostring(math.floor(b.speedPenalty * 100 + 0.5)), 0.32, false, computeLivePreview)

		local rowB = Instance.new("Frame")
		rowB.Size = UDim2.new(1, 0, 0, 44)
		rowB.Position = UDim2.fromOffset(0, 68)
		rowB.BackgroundTransparency = 1
		rowB.Parent = card
		local rlB = Instance.new("UIListLayout")
		rlB.FillDirection = Enum.FillDirection.Horizontal
		rlB.Padding = UDim.new(0, 5)
		rlB.Parent = rowB

		local defPatrol = tonumber(b.patrolSpeed) or math.max(6, math.floor(b.poacherSpeed * 0.65 + 0.5))
		local defReturn = tonumber(b.returnSpeed) or math.max(10, math.floor(b.bossSpeed * 1.55 + 0.5))
		local guardBox = mkField(rowB, "🏃 Guard Chase (Crate)", tostring(b.poacherSpeed), 0.25, false, computeLivePreview)
		local bossBox = mkField(rowB, "👹 Boss Chase (Crate)", tostring(b.bossSpeed), 0.25, false, computeLivePreview)
		local patrolBox = mkField(rowB, "🚶 Patrol (Jalan)", tostring(defPatrol), 0.25, false, computeLivePreview)
		local returnBox = mkField(rowB, "🏠 Back to Base", tostring(defReturn), 0.25, false, computeLivePreview)

		local prevLbl = Instance.new("TextLabel")
		prevLbl.Size = UDim2.new(1, 0, 0, 16)
		prevLbl.Position = UDim2.fromOffset(0, 114)
		prevLbl.BackgroundTransparency = 1
		prevLbl.Text = ""
		prevLbl.TextColor3 = Color3.fromRGB(132, 244, 164)
		prevLbl.Font = Enum.Font.GothamBold
		prevLbl.TextSize = 11
		prevLbl.TextXAlignment = Enum.TextXAlignment.Left
		prevLbl.TextTruncate = Enum.TextTruncate.AtEnd
		prevLbl.Parent = card

		biomeBoxes[b.id] = {
			recBox = recBox,
			penBox = penBox,
			guardBox = guardBox,
			bossBox = bossBox,
			patrolBox = patrolBox,
			returnBox = returnBox,
			previewLbl = prevLbl,
		}
	end
end

do
	local header = Instance.new("TextLabel")
	header.LayoutOrder = 1
	header.Size = UDim2.new(1, 0, 0, 34)
	header.BackgroundTransparency = 1
	header.Text = "DURASI HATCH CAGE PER RARITY\nDetik dasar (2–604.800), sebelum pengali biome."
	header.TextColor3 = C.Cyan
	header.Font = Enum.Font.GothamBold
	header.TextSize = 12
	header.TextXAlignment = Enum.TextXAlignment.Left
	header.Parent = hatchTab

	local row: Frame
	local defaults = GameConfig.UNBOX_SECONDS :: { [string]: number }
	for index, rarity in ipairs(GameConfig.RARITY_ORDER) do
		if (index - 1) % 3 == 0 then
			row = Instance.new("Frame")
			row.LayoutOrder = header.LayoutOrder + index
			row.Size = UDim2.new(1, 0, 0, 44)
			row.BackgroundTransparency = 1
			row.Parent = hatchTab
			local layout = Instance.new("UIListLayout")
			layout.FillDirection = Enum.FillDirection.Horizontal
			layout.Parent = row
		end
		lastHatchSeconds[rarity] = defaults[rarity]
		hatchBoxes[rarity] = mkField(row, rarity, tostring(defaults[rarity]), 1 / 3, true)
	end
end

local function loadSnapshotIntoInputs(snap: any)
	if type(snap) ~= "table" then return end
	if type(snap.baseWalkSpeed) == "number" then globalBoxes.baseWalkSpeed.Text = tostring(snap.baseWalkSpeed) end
	if type(snap.logScale) == "number" then globalBoxes.logScale.Text = tostring(snap.logScale) end
	if type(snap.maxWalkSpeed) == "number" then globalBoxes.maxWalkSpeed.Text = tostring(snap.maxWalkSpeed) end
	if type(snap.biomeDragStrength) == "number" then globalBoxes.biomeDragStrength.Text = tostring(snap.biomeDragStrength) end
	if type(snap.biomeDragMinMult) == "number" then globalBoxes.biomeDragMinPct.Text = tostring(math.floor(snap.biomeDragMinMult * 100 + 0.5)) end
	if type(snap.maxTowWeightPenalty) == "number" then globalBoxes.maxTowWeightPct.Text = tostring(math.floor(snap.maxTowWeightPenalty * 100 + 0.5)) end
	if type(snap.useChaseRatioCap) == "boolean" then useChaseRatioCap = snap.useChaseRatioCap end
	refreshCapToggleVisual()
	if type(snap.guardChaseRatio) == "number" then globalBoxes.guardChasePct.Text = tostring(math.floor(snap.guardChaseRatio * 100 + 0.5)) end
	if type(snap.bossChaseRatio) == "number" then globalBoxes.bossChasePct.Text = tostring(math.floor(snap.bossChaseRatio * 100 + 0.5)) end
	if type(snap.petIncomeMult) == "number" then ecoBoxes.petIncomeMult.Text = tostring(snap.petIncomeMult) end
	if type(snap.treadmillCostMult) == "number" then ecoBoxes.treadmillCostMult.Text = tostring(snap.treadmillCostMult) end
	if type(snap.penCostMult) == "number" then ecoBoxes.penCostMult.Text = tostring(snap.penCostMult) end
	if type(snap.rebirthBaseCoins) == "number" then ecoBoxes.rebirthBaseCoins.Text = tostring(snap.rebirthBaseCoins) end
	if type(snap.rebirthGrowth) == "number" then ecoBoxes.rebirthGrowth.Text = tostring(snap.rebirthGrowth) end
	if type(snap.rebirthBaseSpeed) == "number" then ecoBoxes.rebirthBaseSpeed.Text = tostring(snap.rebirthBaseSpeed) end
	if type(snap.rebirthIncomeBonus) == "number" then ecoBoxes.rebirthIncomeBonus.Text = tostring(snap.rebirthIncomeBonus) end
	if type(snap.hatchSeconds) == "table" then
		for rarity, box in pairs(hatchBoxes) do
			local seconds = snap.hatchSeconds[rarity]
			if type(seconds) == "number" then
				lastHatchSeconds[rarity] = seconds
				box.Text = tostring(seconds)
			end
		end
	end
	if type(snap.biomes) == "table" then
		for _, b in ipairs(BiomeConfig) do
			local entry = snap.biomes[b.id]
			local refs = biomeBoxes[b.id]
			if type(entry) == "table" and refs then
				if type(entry.recommendedSpeed) == "number" then
					refs.recBox.Text = FormatUtil.WithThousandDots(entry.recommendedSpeed)
				end
				if type(entry.speedPenalty) == "number" then
					refs.penBox.Text = tostring(math.floor(entry.speedPenalty * 100 + 0.5))
				end
				if type(entry.poacherSpeed) == "number" then
					refs.guardBox.Text = tostring(entry.poacherSpeed)
				end
				if type(entry.bossSpeed) == "number" then
					refs.bossBox.Text = tostring(entry.bossSpeed)
				end
				if type(entry.patrolSpeed) == "number" then
					refs.patrolBox.Text = tostring(entry.patrolSpeed)
				end
				if type(entry.returnSpeed) == "number" then
					refs.returnBox.Text = tostring(entry.returnSpeed)
				end
			end
		end
	end
	if type(snap.updatedBy) == "string" and snap.updatedBy ~= "" then
		subLbl.Text = string.format("Server-Verified Owner Only • Terakhir diubah oleh: %s", snap.updatedBy)
	end
	computeLivePreview()
end

saveBtn.MouseButton1Click:Connect(function()
	local biomesPayload: { [string]: any } = {}
	if ecoPreviewLbl and ecoBoxes.petIncomeMult then
		local petMult = math.clamp(parseDecimal(ecoBoxes.petIncomeMult.Text, 1), 0.0001, 1000)
		local treadMult = math.clamp(parseDecimal(ecoBoxes.treadmillCostMult.Text, 1), 0.01, 1e15)
		local penMult = math.clamp(parseDecimal(ecoBoxes.penCostMult.Text, 1), 0.01, 1e15)
		local rebBase = math.clamp(parseDecimal(ecoBoxes.rebirthBaseCoins.Text, GameConfig.ECONOMY.REBIRTH_BASE_COINS), 100, 1e27)
		local rebGrowth = math.clamp(parseDecimal(ecoBoxes.rebirthGrowth.Text, GameConfig.ECONOMY.REBIRTH_GROWTH), 1.2, 100)
		local lv12Base = GameConfig.TREADMILL.LEVEL_COSTS[GameConfig.TREADMILL.MAX_LEVEL] or 5e25
		local pen20Base = GameConfig.PEN.CAPACITY_COSTS[#GameConfig.PEN.CAPACITY_COSTS] or 1e26
		ecoPreviewLbl.Text = string.format(
			"Sim → Pet $/s: %.2fx | Tread Lv.12: $%s | Pen Cap 20: $%s | Reb 1: $%s | Reb 3: $%s",
			petMult,
			FormatUtil.Number(math.round(lv12Base * treadMult)),
			FormatUtil.Number(math.round(pen20Base * penMult)),
			FormatUtil.Number(math.round(rebBase)),
			FormatUtil.Number(math.round(rebBase * math.pow(rebGrowth, 2)))
		)
	end

	for _, b in ipairs(BiomeConfig) do
		local refs = biomeBoxes[b.id]
		if refs then
			biomesPayload[b.id] = {
				recommendedSpeed = FormatUtil.ParsePureInteger(refs.recBox.Text) or b.recommendedSpeed,
				speedPenalty = math.clamp(parseDecimal(refs.penBox.Text, b.speedPenalty * 100) / 100, 0, 0.75),
				poacherSpeed = parseDecimal(refs.guardBox.Text, b.poacherSpeed),
				bossSpeed = parseDecimal(refs.bossBox.Text, b.bossSpeed),
				patrolSpeed = parseDecimal(refs.patrolBox.Text, tonumber(b.patrolSpeed) or 16),
				returnSpeed = parseDecimal(refs.returnBox.Text, tonumber(b.returnSpeed) or 42),
			}
		end
	end
	local hatchSeconds: { [string]: number } = {}
	for rarity, box in pairs(hatchBoxes) do
		local seconds = FormatUtil.ParsePureInteger(box.Text)
		if seconds and seconds ~= lastHatchSeconds[rarity] then
			hatchSeconds[rarity] = seconds
		end
	end
	Remotes.Get("OwnerBalanceCommand"):FireServer("SaveConfig", {
		hatchSeconds = hatchSeconds,
		baseWalkSpeed = parseDecimal(globalBoxes.baseWalkSpeed.Text, GameConfig.SPEED.BASE_WALK_SPEED),
		logScale = parseDecimal(globalBoxes.logScale.Text, GameConfig.SPEED.STAT_TO_WALKSPEED_LOG_SCALE),
		maxWalkSpeed = parseDecimal(globalBoxes.maxWalkSpeed.Text, GameConfig.SPEED.MAX_EFFECTIVE_WALKSPEED),
		biomeDragStrength = math.clamp(parseDecimal(globalBoxes.biomeDragStrength.Text, GameConfig.SPEED.BIOME_DRAG_STRENGTH), 0.1, 1.5),
		biomeDragMinMult = math.clamp(parseDecimal(globalBoxes.biomeDragMinPct.Text, 24) / 100, 0.10, 0.80),
		maxTowWeightPenalty = math.clamp(parseDecimal(globalBoxes.maxTowWeightPct.Text, 62) / 100, 0.15, 0.80),
		useChaseRatioCap = useChaseRatioCap,
		guardChaseRatio = math.clamp(parseDecimal(globalBoxes.guardChasePct.Text, 72) / 100, 0.25, 1.50),
		bossChaseRatio = math.clamp(parseDecimal(globalBoxes.bossChasePct.Text, 80) / 100, 0.25, 1.60),
		petIncomeMult = math.clamp(parseDecimal(ecoBoxes.petIncomeMult.Text, 1), 0.0001, 1000),
		treadmillCostMult = math.clamp(parseDecimal(ecoBoxes.treadmillCostMult.Text, 1), 0.01, 1e15),
		penCostMult = math.clamp(parseDecimal(ecoBoxes.penCostMult.Text, 1), 0.01, 1e15),
		rebirthBaseCoins = math.clamp(parseDecimal(ecoBoxes.rebirthBaseCoins.Text, GameConfig.ECONOMY.REBIRTH_BASE_COINS), 100, 1e27),
		rebirthGrowth = math.clamp(parseDecimal(ecoBoxes.rebirthGrowth.Text, GameConfig.ECONOMY.REBIRTH_GROWTH), 1.2, 100),
		rebirthBaseSpeed = math.clamp(parseDecimal(ecoBoxes.rebirthBaseSpeed.Text, GameConfig.ECONOMY.REBIRTH_BASE_SPEED), 50, 1e12),
		rebirthIncomeBonus = math.clamp(parseDecimal(ecoBoxes.rebirthIncomeBonus.Text, GameConfig.ECONOMY.REBIRTH_INCOME_BONUS), 0.05, 20),
		biomes = biomesPayload,
	})
end)

resetBtn.MouseButton1Click:Connect(function()
	Remotes.Get("OwnerBalanceCommand"):FireServer("ResetDefaults", {})
end)

toggleBtn.MouseButton1Click:Connect(function()
	if os.clock() < suppressToggleClickUntil then return end
	frame.Visible = not frame.Visible
	if frame.Visible then
		Remotes.Get("OwnerBalanceCommand"):FireServer("RequestSync", {})
	end
end)

UserInputService.InputBegan:Connect(function(input, gp)
	if gp then return end
	if input.KeyCode == Enum.KeyCode.F1 or input.KeyCode == Enum.KeyCode.F4 then
		frame.Visible = not frame.Visible
		if frame.Visible then
			Remotes.Get("OwnerBalanceCommand"):FireServer("RequestSync", {})
		end
	end
end)

Remotes.Get("OwnerBalanceSync").OnClientEvent:Connect(function(snap)
	local focused = UserInputService:GetFocusedTextBox()
	if focused and focused:IsDescendantOf(body) then
		return
	end
	loadSnapshotIntoInputs(snap)
end)

computeLivePreview()
Remotes.Get("OwnerBalanceCommand"):FireServer("RequestSync", {})
