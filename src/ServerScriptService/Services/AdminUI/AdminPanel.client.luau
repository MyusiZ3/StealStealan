--!strict
-- AdminPanel.client.luau (PROVISIONED SERVER-SIDE ONLY via ServerScriptService.Services.AdminUI)
-- Server-cloned into PlayerGui exclusively for verified Rank >= 2 Admin / Owner players.
-- Compact 6-Tab Architecture:
--   1. Spawner (Multi-Select Rarity + % Weight, Mutation + % Chance, Min/Max Weight Ratio, Area, Qty)
--   2. Give Player (Crate Inv / Ready Pen Crate / Direct Pet, Rarity & Species, Mutation, Weight, Qty)
--   3. Semi-RNG & Rates (Rarity %, Mutation %, Size Bracket %, & Pity Counters)
--   4. Events (Categorized Admin Abuse Events + Duration + Broadcast)
--   5. Players & Mod (Teleport, Heal/Freeze/Kill, Economy, Ban/Kick, Owner Role Management)
--   6. Self Tools (God/Pull/Unbox/Speed/Invis + Live Multipliers)
-- Global Header Scope Switch: [📍 This Server] vs [🌐 All Servers] (MessagingService cross-server relay)

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local WorkspaceService = game:GetService("Workspace")

local AnimalConfig = require(ReplicatedStorage.Config.AnimalConfig)
local BiomeConfig = require(ReplicatedStorage.Config.BiomeConfig)
local GameConfig = require(ReplicatedStorage.Config.GameConfig)
local LassoConfig = require(ReplicatedStorage.Config.LassoConfig)
local TrailConfig = require(ReplicatedStorage.Config.TrailConfig)
local VehicleConfig = require(ReplicatedStorage.Config.VehicleConfig)
local MonetizationConfig = require(ReplicatedStorage.Config.MonetizationConfig)
local FormatUtil = require(ReplicatedStorage.Modules.FormatUtil)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local localPlayer = Players.LocalPlayer
local playerGui = localPlayer:WaitForChild("PlayerGui")

local adminState: any = {
	rank = 0,
	title = "",
	isRoot = false,
	activeEvents = {},
	eventsCatalog = {},
	liveTuners = {},
	poachersDisabled = false,
	rarityWeightOverrides = {},
	mutationWeightOverrides = {},
	sizeBracketOverrides = {},
	semiRngPity = { luckyEvery = 10, ultraEvery = 25 },
	maxCrateSize = 4.80,
	maxFuseSize = 6.00,
	defaultMaxCrateSize = 4.80,
	defaultMaxFuseSize = 6.00,
	forcedWildMutation = "Random",
	selfTools = {},
	players = {},
}

local uiState = {
	activeTab = "Spawner",
	scope = "ThisServer", -- "ThisServer" | "AllServers"
	searchQuery = "",
	selectedTargetUserId = localPlayer.UserId,
	-- Tab 1: Spawner
	spawnerRarities = {
		Legendary = 50,
		Mythic = 35,
		Primordial = 15,
	} :: { [string]: number },
	spawnerMutation = "Random",
	spawnerMutationPct = 35,
	spawnerMinRatio = 0.85,
	spawnerMaxRatio = 2.20,
	spawnerQty = 5,
	spawnerArea = "Default",
	spawnerUseSpecies = false,
	spawnerSpeciesId = "AncientCelestialGuardian",
	-- Tab 2: Give Player
	giveMode = "CrateInv", -- "CrateInv" | "PenCrate" | "DirectPet"
	giveRarity = "Primordial",
	giveUseSpecies = false,
	giveSpeciesId = AnimalConfig.ALL[#AnimalConfig.ALL].id,
	giveMutation = "Rainbow",
	giveMinRatio = 2.0,
	giveMaxRatio = 2.5,
	giveQty = 1,
	-- Tab 4: Events
	customEventSeconds = 120,
	useDefaultEventDuration = false,
	eventCategory = "All", -- "All" | "Economy" | "Luck" | "Chaos"
	-- Tab 5: Economy & Progression persistent inputs (pure digits with thousand dots)
	ecoCashText = "100.000.000",
	ecoSpeedText = "10.000",
	ecoLevelText = "12",
	ecoCageLevelText = "1",
	editPetWeightText = "3.0",
	editPetMut = "Rainbow",
	boostMinsText = "30",
	ecoRebirthText = "1",
	-- Admin Feature #2: Megaphone Broadcast
	megaphoneText = "",
	megaphoneDuration = 8,
	megaphoneColorIdx = 1,
	-- Admin Feature #1 & #3: Owner Tab sub-mode, Speed Ladder, Gear, Live Promo Codes, & Remove Pass
	ownerSubTab = "Passes", -- "Passes" | "RemovePass"
	gearCategory = "Lasso", -- "Lasso" | "Trail" | "Vehicle"
	promoCodeInput = "",
	promoCustomDesc = "",
	promoRewardType = "Cash",
	promoAmountText = "100000",
	promoFlatCash = false,
	promoHoursText = "0",
	promoDurUnit = "Hours", -- "Hours" | "Mins"
	promoMaxUsesText = "0",
	promoPassKey = "VIP",
	promoPetRarity = "Mythic",
	promoPetSpeciesId = "MythicWhiteTiger",
	promoPetMutation = "Rainbow",
	promoPetSizeText = "2.5",
	promoCrateBiome = "PineWoods",
	promoCrateRarity = "Legendary",
	promoBoostMinutesText = "30",
	-- New Owner Ops state: Giveaway, Weather, Offline Lookup/Wipe, Server Lock, Soft-Shutdown, Audit Logs
	giveawayRewardType = "MythicCage",
	giveawayAmountText = "1",
	giveawayNote = "",
	weatherDuration = 180,
	selectedWeatherConfigId = "BloodMoon",
	offlineUserIdText = "",
	wipeConfirmUntil = 0,
	wipeBanConfirmUntil = 0,
	shutdownConfirmUntil = 0,
	serverLockReasonInput = "Server is locked by Owner for maintenance/recording.",
	shutdownReasonInput = "Game Update! Migrating everyone to a fresh server...",
	auditFilter = "All", -- "All" | "Security" | "Admin"
	removePassTargetInput = "",
	removePassSelectedKey = "ALL",
	-- Admin Feature #4: Inventory Inspector
	inspectMode = "Pets", -- "Pets" | "Crates"
	-- Tab 8: Owner Cosmetics & Custom VFX Color Studio
	cosPrimaryHex = "#FFD54F",
	cosSecondaryHex = "#FF6B35",
	cosHexSyncedUid = 0,
	cosActiveChannel = "cosPrimaryHex",
}

local inspectSnapshot: any = nil

local EVENT_CATEGORIES: { [string]: string } = {
	DoubleCash = "Economy",
	DoubleSpeed = "Economy",
	GoldenFever = "Economy",
	SuperLuck5x = "Luck",
	MutationParty100x = "Luck",
	InstantUnboxParty = "Luck",
	CrateRain = "Chaos",
	TitanicZoo = "Chaos",
	ZeroResistance = "Chaos",
	PoacherStampede = "Chaos",
}

local C = {
	ModalBg = Color3.fromRGB(16, 20, 30),
	PanelBg = Color3.fromRGB(11, 14, 22),
	CardBg = Color3.fromRGB(24, 30, 46),
	CardStroke = Color3.fromRGB(46, 58, 84),
	InputBg = Color3.fromRGB(13, 17, 27),
	TabIdle = Color3.fromRGB(28, 35, 52),
	TextMain = Color3.fromRGB(244, 247, 252),
	TextMuted = Color3.fromRGB(148, 163, 184),
	AccentBlue = Color3.fromRGB(37, 99, 235),
	AccentGreen = Color3.fromRGB(22, 163, 74),
	AccentRed = Color3.fromRGB(204, 42, 54),
	AccentAmber = Color3.fromRGB(202, 138, 4),
	AccentPurple = Color3.fromRGB(126, 34, 206),
	AccentTeal = Color3.fromRGB(13, 148, 136),
	AccentPink = Color3.fromRGB(219, 39, 119),
	AccentCyan = Color3.fromRGB(8, 145, 178),
}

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

local function addStroke(inst: Instance, thickness: number, color: Color3): UIStroke
	local s = Instance.new("UIStroke")
	s.Thickness = thickness
	s.Color = color
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = inst
	return s
end

local gui: ScreenGui
if script.Parent and script.Parent:IsA("ScreenGui") then
	gui = script.Parent
	gui.ScreenInsets = Enum.ScreenInsets.None
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 20
else
	gui = Instance.new("ScreenGui")
	gui.Name = "AdminControlPanel"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.ScreenInsets = Enum.ScreenInsets.None
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = 20
	gui.Parent = playerGui
end

local toggleBtn = Instance.new("ImageButton")
toggleBtn.Name = "AdminToggleButton"
toggleBtn.AnchorPoint = Vector2.new(1, 0)
toggleBtn.Size = UDim2.fromOffset(146, 46)
toggleBtn.Position = UDim2.new(1, -12, 0, 8)
toggleBtn.BackgroundTransparency = 1
toggleBtn.Image = "rbxassetid://71749064693669"
toggleBtn.ScaleType = Enum.ScaleType.Fit
toggleBtn.AutoButtonColor = true
toggleBtn.Visible = false
toggleBtn.Parent = gui
local toggleScale = Instance.new("UIScale")
toggleScale.Name = "ResponsiveScale"
toggleScale.Parent = toggleBtn

local frame = Instance.new("Frame")
frame.Name = "AdminModalFrame"
frame.AnchorPoint = Vector2.new(0.5, 0.5)
frame.Size = UDim2.fromOffset(740, 548)
frame.Position = UDim2.fromScale(0.5, 0.5)
frame.BackgroundColor3 = C.ModalBg
frame.Visible = false
frame.Parent = gui
Instance.new("UICorner", frame).CornerRadius = UDim.new(0, 12)
local fStroke = addStroke(frame, 2, C.CardStroke)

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
	local function updateAdminScale()
		local cam = WorkspaceService.CurrentCamera
		local vp = gui.AbsoluteSize
		if vp.X < 100 or vp.Y < 100 then
			vp = if cam then cam.ViewportSize else Vector2.new(1280, 720)
		end
		if vp.X < 100 or vp.Y < 100 then
			vp = Vector2.new(1280, 720)
		end
		toggleScale.Scale = math.clamp(math.min(vp.X / 1100, vp.Y / 560), 0.56, 1.05)
		frameScale.Scale = math.clamp(math.min((vp.X - 24) / 760, (vp.Y - 24) / 568), 0.45, 1.12)
		if frameDragged then
			task.defer(clampFrameToViewport)
		end
		if toggleBtnDragged then
			task.defer(clampToggleToViewport)
		end
	end
	local function bindAdminCamera()
		if vpConn then
			vpConn:Disconnect()
			vpConn = nil
		end
		local cam = WorkspaceService.CurrentCamera
		if cam then
			vpConn = cam:GetPropertyChangedSignal("ViewportSize"):Connect(updateAdminScale)
		end
		updateAdminScale()
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(updateAdminScale)
	WorkspaceService:GetPropertyChangedSignal("CurrentCamera"):Connect(bindAdminCamera)
	bindAdminCamera()
	task.defer(updateAdminScale)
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

-- Header Bar + Drag Handle + Global Scope Toggle
local headerDragHandle = Instance.new("TextButton")
headerDragHandle.Name = "HeaderDragHandle"
headerDragHandle.Size = UDim2.new(1, -234, 0, 42)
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

local title = Instance.new("TextLabel")
title.Name = "HeaderTitle"
title.Size = UDim2.new(1, -246, 0, 30)
title.Position = UDim2.fromOffset(14, 8)
title.BackgroundTransparency = 1
title.TextXAlignment = Enum.TextXAlignment.Left
title.Text = "SERVER ADMIN PANEL"
title.TextColor3 = Color3.fromRGB(255, 208, 72)
title.Font = Enum.Font.FredokaOne
title.TextSize = 19
title.TextTruncate = Enum.TextTruncate.AtEnd
title.ZIndex = 2
title.Parent = frame

local scopeBtn = Instance.new("TextButton")
scopeBtn.Name = "ScopeSwitchButton"
scopeBtn.Size = UDim2.fromOffset(180, 28)
scopeBtn.Position = UDim2.new(1, -226, 0, 9)
scopeBtn.BackgroundColor3 = C.AccentTeal
scopeBtn.Text = "📍 Scope: This Server"
scopeBtn.TextColor3 = Color3.new(1, 1, 1)
scopeBtn.Font = Enum.Font.GothamBold
scopeBtn.TextSize = 12
scopeBtn.ZIndex = 5
scopeBtn.Parent = frame
Instance.new("UICorner", scopeBtn).CornerRadius = UDim.new(0, 7)
addStroke(scopeBtn, 1.3, Color3.fromRGB(255, 255, 255))

local closeBtn = Instance.new("TextButton")
closeBtn.Name = "CloseAdminModal"
closeBtn.Size = UDim2.fromOffset(28, 28)
closeBtn.Position = UDim2.new(1, -40, 0, 9)
closeBtn.BackgroundColor3 = C.AccentRed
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

-- Global Search Bar
local searchBarFrame = Instance.new("Frame")
searchBarFrame.Name = "AdminSearchBar"
searchBarFrame.Size = UDim2.new(1, -28, 0, 30)
searchBarFrame.Position = UDim2.fromOffset(14, 42)
searchBarFrame.BackgroundColor3 = C.InputBg
searchBarFrame.Parent = frame
Instance.new("UICorner", searchBarFrame).CornerRadius = UDim.new(0, 8)
addStroke(searchBarFrame, 1.3, C.CardStroke)

local searchIcon = Instance.new("TextLabel")
searchIcon.Size = UDim2.fromOffset(26, 30)
searchIcon.Position = UDim2.fromOffset(4, 0)
searchIcon.BackgroundTransparency = 1
searchIcon.Text = "🔍"
searchIcon.TextSize = 13
searchIcon.TextColor3 = C.TextMuted
searchIcon.Parent = searchBarFrame

local searchInput = Instance.new("TextBox")
searchInput.Name = "SearchInput"
searchInput.Size = UDim2.new(1, -64, 1, 0)
searchInput.Position = UDim2.fromOffset(30, 0)
searchInput.BackgroundTransparency = 1
searchInput.PlaceholderText = "Filter tools, rarities, species, events, mutations..."
searchInput.PlaceholderColor3 = C.TextMuted
searchInput.Text = ""
searchInput.ClearTextOnFocus = false
searchInput.TextXAlignment = Enum.TextXAlignment.Left
searchInput.TextColor3 = C.TextMain
searchInput.Font = Enum.Font.GothamBold
searchInput.TextSize = 12
searchInput.Parent = searchBarFrame

local clearSearchBtn = Instance.new("TextButton")
clearSearchBtn.Name = "ClearSearchBtn"
clearSearchBtn.Size = UDim2.fromOffset(24, 22)
clearSearchBtn.Position = UDim2.new(1, -28, 0, 4)
clearSearchBtn.BackgroundColor3 = C.TabIdle
clearSearchBtn.Text = "✕"
clearSearchBtn.TextColor3 = C.TextMain
clearSearchBtn.Font = Enum.Font.GothamBold
clearSearchBtn.TextSize = 12
clearSearchBtn.Visible = false
clearSearchBtn.Parent = searchBarFrame
Instance.new("UICorner", clearSearchBtn).CornerRadius = UDim.new(0, 6)

-- 6 Clean Tab Strip
local tabBar = Instance.new("Frame")
tabBar.Size = UDim2.new(1, -28, 0, 32)
tabBar.Position = UDim2.fromOffset(14, 78)
tabBar.BackgroundTransparency = 1
tabBar.Parent = frame

local tabLayout = Instance.new("UIListLayout")
tabLayout.FillDirection = Enum.FillDirection.Horizontal
tabLayout.Padding = UDim.new(0, 6)
tabLayout.Parent = tabBar

local tabButtons: { { id: string, label: string, ownerOnly: boolean?, btn: TextButton, stroke: UIStroke } } = {}

local content = Instance.new("ScrollingFrame")
content.Size = UDim2.new(1, -28, 1, -124)
content.Position = UDim2.fromOffset(14, 114)
content.BackgroundColor3 = C.PanelBg
content.BorderSizePixel = 0
content.ScrollBarThickness = 6
content.ScrollBarImageColor3 = Color3.fromRGB(96, 114, 152)
content.AutomaticCanvasSize = Enum.AutomaticSize.Y
content.CanvasSize = UDim2.new(0, 0, 0, 0)
content.Parent = frame
Instance.new("UICorner", content).CornerRadius = UDim.new(0, 10)
addPad(content, 10, 10)

local contentLayout = Instance.new("UIListLayout")
contentLayout.Padding = UDim.new(0, 8)
contentLayout.SortOrder = Enum.SortOrder.LayoutOrder
contentLayout.Parent = content

local function fireAdmin(action: string, payload: { [string]: any }?)
	local finalPayload = if payload then table.clone(payload) else {}
	if finalPayload.scope == nil then
		finalPayload.scope = uiState.scope
	end
	Remotes.Get("AdminCommand"):FireServer(action, finalPayload)
end

local function refreshScopeVisual()
	if uiState.scope == "AllServers" then
		scopeBtn.Text = "🌐 Scope: All Servers"
		scopeBtn.BackgroundColor3 = C.AccentAmber
	else
		scopeBtn.Text = "📍 Scope: This Server"
		scopeBtn.BackgroundColor3 = C.AccentTeal
	end
end

-- Compact Reusable UI Helpers
local orderSeq = 0
local function nextOrder(): number
	orderSeq += 1
	return orderSeq
end

local function matchesQuery(haystack: string): boolean
	local q = string.lower(string.gsub(uiState.searchQuery, "^%s*(.-)%s*$", "%1"))
	if q == "" then return true end
	return string.find(string.lower(haystack), q, 1, true) ~= nil
end

local function mkSection(text: string, parent: Instance?): Frame
	local wrap = Instance.new("Frame")
	wrap.Size = UDim2.new(1, 0, 0, 22)
	wrap.BackgroundTransparency = 1
	wrap.LayoutOrder = nextOrder()
	wrap.Parent = parent or content
	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.BackgroundTransparency = 1
	lbl.Text = string.upper(text)
	lbl.TextColor3 = Color3.fromRGB(162, 184, 228)
	lbl.Font = Enum.Font.GothamBlack
	lbl.TextSize = 11
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	lbl.Parent = wrap
	return wrap
end

local function mkCard(height: number?, parent: Instance?): Frame
	local card = Instance.new("Frame")
	card.Size = UDim2.new(1, 0, 0, height or 0)
	if not height or height == 0 then
		card.AutomaticSize = Enum.AutomaticSize.Y
	end
	card.BackgroundColor3 = C.CardBg
	card.LayoutOrder = nextOrder()
	card.Parent = parent or content
	Instance.new("UICorner", card).CornerRadius = UDim.new(0, 9)
	addStroke(card, 1.2, C.CardStroke)
	addPad(card, 10, 8)
	return card
end

local function mkBtn(parent: Instance, text: string, color: Color3, size: UDim2, onClick: () -> ()): TextButton
	local b = Instance.new("TextButton")
	b.Size = size
	b.BackgroundColor3 = color
	b.Text = text
	b.TextColor3 = Color3.new(1, 1, 1)
	b.Font = Enum.Font.GothamBold
	b.TextSize = 12
	b.TextTruncate = Enum.TextTruncate.AtEnd
	b.Parent = parent
	Instance.new("UICorner", b).CornerRadius = UDim.new(0, 7)
	addStroke(b, 1, Color3.new(0, 0, 0))
	b.MouseButton1Click:Connect(onClick)
	return b
end

local function mkInput(parent: Instance, defaultText: string, placeholder: string, size: UDim2): TextBox
	local tb = Instance.new("TextBox")
	tb.Size = size
	tb.BackgroundColor3 = C.InputBg
	tb.Text = defaultText
	tb.PlaceholderText = placeholder
	tb.PlaceholderColor3 = C.TextMuted
	tb.ClearTextOnFocus = false
	tb.TextColor3 = Color3.new(1, 1, 1)
	tb.Font = Enum.Font.GothamBold
	tb.TextSize = 12
	tb.Parent = parent
	Instance.new("UICorner", tb).CornerRadius = UDim.new(0, 7)
	addStroke(tb, 1.1, C.CardStroke)
	return tb
end

local function bindPureIntegerInput(tb: TextBox, onChange: (string) -> ())
	local formatting = false
	local function sanitize()
		if formatting then
			return
		end
		formatting = true
		local raw = tb.Text
		-- Preserve compact suffix inputs (e.g. "35Dd", "1.5Ud") while auto-formatting pure digits with thousand dots
		local formatted: string
		if string.match(raw, "[A-Za-z]") then
			formatted = string.gsub(raw, "[^%w%.,]+", "")
		else
			formatted = FormatUtil.WithThousandDots(raw)
		end
		if tb.Text ~= formatted then
			tb.Text = formatted
			if tb:IsFocused() then
				tb.CursorPosition = #formatted + 1
			end
		end
		onChange(formatted)
		formatting = false
	end
	tb:GetPropertyChangedSignal("Text"):Connect(sanitize)
	sanitize()
end

local function mkChipRow(parent: Instance, items: { { id: string, label: string, color: Color3? } }, selectedId: string, onSelect: (string) -> ())
	local wrap = Instance.new("Frame")
	wrap.Size = UDim2.new(1, 0, 0, 0)
	wrap.AutomaticSize = Enum.AutomaticSize.Y
	wrap.BackgroundTransparency = 1
	wrap.LayoutOrder = nextOrder()
	wrap.Parent = parent

	local grid = Instance.new("UIGridLayout")
	grid.CellSize = UDim2.new(0, 106, 0, 26)
	grid.CellPadding = UDim2.fromOffset(5, 5)
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.Parent = wrap

	for i, it in ipairs(items) do
		local isSel = (it.id == selectedId)
		local btn = Instance.new("TextButton")
		btn.LayoutOrder = i
		btn.BackgroundColor3 = if isSel then (it.color or C.AccentBlue) else C.TabIdle
		btn.Text = it.label
		btn.TextColor3 = if isSel then Color3.new(1, 1, 1) else C.TextMuted
		btn.Font = Enum.Font.GothamBold
		btn.TextSize = 11
		btn.TextTruncate = Enum.TextTruncate.AtEnd
		btn.Parent = wrap
		Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 6)
		addStroke(btn, if isSel then 1.8 else 1.0, if isSel then Color3.new(1, 1, 1) else C.CardStroke)
		btn.MouseButton1Click:Connect(function()
			onSelect(it.id)
		end)
	end
	return wrap
end

local renderAdminPanel: (boolean?) -> ()

-- ============================================================================
-- SPECTATE & OWNER FREECAM CONTROLLERS (Client Camera Utilities)
-- ============================================================================
local spectatingUserId: number? = nil
local freecamActive = false
local freecamConn: RBXScriptConnection? = nil
local freecamCF = CFrame.new()
local freecamYaw = 0
local freecamPitch = 0
local freecamSavedAnchored: boolean? = nil

local camOverlayPill = Instance.new("TextButton")
camOverlayPill.Name = "AdminCamOverlayPill"
camOverlayPill.AnchorPoint = Vector2.new(0.5, 0)
camOverlayPill.Position = UDim2.new(0.5, 0, 0, 12)
camOverlayPill.Size = UDim2.fromOffset(310, 32)
camOverlayPill.BackgroundColor3 = Color3.fromRGB(16, 20, 30)
camOverlayPill.TextColor3 = Color3.fromRGB(255, 214, 72)
camOverlayPill.Font = Enum.Font.GothamBlack
camOverlayPill.TextSize = 12
camOverlayPill.Visible = false
camOverlayPill.ZIndex = 90
camOverlayPill.Parent = gui
Instance.new("UICorner", camOverlayPill).CornerRadius = UDim.new(0, 16)
addStroke(camOverlayPill, 1.8, Color3.fromRGB(255, 214, 72))

local function stopSpectate()
	spectatingUserId = nil
	if not freecamActive then
		camOverlayPill.Visible = false
		local cam = WorkspaceService.CurrentCamera
		local char = localPlayer.Character
		local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
		if cam and hum then
			cam.CameraType = Enum.CameraType.Custom
			cam.CameraSubject = hum
		end
	end
end

local function stopFreecam()
	if not freecamActive then return end
	freecamActive = false
	if freecamConn then
		freecamConn:Disconnect()
		freecamConn = nil
	end
	UserInputService.MouseBehavior = Enum.MouseBehavior.Default
	local char = localPlayer.Character
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
	if hrp and hrp:IsA("BasePart") and freecamSavedAnchored ~= nil then
		hrp.Anchored = freecamSavedAnchored
	end
	freecamSavedAnchored = nil
	local cam = WorkspaceService.CurrentCamera
	local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
	if cam and hum then
		cam.CameraType = Enum.CameraType.Custom
		cam.CameraSubject = hum
	end
	camOverlayPill.Visible = false
end

local function startSpectate(targetUid: number)
	if freecamActive then
		stopFreecam()
	end
	local target = Players:GetPlayerByUserId(targetUid)
	if not target or target == localPlayer then
		stopSpectate()
		return
	end
	local char = target.Character
	local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
	local cam = WorkspaceService.CurrentCamera
	if not cam or not hum then
		return
	end
	spectatingUserId = targetUid
	cam.CameraType = Enum.CameraType.Custom
	cam.CameraSubject = hum
	camOverlayPill.Text = "👁️ Spectating " .. target.Name .. " — Click to Exit"
	camOverlayPill.Visible = true
end

local function toggleFreecam()
	if freecamActive then
		stopFreecam()
		return
	end
	stopSpectate()
	local cam = WorkspaceService.CurrentCamera
	if not cam then return end
	freecamActive = true
	freecamCF = cam.CFrame
	local rx, ry, _ = freecamCF:ToEulerAnglesYXZ()
	freecamPitch = rx
	freecamYaw = ry
	local char = localPlayer.Character
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
	if hrp and hrp:IsA("BasePart") then
		freecamSavedAnchored = hrp.Anchored
		hrp.Anchored = true
	end
	cam.CameraType = Enum.CameraType.Scriptable
	camOverlayPill.Text = "🎥 FREECAM (WASD/QE + RMB) — Click to Exit"
	camOverlayPill.Visible = true

	freecamConn = RunService.RenderStepped:Connect(function(dt: number)
		local c = WorkspaceService.CurrentCamera
		if not freecamActive or not c then
			stopFreecam()
			return
		end
		if UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2) then
			UserInputService.MouseBehavior = Enum.MouseBehavior.LockCurrentPosition
			local delta = UserInputService:GetMouseDelta()
			freecamYaw -= delta.X * 0.004
			freecamPitch = math.clamp(freecamPitch - delta.Y * 0.004, -1.45, 1.45)
		else
			UserInputService.MouseBehavior = Enum.MouseBehavior.Default
		end
		local rotCF = CFrame.fromEulerAnglesYXZ(freecamPitch, freecamYaw, 0)
		local move = Vector3.zero
		if UserInputService:GetFocusedTextBox() == nil then
			if UserInputService:IsKeyDown(Enum.KeyCode.W) then move += Vector3.new(0, 0, -1) end
			if UserInputService:IsKeyDown(Enum.KeyCode.S) then move += Vector3.new(0, 0, 1) end
			if UserInputService:IsKeyDown(Enum.KeyCode.A) then move += Vector3.new(-1, 0, 0) end
			if UserInputService:IsKeyDown(Enum.KeyCode.D) then move += Vector3.new(1, 0, 0) end
			if UserInputService:IsKeyDown(Enum.KeyCode.E) then move += Vector3.new(0, 1, 0) end
			if UserInputService:IsKeyDown(Enum.KeyCode.Q) then move += Vector3.new(0, -1, 0) end
		end
		local speed = if UserInputService:IsKeyDown(Enum.KeyCode.LeftShift) then 180 elseif UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) then 25 else 75
		if move.Magnitude > 0 then
			move = move.Unit * speed * dt
		end
		local nextPos = freecamCF.Position + rotCF:VectorToWorldSpace(move)
		freecamCF = CFrame.new(nextPos) * rotCF
		c.CFrame = freecamCF
	end)
end

camOverlayPill.MouseButton1Click:Connect(function()
	if freecamActive then
		stopFreecam()
	else
		stopSpectate()
	end
	if frame.Visible then
		renderAdminPanel(true)
	end
end)

Players.PlayerRemoving:Connect(function(p)
	if spectatingUserId == p.UserId then
		stopSpectate()
		if frame.Visible then
			renderAdminPanel(true)
		end
	end
end)

local function addTargetPlayerBar(parent: Instance)
	local card = mkCard(nil, parent)
	local v = Instance.new("UIListLayout")
	v.Padding = UDim.new(0, 6)
	v.SortOrder = Enum.SortOrder.LayoutOrder
	v.Parent = card

	local hdr = Instance.new("TextLabel")
	hdr.Size = UDim2.new(1, 0, 0, 16)
	hdr.BackgroundTransparency = 1
	hdr.Text = "Target Player (@Me, online players, or UserId):"
	hdr.TextColor3 = C.TextMuted
	hdr.Font = Enum.Font.GothamBold
	hdr.TextSize = 11
	hdr.TextXAlignment = Enum.TextXAlignment.Left
	hdr.LayoutOrder = 1
	hdr.Parent = card

	local row = Instance.new("ScrollingFrame")
	row.Size = UDim2.new(1, 0, 0, 28)
	row.BackgroundTransparency = 1
	row.BorderSizePixel = 0
	row.ScrollBarThickness = 3
	row.ScrollingDirection = Enum.ScrollingDirection.X
	row.AutomaticCanvasSize = Enum.AutomaticSize.X
	row.CanvasSize = UDim2.new(0, 0, 0, 0)
	row.LayoutOrder = 2
	row.Parent = card
	local rl = Instance.new("UIListLayout")
	rl.FillDirection = Enum.FillDirection.Horizontal
	rl.Padding = UDim.new(0, 5)
	rl.Parent = row

	local meSel = uiState.selectedTargetUserId == localPlayer.UserId
	mkBtn(row, "@Me (" .. localPlayer.Name .. ")", if meSel then C.AccentBlue else C.TabIdle, UDim2.fromOffset(124, 26), function()
		uiState.selectedTargetUserId = localPlayer.UserId
		renderAdminPanel(true)
	end)
	for _, p in ipairs(adminState.players or {}) do
		if p.userId ~= localPlayer.UserId then
			local sel = (uiState.selectedTargetUserId == p.userId)
			mkBtn(row, p.name, if sel then C.AccentBlue else C.TabIdle, UDim2.fromOffset(110, 26), function()
				uiState.selectedTargetUserId = p.userId
				renderAdminPanel(true)
			end)
		end
	end

	local uidRow = Instance.new("Frame")
	uidRow.Size = UDim2.new(1, 0, 0, 26)
	uidRow.BackgroundTransparency = 1
	uidRow.LayoutOrder = 3
	uidRow.Parent = card
	local uidIn = mkInput(uidRow, tostring(uiState.selectedTargetUserId), "Target UserId", UDim2.new(0.68, -6, 1, 0))
	mkBtn(uidRow, "Set UserId", C.AccentTeal, UDim2.new(0.32, 0, 1, 0), function()
		local n = tonumber(uidIn.Text)
		if n and n == n then
			uiState.selectedTargetUserId = math.floor(n)
			renderAdminPanel(true)
		end
	end).Position = UDim2.fromScale(0.68, 0)
end

-- ============================================================================
-- TAB 1: WORLD CRATE SPAWNER (Multi-Select Rarity + % Weight + Mut % + Range)
-- ============================================================================
local function buildSpawnerTab()
	mkSection("1. Multi-Select Rarity Pool & Weight (%) — Pick 1 or More", content)
	local rarCard = mkCard(nil, content)
	local rv = Instance.new("UIListLayout")
	rv.Padding = UDim.new(0, 6)
	rv.SortOrder = Enum.SortOrder.LayoutOrder
	rv.Parent = rarCard

	-- Quick Presets Row
	local presetRow = Instance.new("Frame")
	presetRow.Size = UDim2.new(1, 0, 0, 26)
	presetRow.BackgroundTransparency = 1
	presetRow.LayoutOrder = 1
	presetRow.Parent = rarCard
	local pl = Instance.new("UIListLayout")
	pl.FillDirection = Enum.FillDirection.Horizontal
	pl.Padding = UDim.new(0, 6)
	pl.Parent = presetRow
	mkBtn(presetRow, "Apex Only", C.AccentPurple, UDim2.fromOffset(96, 26), function()
		uiState.spawnerRarities = { Astral = 25, Omega = 25, Singularity = 25, Primordial = 25 }
		renderAdminPanel(true)
	end)
	mkBtn(presetRow, "Legendary+", C.AccentAmber, UDim2.fromOffset(102, 26), function()
		uiState.spawnerRarities = {}
		for _, r in ipairs(GameConfig.RARITY_ORDER) do
			if GameConfig.GetRarityTier(r) >= 5 then
				uiState.spawnerRarities[r] = 10
			end
		end
		renderAdminPanel(true)
	end)
	mkBtn(presetRow, "Select All", C.AccentBlue, UDim2.fromOffset(88, 26), function()
		uiState.spawnerRarities = {}
		for _, r in ipairs(GameConfig.RARITY_ORDER) do
			uiState.spawnerRarities[r] = 10
		end
		renderAdminPanel(true)
	end)
	mkBtn(presetRow, "Clear (Primordial)", C.TabIdle, UDim2.fromOffset(124, 26), function()
		uiState.spawnerRarities = { Primordial = 100 }
		renderAdminPanel(true)
	end)

	-- Total Weight for % Share display
	local sumW = 0
	for r, w in pairs(uiState.spawnerRarities) do
		if GameConfig.RARITY_TIER_INDEX[r] and w > 0 then
			sumW += w
		end
	end

	local rarGridWrap = Instance.new("Frame")
	rarGridWrap.Size = UDim2.new(1, 0, 0, 0)
	rarGridWrap.AutomaticSize = Enum.AutomaticSize.Y
	rarGridWrap.BackgroundTransparency = 1
	rarGridWrap.LayoutOrder = 2
	rarGridWrap.Parent = rarCard
	local rg = Instance.new("UIGridLayout")
	rg.CellSize = UDim2.new(0, 128, 0, 48)
	rg.CellPadding = UDim2.fromOffset(5, 5)
	rg.SortOrder = Enum.SortOrder.LayoutOrder
	rg.Parent = rarGridWrap

	for i, r in ipairs(GameConfig.RARITY_ORDER) do
		if matchesQuery(r) then
			local wVal = uiState.spawnerRarities[r]
			local isSel = (wVal ~= nil)
			local rCol = (GameConfig.RARITY_COLORS :: any)[r] or C.AccentBlue
			local cell = Instance.new("Frame")
			cell.LayoutOrder = i
			cell.BackgroundColor3 = if isSel then Color3.fromRGB(28, 38, 62) else C.TabIdle
			cell.Parent = rarGridWrap
			Instance.new("UICorner", cell).CornerRadius = UDim.new(0, 7)
			addStroke(cell, if isSel then 1.8 else 1.0, if isSel then rCol else C.CardStroke)

			local pctText = if isSel and sumW > 0 then string.format("%.0f%%", (wVal / sumW) * 100) else "OFF"
			local togBtn = Instance.new("TextButton")
			togBtn.Size = UDim2.new(1, 0, 0, 24)
			togBtn.BackgroundTransparency = 1
			togBtn.Text = (if isSel then "☑ " else "☐ ") .. r
			togBtn.TextColor3 = if isSel then rCol else C.TextMuted
			togBtn.Font = Enum.Font.GothamBold
			togBtn.TextSize = 11
			togBtn.Parent = cell
			togBtn.MouseButton1Click:Connect(function()
				if uiState.spawnerRarities[r] ~= nil then
					uiState.spawnerRarities[r] = nil
				else
					uiState.spawnerRarities[r] = 25
				end
				renderAdminPanel(true)
			end)

			local wBox = mkInput(cell, if isSel then tostring(wVal) else "", "% Wt (" .. pctText .. ")", UDim2.new(0.62, 0, 0, 20))
			wBox.Position = UDim2.fromOffset(4, 25)
			wBox.TextSize = 10
			wBox.FocusLost:Connect(function()
				local n = tonumber(wBox.Text)
				if n and n >= 0 then
					uiState.spawnerRarities[r] = n
					renderAdminPanel(true)
				end
			end)
			local shareLbl = Instance.new("TextLabel")
			shareLbl.Size = UDim2.new(0.34, -4, 0, 20)
			shareLbl.Position = UDim2.new(0.64, 0, 0, 25)
			shareLbl.BackgroundTransparency = 1
			shareLbl.Text = pctText
			shareLbl.TextColor3 = if isSel then Color3.fromRGB(118, 245, 162) else C.TextMuted
			shareLbl.Font = Enum.Font.GothamBold
			shareLbl.TextSize = 10
			shareLbl.Parent = cell
		end
	end

	-- Mutation & % Chance + Weight Range + Area + Qty
	mkSection("2. Mutation Chance (%), Weight/Size Range, Area & Spawn", content)
	local optCard = mkCard(nil, content)
	local ov = Instance.new("UIListLayout")
	ov.Padding = UDim.new(0, 7)
	ov.SortOrder = Enum.SortOrder.LayoutOrder
	ov.Parent = optCard

	local mutItems = { { id = "None", label = "None", color = C.TabIdle }, { id = "Random", label = "🎲 Random Pool", color = C.AccentPurple } }
	for _, mKey in ipairs(GameConfig.MUTATION_ORDER) do
		if mKey ~= "None" then
			local info = (GameConfig.MUTATIONS :: any)[mKey]
			table.insert(mutItems, { id = mKey, label = mKey, color = if info then info.color else C.AccentPink })
		end
	end
	mkChipRow(optCard, mutItems, uiState.spawnerMutation, function(id)
		uiState.spawnerMutation = id
		renderAdminPanel(true)
	end)

	local numRow = Instance.new("Frame")
	numRow.Size = UDim2.new(1, 0, 0, 44)
	numRow.BackgroundTransparency = 1
	numRow.LayoutOrder = nextOrder()
	numRow.Parent = optCard
	local ng = Instance.new("UIGridLayout")
	ng.CellSize = UDim2.new(0.242, 0, 1, 0)
	ng.CellPadding = UDim2.new(0.01, 0, 0, 0)
	ng.Parent = numRow

	local function addLabeledInput(label: string, defaultVal: string, onChange: (string) -> ())
		local col = Instance.new("Frame")
		col.BackgroundTransparency = 1
		col.Parent = numRow
		local l = Instance.new("TextLabel")
		l.Size = UDim2.new(1, 0, 0, 16)
		l.BackgroundTransparency = 1
		l.Text = label
		l.TextColor3 = C.TextMuted
		l.Font = Enum.Font.GothamBold
		l.TextSize = 10
		l.TextXAlignment = Enum.TextXAlignment.Left
		l.Parent = col
		local tb = mkInput(col, defaultVal, label, UDim2.new(1, 0, 0, 26))
		tb.Position = UDim2.fromOffset(0, 18)
		tb.FocusLost:Connect(function()
			onChange(tb.Text)
		end)
		return tb
	end

	local function parseAdminRatio(rawText: string, minFloor: number, fallback: number): number
		local trimmed = string.gsub(tostring(rawText or ""), "%s+", "")
		local n = FormatUtil.ParseCompactNumber(trimmed) or tonumber(trimmed)
		if type(n) ~= "number" or n ~= n or n == math.huge or n == -math.huge then
			return fallback
		end
		return math.max(minFloor, n)
	end

	local mutPctBox = addLabeledInput("Mutation % (0-100)", tostring(uiState.spawnerMutationPct), function(t)
		uiState.spawnerMutationPct = math.clamp(tonumber(t) or 0, 0, 100)
	end)
	local minRatioBox = addLabeledInput("Min Weight Ratio (x)", tostring(uiState.spawnerMinRatio), function(t)
		uiState.spawnerMinRatio = parseAdminRatio(t, 0.4, uiState.spawnerMinRatio)
	end)
	local maxRatioBox = addLabeledInput("Max Weight Ratio (x)", tostring(uiState.spawnerMaxRatio), function(t)
		uiState.spawnerMaxRatio = math.max(uiState.spawnerMinRatio, parseAdminRatio(t, 0.4, uiState.spawnerMaxRatio))
	end)
	local qtyBox = addLabeledInput("Quantity (1-50)", tostring(uiState.spawnerQty), function(t)
		uiState.spawnerQty = math.clamp(math.floor(tonumber(t) or 5), 1, 50)
	end)

	local areaItems = {
		{ id = "Default", label = "Default (By Rarity)", color = C.AccentTeal },
		{ id = "NearAdmin", label = "Near Admin", color = C.AccentAmber },
	}
	for _, b in ipairs(BiomeConfig) do
		table.insert(areaItems, { id = b.id, label = b.id, color = b.accentColor })
	end
	mkChipRow(optCard, areaItems, uiState.spawnerArea, function(id)
		uiState.spawnerArea = id
		renderAdminPanel(true)
	end)

	local spawnerToggleRow = Instance.new("Frame")
	spawnerToggleRow.Size = UDim2.new(1, 0, 0, 32)
	spawnerToggleRow.BackgroundTransparency = 1
	spawnerToggleRow.LayoutOrder = nextOrder()
	spawnerToggleRow.Parent = optCard
	local stg = Instance.new("UIGridLayout")
	stg.CellSize = UDim2.new(0.492, 0, 1, 0)
	stg.CellPadding = UDim2.new(0.015, 0, 0, 0)
	stg.Parent = spawnerToggleRow

	mkBtn(spawnerToggleRow, if uiState.spawnerUseSpecies then ("☑️ Lock Species: " .. uiState.spawnerSpeciesId) else "☐ Random Species by Rarity", if uiState.spawnerUseSpecies then C.AccentPurple else C.TabIdle, UDim2.fromScale(1, 1), function()
		uiState.spawnerUseSpecies = not uiState.spawnerUseSpecies
		renderAdminPanel(true)
	end)
	local function syncSpawnerInputs()
		uiState.spawnerMutationPct = math.clamp(tonumber(mutPctBox.Text) or uiState.spawnerMutationPct, 0, 100)
		uiState.spawnerMinRatio = parseAdminRatio(minRatioBox.Text, 0.4, uiState.spawnerMinRatio)
		uiState.spawnerMaxRatio = math.max(uiState.spawnerMinRatio, parseAdminRatio(maxRatioBox.Text, 0.4, uiState.spawnerMaxRatio))
		uiState.spawnerQty = math.clamp(math.floor(tonumber(qtyBox.Text) or uiState.spawnerQty), 1, 50)
	end

	mkBtn(spawnerToggleRow, "🐉 Spawn Ancient Celestial Guardian (Near)", Color3.fromRGB(168, 52, 245), UDim2.fromScale(1, 1), function()
		syncSpawnerInputs()
		fireAdmin("BatchSpawnWorldCrates", {
			rarities = { { rarity = "Primordial", pct = 100 } },
			mutation = uiState.spawnerMutation,
			mutationChancePct = uiState.spawnerMutationPct,
			minWeightRatio = uiState.spawnerMinRatio,
			maxWeightRatio = uiState.spawnerMaxRatio,
			quantity = 1,
			area = if uiState.spawnerArea == "Default" then "NearAdmin" else uiState.spawnerArea,
			useSelectedSpecies = true,
			speciesId = "AncientCelestialGuardian",
		})
	end)

	local scopeStr = if uiState.scope == "AllServers" then "🌐 ALL SERVERS" else "📍 THIS SERVER"
	mkBtn(optCard, "🚀 SPAWN WORLD CRATES [" .. scopeStr .. "]", C.AccentGreen, UDim2.new(1, 0, 0, 34), function()
		syncSpawnerInputs()

		local packRarities = {}
		for r, w in pairs(uiState.spawnerRarities) do
			if w > 0 then
				table.insert(packRarities, { rarity = r, pct = w })
			end
		end
		if #packRarities == 0 then
			table.insert(packRarities, { rarity = "Legendary", pct = 100 })
		end
		fireAdmin("BatchSpawnWorldCrates", {
			rarities = packRarities,
			mutation = uiState.spawnerMutation,
			mutationChancePct = uiState.spawnerMutationPct,
			minWeightRatio = uiState.spawnerMinRatio,
			maxWeightRatio = uiState.spawnerMaxRatio,
			quantity = uiState.spawnerQty,
			area = uiState.spawnerArea,
			useSelectedSpecies = uiState.spawnerUseSpecies,
			speciesId = uiState.spawnerSpeciesId,
		})
	end).LayoutOrder = nextOrder()
end

-- ============================================================================
-- TAB 2: GIVE PLAYER (Crate Inv / Ready Pen Crate / Direct Pet)
-- ============================================================================
local function buildGiveTab()
	addTargetPlayerBar(content)
	mkSection("Give Crate or Direct Pet to Target Player", content)

	local card = mkCard(nil, content)
	local cv = Instance.new("UIListLayout")
	cv.Padding = UDim.new(0, 7)
	cv.SortOrder = Enum.SortOrder.LayoutOrder
	cv.Parent = card

	mkChipRow(card, {
		{ id = "CrateInv", label = "🎒 Crate (Inv)", color = C.AccentBlue },
		{ id = "PenCrate", label = "🏡 Ready Crate (Pen)", color = C.AccentGreen },
		{ id = "DirectPet", label = "🐾 Direct Pet", color = C.AccentPurple },
	}, uiState.giveMode, function(id)
		uiState.giveMode = id
		renderAdminPanel(true)
	end)

	local rarItems = {}
	for _, r in ipairs(GameConfig.RARITY_ORDER) do
		table.insert(rarItems, { id = r, label = r, color = (GameConfig.RARITY_COLORS :: any)[r] })
	end
	mkChipRow(card, rarItems, uiState.giveRarity, function(id)
		uiState.giveRarity = id
		for _, s in ipairs(AnimalConfig.ALL) do
			if s.rarity == id then
				uiState.giveSpeciesId = s.id
				break
			end
		end
		renderAdminPanel(true)
	end)

	-- Species picker filtered by rarity (+ searchQuery)
	local modeTogRow = Instance.new("Frame")
	modeTogRow.Size = UDim2.new(1, 0, 0, 26)
	modeTogRow.BackgroundTransparency = 1
	modeTogRow.LayoutOrder = nextOrder()
	modeTogRow.Parent = card
	mkBtn(modeTogRow, if uiState.giveUseSpecies then "🎯 Mode: Specific Species (Below)" else "🎲 Mode: Random of Rarity", if uiState.giveUseSpecies then C.AccentTeal else C.TabIdle, UDim2.new(0.62, -6, 1, 0), function()
		uiState.giveUseSpecies = not uiState.giveUseSpecies
		renderAdminPanel(true)
	end)
	mkBtn(modeTogRow, "⚡ Instant-Ready Pen Crates", C.AccentAmber, UDim2.new(0.38, 0, 1, 0), function()
		fireAdmin("InstantReadyCrates", { targetUserId = uiState.selectedTargetUserId })
	end).Position = UDim2.fromScale(0.62, 0)

	local specScroll = Instance.new("ScrollingFrame")
	specScroll.Size = UDim2.new(1, 0, 0, 128)
	specScroll.BackgroundColor3 = C.InputBg
	specScroll.BorderSizePixel = 0
	specScroll.ScrollBarThickness = 5
	specScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	specScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
	specScroll.LayoutOrder = nextOrder()
	specScroll.Parent = card
	Instance.new("UICorner", specScroll).CornerRadius = UDim.new(0, 8)
	addPad(specScroll, 6, 6)
	local sg = Instance.new("UIGridLayout")
	sg.CellSize = UDim2.new(0.324, 0, 0, 38)
	sg.CellPadding = UDim2.fromOffset(5, 5)
	sg.Parent = specScroll

	local selectedSpec = AnimalConfig.GetById(uiState.giveSpeciesId) or AnimalConfig.ALL[1]
	for idx, s in ipairs(AnimalConfig.ALL) do
		local matchRar = (uiState.searchQuery ~= "") or (s.rarity == uiState.giveRarity)
		if matchRar and matchesQuery(s.name .. " " .. s.rarity .. " " .. s.biomeId) then
			local isSel = (s.id == uiState.giveSpeciesId)
			local btn = mkBtn(specScroll, string.format("%s\n%s • $%s/s", s.name, s.rarity, FormatUtil.Number(s.baseIncomePerSec)), if isSel then C.AccentPink else C.CardBg, UDim2.fromOffset(0, 0), function()
				uiState.giveSpeciesId = s.id
				uiState.giveRarity = s.rarity
				uiState.giveUseSpecies = true
				renderAdminPanel(true)
			end)
			btn.LayoutOrder = idx
			btn.TextSize = 10
		end
	end

	local mutItems = {}
	for _, mKey in ipairs(GameConfig.MUTATION_ORDER) do
		local info = (GameConfig.MUTATIONS :: any)[mKey]
		table.insert(mutItems, { id = mKey, label = mKey, color = if info then info.color else C.TabIdle })
	end
	mkChipRow(card, mutItems, uiState.giveMutation, function(id)
		uiState.giveMutation = id
		renderAdminPanel(true)
	end)

	local bottomRow = Instance.new("Frame")
	bottomRow.Size = UDim2.new(1, 0, 0, 44)
	bottomRow.BackgroundTransparency = 1
	bottomRow.LayoutOrder = nextOrder()
	bottomRow.Parent = card
	local bg = Instance.new("UIGridLayout")
	bg.CellSize = UDim2.new(0.242, 0, 1, 0)
	bg.CellPadding = UDim2.new(0.01, 0, 0, 0)
	bg.Parent = bottomRow

	local function addGiveBox(lbl: string, val: string): TextBox
		local col = Instance.new("Frame")
		col.BackgroundTransparency = 1
		col.Parent = bottomRow
		local l = Instance.new("TextLabel")
		l.Size = UDim2.new(1, 0, 0, 16)
		l.BackgroundTransparency = 1
		l.Text = lbl
		l.TextColor3 = C.TextMuted
		l.Font = Enum.Font.GothamBold
		l.TextSize = 10
		l.TextXAlignment = Enum.TextXAlignment.Left
		l.Parent = col
		local tb = mkInput(col, val, lbl, UDim2.new(1, 0, 0, 26))
		tb.Position = UDim2.fromOffset(0, 18)
		return tb
	end

	local minBox = addGiveBox("Min Weight (x)", tostring(uiState.giveMinRatio))
	local maxBox = addGiveBox("Max Weight (x)", tostring(uiState.giveMaxRatio))
	local qBox = addGiveBox("Quantity (1-25)", tostring(uiState.giveQty))

	local function parseGiveRatio(rawText: string, minFloor: number, fallback: number): number
		local trimmed = string.gsub(tostring(rawText or ""), "%s+", "")
		local n = FormatUtil.ParseCompactNumber(trimmed) or tonumber(trimmed)
		if type(n) ~= "number" or n ~= n or n == math.huge or n == -math.huge then
			return fallback
		end
		return math.max(minFloor, n)
	end

	local previewCol = Instance.new("Frame")
	previewCol.BackgroundTransparency = 1
	previewCol.Parent = bottomRow
	local prevLbl = Instance.new("TextLabel")
	prevLbl.Size = UDim2.fromScale(1, 1)
	prevLbl.BackgroundTransparency = 1
	prevLbl.TextColor3 = Color3.fromRGB(118, 245, 162)
	prevLbl.Font = Enum.Font.GothamBold
	prevLbl.TextSize = 11
	prevLbl.TextWrapped = true
	prevLbl.Parent = previewCol

	local function updateGivePreview()
		local rMin = parseGiveRatio(minBox.Text, 0.45, uiState.giveMinRatio)
		local rMax = math.max(rMin, parseGiveRatio(maxBox.Text, 0.45, uiState.giveMaxRatio))
		local estKg = math.floor(selectedSpec.baseWeightKg * math.pow(rMax, 2.2) * 10 + 0.5) / 10
		prevLbl.Text = string.format("Max ≈ %s KG\n(%s)", FormatUtil.Weight(estKg), selectedSpec.name)
	end
	updateGivePreview()
	minBox:GetPropertyChangedSignal("Text"):Connect(updateGivePreview)
	maxBox:GetPropertyChangedSignal("Text"):Connect(updateGivePreview)

	mkBtn(card, "🎁 GIVE TO TARGET PLAYER", C.AccentPink, UDim2.new(1, 0, 0, 32), function()
		uiState.giveMinRatio = parseGiveRatio(minBox.Text, 0.45, uiState.giveMinRatio)
		uiState.giveMaxRatio = math.max(uiState.giveMinRatio, parseGiveRatio(maxBox.Text, 0.45, uiState.giveMaxRatio))
		uiState.giveQty = math.clamp(math.floor(tonumber(qBox.Text) or uiState.giveQty), 1, 25)
		fireAdmin("GivePlayerItems", {
			targetUserId = uiState.selectedTargetUserId,
			giveMode = uiState.giveMode,
			biomeId = selectedSpec.biomeId,
			rarity = uiState.giveRarity,
			speciesId = uiState.giveSpeciesId,
			useSelectedSpecies = uiState.giveUseSpecies,
			mutation = uiState.giveMutation,
			minWeightRatio = uiState.giveMinRatio,
			maxWeightRatio = uiState.giveMaxRatio,
			quantity = uiState.giveQty,
			instantReady = true,
		})
	end).LayoutOrder = nextOrder()
end

-- ============================================================================
-- TAB 3: SEMI-RNG & GLOBAL RATES (Rarity %, Mutation %, Size %, Pity)
-- ============================================================================
local function buildRatesTab()
	local isOwner = (tonumber(adminState.rank) or 0) >= 3
	if not isOwner then
		local warnCard = mkCard(40, content)
		local wl = Instance.new("TextLabel")
		wl.Size = UDim2.fromScale(1, 1)
		wl.BackgroundTransparency = 1
		wl.Text = "🔒 Owner (Rank 3) required to edit Semi-RNG & Spawn Rates."
		wl.TextColor3 = Color3.fromRGB(255, 118, 118)
		wl.Font = Enum.Font.GothamBold
		wl.TextSize = 13
		wl.Parent = warnCard
		return
	end

	-- Top Actions + Global Luck Multipliers
	local topCard = mkCard(nil, content)
	local tv = Instance.new("UIListLayout")
	tv.Padding = UDim.new(0, 6)
	tv.SortOrder = Enum.SortOrder.LayoutOrder
	tv.Parent = topCard

	local topBtns = Instance.new("Frame")
	topBtns.Size = UDim2.new(1, 0, 0, 28)
	topBtns.BackgroundTransparency = 1
	topBtns.LayoutOrder = 1
	topBtns.Parent = topCard
	mkBtn(topBtns, "🔄 Respawn All Biome Crates", C.AccentGreen, UDim2.new(0.49, -3, 1, 0), function()
		fireAdmin("TriggerWaveReset")
	end)
	mkBtn(topBtns, "♻️ Reset All Rates to Default", C.AccentRed, UDim2.new(0.49, 0, 1, 0), function()
		fireAdmin("ResetSpawnRates")
	end).Position = UDim2.fromScale(0.51, 0)

	local luckRow = Instance.new("Frame")
	luckRow.Size = UDim2.new(1, 0, 0, 28)
	luckRow.BackgroundTransparency = 1
	luckRow.LayoutOrder = 2
	luckRow.Parent = topCard
	local rarLuckIn = mkInput(luckRow, tostring((adminState.liveTuners and adminState.liveTuners.rarityLuckMult) or 1), "Crate Luck", UDim2.new(0.24, -4, 1, 0))
	mkBtn(luckRow, "Set Crate Luck x", C.AccentAmber, UDim2.new(0.25, -4, 1, 0), function()
		fireAdmin("SetRarityLuck", { value = tonumber(rarLuckIn.Text) or 1 })
	end).Position = UDim2.fromScale(0.24, 0)
	local mutLuckIn = mkInput(luckRow, tostring((adminState.liveTuners and adminState.liveTuners.mutationLuckMult) or 1), "Mut Luck", UDim2.new(0.24, -4, 1, 0))
	mutLuckIn.Position = UDim2.fromScale(0.51, 0)
	mkBtn(luckRow, "Set Mut Luck x", C.AccentPurple, UDim2.new(0.25, 0, 1, 0), function()
		fireAdmin("SetMutationLuck", { value = tonumber(mutLuckIn.Text) or 1 })
	end).Position = UDim2.fromScale(0.75, 0)

	-- Section A: Crate Rarity Weights (%)
	mkSection("A. Crate Rarity Spawn Rates (% Share & Weight)", content)
	local rOverrides = adminState.rarityWeightOverrides or {}
	local totalRarW = 0
	for _, r in ipairs(GameConfig.RARITY_ORDER) do
		local w = if rOverrides[r] ~= nil then tonumber(rOverrides[r]) or 0 else ((GameConfig.RARITY_WEIGHTS :: any)[r] or 1)
		totalRarW += math.max(0, w)
	end

	local rarWrap = mkCard(nil, content)
	local rwGrid = Instance.new("UIGridLayout")
	rwGrid.CellSize = UDim2.new(0.324, 0, 0, 52)
	rwGrid.CellPadding = UDim2.fromOffset(6, 6)
	rwGrid.Parent = rarWrap

	for i, r in ipairs(GameConfig.RARITY_ORDER) do
		if matchesQuery(r) then
			local defW = (GameConfig.RARITY_WEIGHTS :: any)[r] or 1
			local curW = if rOverrides[r] ~= nil then (tonumber(rOverrides[r]) or defW) else defW
			local pct = if totalRarW > 0 then (curW / totalRarW) * 100 else 0
			local cell = Instance.new("Frame")
			cell.LayoutOrder = i
			cell.BackgroundColor3 = C.InputBg
			cell.Parent = rarWrap
			Instance.new("UICorner", cell).CornerRadius = UDim.new(0, 7)
			addStroke(cell, 1, (GameConfig.RARITY_COLORS :: any)[r] or C.CardStroke)

			local lbl = Instance.new("TextLabel")
			lbl.Size = UDim2.new(1, -8, 0, 18)
			lbl.Position = UDim2.fromOffset(4, 2)
			lbl.BackgroundTransparency = 1
			lbl.Text = string.format("%s (%.3g%%)", r, pct)
			lbl.TextColor3 = (GameConfig.RARITY_COLORS :: any)[r] or C.TextMain
			lbl.Font = Enum.Font.GothamBold
			lbl.TextSize = 10
			lbl.TextXAlignment = Enum.TextXAlignment.Left
			lbl.Parent = cell

			local inBox = mkInput(cell, tostring(curW), "Wt", UDim2.new(0.50, -4, 0, 22))
			inBox.Position = UDim2.fromOffset(4, 24)
			inBox.TextSize = 10
			local setB = mkBtn(cell, "Set", C.AccentBlue, UDim2.new(0.24, -2, 0, 22), function()
				fireAdmin("SetRarityWeight", { rarity = r, weight = tonumber(inBox.Text) })
			end)
			setB.Position = UDim2.new(0.50, 2, 0, 24)
			setB.TextSize = 10
			local clrB = mkBtn(cell, "Def", C.TabIdle, UDim2.new(0.24, -4, 0, 22), function()
				fireAdmin("SetRarityWeight", { rarity = r, weight = -1 })
			end)
			clrB.Position = UDim2.new(0.75, 2, 0, 24)
			clrB.TextSize = 10
		end
	end

	-- Section B: Pet Mutation Weights (%) + Forced Wild Mutation
	mkSection("B. Pet Mutation Roll Rates (%) & Forced Wild Mutation", content)
	local mOverrides = adminState.mutationWeightOverrides or {}
	local totalMutW = 0
	for _, mKey in ipairs(GameConfig.MUTATION_ORDER) do
		local defW = ((GameConfig.MUTATIONS :: any)[mKey] and (GameConfig.MUTATIONS :: any)[mKey].weight) or 0
		local w = if mOverrides[mKey] ~= nil then (tonumber(mOverrides[mKey]) or defW) else defW
		totalMutW += math.max(0, w)
	end

	local mutCard = mkCard(nil, content)
	local mv = Instance.new("UIListLayout")
	mv.Padding = UDim.new(0, 6)
	mv.Parent = mutCard

	local forceItems = { { id = "Random", label = "Forced: Random", color = C.AccentGreen } }
	for _, mKey in ipairs(GameConfig.MUTATION_ORDER) do
		local info = (GameConfig.MUTATIONS :: any)[mKey]
		table.insert(forceItems, { id = mKey, label = mKey, color = if info then info.color else C.AccentPink })
	end
	mkChipRow(mutCard, forceItems, tostring(adminState.forcedWildMutation or "Random"), function(id)
		fireAdmin("SetForcedMutation", { mutation = id })
	end)

	local mutGrid = Instance.new("Frame")
	mutGrid.Size = UDim2.new(1, 0, 0, 0)
	mutGrid.AutomaticSize = Enum.AutomaticSize.Y
	mutGrid.BackgroundTransparency = 1
	mutGrid.Parent = mutCard
	local mg = Instance.new("UIGridLayout")
	mg.CellSize = UDim2.new(0.324, 0, 0, 52)
	mg.CellPadding = UDim2.fromOffset(6, 6)
	mg.Parent = mutGrid

	for i, mKey in ipairs(GameConfig.MUTATION_ORDER) do
		if matchesQuery(mKey) then
			local mInfo = (GameConfig.MUTATIONS :: any)[mKey]
			local defW = if mInfo then mInfo.weight else 1
			local curW = if mOverrides[mKey] ~= nil then (tonumber(mOverrides[mKey]) or defW) else defW
			local pct = if totalMutW > 0 then (curW / totalMutW) * 100 else 0
			local cell = Instance.new("Frame")
			cell.LayoutOrder = i
			cell.BackgroundColor3 = C.InputBg
			cell.Parent = mutGrid
			Instance.new("UICorner", cell).CornerRadius = UDim.new(0, 7)
			addStroke(cell, 1, if mInfo then mInfo.color else C.CardStroke)

			local lbl = Instance.new("TextLabel")
			lbl.Size = UDim2.new(1, -8, 0, 18)
			lbl.Position = UDim2.fromOffset(4, 2)
			lbl.BackgroundTransparency = 1
			lbl.Text = string.format("%s (%.3g%%)", mKey, pct)
			lbl.TextColor3 = if mInfo then mInfo.color else C.TextMain
			lbl.Font = Enum.Font.GothamBold
			lbl.TextSize = 10
			lbl.TextXAlignment = Enum.TextXAlignment.Left
			lbl.Parent = cell

			local inBox = mkInput(cell, tostring(curW), "Wt", UDim2.new(0.50, -4, 0, 22))
			inBox.Position = UDim2.fromOffset(4, 24)
			inBox.TextSize = 10
			local setB = mkBtn(cell, "Set", C.AccentPurple, UDim2.new(0.24, -2, 0, 22), function()
				fireAdmin("SetMutationWeight", { mutation = mKey, weight = tonumber(inBox.Text) })
			end)
			setB.Position = UDim2.new(0.50, 2, 0, 24)
			setB.TextSize = 10
			local clrB = mkBtn(cell, "Def", C.TabIdle, UDim2.new(0.24, -4, 0, 22), function()
				fireAdmin("SetMutationWeight", { mutation = mKey, weight = -1 })
			end)
			clrB.Position = UDim2.new(0.75, 2, 0, 24)
			clrB.TextSize = 10
		end
	end

	-- Section C: Weight / Size Brackets (%) & Semi-RNG Pity
	mkSection("C. Giant Weight Brackets (%) & Semi-RNG Pity Thresholds", content)
	local sOverrides = adminState.sizeBracketOverrides or {}
	local totalSizeW = 0
	for _, sb in ipairs(GameConfig.SIZE_BRACKETS) do
		local w = if sOverrides[sb.name] ~= nil then (tonumber(sOverrides[sb.name]) or sb.weight) else sb.weight
		totalSizeW += math.max(0, w)
	end

	local sizeCard = mkCard(nil, content)
	local sv = Instance.new("UIListLayout")
	sv.Padding = UDim.new(0, 6)
	sv.Parent = sizeCard

	local sbGrid = Instance.new("Frame")
	sbGrid.Size = UDim2.new(1, 0, 0, 0)
	sbGrid.AutomaticSize = Enum.AutomaticSize.Y
	sbGrid.BackgroundTransparency = 1
	sbGrid.Parent = sizeCard
	local sbg = Instance.new("UIGridLayout")
	sbg.CellSize = UDim2.new(0.324, 0, 0, 54)
	sbg.CellPadding = UDim2.fromOffset(6, 6)
	sbg.Parent = sbGrid

	for i, sb in ipairs(GameConfig.SIZE_BRACKETS) do
		local curW = if sOverrides[sb.name] ~= nil then (tonumber(sOverrides[sb.name]) or sb.weight) else sb.weight
		local pct = if totalSizeW > 0 then (curW / totalSizeW) * 100 else 0
		local cell = Instance.new("Frame")
		cell.LayoutOrder = i
		cell.BackgroundColor3 = C.InputBg
		cell.Parent = sbGrid
		Instance.new("UICorner", cell).CornerRadius = UDim.new(0, 7)
		addStroke(cell, 1, C.AccentCyan)

		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.new(1, -8, 0, 18)
		lbl.Position = UDim2.fromOffset(4, 2)
		lbl.BackgroundTransparency = 1
		lbl.Text = string.format("%s %.2g-%.2gx (%.1f%%)", sb.name, sb.minRatio, sb.maxRatio, pct)
		lbl.TextColor3 = Color3.fromRGB(118, 228, 255)
		lbl.Font = Enum.Font.GothamBold
		lbl.TextSize = 10
		lbl.TextXAlignment = Enum.TextXAlignment.Left
		lbl.Parent = cell

		local inBox = mkInput(cell, tostring(curW), "Wt", UDim2.new(0.50, -4, 0, 22))
		inBox.Position = UDim2.fromOffset(4, 26)
		inBox.TextSize = 10
		local setB = mkBtn(cell, "Set", C.AccentCyan, UDim2.new(0.24, -2, 0, 22), function()
			fireAdmin("SetSizeBracketWeight", { bracket = sb.name, weight = tonumber(inBox.Text) })
		end)
		setB.Position = UDim2.new(0.50, 2, 0, 26)
		setB.TextSize = 10
		local clrB = mkBtn(cell, "Def", C.TabIdle, UDim2.new(0.24, -4, 0, 22), function()
			fireAdmin("SetSizeBracketWeight", { bracket = sb.name, weight = -1 })
		end)
		clrB.Position = UDim2.new(0.75, 2, 0, 26)
		clrB.TextSize = 10
	end

	local pity = adminState.semiRngPity or { luckyEvery = 10, ultraEvery = 25 }
	local pityRow = Instance.new("Frame")
	pityRow.Size = UDim2.new(1, 0, 0, 28)
	pityRow.BackgroundTransparency = 1
	pityRow.Parent = sizeCard
	local lBox = mkInput(pityRow, tostring(pity.luckyEvery or 10), "Lucky Every N", UDim2.new(0.28, -4, 1, 0))
	local uBox = mkInput(pityRow, tostring(pity.ultraEvery or 25), "Ultra Every N", UDim2.new(0.28, -4, 1, 0))
	uBox.Position = UDim2.fromScale(0.29, 0)
	mkBtn(pityRow, "Apply Semi-RNG Pity", C.AccentAmber, UDim2.new(0.42, 0, 1, 0), function()
		fireAdmin("SetPityThresholds", {
			luckyEvery = tonumber(lBox.Text) or 10,
			ultraEvery = tonumber(uBox.Text) or 25,
		})
	end).Position = UDim2.fromScale(0.58, 0)

	-- Server-Side Max Pet Size Caps (Crate Hatch + Fuse/Merge) with 1-Click Reset to Default
	local curMaxCrate = tonumber(adminState.maxCrateSize) or 4.80
	local curMaxFuse = tonumber(adminState.maxFuseSize) or 6.00
	local defMaxCrate = tonumber(adminState.defaultMaxCrateSize) or 4.80
	local defMaxFuse = tonumber(adminState.defaultMaxFuseSize) or 6.00
	local capScopeTag = if uiState.scope == "AllServers" then "ALL SERVERS" else "THIS SERVER"
	mkSection("📏 Max Pet Size Caps — Server-Side (" .. capScopeTag .. ")", content)
	local capCard = mkCard(nil, content)
	local capv = Instance.new("UIListLayout")
	capv.Padding = UDim.new(0, 6)
	capv.Parent = capCard

	local capStat = Instance.new("TextLabel")
	capStat.Size = UDim2.new(1, 0, 0, 18)
	capStat.BackgroundTransparency = 1
	capStat.TextXAlignment = Enum.TextXAlignment.Left
	capStat.Font = Enum.Font.GothamBold
	capStat.TextSize = 11
	capStat.TextColor3 = Color3.fromRGB(168, 224, 255)
	capStat.Text = string.format(
		"Active: Crate Max %.2fx • Fuse Max %.2fx   (Default: Crate %.2fx • Fuse %.2fx)",
		curMaxCrate, curMaxFuse, defMaxCrate, defMaxFuse
	)
	capStat.Parent = capCard

	local capRow = Instance.new("Frame")
	capRow.Size = UDim2.new(1, 0, 0, 28)
	capRow.BackgroundTransparency = 1
	capRow.Parent = capCard

	local crateCapIn = mkInput(capRow, string.format("%.2f", curMaxCrate), "Max Crate (x)", UDim2.new(0.24, -4, 1, 0))
	local fuseCapIn = mkInput(capRow, string.format("%.2f", curMaxFuse), "Max Fuse (x)", UDim2.new(0.24, -4, 1, 0))
	fuseCapIn.Position = UDim2.fromScale(0.25, 0)

	local applyCapBtn = mkBtn(capRow, "Apply Caps", C.AccentGreen, UDim2.new(0.24, -4, 1, 0), function()
		fireAdmin("SetMaxPetSizes", {
			maxCrateSize = tonumber(crateCapIn.Text) or curMaxCrate,
			maxFuseSize = tonumber(fuseCapIn.Text) or curMaxFuse,
		})
	end)
	applyCapBtn.Position = UDim2.fromScale(0.50, 0)

	local resetCapBtn = mkBtn(capRow, string.format("🔄 Reset (%.1f/%.1f)", defMaxCrate, defMaxFuse), C.AccentAmber, UDim2.new(0.25, 0, 1, 0), function()
		fireAdmin("ResetMaxPetSizes")
	end)
	resetCapBtn.Position = UDim2.fromScale(0.75, 0)
	resetCapBtn.TextSize = 10
end

-- ============================================================================
-- TAB 4: CATEGORIZED EVENTS & GLOBAL BROADCAST
-- ============================================================================
local liveEventSubLabels: { [string]: { label: TextLabel, def: any } } = {}

local function formatEventSubText(def: any, rem: number?): string
	if rem and rem > 0 then
		return string.format("ACTIVE (%s) • %s", FormatUtil.Time(rem), def.description)
	end
	return string.format("%s (%s)", def.description, FormatUtil.Time(def.durationSeconds or 120))
end

local MEGAPHONE_COLORS: { { name: string, col: Color3, rgb: { number } } } = {
	{ name = "Gold", col = Color3.fromRGB(255, 214, 62), rgb = { 255, 214, 62 } },
	{ name = "Alert Red", col = Color3.fromRGB(255, 78, 86), rgb = { 255, 78, 86 } },
	{ name = "Cyan Info", col = Color3.fromRGB(64, 218, 255), rgb = { 64, 218, 255 } },
	{ name = "Event Green", col = Color3.fromRGB(84, 245, 148), rgb = { 84, 245, 148 } },
}

local function buildEventsTab()
	-- 1. Global Broadcast Megaphone AT TOP (This Server / All Servers + Banner + Chat)
	mkSection("Global Broadcast Megaphone (" .. uiState.scope .. ")", content)
	local bcCard = mkCard(nil, content)
	local bcv = Instance.new("UIListLayout")
	bcv.Padding = UDim.new(0, 6)
	bcv.Parent = bcCard

	local bcRow1 = Instance.new("Frame")
	bcRow1.Size = UDim2.new(1, 0, 0, 30)
	bcRow1.BackgroundTransparency = 1
	bcRow1.Parent = bcCard
	local bcIn = mkInput(bcRow1, uiState.megaphoneText, "Type announcement banner + chat message...", UDim2.new(0.72, -6, 1, 0))
	bcIn:GetPropertyChangedSignal("Text"):Connect(function()
		uiState.megaphoneText = bcIn.Text
	end)
	mkBtn(bcRow1, "Send Broadcast", C.AccentAmber, UDim2.new(0.28, 0, 1, 0), function()
		local msgTxt = string.gsub(bcIn.Text, "^%s*(.-)%s*$", "%1")
		if msgTxt ~= "" then
			local cDef = MEGAPHONE_COLORS[uiState.megaphoneColorIdx] or MEGAPHONE_COLORS[1]
			fireAdmin("Broadcast", {
				message = msgTxt,
				duration = uiState.megaphoneDuration,
				colorRgb = cDef.rgb,
			})
			uiState.megaphoneText = ""
			bcIn.Text = ""
		end
	end).Position = UDim2.fromScale(0.72, 0)

	local bcRow2 = Instance.new("Frame")
	bcRow2.Size = UDim2.new(1, 0, 0, 24)
	bcRow2.BackgroundTransparency = 1
	bcRow2.Parent = bcCard
	local bcl2 = Instance.new("UIListLayout")
	bcl2.FillDirection = Enum.FillDirection.Horizontal
	bcl2.Padding = UDim.new(0, 5)
	bcl2.Parent = bcRow2

	for _, secVal in ipairs({ 5, 8, 15, 25 }) do
		mkBtn(bcRow2, tostring(secVal) .. "s", if uiState.megaphoneDuration == secVal then C.AccentBlue else C.TabIdle, UDim2.fromOffset(42, 24), function()
			uiState.megaphoneDuration = secVal
			renderAdminPanel(true)
		end)
	end
	for idx, cDef in ipairs(MEGAPHONE_COLORS) do
		local sel = (uiState.megaphoneColorIdx == idx)
		local cb = mkBtn(bcRow2, cDef.name, if sel then cDef.col else C.TabIdle, UDim2.fromOffset(78, 24), function()
			uiState.megaphoneColorIdx = idx
			renderAdminPanel(true)
		end)
		if sel then
			cb.TextColor3 = Color3.fromRGB(14, 18, 28)
		end
	end

	-- 2. Admin Abuse Events (Duration, Category Chips, & 2-Column Event Cards)
	mkSection("⚡ Admin Abuse Events (" .. uiState.scope .. ")", content)
	local durCard = mkCard(nil, content)
	local dv = Instance.new("UIListLayout")
	dv.Padding = UDim.new(0, 6)
	dv.Parent = durCard

	local durRow = Instance.new("Frame")
	durRow.Size = UDim2.new(1, 0, 0, 26)
	durRow.BackgroundTransparency = 1
	durRow.Parent = durCard
	local dl = Instance.new("UIListLayout")
	dl.FillDirection = Enum.FillDirection.Horizontal
	dl.Padding = UDim.new(0, 4)
	dl.Parent = durRow

	for _, preset in ipairs({
		{ label = "Def", sec = -1 },
		{ label = "30s", sec = 30 },
		{ label = "1m", sec = 60 },
		{ label = "2m", sec = 120 },
		{ label = "5m", sec = 300 },
		{ label = "10m", sec = 600 },
		{ label = "30m", sec = 1800 },
	}) do
		local isDef = (preset.sec < 0 and uiState.useDefaultEventDuration) or (not uiState.useDefaultEventDuration and uiState.customEventSeconds == preset.sec)
		mkBtn(durRow, preset.label, if isDef then C.AccentBlue else C.TabIdle, UDim2.fromOffset(48, 26), function()
			if preset.sec < 0 then
				uiState.useDefaultEventDuration = true
			else
				uiState.useDefaultEventDuration = false
				uiState.customEventSeconds = preset.sec
			end
			renderAdminPanel(true)
		end)
	end
	local customSecBox = mkInput(durRow, tostring(uiState.customEventSeconds), "Sec", UDim2.fromOffset(58, 26))
	customSecBox.FocusLost:Connect(function()
		local n = tonumber(customSecBox.Text)
		if n and n >= 5 then
			uiState.useDefaultEventDuration = false
			uiState.customEventSeconds = math.floor(n)
		end
	end)
	mkBtn(durRow, "🛑 Stop All", C.AccentRed, UDim2.fromOffset(92, 26), function()
		fireAdmin("StopAllEvents")
	end)

	mkChipRow(durCard, {
		{ id = "All", label = "All Events", color = C.AccentBlue },
		{ id = "Economy", label = "💵 Eco & Speed", color = C.AccentGreen },
		{ id = "Luck", label = "🍀 Luck & Hatch", color = C.AccentPurple },
		{ id = "Chaos", label = "🌪️ World & Chaos", color = C.AccentRed },
	}, uiState.eventCategory, function(id)
		uiState.eventCategory = id
		renderAdminPanel(true)
	end)

	-- 2-Column Event Cards (explicit pixel height so UIGridLayout never collapses inside ScrollingFrame!)
	local gridWrap = Instance.new("Frame")
	gridWrap.Size = UDim2.new(1, 0, 0, 74)
	gridWrap.BackgroundTransparency = 1
	gridWrap.LayoutOrder = nextOrder()
	gridWrap.Parent = content
	local eg = Instance.new("UIGridLayout")
	eg.CellSize = UDim2.new(0.49, 0, 0, 74)
	eg.CellPadding = UDim2.new(0.02, 0, 0, 6)
	eg.Parent = gridWrap

	table.clear(liveEventSubLabels)
	local visibleEventCards = 0
	for _, def in ipairs(adminState.eventsCatalog or {}) do
		local cat = EVENT_CATEGORIES[def.id] or "Chaos"
		if (uiState.eventCategory == "All" or cat == uiState.eventCategory) and matchesQuery(def.shortLabel .. " " .. def.title .. " " .. def.description .. " " .. cat) then
			visibleEventCards += 1
			local rem = adminState.activeEvents and tonumber(adminState.activeEvents[def.id])
			local card = Instance.new("Frame")
			card.BackgroundColor3 = C.CardBg
			card.Parent = gridWrap
			Instance.new("UICorner", card).CornerRadius = UDim.new(0, 8)
			addStroke(card, 1.3, if rem and rem > 0 then Color3.fromRGB(72, 245, 148) else (def.color or C.CardStroke))
			addPad(card, 8, 6)

			local iconStr = tostring(def.icon or "")
			local hasImgIcon = string.sub(iconStr, 1, 13) == "rbxassetid://"
			if hasImgIcon then
				local icImg = Instance.new("ImageLabel")
				icImg.Size = UDim2.fromOffset(16, 16)
				icImg.Position = UDim2.fromOffset(0, 1)
				icImg.BackgroundTransparency = 1
				icImg.Image = iconStr
				icImg.ScaleType = Enum.ScaleType.Fit
				icImg.Parent = card
			end

			local tLbl = Instance.new("TextLabel")
			tLbl.Size = UDim2.new(1, if hasImgIcon then -20 else 0, 0, 18)
			tLbl.Position = UDim2.fromOffset(if hasImgIcon then 20 else 0, 0)
			tLbl.BackgroundTransparency = 1
			tLbl.Text = if hasImgIcon then string.format("%s [%s]", def.shortLabel, cat) else string.format("%s %s [%s]", iconStr, def.shortLabel, cat)
			tLbl.TextColor3 = def.color or C.TextMain
			tLbl.Font = Enum.Font.GothamBold
			tLbl.TextSize = 12
			tLbl.TextXAlignment = Enum.TextXAlignment.Left
			tLbl.TextTruncate = Enum.TextTruncate.AtEnd
			tLbl.Parent = card

			local sLbl = Instance.new("TextLabel")
			sLbl.Size = UDim2.new(1, 0, 0, 16)
			sLbl.Position = UDim2.fromOffset(0, 19)
			sLbl.BackgroundTransparency = 1
			sLbl.Text = formatEventSubText(def, rem)
			sLbl.TextColor3 = if rem and rem > 0 then Color3.fromRGB(118, 255, 164) else C.TextMuted
			sLbl.Font = Enum.Font.Gotham
			sLbl.TextSize = 10
			sLbl.TextXAlignment = Enum.TextXAlignment.Left
			sLbl.TextTruncate = Enum.TextTruncate.AtEnd
			sLbl.Parent = card
			liveEventSubLabels[def.id] = { label = sLbl, def = def }

			local btnRow = Instance.new("Frame")
			btnRow.Size = UDim2.new(1, 0, 0, 24)
			btnRow.Position = UDim2.fromOffset(0, 38)
			btnRow.BackgroundTransparency = 1
			btnRow.Parent = card
			mkBtn(btnRow, if rem and rem > 0 then "+Extend" else "▶ Trigger", C.AccentGreen, UDim2.new(0.58, -4, 1, 0), function()
				local d = if uiState.useDefaultEventDuration then def.durationSeconds else math.max(5, tonumber(customSecBox.Text) or uiState.customEventSeconds)
				fireAdmin("TriggerEvent", { eventId = def.id, durationSeconds = d, mode = if rem and rem > 0 then "extend" else "start" })
			end)
			mkBtn(btnRow, "Stop", if rem and rem > 0 then C.AccentRed else C.TabIdle, UDim2.new(0.42, 0, 1, 0), function()
				fireAdmin("StopEvent", { eventId = def.id })
			end).Position = UDim2.fromScale(0.58, 0)
		end
	end
	local eventRows = math.max(1, math.ceil(visibleEventCards / 2))
	gridWrap.Size = UDim2.new(1, 0, 0, eventRows * 74 + math.max(0, eventRows - 1) * 6)

	-- 2. Live Weather / Sky Atmosphere Event (Owner Rank 3)
	local curWeather = tostring(adminState.activeWeather or "Clear")
	local curWeatherRem = tonumber(adminState.activeWeatherRemaining) or 0
	local serverWeatherCfg = if type(adminState.weatherConfig) == "table" then adminState.weatherConfig else {}
	local defaultWeatherCfg = if type(adminState.defaultWeatherConfig) == "table"
		then adminState.defaultWeatherConfig
		else {
			BloodMoon = { cashMult = 2.0, speedMult = 1.0, rarityLuckMult = 1.0, mutationLuckMult = 3.0, sizeMult = 1.0 },
			Aurora = { cashMult = 1.0, speedMult = 1.5, rarityLuckMult = 1.0, mutationLuckMult = 1.0, sizeMult = 1.5 },
			VoidStorm = { cashMult = 1.0, speedMult = 1.0, rarityLuckMult = 2.0, mutationLuckMult = 1.5, sizeMult = 1.0 },
			BlackHole = { cashMult = 2.0, speedMult = 1.0, rarityLuckMult = 2.0, mutationLuckMult = 3.0, sizeMult = 1.0 },
		}

	local function getWeatherCfg(wId: string): { [string]: number }
		local row = serverWeatherCfg[wId]
		if type(row) == "table" then
			return row
		end
		return defaultWeatherCfg[wId] or { cashMult = 1, speedMult = 1, rarityLuckMult = 1, mutationLuckMult = 1, sizeMult = 1 }
	end

	local function formatMultClean(v: number): string
		if math.abs(v - math.round(v)) < 0.005 then
			return tostring(math.round(v))
		end
		local s = string.format("%.2f", v)
		s = string.gsub(s, "0+$", "")
		s = string.gsub(s, "%.$", "")
		return s
	end

	local function formatWeatherShortTag(wId: string): string
		local cfg = getWeatherCfg(wId)
		local tags: { string } = {}
		if (tonumber(cfg.cashMult) or 1) > 1.001 then table.insert(tags, formatMultClean(cfg.cashMult) .. "x$") end
		if (tonumber(cfg.speedMult) or 1) > 1.001 then table.insert(tags, formatMultClean(cfg.speedMult) .. "xSpd") end
		if (tonumber(cfg.rarityLuckMult) or 1) > 1.001 then table.insert(tags, formatMultClean(cfg.rarityLuckMult) .. "xLuck") end
		if (tonumber(cfg.mutationLuckMult) or 1) > 1.001 then table.insert(tags, formatMultClean(cfg.mutationLuckMult) .. "xMut") end
		if (tonumber(cfg.sizeMult) or 1) > 1.001 then table.insert(tags, formatMultClean(cfg.sizeMult) .. "xSize") end
		if #tags == 0 then
			return "Visual"
		end
		return table.concat(tags, "+")
	end

	mkSection(string.format("🌤️ Live Weather & Sky Event (%s) — Active: %s%s", uiState.scope, curWeather, if curWeatherRem > 0 then (" (" .. tostring(curWeatherRem) .. "s)") else ""), content)
	local wCard = mkCard(nil, content)
	local wv = Instance.new("UIListLayout")
	wv.Padding = UDim.new(0, 6)
	wv.Parent = wCard

	local wDurRow = Instance.new("Frame")
	wDurRow.Size = UDim2.new(1, 0, 0, 24)
	wDurRow.BackgroundTransparency = 1
	wDurRow.Parent = wCard
	local wdl = Instance.new("UIListLayout")
	wdl.FillDirection = Enum.FillDirection.Horizontal
	wdl.Padding = UDim.new(0, 5)
	wdl.Parent = wDurRow
	for _, sec in ipairs({ 60, 180, 300, 600 }) do
		local sel = (uiState.weatherDuration == sec)
		mkBtn(wDurRow, tostring(sec) .. "s", if sel then C.AccentCyan else C.TabIdle, UDim2.fromOffset(58, 22), function()
			uiState.weatherDuration = sec
			renderAdminPanel(true)
		end)
	end

	local wGrid = Instance.new("Frame")
	wGrid.Size = UDim2.new(1, 0, 0, 66)
	wGrid.BackgroundTransparency = 1
	wGrid.Parent = wCard
	local wgl = Instance.new("UIGridLayout")
	wgl.CellSize = UDim2.new(0.325, 0, 0, 30)
	wgl.CellPadding = UDim2.new(0.012, 0, 0, 4)
	wgl.Parent = wGrid
	for _, wDef in ipairs({
		{ id = "Clear", label = "☀️ Clear", col = C.TabIdle },
		{ id = "BloodMoon", label = "🩸 BloodMoon (" .. formatWeatherShortTag("BloodMoon") .. ")", col = Color3.fromRGB(185, 34, 48) },
		{ id = "Aurora", label = "🌌 Aurora (" .. formatWeatherShortTag("Aurora") .. ")", col = Color3.fromRGB(28, 156, 146) },
		{ id = "VoidStorm", label = "⛈️ VoidStorm (" .. formatWeatherShortTag("VoidStorm") .. ")", col = Color3.fromRGB(118, 52, 212) },
		{ id = "BlackHole", label = "⚫ BlackHole (" .. formatWeatherShortTag("BlackHole") .. ")", col = Color3.fromRGB(132, 34, 198) },
	}) do
		local isAct = (curWeather == wDef.id)
		local wb = mkBtn(wGrid, (if isAct then "★ " else "") .. wDef.label, wDef.col, UDim2.fromOffset(0, 0), function()
			fireAdmin("SetWeatherEvent", { weatherId = wDef.id, durationSeconds = uiState.weatherDuration })
		end)
		wb.TextSize = 10
	end

	-- Per-Weather Active Buff Settings (select BloodMoon / Aurora / VoidStorm -> toggle & tune active buffs)
	local cfgHeader = Instance.new("TextLabel")
	cfgHeader.Size = UDim2.new(1, 0, 0, 16)
	cfgHeader.BackgroundTransparency = 1
	cfgHeader.Text = "⚙️ WEATHER EVENT BUFF SETTINGS — Pilih event & atur buff aktif:"
	cfgHeader.TextColor3 = C.TextMuted
	cfgHeader.Font = Enum.Font.GothamBold
	cfgHeader.TextSize = 10
	cfgHeader.TextXAlignment = Enum.TextXAlignment.Left
	cfgHeader.Parent = wCard

	local selCfgW = tostring(uiState.selectedWeatherConfigId or "BloodMoon")
	if selCfgW ~= "BloodMoon" and selCfgW ~= "Aurora" and selCfgW ~= "VoidStorm" and selCfgW ~= "BlackHole" then
		selCfgW = "BloodMoon"
	end

	local wSelRow = Instance.new("Frame")
	wSelRow.Size = UDim2.new(1, 0, 0, 26)
	wSelRow.BackgroundTransparency = 1
	wSelRow.Parent = wCard
	local wsl = Instance.new("UIGridLayout")
	wsl.CellSize = UDim2.new(0.242, 0, 0, 24)
	wsl.CellPadding = UDim2.new(0.01, 0, 0, 4)
	wsl.Parent = wSelRow
	local WEATHER_META = {
		BloodMoon = { label = "🩸 BloodMoon", skyNote = "Sky: Sunset Dusk (Crimson) • Fog & Moon", col = Color3.fromRGB(185, 34, 48) },
		Aurora = { label = "🌌 Aurora", skyNote = "Sky: Night Nebula • Borealis Shimmer", col = Color3.fromRGB(28, 156, 146) },
		VoidStorm = { label = "⛈️ VoidStorm", skyNote = "Sky: Stormy Day • Hujan & Petir (Lightning)", col = Color3.fromRGB(118, 52, 212) },
		BlackHole = { label = "⚫ BlackHole", skyNote = "Sky: Cosmic Singularity • PetLab BlackHole VFX", col = Color3.fromRGB(132, 34, 198) },
	}
	for _, wId in ipairs({ "BloodMoon", "Aurora", "VoidStorm", "BlackHole" }) do
		local meta = WEATHER_META[wId]
		local isSel = (selCfgW == wId)
		local sb = mkBtn(wSelRow, (if isSel then "▸ " else "") .. meta.label, if isSel then meta.col else C.TabIdle, UDim2.fromOffset(0, 0), function()
			uiState.selectedWeatherConfigId = wId
			renderAdminPanel(true)
		end)
		sb.TextSize = 11
	end

	local skyHint = Instance.new("TextLabel")
	skyHint.Size = UDim2.new(1, 0, 0, 15)
	skyHint.BackgroundTransparency = 1
	skyHint.Text = string.format("%s  |  Aktif: %s", WEATHER_META[selCfgW].skyNote, formatWeatherShortTag(selCfgW))
	skyHint.TextColor3 = Color3.fromRGB(186, 224, 255)
	skyHint.Font = Enum.Font.Gotham
	skyHint.TextSize = 10
	skyHint.TextXAlignment = Enum.TextXAlignment.Left
	skyHint.Parent = wCard

	local curCfg = getWeatherCfg(selCfgW)
	local defCfg = defaultWeatherCfg[selCfgW] or { cashMult = 2, speedMult = 1.5, rarityLuckMult = 2, mutationLuckMult = 3, sizeMult = 1.5 }
	local WEATHER_BUFF_FIELDS = {
		{ key = "cashMult", label = "💵 Cash Income", fallbackOn = 2.0 },
		{ key = "speedMult", label = "⚡ Training Speed", fallbackOn = 1.5 },
		{ key = "rarityLuckMult", label = "🍀 Crate Luck", fallbackOn = 2.0 },
		{ key = "mutationLuckMult", label = "🌈 Mutation Luck", fallbackOn = 3.0 },
		{ key = "sizeMult", label = "🦕 Giant Pet Size", fallbackOn = 1.5 },
	}

	local cfgBoxes: { [string]: TextBox } = {}
	local function buildWeatherConfigPayload(): { [string]: number }
		local out: { [string]: number } = {}
		for _, bf in ipairs(WEATHER_BUFF_FIELDS) do
			local tb = cfgBoxes[bf.key]
			local parsed = if tb then tonumber(tb.Text) else nil
			local v = parsed or tonumber(curCfg[bf.key]) or 1.0
			if v < 1.0 then
				v = 1.0
			elseif v > 10000.0 then
				v = 10000.0
			end
			out[bf.key] = math.round(v * 100) / 100
		end
		return out
	end

	for _, bf in ipairs(WEATHER_BUFF_FIELDS) do
		local val = tonumber(curCfg[bf.key]) or 1.0
		local isOn = val > 1.001

		local bRow = Instance.new("Frame")
		bRow.Size = UDim2.new(1, 0, 0, 24)
		bRow.BackgroundTransparency = 1
		bRow.Parent = wCard

		local toggleBtn = mkBtn(bRow, if isOn then "ON" else "OFF", if isOn then C.AccentGreen else C.TabIdle, UDim2.fromOffset(48, 22), function()
			local nextCfg = buildWeatherConfigPayload()
			if isOn then
				nextCfg[bf.key] = 1.0
			else
				local defVal = tonumber(defCfg[bf.key]) or bf.fallbackOn
				nextCfg[bf.key] = if defVal > 1.001 then defVal else bf.fallbackOn
			end
			fireAdmin("SetWeatherConfig", { weatherId = selCfgW, config = nextCfg, applyNow = true })
		end)
		toggleBtn.TextSize = 10

		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.new(1, -138, 1, 0)
		lbl.Position = UDim2.fromOffset(54, 0)
		lbl.BackgroundTransparency = 1
		lbl.Text = bf.label
		lbl.TextColor3 = if isOn then C.TextMain else C.TextMuted
		lbl.Font = Enum.Font.GothamBold
		lbl.TextSize = 11
		lbl.TextXAlignment = Enum.TextXAlignment.Left
		lbl.Parent = bRow

		local box = mkInput(bRow, formatMultClean(val), "1.0", UDim2.fromOffset(64, 22))
		box.Position = UDim2.new(1, -80, 0, 1)
		box.TextSize = 11
		cfgBoxes[bf.key] = box

		local xLbl = Instance.new("TextLabel")
		xLbl.Size = UDim2.fromOffset(14, 22)
		xLbl.Position = UDim2.new(1, -14, 0, 1)
		xLbl.BackgroundTransparency = 1
		xLbl.Text = "x"
		xLbl.TextColor3 = C.TextMuted
		xLbl.Font = Enum.Font.GothamBold
		xLbl.TextSize = 11
		xLbl.Parent = bRow
	end

	local cfgActRow = Instance.new("Frame")
	cfgActRow.Size = UDim2.new(1, 0, 0, 26)
	cfgActRow.BackgroundTransparency = 1
	cfgActRow.Parent = wCard
	local cal = Instance.new("UIGridLayout")
	cal.CellSize = UDim2.new(0.49, 0, 0, 24)
	cal.CellPadding = UDim2.new(0.02, 0, 0, 4)
	cal.Parent = cfgActRow
	mkBtn(cfgActRow, "💾 Apply Multipliers", C.AccentCyan, UDim2.fromOffset(0, 0), function()
		fireAdmin("SetWeatherConfig", { weatherId = selCfgW, config = buildWeatherConfigPayload(), applyNow = true })
	end).TextSize = 11
	mkBtn(cfgActRow, "↺ Reset " .. selCfgW, C.AccentGold, UDim2.fromOffset(0, 0), function()
		fireAdmin("SetWeatherConfig", { weatherId = selCfgW, reset = true, applyNow = true })
	end).TextSize = 11

	-- Global Giveaway Drop to ALL Online Players (This Server / All Servers)
	mkSection("🎁 Global Giveaway Drop — Gift EVERYONE (" .. uiState.scope .. ")", content)
	local gvCard = mkCard(nil, content)
	local gvv = Instance.new("UIListLayout")
	gvv.Padding = UDim.new(0, 6)
	gvv.Parent = gvCard

	addChipGrid(gvCard, {
		{ id = "Cash", label = "💵 Cash" },
		{ id = "Speed", label = "⚡ Speed" },
		{ id = "LuckyCage", label = "📦 Legendary" },
		{ id = "MythicCage", label = "🌟 Mythic" },
		{ id = "UltraLuckyCage", label = "🌌 Cosmic" },
		{ id = "PrimordialCage", label = "👑 Primordial" },
		{ id = "CashPotion15m", label = "🧪 2x Cash" },
		{ id = "SpeedPotion15m", label = "🧪 2x Speed" },
		{ id = "RainbowPotion15m", label = "🧪 2x Rainbow" },
	}, uiState.giveawayRewardType, function(id)
		uiState.giveawayRewardType = id
		if id == "Cash" then
			uiState.giveawayAmountText = "1000000"
		elseif id == "Speed" then
			uiState.giveawayAmountText = "50000"
		else
			uiState.giveawayAmountText = "1"
		end
		renderAdminPanel(true)
	end, 5)

	local gvRow = Instance.new("Frame")
	gvRow.Size = UDim2.new(1, 0, 0, 28)
	gvRow.BackgroundTransparency = 1
	gvRow.Parent = gvCard
	local gvAmt = mkInput(gvRow, uiState.giveawayAmountText, "Amount / Qty (1-5 cages)", UDim2.new(0.28, -4, 1, 0))
	gvAmt:GetPropertyChangedSignal("Text"):Connect(function()
		uiState.giveawayAmountText = gvAmt.Text
	end)
	local gvNote = mkInput(gvRow, uiState.giveawayNote, "Optional banner note (e.g. 1K Likes!)", UDim2.new(0.44, -4, 1, 0))
	gvNote.Position = UDim2.fromScale(0.28, 0)
	gvNote:GetPropertyChangedSignal("Text"):Connect(function()
		uiState.giveawayNote = gvNote.Text
	end)
	mkBtn(gvRow, "🎁 Gift All", C.AccentGreen, UDim2.new(0.28, 0, 1, 0), function()
		local rawText = string.gsub(gvAmt.Text, "%s+", "")
		local parsed = FormatUtil.ParseCompactNumber(rawText) or tonumber(string.gsub(rawText, "[^%d%.]", "")) or 1
		fireAdmin("GlobalGiveaway", {
			rewardType = uiState.giveawayRewardType,
			amount = parsed,
			note = gvNote.Text,
		})
	end).Position = UDim2.fromScale(0.72, 0)
end

-- ============================================================================
-- TAB 5: PLAYERS & MODERATION
-- ============================================================================
local function buildModTab()
	addTargetPlayerBar(content)

	mkSection("Teleport, Character & Quick Progression", content)
	local actCard = mkCard(nil, content)
	local av = Instance.new("UIListLayout")
	av.Padding = UDim.new(0, 6)
	av.Parent = actCard

	local g1 = Instance.new("Frame")
	g1.Size = UDim2.new(1, 0, 0, 0)
	g1.AutomaticSize = Enum.AutomaticSize.Y
	g1.BackgroundTransparency = 1
	g1.Parent = actCard
	local gg1 = Instance.new("UIGridLayout")
	gg1.CellSize = UDim2.new(0.242, 0, 0, 28)
	gg1.CellPadding = UDim2.new(0.01, 0, 0, 5)
	gg1.Parent = g1

	local isOwner = ((tonumber(adminState.rank) or 0) >= 3) or (adminState.title == "Owner")
	local quickActs = {
		{ t = "TP to Player", c = C.AccentBlue, a = "TeleportTo" },
		{ t = "Bring Player", c = C.AccentBlue, a = "Bring" },
		{ t = "TP to Plot", c = C.AccentTeal, a = "TeleportToPlot" },
		{ t = "Heal & Unstun", c = C.AccentGreen, a = "HealUnstun" },
		{ t = "Freeze", c = C.AccentCyan, a = "Freeze" },
		{ t = "Unfreeze", c = C.AccentTeal, a = "Unfreeze" },
		{ t = "Kill Player", c = C.AccentRed, a = "Kill" },
	}
	if isOwner then
		table.insert(quickActs, { t = "Unlock All Gear", c = C.AccentAmber, a = "UnlockAll" })
	end
	for _, qa in ipairs(quickActs) do
		mkBtn(g1, qa.t, qa.c, UDim2.fromOffset(0, 0), function()
			fireAdmin(qa.a, { targetUserId = uiState.selectedTargetUserId })
		end)
	end
	local isSpecTarget = (spectatingUserId ~= nil and spectatingUserId == uiState.selectedTargetUserId)
	mkBtn(g1, if isSpecTarget then "Stop Spectate" else "👁️ Spectate", if isSpecTarget then C.AccentAmber else Color3.fromRGB(118, 72, 232), UDim2.fromOffset(0, 0), function()
		if isSpecTarget or spectatingUserId ~= nil then
			stopSpectate()
		else
			startSpectate(uiState.selectedTargetUserId)
		end
		renderAdminPanel(true)
	end)

	-- Zone Teleport Row
	local zRow = Instance.new("Frame")
	zRow.Size = UDim2.new(1, 0, 0, 26)
	zRow.BackgroundTransparency = 1
	zRow.Parent = actCard
	local zl = Instance.new("UIListLayout")
	zl.FillDirection = Enum.FillDirection.Horizontal
	zl.Padding = UDim.new(0, 5)
	zl.Parent = zRow
	mkBtn(zRow, "TP SafeZone", C.TabIdle, UDim2.fromOffset(92, 26), function()
		fireAdmin("TeleportToZone", { targetUserId = uiState.selectedTargetUserId, zoneId = "SafeZone" })
	end)
	for _, b in ipairs(BiomeConfig) do
		mkBtn(zRow, b.id, b.accentColor, UDim2.fromOffset(102, 26), function()
			fireAdmin("TeleportToZone", { targetUserId = uiState.selectedTargetUserId, zoneId = b.id })
		end)
	end

	-- Economy & Treadmill/Pen Level Inputs (Owner / Superadmin Rank 3 Only)
	if isOwner then
		mkSection("Economy, Rebirth, Treadmill Lv (1-12) & Cage Level (1-18)", content)
		local ecoCard = mkCard(nil, content)
		local ev = Instance.new("UIListLayout")
		ev.Padding = UDim.new(0, 6)
		ev.Parent = ecoCard

		local targetEntry: any = nil
		for _, p in ipairs(adminState.players or {}) do
			if p.userId == uiState.selectedTargetUserId then
				targetEntry = p
				break
			end
		end
		local curCageLv = if targetEntry then (tonumber(targetEntry.penUpgradeLevel) or 1) else 1
		local curCageCap = if targetEntry then (tonumber(targetEntry.penCapacity) or 8) else 8
		local curRoaming = if targetEntry then (tonumber(targetEntry.roamingCount) or 0) else 0
		local curTread = if targetEntry then (tonumber(targetEntry.treadmillLevel) or 1) else 1
		local ecoStatHdr = Instance.new("TextLabel")
		ecoStatHdr.Size = UDim2.new(1, 0, 0, 16)
		ecoStatHdr.BackgroundTransparency = 1
		ecoStatHdr.Text = string.format(
			"Target: %s  |  Cage: Lv.%d (%d/%d Pets)  •  Treadmill: Lv.%d",
			if targetEntry then tostring(targetEntry.name) else tostring(uiState.selectedTargetUserId),
			curCageLv, curRoaming, curCageCap, curTread
		)
		ecoStatHdr.TextColor3 = Color3.fromRGB(168, 224, 255)
		ecoStatHdr.Font = Enum.Font.GothamBold
		ecoStatHdr.TextSize = 11
		ecoStatHdr.TextXAlignment = Enum.TextXAlignment.Left
		ecoStatHdr.Parent = ecoCard

		local function addPairRow(
			stateKey: string,
			placeholder: string,
			labelA: string,
			colA: Color3,
			fnA: (string) -> (),
			labelB: string?,
			colB: Color3?,
			fnB: ((string) -> ())?
		)
			local r = Instance.new("Frame")
			r.Size = UDim2.new(1, 0, 0, 28)
			r.BackgroundTransparency = 1
			r.Parent = ecoCard
			local initVal = tostring((uiState :: any)[stateKey] or "")
			local tb = mkInput(r, initVal, placeholder, UDim2.new(0.42, -4, 1, 0))
			bindPureIntegerInput(tb, function(formatted)
				(uiState :: any)[stateKey] = formatted
			end)
			if labelB and fnB and colB then
				mkBtn(r, labelA, colA, UDim2.new(0.28, -4, 1, 0), function()
					local rawVal = tostring((uiState :: any)[stateKey] or tb.Text)
					fnA(rawVal)
				end).Position = UDim2.fromScale(0.43, 0)
				mkBtn(r, labelB, colB, UDim2.new(0.28, 0, 1, 0), function()
					local rawVal = tostring((uiState :: any)[stateKey] or tb.Text)
					fnB(rawVal)
				end).Position = UDim2.fromScale(0.72, 0)
			else
				mkBtn(r, labelA, colA, UDim2.new(0.57, 0, 1, 0), function()
					local rawVal = tostring((uiState :: any)[stateKey] or tb.Text)
					fnA(rawVal)
				end).Position = UDim2.fromScale(0.43, 0)
			end
		end

		addPairRow("ecoCashText", "Contoh: 1.000.000 atau 50Dd", "+ Give Cash", C.AccentGreen, function(v)
			fireAdmin("GiveCoins", { targetUserId = uiState.selectedTargetUserId, amount = v })
		end, "Set Cash", C.AccentAmber, function(v)
			fireAdmin("SetCoins", { targetUserId = uiState.selectedTargetUserId, amount = v })
		end)
		addPairRow("ecoSpeedText", "Contoh: 100.000", "+ Give Speed", C.AccentBlue, function(v)
			fireAdmin("GiveSpeed", { targetUserId = uiState.selectedTargetUserId, amount = v })
		end, "Set Speed", C.AccentTeal, function(v)
			fireAdmin("SetSpeed", { targetUserId = uiState.selectedTargetUserId, amount = v })
		end)
		addPairRow("ecoLevelText", "Angka (1-25)", "Set Treadmill Lv (1-12)", C.AccentPurple, function(v)
			local n = FormatUtil.ParsePureInteger(v) or 1
			fireAdmin("SetTreadmillLevel", { targetUserId = uiState.selectedTargetUserId, level = n })
		end, "Set Pen Cap (8-25)", C.AccentPink, function(v)
			local n = FormatUtil.ParsePureInteger(v) or 20
			fireAdmin("SetPenCapacity", { targetUserId = uiState.selectedTargetUserId, capacity = n })
		end)
		local treadQuickRow = Instance.new("Frame")
		treadQuickRow.Size = UDim2.new(1, 0, 0, 26)
		treadQuickRow.BackgroundTransparency = 1
		treadQuickRow.Parent = ecoCard
		mkBtn(treadQuickRow, "🔄 Reset Treadmill Lv (→ Lv.1)", C.AccentAmber, UDim2.new(0.49, -3, 1, 0), function()
			fireAdmin("SetTreadmillLevel", { targetUserId = uiState.selectedTargetUserId, level = 1 })
		end)
		mkBtn(treadQuickRow, "🔄 Reset Treadmill Full (Lv.1 + 1x)", C.AccentRed, UDim2.new(0.51, 0, 1, 0), function()
			fireAdmin("ResetTreadmill", { targetUserId = uiState.selectedTargetUserId })
		end).Position = UDim2.fromScale(0.49, 0)
		addPairRow("ecoCageLevelText", "Level (1-18)", "Set Cage Lv (1-18)", Color3.fromRGB(58, 198, 138), function(v)
			local n = FormatUtil.ParsePureInteger(v) or 1
			fireAdmin("SetCageLevel", { targetUserId = uiState.selectedTargetUserId, level = n })
		end, "Reset Cage (Lv.1)", C.AccentAmber, function()
			fireAdmin("SetCageLevel", { targetUserId = uiState.selectedTargetUserId, level = 1 })
		end)
		local cagePresetRow = Instance.new("Frame")
		cagePresetRow.Size = UDim2.new(1, 0, 0, 24)
		cagePresetRow.BackgroundTransparency = 1
		cagePresetRow.Parent = ecoCard
		local cpl = Instance.new("UIGridLayout")
		cpl.CellSize = UDim2.new(0.158, 0, 1, 0)
		cpl.CellPadding = UDim2.new(0.01, 0, 0, 0)
		cpl.Parent = cagePresetRow
		for _, cp in ipairs({
			{ lv = 1, label = "Lv.1 (8)" },
			{ lv = 4, label = "Lv.4 (11)" },
			{ lv = 7, label = "Lv.7 (14)" },
			{ lv = 10, label = "Lv.10 (17)" },
			{ lv = 13, label = "Lv.13 (20)" },
			{ lv = 18, label = "Lv.18 (25)" },
		}) do
			local isCur = (curCageLv == cp.lv)
			local pb = mkBtn(cagePresetRow, cp.label, if isCur then C.AccentCyan else C.TabIdle, UDim2.fromOffset(0, 0), function()
				fireAdmin("SetCageLevel", { targetUserId = uiState.selectedTargetUserId, level = cp.lv })
			end)
			pb.TextSize = 10
		end
		addPairRow("ecoRebirthText", "Contoh: 10", "+ Give Rebirth", C.AccentPink, function(v)
			local n = FormatUtil.ParsePureInteger(v) or 1
			fireAdmin("GiveRebirth", { targetUserId = uiState.selectedTargetUserId, amount = n })
		end, "Set Rebirth", C.AccentAmber, function(v)
			local n = FormatUtil.ParsePureInteger(v) or 0
			fireAdmin("SetRebirth", { targetUserId = uiState.selectedTargetUserId, amount = n })
		end)
	end

	-- Moderation & Owner Tools
	mkSection("Moderation & Owner Controls", content)
	local modCard = mkCard(nil, content)
	local mv = Instance.new("UIListLayout")
	mv.Padding = UDim.new(0, 6)
	mv.Parent = modCard
	local reasonBox = mkInput(modCard, "Admin moderation action", "Ban/Kick Reason", UDim2.new(1, 0, 0, 26))
	local mRow = Instance.new("Frame")
	mRow.Size = UDim2.new(1, 0, 0, 28)
	mRow.BackgroundTransparency = 1
	mRow.Parent = modCard
	local mg = Instance.new("UIGridLayout")
	mg.CellSize = UDim2.new(0.242, 0, 1, 0)
	mg.CellPadding = UDim2.new(0.01, 0, 0, 0)
	mg.Parent = mRow
	mkBtn(mRow, "Kick", C.AccentAmber, UDim2.fromOffset(0, 0), function()
		fireAdmin("Kick", { targetUserId = uiState.selectedTargetUserId, reason = reasonBox.Text })
	end)
	mkBtn(mRow, "TempBan (1h)", C.AccentRed, UDim2.fromOffset(0, 0), function()
		fireAdmin("Ban", { targetUserId = uiState.selectedTargetUserId, durationSeconds = 3600, reason = reasonBox.Text })
	end)
	mkBtn(mRow, "PermBan", Color3.fromRGB(150, 24, 34), UDim2.fromOffset(0, 0), function()
		fireAdmin("Ban", { targetUserId = uiState.selectedTargetUserId, durationSeconds = 0, reason = reasonBox.Text })
	end)
	mkBtn(mRow, "Unban ID", C.AccentGreen, UDim2.fromOffset(0, 0), function()
		fireAdmin("Unban", { targetUserId = uiState.selectedTargetUserId })
	end)

	if (tonumber(adminState.rank) or 0) >= 3 then
		local oRow = Instance.new("Frame")
		oRow.Size = UDim2.new(1, 0, 0, 28)
		oRow.BackgroundTransparency = 1
		oRow.Parent = modCard
		local og = Instance.new("UIGridLayout")
		og.CellSize = UDim2.new(0.242, 0, 1, 0)
		og.CellPadding = UDim2.new(0.01, 0, 0, 0)
		og.Parent = oRow
		mkBtn(oRow, "Grant Admin", C.AccentPink, UDim2.fromOffset(0, 0), function()
			fireAdmin("GrantTitle", { targetUserId = uiState.selectedTargetUserId, title = "Admin" })
		end)
		mkBtn(oRow, "Grant Owner", C.AccentAmber, UDim2.fromOffset(0, 0), function()
			fireAdmin("GrantTitle", { targetUserId = uiState.selectedTargetUserId, title = "Owner" })
		end)
		mkBtn(oRow, "Revoke Title", C.TabIdle, UDim2.fromOffset(0, 0), function()
			fireAdmin("RevokeTitle", { targetUserId = uiState.selectedTargetUserId })
		end)
		mkBtn(oRow, "⚠️ Wipe Data", C.AccentRed, UDim2.fromOffset(0, 0), function()
			fireAdmin("ResetPlayerData", { targetUserId = uiState.selectedTargetUserId })
		end)

		-- Backup Snapshot, Restore & Force Unequip All Pets
		local snapTarget: any = nil
		for _, p in ipairs(adminState.players or {}) do
			if p.userId == uiState.selectedTargetUserId then
				snapTarget = p
				break
			end
		end
		local hasSnap = (snapTarget ~= nil and snapTarget.hasSnapshot == true)
		local snapRow = Instance.new("Frame")
		snapRow.Size = UDim2.new(1, 0, 0, 28)
		snapRow.BackgroundTransparency = 1
		snapRow.Parent = modCard
		local sg = Instance.new("UIGridLayout")
		sg.CellSize = UDim2.new(0.326, 0, 1, 0)
		sg.CellPadding = UDim2.new(0.01, 0, 0, 0)
		sg.Parent = snapRow
		mkBtn(snapRow, "💾 Save Snapshot", C.AccentCyan, UDim2.fromOffset(0, 0), function()
			fireAdmin("SaveProfileSnapshot", { targetUserId = uiState.selectedTargetUserId })
		end)
		mkBtn(snapRow, if hasSnap then "♻️ Restore Snapshot" else "♻️ Restore (None)", if hasSnap then C.AccentGreen else C.TabIdle, UDim2.fromOffset(0, 0), function()
			fireAdmin("RestoreProfileSnapshot", { targetUserId = uiState.selectedTargetUserId })
		end)
		mkBtn(snapRow, "📤 Unequip All Pets", C.AccentAmber, UDim2.fromOffset(0, 0), function()
			fireAdmin("ForceUnequipAllPets", { targetUserId = uiState.selectedTargetUserId })
		end)

		-- Targeted Personal Potions & Lucky Cage Pity Booster
		mkSection("🧪 Give Personal Boost & Lucky Pity (Selected Player)", content)
		local boostCard = mkCard(nil, content)
		local bv = Instance.new("UIListLayout")
		bv.Padding = UDim.new(0, 6)
		bv.Parent = boostCard

		local bRow1 = Instance.new("Frame")
		bRow1.Size = UDim2.new(1, 0, 0, 28)
		bRow1.BackgroundTransparency = 1
		bRow1.Parent = boostCard
		local minsIn = mkInput(bRow1, uiState.boostMinsText, "Minutes (e.g. 30)", UDim2.new(0.22, -4, 1, 0))
		minsIn:GetPropertyChangedSignal("Text"):Connect(function()
			uiState.boostMinsText = minsIn.Text
		end)
		local bBtns = Instance.new("Frame")
		bBtns.Position = UDim2.fromScale(0.23, 0)
		bBtns.Size = UDim2.new(0.77, 0, 1, 0)
		bBtns.BackgroundTransparency = 1
		bBtns.Parent = bRow1
		local bg = Instance.new("UIGridLayout")
		bg.CellSize = UDim2.new(0.326, 0, 1, 0)
		bg.CellPadding = UDim2.new(0.01, 0, 0, 0)
		bg.Parent = bBtns
		for _, bd in ipairs({
			{ key = "Cash2x", label = "💵 +2x Cash", col = C.AccentGreen },
			{ key = "Speed2x", label = "⚡ +2x Speed", col = C.AccentCyan },
			{ key = "RainbowMut", label = "🌈 +Rainbow", col = C.AccentPink },
		}) do
			mkBtn(bBtns, bd.label, bd.col, UDim2.fromOffset(0, 0), function()
				local mins = math.clamp(math.floor(tonumber(uiState.boostMinsText) or 30), 1, 480)
				fireAdmin("GivePlayerBoost", {
					targetUserId = uiState.selectedTargetUserId,
					boostKey = bd.key,
					durationMinutes = mins,
				})
			end)
		end

		local bRow2 = Instance.new("Frame")
		bRow2.Size = UDim2.new(1, 0, 0, 26)
		bRow2.BackgroundTransparency = 1
		bRow2.Parent = boostCard
		local pg = Instance.new("UIGridLayout")
		pg.CellSize = UDim2.new(0.242, 0, 1, 0)
		pg.CellPadding = UDim2.new(0.01, 0, 0, 0)
		pg.Parent = bRow2
		for _, pd in ipairs({
			{ mode = "Lucky", label = "🍀 Fill Lucky Bar", col = C.AccentTeal },
			{ mode = "Ultra", label = "🌟 Fill Ultra Bar", col = Color3.fromRGB(139, 92, 246) },
			{ mode = "GrantLuckyCrate", label = "🎁 +Lucky Crate", col = C.AccentGreen },
			{ mode = "GrantUltraCrate", label = "👑 +Ultra Crate", col = C.AccentAmber },
		}) do
			local pb = mkBtn(bRow2, pd.label, pd.col, UDim2.fromOffset(0, 0), function()
				fireAdmin("SetPlayerPity", {
					targetUserId = uiState.selectedTargetUserId,
					mode = pd.mode,
				})
			end)
			pb.TextSize = 10
		end

		-- Live Server Economy & Anomaly Monitor
		mkSection("📊 Live Economy & Anomaly Monitor (Online Players)", content)
		local monCard = mkCard(nil, content)
		local monv = Instance.new("UIListLayout")
		monv.Padding = UDim.new(0, 4)
		monv.Parent = monCard
		local sortedPlayers = table.clone(adminState.players or {})
		table.sort(sortedPlayers, function(a, b)
			return (tonumber(a.incomePerSec) or 0) > (tonumber(b.incomePerSec) or 0)
		end)
		for _, p in ipairs(sortedPlayers) do
			local row = Instance.new("Frame")
			row.Size = UDim2.new(1, 0, 0, 26)
			row.BackgroundColor3 = C.InputBg
			row.Parent = monCard
			Instance.new("UICorner", row).CornerRadius = UDim.new(0, 6)
			addPad(row, 8, 0)
			local inc = tonumber(p.incomePerSec) or 0
			local cns = tonumber(p.coins) or 0
			local spd = tonumber(p.speedStat) or 0
			local maxSz = tonumber(p.maxPetSize) or 0
			local flagTag = if maxSz >= 10 or spd >= 1e9 then " ⚠️" else ""
			local lbl = Instance.new("TextLabel")
			lbl.Size = UDim2.new(1, -124, 1, 0)
			lbl.BackgroundTransparency = 1
			lbl.TextXAlignment = Enum.TextXAlignment.Left
			lbl.Font = Enum.Font.GothamBold
			lbl.TextSize = 10
			lbl.TextColor3 = if flagTag ~= "" then C.AccentAmber else C.TextMain
			lbl.TextTruncate = Enum.TextTruncate.AtEnd
			lbl.Text = string.format(
				"%s%s  |  $%s/s  •  $%s  •  Spd %s  •  Max %.1fx",
				tostring(p.name),
				flagTag,
				FormatUtil.Number(inc),
				FormatUtil.Number(cns),
				FormatUtil.Number(spd),
				maxSz
			)
			lbl.Parent = row
			local specBtn = mkBtn(row, "👁️", Color3.fromRGB(118, 72, 232), UDim2.fromOffset(30, 20), function()
				if spectatingUserId == p.userId then
					stopSpectate()
				else
					startSpectate(p.userId)
				end
				renderAdminPanel(true)
			end)
			specBtn.Position = UDim2.new(1, -116, 0.5, -10)
			local selBtn = mkBtn(row, "🔍 Inspect", C.AccentCyan, UDim2.fromOffset(80, 20), function()
				uiState.selectedTargetUserId = p.userId
				fireAdmin("InspectInventory", { targetUserId = p.userId })
				renderAdminPanel(true)
			end)
			selBtn.Position = UDim2.new(1, -82, 0.5, -10)
			selBtn.TextSize = 10
		end
	end

	-- Admin Feature #4: Player Inventory Inspector (View & Delete Specific Pet / Crate by UID)
	mkSection("🔍 Player Inventory Inspector (View & Delete Item)", content)
	local inspCard = mkCard(nil, content)
	local iv = Instance.new("UIListLayout")
	iv.Padding = UDim.new(0, 6)
	iv.Parent = inspCard

	local inspTop = Instance.new("Frame")
	inspTop.Size = UDim2.new(1, 0, 0, 28)
	inspTop.BackgroundTransparency = 1
	inspTop.Parent = inspCard
	mkBtn(inspTop, "🔍 Inspect Selected Player", C.AccentBlue, UDim2.new(0.48, -4, 1, 0), function()
		fireAdmin("InspectInventory", { targetUserId = uiState.selectedTargetUserId })
	end)
	mkBtn(inspTop, "🐾 Pets", if uiState.inspectMode == "Pets" then C.AccentPurple else C.TabIdle, UDim2.new(0.26, -4, 1, 0), function()
		uiState.inspectMode = "Pets"
		renderAdminPanel(true)
	end).Position = UDim2.new(0.48, 2, 0, 0)
	mkBtn(inspTop, "📦 Crates", if uiState.inspectMode == "Crates" then C.AccentTeal else C.TabIdle, UDim2.new(0.26, 0, 1, 0), function()
		uiState.inspectMode = "Crates"
		renderAdminPanel(true)
	end).Position = UDim2.new(0.74, 0, 0, 0)

	if inspectSnapshot and inspectSnapshot.targetUserId == uiState.selectedTargetUserId then
		local sumLbl = Instance.new("TextLabel")
		sumLbl.Size = UDim2.new(1, 0, 0, 18)
		sumLbl.BackgroundTransparency = 1
		sumLbl.TextXAlignment = Enum.TextXAlignment.Left
		sumLbl.Text = string.format(
			"%s  •  Cash: $%s  •  Spd: %s  •  Reb: %d  •  Pets: %d  •  Crates: %d",
			tostring(inspectSnapshot.targetName),
			FormatUtil.Number(tonumber(inspectSnapshot.coins) or 0),
			FormatUtil.Number(tonumber(inspectSnapshot.speedStat) or 0),
			tonumber(inspectSnapshot.rebirths) or 0,
			tonumber(inspectSnapshot.totalPets) or #(inspectSnapshot.pets or {}),
			#(inspectSnapshot.crates or {})
		)
		sumLbl.TextColor3 = Color3.fromRGB(255, 224, 92)
		sumLbl.Font = Enum.Font.GothamBold
		sumLbl.TextSize = 11
		sumLbl.TextTruncate = Enum.TextTruncate.AtEnd
		sumLbl.Parent = inspCard

		local items = if uiState.inspectMode == "Pets" then (inspectSnapshot.pets or {}) else (inspectSnapshot.crates or {})
		if uiState.inspectMode == "Pets" and isOwner then
			local editBar = Instance.new("Frame")
			editBar.Size = UDim2.new(1, 0, 0, 28)
			editBar.BackgroundColor3 = Color3.fromRGB(24, 30, 44)
			editBar.Parent = inspCard
			Instance.new("UICorner", editBar).CornerRadius = UDim.new(0, 6)
			addPad(editBar, 6, 3)
			local ebl = Instance.new("UIListLayout")
			ebl.FillDirection = Enum.FillDirection.Horizontal
			ebl.VerticalAlignment = Enum.VerticalAlignment.Center
			ebl.Padding = UDim.new(0, 6)
			ebl.Parent = editBar

			local tagLbl = Instance.new("TextLabel")
			tagLbl.Size = UDim2.fromOffset(82, 20)
			tagLbl.BackgroundTransparency = 1
			tagLbl.Text = "✏️ Edit Preset:"
			tagLbl.TextColor3 = C.AccentCyan
			tagLbl.Font = Enum.Font.GothamBold
			tagLbl.TextSize = 10
			tagLbl.TextXAlignment = Enum.TextXAlignment.Left
			tagLbl.Parent = editBar

			local wBox = mkInput(editBar, uiState.editPetWeightText, "Size (x)", UDim2.fromOffset(66, 22))
			wBox:GetPropertyChangedSignal("Text"):Connect(function()
				uiState.editPetWeightText = wBox.Text
			end)

			local mutCycle = GameConfig.MUTATION_ORDER
			local mutBtn = mkBtn(editBar, "Mut: " .. tostring(uiState.editPetMut), Color3.fromRGB(139, 92, 246), UDim2.fromOffset(118, 22), function()
				local idx = 1
				for i, mName in ipairs(mutCycle) do
					if mName == uiState.editPetMut then
						idx = (i % #mutCycle) + 1
						break
					end
				end
				uiState.editPetMut = mutCycle[idx]
				renderAdminPanel(true)
			end)
			mutBtn.TextSize = 10

			local tipLbl = Instance.new("TextLabel")
			tipLbl.Size = UDim2.new(1, -284, 1, 0)
			tipLbl.BackgroundTransparency = 1
			tipLbl.Text = "Click ✏️ on any pet row to apply Size + Mutation"
			tipLbl.TextColor3 = C.TextMuted
			tipLbl.Font = Enum.Font.Gotham
			tipLbl.TextSize = 10
			tipLbl.TextXAlignment = Enum.TextXAlignment.Left
			tipLbl.TextTruncate = Enum.TextTruncate.AtEnd
			tipLbl.Parent = editBar
		end
		if #items == 0 then
			local emptyLbl = Instance.new("TextLabel")
			emptyLbl.Size = UDim2.new(1, 0, 0, 22)
			emptyLbl.BackgroundTransparency = 1
			emptyLbl.Text = "No " .. uiState.inspectMode .. " found on this player."
			emptyLbl.TextColor3 = C.TextMuted
			emptyLbl.Font = Enum.Font.Gotham
			emptyLbl.TextSize = 11
			emptyLbl.Parent = inspCard
		else
			local shown = 0
			for _, it in ipairs(items) do
				local descHay = if uiState.inspectMode == "Pets"
					then (tostring(it.speciesName) .. " " .. tostring(it.rarity) .. " " .. tostring(it.mutation) .. " " .. tostring(it.uid))
					else (tostring(it.speciesName) .. " " .. tostring(it.rarity) .. " " .. tostring(it.biomeId) .. " " .. tostring(it.location) .. " " .. tostring(it.uid))
				if matchesQuery(descHay) then
					shown += 1
					if shown > 35 then break end
					local row = Instance.new("Frame")
					row.Size = UDim2.new(1, 0, 0, 28)
					row.BackgroundColor3 = C.InputBg
					row.Parent = inspCard
					Instance.new("UICorner", row).CornerRadius = UDim.new(0, 6)
					addPad(row, 8, 0)

					local rCol: Color3 = (GameConfig.RARITY_COLORS :: any)[it.rarity] or C.TextMain
					local showPetTools = (uiState.inspectMode == "Pets" and isOwner)
					local infoLbl = Instance.new("TextLabel")
					infoLbl.Size = UDim2.new(1, if showPetTools then -218 else -86, 1, 0)
					infoLbl.BackgroundTransparency = 1
					infoLbl.TextXAlignment = Enum.TextXAlignment.Left
					infoLbl.Font = Enum.Font.GothamBold
					infoLbl.TextSize = 11
					infoLbl.TextColor3 = rCol
					infoLbl.TextTruncate = Enum.TextTruncate.AtEnd
					if uiState.inspectMode == "Pets" then
						local mutTag = if it.mutation and it.mutation ~= "None" then ("[" .. it.mutation .. "] ") else ""
						local penTag = if it.isRoaming then " [PEN]" else ""
						infoLbl.Text = string.format(
							"%s%s (%s • %.2fx • $%s/s)%s  #%s",
							mutTag,
							tostring(it.speciesName),
							tostring(it.rarity),
							tonumber(it.sizeRatio) or 1,
							FormatUtil.Number(tonumber(it.income) or 0),
							penTag,
							string.sub(tostring(it.uid), 1, 6)
						)
					else
						infoLbl.Text = string.format(
							"[%s] %s (%s • %s)  #%s",
							tostring(it.rarity),
							tostring(it.speciesName),
							tostring(it.biomeId),
							tostring(it.location),
							string.sub(tostring(it.uid), 1, 6)
						)
					end
					infoLbl.Parent = row

					if showPetTools then
						local editBtn = mkBtn(row, "✏️", C.AccentCyan, UDim2.fromOffset(32, 22), function()
							fireAdmin("EditPlayerPet", {
								targetUserId = inspectSnapshot.targetUserId,
								uid = it.uid,
								sizeRatio = tonumber(uiState.editPetWeightText),
								mutation = uiState.editPetMut,
							})
						end)
						editBtn.Position = UDim2.new(1, -210, 0.5, -11)
						editBtn.TextSize = 11

						local eqBtn = mkBtn(row, if it.isRoaming then "BAG" else "PEN", if it.isRoaming then C.AccentAmber else C.AccentGreen, UDim2.fromOffset(44, 22), function()
							fireAdmin("EditPlayerPet", {
								targetUserId = inspectSnapshot.targetUserId,
								uid = it.uid,
								toggleEquip = true,
							})
						end)
						eqBtn.Position = UDim2.new(1, -174, 0.5, -11)
						eqBtn.TextSize = 10

						local dupBtn = mkBtn(row, "📋", Color3.fromRGB(139, 92, 246), UDim2.fromOffset(32, 22), function()
							fireAdmin("DuplicatePlayerPet", {
								targetUserId = inspectSnapshot.targetUserId,
								uid = it.uid,
							})
						end)
						dupBtn.Position = UDim2.new(1, -126, 0.5, -11)
						dupBtn.TextSize = 11
					end

					local delKind = if uiState.inspectMode == "Pets" then "Pet" else "Crate"
					local delBtn = mkBtn(row, "🗑️ Delete", C.AccentRed, UDim2.fromOffset(74, 22), function()
						fireAdmin("DeletePlayerItem", {
							targetUserId = inspectSnapshot.targetUserId,
							itemKind = delKind,
							uid = it.uid,
						})
					end)
					delBtn.Position = UDim2.new(1, -74, 0.5, -11)
				end
			end
		end
	else
		local hintLbl = Instance.new("TextLabel")
		hintLbl.Size = UDim2.new(1, 0, 0, 20)
		hintLbl.BackgroundTransparency = 1
		hintLbl.Text = "Click 'Inspect Selected Player' to view their Pets & Crates (delete individual UIDs without wiping data)."
		hintLbl.TextColor3 = C.TextMuted
		hintLbl.Font = Enum.Font.Gotham
		hintLbl.TextSize = 11
		hintLbl.TextXAlignment = Enum.TextXAlignment.Left
		hintLbl.Parent = inspCard
	end

	-- Offline Player Lookup & Wipe (Owner Rank 3 Only — reads/resets DataStore by UserId)
	if isOwner then
		mkSection("🔍 Offline Player Lookup & Account Wipe (DataStore by UserId)", content)
		local offCard = mkCard(nil, content)
		local offv = Instance.new("UIListLayout")
		offv.Padding = UDim.new(0, 6)
		offv.Parent = offCard

		local offRow1 = Instance.new("Frame")
		offRow1.Size = UDim2.new(1, 0, 0, 28)
		offRow1.BackgroundTransparency = 1
		offRow1.Parent = offCard
		local offInit = if uiState.offlineUserIdText ~= "" then uiState.offlineUserIdText else tostring(uiState.selectedTargetUserId)
		local offUidIn = mkInput(offRow1, offInit, "Target UserId (online or offline)", UDim2.new(0.46, -4, 1, 0))
		offUidIn:GetPropertyChangedSignal("Text"):Connect(function()
			uiState.offlineUserIdText = offUidIn.Text
		end)
		mkBtn(offRow1, "🔍 Lookup DataStore", C.AccentCyan, UDim2.new(0.54, 0, 1, 0), function()
			local n = tonumber(offUidIn.Text)
			if n and n > 0 then
				fireAdmin("InspectOfflineProfile", { targetUserId = math.floor(n) })
			end
		end).Position = UDim2.fromScale(0.46, 0)

		if inspectSnapshot and inspectSnapshot.isOffline ~= nil then
			local statusLbl = Instance.new("TextLabel")
			statusLbl.Size = UDim2.new(1, 0, 0, 18)
			statusLbl.BackgroundTransparency = 1
			statusLbl.Text = string.format(
				"Role: %s | Crates: %d | Banned: %s%s",
				tostring(inspectSnapshot.roleTitle or "Player"),
				tonumber(inspectSnapshot.totalCrates) or 0,
				if inspectSnapshot.isBanned then "YES" else "NO",
				if inspectSnapshot.isBanned and tostring(inspectSnapshot.banReason or "") ~= "" then (" (" .. tostring(inspectSnapshot.banReason) .. ")") else ""
			)
			statusLbl.TextColor3 = if inspectSnapshot.isBanned then C.AccentRed else C.AccentGreen
			statusLbl.Font = Enum.Font.GothamBold
			statusLbl.TextSize = 11
			statusLbl.TextXAlignment = Enum.TextXAlignment.Left
			statusLbl.Parent = offCard
		end

		local offRow2 = Instance.new("Frame")
		offRow2.Size = UDim2.new(1, 0, 0, 28)
		offRow2.BackgroundTransparency = 1
		offRow2.Parent = offCard
		local nowClk = os.clock()
		local wipeArmed = nowClk < uiState.wipeConfirmUntil
		mkBtn(offRow2, if wipeArmed then "⚠️ CLICK AGAIN TO WIPE" else "🗑️ Wipe Profile Data", if wipeArmed then C.AccentRed else Color3.fromRGB(168, 72, 42), UDim2.new(0.49, -3, 1, 0), function()
			local n = tonumber(offUidIn.Text)
			if not n or n <= 0 then return end
			if os.clock() < uiState.wipeConfirmUntil then
				uiState.wipeConfirmUntil = 0
				fireAdmin("WipeOfflineProfile", { targetUserId = math.floor(n), alsoBan = false })
			else
				uiState.wipeConfirmUntil = os.clock() + 5
			end
			renderAdminPanel(true)
		end)
		local wipeBanArmed = nowClk < uiState.wipeBanConfirmUntil
		mkBtn(offRow2, if wipeBanArmed then "💀 CONFIRM WIPE + BAN" else "💀 Wipe + Perm Ban", if wipeBanArmed then Color3.fromRGB(220, 24, 48) else C.AccentRed, UDim2.new(0.51, 0, 1, 0), function()
			local n = tonumber(offUidIn.Text)
			if not n or n <= 0 then return end
			if os.clock() < uiState.wipeBanConfirmUntil then
				uiState.wipeBanConfirmUntil = 0
				fireAdmin("WipeOfflineProfile", { targetUserId = math.floor(n), alsoBan = true })
			else
				uiState.wipeBanConfirmUntil = os.clock() + 5
			end
			renderAdminPanel(true)
		end).Position = UDim2.fromScale(0.49, 0)
	end
end

-- ============================================================================
-- TAB 6: SELF TOOLS & LIVE SERVER MULTIPLIERS
-- ============================================================================
local function buildToolsTab()
	local isOwner = ((tonumber(adminState.rank) or 0) >= 3) or (adminState.title == "Owner")
	mkSection(if isOwner then "Personal Admin Toggles" else "Patrol & Moderation Tools (Admin)", content)
	local card = mkCard(nil, content)
	local grid = Instance.new("UIGridLayout")
	grid.CellSize = UDim2.new(0.324, 0, 0, 34)
	grid.CellPadding = UDim2.fromOffset(6, 6)
	grid.Parent = card

	local st = adminState.selfTools or {}
	local toolList = {
		{ key = "godMode", label = "God Mode", ownerOnly = false },
		{ key = "superSpeed", label = "Super Speed", ownerOnly = false },
		{ key = "invisible", label = "Invisible", ownerOnly = false },
		{ key = "instantPull", label = "Instant Pull", ownerOnly = true },
		{ key = "instantUnbox", label = "Instant Unbox", ownerOnly = true },
	}
	for _, tDef in ipairs(toolList) do
		if (not tDef.ownerOnly) or isOwner then
			local active = (st[tDef.key] == true)
			mkBtn(card, (if active then "✅ " else "⬜ ") .. tDef.label, if active then C.AccentGreen else C.TabIdle, UDim2.fromOffset(0, 0), function()
				fireAdmin("ToggleSelfTool", { tool = tDef.key })
			end)
		end
	end
	if isOwner then
		mkBtn(card, (if freecamActive then "✅ " else "🎥 ") .. "Owner Freecam", if freecamActive then C.AccentCyan else C.TabIdle, UDim2.fromOffset(0, 0), function()
			toggleFreecam()
			renderAdminPanel(true)
		end)
	end

	if not isOwner then
		return
	end

	mkSection("Live Gameplay Multipliers (" .. uiState.scope .. ")", content)
	local mCard = mkCard(nil, content)
	local mv = Instance.new("UIListLayout")
	mv.Padding = UDim.new(0, 6)
	mv.Parent = mCard
	local lt = adminState.liveTuners or {}

	for _, mDef in ipairs({
		{ key = "cashMult", label = "Cash Multiplier (x)", col = C.AccentGreen },
		{ key = "speedMult", label = "Treadmill Speed Mult (x)", col = C.AccentBlue },
		{ key = "resistanceMult", label = "Crate Resistance Mult (x)", col = C.AccentTeal },
		{ key = "poacherSpeedMult", label = "Poacher Speed Mult (x)", col = C.AccentRed },
	}) do
		local row = Instance.new("Frame")
		row.Size = UDim2.new(1, 0, 0, 28)
		row.BackgroundTransparency = 1
		row.Parent = mCard
		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.new(0.45, 0, 1, 0)
		lbl.BackgroundTransparency = 1
		lbl.Text = mDef.label
		lbl.TextColor3 = C.TextMain
		lbl.Font = Enum.Font.GothamBold
		lbl.TextSize = 12
		lbl.TextXAlignment = Enum.TextXAlignment.Left
		lbl.Parent = row
		local inBox = mkInput(row, tostring(lt[mDef.key] or 1), "1.0", UDim2.new(0.28, -4, 1, 0))
		inBox.Position = UDim2.fromScale(0.46, 0)
		mkBtn(row, "Apply", mDef.col, UDim2.new(0.25, 0, 1, 0), function()
			fireAdmin("SetLiveMultiplier", { key = mDef.key, value = tonumber(inBox.Text) or 1 })
		end).Position = UDim2.fromScale(0.75, 0)
	end

	local poachersOff = (adminState.poachersDisabled == true)
	mkBtn(
		mCard,
		if poachersOff then "❄️ Poachers DISABLED / FROZEN — Click to Re-Enable" else "🚨 Freeze / Disable All Poachers (Safe Mode)",
		if poachersOff then C.AccentCyan else C.AccentRed,
		UDim2.new(1, 0, 0, 28),
		function()
			fireAdmin("SetPoachersDisabled", { disabled = not poachersOff })
		end
	)

	mkBtn(mCard, "Reset Multipliers to 1.0x", C.AccentAmber, UDim2.new(1, 0, 0, 28), function()
		fireAdmin("ResetMultipliers")
	end)
end

-- ============================================================================
-- TAB 7: OWNER GAME PASS MANAGER (Gift Free & Remove — Rank 3 Superadmin Only)
-- ============================================================================
local CORE_PASS_META: { { key: string, icon: string } } = {
	{ key = "VIP", icon = "👑" },
	{ key = "DoubleCash", icon = "💵" },
	{ key = "DoublePull", icon = "🪢" },
	{ key = "DualTowHook", icon = "🪝" },
	{ key = "PersonalLuck", icon = "🍀" },
	{ key = "AutoUnboxCollect", icon = "🤖" },
	{ key = "ExtraZooCapacity", icon = "🐾" },
	{ key = "StealthCloak", icon = "🧥" },
}

local PROMO_REWARD_TYPES = {
	{ id = "Cash", label = "💵 Cash" },
	{ id = "Speed", label = "👟 Speed" },
	{ id = "CustomPet", label = "🐾 Pet" },
	{ id = "CustomCrate", label = "📦 Crate" },
	{ id = "LuckyCage", label = "🍀 Lucky" },
	{ id = "UltraLuckyCage", label = "💎 Ultra" },
	{ id = "MythicCage", label = "🔥 Mythic" },
	{ id = "CashPotion15m", label = "🧪 2x Cash" },
	{ id = "SpeedPotion15m", label = "⚡ 2x Spd" },
	{ id = "RainbowPotion15m", label = "🌈 3x Mut" },
	{ id = "GamePass", label = "👑 Pass" },
}

local function buildGamePassTab()
	local isOwner = ((adminState.rank or 0) >= 3) or (adminState.title == "Owner")
	if not isOwner then
		local lockCard = mkCard(nil, content)
		local lockLbl = Instance.new("TextLabel")
		lockLbl.Size = UDim2.new(1, 0, 0, 32)
		lockLbl.BackgroundTransparency = 1
		lockLbl.Text = "🔒 Owner (Superadmin) access required to Gift/Remove Passes, Gear, or Live Promo Codes."
		lockLbl.TextColor3 = Color3.fromRGB(255, 132, 132)
		lockLbl.Font = Enum.Font.GothamBold
		lockLbl.TextSize = 13
		lockLbl.Parent = lockCard
		return
	end

	-- Owner Sub-Tab Switcher: [🎫 Passes & Gear] | [🗑️ Remove Pass]
	local subBar = Instance.new("Frame")
	subBar.Size = UDim2.new(1, 0, 0, 30)
	subBar.BackgroundTransparency = 1
	subBar.LayoutOrder = nextOrder()
	subBar.Parent = content
	local subBtnW = UDim2.new(0.5, -3, 1, 0)
	mkBtn(subBar, "🎫 Passes & Gear", if uiState.ownerSubTab ~= "RemovePass" then C.AccentAmber else C.TabIdle, subBtnW, function()
		uiState.ownerSubTab = "Passes"
		renderAdminPanel(true)
	end)
	mkBtn(subBar, "🗑️ Remove Pass", if uiState.ownerSubTab == "RemovePass" then C.AccentRed else C.TabIdle, subBtnW, function()
		uiState.ownerSubTab = "RemovePass"
		renderAdminPanel(true)
	end).Position = UDim2.new(0.5, 3, 0, 0)

	if uiState.ownerSubTab == "RemovePass" then
		-- Dedicated Owner-only Remove / Revoke GamePass Manager (Online, Offline DataStore, & Cross-Server)
		mkSection("1. Remove Game Pass — Online Player (Instant)", content)
		addTargetPlayerBar(content)

		local targetRec: any = nil
		for _, p in ipairs(adminState.players or {}) do
			if p.userId == uiState.selectedTargetUserId then
				targetRec = p
				break
			end
		end
		local targetName = if targetRec then targetRec.name else ("UserId #" .. tostring(uiState.selectedTargetUserId) .. " (Offline)")
		local passStates = if targetRec and type(targetRec.passes) == "table" then targetRec.passes else {}

		local activeCount, revokedCount = 0, 0
		for _, meta in ipairs(CORE_PASS_META) do
			local st = passStates[meta.key]
			if st and st.owned == true then
				activeCount += 1
			elseif st and st.source == "Revoked" then
				revokedCount += 1
			end
		end

		local sumCard = mkCard(nil, content)
		local sv = Instance.new("UIListLayout")
		sv.Padding = UDim.new(0, 7)
		sv.SortOrder = Enum.SortOrder.LayoutOrder
		sv.Parent = sumCard

		local sumLbl = Instance.new("TextLabel")
		sumLbl.Size = UDim2.new(1, 0, 0, 18)
		sumLbl.BackgroundTransparency = 1
		sumLbl.TextXAlignment = Enum.TextXAlignment.Left
		sumLbl.Text = string.format("Target: %s   •   Active: %d / %d   •   Revoked: %d", targetName, activeCount, #CORE_PASS_META, revokedCount)
		sumLbl.TextColor3 = Color3.fromRGB(255, 146, 132)
		sumLbl.Font = Enum.Font.GothamBold
		sumLbl.TextSize = 12
		sumLbl.LayoutOrder = 1
		sumLbl.Parent = sumCard

		local bulkRow = Instance.new("Frame")
		bulkRow.Size = UDim2.new(1, 0, 0, 30)
		bulkRow.BackgroundTransparency = 1
		bulkRow.LayoutOrder = 2
		bulkRow.Parent = sumCard

		mkBtn(bulkRow, "🗑️ Remove ALL 8 Passes", C.AccentRed, UDim2.new(0.5, -4, 1, 0), function()
			fireAdmin("RemoveAllGamePasses", { targetUserId = uiState.selectedTargetUserId })
		end)
		mkBtn(bulkRow, "♻️ Restore All Revoked", C.AccentCyan, UDim2.new(0.5, -4, 1, 0), function()
			fireAdmin("RestoreAllGamePasses", { targetUserId = uiState.selectedTargetUserId })
		end).Position = UDim2.new(0.5, 4, 0, 0)

		for _, meta in ipairs(CORE_PASS_META) do
			local def = (MonetizationConfig.GAME_PASSES :: any)[meta.key]
			if def and matchesQuery(meta.key .. " " .. def.name .. " " .. (def.description or "")) then
				local st = passStates[meta.key]
				local isOwned = st and st.owned == true
				local src = if st and type(st.source) == "string" then st.source else "None"
				local isRevoked = (src == "Revoked")

				local rowCard = mkCard(52, content)
				local titleLbl = Instance.new("TextLabel")
				titleLbl.Size = UDim2.new(1, -252, 0, 18)
				titleLbl.Position = UDim2.fromOffset(0, 2)
				titleLbl.BackgroundTransparency = 1
				titleLbl.TextXAlignment = Enum.TextXAlignment.Left
				titleLbl.Text = string.format("%s %s", meta.icon, def.name)
				titleLbl.TextColor3 = if isOwned then Color3.fromRGB(255, 224, 128) elseif isRevoked then Color3.fromRGB(255, 132, 132) else C.TextMuted
				titleLbl.Font = Enum.Font.GothamBold
				titleLbl.TextSize = 12
				titleLbl.TextTruncate = Enum.TextTruncate.AtEnd
				titleLbl.Parent = rowCard

				local descLbl = Instance.new("TextLabel")
				descLbl.Size = UDim2.new(1, -252, 0, 16)
				descLbl.Position = UDim2.fromOffset(0, 20)
				descLbl.BackgroundTransparency = 1
				descLbl.TextXAlignment = Enum.TextXAlignment.Left
				descLbl.Text = tostring(def.description or "")
				descLbl.TextColor3 = C.TextMuted
				descLbl.Font = Enum.Font.Gotham
				descLbl.TextSize = 10
				descLbl.TextTruncate = Enum.TextTruncate.AtEnd
				descLbl.Parent = rowCard

				local pill = Instance.new("TextLabel")
				pill.Size = UDim2.fromOffset(70, 24)
				pill.Position = UDim2.new(1, -246, 0.5, -12)
				pill.Font = Enum.Font.GothamBlack
				pill.TextSize = 10
				pill.TextColor3 = Color3.new(1, 1, 1)
				pill.Parent = rowCard
				Instance.new("UICorner", pill).CornerRadius = UDim.new(0, 6)
				if src == "Gifted" then
					pill.Text = "GIFTED"
					pill.BackgroundColor3 = C.AccentGreen
				elseif src == "Bought" then
					pill.Text = "BOUGHT"
					pill.BackgroundColor3 = C.AccentCyan
				elseif isRevoked then
					pill.Text = "REVOKED"
					pill.BackgroundColor3 = C.AccentRed
				else
					pill.Text = "NONE"
					pill.BackgroundColor3 = C.TabIdle
					pill.TextColor3 = C.TextMuted
				end

				local remBtn = mkBtn(
					rowCard,
					if isOwned then "🗑️ Remove" else "Force Revoke",
					if isOwned then C.AccentRed else Color3.fromRGB(88, 36, 44),
					UDim2.fromOffset(88, 28),
					function()
						fireAdmin("RemoveGamePass", { targetUserId = uiState.selectedTargetUserId, passKey = meta.key })
					end
				)
				remBtn.Position = UDim2.new(1, -170, 0.5, -14)

				local restBtn = mkBtn(
					rowCard,
					"♻️ Restore",
					if isRevoked then C.AccentCyan else C.TabIdle,
					UDim2.fromOffset(76, 28),
					function()
						fireAdmin("RestoreGamePass", { targetUserId = uiState.selectedTargetUserId, passKey = meta.key })
					end
				)
				restBtn.Position = UDim2.new(1, -78, 0.5, -14)
			end
		end

		-- Section 2: Remove / Restore Game Pass by Username or UserId (Works Offline & Cross-Server!)
		mkSection("2. Remove Pass by Username / UserId (Offline & All Servers)", content)
		local offCard = mkCard(nil, content)
		local ov = Instance.new("UIListLayout")
		ov.Padding = UDim.new(0, 7)
		ov.SortOrder = Enum.SortOrder.LayoutOrder
		ov.Parent = offCard

		local offInput = mkInput(offCard, uiState.removePassTargetInput, "Username or UserId (Online / Offline / Other Server)", UDim2.new(1, 0, 0, 28))
		offInput.LayoutOrder = 1
		offInput:GetPropertyChangedSignal("Text"):Connect(function()
			uiState.removePassTargetInput = offInput.Text
		end)

		local remChips: { { id: string, label: string, color: Color3? } } = {
			{ id = "ALL", label = "🔥 ALL 8 PASSES", color = C.AccentRed },
		}
		for _, m in ipairs(CORE_PASS_META) do
			table.insert(remChips, { id = m.key, label = m.icon .. " " .. m.key, color = C.AccentAmber })
		end
		local chipWrap = mkChipRow(offCard, remChips, uiState.removePassSelectedKey, function(id)
			uiState.removePassSelectedKey = id
			renderAdminPanel(true)
		end)
		chipWrap.LayoutOrder = 2

		local offBtnRow = Instance.new("Frame")
		offBtnRow.Size = UDim2.new(1, 0, 0, 30)
		offBtnRow.BackgroundTransparency = 1
		offBtnRow.LayoutOrder = 3
		offBtnRow.Parent = offCard

		mkBtn(offBtnRow, "🗑️ Remove Pass (Offline / Global)", C.AccentRed, UDim2.new(0.5, -4, 1, 0), function()
			local q = string.gsub(uiState.removePassTargetInput, "^%s*(.-)%s*$", "%1")
			if q == "" then return end
			fireAdmin("RemoveGamePassGlobal", { targetQuery = q, passKey = uiState.removePassSelectedKey })
		end)
		mkBtn(offBtnRow, "♻️ Restore Revoked (Offline / Global)", C.AccentCyan, UDim2.new(0.5, -4, 1, 0), function()
			local q = string.gsub(uiState.removePassTargetInput, "^%s*(.-)%s*$", "%1")
			if q == "" then return end
			fireAdmin("RestoreGamePassGlobal", { targetQuery = q, passKey = uiState.removePassSelectedKey })
		end).Position = UDim2.new(0.5, 4, 0, 0)
		return
	end

	mkSection("1. Target Player — Owner Free Gift & Remove Access", content)
	addTargetPlayerBar(content)

	local targetRec: any = nil
	for _, p in ipairs(adminState.players or {}) do
		if p.userId == uiState.selectedTargetUserId then
			targetRec = p
			break
		end
	end
	local targetName = if targetRec then targetRec.name else ("UserId #" .. tostring(uiState.selectedTargetUserId) .. " (Offline)")
	local passStates = if targetRec and type(targetRec.passes) == "table" then targetRec.passes else {}

	local activeCount = 0
	for _, meta in ipairs(CORE_PASS_META) do
		local st = passStates[meta.key]
		if st and st.owned == true then
			activeCount += 1
		end
	end

	-- Bulk Action Summary Card
	local bulkCard = mkCard(nil, content)
	local bv = Instance.new("UIListLayout")
	bv.Padding = UDim.new(0, 7)
	bv.SortOrder = Enum.SortOrder.LayoutOrder
	bv.Parent = bulkCard

	local sumLbl = Instance.new("TextLabel")
	sumLbl.Size = UDim2.new(1, 0, 0, 18)
	sumLbl.BackgroundTransparency = 1
	sumLbl.TextXAlignment = Enum.TextXAlignment.Left
	sumLbl.Text = string.format("Target: %s   •   Active Game Passes: %d / %d", targetName, activeCount, #CORE_PASS_META)
	sumLbl.TextColor3 = Color3.fromRGB(255, 214, 72)
	sumLbl.Font = Enum.Font.GothamBold
	sumLbl.TextSize = 12
	sumLbl.LayoutOrder = 1
	sumLbl.Parent = bulkCard

	local bulkRow = Instance.new("Frame")
	bulkRow.Size = UDim2.new(1, 0, 0, 30)
	bulkRow.BackgroundTransparency = 1
	bulkRow.LayoutOrder = 2
	bulkRow.Parent = bulkCard

	mkBtn(bulkRow, "🎁 Gift ALL 8 Passes (Free)", C.AccentGreen, UDim2.new(0.5, -4, 1, 0), function()
		fireAdmin("GiftAllGamePasses", { targetUserId = uiState.selectedTargetUserId })
	end)
	mkBtn(bulkRow, "🗑️ Remove ALL Passes", C.AccentRed, UDim2.new(0.5, -4, 1, 0), function()
		fireAdmin("RemoveAllGamePasses", { targetUserId = uiState.selectedTargetUserId })
	end).Position = UDim2.new(0.5, 4, 0, 0)

	mkSection("2. Core Game Passes (Gift Free / Remove)", content)

	for _, meta in ipairs(CORE_PASS_META) do
		local def = (MonetizationConfig.GAME_PASSES :: any)[meta.key]
		if def and matchesQuery(meta.key .. " " .. def.name .. " " .. (def.description or "")) then
			local st = passStates[meta.key]
			local isOwned = st and st.owned == true
			local src = if st and type(st.source) == "string" then st.source else "None"

			local rowCard = mkCard(58, content)
			local titleLbl = Instance.new("TextLabel")
			titleLbl.Size = UDim2.new(1, -252, 0, 20)
			titleLbl.Position = UDim2.fromOffset(0, 2)
			titleLbl.BackgroundTransparency = 1
			titleLbl.TextXAlignment = Enum.TextXAlignment.Left
			titleLbl.Text = string.format("%s %s  (%d R$)", meta.icon, def.name, tonumber(def.priceRobux) or 0)
			titleLbl.TextColor3 = if meta.key == "VIP" then Color3.fromRGB(255, 214, 72) else C.TextMain
			titleLbl.Font = Enum.Font.GothamBold
			titleLbl.TextSize = 12
			titleLbl.TextTruncate = Enum.TextTruncate.AtEnd
			titleLbl.Parent = rowCard

			local descLbl = Instance.new("TextLabel")
			descLbl.Size = UDim2.new(1, -252, 0, 18)
			descLbl.Position = UDim2.fromOffset(0, 22)
			descLbl.BackgroundTransparency = 1
			descLbl.TextXAlignment = Enum.TextXAlignment.Left
			descLbl.Text = tostring(def.description or "")
			descLbl.TextColor3 = C.TextMuted
			descLbl.Font = Enum.Font.Gotham
			descLbl.TextSize = 10
			descLbl.TextTruncate = Enum.TextTruncate.AtEnd
			descLbl.Parent = rowCard

			local pill = Instance.new("TextLabel")
			pill.Size = UDim2.fromOffset(72, 24)
			pill.Position = UDim2.new(1, -242, 0.5, -12)
			pill.Font = Enum.Font.GothamBlack
			pill.TextSize = 10
			pill.TextColor3 = Color3.new(1, 1, 1)
			pill.Parent = rowCard
			Instance.new("UICorner", pill).CornerRadius = UDim.new(0, 6)
			if src == "Gifted" then
				pill.Text = "GIFTED"
				pill.BackgroundColor3 = C.AccentGreen
			elseif src == "Bought" then
				pill.Text = "BOUGHT"
				pill.BackgroundColor3 = C.AccentCyan
			elseif src == "Revoked" then
				pill.Text = "REVOKED"
				pill.BackgroundColor3 = C.AccentRed
			else
				pill.Text = "NONE"
				pill.BackgroundColor3 = C.TabIdle
				pill.TextColor3 = C.TextMuted
			end

			local giftBtn = mkBtn(
				rowCard,
				"Gift Free",
				if isOwned then Color3.fromRGB(28, 74, 48) else C.AccentGreen,
				UDim2.fromOffset(78, 28),
				function()
					fireAdmin("GiftGamePass", { targetUserId = uiState.selectedTargetUserId, passKey = meta.key })
				end
			)
			giftBtn.Position = UDim2.new(1, -162, 0.5, -14)

			local remBtn = mkBtn(
				rowCard,
				"Remove",
				if isOwned then C.AccentRed else Color3.fromRGB(72, 34, 42),
				UDim2.fromOffset(74, 28),
				function()
					fireAdmin("RemoveGamePass", { targetUserId = uiState.selectedTargetUserId, passKey = meta.key })
				end
			)
			remBtn.Position = UDim2.new(1, -78, 0.5, -14)
		end
	end

	-- Admin Feature #3A: Treadmill Level & Speed Multiplier Ladder (Lv.1-12 + 1x -> 32x)
	local curLadderTier = if targetRec then (tonumber(targetRec.speedLadderTier) or 0) else 0
	local curTreadLv = if targetRec then (tonumber(targetRec.treadmillLevel) or 1) else 1
	mkSection(string.format("3. Treadmill Reset & Speed Ladder (Lv.%d/12 • Tier %d • %dx)", curTreadLv, curLadderTier, MonetizationConfig.GetSpeedLadderMultiplier(curLadderTier)), content)
	local ladCard = mkCard(nil, content)
	local ladV = Instance.new("UIListLayout")
	ladV.Padding = UDim.new(0, 6)
	ladV.Parent = ladCard

	local ladRow = Instance.new("Frame")
	ladRow.Size = UDim2.new(1, 0, 0, 30)
	ladRow.BackgroundTransparency = 1
	ladRow.Parent = ladCard
	local ladLayout = Instance.new("UIListLayout")
	ladLayout.FillDirection = Enum.FillDirection.Horizontal
	ladLayout.Padding = UDim.new(0, 5)
	ladLayout.Parent = ladRow

	local ladderOptions = {
		{ tier = 0, label = "Reset 1x" },
		{ tier = 1, label = "2x" },
		{ tier = 2, label = "4x" },
		{ tier = 3, label = "6x" },
		{ tier = 4, label = "12x" },
		{ tier = 5, label = "20x" },
		{ tier = 6, label = "32x MAX" },
	}
	for _, opt in ipairs(ladderOptions) do
		local isCur = (curLadderTier == opt.tier)
		mkBtn(ladRow, opt.label, if isCur then C.AccentCyan elseif opt.tier == 0 then C.AccentRed else C.TabIdle, UDim2.new(1 / #ladderOptions, -4, 1, 0), function()
			fireAdmin("SetSpeedLadderTier", { targetUserId = uiState.selectedTargetUserId, tier = opt.tier })
		end)
	end

	local treadResetRow = Instance.new("Frame")
	treadResetRow.Size = UDim2.new(1, 0, 0, 28)
	treadResetRow.BackgroundTransparency = 1
	treadResetRow.Parent = ladCard
	mkBtn(treadResetRow, string.format("🔄 Reset Treadmill Level (Lv.%d → Lv.1)", curTreadLv), if curTreadLv > 1 then C.AccentAmber else C.TabIdle, UDim2.new(0.49, -3, 1, 0), function()
		fireAdmin("SetTreadmillLevel", { targetUserId = uiState.selectedTargetUserId, level = 1 })
	end)
	mkBtn(treadResetRow, "🔄 Reset Treadmill Full (Lv.1 + 1x)", C.AccentRed, UDim2.new(0.51, 0, 1, 0), function()
		fireAdmin("ResetTreadmill", { targetUserId = uiState.selectedTargetUserId })
	end).Position = UDim2.fromScale(0.49, 0)

	-- Admin Feature #3B: Per-Item Gear Manager (Lassos / Trails / Vehicles)
	mkSection("4. Per-Item Gear Manager (Gift / Remove Specific Gear)", content)
	local gearSwitchCard = mkCard(nil, content)
	local gsv = Instance.new("UIListLayout")
	gsv.Padding = UDim.new(0, 6)
	gsv.Parent = gearSwitchCard

	mkChipRow(gearSwitchCard, {
		{ id = "Lasso", label = "🪢 Lassos", color = C.AccentAmber },
		{ id = "Trail", label = "✨ Trails", color = C.AccentCyan },
		{ id = "Vehicle", label = "🚙 Vehicles", color = C.AccentGreen },
	}, uiState.gearCategory, function(id)
		uiState.gearCategory = id
		renderAdminPanel(true)
	end)

	local gearList: { { id: string, name: string, starter: boolean } } = {}
	local ownedMap: { [string]: boolean } = {}
	if uiState.gearCategory == "Lasso" then
		ownedMap = if targetRec and type(targetRec.ownedLassos) == "table" then targetRec.ownedLassos else {}
		for _, l in ipairs(LassoConfig) do
			table.insert(gearList, { id = l.id, name = l.name, starter = (l.id == "RopeLasso") })
		end
	elseif uiState.gearCategory == "Trail" then
		ownedMap = if targetRec and type(targetRec.ownedTrails) == "table" then targetRec.ownedTrails else {}
		for _, t in ipairs(TrailConfig) do
			table.insert(gearList, { id = t.id, name = t.name, starter = (t.id == "BreezeTrail") })
		end
	else
		ownedMap = if targetRec and type(targetRec.ownedVehicles) == "table" then targetRec.ownedVehicles else {}
		for _, v in ipairs(VehicleConfig) do
			table.insert(gearList, { id = v.id, name = v.name, starter = (v.id == "StarterATV") })
		end
	end

	for _, gItem in ipairs(gearList) do
		if matchesQuery(gItem.id .. " " .. gItem.name .. " " .. uiState.gearCategory) then
			local ownsIt = ownedMap[gItem.id] == true
			local gRow = Instance.new("Frame")
			gRow.Size = UDim2.new(1, 0, 0, 28)
			gRow.BackgroundColor3 = C.InputBg
			gRow.Parent = gearSwitchCard
			Instance.new("UICorner", gRow).CornerRadius = UDim.new(0, 6)
			addPad(gRow, 8, 0)

			local gLbl = Instance.new("TextLabel")
			gLbl.Size = UDim2.new(1, -210, 1, 0)
			gLbl.BackgroundTransparency = 1
			gLbl.TextXAlignment = Enum.TextXAlignment.Left
			gLbl.Text = gItem.name .. (if gItem.starter then " (Starter)" else "")
			gLbl.TextColor3 = if ownsIt then Color3.fromRGB(132, 255, 168) else C.TextMain
			gLbl.Font = Enum.Font.GothamBold
			gLbl.TextSize = 11
			gLbl.TextTruncate = Enum.TextTruncate.AtEnd
			gLbl.Parent = gRow

			local gPill = Instance.new("TextLabel")
			gPill.Size = UDim2.fromOffset(58, 20)
			gPill.Position = UDim2.new(1, -206, 0.5, -10)
			gPill.BackgroundColor3 = if ownsIt then C.AccentGreen else C.TabIdle
			gPill.Text = if ownsIt then "OWNED" else "NONE"
			gPill.TextColor3 = if ownsIt then Color3.new(1, 1, 1) else C.TextMuted
			gPill.Font = Enum.Font.GothamBlack
			gPill.TextSize = 9
			gPill.Parent = gRow
			Instance.new("UICorner", gPill).CornerRadius = UDim.new(0, 5)

			mkBtn(gRow, "Gift", if ownsIt then Color3.fromRGB(28, 74, 48) else C.AccentGreen, UDim2.fromOffset(64, 22), function()
				fireAdmin("SetPlayerGear", { targetUserId = uiState.selectedTargetUserId, gearType = uiState.gearCategory, gearId = gItem.id, owned = true })
			end).Position = UDim2.new(1, -140, 0.5, -11)

			mkBtn(gRow, if gItem.starter then "Locked" else "Remove", if ownsIt and not gItem.starter then C.AccentRed else C.TabIdle, UDim2.fromOffset(68, 22), function()
				if not gItem.starter then
					fireAdmin("SetPlayerGear", { targetUserId = uiState.selectedTargetUserId, gearType = uiState.gearCategory, gearId = gItem.id, owned = false })
				end
			end).Position = UDim2.new(1, -70, 0.5, -11)
		end
	end
end

-- ============================================================================
-- TAB 8: OWNER COSMETICS & VFX WARDROBE (Auras, Eye VFX, Custom Color Studio — Rank 3 Only)
-- ============================================================================
local function parseHexToColor3(hexStr: string, fallback: Color3): Color3
	local clean = string.gsub(string.upper(string.gsub(hexStr or "", "%s+", "")), "^#", "")
	if #clean == 6 and string.match(clean, "^[0-9A-F]+$") then
		local r = tonumber(string.sub(clean, 1, 2), 16) or 255
		local g = tonumber(string.sub(clean, 3, 4), 16) or 213
		local b = tonumber(string.sub(clean, 5, 6), 16) or 79
		return Color3.fromRGB(r, g, b)
	end
	return fallback
end

local function rgbToHex(r: number, g: number, b: number): string
	return string.format(
		"#%02X%02X%02X",
		math.clamp(math.round(r), 0, 255),
		math.clamp(math.round(g), 0, 255),
		math.clamp(math.round(b), 0, 255)
	)
end

-- ============================================================================
-- DEDICATED OWNER TAB: PROMO / REDEEM CODES MANAGER
-- ============================================================================
local function buildPromoCodesTab()
	local isOwner = ((adminState.rank or 0) >= 3) or (adminState.title == "Owner")
	if not isOwner then
		local lockCard = mkCard(nil, content)
		local lockLbl = Instance.new("TextLabel")
		lockLbl.Size = UDim2.new(1, 0, 0, 32)
		lockLbl.BackgroundTransparency = 1
		lockLbl.Text = "🔒 Owner (Superadmin) access required to manage Live Promo Codes."
		lockLbl.TextColor3 = Color3.fromRGB(255, 132, 132)
		lockLbl.Font = Enum.Font.GothamBold
		lockLbl.TextSize = 13
		lockLbl.Parent = lockCard
		return
	end

	local codesList = adminState.promoCodes or {}
	local totalRedeems = 0
	local activeLive = 0
	local nowUnix = os.time()
	for _, entry in ipairs(codesList) do
		totalRedeems += math.max(0, math.floor(tonumber(entry.redeemCount) or 0))
		local expired = (tonumber(entry.expiresAt) or 0) > 0 and nowUnix > (tonumber(entry.expiresAt) or 0)
		local maxU = math.max(0, math.floor(tonumber(entry.maxUses) or 0))
		local maxed = maxU > 0 and (tonumber(entry.redeemCount) or 0) >= maxU
		if entry.isBuiltIn ~= true and entry.enabled ~= false and not expired and not maxed then
			activeLive += 1
		end
	end

	local statsCard = mkCard(38, content)
	local statsLbl = Instance.new("TextLabel")
	statsLbl.Size = UDim2.fromScale(1, 1)
	statsLbl.BackgroundTransparency = 1
	statsLbl.TextXAlignment = Enum.TextXAlignment.Left
	statsLbl.Text = string.format(
		"🏷️ Total Codes: %d   •   🟢 Active Live Codes: %d   •   👥 Total All-Time Redemptions: %s",
		#codesList,
		activeLive,
		FormatUtil.Number(totalRedeems)
	)
	statsLbl.TextColor3 = Color3.fromRGB(255, 224, 118)
	statsLbl.Font = Enum.Font.GothamBold
	statsLbl.TextSize = 12
	statsLbl.Parent = statsCard

	mkSection("1. Create or Edit Live Promo Code (All-Server Sync)", content)
	local cCard = mkCard(nil, content)
	local cv = Instance.new("UIListLayout")
	cv.Padding = UDim.new(0, 7)
	cv.SortOrder = Enum.SortOrder.LayoutOrder
	cv.Parent = cCard

	local promoSaveErrLbl = Instance.new("TextLabel")
	promoSaveErrLbl.Size = UDim2.new(1, 0, 0, 16)
	promoSaveErrLbl.BackgroundTransparency = 1
	promoSaveErrLbl.TextXAlignment = Enum.TextXAlignment.Left
	promoSaveErrLbl.Text = ""
	promoSaveErrLbl.TextColor3 = Color3.fromRGB(255, 118, 118)
	promoSaveErrLbl.Font = Enum.Font.GothamBold
	promoSaveErrLbl.TextSize = 11
	promoSaveErrLbl.Visible = false
	promoSaveErrLbl.LayoutOrder = 99
	promoSaveErrLbl.Parent = cCard

	local function submitPromoCode()
		local codeStr = string.gsub(uiState.promoCodeInput, "^%s*(.-)%s*$", "%1")
		local normPreview = string.gsub(string.upper(codeStr), "[^%w_%-]", "")
		if #normPreview < 2 then
			promoSaveErrLbl.Text = "⚠️ Isi Code Name dulu (minimal 2 huruf/angka, contoh: WILD500)!"
			promoSaveErrLbl.Visible = true
			return
		end
		promoSaveErrLbl.Visible = false
		local rawDur = tonumber(uiState.promoHoursText) or 0
		local durHours = if uiState.promoDurUnit == "Mins" and rawDur > 0 then (rawDur / 60) else rawDur
		local customMeta: { [string]: any } = {}
		if uiState.promoRewardType == "Cash" and uiState.promoFlatCash then
			customMeta.flatCash = true
		elseif uiState.promoRewardType == "CustomPet" then
			customMeta.speciesId = uiState.promoPetSpeciesId
			customMeta.mutation = uiState.promoPetMutation
			customMeta.sizeRatio = math.clamp(tonumber(uiState.promoPetSizeText) or 1.0, 0.5, 50.0)
		elseif uiState.promoRewardType == "CustomCrate" then
			customMeta.biomeId = uiState.promoCrateBiome
			customMeta.rarity = uiState.promoCrateRarity
		elseif
			uiState.promoRewardType == "CashPotion15m"
			or uiState.promoRewardType == "SpeedPotion15m"
			or uiState.promoRewardType == "RainbowPotion15m"
		then
			customMeta.boostMinutes = math.clamp(math.floor(tonumber(uiState.promoBoostMinutesText) or 30), 1, 480)
		end
		fireAdmin("CreatePromoCode", {
			code = codeStr,
			rewardType = uiState.promoRewardType,
			amount = tonumber(uiState.promoAmountText) or 1,
			durationHours = durHours,
			maxUses = tonumber(uiState.promoMaxUsesText) or 0,
			passKey = uiState.promoPassKey,
			customMeta = customMeta,
			customDescription = uiState.promoCustomDesc,
		})
		uiState.promoCodeInput = ""
		uiState.promoCustomDesc = ""
		renderAdminPanel(true)
	end

	-- Row 1: Code Name + Random + Immediate SAVE CODE button
	local rCode = Instance.new("Frame")
	rCode.Size = UDim2.new(1, 0, 0, 30)
	rCode.BackgroundTransparency = 1
	rCode.LayoutOrder = 1
	rCode.Parent = cCard
	local codeBox = mkInput(rCode, uiState.promoCodeInput, "Code Name (e.g. 5KLIKES, UPDATE1)", UDim2.new(1, -196, 1, 0))
	codeBox:GetPropertyChangedSignal("Text"):Connect(function()
		uiState.promoCodeInput = codeBox.Text
	end)
	mkBtn(rCode, "🎲", C.AccentPurple, UDim2.fromOffset(36, 30), function()
		local prefixes = { "ZOO", "WILD", "GIANT", "PET", "MEGA", "LUCKY" }
		local pfx = prefixes[math.random(1, #prefixes)]
		uiState.promoCodeInput = string.format("%s%d", pfx, math.random(100, 9999))
		renderAdminPanel(true)
	end).Position = UDim2.new(1, -190, 0, 0)
	mkBtn(rCode, "💾 SAVE CODE", C.AccentGreen, UDim2.fromOffset(148, 30), submitPromoCode).Position = UDim2.new(1, -148, 0, 0)

	-- Row 2: Optional Custom Reward Description
	local descBox = mkInput(cCard, uiState.promoCustomDesc, "Optional Custom Text (kosongkan untuk otomatis, e.g. Special Update Gift!)", UDim2.new(1, 0, 0, 26))
	descBox.LayoutOrder = 2
	descBox:GetPropertyChangedSignal("Text"):Connect(function()
		uiState.promoCustomDesc = descBox.Text
	end)

	-- Row 3: Reward Type Chips
	local rewardRowWrap = mkChipRow(cCard, PROMO_REWARD_TYPES, uiState.promoRewardType, function(id)
		uiState.promoRewardType = id
		if id == "Cash" then
			uiState.promoAmountText = "100000"
		elseif id == "Speed" then
			uiState.promoAmountText = "5000"
		elseif id == "CustomPet" then
			uiState.promoAmountText = "1"
		elseif id == "CustomCrate" then
			uiState.promoAmountText = "1"
		else
			uiState.promoAmountText = "1"
		end
		renderAdminPanel(true)
	end)
	rewardRowWrap.LayoutOrder = 3

	-- Row 4: Dynamic Customization Controls per Reward Type
	if uiState.promoRewardType == "GamePass" then
		local passChips = {}
		for _, m in ipairs(CORE_PASS_META) do
			table.insert(passChips, { id = m.key, label = m.icon .. " " .. m.key, color = C.AccentAmber })
		end
		mkChipRow(cCard, passChips, uiState.promoPassKey, function(id)
			uiState.promoPassKey = id
			renderAdminPanel(true)
		end).LayoutOrder = 4
	elseif uiState.promoRewardType == "Cash" then
		local cashModeRow = Instance.new("Frame")
		cashModeRow.Size = UDim2.new(1, 0, 0, 26)
		cashModeRow.BackgroundTransparency = 1
		cashModeRow.LayoutOrder = 4
		cashModeRow.Parent = cCard
		mkBtn(
			cashModeRow,
			if uiState.promoFlatCash then "💵 Cash Mode: EXACT FLAT ($ amount tetap)" else "💵 Cash Mode: SCALED (Ikut Rebirth & Pen Lv)",
			if uiState.promoFlatCash then C.AccentAmber else C.AccentTeal,
			UDim2.new(0.62, -4, 1, 0),
			function()
				uiState.promoFlatCash = not uiState.promoFlatCash
				renderAdminPanel(true)
			end
		)
		local pLay = Instance.new("Frame")
		pLay.Size = UDim2.new(0.38, 0, 1, 0)
		pLay.Position = UDim2.fromScale(0.62, 0)
		pLay.BackgroundTransparency = 1
		pLay.Parent = cashModeRow
		local cashGrid = Instance.new("UIListLayout")
		cashGrid.FillDirection = Enum.FillDirection.Horizontal
		cashGrid.Padding = UDim.new(0, 4)
		cashGrid.Parent = pLay
		for _, cp in ipairs({
			{ l = "50K", v = "50000" },
			{ l = "1M", v = "1000000" },
			{ l = "50M", v = "50000000" },
		}) do
			mkBtn(pLay, cp.l, if uiState.promoAmountText == cp.v then C.AccentBlue else C.TabIdle, UDim2.new(1 / 3, -3, 1, 0), function()
				uiState.promoAmountText = cp.v
				renderAdminPanel(true)
			end)
		end
	elseif uiState.promoRewardType == "CustomPet" then
		local rarItems = {}
		for _, r in ipairs(GameConfig.RARITY_ORDER) do
			table.insert(rarItems, { id = r, label = r, color = (GameConfig.RARITY_COLORS :: any)[r] })
		end
		mkChipRow(cCard, rarItems, uiState.promoPetRarity, function(id)
			uiState.promoPetRarity = id
			for _, sp in ipairs(AnimalConfig.ALL) do
				if sp.rarity == id then
					uiState.promoPetSpeciesId = sp.id
					break
				end
			end
			renderAdminPanel(true)
		end).LayoutOrder = 4

		local petSpecScroll = Instance.new("ScrollingFrame")
		petSpecScroll.Size = UDim2.new(1, 0, 0, 74)
		petSpecScroll.BackgroundColor3 = C.InputBg
		petSpecScroll.BorderSizePixel = 0
		petSpecScroll.ScrollBarThickness = 5
		petSpecScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
		petSpecScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
		petSpecScroll.LayoutOrder = 5
		petSpecScroll.Parent = cCard
		Instance.new("UICorner", petSpecScroll).CornerRadius = UDim.new(0, 7)
		addPad(petSpecScroll, 5, 5)
		local psg = Instance.new("UIGridLayout")
		psg.CellSize = UDim2.new(0.324, 0, 0, 28)
		psg.CellPadding = UDim2.fromOffset(4, 4)
		psg.Parent = petSpecScroll
		for idx, sp in ipairs(AnimalConfig.ALL) do
			if sp.rarity == uiState.promoPetRarity then
				local isSel = (sp.id == uiState.promoPetSpeciesId)
				local b = mkBtn(petSpecScroll, sp.name, if isSel then C.AccentPink else C.CardBg, UDim2.fromOffset(0, 0), function()
					uiState.promoPetSpeciesId = sp.id
					renderAdminPanel(true)
				end)
				b.LayoutOrder = idx
				b.TextSize = 11
			end
		end

		local mutItems = {}
		for _, mKey in ipairs(GameConfig.MUTATION_ORDER) do
			local info = (GameConfig.MUTATIONS :: any)[mKey]
			table.insert(mutItems, { id = mKey, label = mKey, color = if info then info.color else C.TabIdle })
		end
		mkChipRow(cCard, mutItems, uiState.promoPetMutation, function(id)
			uiState.promoPetMutation = id
			renderAdminPanel(true)
		end).LayoutOrder = 6

		local petSizeRow = Instance.new("Frame")
		petSizeRow.Size = UDim2.new(1, 0, 0, 26)
		petSizeRow.BackgroundTransparency = 1
		petSizeRow.LayoutOrder = 7
		petSizeRow.Parent = cCard
		local psl = Instance.new("TextLabel")
		psl.Size = UDim2.new(0.36, 0, 1, 0)
		psl.BackgroundTransparency = 1
		psl.Text = "Pet Size / Weight Ratio:"
		psl.TextColor3 = C.TextMuted
		psl.Font = Enum.Font.GothamBold
		psl.TextSize = 11
		psl.TextXAlignment = Enum.TextXAlignment.Left
		psl.Parent = petSizeRow
		local pSzBox = mkInput(petSizeRow, uiState.promoPetSizeText, "1.0 - 50.0", UDim2.new(0.24, -4, 1, 0))
		pSzBox.Position = UDim2.fromScale(0.36, 0)
		pSzBox:GetPropertyChangedSignal("Text"):Connect(function()
			uiState.promoPetSizeText = pSzBox.Text
		end)
		for idx, sv in ipairs({ "1.0", "2.5", "5.0", "10.0" }) do
			mkBtn(petSizeRow, sv .. "x", if uiState.promoPetSizeText == sv then C.AccentAmber else C.TabIdle, UDim2.new(0.10, -3, 1, 0), function()
				uiState.promoPetSizeText = sv
				renderAdminPanel(true)
			end).Position = UDim2.fromScale(0.60 + (idx - 1) * 0.10, 0)
		end
	elseif uiState.promoRewardType == "CustomCrate" then
		local bioItems = {}
		for _, b in ipairs(BiomeConfig) do
			table.insert(bioItems, { id = b.id, label = "🗺️ " .. (b.name or b.id), color = C.AccentTeal })
		end
		mkChipRow(cCard, bioItems, uiState.promoCrateBiome, function(id)
			uiState.promoCrateBiome = id
			renderAdminPanel(true)
		end).LayoutOrder = 4
		local rarItems = {}
		for _, r in ipairs(GameConfig.RARITY_ORDER) do
			table.insert(rarItems, { id = r, label = r, color = (GameConfig.RARITY_COLORS :: any)[r] })
		end
		mkChipRow(cCard, rarItems, uiState.promoCrateRarity, function(id)
			uiState.promoCrateRarity = id
			renderAdminPanel(true)
		end).LayoutOrder = 5
	elseif
		uiState.promoRewardType == "CashPotion15m"
		or uiState.promoRewardType == "SpeedPotion15m"
		or uiState.promoRewardType == "RainbowPotion15m"
	then
		local boostRow = Instance.new("Frame")
		boostRow.Size = UDim2.new(1, 0, 0, 26)
		boostRow.BackgroundTransparency = 1
		boostRow.LayoutOrder = 4
		boostRow.Parent = cCard
		local bl = Instance.new("TextLabel")
		bl.Size = UDim2.new(0.35, 0, 1, 0)
		bl.BackgroundTransparency = 1
		bl.Text = "Potion Boost Mins:"
		bl.TextColor3 = C.TextMuted
		bl.Font = Enum.Font.GothamBold
		bl.TextSize = 11
		bl.TextXAlignment = Enum.TextXAlignment.Left
		bl.Parent = boostRow
		local bMinBox = mkInput(boostRow, uiState.promoBoostMinutesText, "Minutes (1-480)", UDim2.new(0.25, -4, 1, 0))
		bMinBox.Position = UDim2.fromScale(0.35, 0)
		bMinBox:GetPropertyChangedSignal("Text"):Connect(function()
			uiState.promoBoostMinutesText = bMinBox.Text
		end)
		for idx, mv in ipairs({ "15", "30", "60", "120" }) do
			mkBtn(boostRow, mv .. "m", if uiState.promoBoostMinutesText == mv then C.AccentPurple else C.TabIdle, UDim2.new(0.10, -3, 1, 0), function()
				uiState.promoBoostMinutesText = mv
				renderAdminPanel(true)
			end).Position = UDim2.fromScale(0.60 + (idx - 1) * 0.10, 0)
		end
	end

	local hdrRow = Instance.new("Frame")
	hdrRow.Size = UDim2.new(1, 0, 0, 14)
	hdrRow.BackgroundTransparency = 1
	hdrRow.LayoutOrder = 8
	hdrRow.Parent = cCard
	local amtLblText = if uiState.promoRewardType == "Cash" or uiState.promoRewardType == "Speed"
		then "Reward Amount"
		elseif uiState.promoRewardType == "CustomPet" then "Pet Qty (1-5)"
		elseif uiState.promoRewardType == "GamePass" then "Qty (Pass=1)"
		else "Reward Qty (1-25)"
	for _, col in ipairs({
		{ txt = amtLblText, x = 0, w = 0.31 },
		{ txt = string.format("Duration (%s, 0=∞)", uiState.promoDurUnit), x = 0.31, w = 0.36 },
		{ txt = "Max Uses (0=∞)", x = 0.67, w = 0.33 },
	}) do
		local hl = Instance.new("TextLabel")
		hl.Size = UDim2.new(col.w, -4, 1, 0)
		hl.Position = UDim2.fromScale(col.x, 0)
		hl.BackgroundTransparency = 1
		hl.TextXAlignment = Enum.TextXAlignment.Left
		hl.Text = col.txt
		hl.TextColor3 = C.TextMuted
		hl.Font = Enum.Font.GothamBold
		hl.TextSize = 10
		hl.Parent = hdrRow
	end

	local inRow = Instance.new("Frame")
	inRow.Size = UDim2.new(1, 0, 0, 28)
	inRow.BackgroundTransparency = 1
	inRow.LayoutOrder = 9
	inRow.Parent = cCard
	local amtBox = mkInput(inRow, uiState.promoAmountText, "Amount", UDim2.new(0.31, -4, 1, 0))
	amtBox:GetPropertyChangedSignal("Text"):Connect(function()
		uiState.promoAmountText = amtBox.Text
	end)
	local hrsBox = mkInput(inRow, uiState.promoHoursText, "0 = Forever", UDim2.new(0.24, -4, 1, 0))
	hrsBox.Position = UDim2.fromScale(0.31, 0)
	hrsBox:GetPropertyChangedSignal("Text"):Connect(function()
		uiState.promoHoursText = hrsBox.Text
	end)
	mkBtn(inRow, uiState.promoDurUnit, C.AccentBlue, UDim2.new(0.12, -4, 1, 0), function()
		uiState.promoDurUnit = if uiState.promoDurUnit == "Hours" then "Mins" else "Hours"
		renderAdminPanel(true)
	end).Position = UDim2.fromScale(0.55, 0)
	local maxBox = mkInput(inRow, uiState.promoMaxUsesText, "0 = Unlimited", UDim2.new(0.33, 0, 1, 0))
	maxBox.Position = UDim2.fromScale(0.67, 0)
	maxBox:GetPropertyChangedSignal("Text"):Connect(function()
		uiState.promoMaxUsesText = maxBox.Text
	end)

	local presetRow = Instance.new("Frame")
	presetRow.Size = UDim2.new(1, 0, 0, 24)
	presetRow.BackgroundTransparency = 1
	presetRow.LayoutOrder = 10
	presetRow.Parent = cCard
	local prLay = Instance.new("UIListLayout")
	prLay.FillDirection = Enum.FillDirection.Horizontal
	prLay.Padding = UDim.new(0, 5)
	prLay.Parent = presetRow

	for _, dp in ipairs({
		{ lbl = "⏱️ ∞", val = "0" },
		{ lbl = "1", val = "1" },
		{ lbl = "6", val = "6" },
		{ lbl = "24", val = "24" },
		{ lbl = "168", val = "168" },
	}) do
		local isCur = (uiState.promoHoursText == dp.val)
		mkBtn(presetRow, dp.lbl, if isCur then C.AccentBlue else C.TabIdle, UDim2.fromOffset(42, 24), function()
			uiState.promoHoursText = dp.val
			renderAdminPanel(true)
		end)
	end
	for _, mp in ipairs({
		{ lbl = "👥 ∞", val = "0" },
		{ lbl = "50x", val = "50" },
		{ lbl = "100x", val = "100" },
		{ lbl = "500x", val = "500" },
	}) do
		local isCur = (uiState.promoMaxUsesText == mp.val)
		mkBtn(presetRow, mp.lbl, if isCur then C.AccentTeal else C.TabIdle, UDim2.fromOffset(48, 24), function()
			uiState.promoMaxUsesText = mp.val
			renderAdminPanel(true)
		end)
	end

	local pubBtn = mkBtn(cCard, "💾 SAVE & PUBLISH LIVE CODE (ALL SERVERS)", C.AccentGreen, UDim2.new(1, 0, 0, 32), submitPromoCode)
	pubBtn.LayoutOrder = 11

	mkSection("2. Active Live & Built-In Promo Codes (Live Usage Tracker)", content)
	if #codesList == 0 then
		local emptyCard = mkCard(34, content)
		local el = Instance.new("TextLabel")
		el.Size = UDim2.fromScale(1, 1)
		el.BackgroundTransparency = 1
		el.Text = "No promo codes loaded yet."
		el.TextColor3 = C.TextMuted
		el.Font = Enum.Font.Gotham
		el.TextSize = 12
		el.Parent = emptyCard
	else
		for _, entry in ipairs(codesList) do
			if matchesQuery(tostring(entry.code) .. " " .. tostring(entry.description) .. " " .. tostring(entry.rewardType)) then
				local rowCard = mkCard(52, content)
				local isBuiltIn = (entry.isBuiltIn == true)
				local isEnabled = (entry.enabled ~= false)
				local expired = (tonumber(entry.expiresAt) or 0) > 0 and nowUnix > (tonumber(entry.expiresAt) or 0)
				local rCount = math.max(0, math.floor(tonumber(entry.redeemCount) or 0))
				local maxU = math.max(0, math.floor(tonumber(entry.maxUses) or 0))
				local maxed = (maxU > 0) and (rCount >= maxU)

				local statusText = if expired
					then "EXPIRED"
					elseif maxed then "MAXED"
					elseif not isEnabled then "PAUSED"
					elseif isBuiltIn then "BUILT-IN"
					else "ACTIVE"
				local statusColor = if expired or maxed
					then Color3.fromRGB(255, 108, 108)
					elseif not isEnabled then Color3.fromRGB(255, 186, 72)
					elseif isBuiltIn then Color3.fromRGB(132, 198, 255)
					else Color3.fromRGB(102, 245, 148)

				local expText = if (tonumber(entry.expiresAt) or 0) <= 0
					then "Forever"
					elseif expired then "Expired"
					else FormatUtil.Time(math.max(0, (tonumber(entry.expiresAt) or 0) - nowUnix))
				local usageText = if maxU > 0
					then string.format("Used: %s / %s", FormatUtil.Number(rCount), FormatUtil.Number(maxU))
					else string.format("Used: %s (∞)", FormatUtil.Number(rCount))

				local actionW = if isBuiltIn then 90 else 218
				local lbl = Instance.new("TextLabel")
				lbl.Size = UDim2.new(1, -actionW, 0, 20)
				lbl.Position = UDim2.fromOffset(0, 2)
				lbl.BackgroundTransparency = 1
				lbl.TextXAlignment = Enum.TextXAlignment.Left
				lbl.Text = string.format("[%s] • %s  (%s)", tostring(entry.code), tostring(entry.description), statusText)
				lbl.TextColor3 = statusColor
				lbl.Font = Enum.Font.GothamBold
				lbl.TextSize = 12
				lbl.TextTruncate = Enum.TextTruncate.AtEnd
				lbl.Parent = rowCard

				local sub = Instance.new("TextLabel")
				sub.Size = UDim2.new(1, -actionW, 0, 15)
				sub.Position = UDim2.fromOffset(0, 24)
				sub.BackgroundTransparency = 1
				sub.TextXAlignment = Enum.TextXAlignment.Left
				sub.Text = string.format("👥 %s  •  ⏱️ %s  •  By %s", usageText, expText, tostring(entry.createdBy or "Owner"))
				sub.TextColor3 = C.TextMuted
				sub.Font = Enum.Font.Gotham
				sub.TextSize = 11
				sub.TextTruncate = Enum.TextTruncate.AtEnd
				sub.Parent = rowCard

				if not isBuiltIn then
					local editBtn = mkBtn(rowCard, "✏️ Edit", C.AccentBlue, UDim2.fromOffset(62, 28), function()
						uiState.promoCodeInput = tostring(entry.code)
						uiState.promoCustomDesc = tostring(entry.description or "")
						uiState.promoRewardType = tostring(entry.rewardType or "Cash")
						uiState.promoAmountText = tostring(entry.amount or 1)
						uiState.promoDurUnit = "Hours"
						if (tonumber(entry.expiresAt) or 0) > os.time() then
							local remH = math.max(1, math.ceil(((tonumber(entry.expiresAt) or 0) - os.time()) / 3600))
							uiState.promoHoursText = tostring(remH)
						else
							uiState.promoHoursText = "0"
						end
						uiState.promoMaxUsesText = tostring(maxU)
						if type(entry.passKey) == "string" then
							uiState.promoPassKey = entry.passKey
						end
						local meta = if type(entry.customMeta) == "table" then entry.customMeta else nil
						uiState.promoFlatCash = (meta ~= nil and meta.flatCash == true)
						if meta then
							if type(meta.speciesId) == "string" then
								uiState.promoPetSpeciesId = meta.speciesId
								local sp = AnimalConfig.GetById(meta.speciesId)
								if sp then
									uiState.promoPetRarity = sp.rarity
								end
							end
							if type(meta.mutation) == "string" then
								uiState.promoPetMutation = meta.mutation
							end
							if type(meta.sizeRatio) == "number" then
								uiState.promoPetSizeText = tostring(meta.sizeRatio)
							end
							if type(meta.biomeId) == "string" then
								uiState.promoCrateBiome = meta.biomeId
							end
							if type(meta.rarity) == "string" then
								uiState.promoCrateRarity = meta.rarity
							end
							if type(meta.boostMinutes) == "number" then
								uiState.promoBoostMinutesText = tostring(meta.boostMinutes)
							end
						end
						renderAdminPanel(false)
					end)
					editBtn.Position = UDim2.new(1, -210, 0.5, -14)

					local togBtn = mkBtn(
						rowCard,
						if isEnabled then "⏸️ Pause" else "▶️ Resume",
						if isEnabled then C.AccentAmber else C.AccentGreen,
						UDim2.fromOffset(74, 28),
						function()
							fireAdmin("TogglePromoCode", { code = entry.code })
						end
					)
					togBtn.Position = UDim2.new(1, -144, 0.5, -14)

					local delBtn = mkBtn(rowCard, "🗑️ Del", C.AccentRed, UDim2.fromOffset(64, 28), function()
						fireAdmin("DeletePromoCode", { code = entry.code })
					end)
					delBtn.Position = UDim2.new(1, -66, 0.5, -14)
				else
					local tagLbl = Instance.new("TextLabel")
					tagLbl.Size = UDim2.fromOffset(82, 24)
					tagLbl.Position = UDim2.new(1, -82, 0.5, -12)
					tagLbl.BackgroundColor3 = C.TabIdle
					tagLbl.Text = "STARTER"
					tagLbl.TextColor3 = C.TextMuted
					tagLbl.Font = Enum.Font.GothamBold
					tagLbl.TextSize = 10
					tagLbl.Parent = rowCard
					Instance.new("UICorner", tagLbl).CornerRadius = UDim.new(0, 6)
				end
			end
		end
	end
end

local function buildCosmeticsTab()
	local isOwner = ((adminState.rank or 0) >= 3) or (adminState.title == "Owner")
	local isAdminRank = (adminState.rank or 0) >= 2
	if not isOwner then
		if isAdminRank then
			mkSection("🕵️ Admin Undercover Mode (Hide Overhead Title)", content)
			local ucCard = mkCard(nil, content)
			local isHiddenSelf = (localPlayer:GetAttribute("HideOverheadTitle") == true)
			mkBtn(
				ucCard,
				if isHiddenSelf then "👁️ Show My Admin Title Again" else "🕵️ Hide My Admin Title (Nyamar)",
				if isHiddenSelf then C.AccentGreen else C.AccentCyan,
				UDim2.new(1, 0, 0, 32),
				function()
					fireAdmin("ToggleHideTitle", { targetUserId = localPlayer.UserId, hide = not isHiddenSelf })
				end
			)
		end
		local warnCard = mkCard(nil, content)
		local lockLbl = Instance.new("TextLabel")
		lockLbl.Size = UDim2.new(1, 0, 0, 32)
		lockLbl.BackgroundTransparency = 1
		lockLbl.Text = "🔒 Owner (Superadmin) access required to assign Titles, Character VFX & Auras."
		lockLbl.TextColor3 = C.AccentRed
		lockLbl.Font = Enum.Font.GothamBold
		lockLbl.TextSize = 12
		lockLbl.Parent = warnCard
		return
	end

	addTargetPlayerBar(content)

	local targetRec: any = nil
	for _, p in ipairs(adminState.players or {}) do
		if p.userId == uiState.selectedTargetUserId then
			targetRec = p
			break
		end
	end
	local curCos = (targetRec and targetRec.cosmetics) or {
		auraId = "None",
		eyeId = "None",
		colorMode = "Default",
		primaryHex = "#FFD54F",
		secondaryHex = "#FF6B35",
		intensity = 1.0,
	}
	if uiState.cosHexSyncedUid ~= uiState.selectedTargetUserId then
		uiState.cosHexSyncedUid = uiState.selectedTargetUserId
		uiState.cosPrimaryHex = tostring(curCos.primaryHex or "#FFD54F")
		uiState.cosSecondaryHex = tostring(curCos.secondaryHex or "#FF6B35")
	end

	local cat = adminState.cosmeticsCatalog or {}
	local auraList = cat.auras or {
		{ id = "None", name = "Off (No Aura)", icon = "🚫", defaultHex = "#94A3B8", desc = "Disable aura" },
		{ id = "RNG-Aura-02", name = "Celestial Starlight", icon = "✨", defaultHex = "#FFDD54", desc = "Golden starlight" },
		{ id = "RNG-Aura-01", name = "Void Chains", icon = "⛓️", defaultHex = "#D174FF", desc = "Floor rune & chains" },
		{ id = "RNG-Aura-03", name = "Storm Cyclone", icon = "🌪️", defaultHex = "#6EFF54", desc = "Energy vortex" },
		{ id = "Fire-Aura-01", name = "Inferno Body", icon = "🔥", defaultHex = "#FF5015", desc = "Full-body flames" },
		{ id = "Water-Aura-01", name = "Hydro Body", icon = "💧", defaultHex = "#157EFF", desc = "Full-body hydro" },
	}
	local eyeList = cat.eyes or {
		{ id = "None", name = "Off (No Eyes)", icon = "🚫", defaultHex = "#94A3B8" },
		{ id = "Flamming-Eyes-01", name = "Flaming Eyes", icon = "🔥", defaultHex = "#FF2200" },
		{ id = "Glowing-Eyes-01", name = "Glowing Eyes", icon = "👁️", defaultHex = "#FF2A2A" },
	}
	local colorPresets = cat.colorPresets or {
		{ name = "Imperial Gold", primary = "#FFD54F", secondary = "#FF6B35" },
		{ name = "Crimson Flame", primary = "#FF3B30", secondary = "#FF9500" },
		{ name = "Void Amethyst", primary = "#C084FC", secondary = "#6D28D9" },
		{ name = "Cyber Cyan", primary = "#00F5D4", secondary = "#0EA5E9" },
		{ name = "Emerald Storm", primary = "#4ADE80", secondary = "#059669" },
		{ name = "Sakura Rose", primary = "#FF5EA8", secondary = "#F43F5E" },
		{ name = "Pure Angelic", primary = "#FFFFFF", secondary = "#BAE6FD" },
		{ name = "Abyssal Dark", primary = "#312E81", secondary = "#0F172A" },
	}

	local function sendCosmetics(patch: { [string]: any })
		patch.targetUserId = uiState.selectedTargetUserId
		fireAdmin("SetOwnerCosmetics", patch)
	end

	-- Quick Status Banner & Master Off Switch
	local headCard = mkCard(nil, content)
	local hRow = Instance.new("Frame")
	hRow.Size = UDim2.new(1, 0, 0, 28)
	hRow.BackgroundTransparency = 1
	hRow.Parent = headCard
	local hLbl = Instance.new("TextLabel")
	hLbl.Size = UDim2.new(1, -158, 1, 0)
	hLbl.BackgroundTransparency = 1
	hLbl.TextXAlignment = Enum.TextXAlignment.Left
	hLbl.Text = string.format(
		"✨ Active: Aura=%s  •  Eyes=%s  •  Color=%s",
		tostring(curCos.auraId),
		tostring(curCos.eyeId),
		tostring(curCos.colorMode)
	)
	hLbl.TextColor3 = Color3.fromRGB(255, 224, 92)
	hLbl.Font = Enum.Font.GothamBold
	hLbl.TextSize = 11
	hLbl.TextTruncate = Enum.TextTruncate.AtEnd
	hLbl.Parent = hRow
	mkBtn(hRow, "🚫 Disable All VFX", C.AccentRed, UDim2.fromOffset(152, 26), function()
		sendCosmetics({ disableAll = true })
	end).Position = UDim2.new(1, -152, 0.5, -13)

	-- Section 0: Animated Overhead Titles & Undercover Mode (Owner Variants, Admin, Alpha Tester, Streamer, Content Creator)
	local curTitleId = if targetRec and type(targetRec.customTitle) == "string" and targetRec.customTitle ~= "" then tostring(targetRec.customTitle) else "Default"
	local curTitleHidden = (targetRec ~= nil and targetRec.hideTitle == true)
	mkSection("👑 Overhead Titles & Undercover (Nyamar — Saved Automatically)", content)
	local titleCard = mkCard(nil, content)
	local tv = Instance.new("UIListLayout")
	tv.Padding = UDim.new(0, 6)
	tv.Parent = titleCard

	local tStatLbl = Instance.new("TextLabel")
	tStatLbl.Size = UDim2.new(1, 0, 0, 18)
	tStatLbl.BackgroundTransparency = 1
	tStatLbl.TextXAlignment = Enum.TextXAlignment.Left
	tStatLbl.Text = string.format(
		"Target: %s  |  Title: %s  •  Visibility: %s",
		if targetRec then tostring(targetRec.name) else tostring(uiState.selectedTargetUserId),
		curTitleId,
		if curTitleHidden then "🕵️ HIDDEN (Undercover)" else "👁️ VISIBLE"
	)
	tStatLbl.TextColor3 = if curTitleHidden then C.AccentCyan else Color3.fromRGB(255, 224, 92)
	tStatLbl.Font = Enum.Font.GothamBold
	tStatLbl.TextSize = 11
	tStatLbl.Parent = titleCard

	-- Undercover Hide / Remove Row
	local tCtrlRow = Instance.new("Frame")
	tCtrlRow.Size = UDim2.new(1, 0, 0, 28)
	tCtrlRow.BackgroundTransparency = 1
	tCtrlRow.Parent = titleCard
	local tcg = Instance.new("UIGridLayout")
	tcg.CellSize = UDim2.new(0.494, 0, 1, 0)
	tcg.CellPadding = UDim2.new(0.012, 0, 0, 0)
	tcg.Parent = tCtrlRow
	mkBtn(
		tCtrlRow,
		if curTitleHidden then "👁️ Show Title (Exit Undercover)" else "🕵️ Hide Title (Mode Nyamar)",
		if curTitleHidden then C.AccentGreen else C.AccentCyan,
		UDim2.fromOffset(0, 0),
		function()
			fireAdmin("ToggleHideTitle", { targetUserId = uiState.selectedTargetUserId, hide = not curTitleHidden })
		end
	)
	mkBtn(tCtrlRow, "🗑️ Remove / Revoke Custom Title", C.AccentRed, UDim2.fromOffset(0, 0), function()
		fireAdmin("RemoveCustomTitle", { targetUserId = uiState.selectedTargetUserId })
	end)

	local displayTitles = cat.displayTitles or {
		{ id = "Owner", name = "Owner (Imperial Gold)", category = "Owner", displayText = "★ OWNER ★" },
		{ id = "Owner_Cosmic", name = "Owner (Cosmic Nebula)", category = "Owner", displayText = "✦ OWNER ✦" },
		{ id = "Owner_Blood", name = "Owner (Crimson Eclipse)", category = "Owner", displayText = "❖ OWNER ❖" },
		{ id = "Owner_Divine", name = "Owner (Rainbow Prism)", category = "Owner", displayText = "👑 OWNER 👑" },
		{ id = "Admin", name = "Admin", category = "Staff", displayText = "🛡️ ADMIN 🛡️" },
		{ id = "AlphaTester", name = "Alpha Tester", category = "Special", displayText = "⚡ ALPHA TESTER ⚡" },
		{ id = "Streamer", name = "Streamer", category = "Creator", displayText = "🔴 STREAMER" },
		{ id = "ContentCreator", name = "Content Creator", category = "Creator", displayText = "🎬 CONTENT CREATOR" },
	}
	local titleGridWrap = Instance.new("Frame")
	titleGridWrap.Size = UDim2.new(1, 0, 0, 0)
	titleGridWrap.AutomaticSize = Enum.AutomaticSize.Y
	titleGridWrap.BackgroundTransparency = 1
	titleGridWrap.Parent = titleCard
	local tg = Instance.new("UIGridLayout")
	tg.CellSize = UDim2.new(0.242, 0, 0, 38)
	tg.CellPadding = UDim2.new(0.01, 0, 0, 6)
	tg.Parent = titleGridWrap

	for _, tDef in ipairs(displayTitles) do
		local isAct = (curTitleId == tDef.id) and not curTitleHidden
		local btnCol = if isAct
			then C.AccentGreen
			elseif tDef.category == "Owner" then Color3.fromRGB(168, 108, 28)
			elseif tDef.id == "AlphaTester" then Color3.fromRGB(24, 138, 92)
			elseif tDef.id == "Streamer" then Color3.fromRGB(122, 48, 204)
			elseif tDef.id == "ContentCreator" then Color3.fromRGB(186, 44, 58)
			else Color3.fromRGB(172, 54, 118)
		local tb = mkBtn(titleGridWrap, tDef.name, btnCol, UDim2.fromOffset(0, 0), function()
			fireAdmin("SetCustomTitle", {
				targetUserId = uiState.selectedTargetUserId,
				titleId = tDef.id,
			})
		end)
		tb.TextSize = 10
		tb.TextWrapped = true
	end

	-- Section 1: Character Aura VFX
	mkSection("✨ Character Aura VFX (PetLab VFX1 — Saved Automatically)", content)
	local auraCard = mkCard(nil, content)
	local ag = Instance.new("UIGridLayout")
	ag.CellSize = UDim2.new(0.492, 0, 0, 44)
	ag.CellPadding = UDim2.new(0.016, 0, 0, 6)
	ag.Parent = auraCard

	for _, aDef in ipairs(auraList) do
		local active = (curCos.auraId == aDef.id)
		local btn = Instance.new("TextButton")
		btn.BackgroundColor3 = if active then Color3.fromRGB(64, 48, 14) else C.InputBg
		btn.Text = ""
		btn.Parent = auraCard
		Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 8)
		addStroke(btn, if active then 2.0 else 1.2, if active then C.AccentAmber else C.CardStroke)

		local dot = Instance.new("Frame")
		dot.Size = UDim2.fromOffset(14, 14)
		dot.Position = UDim2.fromOffset(10, 15)
		dot.BackgroundColor3 = parseHexToColor3(aDef.defaultHex, C.AccentAmber)
		dot.Parent = btn
		Instance.new("UICorner", dot).CornerRadius = UDim.new(1, 0)
		addStroke(dot, 1.2, Color3.new(1, 1, 1))

		local tLbl = Instance.new("TextLabel")
		tLbl.Size = UDim2.new(1, -36, 0, 20)
		tLbl.Position = UDim2.fromOffset(30, 4)
		tLbl.BackgroundTransparency = 1
		tLbl.TextXAlignment = Enum.TextXAlignment.Left
		tLbl.Text = (if active then "✅ " else "") .. tostring(aDef.icon) .. " " .. tostring(aDef.name)
		tLbl.TextColor3 = if active then Color3.fromRGB(255, 224, 92) else C.TextMain
		tLbl.Font = Enum.Font.GothamBold
		tLbl.TextSize = 12
		tLbl.TextTruncate = Enum.TextTruncate.AtEnd
		tLbl.Parent = btn

		local dLbl = Instance.new("TextLabel")
		dLbl.Size = UDim2.new(1, -36, 0, 15)
		dLbl.Position = UDim2.fromOffset(30, 24)
		dLbl.BackgroundTransparency = 1
		dLbl.TextXAlignment = Enum.TextXAlignment.Left
		dLbl.Text = tostring(aDef.desc or aDef.id)
		dLbl.TextColor3 = C.TextMuted
		dLbl.Font = Enum.Font.Gotham
		dLbl.TextSize = 10
		dLbl.TextTruncate = Enum.TextTruncate.AtEnd
		dLbl.Parent = btn

		btn.MouseButton1Click:Connect(function()
			sendCosmetics({ auraId = aDef.id })
		end)
	end

	-- Section 2: Head / Eye VFX Accessories
	mkSection("👁️ Head & Eye VFX Accessories", content)
	local eyeCard = mkCard(nil, content)
	local eg = Instance.new("UIGridLayout")
	eg.CellSize = UDim2.new(0.324, 0, 0, 32)
	eg.CellPadding = UDim2.new(0.014, 0, 0, 6)
	eg.Parent = eyeCard
	for _, eDef in ipairs(eyeList) do
		local active = (curCos.eyeId == eDef.id)
		mkBtn(
			eyeCard,
			(if active then "✅ " else "") .. tostring(eDef.icon) .. " " .. tostring(eDef.name),
			if active then C.AccentAmber else C.TabIdle,
			UDim2.fromOffset(0, 0),
			function()
				sendCosmetics({ eyeId = eDef.id })
			end
		)
	end

	-- Section 3: Custom VFX Color Studio & Intensity
	mkSection("🎨 Custom VFX Color Studio (Override Aura & Eyes)", content)
	local colCard = mkCard(nil, content)
	local cv = Instance.new("UIListLayout")
	cv.Padding = UDim.new(0, 7)
	cv.Parent = colCard

	-- Color Mode Switcher
	local modeRow = Instance.new("Frame")
	modeRow.Size = UDim2.new(1, 0, 0, 28)
	modeRow.BackgroundTransparency = 1
	modeRow.Parent = colCard
	local mg = Instance.new("UIGridLayout")
	mg.CellSize = UDim2.new(0.324, 0, 1, 0)
	mg.CellPadding = UDim2.new(0.014, 0, 0, 0)
	mg.Parent = modeRow
	for _, mDef in ipairs({
		{ id = "Default", label = "🎨 Original Color", col = C.AccentBlue },
		{ id = "Custom", label = "🖌️ Custom Color", col = C.AccentAmber },
		{ id = "Rainbow", label = "🌈 Rainbow Cycle", col = C.AccentPurple },
	}) do
		local isSel = (curCos.colorMode == mDef.id)
		mkBtn(modeRow, (if isSel then "✅ " else "") .. mDef.label, if isSel then mDef.col else C.TabIdle, UDim2.fromOffset(0, 0), function()
			sendCosmetics({
				colorMode = mDef.id,
				primaryHex = uiState.cosPrimaryHex,
				secondaryHex = uiState.cosSecondaryHex,
			})
		end)
	end

	-- 8 Quick Color Presets
	local presetFrame = Instance.new("Frame")
	presetFrame.Size = UDim2.new(1, 0, 0, 0)
	presetFrame.AutomaticSize = Enum.AutomaticSize.Y
	presetFrame.BackgroundTransparency = 1
	presetFrame.Parent = colCard
	local pg = Instance.new("UIGridLayout")
	pg.CellSize = UDim2.new(0.242, 0, 0, 28)
	pg.CellPadding = UDim2.new(0.01, 0, 0, 5)
	pg.Parent = presetFrame
	for _, cp in ipairs(colorPresets) do
		local c1 = parseHexToColor3(cp.primary, C.AccentAmber)
		local pBtn = Instance.new("TextButton")
		pBtn.BackgroundColor3 = C.InputBg
		pBtn.Text = ""
		pBtn.Parent = presetFrame
		Instance.new("UICorner", pBtn).CornerRadius = UDim.new(0, 6)
		local isCur = (curCos.colorMode == "Custom" and string.upper(tostring(curCos.primaryHex)) == string.upper(cp.primary))
		addStroke(pBtn, if isCur then 2.0 else 1.1, if isCur then Color3.new(1, 1, 1) else c1)

		local sw = Instance.new("Frame")
		sw.Size = UDim2.fromOffset(14, 14)
		sw.Position = UDim2.fromOffset(6, 7)
		sw.BackgroundColor3 = c1
		sw.Parent = pBtn
		Instance.new("UICorner", sw).CornerRadius = UDim.new(1, 0)

		local nLbl = Instance.new("TextLabel")
		nLbl.Size = UDim2.new(1, -26, 1, 0)
		nLbl.Position = UDim2.fromOffset(24, 0)
		nLbl.BackgroundTransparency = 1
		nLbl.TextXAlignment = Enum.TextXAlignment.Left
		nLbl.Text = cp.name
		nLbl.TextColor3 = C.TextMain
		nLbl.Font = Enum.Font.GothamBold
		nLbl.TextSize = 10
		nLbl.TextTruncate = Enum.TextTruncate.AtEnd
		nLbl.Parent = pBtn

		pBtn.MouseButton1Click:Connect(function()
			uiState.cosPrimaryHex = cp.primary
			uiState.cosSecondaryHex = cp.secondary
			sendCosmetics({
				colorMode = "Custom",
				primaryHex = cp.primary,
				secondaryHex = cp.secondary,
			})
		end)
	end

	-- Visual HSV Color Picker (2D Saturation/Value Square + Rainbow Hue Slider + Gradient Preview)
	local rowUpdaters: { [string]: (Color3) -> () } = {}
	local activeKey = if uiState.cosActiveChannel == "cosSecondaryHex" then "cosSecondaryHex" else "cosPrimaryHex"

	local initialColor = parseHexToColor3(tostring((uiState :: any)[activeKey] or "#FFD54F"), C.AccentAmber)
	local pickH, pickS, pickV = initialColor:ToHSV()

	local chBar = Instance.new("Frame")
	chBar.Size = UDim2.new(1, 0, 0, 26)
	chBar.BackgroundTransparency = 1
	chBar.Parent = colCard

	local priSelBtn = Instance.new("TextButton")
	priSelBtn.Size = UDim2.fromOffset(118, 26)
	priSelBtn.Position = UDim2.fromOffset(0, 0)
	priSelBtn.Text = "🎨 Primary"
	priSelBtn.TextColor3 = C.TextMain
	priSelBtn.Font = Enum.Font.GothamBold
	priSelBtn.TextSize = 11
	priSelBtn.Parent = chBar
	Instance.new("UICorner", priSelBtn).CornerRadius = UDim.new(0, 6)
	local priSelStroke = addStroke(priSelBtn, 1.3, C.CardStroke)

	local secSelBtn = Instance.new("TextButton")
	secSelBtn.Size = UDim2.fromOffset(124, 26)
	secSelBtn.Position = UDim2.fromOffset(124, 0)
	secSelBtn.Text = "✨ Secondary"
	secSelBtn.TextColor3 = C.TextMain
	secSelBtn.Font = Enum.Font.GothamBold
	secSelBtn.TextSize = 11
	secSelBtn.Parent = chBar
	Instance.new("UICorner", secSelBtn).CornerRadius = UDim.new(0, 6)
	local secSelStroke = addStroke(secSelBtn, 1.3, C.CardStroke)

	local gradPreview = Instance.new("Frame")
	gradPreview.Size = UDim2.new(1, -256, 0, 26)
	gradPreview.Position = UDim2.fromOffset(254, 0)
	gradPreview.BackgroundColor3 = Color3.new(1, 1, 1)
	gradPreview.Parent = chBar
	Instance.new("UICorner", gradPreview).CornerRadius = UDim.new(0, 6)
	addStroke(gradPreview, 1.2, C.CardStroke)

	local gradFill = Instance.new("UIGradient")
	gradFill.Parent = gradPreview

	local gradLbl = Instance.new("TextLabel")
	gradLbl.Size = UDim2.fromScale(1, 1)
	gradLbl.BackgroundTransparency = 1
	gradLbl.Text = "Gradient Preview"
	gradLbl.TextColor3 = Color3.new(1, 1, 1)
	gradLbl.TextStrokeColor3 = Color3.new(0, 0, 0)
	gradLbl.TextStrokeTransparency = 0.25
	gradLbl.Font = Enum.Font.GothamBold
	gradLbl.TextSize = 10
	gradLbl.Parent = gradPreview

	local pickerWrap = Instance.new("Frame")
	pickerWrap.Size = UDim2.new(1, 0, 0, 122)
	pickerWrap.BackgroundColor3 = C.InputBg
	pickerWrap.Parent = colCard
	Instance.new("UICorner", pickerWrap).CornerRadius = UDim.new(0, 8)
	addStroke(pickerWrap, 1.1, C.CardStroke)
	addPad(pickerWrap, 8, 8)

	-- 2D Saturation / Value Square
	local svPad = Instance.new("TextButton")
	svPad.Size = UDim2.new(1, -34, 1, 0)
	svPad.Position = UDim2.fromOffset(0, 0)
	svPad.AutoButtonColor = false
	svPad.Text = ""
	svPad.BorderSizePixel = 0
	svPad.BackgroundColor3 = Color3.fromHSV(pickH, 1, 1)
	svPad.ClipsDescendants = true
	svPad.Parent = pickerWrap
	Instance.new("UICorner", svPad).CornerRadius = UDim.new(0, 6)

	local satOverlay = Instance.new("Frame")
	satOverlay.Size = UDim2.fromScale(1, 1)
	satOverlay.BackgroundColor3 = Color3.new(1, 1, 1)
	satOverlay.BorderSizePixel = 0
	satOverlay.Parent = svPad
	Instance.new("UICorner", satOverlay).CornerRadius = UDim.new(0, 6)
	local satGrad = Instance.new("UIGradient")
	satGrad.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(1, 1),
	})
	satGrad.Rotation = 0
	satGrad.Parent = satOverlay

	local valOverlay = Instance.new("Frame")
	valOverlay.Size = UDim2.fromScale(1, 1)
	valOverlay.BackgroundColor3 = Color3.new(0, 0, 0)
	valOverlay.BorderSizePixel = 0
	valOverlay.ZIndex = 2
	valOverlay.Parent = svPad
	Instance.new("UICorner", valOverlay).CornerRadius = UDim.new(0, 6)
	local valGrad = Instance.new("UIGradient")
	valGrad.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(1, 0),
	})
	valGrad.Rotation = 90
	valGrad.Parent = valOverlay

	local svKnob = Instance.new("Frame")
	svKnob.Size = UDim2.fromOffset(14, 14)
	svKnob.AnchorPoint = Vector2.new(0.5, 0.5)
	svKnob.Position = UDim2.fromScale(pickS, 1 - pickV)
	svKnob.BackgroundColor3 = initialColor
	svKnob.ZIndex = 4
	svKnob.Parent = svPad
	Instance.new("UICorner", svKnob).CornerRadius = UDim.new(1, 0)
	addStroke(svKnob, 2, Color3.new(1, 1, 1))

	-- Vertical Rainbow Hue Bar
	local hueBar = Instance.new("TextButton")
	hueBar.Size = UDim2.new(0, 26, 1, 0)
	hueBar.Position = UDim2.new(1, -26, 0, 0)
	hueBar.AutoButtonColor = false
	hueBar.Text = ""
	hueBar.BorderSizePixel = 0
	hueBar.BackgroundColor3 = Color3.new(1, 1, 1)
	hueBar.Parent = pickerWrap
	Instance.new("UICorner", hueBar).CornerRadius = UDim.new(0, 6)
	addStroke(hueBar, 1, C.CardStroke)

	local hueGrad = Instance.new("UIGradient")
	hueGrad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0 / 6, Color3.fromHSV(0 / 6, 1, 1)),
		ColorSequenceKeypoint.new(1 / 6, Color3.fromHSV(1 / 6, 1, 1)),
		ColorSequenceKeypoint.new(2 / 6, Color3.fromHSV(2 / 6, 1, 1)),
		ColorSequenceKeypoint.new(3 / 6, Color3.fromHSV(3 / 6, 1, 1)),
		ColorSequenceKeypoint.new(4 / 6, Color3.fromHSV(4 / 6, 1, 1)),
		ColorSequenceKeypoint.new(5 / 6, Color3.fromHSV(5 / 6, 1, 1)),
		ColorSequenceKeypoint.new(6 / 6, Color3.fromHSV(1, 1, 1)),
	})
	hueGrad.Rotation = 90
	hueGrad.Parent = hueBar

	local hueKnob = Instance.new("Frame")
	hueKnob.Size = UDim2.new(1, 6, 0, 8)
	hueKnob.AnchorPoint = Vector2.new(0.5, 0.5)
	hueKnob.Position = UDim2.fromScale(0.5, pickH)
	hueKnob.BackgroundColor3 = Color3.new(1, 1, 1)
	hueKnob.ZIndex = 4
	hueKnob.Parent = hueBar
	Instance.new("UICorner", hueKnob).CornerRadius = UDim.new(0, 4)
	addStroke(hueKnob, 1.4, Color3.new(0, 0, 0))

	local function refreshPickerVisuals()
		local cPri = parseHexToColor3(tostring(uiState.cosPrimaryHex or "#FFD54F"), C.AccentAmber)
		local cSec = parseHexToColor3(tostring(uiState.cosSecondaryHex or "#FF6B35"), C.AccentAmber)
		gradFill.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, cPri),
			ColorSequenceKeypoint.new(1, cSec),
		})

		local isPri = (activeKey == "cosPrimaryHex")
		priSelBtn.BackgroundColor3 = if isPri then C.AccentBlue else C.TabIdle
		priSelStroke.Color = if isPri then Color3.new(1, 1, 1) else C.CardStroke
		secSelBtn.BackgroundColor3 = if not isPri then C.AccentBlue else C.TabIdle
		secSelStroke.Color = if not isPri then Color3.new(1, 1, 1) else C.CardStroke

		svPad.BackgroundColor3 = Color3.fromHSV(pickH, 1, 1)
		svKnob.Position = UDim2.fromScale(pickS, 1 - pickV)
		svKnob.BackgroundColor3 = Color3.fromHSV(pickH, pickS, pickV)
		hueKnob.Position = UDim2.fromScale(0.5, pickH)
	end

	local function selectPickerChannel(key: string)
		activeKey = key
		uiState.cosActiveChannel = key
		local c = parseHexToColor3(tostring((uiState :: any)[key] or "#FFD54F"), C.AccentAmber)
		local h, s, v = c:ToHSV()
		if s > 0.001 and v > 0.001 then
			pickH = h
		end
		pickS = s
		pickV = v
		refreshPickerVisuals()
	end

	local function commitPickerColor()
		local picked = Color3.fromHSV(pickH, pickS, pickV)
		local hex = rgbToHex(picked.R * 255, picked.G * 255, picked.B * 255)
		;(uiState :: any)[activeKey] = hex
		local updater = rowUpdaters[activeKey]
		if updater then
			updater(picked)
		end
		refreshPickerVisuals()
	end

	priSelBtn.MouseButton1Click:Connect(function()
		selectPickerChannel("cosPrimaryHex")
	end)
	secSelBtn.MouseButton1Click:Connect(function()
		selectPickerChannel("cosSecondaryHex")
	end)

	local function getScreenPointerPos(input: InputObject): Vector2
		if input.UserInputType == Enum.UserInputType.MouseMovement
			or input.UserInputType == Enum.UserInputType.MouseButton1
		then
			return UserInputService:GetMouseLocation()
		end
		local topLeftInset = if gui.IgnoreGuiInset then GuiService:GetGuiInset() else Vector2.zero
		return Vector2.new(input.Position.X, input.Position.Y) + topLeftInset
	end

	local pickerConns: { RBXScriptConnection } = {}
	local function bindSliderSurface(surface: GuiObject, onPoint: (rx: number, ry: number) -> ())
		local dragging = false
		local dragInput: InputObject? = nil

		local function applyPointer(input: InputObject)
			local absPos = surface.AbsolutePosition
			local absSize = surface.AbsoluteSize
			if absSize.X <= 1 or absSize.Y <= 1 then return end
			local ptr = getScreenPointerPos(input)
			local rx = math.clamp((ptr.X - absPos.X) / absSize.X, 0, 1)
			local ry = math.clamp((ptr.Y - absPos.Y) / absSize.Y, 0, 1)
			onPoint(rx, ry)
		end

		local function endDrag()
			if not dragging then return end
			dragging = false
			dragInput = nil
			content.ScrollingEnabled = true
		end

		table.insert(pickerConns, surface.InputBegan:Connect(function(input)
			if input.UserInputType ~= Enum.UserInputType.MouseButton1 and input.UserInputType ~= Enum.UserInputType.Touch then
				return
			end
			dragging = true
			dragInput = input
			content.ScrollingEnabled = false
			applyPointer(input)
		end))

		table.insert(pickerConns, UserInputService.InputChanged:Connect(function(input)
			if not dragging then return end
			if input.UserInputType ~= Enum.UserInputType.MouseMovement and input ~= dragInput then
				return
			end
			applyPointer(input)
		end))

		table.insert(pickerConns, UserInputService.InputEnded:Connect(function(input)
			if not dragging then return end
			if input == dragInput or input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
				endDrag()
			end
		end))
	end

	bindSliderSurface(svPad, function(rx, ry)
		pickS = rx
		pickV = 1 - ry
		commitPickerColor()
	end)

	bindSliderSurface(hueBar, function(_rx, ry)
		pickH = math.clamp(ry, 0, 0.9999)
		commitPickerColor()
	end)

	colCard.Destroying:Connect(function()
		content.ScrollingEnabled = true
		for _, conn in ipairs(pickerConns) do
			conn:Disconnect()
		end
		table.clear(pickerConns)
	end)

	-- Custom Hex + RGB Dual-Color Inputs (Primary -> Secondary Gradient)
	local function addCustomColorRow(labelText: string, stateKey: string)
		local row = Instance.new("Frame")
		row.Size = UDim2.new(1, 0, 0, 28)
		row.BackgroundTransparency = 1
		row.Parent = colCard

		local curHex = tostring((uiState :: any)[stateKey] or "#FFD54F")
		local curC = parseHexToColor3(curHex, C.AccentAmber)

		local swatch = Instance.new("TextButton")
		swatch.Size = UDim2.fromOffset(22, 22)
		swatch.Position = UDim2.fromOffset(0, 3)
		swatch.BackgroundColor3 = curC
		swatch.Text = ""
		swatch.AutoButtonColor = false
		swatch.Parent = row
		Instance.new("UICorner", swatch).CornerRadius = UDim.new(0, 5)
		addStroke(swatch, 1.3, Color3.new(1, 1, 1))
		swatch.MouseButton1Click:Connect(function()
			selectPickerChannel(stateKey)
		end)

		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.fromOffset(82, 28)
		lbl.Position = UDim2.fromOffset(28, 0)
		lbl.BackgroundTransparency = 1
		lbl.Text = labelText
		lbl.TextColor3 = C.TextMain
		lbl.Font = Enum.Font.GothamBold
		lbl.TextSize = 11
		lbl.TextXAlignment = Enum.TextXAlignment.Left
		lbl.Parent = row

		local hexBox = mkInput(row, curHex, "#FFD54F", UDim2.fromOffset(92, 26))
		hexBox.Position = UDim2.fromOffset(112, 1)

		local rBox = mkInput(row, tostring(math.round(curC.R * 255)), "R", UDim2.fromOffset(48, 26))
		rBox.Position = UDim2.fromOffset(210, 1)
		local gBox = mkInput(row, tostring(math.round(curC.G * 255)), "G", UDim2.fromOffset(48, 26))
		gBox.Position = UDim2.fromOffset(262, 1)
		local bBox = mkInput(row, tostring(math.round(curC.B * 255)), "B", UDim2.fromOffset(48, 26))
		bBox.Position = UDim2.fromOffset(314, 1)

		local syncing = false
		local function setRowFromColor(col: Color3)
			if syncing then return end
			syncing = true
			local norm = rgbToHex(col.R * 255, col.G * 255, col.B * 255)
			;(uiState :: any)[stateKey] = norm
			hexBox.Text = norm
			rBox.Text = tostring(math.round(col.R * 255))
			gBox.Text = tostring(math.round(col.G * 255))
			bBox.Text = tostring(math.round(col.B * 255))
			swatch.BackgroundColor3 = col
			syncing = false
		end
		rowUpdaters[stateKey] = setRowFromColor

		local function syncFromRgb()
			if syncing then return end
			syncing = true
			local rv = tonumber(rBox.Text) or 0
			local gv = tonumber(gBox.Text) or 0
			local bv = tonumber(bBox.Text) or 0
			local h = rgbToHex(rv, gv, bv)
			local col = parseHexToColor3(h, C.AccentAmber)
			;(uiState :: any)[stateKey] = h
			hexBox.Text = h
			swatch.BackgroundColor3 = col
			syncing = false
			selectPickerChannel(stateKey)
		end
		rBox.FocusLost:Connect(syncFromRgb)
		gBox.FocusLost:Connect(syncFromRgb)
		bBox.FocusLost:Connect(syncFromRgb)

		hexBox.FocusLost:Connect(function()
			if syncing then return end
			syncing = true
			local parsed = parseHexToColor3(hexBox.Text, parseHexToColor3((uiState :: any)[stateKey], C.AccentAmber))
			local norm = rgbToHex(parsed.R * 255, parsed.G * 255, parsed.B * 255)
			;(uiState :: any)[stateKey] = norm
			hexBox.Text = norm
			rBox.Text = tostring(math.round(parsed.R * 255))
			gBox.Text = tostring(math.round(parsed.G * 255))
			bBox.Text = tostring(math.round(parsed.B * 255))
			swatch.BackgroundColor3 = parsed
			syncing = false
			selectPickerChannel(stateKey)
		end)

		mkBtn(row, "Apply", C.AccentGreen, UDim2.new(1, -370, 0, 26), function()
			sendCosmetics({
				colorMode = "Custom",
				primaryHex = uiState.cosPrimaryHex,
				secondaryHex = uiState.cosSecondaryHex,
			})
		end).Position = UDim2.fromOffset(368, 1)
	end

	addCustomColorRow("Primary:", "cosPrimaryHex")
	addCustomColorRow("Secondary:", "cosSecondaryHex")
	refreshPickerVisuals()

	-- Intensity Selector
	local intRow = Instance.new("Frame")
	intRow.Size = UDim2.new(1, 0, 0, 26)
	intRow.BackgroundTransparency = 1
	intRow.Parent = colCard
	local intLbl = Instance.new("TextLabel")
	intLbl.Size = UDim2.fromOffset(105, 26)
	intLbl.BackgroundTransparency = 1
	intLbl.Text = "Particle Density:"
	intLbl.TextColor3 = C.TextMuted
	intLbl.Font = Enum.Font.GothamBold
	intLbl.TextSize = 11
	intLbl.TextXAlignment = Enum.TextXAlignment.Left
	intLbl.Parent = intRow
	local curInt = tonumber(curCos.intensity) or 1.0
	local intChoices = {
		{ val = 0.5, label = "0.5x Subtle" },
		{ val = 1.0, label = "1.0x Normal" },
		{ val = 1.5, label = "1.5x Intense" },
	}
	for idx, ic in ipairs(intChoices) do
		local isSel = math.abs(curInt - ic.val) < 0.12
		mkBtn(intRow, ic.label, if isSel then C.AccentTeal else C.TabIdle, UDim2.fromOffset(104, 24), function()
			sendCosmetics({ intensity = ic.val })
		end).Position = UDim2.fromOffset(110 + (idx - 1) * 110, 1)
	end
end

-- ============================================================================
-- TAB 9: OWNER SERVER OPS (Server Lock, Soft-Shutdown, & Security/Admin Logs)
-- ============================================================================
local function buildServerOpsTab()
	-- 1. Server Lock
	local isLocked = (adminState.serverLocked == true)
	mkSection("🔒 Server Lock (Blocks Non-Admin Joins on This Server)", content)
	local lockCard = mkCard(nil, content)
	local lv = Instance.new("UIListLayout")
	lv.Padding = UDim.new(0, 6)
	lv.Parent = lockCard

	local lockRow = Instance.new("Frame")
	lockRow.Size = UDim2.new(1, 0, 0, 28)
	lockRow.BackgroundTransparency = 1
	lockRow.Parent = lockCard
	local lockIn = mkInput(lockRow, uiState.serverLockReasonInput, "Kick message for locked server...", UDim2.new(0.68, -6, 1, 0))
	lockIn:GetPropertyChangedSignal("Text"):Connect(function()
		uiState.serverLockReasonInput = lockIn.Text
	end)
	mkBtn(lockRow, if isLocked then "🔓 Unlock Server" else "🔒 Lock Server", if isLocked then C.AccentGreen else C.AccentAmber, UDim2.new(0.32, 0, 1, 0), function()
		fireAdmin("SetServerLock", { locked = not isLocked, reason = lockIn.Text })
	end).Position = UDim2.fromScale(0.68, 0)

	-- 2. Soft-Shutdown / Migrate Update
	mkSection("🔄 Soft-Shutdown / Auto-Migrate Update (" .. uiState.scope .. ")", content)
	local sdCard = mkCard(nil, content)
	local sdv = Instance.new("UIListLayout")
	sdv.Padding = UDim.new(0, 6)
	sdv.Parent = sdCard

	local sdRow = Instance.new("Frame")
	sdRow.Size = UDim2.new(1, 0, 0, 28)
	sdRow.BackgroundTransparency = 1
	sdRow.Parent = sdCard
	local sdIn = mkInput(sdRow, uiState.shutdownReasonInput, "Update countdown banner message...", UDim2.new(0.62, -6, 1, 0))
	sdIn:GetPropertyChangedSignal("Text"):Connect(function()
		uiState.shutdownReasonInput = sdIn.Text
	end)
	local sdArmed = os.clock() < uiState.shutdownConfirmUntil
	mkBtn(sdRow, if sdArmed then "⚠️ CONFIRM MIGRATE (10s)" else "🔄 Soft-Shutdown (10s)", if sdArmed then C.AccentRed else Color3.fromRGB(196, 86, 36), UDim2.new(0.38, 0, 1, 0), function()
		if os.clock() < uiState.shutdownConfirmUntil then
			uiState.shutdownConfirmUntil = 0
			fireAdmin("TriggerSoftShutdown", { reason = sdIn.Text })
		else
			uiState.shutdownConfirmUntil = os.clock() + 5
		end
		renderAdminPanel(true)
	end).Position = UDim2.fromScale(0.62, 0)

	-- 3. Security & Admin Audit Log Viewer
	mkSection("📜 Security & Admin Audit Logs (Last 80 Events)", content)
	local logCard = mkCard(nil, content)
	local logv = Instance.new("UIListLayout")
	logv.Padding = UDim.new(0, 5)
	logv.Parent = logCard

	local filterRow = Instance.new("Frame")
	filterRow.Size = UDim2.new(1, 0, 0, 24)
	filterRow.BackgroundTransparency = 1
	filterRow.Parent = logCard
	local fl = Instance.new("UIListLayout")
	fl.FillDirection = Enum.FillDirection.Horizontal
	fl.Padding = UDim.new(0, 5)
	fl.Parent = filterRow
	for _, fId in ipairs({ "All", "Security", "Admin" }) do
		local sel = (uiState.auditFilter == fId)
		local col = if fId == "Security" then C.AccentRed elseif fId == "Admin" then C.AccentAmber else C.AccentBlue
		mkBtn(filterRow, fId, if sel then col else C.TabIdle, UDim2.fromOffset(78, 22), function()
			uiState.auditFilter = fId
			renderAdminPanel(true)
		end)
	end

	local logs = adminState.auditLogs or {}
	local shown = 0
	for _, entry in ipairs(logs) do
		if type(entry) == "table" and (uiState.auditFilter == "All" or entry.kind == uiState.auditFilter) then
			shown += 1
			if shown > 35 then break end
			local row = Instance.new("Frame")
			row.Size = UDim2.new(1, 0, 0, 24)
			row.BackgroundColor3 = C.InputBg
			row.Parent = logCard
			Instance.new("UICorner", row).CornerRadius = UDim.new(0, 5)
			addPad(row, 8, 0)

			local tSec = tonumber(entry.ts) or 0
			local dtTbl = os.date("!*t", tSec)
			local timeStr = string.format("%02d:%02d:%02d", dtTbl.hour, dtTbl.min, dtTbl.sec)
			local isSec = (entry.kind == "Security")
			local lbl = Instance.new("TextLabel")
			lbl.Size = UDim2.fromScale(1, 1)
			lbl.BackgroundTransparency = 1
			lbl.TextXAlignment = Enum.TextXAlignment.Left
			lbl.Font = Enum.Font.GothamBold
			lbl.TextSize = 11
			lbl.TextTruncate = Enum.TextTruncate.AtEnd
			lbl.TextColor3 = if isSec then Color3.fromRGB(255, 118, 128) else Color3.fromRGB(255, 222, 118)
			lbl.Text = string.format("[%s] [%s] %s — %s", timeStr, tostring(entry.kind), tostring(entry.actor), tostring(entry.detail))
			lbl.Parent = row
		end
	end
	if shown == 0 then
		local emptyLbl = Instance.new("TextLabel")
		emptyLbl.Size = UDim2.new(1, 0, 0, 20)
		emptyLbl.BackgroundTransparency = 1
		emptyLbl.Text = "No matching audit logs yet — server is quiet & clean."
		emptyLbl.TextColor3 = C.TextMuted
		emptyLbl.Font = Enum.Font.Gotham
		emptyLbl.TextSize = 11
		emptyLbl.TextXAlignment = Enum.TextXAlignment.Left
		emptyLbl.Parent = logCard
	end
end

-- ============================================================================
-- MASTER RENDERER & EVENTS
-- ============================================================================
renderAdminPanel = function(preserveScroll: boolean?)
	local savedY = content.CanvasPosition.Y
	refreshScopeVisual()
	table.clear(liveEventSubLabels)
	for _, ch in ipairs(content:GetChildren()) do
		if ch:IsA("GuiObject") then
			ch:Destroy()
		end
	end

	local isOwner = ((adminState.rank or 0) >= 3) or (adminState.title == "Owner")
	scopeBtn.Visible = isOwner
	if not isOwner then
		uiState.scope = "ThisServer"
		if uiState.activeTab ~= "Mod" and uiState.activeTab ~= "Tools" then
			uiState.activeTab = "Mod"
		end
	end

	local visibleCount = 0
	for _, tb in ipairs(tabButtons) do
		local vis = (not tb.ownerOnly) or isOwner
		tb.btn.Visible = vis
		if vis then
			visibleCount += 1
		end
	end
	local widthScale = 1 / math.max(1, visibleCount)
	local padOffset = math.ceil((visibleCount - 1) * 6 / math.max(1, visibleCount))

	for _, tb in ipairs(tabButtons) do
		tb.btn.Size = UDim2.new(widthScale, -padOffset, 1, 0)
		local isSel = (tb.id == uiState.activeTab)
		local selColor = if tb.ownerOnly then C.AccentAmber else C.AccentBlue
		tb.btn.BackgroundColor3 = if isSel then selColor else C.TabIdle
		tb.btn.TextColor3 = if isSel then Color3.new(1, 1, 1) else (if tb.ownerOnly then Color3.fromRGB(255, 214, 72) else C.TextMuted)
		tb.stroke.Color = if isSel then Color3.fromRGB(255, 240, 175) else (if tb.ownerOnly then Color3.fromRGB(161, 110, 24) else C.CardStroke)
	end

	if uiState.activeTab == "Spawner" then
		buildSpawnerTab()
	elseif uiState.activeTab == "Give" then
		buildGiveTab()
	elseif uiState.activeTab == "Rates" then
		buildRatesTab()
	elseif uiState.activeTab == "Events" then
		buildEventsTab()
	elseif uiState.activeTab == "Mod" then
		buildModTab()
	elseif uiState.activeTab == "Tools" then
		buildToolsTab()
	elseif uiState.activeTab == "GamePass" then
		buildGamePassTab()
	elseif uiState.activeTab == "Codes" then
		buildPromoCodesTab()
	elseif uiState.activeTab == "Cosmetics" then
		buildCosmeticsTab()
	elseif uiState.activeTab == "Server" then
		buildServerOpsTab()
	end

	if preserveScroll then
		task.defer(function()
			content.CanvasPosition = Vector2.new(0, savedY)
		end)
	end
end

scopeBtn.MouseButton1Click:Connect(function()
	uiState.scope = if uiState.scope == "ThisServer" then "AllServers" else "ThisServer"
	renderAdminPanel(true)
end)

searchInput:GetPropertyChangedSignal("Text"):Connect(function()
	uiState.searchQuery = searchInput.Text
	clearSearchBtn.Visible = (#searchInput.Text > 0)
	renderAdminPanel(true)
end)

clearSearchBtn.MouseButton1Click:Connect(function()
	searchInput.Text = ""
end)

local tabs: { { id: string, label: string, ownerOnly: boolean? } } = {
	{ id = "Spawner", label = "📦 Spawn", ownerOnly = true },
	{ id = "Give", label = "🎁 Give", ownerOnly = true },
	{ id = "Rates", label = "🎲 RNG", ownerOnly = true },
	{ id = "Events", label = "🎉 Events", ownerOnly = true },
	{ id = "Mod", label = "👤 Players" },
	{ id = "Tools", label = "🛠️ Tools" },
	{ id = "GamePass", label = "🎫 Pass", ownerOnly = true },
	{ id = "Codes", label = "🏷️ Codes", ownerOnly = true },
	{ id = "Cosmetics", label = "✨ VFX", ownerOnly = true },
	{ id = "Server", label = "🛡️ Ops", ownerOnly = true },
}
for i, t in ipairs(tabs) do
	local b = Instance.new("TextButton")
	b.LayoutOrder = i
	b.Size = UDim2.new(0.142, -5, 1, 0)
	b.BackgroundColor3 = C.TabIdle
	b.Text = t.label
	b.TextColor3 = if t.ownerOnly then Color3.fromRGB(255, 214, 72) else C.TextMuted
	b.Font = Enum.Font.GothamBold
	b.TextSize = 11
	b.TextTruncate = Enum.TextTruncate.AtEnd
	b.Visible = not t.ownerOnly
	b.Parent = tabBar
	Instance.new("UICorner", b).CornerRadius = UDim.new(0, 7)
	addPad(b, 4, 0)
	local st = addStroke(b, 1.0, if t.ownerOnly then Color3.fromRGB(161, 110, 24) else C.CardStroke)
	b.MouseButton1Click:Connect(function()
		uiState.activeTab = t.id
		if searchInput.Text ~= "" then
			uiState.searchQuery = ""
			searchInput.Text = ""
		else
			renderAdminPanel(true)
		end
	end)
	table.insert(tabButtons, { id = t.id, label = t.label, ownerOnly = t.ownerOnly, btn = b, stroke = st })
end

toggleBtn.MouseButton1Click:Connect(function()
	if os.clock() < suppressToggleClickUntil then return end
	frame.Visible = not frame.Visible
	if frame.Visible then
		renderAdminPanel()
	end
end)

UserInputService.InputBegan:Connect(function(input, gp)
	if gp then return end
	if input.KeyCode == Enum.KeyCode.F2 and (adminState.rank or 0) >= 2 then
		frame.Visible = not frame.Visible
		if frame.Visible then
			renderAdminPanel()
		end
	end
end)

Remotes.Get("AdminInspectSync").OnClientEvent:Connect(function(snap)
	if type(snap) ~= "table" then return end
	inspectSnapshot = snap
	if frame.Visible and uiState.activeTab == "Mod" then
		renderAdminPanel(true)
	end
end)

Remotes.Get("AdminStateSync").OnClientEvent:Connect(function(state)
	if type(state) ~= "table" then return end
	adminState = state
	local rank = tonumber(state.rank) or 0
	local isOwner = (state.title == "Owner") or rank >= 3
	toggleBtn.Visible = rank >= 2
	title.Text = if isOwner then "👑 OWNER PANEL" else "🛡️ ADMIN PANEL"
	title.TextColor3 = if isOwner then Color3.fromRGB(255, 214, 72) else Color3.fromRGB(244, 114, 182)
	fStroke.Color = if isOwner then Color3.fromRGB(161, 110, 24) else Color3.fromRGB(190, 48, 96)

	if rank < 2 then
		frame.Visible = false
		return
	end
	if frame.Visible then
		local focused = UserInputService:GetFocusedTextBox()
		if focused and focused:IsDescendantOf(content) then
			return
		end
		renderAdminPanel(true)
	end
end)

-- Pull initial AdminStateSync immediately once listener is bound (prevents missing Owner/Admin button if server fired early)
task.spawn(function()
	local cmdRemote = Remotes.Get("AdminCommand")
	for _, waitSec in ipairs({ 0, 0.8, 1.5, 2.5, 3.5, 5.0 }) do
		if waitSec > 0 then
			task.wait(waitSec)
		end
		if not gui.Parent or (tonumber(adminState.rank) or 0) >= 2 then
			break
		end
		cmdRemote:FireServer("RequestSync", {})
	end
end)

task.spawn(function()
	while gui.Parent do
		task.wait(1)
		if frame.Visible and adminState.activeEvents then
			for id, rem in pairs(adminState.activeEvents) do
				if type(rem) == "number" and rem > 0 then
					local nxt = rem - 1
					adminState.activeEvents[id] = if nxt > 0 then nxt else nil
					local rec = liveEventSubLabels[id]
					if rec and rec.label.Parent then
						rec.label.Text = formatEventSubText(rec.def, if nxt > 0 then nxt else nil)
						if nxt <= 0 then
							rec.label.TextColor3 = C.TextMuted
						end
					end
				end
			end
		end
	end
end)
