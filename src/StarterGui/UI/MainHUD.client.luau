--!strict
-- MainHUD.client.luau
-- Complete Simulator HUD & Modal Suite styled to match reference screenshots:
-- Left Stack (Shop, Index, Slow Mode), Floating Bottom-Left Speed/Cash, Right Collapsible Active/Crates Drawer + Equip Best,
-- Bottom 3-Slot Hotbar, Top-Right Biome Recommended Banner, Bottom-Right Event Countdown,
-- Shop Modal (Featured + Passes + 10 Lassos + 10 Trails + 6 Vehicles + Fuse + Rebirth),
-- Index Modal (5 Zones, 63 Animals, Right External Tabs, Right Inspect Panel, Total Unlocked Bar),
-- All Pets Inventory Modal (Sell Toggle, Search, 6-Col Grid, Left External Tabs), & Settings Modal (Sliders + Switches).

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ProximityPromptService = game:GetService("ProximityPromptService")
local RunService = game:GetService("RunService")
local SocialService = game:GetService("SocialService")
local SoundService = game:GetService("SoundService")
local StarterGui = game:GetService("StarterGui")
local TextChatService = game:GetService("TextChatService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Types = require(ReplicatedStorage.Shared.Types)
local GameConfig = require(ReplicatedStorage.Config.GameConfig)
local BiomeConfig = require(ReplicatedStorage.Config.BiomeConfig)
local LassoConfig = require(ReplicatedStorage.Config.LassoConfig)
local TrailConfig = require(ReplicatedStorage.Config.TrailConfig)
local VehicleConfig = require(ReplicatedStorage.Config.VehicleConfig)
local AnimalConfig = require(ReplicatedStorage.Config.AnimalConfig)
local MonetizationConfig = require(ReplicatedStorage.Config.MonetizationConfig)
local RewardConfig = require(ReplicatedStorage.Config.RewardConfig)
local SoundConfig = require(ReplicatedStorage.Config.SoundConfig)
local FormatUtil = require(ReplicatedStorage.Modules.FormatUtil)
local AnimalVisualBuilder = require(ReplicatedStorage.Modules.AnimalVisualBuilder)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

do
	local RarityEffects = require(ReplicatedStorage.Modules.RarityEffects)
	RarityEffects.BindWorldCrateEffects()
end

local localPlayer = Players.LocalPlayer
local playerGui = localPlayer:WaitForChild("PlayerGui")

-- Defense-in-depth: purge any stale HUD ScreenGuis or markers left from prior lifecycle
for _, guiName in ipairs({ "MainGameHUD", "TopBarControlsGui", "PopupToastGui", "DangerOverlayHUD" }) do
	for _, ch in ipairs(playerGui:GetChildren()) do
		if ch.Name == guiName then
			ch:Destroy()
		end
	end
end
do
	local staleAnchor = Workspace:FindFirstChild("YourBaseMarkerAnchor")
	if staleAnchor then
		staleAnchor:Destroy()
	end
end

-- Enable Roblox's built-in CoreGui Backpack (1-9, 0, and ` hotbar + inventory drawer managed via native Tools)
local function enableCoreBackpack()
	pcall(function()
		StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, true)
	end)
end
enableCoreBackpack()
task.delay(0.5, enableCoreBackpack)

-- Read-only server-replicated Admin Title chat prefix ([OWNER] / [ADMIN])
pcall(function()
	TextChatService.OnIncomingMessage = function(message: TextChatMessage)
		local props = Instance.new("TextChatMessageProperties")
		local src = message.TextSource
		if src then
			local sender = Players:GetPlayerByUserId(src.UserId)
			if sender then
				local title = tostring(sender:GetAttribute("AdminTitle") or "")
				if title == "Owner" then
					props.PrefixText = "<font color='#FFC638'><b>[OWNER]</b></font> " .. message.PrefixText
				elseif title == "Admin" then
					props.PrefixText = "<font color='#FF4E80'><b>[ADMIN]</b></font> " .. message.PrefixText
				end
			end
		end
		return props
	end
end)

local function playClickSFX()
	local s = Instance.new("Sound")
	s.SoundId = SoundConfig.SFX.ButtonClick
	local sfxGroup = SoundService:FindFirstChild(SoundConfig.GROUPS.SFX)
	if sfxGroup and sfxGroup:IsA("SoundGroup") then
		s.SoundGroup = sfxGroup
	end
	s.Volume = 0.65
	s.Parent = SoundService
	s:Play()
	game:GetService("Debris"):AddItem(s, 4)
	s.Ended:Connect(function()
		if s.Parent then
			s:Destroy()
		end
	end)
end

local profile: Types.PlayerProfileSchema? = nil
local currentModal: string? = nil -- "Shop" | "Trails" | "Lassos" | "Vehicles" | "Fuse" | "Rebirth" | "Daily" | "Index" | "Settings" | "Inventory"
local indexRightTab = "Normal" -- "Normal" | "Limited" | "Mutations"
local selectedIndexSpeciesId = AnimalConfig.ALL[1].id
local invLeftTab = "Pets" -- "Pets" | "Crates" | "Mounts" | "Fuse"
local sellModeActive = false
local invSearchQuery = ""
local selectedFuseUids: { string } = {}
local fuseSlotUids: { [number]: string? } = {}
local fusePickerSlot: number? = nil
local drawerMode = "Active" -- "Active" | "Crates"
local drawerCollapsed = true
local lastSpeedStat = 0
local lastStepGain = 0
local nextMythicWaveAt = os.time() + 600
local viewCratesEnabled = true

local gui = Instance.new("ScreenGui")
gui.Name = "MainGameHUD"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = false
gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = playerGui

-- ============================================================================
-- VISUAL HELPERS
-- ============================================================================
local function makeCorner(parent: Instance, radius: number?)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius or 8)
	c.Parent = parent
	return c
end

local function makeStroke(parent: Instance, thickness: number?, color: Color3?)
	local s = Instance.new("UIStroke")
	s.Thickness = thickness or 2.5
	s.Color = color or Color3.fromRGB(14, 15, 18)
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = parent
	return s
end

local function makeTextStroke(parent: Instance, thickness: number?, color: Color3?)
	local s = Instance.new("UIStroke")
	s.Thickness = thickness or 2.4
	s.Color = color or Color3.fromRGB(12, 12, 16)
	s.Parent = parent
	return s
end

local function makeGradient(parent: Instance, topCol: Color3, botCol: Color3, rot: number?)
	local g = Instance.new("UIGradient")
	g.Color = ColorSequence.new(topCol, botCol)
	g.Rotation = rot or 90
	g.Parent = parent
	return g
end

local function makeOutlinedLabel(parent: Instance, text: string, size: UDim2, pos: UDim2, color: Color3?, strokeThick: number?): TextLabel
	local lbl = Instance.new("TextLabel")
	lbl.Size = size
	lbl.Position = pos
	lbl.BackgroundTransparency = 1
	lbl.Text = text
	lbl.TextColor3 = color or Color3.new(1, 1, 1)
	lbl.Font = Enum.Font.FredokaOne
	lbl.TextScaled = true
	lbl.Parent = parent
	makeTextStroke(lbl, strokeThick or 2.4)
	return lbl
end

local function setViewportThumbnail(holder: Instance, modelBuilder: () -> Model?)
	for _, ch in ipairs(holder:GetChildren()) do
		ch:Destroy()
	end
	if holder:IsA("GuiObject") then
		holder.Interactable = false
	end
	local m = modelBuilder()
	if not m then
		return
	end
	local vp = Instance.new("ViewportFrame")
	vp.Size = UDim2.fromScale(1, 1)
	vp.BackgroundTransparency = 1
	vp.Interactable = false
	vp.Ambient = Color3.fromRGB(190, 200, 215)
	vp.LightColor = Color3.fromRGB(255, 250, 240)
	vp.LightDirection = Vector3.new(-1, -1, -1)
	vp.ZIndex = if holder:IsA("GuiObject") then holder.ZIndex + 1 else 2
	vp.Parent = holder

	local wm = Instance.new("WorldModel")
	wm.Parent = vp

	local cf, size = m:GetBoundingBox()
	m:PivotTo(m:GetPivot() - cf.Position)
	m.Parent = wm

	local maxDim = math.max(size.X, size.Y, size.Z, 1.0)
	local dist = maxDim * 1.42
	local cam = Instance.new("Camera")
	cam.FieldOfView = 40
	cam.CFrame = CFrame.lookAt(Vector3.new(dist * 0.58, dist * 0.36, -dist * 0.92), Vector3.zero)
	cam.Parent = vp
	vp.CurrentCamera = cam
end

local function makeWindowHeader(parent: Frame, titleText: string, topCol: Color3, botCol: Color3, onClose: () -> ()): Frame
	local header = Instance.new("Frame")
	header.Name = "Header"
	header.Size = UDim2.new(1, 0, 0, 50)
	header.BackgroundColor3 = Color3.new(1, 1, 1)
	header.ClipsDescendants = true
	header.Parent = parent
	makeCorner(header, 12)
	makeStroke(header, 2, Color3.fromRGB(48, 62, 92))
	makeGradient(header, topCol, botCol, 90)

	-- Subtle glossy accents along header bar
	for i = 1, 4 do
		local stripe = Instance.new("Frame")
		stripe.Size = UDim2.new(0, 34, 2, 0)
		stripe.Position = UDim2.new(0.28 + i * 0.16, 0, -0.5, 0)
		stripe.Rotation = 22
		stripe.BackgroundColor3 = Color3.new(1, 1, 1)
		stripe.BackgroundTransparency = 0.88
		stripe.BorderSizePixel = 0
		stripe.Parent = header
	end

	local title = makeOutlinedLabel(header, titleText, UDim2.new(1, -68, 0.80, 0), UDim2.new(0, 16, 0.10, 0), Color3.new(1, 1, 1), 2.2)
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.TextTruncate = Enum.TextTruncate.AtEnd
	title.ZIndex = 2
	local titleCap = Instance.new("UITextSizeConstraint")
	titleCap.MinTextSize = 14
	titleCap.MaxTextSize = 24
	titleCap.Parent = title

	local closeBtn = Instance.new("TextButton")
	closeBtn.Size = UDim2.fromOffset(34, 34)
	closeBtn.Position = UDim2.new(1, -42, 0, 8)
	closeBtn.BackgroundColor3 = Color3.fromRGB(224, 42, 54)
	closeBtn.Text = "×"
	closeBtn.TextColor3 = Color3.new(1, 1, 1)
	closeBtn.Font = Enum.Font.FredokaOne
	closeBtn.TextScaled = true
	closeBtn.ZIndex = 3
	closeBtn.Parent = header
	makeCorner(closeBtn, 9)
	makeStroke(closeBtn, 2, Color3.fromRGB(20, 24, 34))
	makeTextStroke(closeBtn, 1.8)
	makeGradient(closeBtn, Color3.fromRGB(252, 86, 94), Color3.fromRGB(192, 26, 38))
	local closeCap = Instance.new("UITextSizeConstraint")
	closeCap.MinTextSize = 14
	closeCap.MaxTextSize = 22
	closeCap.Parent = closeBtn
	closeBtn.MouseButton1Click:Connect(onClose)

	return header
end

local function makeAnimalIconFrame(parent: Instance, speciesId: string, mutation: Types.AnimalMutation?, locked: boolean?): Frame
	local spec = AnimalConfig.GetById(speciesId) or AnimalConfig.ALL[1]
	local rarityCol = GameConfig.RARITY_COLORS[spec.rarity] or Color3.fromRGB(150, 160, 175)
	local mutInfo = if mutation then GameConfig.MUTATIONS[mutation] else GameConfig.MUTATIONS.None

	local cardBg = if locked
		then rarityCol:Lerp(Color3.fromRGB(16, 18, 22), 0.55)
		elseif mutation and mutation ~= "None" then mutInfo.color
		else rarityCol

	local box = Instance.new("Frame")
	box.Size = UDim2.fromScale(1, 1)
	box.BackgroundColor3 = cardBg
	box.Parent = parent
	makeCorner(box, 8)
	makeStroke(box, 2)
	makeGradient(box, cardBg:Lerp(Color3.new(1, 1, 1), if locked then 0.08 else 0.25), cardBg:Lerp(Color3.new(0, 0, 0), 0.25))

	local bodyCol = if locked then Color3.fromRGB(18, 20, 24) else spec.bodyColor
	local secCol = if locked then Color3.fromRGB(14, 16, 20) else spec.secondaryColor
	if not locked and mutation == "Golden" then
		bodyCol = Color3.fromRGB(255, 206, 54)
		secCol = Color3.fromRGB(224, 152, 24)
	elseif not locked and mutation == "Albino" then
		bodyCol = Color3.fromRGB(246, 248, 255)
		secCol = Color3.fromRGB(218, 224, 236)
	elseif not locked and mutation == "Diamond" then
		bodyCol = Color3.fromRGB(112, 232, 255)
		secCol = Color3.fromRGB(205, 248, 255)
	elseif not locked and mutation == "Celestial" then
		bodyCol = Color3.fromRGB(78, 34, 148)
		secCol = Color3.fromRGB(255, 214, 92)
	end

	-- Blocky Ears / Horns
	for _, ex in { 0.23, 0.61 } do
		local ear = Instance.new("Frame")
		ear.Size = UDim2.fromScale(0.16, 0.20)
		ear.Position = UDim2.fromScale(ex, 0.11)
		ear.BackgroundColor3 = secCol
		ear.BorderSizePixel = 0
		ear.Parent = box
		makeCorner(ear, 3)
	end

	-- Blocky Head
	local head = Instance.new("Frame")
	head.Size = UDim2.fromScale(0.58, 0.50)
	head.Position = UDim2.fromScale(0.21, 0.24)
	head.BackgroundColor3 = bodyCol
	head.BorderSizePixel = 0
	head.Parent = box
	makeCorner(head, 6)
	makeStroke(head, 1.5)

	if not locked then
		-- Eyes
		for _, lx in { 0.22, 0.64 } do
			local eye = Instance.new("Frame")
			eye.Size = UDim2.fromScale(0.14, 0.22)
			eye.Position = UDim2.fromScale(lx, 0.30)
			eye.BackgroundColor3 = Color3.fromRGB(16, 18, 22)
			eye.BorderSizePixel = 0
			eye.Parent = head
			makeCorner(eye, 2)
		end
		-- Snout
		local snout = Instance.new("Frame")
		snout.Size = UDim2.fromScale(0.42, 0.26)
		snout.Position = UDim2.fromScale(0.29, 0.62)
		snout.BackgroundColor3 = secCol
		snout.BorderSizePixel = 0
		snout.Parent = head
		makeCorner(snout, 3)
	end

	return box
end

-- ============================================================================
-- 1. NATIVE-STYLE TOPBAR CONTROLS (Backpack & Settings beside Unibar)
-- ============================================================================
local topBarGui = Instance.new("ScreenGui")
topBarGui.Name = "TopBarControlsGui"
topBarGui.ResetOnSpawn = false
topBarGui.IgnoreGuiInset = true
topBarGui.ScreenInsets = Enum.ScreenInsets.TopbarSafeInsets
topBarGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
topBarGui.DisplayOrder = 5
topBarGui.Parent = playerGui

local topBarPillRow = Instance.new("Frame")
topBarPillRow.Name = "TopBarCustomButtons"
topBarPillRow.AnchorPoint = Vector2.new(0, 0)
topBarPillRow.Size = UDim2.fromOffset(84, 38)
topBarPillRow.Position = UDim2.fromOffset(6, 4)
topBarPillRow.BackgroundTransparency = 1
topBarPillRow.Parent = topBarGui

do
	local rowLayout = Instance.new("UIListLayout")
	rowLayout.FillDirection = Enum.FillDirection.Horizontal
	rowLayout.HorizontalAlignment = Enum.HorizontalAlignment.Left
	rowLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	rowLayout.Padding = UDim.new(0, 8)
	rowLayout.SortOrder = Enum.SortOrder.LayoutOrder
	rowLayout.Parent = topBarPillRow
end

local settingsTopBtn: TextButton
do
	local function makeTopBarCircleButton(name: string, orderIdx: number): TextButton
		local btn = Instance.new("TextButton")
		btn.Name = name
		btn.LayoutOrder = orderIdx
		btn.AnchorPoint = Vector2.new(0, 0)
		btn.Size = UDim2.fromOffset(38, 38)
		btn.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
		btn.BackgroundTransparency = 0.30
		btn.Text = ""
		btn.AutoButtonColor = false
		btn.Parent = topBarPillRow
		makeCorner(btn, 999)
		local ring = makeStroke(btn, 1.4, Color3.new(1, 1, 1))
		ring.Transparency = 0.85

		btn.MouseEnter:Connect(function()
			btn.BackgroundTransparency = 0.16
		end)
		btn.MouseLeave:Connect(function()
			btn.BackgroundTransparency = 0.30
		end)
		return btn
	end

	local bpBtn = makeTopBarCircleButton("TopBarBackpackButton", 1)
	do
		local handle = Instance.new("Frame")
		handle.Name = "Handle"
		handle.Size = UDim2.fromScale(0.24, 0.14)
		handle.Position = UDim2.fromScale(0.38, 0.19)
		handle.BackgroundTransparency = 1
		handle.Active = false
		handle.Interactable = false
		handle.Parent = bpBtn
		makeCorner(handle, 3)
		makeStroke(handle, 1.8, Color3.new(1, 1, 1))

		local packBody = Instance.new("Frame")
		packBody.Name = "PackBody"
		packBody.Size = UDim2.fromScale(0.44, 0.48)
		packBody.Position = UDim2.fromScale(0.28, 0.30)
		packBody.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
		packBody.BackgroundTransparency = 0.55
		packBody.Active = false
		packBody.Interactable = false
		packBody.Parent = bpBtn
		makeCorner(packBody, 5)
		makeStroke(packBody, 1.8, Color3.new(1, 1, 1))

		local clasp = Instance.new("Frame")
		clasp.Name = "Clasp"
		clasp.Size = UDim2.fromScale(0.32, 0.12)
		clasp.Position = UDim2.fromScale(0.34, 0.24)
		clasp.BackgroundColor3 = Color3.new(1, 1, 1)
		clasp.BackgroundTransparency = 0.10
		clasp.BorderSizePixel = 0
		clasp.Active = false
		clasp.Interactable = false
		clasp.Parent = packBody
		makeCorner(clasp, 2)

		local pocket = Instance.new("Frame")
		pocket.Name = "Pocket"
		pocket.Size = UDim2.fromScale(0.66, 0.42)
		pocket.Position = UDim2.fromScale(0.17, 0.48)
		pocket.BackgroundTransparency = 1
		pocket.Active = false
		pocket.Interactable = false
		pocket.Parent = packBody
		makeCorner(pocket, 3)
		makeStroke(pocket, 1.6, Color3.new(1, 1, 1))
	end

	local btn = makeTopBarCircleButton("TopBarSettingsButton", 2)
	btn.Text = "⚙️"
	btn.TextColor3 = Color3.fromRGB(238, 244, 255)
	btn.TextSize = 20
	settingsTopBtn = btn
end

do
	local function syncTopBarButtonSize()
		local ti = GuiService.TopbarInset
		local guiH = topBarGui.AbsoluteSize.Y
		local barH = if ti and ti.Height >= 32 and ti.Height <= 72 then ti.Height
			elseif guiH >= 32 and guiH <= 72 then guiH
			else 46
		local sz = math.clamp(math.floor(barH - 8), 32, 42)
		local topY = math.clamp(math.round((barH - sz) * 0.5), 4, 10)
		topBarPillRow.Size = UDim2.fromOffset(sz * 2 + 8, sz)
		topBarPillRow.Position = UDim2.fromOffset(6, topY)
		local bpBtn = topBarPillRow:FindFirstChild("TopBarBackpackButton")
		if bpBtn and bpBtn:IsA("GuiObject") then
			bpBtn.Size = UDim2.fromOffset(sz, sz)
		end
		settingsTopBtn.Size = UDim2.fromOffset(sz, sz)
		settingsTopBtn.TextSize = math.round(sz * 0.52)
	end
	syncTopBarButtonSize()
	topBarGui:GetPropertyChangedSignal("AbsoluteSize"):Connect(syncTopBarButtonSize)
	GuiService:GetPropertyChangedSignal("TopbarInset"):Connect(syncTopBarButtonSize)
end

local topLeftRow = Instance.new("Frame")
topLeftRow.Name = "TopLeftActions"
topLeftRow.Size = UDim2.fromOffset(116, 30)
topLeftRow.Position = UDim2.new(0, 12, 0, 8)
topLeftRow.BackgroundTransparency = 1
topLeftRow.Visible = false
topLeftRow.Parent = gui

local inviteFriendsBtn = Instance.new("TextButton")
inviteFriendsBtn.Name = "InviteFriendsButton"
inviteFriendsBtn.Size = UDim2.fromOffset(112, 28)
inviteFriendsBtn.Position = UDim2.fromOffset(0, 1)
inviteFriendsBtn.BackgroundColor3 = Color3.fromRGB(72, 152, 248)
inviteFriendsBtn.Text = "👥 +10% Boost"
inviteFriendsBtn.TextColor3 = Color3.new(1, 1, 1)
inviteFriendsBtn.Font = Enum.Font.FredokaOne
inviteFriendsBtn.TextScaled = false
inviteFriendsBtn.TextSize = 13
inviteFriendsBtn.Parent = topLeftRow
makeCorner(inviteFriendsBtn, 8)
makeStroke(inviteFriendsBtn, 2)
makeTextStroke(inviteFriendsBtn, 1.6)
makeGradient(inviteFriendsBtn, Color3.fromRGB(102, 186, 255), Color3.fromRGB(48, 114, 218))
inviteFriendsBtn.MouseButton1Click:Connect(function()
	playClickSFX()
	local okCan, canInvite = pcall(function()
		return SocialService:CanSendGameInviteAsync(localPlayer)
	end)
	local okPrompt = false
	if okCan and canInvite then
		okPrompt = pcall(function()
			SocialService:PromptGameInvite(localPlayer)
		end)
	end
	if not (okCan and canInvite and okPrompt) then
		toastUI.show("Friend Invite is only available in live Roblox servers!", Color3.fromRGB(255, 196, 62))
	end
end)

-- Top-Center Biome Entry Banner (leaves Top-Right free for Roblox leaderstats PlayerList!)
local biomeBanner = Instance.new("Frame")
biomeBanner.Name = "BiomeBanner"
biomeBanner.AnchorPoint = Vector2.new(0.5, 0)
biomeBanner.Size = UDim2.fromOffset(400, 58)
biomeBanner.Position = UDim2.new(0.5, 0, 0, 8)
biomeBanner.BackgroundTransparency = 1
biomeBanner.Visible = false
biomeBanner.Parent = gui

local biomeTitleLbl = makeOutlinedLabel(biomeBanner, "Pine Woods 😠", UDim2.new(1, 0, 0.56, 0), UDim2.fromScale(0, 0), Color3.new(1, 1, 1), 2.8)
biomeTitleLbl.TextXAlignment = Enum.TextXAlignment.Center
local biomeRecLbl = makeOutlinedLabel(biomeBanner, "Recommended: 👟 50 Speed", UDim2.new(1, 0, 0.42, 0), UDim2.new(0, 0, 0.56, 0), Color3.new(1, 1, 1), 2.4)
biomeRecLbl.RichText = true
biomeRecLbl.TextXAlignment = Enum.TextXAlignment.Center

local BIOME_BANNER_DISPLAY: { [string]: { title: string, emoji: string } } = {
	PineWoods = { title = "Pine Woods Zone", emoji = "😠" },
	MangroveSwamp = { title = "Swamp Zone", emoji = "😢" },
	SavannaCamp = { title = "Savanna Zone", emoji = "😰" },
	AlpinePeaks = { title = "Alpine Zone", emoji = "😡" },
	VolcanicJungle = { title = "Volcanic Zone", emoji = "😈" },
}

-- Center Top Global Event Banner & Notification Toast
local eventBanner = Instance.new("TextLabel")
eventBanner.Name = "GlobalEventBanner"
eventBanner.AnchorPoint = Vector2.new(0.5, 0)
eventBanner.Size = UDim2.fromOffset(560, 34)
eventBanner.Position = UDim2.new(0.5, 0, 0, 70)
eventBanner.BackgroundColor3 = Color3.fromRGB(34, 24, 52)
eventBanner.TextColor3 = Color3.fromRGB(255, 214, 64)
eventBanner.Font = Enum.Font.FredokaOne
eventBanner.TextScaled = true
eventBanner.Visible = false
eventBanner.Parent = gui
makeCorner(eventBanner, 10)
local eventBannerStroke = makeStroke(eventBanner, 2.5, Color3.fromRGB(255, 214, 64))
makeTextStroke(eventBanner, 2.2)

local crateAnnounceFeed = Instance.new("Frame")
crateAnnounceFeed.Name = "CrateSpawnBanner"
crateAnnounceFeed.AnchorPoint = Vector2.new(0.5, 0)
crateAnnounceFeed.Size = UDim2.fromOffset(780, 0)
crateAnnounceFeed.AutomaticSize = Enum.AutomaticSize.Y
crateAnnounceFeed.Position = UDim2.new(0.5, 0, 0, 56)
crateAnnounceFeed.BackgroundTransparency = 1
crateAnnounceFeed.ZIndex = 19
crateAnnounceFeed.Visible = false
crateAnnounceFeed.Parent = gui

-- Topmost ScreenGui Popup Notification Stack (renders above ALL modals, TopBar, & Admin overlay)
local toastUI: {
	stack: Frame,
	latestLabel: TextLabel,
	show: (string, Color3?) -> (),
	isVisible: () -> boolean,
}
do
	local popupGui = Instance.new("ScreenGui")
	popupGui.Name = "PopupToastGui"
	popupGui.ResetOnSpawn = false
	popupGui.IgnoreGuiInset = false
	popupGui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	popupGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	popupGui.DisplayOrder = 999
	popupGui.Parent = playerGui

	local popupStack = Instance.new("Frame")
	popupStack.Name = "PopupStack"
	popupStack.AnchorPoint = Vector2.new(0.5, 0)
	popupStack.Size = UDim2.fromOffset(620, 150)
	popupStack.Position = UDim2.new(0.5, 0, 0, 48)
	popupStack.BackgroundTransparency = 1
	popupStack.Active = false
	popupStack.Interactable = false
	popupStack.Parent = popupGui

	local stackLayout = Instance.new("UIListLayout")
	stackLayout.FillDirection = Enum.FillDirection.Vertical
	stackLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	stackLayout.VerticalAlignment = Enum.VerticalAlignment.Top
	stackLayout.Padding = UDim.new(0, 6)
	stackLayout.SortOrder = Enum.SortOrder.LayoutOrder
	stackLayout.Parent = popupStack

	local compatLabel = Instance.new("TextLabel")
	compatLabel.Name = "ToastLabel"
	compatLabel.Size = UDim2.fromOffset(460, 30)
	compatLabel.BackgroundTransparency = 1
	compatLabel.Text = ""
	compatLabel.Visible = false
	compatLabel.Active = false
	compatLabel.Interactable = false
	compatLabel.Parent = popupGui

	local function playDenySFX()
		local s = Instance.new("Sound")
		s.SoundId = SoundConfig.SFX.ButtonClick
		local sfxGroup = SoundService:FindFirstChild(SoundConfig.GROUPS.SFX)
		if sfxGroup and sfxGroup:IsA("SoundGroup") then
			s.SoundGroup = sfxGroup
		end
		s.PlaybackSpeed = 0.74
		s.Volume = 0.55
		s.Parent = SoundService
		s:Play()
		game:GetService("Debris"):AddItem(s, 4)
		s.Ended:Connect(function()
			if s.Parent then
				s:Destroy()
			end
		end)
	end

	type PopupEntry = {
		rawMsg: string,
		wrap: Frame,
		pill: Frame,
		pillStroke: UIStroke,
		lbl: TextLabel,
		lblStroke: UIStroke,
		scale: UIScale,
		serial: number,
	}

	local activeEntries: { PopupEntry } = {}
	local orderSeq = 0

	local function pruneEntries()
		for i = #activeEntries, 1, -1 do
			if not activeEntries[i].wrap.Parent then
				table.remove(activeEntries, i)
			end
		end
	end

	local function shakePill(pill: Frame, entry: PopupEntry, curSerial: number)
		task.spawn(function()
			for _, offsetX in ipairs({ -7, 7, -4, 0 }) do
				if not pill.Parent or entry.serial ~= curSerial then
					return
				end
				TweenService:Create(pill, TweenInfo.new(0.04, Enum.EasingStyle.Linear), {
					Position = UDim2.new(0.5, offsetX, 0.5, 0),
				}):Play()
				task.wait(0.04)
			end
		end)
	end

	local function scheduleDismiss(entry: PopupEntry, curSerial: number)
		task.delay(2.5, function()
			if entry.serial ~= curSerial or not entry.wrap.Parent then
				return
			end
			TweenService:Create(entry.pill, TweenInfo.new(0.28, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
				Position = UDim2.new(0.5, 0, 0.5, -12),
				BackgroundTransparency = 1,
			}):Play()
			TweenService:Create(entry.pillStroke, TweenInfo.new(0.28, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
				Transparency = 1,
			}):Play()
			TweenService:Create(entry.lbl, TweenInfo.new(0.28, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
				TextTransparency = 1,
			}):Play()
			TweenService:Create(entry.lblStroke, TweenInfo.new(0.28, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
				Transparency = 1,
			}):Play()
			task.wait(0.30)
			if entry.serial == curSerial and entry.wrap.Parent then
				entry.wrap:Destroy()
				pruneEntries()
			end
		end)
	end

	local function showPopup(rawMsg: string, rawColor: Color3?)
		local msgStr = tostring(rawMsg or "")
		if msgStr == "" then
			return
		end
		local col = if typeof(rawColor) == "Color3" then rawColor else Color3.new(1, 1, 1)
		local isWarnOrErr = (col.R > 0.85 and col.G <= 0.81 and col.B < 0.65)
		if isWarnOrErr then
			playDenySFX()
		end

		local startsWithTag = string.sub(msgStr, 1, 3) == "⚠"
			or string.sub(msgStr, 1, 3) == "❌"
			or string.sub(msgStr, 1, 4) == "🔒"
			or string.sub(msgStr, 1, 3) == "⚡"
			or string.sub(msgStr, 1, 4) == "🚫"
			or string.sub(msgStr, 1, 3) == "✅"
		local displayMsg = msgStr
		if isWarnOrErr and not startsWithTag then
			displayMsg = (if col.G < 0.50 then "❌ " else "⚠️ ") .. msgStr
		end

		compatLabel.Text = displayMsg
		compatLabel.TextColor3 = col

		pruneEntries()
		local newest = activeEntries[#activeEntries]
		if newest and newest.rawMsg == msgStr and newest.wrap.Parent then
			newest.serial += 1
			local curSerial = newest.serial
			newest.pill.BackgroundTransparency = 0.08
			newest.pillStroke.Transparency = 0
			newest.pillStroke.Color = col
			newest.lbl.Text = displayMsg
			newest.lbl.TextTransparency = 0
			newest.lbl.TextColor3 = col:Lerp(Color3.new(1, 1, 1), 0.18)
			newest.lblStroke.Transparency = 0
			newest.pill.Position = UDim2.fromScale(0.5, 0.5)
			newest.scale.Scale = 0.88
			TweenService:Create(newest.scale, TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
				Scale = 1.0,
			}):Play()
			if isWarnOrErr then
				shakePill(newest.pill, newest, curSerial)
			end
			scheduleDismiss(newest, curSerial)
			return
		end

		while #activeEntries >= 3 do
			local oldest = table.remove(activeEntries, 1)
			if oldest and oldest.wrap.Parent then
				oldest.wrap:Destroy()
			end
		end

		orderSeq += 1
		local wrap = Instance.new("Frame")
		wrap.Name = "PopupEntry_" .. tostring(orderSeq)
		wrap.LayoutOrder = orderSeq
		wrap.Size = UDim2.new(1, 0, 0, 38)
		wrap.BackgroundTransparency = 1
		wrap.Active = false
		wrap.Interactable = false
		wrap.Parent = popupStack

		local pill = Instance.new("Frame")
		pill.Name = "PopupPill"
		pill.AnchorPoint = Vector2.new(0.5, 0.5)
		pill.Position = UDim2.fromScale(0.5, 0.5)
		pill.Size = UDim2.fromOffset(0, 36)
		pill.AutomaticSize = Enum.AutomaticSize.X
		pill.BackgroundColor3 = Color3.fromRGB(16, 18, 26)
		pill.BackgroundTransparency = 0.08
		pill.Active = false
		pill.Interactable = false
		pill.Parent = wrap
		makeCorner(pill, 10)
		local pillStroke = makeStroke(pill, 2.4, col)

		local pPad = Instance.new("UIPadding")
		pPad.PaddingLeft = UDim.new(0, 16)
		pPad.PaddingRight = UDim.new(0, 16)
		pPad.PaddingTop = UDim.new(0, 4)
		pPad.PaddingBottom = UDim.new(0, 4)
		pPad.Parent = pill

		local pMax = Instance.new("UISizeConstraint")
		pMax.MaxSize = Vector2.new(590, 44)
		pMax.Parent = pill

		local pScale = Instance.new("UIScale")
		pScale.Scale = 0.74
		pScale.Parent = pill

		local lbl = Instance.new("TextLabel")
		lbl.Name = "PopupText"
		lbl.AutomaticSize = Enum.AutomaticSize.X
		lbl.Size = UDim2.fromOffset(0, 26)
		lbl.BackgroundTransparency = 1
		lbl.Font = Enum.Font.FredokaOne
		lbl.TextSize = 20
		lbl.TextColor3 = col:Lerp(Color3.new(1, 1, 1), 0.18)
		lbl.Text = displayMsg
		lbl.TextWrapped = false
		lbl.TextTruncate = Enum.TextTruncate.AtEnd
		lbl.Active = false
		lbl.Interactable = false
		lbl.Parent = pill
		local lblStroke = makeTextStroke(lbl, 2.6, Color3.fromRGB(10, 12, 16))
		local lMax = Instance.new("UISizeConstraint")
		lMax.MaxSize = Vector2.new(556, 30)
		lMax.Parent = lbl

		local entry: PopupEntry = {
			rawMsg = msgStr,
			wrap = wrap,
			pill = pill,
			pillStroke = pillStroke,
			lbl = lbl,
			lblStroke = lblStroke,
			scale = pScale,
			serial = 1,
		}
		table.insert(activeEntries, entry)

		TweenService:Create(pScale, TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
			Scale = 1.0,
		}):Play()
		if isWarnOrErr then
			shakePill(pill, entry, entry.serial)
		end
		scheduleDismiss(entry, entry.serial)
	end

	toastUI = {
		stack = popupStack,
		latestLabel = compatLabel,
		show = showPopup,
		isVisible = function()
			pruneEntries()
			return #activeEntries > 0
		end,
	}
end

-- Danger Red Edge Vignette & Bold "RUN!" Chase Banner (responsive across all aspect ratios)
local dangerOverlayGui = Instance.new("ScreenGui")
dangerOverlayGui.Name = "DangerOverlayHUD"
dangerOverlayGui.ResetOnSpawn = false
dangerOverlayGui.IgnoreGuiInset = true
dangerOverlayGui.DisplayOrder = 15
dangerOverlayGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
dangerOverlayGui.Parent = playerGui

local runVignette = Instance.new("Frame")
runVignette.Name = "RunDangerVignette"
runVignette.Size = UDim2.fromScale(1, 1)
runVignette.Position = UDim2.fromScale(0, 0)
runVignette.BackgroundTransparency = 1
runVignette.Visible = false
runVignette.Parent = dangerOverlayGui

local runTint = Instance.new("Frame")
runTint.Name = "RunTint"
runTint.Size = UDim2.fromScale(1, 1)
runTint.Position = UDim2.fromScale(0, 0)
runTint.BackgroundColor3 = Color3.fromRGB(235, 24, 32)
runTint.BorderSizePixel = 0
runTint.BackgroundTransparency = 0.88
runTint.ZIndex = 1
runTint.Parent = runVignette

local runEdgeStrips: { { bar: Frame, grad: UIGradient } } = {}
do
	local edgeDefs = {
		{ size = UDim2.new(1, 0, 0.35, 0), pos = UDim2.fromScale(0, 0), rot = 90 },
		{ size = UDim2.new(1, 0, 0.35, 0), pos = UDim2.fromScale(0, 0.65), rot = 270 },
		{ size = UDim2.new(0.28, 0, 1, 0), pos = UDim2.fromScale(0, 0), rot = 0 },
		{ size = UDim2.new(0.28, 0, 1, 0), pos = UDim2.fromScale(0.72, 0), rot = 180 },
	}
	for idx, ed in ipairs(edgeDefs) do
		local bar = Instance.new("Frame")
		bar.Name = "RunEdge_" .. idx
		bar.Size = ed.size
		bar.Position = ed.pos
		bar.BackgroundColor3 = Color3.fromRGB(255, 18, 30)
		bar.BorderSizePixel = 0
		bar.ZIndex = 2
		bar.Parent = runVignette
		local gr = Instance.new("UIGradient")
		gr.Rotation = ed.rot
		gr.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0.0, 0.08),
			NumberSequenceKeypoint.new(0.55, 0.65),
			NumberSequenceKeypoint.new(1.0, 1.0),
		})
		gr.Parent = bar
		table.insert(runEdgeStrips, { bar = bar, grad = gr })
	end
end

local runAlertBanner = Instance.new("TextLabel")
runAlertBanner.Name = "RunAlertBanner"
runAlertBanner.AnchorPoint = Vector2.new(0.5, 0)
runAlertBanner.Size = UDim2.fromOffset(200, 52)
runAlertBanner.Position = UDim2.new(0.5, 0, 0, 56)
runAlertBanner.BackgroundColor3 = Color3.fromRGB(64, 28, 36)
runAlertBanner.Text = "RUN!"
runAlertBanner.TextColor3 = Color3.new(1, 1, 1)
runAlertBanner.Font = Enum.Font.FredokaOne
runAlertBanner.TextScaled = true
runAlertBanner.ZIndex = 20
runAlertBanner.Visible = false
runAlertBanner.Parent = dangerOverlayGui
makeCorner(runAlertBanner, 10)
makeStroke(runAlertBanner, 3.5, Color3.fromRGB(255, 42, 54))
makeTextStroke(runAlertBanner, 3.0)
local isPoacherChasing = false

local rescueSuccessLbl = makeOutlinedLabel(gui, "", UDim2.fromOffset(580, 48), UDim2.new(0.5, 0, 0, 96), Color3.fromRGB(118, 255, 148), 3.4)
rescueSuccessLbl.Name = "RescueSuccessLabel"
rescueSuccessLbl.AnchorPoint = Vector2.new(0.5, 0)
rescueSuccessLbl.ZIndex = 22
rescueSuccessLbl.Visible = false

-- ============================================================================
-- 2. LEFT STACK: CLEAN 2x2 GLOSSY ICON GRID + SLOW MODE (Images 2–7)
-- ============================================================================
local leftStack = Instance.new("Frame")
leftStack.Name = "LeftActionStack"
leftStack.AnchorPoint = Vector2.new(0, 0.5)
leftStack.Size = UDim2.fromOffset(142, 186)
leftStack.Position = UDim2.new(0, 14, 0.44, 0)
leftStack.BackgroundTransparency = 1
leftStack.Parent = gui

local leftUI: {
	rebirthBtn: TextButton,
	shopBtn: TextButton,
	indexBtn: TextButton,
	dailyBtn: TextButton,
	afkBtn: TextButton?,
	afkTimerBtn: TextButton?,
	afkTimerLbl: TextLabel?,
	rebirthBadge: Frame?,
	shopBadge: TextLabel?,
	indexBadge: TextLabel?,
	dailyBadge: TextLabel?,
	afkBadge: TextLabel?,
	petsBadge: TextLabel?,
	cratesBadge: TextLabel?,
	managePetsBtn: TextButton?,
	treadPromoStack: Frame?,
	treadShopBtn: TextButton?,
	refreshLeftTreadmillMode: (() -> ())?,
	onTreadmillLocal: boolean?,
	refreshRebirthBadge: (() -> ())?,
	refreshRideBest: (() -> ())?,
	clearInvPool: (() -> ())?,
	drawerDirty: boolean?,
	drawerOpen: boolean?,
	syncTopCenterOffset: (() -> ())?,
}
do
	local function makeLeftIconButton(name: string, assetId: string, labelText: string, col: number, row: number, initialBadge: string?): (TextButton, TextLabel?)
		local btn = Instance.new("TextButton")
		btn.Name = name
		btn.Size = UDim2.fromOffset(66, 74)
		btn.Position = UDim2.fromOffset(col * 72, row * 76)
		btn.BackgroundTransparency = 1
		btn.Text = ""
		btn.AutoButtonColor = true
		btn.Parent = leftStack

		local iconImg = Instance.new("ImageLabel")
		iconImg.Name = "Icon"
		iconImg.Size = UDim2.fromOffset(46, 46)
		iconImg.Position = UDim2.fromOffset(10, 2)
		iconImg.BackgroundTransparency = 1
		iconImg.Image = assetId
		iconImg.ScaleType = Enum.ScaleType.Fit
		iconImg.Parent = btn
		makeCorner(iconImg, 6)

		local lbl = makeOutlinedLabel(btn, labelText, UDim2.fromOffset(68, 18), UDim2.fromOffset(-1, 52), Color3.new(1, 1, 1), 2.2)
		lbl.TextScaled = false
		lbl.TextSize = 13
		lbl.TextXAlignment = Enum.TextXAlignment.Center

		local badge: TextLabel? = nil
		if initialBadge ~= nil then
			local b = Instance.new("TextLabel")
			b.Name = "Badge"
			b.Size = UDim2.fromOffset(20, 20)
			b.Position = UDim2.fromOffset(46, -2)
			b.BackgroundColor3 = Color3.fromRGB(228, 38, 38)
			b.Text = initialBadge
			b.TextColor3 = Color3.new(1, 1, 1)
			b.Font = Enum.Font.FredokaOne
			b.TextScaled = true
			b.ZIndex = 3
			b.Parent = btn
			makeCorner(b, 10)
			makeStroke(b, 1.8)
			makeTextStroke(b, 1.4)
			badge = b
		end
		return btn, badge
	end

	local rebirthBtn = makeLeftIconButton("RebirthButton", RewardConfig.ICONS.Rebirth, "Rebirth", 0, 0, nil)
	local rebirthDot = Instance.new("Frame")
	rebirthDot.Name = "RebirthDotBadge"
	rebirthDot.Size = UDim2.fromOffset(14, 14)
	rebirthDot.Position = UDim2.fromOffset(48, 0)
	rebirthDot.BackgroundColor3 = Color3.fromRGB(238, 38, 48)
	rebirthDot.ZIndex = 4
	rebirthDot.Visible = false
	rebirthDot.Parent = rebirthBtn
	makeCorner(rebirthDot, 7)
	makeStroke(rebirthDot, 2.0, Color3.fromRGB(16, 18, 24))

	local shopBtn, shopBadge = makeLeftIconButton("ShopButton", RewardConfig.ICONS.Shop, "Shop", 1, 0, "!")
	local indexBtn, indexBadge = makeLeftIconButton("IndexButton", RewardConfig.ICONS.Index, "Index", 0, 1, "1")
	local dailyBtn, dailyBadge = makeLeftIconButton("DailyButton", RewardConfig.ICONS.Daily, "Daily", 1, 1, "!")
	if indexBadge then indexBadge.Visible = false end

	-- Slow Mode Switch Row directly below the 2x2 icons
	local slowSwitchTrack = Instance.new("TextButton")
	slowSwitchTrack.Name = "SlowModeSwitch"
	slowSwitchTrack.Size = UDim2.fromOffset(50, 24)
	slowSwitchTrack.Position = UDim2.fromOffset(4, 156)
	slowSwitchTrack.BackgroundColor3 = Color3.fromRGB(56, 72, 22)
	slowSwitchTrack.Text = ""
	slowSwitchTrack.Parent = leftStack
	makeCorner(slowSwitchTrack, 6)
	makeStroke(slowSwitchTrack, 2.0)

	local slowKnob = Instance.new("Frame")
	slowKnob.Size = UDim2.fromOffset(18, 16)
	slowKnob.Position = UDim2.fromOffset(4, 4)
	slowKnob.BackgroundColor3 = Color3.fromRGB(218, 46, 46)
	slowKnob.Parent = slowSwitchTrack
	makeCorner(slowKnob, 4)
	makeStroke(slowKnob, 1.8)

	local slowText = makeOutlinedLabel(leftStack, "Slow Mode", UDim2.fromOffset(80, 24), UDim2.fromOffset(60, 156), Color3.new(1, 1, 1), 1.8)
	slowText.TextScaled = false
	slowText.TextSize = 13
	slowText.TextXAlignment = Enum.TextXAlignment.Left

	local function updateSlowModeVisual(on: boolean)
		slowKnob.Position = if on then UDim2.fromOffset(28, 4) else UDim2.fromOffset(4, 4)
		slowKnob.BackgroundColor3 = if on then Color3.fromRGB(72, 224, 72) else Color3.fromRGB(218, 46, 46)
	end

	slowSwitchTrack.MouseButton1Click:Connect(function()
		localPlayer:SetAttribute("ToggleSlowModeRequest", not (localPlayer:GetAttribute("ToggleSlowModeRequest") == true))
	end)
	localPlayer.AttributeChanged:Connect(function(attr)
		if attr == "SlowMode" then
			updateSlowModeVisual(localPlayer:GetAttribute("SlowMode") == true)
		end
	end)

	local function refreshRebirthBadge()
		if not profile then
			rebirthDot.Visible = false
			return
		end
		local curReb = profile.rebirths or 0
		local reqSpd = math.floor(GameConfig.ECONOMY.REBIRTH_BASE_SPEED * math.pow(2.1, curReb))
		local reqCoins = math.floor(GameConfig.ECONOMY.REBIRTH_BASE_COINS * math.pow(GameConfig.ECONOMY.REBIRTH_GROWTH, curReb))
		local curCoins = tonumber(localPlayer:GetAttribute("Coins"))
		local effectiveCoins = if curCoins ~= nil and curCoins < profile.coins then curCoins else profile.coins
		rebirthDot.Visible = (profile.speedStat >= reqSpd) and (effectiveCoins >= reqCoins)
	end

	-- Treadmill Left Promo Stack (shown on left instead of LeftActionStack while training on Treadmill)
	local treadPromoStack = Instance.new("Frame")
	treadPromoStack.Name = "TreadmillPromoStack"
	treadPromoStack.AnchorPoint = Vector2.new(0, 0.5)
	treadPromoStack.Size = UDim2.fromOffset(174, 184)
	treadPromoStack.Position = UDim2.new(0, 14, 0.44, 0)
	treadPromoStack.BackgroundTransparency = 1
	treadPromoStack.Visible = false
	treadPromoStack.Parent = gui

	do
		local tpLayout = Instance.new("UIListLayout")
		tpLayout.FillDirection = Enum.FillDirection.Vertical
		tpLayout.VerticalAlignment = Enum.VerticalAlignment.Bottom
		tpLayout.Padding = UDim.new(0, 6)
		tpLayout.SortOrder = Enum.SortOrder.LayoutOrder
		tpLayout.Parent = treadPromoStack
	end

	-- Card 1: Dismissible VIP Speed & Cash Pass Promo (matching reference top blue card + red X)
	local promoDismissedThisVisit = false
	local topPromoCard = Instance.new("TextButton")
	topPromoCard.Name = "TopBoostPromoCard"
	topPromoCard.LayoutOrder = 1
	topPromoCard.Size = UDim2.fromOffset(174, 48)
	topPromoCard.BackgroundColor3 = Color3.new(1, 1, 1)
	topPromoCard.Text = ""
	topPromoCard.AutoButtonColor = true
	topPromoCard.Parent = treadPromoStack
	makeCorner(topPromoCard, 10)
	makeStroke(topPromoCard, 2.4)
	makeGradient(topPromoCard, Color3.fromRGB(54, 184, 255), Color3.fromRGB(24, 100, 220))

	local topCardIcon = makeOutlinedLabel(topPromoCard, "👟", UDim2.fromOffset(38, 38), UDim2.fromOffset(6, 5), Color3.fromRGB(255, 224, 92), 1.8)
	topCardIcon.Interactable = false
	local topCardTitle = makeOutlinedLabel(topPromoCard, "VIP 1.5x Speed", UDim2.new(1, -56, 0, 20), UDim2.fromOffset(48, 4), Color3.fromRGB(162, 246, 255), 1.8)
	topCardTitle.TextXAlignment = Enum.TextXAlignment.Left
	topCardTitle.TextScaled = false
	topCardTitle.TextSize = 14
	topCardTitle.Interactable = false
	local topCardSub = makeOutlinedLabel(topPromoCard, "+50% Cash • " .. tostring(MonetizationConfig.GAME_PASSES.VIP.priceRobux) .. " R$", UDim2.new(1, -56, 0, 16), UDim2.fromOffset(48, 25), Color3.fromRGB(255, 226, 98), 1.6)
	topCardSub.TextXAlignment = Enum.TextXAlignment.Left
	topCardSub.TextScaled = false
	topCardSub.TextSize = 11
	topCardSub.Interactable = false

	local topPromoCloseBtn = Instance.new("TextButton")
	topPromoCloseBtn.Name = "DismissBtn"
	topPromoCloseBtn.Size = UDim2.fromOffset(20, 20)
	topPromoCloseBtn.Position = UDim2.new(1, -16, 0, -4)
	topPromoCloseBtn.BackgroundColor3 = Color3.fromRGB(224, 42, 48)
	topPromoCloseBtn.Text = "X"
	topPromoCloseBtn.TextColor3 = Color3.new(1, 1, 1)
	topPromoCloseBtn.Font = Enum.Font.FredokaOne
	topPromoCloseBtn.TextSize = 12
	topPromoCloseBtn.ZIndex = 5
	topPromoCloseBtn.Parent = topPromoCard
	makeCorner(topPromoCloseBtn, 6)
	makeStroke(topPromoCloseBtn, 1.8)
	makeTextStroke(topPromoCloseBtn, 1.4)
	topPromoCloseBtn.MouseButton1Click:Connect(function()
		playClickSFX()
		promoDismissedThisVisit = true
		topPromoCard.Visible = false
	end)
	topPromoCard.MouseButton1Click:Connect(function()
		playClickSFX()
		Remotes.Get("PromptGamePass"):FireServer("VIP")
	end)

	-- Card 2: Coral-Red Glossy "Shop" Button (matching reference middle Shop bar)
	local treadShopBtn = Instance.new("TextButton")
	treadShopBtn.Name = "TreadmillShopButton"
	treadShopBtn.LayoutOrder = 2
	treadShopBtn.Size = UDim2.fromOffset(174, 48)
	treadShopBtn.BackgroundColor3 = Color3.new(1, 1, 1)
	treadShopBtn.Text = ""
	treadShopBtn.AutoButtonColor = true
	treadShopBtn.Parent = treadPromoStack
	makeCorner(treadShopBtn, 10)
	makeStroke(treadShopBtn, 2.6)
	makeGradient(treadShopBtn, Color3.fromRGB(255, 96, 96), Color3.fromRGB(204, 34, 44))
	do
		local icon = makeOutlinedLabel(treadShopBtn, "🛒", UDim2.fromOffset(32, 32), UDim2.fromOffset(16, 8), Color3.new(1, 1, 1), 1.6)
		icon.Interactable = false
		local txt = makeOutlinedLabel(treadShopBtn, "Shop", UDim2.new(1, -56, 0, 30), UDim2.fromOffset(52, 9), Color3.new(1, 1, 1), 2.4)
		txt.TextXAlignment = Enum.TextXAlignment.Left
		txt.TextScaled = false
		txt.TextSize = 22
		txt.Interactable = false
	end

	-- Card 3: Electric Cyan Multiplier Speed GamePass Card (2x -> 4x -> 16x Speed + Speed Aura)
	local speedPassCard = Instance.new("TextButton")
	speedPassCard.Name = "SpeedPassPromoCard"
	speedPassCard.LayoutOrder = 3
	speedPassCard.Size = UDim2.fromOffset(174, 76)
	speedPassCard.BackgroundColor3 = Color3.new(1, 1, 1)
	speedPassCard.Text = ""
	speedPassCard.AutoButtonColor = true
	speedPassCard.Parent = treadPromoStack
	makeCorner(speedPassCard, 11)
	makeStroke(speedPassCard, 2.8)
	local speedPassGrad = makeGradient(speedPassCard, Color3.fromRGB(78, 244, 255), Color3.fromRGB(14, 162, 232))

	local spBolt = makeOutlinedLabel(speedPassCard, "⚡", UDim2.fromOffset(48, 48), UDim2.fromOffset(62, 4), Color3.fromRGB(255, 214, 56), 2.0)
	spBolt.ZIndex = 2
	spBolt.Interactable = false
	local spTitle = makeOutlinedLabel(speedPassCard, "16x Speed", UDim2.new(1, -12, 0, 28), UDim2.fromOffset(6, 6), Color3.new(1, 1, 1), 2.6)
	spTitle.TextScaled = false
	spTitle.TextSize = 23
	spTitle.ZIndex = 3
	spTitle.Interactable = false
	local spSub = makeOutlinedLabel(speedPassCard, "+ Speed Aura", UDim2.new(1, -12, 0, 15), UDim2.fromOffset(6, 33), Color3.fromRGB(238, 252, 255), 1.8)
	spSub.TextScaled = false
	spSub.TextSize = 12
	spSub.ZIndex = 3
	spSub.Interactable = false
	local spPrice = makeOutlinedLabel(speedPassCard, "ONLY 199 R$", UDim2.new(1, -12, 0, 20), UDim2.fromOffset(6, 51), Color3.new(1, 1, 1), 2.2)
	spPrice.TextScaled = false
	spPrice.TextSize = 15
	spPrice.ZIndex = 3
	spPrice.Interactable = false

	local activeSpeedPassKey = "DoubleSpeed"
	local function refreshPromoPassCard()
		local ownsVip = localPlayer:GetAttribute("OwnsPass_VIP") == true
		topPromoCard.Visible = (not ownsVip) and (not promoDismissedThisVisit)

		local owns2x = localPlayer:GetAttribute("OwnsPass_DoubleSpeed") == true
		local owns4x = localPlayer:GetAttribute("OwnsPass_QuadSpeed") == true
		local owns16x = localPlayer:GetAttribute("OwnsPass_HyperSpeed") == true

		if not owns2x then
			activeSpeedPassKey = "DoubleSpeed"
			spTitle.Text = "2x Speed"
			spSub.Text = "+ Speed Aura"
			spPrice.Text = "ONLY " .. tostring(MonetizationConfig.GAME_PASSES.DoubleSpeed.priceRobux) .. " R$"
			speedPassGrad.Color = ColorSequence.new(Color3.fromRGB(78, 244, 255), Color3.fromRGB(14, 162, 232))
		elseif not owns4x then
			activeSpeedPassKey = "QuadSpeed"
			spTitle.Text = "4x Speed"
			spSub.Text = "+ Speed Aura"
			spPrice.Text = "ONLY " .. tostring(MonetizationConfig.GAME_PASSES.QuadSpeed.priceRobux) .. " R$"
			speedPassGrad.Color = ColorSequence.new(Color3.fromRGB(78, 244, 255), Color3.fromRGB(14, 162, 232))
		elseif not owns16x then
			activeSpeedPassKey = "HyperSpeed"
			spTitle.Text = "16x Speed"
			spSub.Text = "+ Speed Aura"
			spPrice.Text = "ONLY " .. tostring(MonetizationConfig.GAME_PASSES.HyperSpeed.priceRobux) .. " R$"
			speedPassGrad.Color = ColorSequence.new(Color3.fromRGB(78, 244, 255), Color3.fromRGB(14, 162, 232))
		else
			activeSpeedPassKey = ""
			spTitle.Text = "MAX SPEED!"
			spSub.Text = "All Speed Passes Active"
			spPrice.Text = "OWNED"
			speedPassGrad.Color = ColorSequence.new(Color3.fromRGB(98, 244, 118), Color3.fromRGB(36, 174, 62))
		end
	end

	speedPassCard.MouseButton1Click:Connect(function()
		playClickSFX()
		if activeSpeedPassKey ~= "" then
			Remotes.Get("PromptGamePass"):FireServer(activeSpeedPassKey)
		else
			toastUI.show("You already own all Speed Multiplier Game Passes!", Color3.fromRGB(118, 255, 148))
		end
	end)

	local function refreshLeftTreadmillMode(resetDismiss: boolean?)
		if resetDismiss then
			promoDismissedThisVisit = false
		end
		local showSideHud = (currentModal == nil)
		local isOnTread = (leftUI.onTreadmillLocal == true)
			or (localPlayer:GetAttribute("OnTreadmill") == true)
			or (localPlayer:GetAttribute("ClientOnTreadmill") == true)
		leftStack.Visible = showSideHud and (not isOnTread)
		treadPromoStack.Visible = showSideHud and isOnTread
		if isOnTread then
			refreshPromoPassCard()
		end
	end

	leftUI = {
		rebirthBtn = rebirthBtn,
		shopBtn = shopBtn,
		indexBtn = indexBtn,
		dailyBtn = dailyBtn,
		afkBtn = nil,
		afkTimerBtn = nil,
		afkTimerLbl = nil,
		rebirthBadge = rebirthDot,
		shopBadge = shopBadge,
		indexBadge = indexBadge,
		dailyBadge = dailyBadge,
		afkBadge = nil,
		petsBadge = nil,
		cratesBadge = nil,
		managePetsBtn = nil,
		treadPromoStack = treadPromoStack,
		treadShopBtn = treadShopBtn,
		refreshLeftTreadmillMode = refreshLeftTreadmillMode,
		onTreadmillLocal = false,
		refreshRebirthBadge = refreshRebirthBadge,
		drawerDirty = true,
		drawerOpen = false,
	}
end

-- ============================================================================
-- 3. BOTTOM-LEFT FLOATING SPEED & CASH DISPLAY (No Box, Reference Images 2–7)
-- ============================================================================
local statsCorner = Instance.new("Frame")
statsCorner.Name = "BottomLeftStats"
statsCorner.AnchorPoint = Vector2.new(0, 1)
statsCorner.Size = UDim2.fromOffset(0, 76)
statsCorner.AutomaticSize = Enum.AutomaticSize.XY
statsCorner.Position = UDim2.new(0, 12, 1, -8)
statsCorner.BackgroundTransparency = 1
statsCorner.Active = false
statsCorner.Parent = gui

local speedIconBtn: TextButton, speedValLbl: TextLabel, speedMultLbl: TextLabel
local cashRow: Frame, cashValLbl: TextLabel, cashMultLbl: TextLabel
do
	local statsCornerLayout = Instance.new("UIListLayout")
	statsCornerLayout.FillDirection = Enum.FillDirection.Vertical
	statsCornerLayout.VerticalAlignment = Enum.VerticalAlignment.Bottom
	statsCornerLayout.Padding = UDim.new(0, 2)
	statsCornerLayout.SortOrder = Enum.SortOrder.LayoutOrder
	statsCornerLayout.Parent = statsCorner

	-- 1. Friend Boost Row
	local friendRow = Instance.new("Frame")
	friendRow.Name = "FriendBoostRow"
	friendRow.LayoutOrder = 1
	friendRow.Size = UDim2.fromOffset(0, 18)
	friendRow.AutomaticSize = Enum.AutomaticSize.X
	friendRow.BackgroundTransparency = 1
	friendRow.Active = false
	friendRow.Parent = statsCorner
	local friendLayout = Instance.new("UIListLayout")
	friendLayout.FillDirection = Enum.FillDirection.Horizontal
	friendLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	friendLayout.Padding = UDim.new(0, 4)
	friendLayout.SortOrder = Enum.SortOrder.LayoutOrder
	friendLayout.Parent = friendRow

	local friendLbl = makeOutlinedLabel(friendRow, "Friend Boost: +0%", UDim2.fromOffset(0, 18), UDim2.fromOffset(0, 0), Color3.fromRGB(244, 247, 252), 1.8)
	friendLbl.LayoutOrder = 1
	friendLbl.AutomaticSize = Enum.AutomaticSize.X
	friendLbl.TextScaled = false
	friendLbl.TextSize = 13
	friendLbl.Active = false
	friendLbl.Interactable = false

	local friendPlusBtn = Instance.new("TextButton")
	friendPlusBtn.LayoutOrder = 2
	friendPlusBtn.Size = UDim2.fromOffset(15, 15)
	friendPlusBtn.BackgroundColor3 = Color3.fromRGB(56, 212, 78)
	friendPlusBtn.Text = "+"
	friendPlusBtn.TextColor3 = Color3.new(1, 1, 1)
	friendPlusBtn.Font = Enum.Font.FredokaOne
	friendPlusBtn.TextScaled = true
	friendPlusBtn.Parent = friendRow
	makeCorner(friendPlusBtn, 8)
	makeStroke(friendPlusBtn, 1.4)
	friendPlusBtn.MouseButton1Click:Connect(function()
		playClickSFX()
		local okCan, canInvite = pcall(function()
			return SocialService:CanSendGameInviteAsync(localPlayer)
		end)
		local okPrompt = false
		if okCan and canInvite then
			okPrompt = pcall(function()
				SocialService:PromptGameInvite(localPlayer)
			end)
		end
		if not (okCan and canInvite and okPrompt) then
			toastUI.show("Friend Invite is only available in live Roblox servers!", Color3.fromRGB(255, 196, 62))
		end
	end)

	-- 2. Speed Row
	local speedRow = Instance.new("Frame")
	speedRow.Name = "SpeedRow"
	speedRow.LayoutOrder = 2
	speedRow.Size = UDim2.fromOffset(0, 26)
	speedRow.AutomaticSize = Enum.AutomaticSize.X
	speedRow.BackgroundTransparency = 1
	speedRow.Active = false
	speedRow.Parent = statsCorner
	local speedRowLayout = Instance.new("UIListLayout")
	speedRowLayout.FillDirection = Enum.FillDirection.Horizontal
	speedRowLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	speedRowLayout.Padding = UDim.new(0, 5)
	speedRowLayout.SortOrder = Enum.SortOrder.LayoutOrder
	speedRowLayout.Parent = speedRow

	speedIconBtn = Instance.new("TextButton")
	speedIconBtn.LayoutOrder = 1
	speedIconBtn.Size = UDim2.fromOffset(24, 24)
	speedIconBtn.BackgroundTransparency = 1
	speedIconBtn.Text = "👟"
	speedIconBtn.TextScaled = true
	speedIconBtn.Parent = speedRow
	local speedPlus = Instance.new("TextLabel")
	speedPlus.Size = UDim2.fromOffset(11, 11)
	speedPlus.Position = UDim2.fromOffset(13, 12)
	speedPlus.BackgroundColor3 = Color3.fromRGB(255, 214, 48)
	speedPlus.Text = "+"
	speedPlus.TextColor3 = Color3.fromRGB(16, 18, 22)
	speedPlus.Font = Enum.Font.FredokaOne
	speedPlus.TextScaled = true
	speedPlus.ZIndex = 2
	speedPlus.Interactable = false
	speedPlus.Parent = speedIconBtn
	makeCorner(speedPlus, 4)
	makeStroke(speedPlus, 1.4)

	speedValLbl = makeOutlinedLabel(speedRow, "0", UDim2.fromOffset(0, 26), UDim2.fromOffset(0, 0), Color3.fromRGB(255, 214, 68), 2.8)
	speedValLbl.LayoutOrder = 2
	speedValLbl.AutomaticSize = Enum.AutomaticSize.X
	speedValLbl.TextScaled = false
	speedValLbl.TextSize = 21
	speedValLbl.TextXAlignment = Enum.TextXAlignment.Left
	speedValLbl.Active = false
	speedValLbl.Interactable = false

	speedMultLbl = makeOutlinedLabel(speedRow, "(x1.25)", UDim2.fromOffset(0, 24), UDim2.fromOffset(0, 0), Color3.fromRGB(96, 248, 108), 2.5)
	speedMultLbl.LayoutOrder = 3
	speedMultLbl.AutomaticSize = Enum.AutomaticSize.X
	speedMultLbl.TextScaled = false
	speedMultLbl.TextSize = 17
	speedMultLbl.TextXAlignment = Enum.TextXAlignment.Left
	speedMultLbl.Active = false
	speedMultLbl.Interactable = false

	do
		local srcPill = Instance.new("TextLabel")
		srcPill.Name = "SpeedSourcePill"
		srcPill.LayoutOrder = 4
		srcPill.Size = UDim2.fromOffset(0, 20)
		srcPill.AutomaticSize = Enum.AutomaticSize.X
		srcPill.BackgroundColor3 = Color3.fromRGB(28, 88, 168)
		srcPill.BackgroundTransparency = 0.14
		srcPill.Text = "⚡ x1"
		srcPill.TextColor3 = Color3.new(1, 1, 1)
		srcPill.Font = Enum.Font.FredokaOne
		srcPill.TextSize = 11
		srcPill.Active = false
		srcPill.Interactable = false
		srcPill.Visible = false
		srcPill.Parent = speedRow
		makeCorner(srcPill, 10)
		makeStroke(srcPill, 1.4, Color3.fromRGB(110, 220, 255))
		makeTextStroke(srcPill, 1.4)
		local pPad = Instance.new("UIPadding")
		pPad.PaddingLeft = UDim.new(0, 7)
		pPad.PaddingRight = UDim.new(0, 7)
		pPad.Parent = srcPill
	end

	-- 3. Cash Row
	cashRow = Instance.new("Frame")
	cashRow.Name = "CashRow"
	cashRow.LayoutOrder = 3
	cashRow.Size = UDim2.fromOffset(0, 26)
	cashRow.AutomaticSize = Enum.AutomaticSize.X
	cashRow.BackgroundTransparency = 1
	cashRow.Active = false
	cashRow.Parent = statsCorner
	local cashRowLayout = Instance.new("UIListLayout")
	cashRowLayout.FillDirection = Enum.FillDirection.Horizontal
	cashRowLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	cashRowLayout.Padding = UDim.new(0, 5)
	cashRowLayout.SortOrder = Enum.SortOrder.LayoutOrder
	cashRowLayout.Parent = cashRow

	local cashIconLbl = makeOutlinedLabel(cashRow, "💵", UDim2.fromOffset(24, 24), UDim2.fromOffset(0, 0), Color3.new(1, 1, 1), 1.4)
	cashIconLbl.LayoutOrder = 1
	cashIconLbl.BackgroundTransparency = 1
	cashIconLbl.Active = false
	cashIconLbl.Interactable = false

	cashValLbl = makeOutlinedLabel(cashRow, "$150", UDim2.fromOffset(0, 26), UDim2.fromOffset(0, 0), Color3.fromRGB(76, 248, 86), 2.8)
	cashValLbl.LayoutOrder = 2
	cashValLbl.AutomaticSize = Enum.AutomaticSize.X
	cashValLbl.TextScaled = false
	cashValLbl.TextSize = 21
	cashValLbl.TextXAlignment = Enum.TextXAlignment.Left
	cashValLbl.Active = false
	cashValLbl.Interactable = false

	cashMultLbl = makeOutlinedLabel(cashRow, "(x1)", UDim2.fromOffset(0, 24), UDim2.fromOffset(0, 0), Color3.fromRGB(250, 204, 21), 2.5)
	cashMultLbl.LayoutOrder = 3
	cashMultLbl.AutomaticSize = Enum.AutomaticSize.X
	cashMultLbl.TextScaled = false
	cashMultLbl.TextSize = 17
	cashMultLbl.TextXAlignment = Enum.TextXAlignment.Left
	cashMultLbl.Active = false
	cashMultLbl.Interactable = false
end

-- ============================================================================
-- 4. RIGHT 2x2 GLOSSY ICON GRID + "MY PETS" / "CRATES" DRAWER (Images 2 & 4)
-- ============================================================================
local rightEdgeBtns = Instance.new("Frame")
rightEdgeBtns.Name = "RightEdgeToggles"
rightEdgeBtns.AnchorPoint = Vector2.new(1, 0.5)
rightEdgeBtns.Size = UDim2.fromOffset(142, 156)
rightEdgeBtns.Position = UDim2.new(1, -12, 0.44, 0)
rightEdgeBtns.BackgroundTransparency = 1
rightEdgeBtns.Parent = gui

local rightDrawerWrap = Instance.new("Frame")
rightDrawerWrap.Name = "RightSideDrawer"
rightDrawerWrap.AnchorPoint = Vector2.new(1, 0.5)
rightDrawerWrap.Size = UDim2.fromOffset(276, 312)
rightDrawerWrap.Position = UDim2.new(1, -162, 0.44, 0)
rightDrawerWrap.BackgroundTransparency = 1
rightDrawerWrap.Active = false
rightDrawerWrap.Visible = false
rightDrawerWrap.Parent = gui

local renderRightDrawer: () -> ()
do
	local function makeRightIconSlot(name: string, labelText: string, col: number, row: number): (TextButton, TextLabel)
		local btn = Instance.new("TextButton")
		btn.Name = name
		btn.Size = UDim2.fromOffset(66, 74)
		btn.Position = UDim2.fromOffset(col * 72, row * 76)
		btn.BackgroundTransparency = 1
		btn.Text = ""
		btn.AutoButtonColor = true
		btn.Parent = rightEdgeBtns

		local lbl = makeOutlinedLabel(btn, labelText, UDim2.fromOffset(68, 18), UDim2.fromOffset(-1, 52), Color3.new(1, 1, 1), 2.2)
		lbl.Name = "Label"
		lbl.TextScaled = false
		lbl.TextSize = 13
		lbl.TextXAlignment = Enum.TextXAlignment.Center
		lbl.Interactable = false
		return btn, lbl
	end

	local function makeRightCircleBadge(btn: TextButton, color: Color3): TextLabel
		local b = Instance.new("TextLabel")
		b.Name = "Badge"
		b.Size = UDim2.fromOffset(20, 20)
		b.Position = UDim2.fromOffset(44, -2)
		b.BackgroundColor3 = color
		b.Text = "0"
		b.TextColor3 = Color3.new(1, 1, 1)
		b.Font = Enum.Font.FredokaOne
		b.TextScaled = true
		b.ZIndex = 4
		b.Visible = false
		b.Interactable = false
		b.Parent = btn
		makeCorner(b, 10)
		makeStroke(b, 1.8)
		makeTextStroke(b, 1.4)
		return b
	end

	-- (0, 0) Rewards (AFK Time Rewards moved cleanly to right grid)
	local rewardsEdgeBtn, rewardsLbl = makeRightIconSlot("RewardsEdgeButton", "Rewards", 0, 0)
	rewardsLbl.Position = UDim2.fromOffset(-1, 47)
	rewardsLbl.Size = UDim2.fromOffset(68, 16)
	rewardsLbl.TextSize = 12
	do
		local iconImg = Instance.new("ImageLabel")
		iconImg.Name = "Icon"
		iconImg.Size = UDim2.fromOffset(44, 44)
		iconImg.Position = UDim2.fromOffset(11, 1)
		iconImg.BackgroundTransparency = 1
		iconImg.Image = RewardConfig.ICONS.Gift
		iconImg.ScaleType = Enum.ScaleType.Fit
		iconImg.Interactable = false
		iconImg.Parent = rewardsEdgeBtn
		makeCorner(iconImg, 6)
	end
	local afkTimerLbl = makeOutlinedLabel(rewardsEdgeBtn, "01:00", UDim2.fromOffset(68, 14), UDim2.fromOffset(-1, 61), Color3.fromRGB(255, 224, 98), 1.6)
	afkTimerLbl.Name = "TimerLabel"
	afkTimerLbl.TextScaled = false
	afkTimerLbl.TextSize = 10
	afkTimerLbl.Interactable = false
	local afkBadge = makeRightCircleBadge(rewardsEdgeBtn, Color3.fromRGB(46, 204, 113))
	leftUI.afkBtn = rewardsEdgeBtn
	leftUI.afkTimerBtn = rewardsEdgeBtn
	leftUI.afkTimerLbl = afkTimerLbl
	leftUI.afkBadge = afkBadge

	-- (1, 0) Crates (Growing Crates Drawer)
	local cratesEdgeBtn = makeRightIconSlot("CratesEdgeButton", "Crates", 1, 0)
	do
		local crateEdgeImg = Instance.new("ImageLabel")
		crateEdgeImg.Name = "CrateIcon"
		crateEdgeImg.Size = UDim2.fromOffset(46, 46)
		crateEdgeImg.Position = UDim2.fromOffset(10, 2)
		crateEdgeImg.BackgroundTransparency = 1
		crateEdgeImg.ScaleType = Enum.ScaleType.Fit
		crateEdgeImg.Image = RewardConfig.ICONS.Crate
		crateEdgeImg.Interactable = false
		crateEdgeImg.Parent = cratesEdgeBtn
		makeCorner(crateEdgeImg, 6)
	end
	leftUI.cratesBadge = makeRightCircleBadge(cratesEdgeBtn, Color3.fromRGB(56, 152, 248))

	-- (0, 1) Ride (Quick Ride Best / Dismount)
	local rideEdgeBtn, rideEdgeTag = makeRightIconSlot("RideEdgeButton", "Ride", 0, 1)
	local rideEdgePill = Instance.new("Frame")
	rideEdgePill.Name = "PillBg"
	rideEdgePill.Size = UDim2.fromOffset(46, 46)
	rideEdgePill.Position = UDim2.fromOffset(10, 2)
	rideEdgePill.BackgroundColor3 = Color3.new(1, 1, 1)
	rideEdgePill.Interactable = false
	rideEdgePill.Parent = rideEdgeBtn
	makeCorner(rideEdgePill, 14)
	makeStroke(rideEdgePill, 2.2)
	local rideEdgeGrad = makeGradient(rideEdgePill, Color3.fromRGB(60, 240, 168), Color3.fromRGB(24, 168, 116))
	do
		local rideEdgeIcon = Instance.new("TextLabel")
		rideEdgeIcon.Name = "RideIcon"
		rideEdgeIcon.Size = UDim2.fromOffset(32, 32)
		rideEdgeIcon.AnchorPoint = Vector2.new(0.5, 0.5)
		rideEdgeIcon.Position = UDim2.fromScale(0.5, 0.5)
		rideEdgeIcon.BackgroundTransparency = 1
		rideEdgeIcon.Text = "🐎"
		rideEdgeIcon.TextScaled = true
		rideEdgeIcon.Interactable = false
		rideEdgeIcon.Parent = rideEdgePill
	end

	-- (1, 1) Pets (My Pets Drawer, Image 2 & 4 style)
	local petsEdgeBtn = makeRightIconSlot("PetsEdgeButton", "Pets", 1, 1)
	do
		local petsPill = Instance.new("Frame")
		petsPill.Name = "PillBg"
		petsPill.Size = UDim2.fromOffset(46, 46)
		petsPill.Position = UDim2.fromOffset(10, 2)
		petsPill.BackgroundColor3 = Color3.new(1, 1, 1)
		petsPill.Interactable = false
		petsPill.Parent = petsEdgeBtn
		makeCorner(petsPill, 14)
		makeStroke(petsPill, 2.2)
		makeGradient(petsPill, Color3.fromRGB(255, 174, 206), Color3.fromRGB(255, 108, 164))

		local pawLbl = makeOutlinedLabel(petsPill, "🐾", UDim2.fromOffset(32, 32), UDim2.fromScale(0.5, 0.5), Color3.new(1, 1, 1), 1.8)
		pawLbl.AnchorPoint = Vector2.new(0.5, 0.5)
		pawLbl.Interactable = false
	end
	leftUI.petsBadge = makeRightCircleBadge(petsEdgeBtn, Color3.fromRGB(46, 204, 113))

	-- Collapsible "My Pets" / "Crates" Drawer (Image 4 Style)
	local drawerBox = Instance.new("Frame")
	drawerBox.Name = "DrawerBox"
	drawerBox.Size = UDim2.fromScale(1, 1)
	drawerBox.BackgroundColor3 = Color3.fromRGB(28, 34, 46)
	drawerBox.BackgroundTransparency = 0.03
	drawerBox.Parent = rightDrawerWrap
	makeCorner(drawerBox, 12)
	makeStroke(drawerBox, 3.0, Color3.fromRGB(12, 16, 24))

	local drawerHead = Instance.new("Frame")
	drawerHead.Name = "Header"
	drawerHead.Size = UDim2.new(1, 0, 0, 42)
	drawerHead.BackgroundColor3 = Color3.new(1, 1, 1)
	drawerHead.ClipsDescendants = true
	drawerHead.Parent = drawerBox
	makeCorner(drawerHead, 10)
	makeStroke(drawerHead, 2.2, Color3.fromRGB(12, 16, 24))
	makeGradient(drawerHead, Color3.fromRGB(69, 190, 255), Color3.fromRGB(24, 124, 230), 90)

	local drawerHeadIcon = makeOutlinedLabel(drawerHead, "🐾", UDim2.fromOffset(26, 26), UDim2.fromOffset(8, 8), Color3.new(1, 1, 1), 1.8)
	local drawerTitleLbl = makeOutlinedLabel(drawerHead, "My Pets", UDim2.fromOffset(84, 28), UDim2.fromOffset(38, 7), Color3.new(1, 1, 1), 2.2)
	drawerTitleLbl.TextXAlignment = Enum.TextXAlignment.Left
	drawerTitleLbl.TextScaled = false
	drawerTitleLbl.TextSize = 17
	drawerTitleLbl.TextTruncate = Enum.TextTruncate.AtEnd

	local drawerCountPill = Instance.new("TextLabel")
	drawerCountPill.Name = "CountPill"
	drawerCountPill.Size = UDim2.fromOffset(50, 24)
	drawerCountPill.Position = UDim2.new(1, -150, 0.5, -12)
	drawerCountPill.BackgroundColor3 = Color3.fromRGB(20, 42, 74)
	drawerCountPill.Text = "0/8"
	drawerCountPill.TextColor3 = Color3.new(1, 1, 1)
	drawerCountPill.Font = Enum.Font.FredokaOne
	drawerCountPill.TextSize = 13
	drawerCountPill.Parent = drawerHead
	makeCorner(drawerCountPill, 7)
	makeStroke(drawerCountPill, 1.8, Color3.fromRGB(12, 16, 24))
	makeTextStroke(drawerCountPill, 1.4)

	local drawerTopActionBtn = Instance.new("TextButton")
	drawerTopActionBtn.Name = "TopActionBtn"
	drawerTopActionBtn.Size = UDim2.fromOffset(52, 26)
	drawerTopActionBtn.Position = UDim2.new(1, -94, 0.5, -13)
	drawerTopActionBtn.BackgroundColor3 = Color3.fromRGB(224, 152, 28)
	drawerTopActionBtn.Text = "+Cap"
	drawerTopActionBtn.TextColor3 = Color3.new(1, 1, 1)
	drawerTopActionBtn.Font = Enum.Font.FredokaOne
	drawerTopActionBtn.TextSize = 12
	drawerTopActionBtn.Parent = drawerHead
	makeCorner(drawerTopActionBtn, 7)
	makeStroke(drawerTopActionBtn, 1.8)
	makeTextStroke(drawerTopActionBtn, 1.5)

	local drawerCloseBtn = Instance.new("TextButton")
	drawerCloseBtn.Name = "CloseBtn"
	drawerCloseBtn.Size = UDim2.fromOffset(30, 28)
	drawerCloseBtn.Position = UDim2.new(1, -36, 0.5, -14)
	drawerCloseBtn.BackgroundColor3 = Color3.fromRGB(238, 62, 62)
	drawerCloseBtn.Text = "X"
	drawerCloseBtn.TextColor3 = Color3.new(1, 1, 1)
	drawerCloseBtn.Font = Enum.Font.FredokaOne
	drawerCloseBtn.TextSize = 16
	drawerCloseBtn.Parent = drawerHead
	makeCorner(drawerCloseBtn, 7)
	makeStroke(drawerCloseBtn, 2.0)
	makeTextStroke(drawerCloseBtn, 1.6)

	local drawerScroll = Instance.new("ScrollingFrame")
	drawerScroll.Size = UDim2.new(1, -12, 1, -108)
	drawerScroll.Position = UDim2.fromOffset(6, 46)
	drawerScroll.BackgroundTransparency = 1
	drawerScroll.ScrollBarThickness = 5
	drawerScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	drawerScroll.CanvasSize = UDim2.fromScale(0, 0)
	drawerScroll.Parent = drawerBox

	local drawerListLayout = Instance.new("UIListLayout")
	drawerListLayout.Padding = UDim.new(0, 6)
	drawerListLayout.Parent = drawerScroll

	local drawerFooter = Instance.new("Frame")
	drawerFooter.Name = "Footer"
	drawerFooter.Size = UDim2.new(1, -12, 0, 56)
	drawerFooter.Position = UDim2.new(0, 6, 1, -58)
	drawerFooter.BackgroundTransparency = 1
	drawerFooter.Parent = drawerBox

	do
		local noteLbl = makeOutlinedLabel(drawerFooter, "Your pet keeps earning money while you ride it!", UDim2.new(1, 0, 0, 14), UDim2.fromOffset(0, 0), Color3.fromRGB(196, 210, 232), 1.4)
		noteLbl.TextScaled = false
		noteLbl.TextSize = 10
		noteLbl.TextTruncate = Enum.TextTruncate.AtEnd
		noteLbl.Interactable = false
	end

	local equipBestBtn = Instance.new("TextButton")
	equipBestBtn.Name = "EquipBestButton"
	equipBestBtn.Size = UDim2.fromOffset(92, 36)
	equipBestBtn.Position = UDim2.fromOffset(0, 16)
	equipBestBtn.BackgroundColor3 = Color3.new(1, 1, 1)
	equipBestBtn.Text = "EQUIP BEST"
	equipBestBtn.TextColor3 = Color3.new(1, 1, 1)
	equipBestBtn.Font = Enum.Font.FredokaOne
	equipBestBtn.TextScaled = true
	equipBestBtn.Parent = drawerFooter
	makeCorner(equipBestBtn, 8)
	makeStroke(equipBestBtn, 2.2)
	makeTextStroke(equipBestBtn, 1.8)
	makeGradient(equipBestBtn, Color3.fromRGB(116, 242, 72), Color3.fromRGB(43, 184, 32))
	do
		local c = Instance.new("UITextSizeConstraint")
		c.MinTextSize = 10
		c.MaxTextSize = 13
		c.Parent = equipBestBtn
	end

	local rideBestBtn = Instance.new("TextButton")
	rideBestBtn.Name = "RideBestButton"
	rideBestBtn.Size = UDim2.fromOffset(92, 36)
	rideBestBtn.Position = UDim2.fromOffset(98, 16)
	rideBestBtn.BackgroundColor3 = Color3.new(1, 1, 1)
	rideBestBtn.Text = "RIDE BEST"
	rideBestBtn.TextColor3 = Color3.new(1, 1, 1)
	rideBestBtn.Font = Enum.Font.FredokaOne
	rideBestBtn.TextScaled = true
	rideBestBtn.Parent = drawerFooter
	makeCorner(rideBestBtn, 8)
	makeStroke(rideBestBtn, 2.2)
	makeTextStroke(rideBestBtn, 1.8)
	local rideBestGrad = makeGradient(rideBestBtn, Color3.fromRGB(255, 213, 74), Color3.fromRGB(230, 153, 24))
	do
		local c = Instance.new("UITextSizeConstraint")
		c.MinTextSize = 10
		c.MaxTextSize = 13
		c.Parent = rideBestBtn
	end

	do
		local managePetsBtn = Instance.new("TextButton")
		managePetsBtn.Name = "ManagePetsButton"
		managePetsBtn.Size = UDim2.fromOffset(68, 36)
		managePetsBtn.Position = UDim2.fromOffset(196, 16)
		managePetsBtn.BackgroundColor3 = Color3.new(1, 1, 1)
		managePetsBtn.Text = "SELL"
		managePetsBtn.TextColor3 = Color3.new(1, 1, 1)
		managePetsBtn.Font = Enum.Font.FredokaOne
		managePetsBtn.TextScaled = true
		managePetsBtn.Parent = drawerFooter
		makeCorner(managePetsBtn, 8)
		makeStroke(managePetsBtn, 2.2)
		makeTextStroke(managePetsBtn, 1.8)
		makeGradient(managePetsBtn, Color3.fromRGB(86, 164, 255), Color3.fromRGB(38, 96, 224))
		local c = Instance.new("UITextSizeConstraint")
		c.MinTextSize = 10
		c.MaxTextSize = 13
		c.Parent = managePetsBtn
		leftUI.managePetsBtn = managePetsBtn
	end

	local function getBestRideablePetUid(): string?
		if not profile then return nil end
		local bestUid: string? = nil
		local bestTier = -1
		local bestSize = -1
		local bestInc = -1
		for uid, animal in pairs(profile.inventoryAnimals) do
			local spec = AnimalConfig.GetById(animal.speciesId)
			local tier = if spec then GameConfig.GetRarityTier(spec.rarity) else 1
			local sz = tonumber(animal.sizeRatio) or 1
			local inc = AnimalConfig.ComputeIncomePerSec(animal)
			if tier > bestTier
				or (tier == bestTier and sz > bestSize)
				or (tier == bestTier and sz == bestSize and inc > bestInc) then
				bestTier = tier
				bestSize = sz
				bestInc = inc
				bestUid = uid
			end
		end
		return bestUid
	end

	local function triggerRideBest()
		local activeMountUid = tostring(localPlayer:GetAttribute("MountedAnimalUid") or "")
		local isVeh = localPlayer:GetAttribute("IsRidingVehicle") == true
		if activeMountUid ~= "" then
			Remotes.Get("MountAnimal"):FireServer("")
		elseif isVeh then
			localPlayer:SetAttribute("ToggleVehicleRequest", not (localPlayer:GetAttribute("ToggleVehicleRequest") == true))
		else
			local bestUid = getBestRideablePetUid()
			if bestUid then
				Remotes.Get("MountAnimal"):FireServer(bestUid)
			else
				localPlayer:SetAttribute("ToggleVehicleRequest", not (localPlayer:GetAttribute("ToggleVehicleRequest") == true))
			end
		end
	end

	local function refreshRideBestButtons()
		local activeMountUid = tostring(localPlayer:GetAttribute("MountedAnimalUid") or "")
		local isVeh = localPlayer:GetAttribute("IsRidingVehicle") == true
		local isRidingAny = (activeMountUid ~= "") or isVeh
		if isRidingAny then
			rideEdgeGrad.Color = ColorSequence.new(Color3.fromRGB(255, 102, 102), Color3.fromRGB(196, 34, 44))
			rideEdgeTag.Text = "Off"
			rideBestBtn.Text = "DISMOUNT"
			rideBestGrad.Color = ColorSequence.new(Color3.fromRGB(255, 102, 102), Color3.fromRGB(196, 34, 44))
		else
			local hasPets = getBestRideablePetUid() ~= nil
			rideEdgeGrad.Color = ColorSequence.new(Color3.fromRGB(60, 240, 168), Color3.fromRGB(24, 168, 116))
			rideEdgeTag.Text = "Ride"
			rideBestBtn.Text = if hasPets then "RIDE BEST" else "RIDE CAR"
			rideBestGrad.Color = ColorSequence.new(Color3.fromRGB(255, 213, 74), Color3.fromRGB(230, 153, 24))
		end
	end
	leftUI.refreshRideBest = refreshRideBestButtons

	rideEdgeBtn.MouseButton1Click:Connect(function()
		playClickSFX()
		triggerRideBest()
	end)
	rideBestBtn.MouseButton1Click:Connect(function()
		playClickSFX()
		triggerRideBest()
	end)

	renderRightDrawer = function()
	if drawerCollapsed then
		leftUI.drawerDirty = true
		return
	end
	leftUI.drawerDirty = false
	for _, ch in ipairs(drawerScroll:GetChildren()) do
		if not ch:IsA("UIListLayout") then ch:Destroy() end
	end
	if not profile then return end

	if drawerMode == "Active" then
		drawerHeadIcon.Text = "🐾"
		drawerTitleLbl.Text = "My Pets"
		drawerCountPill.Text = string.format("%d/%d", #profile.roamingAnimalUids, profile.penCapacity)
		drawerTopActionBtn.Text = "+Cap"
		drawerTopActionBtn.BackgroundColor3 = Color3.fromRGB(224, 152, 28)
		drawerFooter.Visible = true
		drawerScroll.Size = UDim2.new(1, -12, 1, -108)

		local activeMountUid = tostring(localPlayer:GetAttribute("MountedAnimalUid") or "")
		for _, uid in ipairs(profile.roamingAnimalUids) do
			local animal = profile.inventoryAnimals[uid]
			if animal then
				local spec = AnimalConfig.GetById(animal.speciesId)
				local inc = AnimalConfig.ComputeIncomePerSec(animal)
				local mountMult = AnimalConfig.ComputeMountSpeedStats(animal.speciesId, animal.sizeRatio, animal.mutation)
				local rarCol = if spec then (GameConfig.RARITY_COLORS[spec.rarity] or Color3.fromRGB(120, 190, 255)) else Color3.fromRGB(120, 190, 255)
				local isMounted = (activeMountUid == uid)

				local card = Instance.new("Frame")
				card.Size = UDim2.new(1, -4, 0, 66)
				card.BackgroundColor3 = Color3.fromRGB(36, 44, 62)
				card.BackgroundTransparency = 0.03
				card.Parent = drawerScroll
				makeCorner(card, 9)
				makeStroke(card, 2.0, Color3.fromRGB(58, 72, 102))

				local accent = Instance.new("Frame")
				accent.Size = UDim2.fromOffset(4, 50)
				accent.Position = UDim2.fromOffset(4, 8)
				accent.BackgroundColor3 = rarCol
				accent.BorderSizePixel = 0
				accent.Parent = card
				makeCorner(accent, 2)

				local iconHolder = Instance.new("Frame")
				iconHolder.Size = UDim2.fromOffset(46, 46)
				iconHolder.Position = UDim2.fromOffset(11, 10)
				iconHolder.BackgroundTransparency = 1
				iconHolder.Parent = card
				makeAnimalIconFrame(iconHolder, animal.speciesId, animal.mutation, false)

				local nLbl = makeOutlinedLabel(card, spec and spec.name or animal.speciesId, UDim2.new(1, -142, 0, 18), UDim2.fromOffset(62, 5), Color3.fromRGB(244, 247, 252), 1.8)
				nLbl.TextXAlignment = Enum.TextXAlignment.Left
				nLbl.TextScaled = false
				nLbl.TextSize = 14
				nLbl.TextTruncate = Enum.TextTruncate.AtEnd
				if spec and GameConfig.IsCosmicOrAbove(spec.rarity) then
					require(ReplicatedStorage.Modules.RarityEffects).ApplyTextEffect(nLbl, spec.rarity)
				end

				local incLbl = makeOutlinedLabel(card, "$" .. FormatUtil.Number(inc) .. "/s", UDim2.new(1, -142, 0, 16), UDim2.fromOffset(62, 24), Color3.fromRGB(126, 245, 162), 1.6)
				incLbl.TextXAlignment = Enum.TextXAlignment.Left
				incLbl.TextScaled = false
				incLbl.TextSize = 12
				incLbl.TextTruncate = Enum.TextTruncate.AtEnd

				local spdBadge = Instance.new("TextLabel")
				spdBadge.Size = UDim2.fromOffset(0, 18)
				spdBadge.AutomaticSize = Enum.AutomaticSize.X
				spdBadge.Position = UDim2.fromOffset(62, 42)
				spdBadge.BackgroundColor3 = Color3.fromRGB(32, 118, 224)
				spdBadge.Text = "👟 x" .. FormatUtil.Multiplier(mountMult) .. " Speed"
				spdBadge.TextColor3 = Color3.new(1, 1, 1)
				spdBadge.Font = Enum.Font.FredokaOne
				spdBadge.TextSize = 11
				spdBadge.Parent = card
				makeCorner(spdBadge, 5)
				makeStroke(spdBadge, 1.4)
				makeTextStroke(spdBadge, 1.3)
				local spPad = Instance.new("UIPadding")
				spPad.PaddingLeft = UDim.new(0, 6)
				spPad.PaddingRight = UDim.new(0, 6)
				spPad.Parent = spdBadge

				local rideBtn = Instance.new("TextButton")
				rideBtn.Size = UDim2.fromOffset(70, 30)
				rideBtn.Position = UDim2.new(1, -76, 0, 6)
				rideBtn.BackgroundColor3 = if isMounted then Color3.fromRGB(216, 48, 58) else Color3.fromRGB(62, 212, 72)
				rideBtn.Text = if isMounted then "OFF" else "RIDE"
				rideBtn.TextColor3 = Color3.new(1, 1, 1)
				rideBtn.Font = Enum.Font.FredokaOne
				rideBtn.TextSize = 14
				rideBtn.Parent = card
				makeCorner(rideBtn, 7)
				makeStroke(rideBtn, 1.8)
				makeTextStroke(rideBtn, 1.6)
				rideBtn.MouseButton1Click:Connect(function()
					playClickSFX()
					if isMounted then
						Remotes.Get("MountAnimal"):FireServer("")
					else
						Remotes.Get("MountAnimal"):FireServer(uid)
					end
				end)

				local unBtn = Instance.new("TextButton")
				unBtn.Size = UDim2.fromOffset(70, 20)
				unBtn.Position = UDim2.new(1, -76, 0, 40)
				unBtn.BackgroundColor3 = Color3.fromRGB(138, 44, 54)
				unBtn.Text = "Unequip"
				unBtn.TextColor3 = Color3.new(1, 1, 1)
				unBtn.Font = Enum.Font.FredokaOne
				unBtn.TextSize = 10
				unBtn.Parent = card
				makeCorner(unBtn, 5)
				makeStroke(unBtn, 1.5)
				makeTextStroke(unBtn, 1.3)
				unBtn.MouseButton1Click:Connect(function()
					playClickSFX()
					Remotes.Get("UnequipPenAnimal"):FireServer(uid)
				end)
			end
		end
	else
		local pendingList: { Types.CrateInstance } = {}
		for _, c in pairs(profile.pendingCrates) do
			table.insert(pendingList, c)
		end
		drawerHeadIcon.Text = "📦"
		drawerTitleLbl.Text = "Crates"
		drawerCountPill.Text = tostring(#pendingList)
		drawerTopActionBtn.Text = "Open All"
		drawerTopActionBtn.BackgroundColor3 = Color3.fromRGB(202, 138, 24)
		drawerFooter.Visible = false
		drawerScroll.Size = UDim2.new(1, -12, 1, -52)

		for _, crate in ipairs(pendingList) do
			local rem = math.max(0, crate.unlockAt - os.time())
			local rarCol = GameConfig.RARITY_COLORS[crate.rarity] or Color3.new(1, 1, 1)
			local card = Instance.new("Frame")
			card.Size = UDim2.new(1, -4, 0, 52)
			card.BackgroundColor3 = Color3.fromRGB(36, 44, 62)
			card.BackgroundTransparency = 0.03
			card.Parent = drawerScroll
			makeCorner(card, 9)
			makeStroke(card, 2.0, Color3.fromRGB(58, 72, 102))

			local accent = Instance.new("Frame")
			accent.Size = UDim2.fromOffset(4, 38)
			accent.Position = UDim2.fromOffset(4, 7)
			accent.BackgroundColor3 = rarCol
			accent.BorderSizePixel = 0
			accent.Parent = card
			makeCorner(accent, 2)

			local tLbl = makeOutlinedLabel(card, string.format("[%s] %s", crate.rarity, crate.biomeId), UDim2.new(1, -94, 0, 20), UDim2.fromOffset(14, 6), rarCol, 1.8)
			tLbl.TextXAlignment = Enum.TextXAlignment.Left
			tLbl.TextScaled = false
			tLbl.TextSize = 14
			if GameConfig.IsCosmicOrAbove(crate.rarity) then
				require(ReplicatedStorage.Modules.RarityEffects).ApplyTextEffect(tLbl, crate.rarity)
			end
			tLbl.TextTruncate = Enum.TextTruncate.AtEnd

			local sLbl = makeOutlinedLabel(card, if rem > 0 then ("Ready in " .. FormatUtil.Time(rem)) else "READY TO OPEN!", UDim2.new(1, -94, 0, 17), UDim2.fromOffset(14, 28), Color3.fromRGB(215, 224, 238), 1.6)
			sLbl.TextXAlignment = Enum.TextXAlignment.Left
			sLbl.TextScaled = false
			sLbl.TextSize = 12
			sLbl.TextTruncate = Enum.TextTruncate.AtEnd

			local opBtn = Instance.new("TextButton")
			opBtn.Size = UDim2.fromOffset(70, 32)
			opBtn.Position = UDim2.new(1, -76, 0, 10)
			opBtn.BackgroundColor3 = if rem > 0 then Color3.fromRGB(71, 85, 105) else Color3.fromRGB(34, 197, 94)
			opBtn.Text = if rem > 0 then FormatUtil.Time(rem) else "OPEN"
			opBtn.TextColor3 = Color3.new(1, 1, 1)
			opBtn.Font = Enum.Font.FredokaOne
			opBtn.TextSize = 13
			opBtn.Parent = card
			makeCorner(opBtn, 7)
			makeStroke(opBtn, 1.8)
			opBtn.MouseButton1Click:Connect(function()
				Remotes.Get("OpenPendingCrate"):FireServer(crate.uid)
			end)
		end
	end
end

drawerTopActionBtn.MouseButton1Click:Connect(function()
	playClickSFX()
	if drawerMode == "Active" then
		Remotes.Get("UpgradePen"):FireServer()
	elseif profile then
		local nowUnix = math.floor(Workspace:GetServerTimeNow())
		local totalCount = 0
		local readyUids: { string } = {}
		local minRem: number? = nil
		for uid, c in pairs(profile.pendingCrates) do
			totalCount += 1
			local rem = math.max(0, (c.unlockAt or 0) - nowUnix)
			if rem <= 0 then
				table.insert(readyUids, uid)
			else
				if not minRem or rem < minRem then
					minRem = rem
				end
			end
		end
		if totalCount == 0 then
			toastUI.show("No crates placed in your Pen yet!", Color3.fromRGB(255, 196, 62))
		elseif #readyUids == 0 then
			toastUI.show("Crates still hatching! Ready in " .. FormatUtil.Time(minRem or 1), Color3.fromRGB(255, 196, 62))
		else
			for _, uid in ipairs(readyUids) do
				Remotes.Get("OpenPendingCrate"):FireServer(uid)
			end
		end
	end
end)
equipBestBtn.MouseButton1Click:Connect(function()
	playClickSFX()
	Remotes.Get("EquipBestAnimals"):FireServer()
end)

local function setDrawerCollapsed(collapsed: boolean, mode: string?)
	local modeChanged = (mode ~= nil and mode ~= drawerMode)
	if mode then drawerMode = mode end
	local opening = drawerCollapsed and (not collapsed)
	drawerCollapsed = collapsed
	leftUI.drawerOpen = not collapsed
	drawerBox.Visible = not collapsed
	rightDrawerWrap.Visible = (not collapsed) and (currentModal == nil)
	if not collapsed then
		drawerFooter.Visible = (drawerMode == "Active")
		drawerScroll.Size = if drawerMode == "Active" then UDim2.new(1, -12, 1, -108) else UDim2.new(1, -12, 1, -52)
	end
	if not collapsed and (opening or modeChanged or leftUI.drawerDirty) then
		renderRightDrawer()
	end
end

drawerCloseBtn.MouseButton1Click:Connect(function()
	playClickSFX()
	setDrawerCollapsed(true, nil)
end)
cratesEdgeBtn.MouseButton1Click:Connect(function()
	playClickSFX()
	if drawerCollapsed or drawerMode ~= "Crates" then
		setDrawerCollapsed(false, "Crates")
	else
		setDrawerCollapsed(true, nil)
	end
end)
petsEdgeBtn.MouseButton1Click:Connect(function()
	playClickSFX()
	if drawerCollapsed or drawerMode ~= "Active" then
		setDrawerCollapsed(false, "Active")
	else
		setDrawerCollapsed(true, nil)
	end
end)
setDrawerCollapsed(true, "Active")
end

-- ============================================================================
-- 5. BOTTOM-CENTER 10-SLOT FROSTED HOTBAR (1-2 GEAR + 3-0 DRAG & DROP SLOTS, Image 1)
-- ============================================================================
type HotbarSlotItem = { kind: "Crate" | "Pet", uid: string }
type DragPayload = {
	kind: "Crate" | "Pet",
	uid: string,
	fromSlot: number?,
	label: string,
	builder: (() -> Model?)?,
	onClick: () -> (),
}

local CUSTOM_SLOT_MIN = 3
local CUSTOM_SLOT_MAX = 8

local selectedHotbarSlot = 0 -- 0 = empty hands, 1 = Lasso, 2 = Vehicle, 3..8 = Crates / Mount Pets
local selectedCustomCrateUid: string? = nil
local hotbarItems: { [number]: HotbarSlotItem } = {}
local customHotbarPins: { [number]: HotbarSlotItem } = {}
local hotbarPinsInitialized = false
local knownPinUids: { [string]: boolean } = {}
local lastMountThumbKey = ""

local bottomCenterHud = Instance.new("Frame")
bottomCenterHud.Name = "BottomCenterHUD"
bottomCenterHud.AnchorPoint = Vector2.new(0.5, 1)
bottomCenterHud.Size = UDim2.fromOffset(340, 104)
bottomCenterHud.Position = UDim2.new(0.5, 0, 1, -76)
bottomCenterHud.BackgroundTransparency = 1
bottomCenterHud.Parent = gui

local mountActionBtn = Instance.new("TextButton")
mountActionBtn.Name = "MountActionButton"
mountActionBtn.AnchorPoint = Vector2.new(0.5, 0)
mountActionBtn.Size = UDim2.fromOffset(220, 44)
mountActionBtn.Position = UDim2.new(0.5, 0, 0, 0)
mountActionBtn.BackgroundColor3 = Color3.new(1, 1, 1)
mountActionBtn.Text = ""
mountActionBtn.ZIndex = 10
mountActionBtn.Parent = bottomCenterHud
makeCorner(mountActionBtn, 10)
makeStroke(mountActionBtn, 3)
local mountBtnGrad = makeGradient(mountActionBtn, Color3.fromRGB(132, 255, 42), Color3.fromRGB(64, 198, 18))

local mountIconHolder = Instance.new("Frame")
mountIconHolder.Name = "MountIconHolder"
mountIconHolder.Size = UDim2.fromOffset(38, 38)
mountIconHolder.Position = UDim2.fromOffset(10, 3)
mountIconHolder.BackgroundTransparency = 1
mountIconHolder.ZIndex = 11
mountIconHolder.Parent = mountActionBtn

local mountIconLbl = Instance.new("TextLabel")
mountIconLbl.Size = UDim2.fromScale(1, 1)
mountIconLbl.BackgroundTransparency = 1
mountIconLbl.Text = ""
mountIconLbl.TextScaled = true
mountIconLbl.ZIndex = 11
mountIconLbl.Parent = mountIconHolder

local mountTextLbl = makeOutlinedLabel(mountActionBtn, "Ride", UDim2.new(1, -56, 1, -8), UDim2.fromOffset(52, 4), Color3.new(1, 1, 1), 2.8)
mountTextLbl.TextXAlignment = Enum.TextXAlignment.Center
mountTextLbl.ZIndex = 11

local dropCrateBtn = Instance.new("TextButton")
dropCrateBtn.Name = "DropCrateButton"
dropCrateBtn.AnchorPoint = Vector2.new(0.5, 0)
dropCrateBtn.Size = UDim2.fromOffset(170, 42)
dropCrateBtn.Position = UDim2.new(0.5, 0, 0, 1)
dropCrateBtn.BackgroundColor3 = Color3.new(1, 1, 1)
dropCrateBtn.Text = ""
dropCrateBtn.ZIndex = 10
dropCrateBtn.Visible = false
dropCrateBtn.Parent = bottomCenterHud
makeCorner(dropCrateBtn, 10)
makeStroke(dropCrateBtn, 3)
makeGradient(dropCrateBtn, Color3.fromRGB(94, 98, 118), Color3.fromRGB(58, 60, 76))
makeOutlinedLabel(dropCrateBtn, "Drop", UDim2.new(1, -12, 1, -6), UDim2.fromOffset(6, 3), Color3.new(1, 1, 1), 2.6).ZIndex = 11
dropCrateBtn.MouseButton1Click:Connect(function()
	playClickSFX()
	Remotes.Get("DropCarriedCrate"):FireServer()
end)

do
	-- Lucky Cages Progress Bars directly above Hotbar (Image 3)
	local luckyCagesFrame = Instance.new("Frame")
	luckyCagesFrame.Name = "LuckyCagesWidget"
	luckyCagesFrame.AnchorPoint = Vector2.new(0.5, 1)
	luckyCagesFrame.Size = UDim2.fromOffset(330, 52)
	luckyCagesFrame.Position = UDim2.new(0.5, 0, 1, 0)
	luckyCagesFrame.BackgroundTransparency = 1
	luckyCagesFrame.Parent = bottomCenterHud

	local luckySubLbl = makeOutlinedLabel(luckyCagesFrame, "Open Cages for Lucky Cages!", UDim2.new(1, 0, 0, 14), UDim2.fromOffset(0, 0), Color3.fromRGB(244, 247, 252), 1.5)
	luckySubLbl.TextSize = 11

	-- Lucky Cage Bar (Green)
	local luckyTrack = Instance.new("Frame")
	luckyTrack.Name = "LuckyBarTrack"
	luckyTrack.Size = UDim2.new(1, -26, 0, 15)
	luckyTrack.Position = UDim2.fromOffset(0, 16)
	luckyTrack.BackgroundColor3 = Color3.fromRGB(18, 22, 28)
	luckyTrack.Parent = luckyCagesFrame
	makeCorner(luckyTrack, 5)
	makeStroke(luckyTrack, 1.5)

	local luckyFill = Instance.new("Frame")
	luckyFill.Name = "Fill"
	luckyFill.Size = UDim2.fromScale(0.8, 1)
	luckyFill.BackgroundColor3 = Color3.new(1, 1, 1)
	luckyFill.Parent = luckyTrack
	makeCorner(luckyFill, 5)
	makeGradient(luckyFill, Color3.fromRGB(112, 255, 96), Color3.fromRGB(36, 192, 48), 0)

	local luckyClover = makeOutlinedLabel(luckyTrack, "🍀", UDim2.fromOffset(15, 15), UDim2.fromOffset(2, 0), Color3.new(1, 1, 1), 1.2)
	luckyClover.BackgroundTransparency = 1

	local luckyText = makeOutlinedLabel(luckyTrack, "LUCKY CAGE 8/10", UDim2.fromScale(1, 1), UDim2.fromOffset(0, 0), Color3.new(1, 1, 1), 1.6)
	luckyText.Name = "Label"
	luckyText.TextSize = 11

	local luckyPlusBtn = Instance.new("TextButton")
	luckyPlusBtn.Size = UDim2.fromOffset(18, 18)
	luckyPlusBtn.Position = UDim2.new(1, 4, 0.5, -9)
	luckyPlusBtn.BackgroundColor3 = Color3.fromRGB(168, 76, 242)
	luckyPlusBtn.Text = "+"
	luckyPlusBtn.TextColor3 = Color3.new(1, 1, 1)
	luckyPlusBtn.Font = Enum.Font.FredokaOne
	luckyPlusBtn.TextScaled = true
	luckyPlusBtn.Parent = luckyTrack
	makeCorner(luckyPlusBtn, 9)
	makeStroke(luckyPlusBtn, 1.4)
	luckyPlusBtn.MouseButton1Click:Connect(function()
		playClickSFX()
		Remotes.Get("PromptProduct"):FireServer("ServerLuckBoost")
	end)

	-- Ultra Lucky Cage Bar (Purple)
	local ultraTrack = Instance.new("Frame")
	ultraTrack.Name = "UltraBarTrack"
	ultraTrack.Size = UDim2.new(1, -26, 0, 15)
	ultraTrack.Position = UDim2.fromOffset(0, 33)
	ultraTrack.BackgroundColor3 = Color3.fromRGB(18, 22, 28)
	ultraTrack.Parent = luckyCagesFrame
	makeCorner(ultraTrack, 5)
	makeStroke(ultraTrack, 1.5)

	local ultraFill = Instance.new("Frame")
	ultraFill.Name = "Fill"
	ultraFill.Size = UDim2.fromScale(0.32, 1)
	ultraFill.BackgroundColor3 = Color3.new(1, 1, 1)
	ultraFill.Parent = ultraTrack
	makeCorner(ultraFill, 5)
	makeGradient(ultraFill, Color3.fromRGB(216, 112, 255), Color3.fromRGB(138, 28, 224), 0)

	local ultraClover = makeOutlinedLabel(ultraTrack, "🍀", UDim2.fromOffset(15, 15), UDim2.fromOffset(2, 0), Color3.new(1, 1, 1), 1.2)
	ultraClover.BackgroundTransparency = 1

	local ultraText = makeOutlinedLabel(ultraTrack, "ULTRA LUCKY CAGE 8/25", UDim2.fromScale(1, 1), UDim2.fromOffset(0, 0), Color3.new(1, 1, 1), 1.6)
	ultraText.Name = "Label"
	ultraText.TextSize = 11

	local ultraPlusBtn = Instance.new("TextButton")
	ultraPlusBtn.Size = UDim2.fromOffset(18, 18)
	ultraPlusBtn.Position = UDim2.new(1, 4, 0.5, -9)
	ultraPlusBtn.BackgroundColor3 = Color3.fromRGB(168, 76, 242)
	ultraPlusBtn.Text = "+"
	ultraPlusBtn.TextColor3 = Color3.new(1, 1, 1)
	ultraPlusBtn.Font = Enum.Font.FredokaOne
	ultraPlusBtn.TextScaled = true
	ultraPlusBtn.Parent = ultraTrack
	makeCorner(ultraPlusBtn, 9)
	makeStroke(ultraPlusBtn, 1.4)
	ultraPlusBtn.MouseButton1Click:Connect(function()
		playClickSFX()
		Remotes.Get("PromptProduct"):FireServer("ServerLuckBoost")
	end)
end

local hotbar = Instance.new("Frame")
hotbar.Name = "BottomHotbar"
hotbar.AnchorPoint = Vector2.new(0.5, 1)
hotbar.Size = UDim2.fromOffset(554, 66)
hotbar.Position = UDim2.new(0.5, 0, 1, 0)
hotbar.BackgroundTransparency = 1
hotbar.Visible = false
hotbar.Parent = bottomCenterHud

local hbLayout = Instance.new("UIListLayout")
hbLayout.FillDirection = Enum.FillDirection.Horizontal
hbLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
hbLayout.Padding = UDim.new(0, 6)
hbLayout.SortOrder = Enum.SortOrder.LayoutOrder
hbLayout.Parent = hotbar

local refreshMountButton: () -> ()
local renderHotbar: () -> ()
local openModal: (string?, boolean?) -> ()
local invWindowRef: Frame? = nil
local invScrollRef: ScrollingFrame? = nil
local renderInventoryModalRef: (() -> ())? = nil

local function findVehicleDefById(id: string): Types.VehicleDefinition
	for _, v in ipairs(VehicleConfig) do
		if v.id == id then return v end
	end
	return VehicleConfig[1]
end

local function findLassoDefById(id: string): Types.LassoDefinition
	for _, l in ipairs(LassoConfig) do
		if l.id == id then return l end
	end
	return LassoConfig[1]
end

local function syncHeldItemFromHotbar()
	-- Managed natively via Roblox Backpack Tools & BackpackToolService
end

refreshMountButton = function()
	local isVeh = localPlayer:GetAttribute("IsRidingVehicle") == true
	local activeMountUid = tostring(localPlayer:GetAttribute("MountedAnimalUid") or "")
	local heldType = tostring(localPlayer:GetAttribute("HeldItemType") or "")
	local heldId = tostring(localPlayer:GetAttribute("HeldItemId") or "")
	local show = false
	local thumbKey = ""
	local labelTxt = "Ride"
	local isDismount = false

	if isVeh then
		show = true
		local vId = if profile then profile.equippedVehicle else "StarterATV"
		thumbKey = "Veh:" .. vId
		labelTxt = "Dismount"
		isDismount = true
	elseif activeMountUid ~= "" then
		show = true
		local sId = tostring(localPlayer:GetAttribute("MountedAnimalId") or "RustyFox")
		local mut = tostring(localPlayer:GetAttribute("MountedAnimalMutation") or "None")
		thumbKey = "Pet:" .. sId .. ":" .. mut
		labelTxt = "Get Off"
		isDismount = true
	elseif heldType == "Vehicle" then
		show = true
		local vId = if heldId ~= "" then heldId elseif profile then profile.equippedVehicle else "StarterATV"
		thumbKey = "Veh:" .. vId
		labelTxt = "Ride"
	elseif heldType == "Pet" and heldId ~= "" then
		local animal = if profile then profile.inventoryAnimals[heldId] else nil
		local sId = if animal then animal.speciesId else tostring(localPlayer:GetAttribute("HeldItemSpecies") or "")
		local mut = if animal then animal.mutation else tostring(localPlayer:GetAttribute("HeldItemMutation") or "None")
		if sId ~= "" then
			show = true
			thumbKey = "Pet:" .. sId .. ":" .. mut
			labelTxt = "Mount"
		end
	end

	local carryingCount = tonumber(localPlayer:GetAttribute("TowedCrateCount")) or 0
	local hideForInventory = (currentModal == "Inventory")
	local showDrop = carryingCount > 0 and not hideForInventory
	dropCrateBtn.Visible = showDrop

	mountActionBtn.Visible = show and not hideForInventory
	mountTextLbl.Text = labelTxt
	if show and showDrop then
		mountActionBtn.Size = UDim2.fromOffset(180, 42)
		mountActionBtn.Position = UDim2.new(0.5, -96, 0, 1)
		dropCrateBtn.Size = UDim2.fromOffset(156, 42)
		dropCrateBtn.Position = UDim2.new(0.5, 92, 0, 1)
	elseif show then
		mountActionBtn.Size = UDim2.fromOffset(220, 44)
		mountActionBtn.Position = UDim2.new(0.5, 0, 0, 0)
	elseif showDrop then
		dropCrateBtn.Size = UDim2.fromOffset(186, 42)
		dropCrateBtn.Position = UDim2.new(0.5, 0, 0, 1)
	end
	if show and thumbKey ~= lastMountThumbKey then
		lastMountThumbKey = thumbKey
		mountIconLbl.Visible = false
		if string.sub(thumbKey, 1, 4) == "Veh:" then
			local vDef = findVehicleDefById(string.sub(thumbKey, 5))
			setViewportThumbnail(mountIconHolder, function()
				return AnimalVisualBuilder.BuildVehicleModel(vDef, 1.0)
			end)
		elseif string.sub(thumbKey, 1, 4) == "Pet:" then
			local parts = string.split(thumbKey, ":")
			local sId = parts[2] or "RustyFox"
			local mut = (parts[3] or "None") :: Types.AnimalMutation
			setViewportThumbnail(mountIconHolder, function()
				return AnimalVisualBuilder.BuildAnimalModel(sId, 1.0, mut, true)
			end)
		end
	end
	if isDismount then
		mountBtnGrad.Color = ColorSequence.new(Color3.fromRGB(255, 112, 68), Color3.fromRGB(204, 46, 34))
	else
		mountBtnGrad.Color = ColorSequence.new(Color3.fromRGB(132, 255, 42), Color3.fromRGB(64, 198, 18))
	end
	if leftUI.refreshRideBest then
		leftUI.refreshRideBest()
	end
end

mountActionBtn.MouseButton1Click:Connect(function()
	playClickSFX()
	local isVeh = localPlayer:GetAttribute("IsRidingVehicle") == true
	local activeMountUid = tostring(localPlayer:GetAttribute("MountedAnimalUid") or "")
	local heldType = tostring(localPlayer:GetAttribute("HeldItemType") or "")
	local heldId = tostring(localPlayer:GetAttribute("HeldItemId") or "")
	if isVeh then
		localPlayer:SetAttribute("ToggleVehicleRequest", not (localPlayer:GetAttribute("ToggleVehicleRequest") == true))
	elseif activeMountUid ~= "" then
		Remotes.Get("MountAnimal"):FireServer("")
	elseif heldType == "Vehicle" then
		localPlayer:SetAttribute("ToggleVehicleRequest", not (localPlayer:GetAttribute("ToggleVehicleRequest") == true))
	elseif heldType == "Pet" and heldId ~= "" then
		Remotes.Get("MountAnimal"):FireServer(heldId)
	end
end)

local function refreshHotbarSelectionVisuals(dragHoverSlot: number?)
	for _, ch in ipairs(hotbar:GetChildren()) do
		if ch:IsA("TextButton") then
			local idx = ch.LayoutOrder
			local isSel = (idx == selectedHotbarSlot)
			local isHover = (dragHoverSlot ~= nil and idx == dragHoverSlot)
			ch.BackgroundColor3 = if isHover then Color3.fromRGB(62, 74, 92) elseif isSel then Color3.fromRGB(48, 56, 68) else Color3.fromRGB(16, 18, 22)
			ch.BackgroundTransparency = if isSel or isHover then 0.12 else 0.28
			local st = ch:FindFirstChild("SlotStroke")
			if st and st:IsA("UIStroke") then
				st.Thickness = if isHover then 2.8 elseif isSel then 2.5 else 1.5
				st.Color = if isHover then Color3.fromRGB(128, 255, 96) elseif isSel then Color3.new(1, 1, 1) else Color3.fromRGB(0, 0, 0)
				st.Transparency = if isSel or isHover then 0 else 0.35
			end
		end
	end
end

local function selectHotbarSlot(idx: number)
	selectedCustomCrateUid = nil
	if selectedHotbarSlot == idx then
		selectedHotbarSlot = 0
	else
		selectedHotbarSlot = idx
	end
	refreshHotbarSelectionVisuals()
	syncHeldItemFromHotbar()
	refreshMountButton()
end

-- Unified Drag-and-Drop Controller between Backpack & Hotbar Slots (3..10)
local activeDragPress: {
	payload: DragPayload,
	startPos: Vector2,
	dragging: boolean,
}? = nil
local dragGhostFrame: Frame? = nil

local function destroyDragGhost()
	if dragGhostFrame then
		dragGhostFrame:Destroy()
		dragGhostFrame = nil
	end
	refreshHotbarSelectionVisuals()
end

local function toHudSpacePos(screenPos: Vector2): Vector2
	local insetTopLeft, _ = GuiService:GetGuiInset()
	return Vector2.new(screenPos.X - insetTopLeft.X, screenPos.Y - insetTopLeft.Y)
end

local function isPointInGuiObject(hudPt: Vector2, obj: GuiObject): boolean
	local pos = obj.AbsolutePosition
	local sz = obj.AbsoluteSize
	return hudPt.X >= pos.X and hudPt.X <= pos.X + sz.X and hudPt.Y >= pos.Y and hudPt.Y <= pos.Y + sz.Y
end

local function findHoveredCustomHotbarSlot(screenPos: Vector2): number?
	local hudPt = toHudSpacePos(screenPos)
	for _, ch in ipairs(hotbar:GetChildren()) do
		if ch:IsA("TextButton") and ch.LayoutOrder >= CUSTOM_SLOT_MIN and ch.LayoutOrder <= CUSTOM_SLOT_MAX then
			if isPointInGuiObject(hudPt, ch) then
				return ch.LayoutOrder
			end
		end
	end
	return nil
end

local function attachDragAndDrop(btn: TextButton, payload: DragPayload)
	btn.InputBegan:Connect(function(inp)
		if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
			local loc = UserInputService:GetMouseLocation()
			activeDragPress = {
				payload = payload,
				startPos = loc,
				dragging = false,
			}
			if not payload.fromSlot and invScrollRef then
				invScrollRef.ScrollingEnabled = false
			end
		end
	end)
end

UserInputService.InputChanged:Connect(function(inp)
	if not activeDragPress then return end
	if inp.UserInputType ~= Enum.UserInputType.MouseMovement and inp.UserInputType ~= Enum.UserInputType.Touch then
		return
	end
	local loc = UserInputService:GetMouseLocation()
	if not activeDragPress.dragging then
		if (loc - activeDragPress.startPos).Magnitude >= 8 then
			activeDragPress.dragging = true
			local gf = Instance.new("Frame")
			gf.Name = "BackpackDragGhost"
			gf.AnchorPoint = Vector2.new(0.5, 0.5)
			gf.Size = UDim2.fromOffset(62, 62)
			gf.Position = UDim2.fromOffset(loc.X, loc.Y)
			gf.BackgroundColor3 = Color3.fromRGB(20, 24, 30)
			gf.BackgroundTransparency = 0.2
			gf.ZIndex = 40
			gf.Parent = topBarGui
			makeCorner(gf, 8)
			makeStroke(gf, 2.2, Color3.new(1, 1, 1))
			local vpHolder = Instance.new("Frame")
			vpHolder.Size = UDim2.new(1, -10, 1, -20)
			vpHolder.Position = UDim2.fromOffset(5, 4)
			vpHolder.BackgroundTransparency = 1
			vpHolder.ZIndex = 41
			vpHolder.Parent = gf
			if activeDragPress.payload.builder then
				setViewportThumbnail(vpHolder, activeDragPress.payload.builder)
			end
			makeOutlinedLabel(gf, activeDragPress.payload.label, UDim2.new(1, -6, 0, 16), UDim2.new(0, 3, 1, -17), Color3.new(1, 1, 1), 1.6).ZIndex = 42
			dragGhostFrame = gf
		end
	end
	if activeDragPress.dragging and dragGhostFrame then
		dragGhostFrame.Position = UDim2.fromOffset(loc.X, loc.Y)
		local hoverSlot = findHoveredCustomHotbarSlot(loc)
		refreshHotbarSelectionVisuals(hoverSlot)
	end
end)

UserInputService.InputEnded:Connect(function(inp)
	if not activeDragPress then return end
	if inp.UserInputType ~= Enum.UserInputType.MouseButton1 and inp.UserInputType ~= Enum.UserInputType.Touch then
		return
	end
	local state = activeDragPress
	activeDragPress = nil
	if invScrollRef then
		invScrollRef.ScrollingEnabled = true
	end
	local loc = UserInputService:GetMouseLocation()

	if not state.dragging then
		destroyDragGhost()
		playClickSFX()
		state.payload.onClick()
		return
	end

	local targetSlot = findHoveredCustomHotbarSlot(loc)
	local pld = state.payload
	if targetSlot then
		if pld.fromSlot then
			-- Swap two Hotbar slots cleanly
			local prevTarget = customHotbarPins[targetSlot]
			customHotbarPins[targetSlot] = { kind = pld.kind, uid = pld.uid }
			if prevTarget then
				customHotbarPins[pld.fromSlot] = prevTarget
			else
				customHotbarPins[pld.fromSlot] = nil
			end
			if selectedHotbarSlot == pld.fromSlot then
				selectedHotbarSlot = targetSlot
			end
		else
			-- Dragged from Backpack into specific Hotbar slot
			for s = CUSTOM_SLOT_MIN, CUSTOM_SLOT_MAX do
				if customHotbarPins[s] and customHotbarPins[s].uid == pld.uid then
					customHotbarPins[s] = nil
				end
			end
			customHotbarPins[targetSlot] = { kind = pld.kind, uid = pld.uid }
			selectedCustomCrateUid = nil
			selectedHotbarSlot = targetSlot
		end
		playClickSFX()
		renderHotbar()
		refreshMountButton()
		if renderInventoryModalRef and currentModal == "Inventory" then
			renderInventoryModalRef()
		end
	elseif pld.fromSlot then
		-- Dragged from Hotbar back out (unslot back into Backpack)
		local hudPt = toHudSpacePos(loc)
		local inInv = invWindowRef and invWindowRef.Visible and isPointInGuiObject(hudPt, invWindowRef)
		if inInv or currentModal == "Inventory" then
			customHotbarPins[pld.fromSlot] = nil
			if selectedHotbarSlot == pld.fromSlot then
				selectedHotbarSlot = 0
			end
			playClickSFX()
			renderHotbar()
			refreshMountButton()
			if renderInventoryModalRef and currentModal == "Inventory" then
				renderInventoryModalRef()
			end
		end
	end
	destroyDragGhost()
end)

local function isItemPinnedInHotbar(uid: string): number?
	for s = CUSTOM_SLOT_MIN, CUSTOM_SLOT_MAX do
		local item = customHotbarPins[s]
		if item and item.uid == uid then
			return s
		end
	end
	return nil
end

local function assignOrSelectItemInHotbar(kind: "Crate" | "Pet", uid: string)
	local pinnedSlot = isItemPinnedInHotbar(uid)
	if not pinnedSlot then
		local openSlot: number? = nil
		for s = CUSTOM_SLOT_MIN, CUSTOM_SLOT_MAX do
			if not customHotbarPins[s] then
				openSlot = s
				break
			end
		end
		pinnedSlot = openSlot or CUSTOM_SLOT_MAX
		customHotbarPins[pinnedSlot :: number] = { kind = kind, uid = uid }
		renderHotbar()
	end
	selectedCustomCrateUid = nil
	if selectedHotbarSlot == pinnedSlot then
		selectedHotbarSlot = 0
	else
		selectedHotbarSlot = pinnedSlot :: number
	end
	refreshHotbarSelectionVisuals()
	syncHeldItemFromHotbar()
	refreshMountButton()
end

local function createHotbarSlot(slotIndex: number, modelBuilder: (() -> Model?)?, fallbackIcon: string, label: string, _isLocked: boolean, isSelected: boolean, _borderCol: Color3?, onClick: () -> ()): TextButton
	local slot = Instance.new("TextButton")
	slot.Name = "Slot_" .. tostring(slotIndex)
	slot.LayoutOrder = slotIndex
	slot.Size = UDim2.fromOffset(64, 64)
	slot.BackgroundColor3 = if isSelected then Color3.fromRGB(48, 56, 68) else Color3.fromRGB(16, 18, 22)
	slot.BackgroundTransparency = if isSelected then 0.12 else 0.28
	slot.Text = ""
	slot.AutoButtonColor = false
	slot.Parent = hotbar
	makeCorner(slot, 8)
	local slotStroke = makeStroke(slot, if isSelected then 2.5 else 1.5, if isSelected then Color3.new(1, 1, 1) else Color3.fromRGB(0, 0, 0))
	slotStroke.Transparency = if isSelected then 0 else 0.35
	slotStroke.Name = "SlotStroke"

	local keyTxt = if slotIndex == 10 then "0" else tostring(slotIndex)
	local k = makeOutlinedLabel(slot, keyTxt, UDim2.fromOffset(18, 16), UDim2.fromOffset(5, 2), Color3.fromRGB(226, 232, 240), 1.6)
	k.TextXAlignment = Enum.TextXAlignment.Left
	k.TextScaled = false
	k.TextSize = 12
	k.ZIndex = 3

	local thumbBox = Instance.new("Frame")
	thumbBox.Size = UDim2.fromOffset(48, 38)
	thumbBox.Position = UDim2.fromOffset(8, 6)
	thumbBox.BackgroundTransparency = 1
	thumbBox.Interactable = false
	thumbBox.ZIndex = 2
	thumbBox.Parent = slot

	if modelBuilder then
		setViewportThumbnail(thumbBox, modelBuilder)
	elseif fallbackIcon ~= "" then
		local ic = Instance.new("TextLabel")
		ic.Size = UDim2.fromScale(1, 1)
		ic.BackgroundTransparency = 1
		ic.Text = fallbackIcon
		ic.TextScaled = true
		ic.Interactable = false
		ic.ZIndex = 2
		ic.Parent = thumbBox
	end

	if label ~= "" then
		local nmLbl = makeOutlinedLabel(slot, label, UDim2.new(1, -6, 0, 16), UDim2.new(0, 3, 1, -18), Color3.new(1, 1, 1), 1.6)
		nmLbl.TextScaled = true
		nmLbl.Font = Enum.Font.GothamBold
		nmLbl.TextTruncate = Enum.TextTruncate.None
		nmLbl.Interactable = false
		nmLbl.ZIndex = 3
		local szConstraint = Instance.new("UITextSizeConstraint")
		szConstraint.MinTextSize = 8
		szConstraint.MaxTextSize = 11
		szConstraint.Parent = nmLbl
	end

	if slotIndex < CUSTOM_SLOT_MIN then
		slot.MouseButton1Click:Connect(function()
			playClickSFX()
			onClick()
		end)
	end
	return slot
end

local function reconcileHotbarPins()
	if not profile then
		table.clear(customHotbarPins)
		return
	end

	-- Prune stale or duplicated pins across simplified 8-slot hotbar (3..8)
	local seen: { [string]: boolean } = {}
	local hasPinnedMountPet = false
	for s = CUSTOM_SLOT_MIN, CUSTOM_SLOT_MAX do
		local item = customHotbarPins[s]
		if item then
			local exists = if item.kind == "Crate"
				then (type(profile.crateInventory) == "table" and profile.crateInventory[item.uid] ~= nil)
				else (profile.inventoryAnimals[item.uid] ~= nil)
			if not exists or seen[item.uid] then
				customHotbarPins[s] = nil
			else
				seen[item.uid] = true
				if item.kind == "Pet" then
					hasPinnedMountPet = true
				end
			end
		end
	end

	local candidateList: { HotbarSlotItem } = {}
	if type(profile.crateInventory) == "table" then
		local invCrates: { Types.InventoryCrate } = {}
		for _, c in pairs(profile.crateInventory) do
			table.insert(invCrates, c)
		end
		table.sort(invCrates, function(a, b) return (a.acquiredAt or 0) > (b.acquiredAt or 0) end)
		for _, c in ipairs(invCrates) do
			table.insert(candidateList, { kind = "Crate", uid = c.uid })
		end
	end

	-- Auto-populate ONLY essential mount/ride pet(s): active mounted pet or single best rideable pet
	local mountedUid = tostring(localPlayer:GetAttribute("MountedAnimalUid") or "")
	if mountedUid ~= "" and profile.inventoryAnimals[mountedUid] then
		table.insert(candidateList, { kind = "Pet", uid = mountedUid })
	end
	if not hasPinnedMountPet then
		local bestUid: string? = nil
		local bestTier = -1
		local bestSize = -1
		local bestIncome = -1
		for uid, a in pairs(profile.inventoryAnimals) do
			local sp = AnimalConfig.GetById(a.speciesId)
			local tier = if sp then GameConfig.GetRarityTier(sp.rarity) else 1
			local sz = tonumber(a.sizeRatio) or 1
			local inc = AnimalConfig.ComputeIncomePerSec(a)
			if tier > bestTier
				or (tier == bestTier and sz > bestSize)
				or (tier == bestTier and sz == bestSize and inc > bestIncome) then
				bestTier = tier
				bestSize = sz
				bestIncome = inc
				bestUid = uid
			end
		end
		if bestUid and bestUid ~= mountedUid then
			table.insert(candidateList, { kind = "Pet", uid = bestUid })
		end
	end

	if not hotbarPinsInitialized then
		hotbarPinsInitialized = true
		for _, cand in ipairs(candidateList) do
			knownPinUids[cand.uid] = true
			if not seen[cand.uid] then
				for s = CUSTOM_SLOT_MIN, CUSTOM_SLOT_MAX do
					if not customHotbarPins[s] then
						customHotbarPins[s] = cand
						seen[cand.uid] = true
						break
					end
				end
			end
		end
	else
		-- Auto-slot newly acquired Crates (or first ride pet if none pinned) cleanly without overwriting user's layout
		for _, cand in ipairs(candidateList) do
			if not knownPinUids[cand.uid] then
				knownPinUids[cand.uid] = true
				if cand.kind == "Crate" and not seen[cand.uid] then
					for s = CUSTOM_SLOT_MIN, CUSTOM_SLOT_MAX do
						if not customHotbarPins[s] then
							customHotbarPins[s] = cand
							seen[cand.uid] = true
							break
						end
					end
				end
			elseif cand.kind == "Pet" and not hasPinnedMountPet and not seen[cand.uid] then
				for s = CUSTOM_SLOT_MIN, CUSTOM_SLOT_MAX do
					if not customHotbarPins[s] then
						customHotbarPins[s] = cand
						seen[cand.uid] = true
						hasPinnedMountPet = true
						break
					end
				end
			end
		end
	end
end

local renderedHotbarKeys: { [number]: string } = {}

local function upsertHotbarSlot(slotIndex: number, renderKey: string, factoryFn: () -> TextButton)
	local existing = hotbar:FindFirstChild("Slot_" .. tostring(slotIndex))
	if existing and renderedHotbarKeys[slotIndex] == renderKey then
		return
	end
	if existing then
		existing:Destroy()
	end
	renderedHotbarKeys[slotIndex] = renderKey
	factoryFn()
end

renderHotbar = function()
	-- Custom hotbar disabled; Roblox default CoreGui Backpack renders Tools synced by BackpackToolService
end

local eventTimerBox = Instance.new("Frame")
eventTimerBox.Name = "BottomRightTimer"
eventTimerBox.AnchorPoint = Vector2.new(1, 1)
eventTimerBox.Size = UDim2.fromOffset(164, 40)
eventTimerBox.Position = UDim2.new(1, -12, 1, -10)
eventTimerBox.BackgroundTransparency = 1
eventTimerBox.Parent = gui
makeOutlinedLabel(eventTimerBox, "❄️", UDim2.fromOffset(36, 36), UDim2.fromOffset(0, 2), Color3.fromRGB(142, 234, 255), 2)
local timerLbl = makeOutlinedLabel(eventTimerBox, "In: 10:00", UDim2.fromOffset(122, 34), UDim2.fromOffset(40, 3), Color3.new(1, 1, 1), 2.5)
timerLbl.TextXAlignment = Enum.TextXAlignment.Left

-- ============================================================================
-- 6. DEDICATED MODALS: SHOP | TRAILS | LASSOS | VEHICLES | FUSE | REBIRTH | INDEX | INVENTORY | SETTINGS
-- ============================================================================
local renderActiveModal: () -> ()
local lastAutoZoneModal: string? = nil
local dismissedStandZoneModal: string? = nil
local trailState: {
	activePreviewId: string?,
	previewBar: Frame?,
	stopPreview: (() -> ())?,
	refreshLive: (() -> ())?,
} = {}

openModal = function(name: string?, fromStandZone: boolean?)
	if name == nil and not fromStandZone and lastAutoZoneModal then
		dismissedStandZoneModal = lastAutoZoneModal
	end
	if fromStandZone then
		currentModal = name
	else
		currentModal = if currentModal == name then nil else name
	end
	if currentModal ~= nil and trailState.activePreviewId ~= nil and trailState.stopPreview then
		trailState.stopPreview()
	end
	if currentModal == "Fuse" then
		fusePickerSlot = nil
	end
	renderActiveModal()
end

local function makeDedicatedModal(modalName: string, titleText: string, topCol: Color3, botCol: Color3, useGrid: boolean, cellW: number?, cellH: number?): (Frame, ScrollingFrame)
	local win = Instance.new("Frame")
	win.Name = modalName
	win.AnchorPoint = Vector2.new(0.5, 0.5)
	win.Size = UDim2.fromOffset(686, 456)
	win.Position = UDim2.fromScale(0.5, 0.5)
	win.BackgroundColor3 = Color3.fromRGB(16, 20, 30)
	win.Visible = false
	win.Parent = gui
	makeCorner(win, 14)
	makeStroke(win, 2.2, Color3.fromRGB(54, 68, 98))

	makeWindowHeader(win, titleText, topCol, botCol, function()
		openModal(nil)
	end)

	local scroll = Instance.new("ScrollingFrame")
	scroll.Name = "ModalScroll"
	scroll.Size = UDim2.new(1, -24, 1, -68)
	scroll.Position = UDim2.fromOffset(12, 58)
	scroll.BackgroundColor3 = Color3.fromRGB(11, 14, 22)
	scroll.BorderSizePixel = 0
	scroll.ScrollBarThickness = 6
	scroll.ScrollBarImageColor3 = Color3.fromRGB(92, 118, 162)
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.CanvasSize = UDim2.fromScale(0, 0)
	scroll.Parent = win
	makeCorner(scroll, 10)
	makeStroke(scroll, 1.2, Color3.fromRGB(34, 44, 66))

	if useGrid then
		local gl = Instance.new("UIGridLayout")
		gl.CellSize = UDim2.fromOffset(cellW or 206, cellH or 232)
		gl.CellPadding = UDim2.fromOffset(10, 10)
		gl.SortOrder = Enum.SortOrder.LayoutOrder
		gl.HorizontalAlignment = Enum.HorizontalAlignment.Center
		gl.Parent = scroll
	else
		local ll = Instance.new("UIListLayout")
		ll.Padding = UDim.new(0, 10)
		ll.SortOrder = Enum.SortOrder.LayoutOrder
		ll.HorizontalAlignment = Enum.HorizontalAlignment.Center
		ll.Parent = scroll
	end

	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 10)
	pad.PaddingBottom = UDim.new(0, 12)
	pad.PaddingLeft = UDim.new(0, 10)
	pad.PaddingRight = UDim.new(0, 10)
	pad.Parent = scroll

	return win, scroll
end

local function clearScrollItems(scroll: ScrollingFrame)
	for _, ch in ipairs(scroll:GetChildren()) do
		if not ch:IsA("UIListLayout") and not ch:IsA("UIGridLayout") and not ch:IsA("UIPadding") then
			ch:Destroy()
		end
	end
end

local function addActionRow(scroll: ScrollingFrame, titleStr: string, subStr: string, btnStr: string, btnCol: Color3, cb: () -> ())
	local r = Instance.new("Frame")
	r.Size = UDim2.new(0.96, 0, 0, 58)
	r.BackgroundColor3 = Color3.fromRGB(36, 40, 52)
	r.Parent = scroll
	makeCorner(r, 8)
	makeStroke(r, 2)

	makeOutlinedLabel(r, titleStr, UDim2.new(0.68, -12, 0, 26), UDim2.fromOffset(10, 4), Color3.new(1, 1, 1), 2).TextXAlignment = Enum.TextXAlignment.Left
	makeOutlinedLabel(r, subStr, UDim2.new(0.68, -12, 0, 20), UDim2.fromOffset(10, 32), Color3.fromRGB(192, 212, 238), 1.6).TextXAlignment = Enum.TextXAlignment.Left

	local b = Instance.new("TextButton")
	b.Size = UDim2.new(0.28, -10, 0, 40)
	b.Position = UDim2.new(0.71, 0, 0, 9)
	b.BackgroundColor3 = btnCol
	b.Text = btnStr
	b.TextColor3 = Color3.new(1, 1, 1)
	b.Font = Enum.Font.FredokaOne
	b.TextScaled = true
	b.Parent = r
	makeCorner(b, 8)
	makeStroke(b, 2)
	makeTextStroke(b, 1.8)
	b.MouseButton1Click:Connect(function()
		playClickSFX()
		cb()
	end)
end

local function addShopGridCard(
	scroll: ScrollingFrame,
	cardTitle: string,
	statLine1: string,
	statLine2: string,
	accentCol: Color3,
	btnText: string,
	btnCol: Color3,
	previewBuilder: ((Frame) -> ())?,
	onBuyClick: () -> (),
	layoutOrder: number?
)
	local card = Instance.new("Frame")
	card.BackgroundColor3 = Color3.new(1, 1, 1)
	card.ClipsDescendants = true
	if layoutOrder then
		card.LayoutOrder = layoutOrder
	end
	card.Parent = scroll
	makeCorner(card, 12)
	makeStroke(card, 1.6, accentCol:Lerp(Color3.fromRGB(48, 60, 88), 0.45))
	makeGradient(card, Color3.fromRGB(24, 29, 44), Color3.fromRGB(15, 19, 29), 90)

	local topBar = Instance.new("Frame")
	topBar.Size = UDim2.new(1, 0, 0, 4)
	topBar.BackgroundColor3 = accentCol
	topBar.BorderSizePixel = 0
	topBar.Parent = card

	local tLbl = makeOutlinedLabel(card, cardTitle, UDim2.new(1, -16, 0, 24), UDim2.fromOffset(8, 8), Color3.new(1, 1, 1), 1.6)
	tLbl.TextXAlignment = Enum.TextXAlignment.Center
	tLbl.TextTruncate = Enum.TextTruncate.AtEnd
	local tCap = Instance.new("UITextSizeConstraint")
	tCap.MinTextSize = 11
	tCap.MaxTextSize = 16
	tCap.Parent = tLbl

	local previewFrame = Instance.new("Frame")
	previewFrame.Size = UDim2.new(1, -20, 0, 92)
	previewFrame.Position = UDim2.fromOffset(10, 34)
	previewFrame.BackgroundColor3 = Color3.fromRGB(12, 16, 25)
	previewFrame.Parent = card
	makeCorner(previewFrame, 9)
	makeStroke(previewFrame, 1.4, accentCol:Lerp(Color3.fromRGB(38, 48, 70), 0.45))
	if previewBuilder then
		previewBuilder(previewFrame)
	end

	local s1 = makeOutlinedLabel(card, statLine1, UDim2.new(1, -16, 0, 20), UDim2.fromOffset(8, 130), accentCol:Lerp(Color3.new(1, 1, 1), 0.25), 1.5)
	s1.TextTruncate = Enum.TextTruncate.AtEnd
	local s1Cap = Instance.new("UITextSizeConstraint")
	s1Cap.MinTextSize = 10
	s1Cap.MaxTextSize = 14
	s1Cap.Parent = s1

	local s2 = makeOutlinedLabel(card, statLine2, UDim2.new(1, -16, 0, 18), UDim2.fromOffset(8, 151), Color3.fromRGB(194, 212, 236), 1.4)
	s2.TextTruncate = Enum.TextTruncate.AtEnd
	local s2Cap = Instance.new("UITextSizeConstraint")
	s2Cap.MinTextSize = 10
	s2Cap.MaxTextSize = 12
	s2Cap.Parent = s2

	local btn = Instance.new("TextButton")
	btn.Size = UDim2.new(1, -20, 0, 38)
	btn.Position = UDim2.new(0, 10, 1, -46)
	btn.BackgroundColor3 = btnCol
	btn.Text = btnText
	btn.TextColor3 = Color3.new(1, 1, 1)
	btn.Font = Enum.Font.FredokaOne
	btn.TextScaled = true
	btn.TextTruncate = Enum.TextTruncate.AtEnd
	btn.Parent = card
	makeCorner(btn, 9)
	makeStroke(btn, 1.8, Color3.fromRGB(16, 20, 28))
	makeTextStroke(btn, 1.6)
	local bCap = Instance.new("UITextSizeConstraint")
	bCap.MinTextSize = 11
	bCap.MaxTextSize = 16
	bCap.Parent = btn
	btn.MouseButton1Click:Connect(function()
		playClickSFX()
		onBuyClick()
	end)
	return btn
end

-- A1. FEATURED & ROBUX SHOP MODAL (Strictly Passes & Packs — not merged with Trails/Lassos/Vehicles!)
local shopWindow, shopScroll = makeDedicatedModal("ShopModal", "Ranger Shop", Color3.fromRGB(132, 255, 42), Color3.fromRGB(64, 198, 18), false)
local renderShopModal: () -> ()
do
	local shopHeader = shopWindow:FindFirstChild("Header")
	if shopHeader then
		for _, ch in ipairs(shopHeader:GetChildren()) do
			if ch:IsA("TextLabel") then
				ch.Position = UDim2.new(0, 56, 0.09, 0)
				ch.Size = UDim2.new(1, -110, 0.82, 0)
			end
		end
		local cornerIcon = Instance.new("ImageLabel")
		cornerIcon.Name = "HeaderCornerIcon"
		cornerIcon.Size = UDim2.fromOffset(54, 54)
		cornerIcon.Position = UDim2.fromOffset(-10, -8)
		cornerIcon.BackgroundTransparency = 1
		cornerIcon.Image = RewardConfig.ICONS.Shop
		cornerIcon.ScaleType = Enum.ScaleType.Fit
		cornerIcon.ZIndex = 6
		cornerIcon.Parent = shopHeader.Parent
	end

	local shopBuilt = false
	renderShopModal = function()
		if not profile then return end
		if shopBuilt then return end
		shopBuilt = true
		clearScrollItems(shopScroll)

		makeOutlinedLabel(shopScroll, "~ Featured ~", UDim2.new(0.95, 0, 0, 28), UDim2.new(), Color3.fromRGB(255, 224, 102), 2.5)

		local featCard = Instance.new("Frame")
		featCard.Size = UDim2.new(0.96, 0, 0, 198)
		featCard.BackgroundColor3 = Color3.fromRGB(64, 88, 178)
		featCard.Parent = shopScroll
		makeCorner(featCard, 10)
		makeStroke(featCard, 3.5, Color3.fromRGB(255, 204, 52))
		makeGradient(featCard, Color3.fromRGB(88, 126, 232), Color3.fromRGB(38, 48, 118))

		local tagNew = makeOutlinedLabel(featCard, "NEW!", UDim2.fromOffset(64, 26), UDim2.fromOffset(10, 10), Color3.new(1, 1, 1), 2)
		tagNew.BackgroundColor3 = Color3.fromRGB(218, 38, 38)
		tagNew.BackgroundTransparency = 0
		makeCorner(tagNew, 6)
		makeStroke(tagNew, 2)

		local fTitle = makeOutlinedLabel(featCard, "FANTASY RESCUE PACK", UDim2.fromOffset(280, 36), UDim2.fromOffset(82, 6), Color3.fromRGB(255, 214, 62), 2.8)
		fTitle.TextXAlignment = Enum.TextXAlignment.Left
		makeOutlinedLabel(featCard, "Limited Time! Top Rare & Mythic Pets", UDim2.fromOffset(260, 20), UDim2.fromOffset(84, 40), Color3.fromRGB(240, 245, 255), 2).TextXAlignment = Enum.TextXAlignment.Left

		local featuredSpecies = {
			{ id = "AntlerStag", chance = "48%" },
			{ id = "AlbinoGator", chance = "30.9%" },
			{ id = "SolarManeLion", chance = "15%" },
			{ id = "GlacierMammoth", chance = "5%" },
			{ id = "InfernoPhoenix", chance = "1%" },
			{ id = "MythicWhiteTiger", chance = "0.1%" },
		}
		local row = Instance.new("Frame")
		row.Size = UDim2.new(1, -20, 0, 82)
		row.Position = UDim2.fromOffset(10, 68)
		row.BackgroundTransparency = 1
		row.Parent = featCard
		local rLay = Instance.new("UIListLayout")
		rLay.FillDirection = Enum.FillDirection.Horizontal
		rLay.HorizontalAlignment = Enum.HorizontalAlignment.Center
		rLay.Padding = UDim.new(0, 6)
		rLay.Parent = row

		for _, item in ipairs(featuredSpecies) do
			local sc = Instance.new("Frame")
			sc.Size = UDim2.fromOffset(92, 80)
			sc.BackgroundTransparency = 1
			sc.Parent = row
			local box = makeAnimalIconFrame(sc, item.id, "None", false)
			local chLbl = makeOutlinedLabel(box, item.chance, UDim2.new(1, -6, 0, 20), UDim2.new(0, 3, 1, -22), Color3.new(1, 1, 1), 2)
			chLbl.TextXAlignment = Enum.TextXAlignment.Right
		end

		local packBtn = Instance.new("TextButton")
		packBtn.Size = UDim2.fromOffset(220, 34)
		packBtn.Position = UDim2.new(0.5, -110, 1, -42)
		packBtn.BackgroundColor3 = Color3.fromRGB(64, 214, 48)
		packBtn.Text = "Starter Ranger Pack (99 R$)"
		packBtn.TextColor3 = Color3.new(1, 1, 1)
		packBtn.Font = Enum.Font.FredokaOne
		packBtn.TextScaled = true
		packBtn.Parent = featCard
		makeCorner(packBtn, 8)
		makeStroke(packBtn, 2.5)
		makeTextStroke(packBtn, 2)
		packBtn.MouseButton1Click:Connect(function()
			Remotes.Get("PromptProduct"):FireServer("StarterPack")
		end)

		makeOutlinedLabel(shopScroll, "~ Game Passes ~", UDim2.new(0.95, 0, 0, 28), UDim2.new(), Color3.fromRGB(255, 224, 102), 2.5)

		local gpGridHolder = Instance.new("Frame")
		gpGridHolder.Size = UDim2.new(0.96, 0, 0, 390)
		gpGridHolder.BackgroundTransparency = 1
		gpGridHolder.Parent = shopScroll
		local gpGrid = Instance.new("UIGridLayout")
		gpGrid.CellSize = UDim2.fromOffset(298, 120)
		gpGrid.CellPadding = UDim2.fromOffset(10, 10)
		gpGrid.HorizontalAlignment = Enum.HorizontalAlignment.Center
		gpGrid.Parent = gpGridHolder

		local gpConfigs = {
			{ key = "DoublePull", icon = "🪢", topC = Color3.fromRGB(48, 224, 255), botC = Color3.fromRGB(24, 118, 232) },
			{ key = "VIP", icon = "💵", topC = Color3.fromRGB(255, 224, 72), botC = Color3.fromRGB(244, 138, 28) },
			{ key = "DoubleSpeed", icon = "👟", topC = Color3.fromRGB(238, 86, 255), botC = Color3.fromRGB(118, 48, 232) },
			{ key = "AutoUnboxCollect", icon = "📦", topC = Color3.fromRGB(255, 168, 52), botC = Color3.fromRGB(224, 58, 48) },
			{ key = "DualTowHook", icon = "🪝", topC = Color3.fromRGB(72, 238, 162), botC = Color3.fromRGB(28, 152, 108) },
			{ key = "ExtraZooCapacity", icon = "🐾", topC = Color3.fromRGB(255, 112, 178), botC = Color3.fromRGB(182, 48, 118) },
		}
		for _, gpc in ipairs(gpConfigs) do
			local def = (MonetizationConfig.GAME_PASSES :: any)[gpc.key]
			local card = Instance.new("Frame")
			card.BackgroundColor3 = Color3.new(1, 1, 1)
			card.Parent = gpGridHolder
			makeCorner(card, 10)
			makeStroke(card, 2.8)
			makeGradient(card, gpc.topC, gpc.botC)

			local badge = Instance.new("TextLabel")
			badge.Size = UDim2.fromOffset(64, 64)
			badge.Position = UDim2.fromOffset(10, 10)
			badge.BackgroundColor3 = Color3.fromRGB(28, 36, 52)
			badge.BackgroundTransparency = 0.2
			badge.Text = gpc.icon
			badge.TextScaled = true
			badge.Parent = card
			makeCorner(badge, 32)
			makeStroke(badge, 2.5)

			makeOutlinedLabel(card, def.name, UDim2.new(1, -86, 0, 24), UDim2.fromOffset(80, 6), Color3.new(1, 1, 1), 2.2).TextXAlignment = Enum.TextXAlignment.Left
			local desc = makeOutlinedLabel(card, def.description, UDim2.new(1, -86, 0, 38), UDim2.fromOffset(80, 32), Color3.fromRGB(224, 255, 224), 1.8)
			desc.TextXAlignment = Enum.TextXAlignment.Left

			local buyBtn = Instance.new("TextButton")
			buyBtn.Size = UDim2.new(1, -92, 0, 32)
			buyBtn.Position = UDim2.fromOffset(82, 78)
			buyBtn.BackgroundColor3 = Color3.fromRGB(72, 224, 48)
			buyBtn.Text = "R$ " .. tostring(def.priceRobux)
			buyBtn.TextColor3 = Color3.new(1, 1, 1)
			buyBtn.Font = Enum.Font.FredokaOne
			buyBtn.TextScaled = true
			buyBtn.Parent = card
			makeCorner(buyBtn, 8)
			makeStroke(buyBtn, 2.2)
			makeTextStroke(buyBtn, 2)
			buyBtn.MouseButton1Click:Connect(function()
				Remotes.Get("PromptGamePass"):FireServer(gpc.key)
			end)
		end
	end
end

-- A2. DEDICATED TRAILS SHOP MODAL (Strict Rarity Ordering, Responsive Grid, Live Preview & Clean Modern UX)
local trailsWindow, trailsScroll = makeDedicatedModal("TrailsModal", "Trails Shop", Color3.fromRGB(48, 212, 255), Color3.fromRGB(22, 118, 224), true, 206, 296)
local renderTrailsModal: () -> ()
do
	trailsWindow.Size = UDim2.fromOffset(686, 492)
	trailsScroll.Position = UDim2.fromOffset(12, 142)
	trailsScroll.Size = UDim2.new(1, -24, 1, -152)

	local sortedTrails: { Types.TrailDefinition } = table.clone(TrailConfig)
	table.sort(sortedTrails, function(a, b)
		local ra = GameConfig.GetRarityTier((a.rarity or "Common") :: any)
		local rb = GameConfig.GetRarityTier((b.rarity or "Common") :: any)
		if ra ~= rb then
			return ra < rb
		end
		if a.tier ~= b.tier then
			return a.tier < b.tier
		end
		return a.cost < b.cost
	end)

	local TRAIL_CATEGORIES: { string } = { "All", "Owned", "Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic" }
	local TRAIL_CAT_COLORS: { [string]: Color3 } = {
		All = Color3.fromRGB(48, 186, 255),
		Owned = Color3.fromRGB(58, 204, 118),
	}
	local selectedTrailCategory = "All"

	type TrailCardRefs = {
		card: Frame,
		cardStroke: UIStroke,
		statusBadge: TextLabel,
		prevBtn: TextButton,
		eqBtn: TextButton,
		cashBtn: TextButton,
		rbxBtn: TextButton?,
	}
	local trailCardCache: { [string]: TrailCardRefs } = {}
	local trailCategoryBtns: { [string]: { btn: TextButton, stroke: UIStroke } } = {}

	-- Top Status Bar inside TrailsModal: Cash balance, Equipped summary & quick Unequip button
	local trailStatusBar = Instance.new("Frame")
	trailStatusBar.Name = "TrailStatusBar"
	trailStatusBar.Size = UDim2.new(1, -24, 0, 38)
	trailStatusBar.Position = UDim2.fromOffset(12, 58)
	trailStatusBar.BackgroundColor3 = Color3.fromRGB(18, 23, 35)
	trailStatusBar.Parent = trailsWindow
	makeCorner(trailStatusBar, 9)
	makeStroke(trailStatusBar, 1.5, Color3.fromRGB(48, 62, 92))

	local trailCashPill = Instance.new("Frame")
	trailCashPill.Size = UDim2.fromOffset(132, 28)
	trailCashPill.Position = UDim2.fromOffset(6, 5)
	trailCashPill.BackgroundColor3 = Color3.fromRGB(20, 46, 32)
	trailCashPill.Parent = trailStatusBar
	makeCorner(trailCashPill, 7)
	makeStroke(trailCashPill, 1.4, Color3.fromRGB(68, 212, 118))
	local trailCashLbl = makeOutlinedLabel(trailCashPill, "💵 $0", UDim2.new(1, -10, 1, -4), UDim2.fromOffset(5, 2), Color3.fromRGB(132, 255, 148), 1.6)
	trailCashLbl.TextTruncate = Enum.TextTruncate.AtEnd
	local cashCap = Instance.new("UITextSizeConstraint")
	cashCap.MinTextSize = 10
	cashCap.MaxTextSize = 15
	cashCap.Parent = trailCashLbl

	local trailEqLbl = makeOutlinedLabel(
		trailStatusBar,
		"Equipped: None",
		UDim2.new(1, -152, 1, -6),
		UDim2.fromOffset(146, 3),
		Color3.fromRGB(220, 236, 255),
		1.5
	)
	trailEqLbl.TextScaled = false
	trailEqLbl.TextSize = 14
	trailEqLbl.TextXAlignment = Enum.TextXAlignment.Left
	trailEqLbl.TextTruncate = Enum.TextTruncate.AtEnd

	local trailUnequipTopBtn = Instance.new("TextButton")
	trailUnequipTopBtn.Size = UDim2.fromOffset(88, 28)
	trailUnequipTopBtn.Position = UDim2.new(1, -94, 0, 5)
	trailUnequipTopBtn.BackgroundColor3 = Color3.fromRGB(214, 62, 72)
	trailUnequipTopBtn.Text = "Unequip"
	trailUnequipTopBtn.TextColor3 = Color3.new(1, 1, 1)
	trailUnequipTopBtn.Font = Enum.Font.FredokaOne
	trailUnequipTopBtn.TextScaled = true
	trailUnequipTopBtn.Visible = false
	trailUnequipTopBtn.Parent = trailStatusBar
	makeCorner(trailUnequipTopBtn, 7)
	makeStroke(trailUnequipTopBtn, 1.5, Color3.fromRGB(18, 22, 30))
	makeTextStroke(trailUnequipTopBtn, 1.5)
	local unqCap = Instance.new("UITextSizeConstraint")
	unqCap.MinTextSize = 10
	unqCap.MaxTextSize = 14
	unqCap.Parent = trailUnequipTopBtn
	trailUnequipTopBtn.MouseButton1Click:Connect(function()
		playClickSFX()
		Remotes.Get("EquipTrail"):FireServer("")
	end)

	-- Rarity Filter Bar inside TrailsModal
	local trailRarityBar = Instance.new("ScrollingFrame")
	trailRarityBar.Name = "TrailRarityBar"
	trailRarityBar.Size = UDim2.new(1, -24, 0, 34)
	trailRarityBar.Position = UDim2.fromOffset(12, 102)
	trailRarityBar.BackgroundTransparency = 1
	trailRarityBar.BorderSizePixel = 0
	trailRarityBar.ScrollBarThickness = 0
	trailRarityBar.ScrollingDirection = Enum.ScrollingDirection.X
	trailRarityBar.AutomaticCanvasSize = Enum.AutomaticSize.X
	trailRarityBar.CanvasSize = UDim2.fromScale(0, 0)
	trailRarityBar.Parent = trailsWindow

	local trailRarityPad = Instance.new("UIPadding")
	trailRarityPad.PaddingLeft = UDim.new(0, 2)
	trailRarityPad.PaddingRight = UDim.new(0, 4)
	trailRarityPad.PaddingTop = UDim.new(0, 2)
	trailRarityPad.PaddingBottom = UDim.new(0, 2)
	trailRarityPad.Parent = trailRarityBar

	local trailRarityList = Instance.new("UIListLayout")
	trailRarityList.FillDirection = Enum.FillDirection.Horizontal
	trailRarityList.VerticalAlignment = Enum.VerticalAlignment.Center
	trailRarityList.Padding = UDim.new(0, 6)
	trailRarityList.SortOrder = Enum.SortOrder.LayoutOrder
	trailRarityList.Parent = trailRarityBar

	-- Floating Live Preview Bar (visible while testing a trail around the map before buying)
	local trailPreviewBar = Instance.new("Frame")
	trailPreviewBar.Name = "TrailPreviewBar"
	trailPreviewBar.AnchorPoint = Vector2.new(0.5, 0)
	trailPreviewBar.Size = UDim2.fromOffset(520, 50)
	trailPreviewBar.Position = UDim2.new(0.5, 0, 0, 14)
	trailPreviewBar.BackgroundColor3 = Color3.fromRGB(16, 22, 34)
	trailPreviewBar.Visible = false
	trailPreviewBar.ZIndex = 40
	trailPreviewBar.Parent = gui
	makeCorner(trailPreviewBar, 12)
	makeStroke(trailPreviewBar, 2.0, Color3.fromRGB(58, 224, 255))
	trailState.previewBar = trailPreviewBar

	local previewInfoLbl = makeOutlinedLabel(
		trailPreviewBar,
		"👁 Previewing Trail • Run!",
		UDim2.new(1, -252, 1, -8),
		UDim2.fromOffset(12, 4),
		Color3.new(1, 1, 1),
		1.8
	)
	previewInfoLbl.TextXAlignment = Enum.TextXAlignment.Left
	previewInfoLbl.TextTruncate = Enum.TextTruncate.AtEnd
	previewInfoLbl.ZIndex = 41
	local pInfoCap = Instance.new("UITextSizeConstraint")
	pInfoCap.MinTextSize = 10
	pInfoCap.MaxTextSize = 15
	pInfoCap.Parent = previewInfoLbl

	local previewActionBtn = Instance.new("TextButton")
	previewActionBtn.Size = UDim2.fromOffset(100, 34)
	previewActionBtn.Position = UDim2.new(1, -236, 0, 8)
	previewActionBtn.BackgroundColor3 = Color3.fromRGB(64, 206, 98)
	previewActionBtn.Text = "Buy"
	previewActionBtn.TextColor3 = Color3.new(1, 1, 1)
	previewActionBtn.Font = Enum.Font.FredokaOne
	previewActionBtn.TextScaled = true
	previewActionBtn.TextTruncate = Enum.TextTruncate.AtEnd
	previewActionBtn.ZIndex = 41
	previewActionBtn.Parent = trailPreviewBar
	makeCorner(previewActionBtn, 8)
	makeStroke(previewActionBtn, 1.6, Color3.fromRGB(16, 20, 28))
	makeTextStroke(previewActionBtn, 1.6)
	local pActCap = Instance.new("UITextSizeConstraint")
	pActCap.MinTextSize = 10
	pActCap.MaxTextSize = 14
	pActCap.Parent = previewActionBtn

	local previewShopBtn = Instance.new("TextButton")
	previewShopBtn.Size = UDim2.fromOffset(64, 34)
	previewShopBtn.Position = UDim2.new(1, -130, 0, 8)
	previewShopBtn.BackgroundColor3 = Color3.fromRGB(48, 168, 242)
	previewShopBtn.Text = "Shop"
	previewShopBtn.TextColor3 = Color3.new(1, 1, 1)
	previewShopBtn.Font = Enum.Font.FredokaOne
	previewShopBtn.TextScaled = true
	previewShopBtn.ZIndex = 41
	previewShopBtn.Parent = trailPreviewBar
	makeCorner(previewShopBtn, 8)
	makeStroke(previewShopBtn, 1.6, Color3.fromRGB(16, 20, 28))
	makeTextStroke(previewShopBtn, 1.6)
	local pShopCap = Instance.new("UITextSizeConstraint")
	pShopCap.MinTextSize = 10
	pShopCap.MaxTextSize = 14
	pShopCap.Parent = previewShopBtn

	local previewStopBtn = Instance.new("TextButton")
	previewStopBtn.Size = UDim2.fromOffset(56, 34)
	previewStopBtn.Position = UDim2.new(1, -62, 0, 8)
	previewStopBtn.BackgroundColor3 = Color3.fromRGB(214, 62, 72)
	previewStopBtn.Text = "Stop"
	previewStopBtn.TextColor3 = Color3.new(1, 1, 1)
	previewStopBtn.Font = Enum.Font.FredokaOne
	previewStopBtn.TextScaled = true
	previewStopBtn.ZIndex = 41
	previewStopBtn.Parent = trailPreviewBar
	makeCorner(previewStopBtn, 8)
	makeStroke(previewStopBtn, 1.6, Color3.fromRGB(16, 20, 28))
	makeTextStroke(previewStopBtn, 1.6)
	local pStopCap = Instance.new("UITextSizeConstraint")
	pStopCap.MinTextSize = 10
	pStopCap.MaxTextSize = 14
	pStopCap.Parent = previewStopBtn

	local previewEndsAt = 0
	local previewToken = 0

	local function findTrailConfigById(trailId: string): Types.TrailDefinition?
		for _, t in ipairs(TrailConfig) do
			if t.id == trailId then
				return t
			end
		end
		return nil
	end

	local function refreshTrailPreviewBar()
		if not trailState.activePreviewId then
			trailPreviewBar.Visible = false
			return
		end
		local def = findTrailConfigById(trailState.activePreviewId)
		if not def then
			trailPreviewBar.Visible = false
			return
		end
		local rem = math.max(0, math.ceil(previewEndsAt - os.clock()))
		previewInfoLbl.Text = string.format("👁 PREVIEW: %s (%s) • %ds", def.name, def.rarity or "Common", rem)

		local owned = profile ~= nil and profile.ownedTrails[def.id] == true
		local isEq = profile ~= nil and profile.equippedTrail == def.id
		if owned then
			if isEq then
				previewActionBtn.Visible = false
			else
				previewActionBtn.Visible = true
				previewActionBtn.Text = "Equip"
				previewActionBtn.BackgroundColor3 = Color3.fromRGB(64, 206, 98)
			end
		else
			previewActionBtn.Visible = true
			previewActionBtn.Text = if def.cost == 0 then "FREE" else ("Buy $" .. FormatUtil.Number(def.cost))
			local canAfford = profile ~= nil and (profile.coins >= def.cost)
			previewActionBtn.BackgroundColor3 = if canAfford then Color3.fromRGB(64, 206, 98) else Color3.fromRGB(116, 66, 72)
		end
		trailPreviewBar.Visible = true
	end

	local function refreshTrailCardState(t: Types.TrailDefinition, refs: TrailCardRefs)
		if not profile then return end
		local owned = profile.ownedTrails[t.id] == true
		local eq = profile.equippedTrail == t.id
		local isPreviewing = (trailState.activePreviewId == t.id)
		local rarityName = t.rarity or "Common"
		local rarityCol = (GameConfig.RARITY_COLORS :: any)[rarityName] or Color3.fromRGB(168, 182, 172)

		refs.statusBadge.Visible = owned
		if owned then
			refs.statusBadge.Text = if eq then "EQUIPPED" else "OWNED"
			refs.statusBadge.BackgroundColor3 = if eq then Color3.fromRGB(242, 182, 36) else Color3.fromRGB(48, 174, 245)
		end
		refs.cardStroke.Color = if eq
			then Color3.fromRGB(255, 214, 72)
			elseif isPreviewing then Color3.fromRGB(72, 224, 255)
			else rarityCol:Lerp(Color3.fromRGB(48, 60, 88), 0.45)
		refs.cardStroke.Thickness = if eq or isPreviewing then 2.4 else 1.6

		refs.prevBtn.BackgroundColor3 = if isPreviewing then Color3.fromRGB(238, 168, 38) else Color3.fromRGB(36, 126, 224)
		refs.prevBtn.Text = if isPreviewing then "👁 Previewing" else "👁 Live Preview"

		refs.eqBtn.Visible = owned
		refs.eqBtn.BackgroundColor3 = if eq then Color3.fromRGB(214, 66, 74) else Color3.fromRGB(64, 206, 98)
		refs.eqBtn.Text = if eq then "Unequip" else "Equip"

		refs.cashBtn.Visible = not owned
		if not owned then
			local canAfford = profile.coins >= t.cost
			refs.cashBtn.BackgroundColor3 = if canAfford then Color3.fromRGB(64, 206, 98) else Color3.fromRGB(96, 54, 62)
		end
		if refs.rbxBtn then
			refs.rbxBtn.Visible = not owned
		end
	end

	local function refreshTrailStatusAndTabs()
		if not profile then return end
		trailCashLbl.Text = "💵 $" .. FormatUtil.Number(profile.coins or 0)

		local eqDef = if profile.equippedTrail ~= "" then findTrailConfigById(profile.equippedTrail) else nil
		if eqDef then
			local cashText = if eqDef.cashBonus > 0 then string.format(" • +%d%% $", math.round(eqDef.cashBonus * 100)) else ""
			trailEqLbl.Size = UDim2.new(1, -248, 1, -6)
			trailEqLbl.Text = string.format("%s (x%s Spd%s)", eqDef.name, FormatUtil.Multiplier(eqDef.speedMultiplier), cashText)
			trailEqLbl.TextColor3 = Color3.fromRGB(142, 255, 168)
			trailUnequipTopBtn.Visible = true
		else
			trailEqLbl.Size = UDim2.new(1, -156, 1, -6)
			trailEqLbl.Text = "Equipped: None"
			trailEqLbl.TextColor3 = Color3.fromRGB(192, 206, 228)
			trailUnequipTopBtn.Visible = false
		end

		-- Count trails per category
		local counts: { [string]: number } = { All = #TrailConfig, Owned = 0 }
		for _, t in ipairs(TrailConfig) do
			local rar = t.rarity or "Common"
			counts[rar] = (counts[rar] or 0) + 1
			if profile.ownedTrails[t.id] == true then
				counts.Owned += 1
			end
		end

		for _, cat in ipairs(TRAIL_CATEGORIES) do
			local tabRefs = trailCategoryBtns[cat]
			if tabRefs then
				local baseCol = TRAIL_CAT_COLORS[cat] or (GameConfig.RARITY_COLORS :: any)[cat] or Color3.fromRGB(168, 182, 172)
				local isSel = (selectedTrailCategory == cat)
				tabRefs.btn.Text = string.format("%s (%d)", cat, counts[cat] or 0)
				tabRefs.btn.BackgroundColor3 = if isSel then baseCol else Color3.fromRGB(24, 30, 44)
				tabRefs.stroke.Color = if isSel then Color3.new(1, 1, 1) else baseCol:Lerp(Color3.fromRGB(54, 68, 96), 0.45)
				tabRefs.stroke.Thickness = if isSel then 2.0 else 1.4
			end
		end

		for _, t in ipairs(sortedTrails) do
			local refs = trailCardCache[t.id]
			if refs then
				local owned = profile.ownedTrails[t.id] == true
				local show = if selectedTrailCategory == "All"
					then true
					elseif selectedTrailCategory == "Owned" then owned
					else (t.rarity or "Common") == selectedTrailCategory
				refs.card.Visible = show
			end
		end
	end

	trailState.stopPreview = function()
		previewToken += 1
		trailState.activePreviewId = nil
		localPlayer:SetAttribute("PreviewTrailId", "")
		trailPreviewBar.Visible = false
		if currentModal == "Trails" and profile then
			for _, t in ipairs(sortedTrails) do
				local refs = trailCardCache[t.id]
				if refs then
					refreshTrailCardState(t, refs)
				end
			end
		end
	end

	local function startTrailPreview(trailId: string)
		local def = findTrailConfigById(trailId)
		if not def then return end

		previewToken += 1
		local myToken = previewToken
		trailState.activePreviewId = trailId
		previewEndsAt = os.clock() + 15
		localPlayer:SetAttribute("PreviewTrailId", trailId)

		-- Minimize modal so player can freely run and watch live trail VFX around the Hub
		dismissedStandZoneModal = "Trails"
		currentModal = nil
		renderActiveModal()
		refreshTrailPreviewBar()

		task.spawn(function()
			while previewToken == myToken do
				if os.clock() >= previewEndsAt then
					if trailState.stopPreview then
						trailState.stopPreview()
					end
					break
				end
				refreshTrailPreviewBar()
				task.wait(0.25)
			end
		end)
	end

	previewActionBtn.MouseButton1Click:Connect(function()
		playClickSFX()
		local pid = trailState.activePreviewId
		if not pid or not profile then return end
		if profile.ownedTrails[pid] then
			Remotes.Get("EquipTrail"):FireServer(pid)
			if trailState.stopPreview then
				trailState.stopPreview()
			end
		else
			Remotes.Get("BuyTrail"):FireServer(pid)
		end
	end)

	previewShopBtn.MouseButton1Click:Connect(function()
		playClickSFX()
		if trailState.stopPreview then
			trailState.stopPreview()
		end
		openModal("Trails", false)
	end)

	previewStopBtn.MouseButton1Click:Connect(function()
		playClickSFX()
		if trailState.stopPreview then
			trailState.stopPreview()
		end
	end)

	-- Build Rarity Filter Tabs once
	for idx, cat in ipairs(TRAIL_CATEGORIES) do
		local btn = Instance.new("TextButton")
		btn.Name = "RarityTab_" .. cat
		btn.LayoutOrder = idx
		btn.Size = UDim2.fromOffset(0, 28)
		btn.AutomaticSize = Enum.AutomaticSize.X
		btn.BackgroundColor3 = Color3.fromRGB(24, 30, 44)
		btn.Text = cat
		btn.TextColor3 = Color3.new(1, 1, 1)
		btn.Font = Enum.Font.FredokaOne
		btn.TextSize = 13
		btn.Parent = trailRarityBar
		makeCorner(btn, 14)
		local tabStroke = makeStroke(btn, 1.4)
		makeTextStroke(btn, 1.4)
		local pad = Instance.new("UIPadding")
		pad.PaddingLeft = UDim.new(0, 12)
		pad.PaddingRight = UDim.new(0, 12)
		pad.Parent = btn

		trailCategoryBtns[cat] = { btn = btn, stroke = tabStroke }
		btn.MouseButton1Click:Connect(function()
			playClickSFX()
			selectedTrailCategory = cat
			trailsScroll.CanvasPosition = Vector2.zero
			refreshTrailStatusAndTabs()
		end)
	end

	trailState.refreshLive = function()
		if not profile then return end
		if trailState.activePreviewId and profile.equippedTrail == trailState.activePreviewId and trailState.stopPreview then
			trailState.stopPreview()
		end
		refreshTrailPreviewBar()
		if currentModal == "Trails" and next(trailCardCache) ~= nil then
			for _, t in ipairs(sortedTrails) do
				local refs = trailCardCache[t.id]
				if refs then
					refreshTrailCardState(t, refs)
				end
			end
			refreshTrailStatusAndTabs()
		end
	end

	renderTrailsModal = function()
		if not profile then return end
		if next(trailCardCache) ~= nil then
			for _, t in ipairs(sortedTrails) do
				local refs = trailCardCache[t.id]
				if refs then
					refreshTrailCardState(t, refs)
				end
			end
			refreshTrailStatusAndTabs()
			return
		end

		clearScrollItems(trailsScroll)
		for idx, t in ipairs(sortedTrails) do
			local robuxCost = t.robuxPrice or 0
			local rarityName = t.rarity or "Common"
			local rarityCol = (GameConfig.RARITY_COLORS :: any)[rarityName] or Color3.fromRGB(168, 182, 172)

			local card = Instance.new("Frame")
			card.Name = "TrailCard_" .. t.id
			card.LayoutOrder = idx
			card.ClipsDescendants = true
			card.BackgroundColor3 = Color3.new(1, 1, 1)
			card.Parent = trailsScroll
			makeCorner(card, 12)
			local cardStroke = makeStroke(card, 1.6, rarityCol:Lerp(Color3.fromRGB(48, 60, 88), 0.45))
			makeGradient(card, Color3.fromRGB(24, 29, 44), Color3.fromRGB(14, 18, 28), 90)

			-- Top Rarity + Trail Color Accent Strip
			do
				local topStripe = Instance.new("Frame")
				topStripe.Size = UDim2.new(1, 0, 0, 4)
				topStripe.BackgroundColor3 = Color3.new(1, 1, 1)
				topStripe.BorderSizePixel = 0
				topStripe.Parent = card
				makeGradient(topStripe, t.colorPrimary, t.colorSecondary, 0)
			end

			-- Trail Name (Left-aligned, clamped so never wraps/clips)
			do
				local nameLbl = makeOutlinedLabel(card, t.name, UDim2.new(1, -18, 0, 22), UDim2.fromOffset(9, 8), Color3.new(1, 1, 1), 1.6)
				nameLbl.TextXAlignment = Enum.TextXAlignment.Left
				nameLbl.TextTruncate = Enum.TextTruncate.AtEnd
				local nameCap = Instance.new("UITextSizeConstraint")
				nameCap.MinTextSize = 11
				nameCap.MaxTextSize = 16
				nameCap.Parent = nameLbl
			end

			-- Rarity Badge (Left) + Status Badge (Right) using AutomaticSize so zero collision!
			do
				local rarBadge = makeOutlinedLabel(card, string.upper(rarityName), UDim2.fromOffset(0, 19), UDim2.fromOffset(9, 33), Color3.new(1, 1, 1), 1.3)
				rarBadge.TextScaled = false
				rarBadge.TextSize = 10
				rarBadge.AutomaticSize = Enum.AutomaticSize.X
				rarBadge.BackgroundTransparency = 0.14
				rarBadge.BackgroundColor3 = rarityCol:Lerp(Color3.fromRGB(16, 20, 30), 0.25)
				makeCorner(rarBadge, 6)
				makeStroke(rarBadge, 1.2, rarityCol)
				local rPad = Instance.new("UIPadding")
				rPad.PaddingLeft = UDim.new(0, 7)
				rPad.PaddingRight = UDim.new(0, 7)
				rPad.Parent = rarBadge
			end

			local statusBadge = makeOutlinedLabel(card, "OWNED", UDim2.fromOffset(0, 19), UDim2.new(1, -9, 0, 33), Color3.new(1, 1, 1), 1.3)
			statusBadge.AnchorPoint = Vector2.new(1, 0)
			statusBadge.TextScaled = false
			statusBadge.TextSize = 10
			statusBadge.AutomaticSize = Enum.AutomaticSize.X
			statusBadge.BackgroundTransparency = 0.08
			statusBadge.BackgroundColor3 = Color3.fromRGB(48, 174, 245)
			statusBadge.Visible = false
			makeCorner(statusBadge, 6)
			makeStroke(statusBadge, 1.2, Color3.fromRGB(16, 20, 28))
			do
				local sPad = Instance.new("UIPadding")
				sPad.PaddingLeft = UDim.new(0, 7)
				sPad.PaddingRight = UDim.new(0, 7)
				sPad.Parent = statusBadge
			end

			-- Stylized Running Silhouette + Sweeping Cape Preview inside dark stage
			do
				local vpBox = Instance.new("Frame")
				vpBox.Size = UDim2.new(1, -18, 0, 104)
				vpBox.Position = UDim2.fromOffset(9, 57)
				vpBox.BackgroundColor3 = Color3.fromRGB(12, 16, 26)
				vpBox.Parent = card
				makeCorner(vpBox, 10)
				makeStroke(vpBox, 1.2, t.colorPrimary:Lerp(Color3.fromRGB(36, 46, 70), 0.65))
				setViewportThumbnail(vpBox, function()
					return AnimalVisualBuilder.BuildTrailRunnerPreview(t.colorPrimary, t.colorSecondary, t.isRainbow)
				end)
			end

			-- Dark Stat Pill Badge (Speed + Cash Bonus)
			do
				local pill = Instance.new("Frame")
				pill.Size = UDim2.new(1, -18, 0, 28)
				pill.Position = UDim2.fromOffset(9, 166)
				pill.BackgroundColor3 = Color3.fromRGB(12, 16, 26)
				pill.ZIndex = 4
				pill.Parent = card
				makeCorner(pill, 8)
				makeStroke(pill, 1.2, Color3.fromRGB(44, 58, 88))
				local cashText = if (t.cashBonus or 0) > 0
					then string.format("  <font color=\"#FFE048\">+%d%% Cash</font>", math.round(t.cashBonus * 100))
					else ""
				local speedLbl = makeOutlinedLabel(
					pill,
					string.format("<font color=\"#78FF4A\">⚡ x%s Spd</font>%s", FormatUtil.Multiplier(t.speedMultiplier), cashText),
					UDim2.new(1, -10, 1, -4),
					UDim2.fromOffset(5, 2),
					Color3.new(1, 1, 1),
					1.5
				)
				speedLbl.RichText = true
				speedLbl.TextTruncate = Enum.TextTruncate.AtEnd
				speedLbl.ZIndex = 5
				local spdCap = Instance.new("UITextSizeConstraint")
				spdCap.MinTextSize = 10
				spdCap.MaxTextSize = 13
				spdCap.Parent = speedLbl
			end

			-- Live In-World Preview Button (test trail while running before buying!)
			local prevBtn = Instance.new("TextButton")
			prevBtn.Size = UDim2.new(1, -18, 0, 30)
			prevBtn.Position = UDim2.fromOffset(9, 199)
			prevBtn.BackgroundColor3 = Color3.fromRGB(36, 126, 224)
			prevBtn.Text = "👁 Live Preview"
			prevBtn.TextColor3 = Color3.new(1, 1, 1)
			prevBtn.Font = Enum.Font.FredokaOne
			prevBtn.TextScaled = true
			prevBtn.TextTruncate = Enum.TextTruncate.AtEnd
			prevBtn.ZIndex = 4
			prevBtn.Parent = card
			makeCorner(prevBtn, 8)
			makeStroke(prevBtn, 1.4, Color3.fromRGB(16, 20, 28))
			makeTextStroke(prevBtn, 1.4)
			do
				local pvCap = Instance.new("UITextSizeConstraint")
				pvCap.MinTextSize = 10
				pvCap.MaxTextSize = 13
				pvCap.Parent = prevBtn
			end
			prevBtn.MouseButton1Click:Connect(function()
				playClickSFX()
				startTrailPreview(t.id)
			end)

			-- Bottom Action Row: Equip/Unequip OR Cash + Robux side-by-side
			local actRow = Instance.new("Frame")
			actRow.Size = UDim2.new(1, -18, 0, 42)
			actRow.Position = UDim2.fromOffset(9, 236)
			actRow.BackgroundTransparency = 1
			actRow.ZIndex = 4
			actRow.Parent = card

			local eqBtn = Instance.new("TextButton")
			eqBtn.Size = UDim2.fromScale(1, 1)
			eqBtn.BackgroundColor3 = Color3.fromRGB(64, 206, 98)
			eqBtn.Text = "Equip"
			eqBtn.TextColor3 = Color3.new(1, 1, 1)
			eqBtn.Font = Enum.Font.FredokaOne
			eqBtn.TextScaled = true
			eqBtn.Parent = actRow
			makeCorner(eqBtn, 9)
			makeStroke(eqBtn, 1.6, Color3.fromRGB(16, 20, 28))
			makeTextStroke(eqBtn, 1.6)
			do
				local eqCap = Instance.new("UITextSizeConstraint")
				eqCap.MinTextSize = 11
				eqCap.MaxTextSize = 15
				eqCap.Parent = eqBtn
			end
			eqBtn.MouseButton1Click:Connect(function()
				playClickSFX()
				local isEqNow = profile and profile.equippedTrail == t.id
				Remotes.Get("EquipTrail"):FireServer(if isEqNow then "" else t.id)
			end)

			local hasRobux = robuxCost > 0
			local cashBtn = Instance.new("TextButton")
			cashBtn.Size = if hasRobux then UDim2.new(0.58, -3, 1, 0) else UDim2.fromScale(1, 1)
			cashBtn.BackgroundColor3 = Color3.fromRGB(64, 206, 98)
			cashBtn.Text = if t.cost == 0 then "FREE" else ("$" .. FormatUtil.Number(t.cost))
			cashBtn.TextColor3 = Color3.new(1, 1, 1)
			cashBtn.Font = Enum.Font.FredokaOne
			cashBtn.TextScaled = true
			cashBtn.TextTruncate = Enum.TextTruncate.AtEnd
			cashBtn.Parent = actRow
			makeCorner(cashBtn, 9)
			makeStroke(cashBtn, 1.6, Color3.fromRGB(16, 20, 28))
			makeTextStroke(cashBtn, 1.6)
			do
				local cbCap = Instance.new("UITextSizeConstraint")
				cbCap.MinTextSize = 11
				cbCap.MaxTextSize = 15
				cbCap.Parent = cashBtn
			end
			cashBtn.MouseButton1Click:Connect(function()
				playClickSFX()
				Remotes.Get("BuyTrail"):FireServer(t.id)
			end)

			local rbxBtn: TextButton? = nil
			if hasRobux then
				local rb = Instance.new("TextButton")
				rb.Size = UDim2.new(0.42, -3, 1, 0)
				rb.Position = UDim2.new(0.58, 3, 0, 0)
				rb.BackgroundColor3 = Color3.fromRGB(152, 68, 232)
				rb.Text = "⏣ " .. tostring(robuxCost)
				rb.TextColor3 = Color3.new(1, 1, 1)
				rb.Font = Enum.Font.FredokaOne
				rb.TextScaled = true
				rb.Parent = actRow
				makeCorner(rb, 9)
				makeStroke(rb, 1.6, Color3.fromRGB(16, 20, 28))
				makeTextStroke(rb, 1.6)
				local rbCap = Instance.new("UITextSizeConstraint")
				rbCap.MinTextSize = 10
				rbCap.MaxTextSize = 14
				rbCap.Parent = rb
				rb.MouseButton1Click:Connect(function()
					playClickSFX()
					Remotes.Get("PromptProduct"):FireServer(t.id)
				end)
				rbxBtn = rb
			end

			local refs: TrailCardRefs = {
				card = card,
				cardStroke = cardStroke,
				statusBadge = statusBadge,
				prevBtn = prevBtn,
				eqBtn = eqBtn,
				cashBtn = cashBtn,
				rbxBtn = rbxBtn,
			}
			trailCardCache[t.id] = refs
			refreshTrailCardState(t, refs)
		end
		refreshTrailStatusAndTabs()
	end
end

-- A3. DEDICATED LASSO SHOP MODAL (Zero-Blink In-Place Updates!)
local lassosWindow, lassosScroll = makeDedicatedModal("LassosModal", "Lasso Shop", Color3.fromRGB(255, 198, 64), Color3.fromRGB(218, 118, 24), true, 206, 232)
local lassoCardBtns: { [string]: TextButton } = {}

local function renderLassosModal()
	if not profile then return end
	if next(lassoCardBtns) ~= nil then
		for _, l in ipairs(LassoConfig) do
			local btn = lassoCardBtns[l.id]
			if btn then
				local owned = profile.ownedLassos[l.id] == true
				local eq = profile.equippedLasso == l.id
				btn.Text = if eq then "EQUIPPED" elseif owned then "EQUIP" elseif l.cost == 0 then "FREE" else "$" .. FormatUtil.Number(l.cost)
				btn.BackgroundColor3 = if eq then Color3.fromRGB(82, 92, 112) elseif owned then Color3.fromRGB(58, 168, 232) else Color3.fromRGB(64, 206, 98)
			end
		end
		return
	end
	clearScrollItems(lassosScroll)
	for idx, l in ipairs(LassoConfig) do
		local owned = profile.ownedLassos[l.id] == true
		local eq = profile.equippedLasso == l.id
		local lassoRef = l
		local btn = addShopGridCard(
			lassosScroll,
			string.format("T%d: %s", l.tier, l.name),
			"🤠 Power: " .. FormatUtil.Number(l.pullPower),
			"Range: " .. tostring(l.maxRange) .. " studs",
			l.beamColor,
			if eq then "EQUIPPED" elseif owned then "EQUIP" elseif l.cost == 0 then "FREE" else "$" .. FormatUtil.Number(l.cost),
			if eq then Color3.fromRGB(82, 92, 112) elseif owned then Color3.fromRGB(58, 168, 232) else Color3.fromRGB(64, 206, 98),
			function(previewFrame)
				setViewportThumbnail(previewFrame, function()
					return AnimalVisualBuilder.BuildLassoModel(lassoRef.beamColor, 1.35)
				end)
			end,
			function()
				local isOwned = profile and profile.ownedLassos[lassoRef.id] == true
				if isOwned then Remotes.Get("EquipLasso"):FireServer(lassoRef.id)
				else Remotes.Get("BuyLasso"):FireServer(lassoRef.id) end
			end,
			idx
		)
		lassoCardBtns[l.id] = btn
	end
end

-- A4. DEDICATED VEHICLE GARAGE MODAL (Zero-Blink In-Place Updates!)
local vehiclesWindow, vehiclesScroll = makeDedicatedModal("VehiclesModal", "Vehicle Garage", Color3.fromRGB(72, 238, 148), Color3.fromRGB(28, 156, 86), true, 206, 232)
local vehicleCardBtns: { [string]: TextButton } = {}

local function renderVehiclesModal()
	if not profile then return end
	if next(vehicleCardBtns) ~= nil then
		for _, v in ipairs(VehicleConfig) do
			local btn = vehicleCardBtns[v.id]
			if btn then
				local owned = profile.ownedVehicles[v.id] == true
				local eq = profile.equippedVehicle == v.id
				btn.Text = if eq then "EQUIPPED" elseif owned then "EQUIP" elseif v.cost == 0 then "FREE" else "$" .. FormatUtil.Number(v.cost)
				btn.BackgroundColor3 = if eq then Color3.fromRGB(82, 92, 112) elseif owned then Color3.fromRGB(58, 168, 232) else Color3.fromRGB(64, 198, 98)
			end
		end
		return
	end
	clearScrollItems(vehiclesScroll)
	for idx, v in ipairs(VehicleConfig) do
		local owned = profile.ownedVehicles[v.id] == true
		local eq = profile.equippedVehicle == v.id
		local vRef = v
		local btn = addShopGridCard(
			vehiclesScroll,
			v.name,
			string.format("🚙 x%s Speed | %d Tow", FormatUtil.Number(v.speedMultiplier), v.towCapacity),
			if v.shieldHits > 0 then (tostring(v.shieldHits) .. " Tackle Shield(s)") elseif v.ignoresTerrainPenalty then "Ignores Mud/Ice" else "Starter Quadbike",
			v.primaryColor,
			if eq then "EQUIPPED" elseif owned then "EQUIP" elseif v.cost == 0 then "FREE" else "$" .. FormatUtil.Number(v.cost),
			if eq then Color3.fromRGB(82, 92, 112) elseif owned then Color3.fromRGB(58, 168, 232) else Color3.fromRGB(64, 198, 98),
			function(previewFrame)
				setViewportThumbnail(previewFrame, function()
					return AnimalVisualBuilder.BuildVehicleModel(vRef, 1.0)
				end)
			end,
			function()
				local isOwned = profile and profile.ownedVehicles[vRef.id] == true
				if isOwned then Remotes.Get("EquipVehicle"):FireServer(vRef.id)
				else Remotes.Get("BuyVehicle"):FireServer(vRef.id) end
			end,
			idx
		)
		vehicleCardBtns[v.id] = btn
	end
end

-- A5. DEDICATED UNIFIED MERGE PETS MACHINE MODAL (2 Clean Views: 3-Slot Workbench <-> Auto-Filtered Pet Picker)
local fuseWindow, fuseScroll = makeDedicatedModal("FuseModal", "Merge Pets", Color3.fromRGB(56, 174, 255), Color3.fromRGB(26, 108, 224), false)

local MUTATION_SORT_RANK: { [string]: number } = {
	Celestial = 7,
	Rainbow = 6,
	Neon = 5,
	Diamond = 4,
	Golden = 3,
	Albino = 2,
	None = 1,
}

local function renderFuseModal()
	clearScrollItems(fuseScroll)
	if not profile then return end

	-- Prune stale UIDs & deduplicate across slots
	local usedElsewhere: { [string]: boolean } = {}
	for slotIdx = 1, 3 do
		local u = fuseSlotUids[slotIdx]
		if type(u) ~= "string" or not profile.inventoryAnimals[u] or usedElsewhere[u] then
			fuseSlotUids[slotIdx] = nil
		else
			usedElsewhere[u] = true
		end
	end

	-- Determine locked speciesId from any currently filled slot (excluding the slot currently being picked if replacing)
	local targetSpeciesId: string? = nil
	for slotIdx = 1, 3 do
		if slotIdx ~= fusePickerSlot then
			local u = fuseSlotUids[slotIdx]
			local a = if u then profile.inventoryAnimals[u] else nil
			if a then
				targetSpeciesId = a.speciesId
				break
			end
		end
	end

	-- Root clean container filling FuseModal interior
	local container = Instance.new("Frame")
	container.Name = "MergeContainer"
	container.Size = UDim2.new(0.98, 0, 0, 348)
	container.BackgroundColor3 = Color3.fromRGB(30, 34, 42)
	container.Parent = fuseScroll
	makeCorner(container, 10)
	makeStroke(container, 2.5, Color3.fromRGB(52, 168, 255))

	makeOutlinedLabel(container, "Merge 3 of the same pets!", UDim2.new(1, -16, 0, 22), UDim2.fromOffset(8, 4), Color3.new(1, 1, 1), 2.2)
	makeOutlinedLabel(container, "More KG = Bigger CRATE  •  Backpack Pets Only", UDim2.new(1, -16, 0, 17), UDim2.fromOffset(8, 26), Color3.fromRGB(118, 212, 255), 1.6)

	local roamingSet: { [string]: boolean } = {}
	for _, rUid in ipairs(profile.roamingAnimalUids) do
		roamingSet[rUid] = true
	end
	for slotNum = 1, 3 do
		local suid = fuseSlotUids[slotNum]
		if suid and (roamingSet[suid] or not profile.inventoryAnimals[suid]) then
			fuseSlotUids[slotNum] = nil
		end
	end

	if fusePickerSlot ~= nil then
		-- VIEW B: CLEAN "Select Pet to Merge" GRID PICKER (Backpack-only pets, vibrant rarity gradient + Name + KG!)
		local pickSlot = fusePickerSlot :: number
		local pickerPanel = Instance.new("Frame")
		pickerPanel.Name = "SelectPetPanel"
		pickerPanel.Size = UDim2.new(1, -18, 1, -56)
		pickerPanel.Position = UDim2.fromOffset(9, 48)
		pickerPanel.BackgroundColor3 = Color3.fromRGB(20, 22, 28)
		pickerPanel.Parent = container
		makeCorner(pickerPanel, 8)
		makeStroke(pickerPanel, 2.2, Color3.fromRGB(14, 16, 20))

		local specObj = if targetSpeciesId then AnimalConfig.GetById(targetSpeciesId) else nil
		local headerText = if specObj then ("Select " .. specObj.name) else "Select Pet to Merge"
		makeOutlinedLabel(pickerPanel, headerText, UDim2.new(1, -110, 0, 26), UDim2.fromOffset(12, 6), Color3.new(1, 1, 1), 1.9).TextXAlignment = Enum.TextXAlignment.Left

		local backBtn = Instance.new("TextButton")
		backBtn.Name = "PickerBackButton"
		backBtn.Size = UDim2.fromOffset(86, 26)
		backBtn.Position = UDim2.new(1, -94, 0, 6)
		backBtn.BackgroundColor3 = Color3.fromRGB(208, 62, 74)
		backBtn.Text = "< Back"
		backBtn.TextColor3 = Color3.new(1, 1, 1)
		backBtn.Font = Enum.Font.FredokaOne
		backBtn.TextScaled = true
		backBtn.Parent = pickerPanel
		makeCorner(backBtn, 6)
		makeStroke(backBtn, 1.8)
		makeTextStroke(backBtn, 1.5)
		backBtn.MouseButton1Click:Connect(function()
			playClickSFX()
			fusePickerSlot = nil
			renderFuseModal()
		end)

		local blockedUids: { [string]: boolean } = {}
		for slotIdx = 1, 3 do
			if slotIdx ~= pickSlot and type(fuseSlotUids[slotIdx]) == "string" then
				blockedUids[fuseSlotUids[slotIdx] :: string] = true
			end
		end

		local candidates: { { uid: string, animal: Types.AnimalInstance, earn: number, mutRank: number } } = {}
		for uid, a in pairs(profile.inventoryAnimals) do
			if not roamingSet[uid] and not blockedUids[uid] and (targetSpeciesId == nil or a.speciesId == targetSpeciesId) then
				table.insert(candidates, {
					uid = uid,
					animal = a,
					earn = AnimalConfig.ComputeIncomePerSec(a),
					mutRank = MUTATION_SORT_RANK[a.mutation] or 1,
				})
			end
		end

		-- Smart auto-sort: species grouped, best mutation & heaviest KG / Cash/s first!
		table.sort(candidates, function(a, b)
			if a.animal.speciesId == b.animal.speciesId then
				if a.mutRank ~= b.mutRank then
					return a.mutRank > b.mutRank
				end
				if math.abs(a.animal.weightKg - b.animal.weightKg) > 0.01 then
					return a.animal.weightKg > b.animal.weightKg
				end
				return a.earn > b.earn
			end
			return a.earn > b.earn
		end)

		if #candidates == 0 then
			local emptyLbl = makeOutlinedLabel(pickerPanel, "NO ELIGIBLE PETS", UDim2.new(1, -24, 0, 56), UDim2.new(0, 12, 0.5, -36), Color3.fromRGB(132, 138, 152), 2.4)
			emptyLbl.TextXAlignment = Enum.TextXAlignment.Center
			local subEmpty = makeOutlinedLabel(
				pickerPanel,
				if specObj
					then string.format("No other %s in Backpack (unequip from Pen to merge!)", specObj.name)
					else "Only unequipped Backpack pets can merge — unequip pets from your Pen!",
				UDim2.new(1, -24, 0, 26),
				UDim2.new(0, 12, 0.5, 22),
				Color3.fromRGB(168, 178, 198),
				1.5
			)
			subEmpty.TextXAlignment = Enum.TextXAlignment.Center
			return
		end

		local gridScroll = Instance.new("ScrollingFrame")
		gridScroll.Name = "PickerGridScroll"
		gridScroll.Size = UDim2.new(1, -16, 1, -44)
		gridScroll.Position = UDim2.fromOffset(8, 38)
		gridScroll.BackgroundTransparency = 1
		gridScroll.ScrollBarThickness = 6
		gridScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
		gridScroll.CanvasSize = UDim2.fromScale(0, 0)
		gridScroll.Parent = pickerPanel

		local gl = Instance.new("UIGridLayout")
		gl.CellSize = UDim2.fromOffset(108, 110)
		gl.CellPadding = UDim2.fromOffset(8, 8)
		gl.HorizontalAlignment = Enum.HorizontalAlignment.Left
		gl.Parent = gridScroll

		for _, entry in ipairs(candidates) do
			local a = entry.animal
			local sp = AnimalConfig.GetById(a.speciesId)
			local mutInfo = GameConfig.MUTATIONS[a.mutation] or GameConfig.MUTATIONS.None
			local cardBg = if a.mutation ~= "None" then mutInfo.color else (sp and GameConfig.RARITY_COLORS[sp.rarity] or Color3.fromRGB(82, 88, 102))

			local card = Instance.new("TextButton")
			card.Name = "PetPick_" .. entry.uid
			card.BackgroundColor3 = Color3.new(1, 1, 1)
			card.Text = ""
			card.Parent = gridScroll
			makeCorner(card, 8)
			makeStroke(card, 2.4, Color3.fromRGB(14, 16, 22))
			makeGradient(card, cardBg:Lerp(Color3.new(1, 1, 1), 0.32), cardBg:Lerp(Color3.fromRGB(20, 24, 34), 0.25), 90)

			local thumb = Instance.new("Frame")
			thumb.Size = UDim2.fromOffset(88, 66)
			thumb.Position = UDim2.new(0.5, -44, 0, 4)
			thumb.BackgroundTransparency = 1
			thumb.Parent = card
			setViewportThumbnail(thumb, function()
				return AnimalVisualBuilder.BuildAnimalModel(a.speciesId, 1.0, a.mutation, true)
			end)

			if a.mutation ~= "None" then
				makeOutlinedLabel(card, a.mutation, UDim2.new(1, -8, 0, 14), UDim2.fromOffset(4, 2), Color3.new(1, 1, 1), 1.6).TextXAlignment = Enum.TextXAlignment.Left
			end
			makeOutlinedLabel(card, sp and sp.name or a.speciesId, UDim2.new(1, -8, 0, 18), UDim2.new(0, 4, 1, -38), Color3.new(1, 1, 1), 1.8)
			makeOutlinedLabel(card, string.format("(%sKG)", FormatUtil.Number(math.floor(a.weightKg + 0.5))), UDim2.new(1, -8, 0, 18), UDim2.new(0, 4, 1, -20), Color3.fromRGB(118, 224, 255), 1.8)

			card.MouseButton1Click:Connect(function()
				playClickSFX()
				fuseSlotUids[pickSlot] = entry.uid
				fusePickerSlot = nil
				renderFuseModal()
			end)
		end
		return
	end

	-- VIEW A: CLEAN 3-SLOT MERGE WORKBENCH (Matches Image 1 reference cleanly!)
	local filledCount = 0
	local orderedUids: { string } = {}
	local selectedInputs: { { sizeRatio: number, mutation: string, weightKg: number? } } = {}
	local activeSpecId: string? = nil

	for slotNum = 1, 3 do
		local uid = fuseSlotUids[slotNum]
		local a = if uid then profile.inventoryAnimals[uid] else nil
		if a then
			filledCount += 1
			table.insert(orderedUids, uid :: string)
			table.insert(selectedInputs, { sizeRatio = a.sizeRatio, mutation = a.mutation, weightKg = a.weightKg })
			activeSpecId = a.speciesId
		end
	end

	-- Connecting Pipes (Light up bright cyan-blue when their slot is filled!)
	local slotXs = { 0.19, 0.50, 0.81 }
	for slotNum = 1, 3 do
		local isLit = fuseSlotUids[slotNum] ~= nil
		local pipeCol = if isLit then Color3.fromRGB(72, 206, 255) else Color3.fromRGB(22, 24, 30)

		local vert = Instance.new("Frame")
		vert.Name = "PipeVert_" .. slotNum
		vert.Size = UDim2.fromOffset(14, if slotNum == 2 then 42 else 74)
		vert.Position = UDim2.new(slotXs[slotNum], -7, 0, 134)
		vert.BackgroundColor3 = pipeCol
		vert.BorderSizePixel = 0
		vert.ZIndex = 1
		vert.Parent = container
		makeStroke(vert, 1.8)

		if slotNum ~= 2 then
			local horiz = Instance.new("Frame")
			horiz.Name = "PipeHoriz_" .. slotNum
			horiz.Size = UDim2.new(0.31, 0, 0, 14)
			horiz.Position = if slotNum == 1 then UDim2.new(0.19, -7, 0, 198) else UDim2.new(0.50, 7, 0, 198)
			horiz.BackgroundColor3 = pipeCol
			horiz.BorderSizePixel = 0
			horiz.ZIndex = 1
			horiz.Parent = container
			makeStroke(horiz, 1.8)
		end
	end

	-- Top 3 Input Pet Slots
	for slotNum = 1, 3 do
		local uid = fuseSlotUids[slotNum]
		local a = if uid then profile.inventoryAnimals[uid] else nil
		local slotX = if slotNum == 1 then 0.05 elseif slotNum == 2 then 0.36 else 0.67

		local box = Instance.new("Frame")
		box.Name = "MergeSlot_" .. slotNum
		box.Size = UDim2.new(0.28, 0, 0, 86)
		box.Position = UDim2.new(slotX, 0, 0, 52)
		box.BackgroundColor3 = if a then Color3.fromRGB(46, 54, 70) else Color3.fromRGB(42, 44, 52)
		box.ZIndex = 2
		box.Parent = container
		makeCorner(box, 8)
		makeStroke(box, 2.4, if a then Color3.fromRGB(92, 232, 138) else Color3.fromRGB(16, 18, 22))

		if a then
			local sp = AnimalConfig.GetById(a.speciesId)
			local mutText = if a.mutation ~= "None" then ("[" .. a.mutation .. "] ") else ""
			local thumb = Instance.new("Frame")
			thumb.Size = UDim2.fromOffset(50, 44)
			thumb.Position = UDim2.new(1, -54, 0, 26)
			thumb.BackgroundTransparency = 1
			thumb.ZIndex = 3
			thumb.Parent = box
			setViewportThumbnail(thumb, function()
				return AnimalVisualBuilder.BuildAnimalModel(a.speciesId, 1.0, a.mutation, true)
			end)
			makeOutlinedLabel(box, sp and sp.name or a.speciesId, UDim2.new(1, -10, 0, 20), UDim2.fromOffset(5, 4), Color3.new(1, 1, 1), 1.6).ZIndex = 3
			makeOutlinedLabel(box, string.format("%s%.1fkg", mutText, a.weightKg), UDim2.new(1, -58, 0, 18), UDim2.fromOffset(6, 26), Color3.fromRGB(168, 224, 255), 1.4).ZIndex = 3

			local rmBtn = Instance.new("TextButton")
			rmBtn.Name = "RemoveBtn_" .. slotNum
			rmBtn.Size = UDim2.new(0.56, 0, 0, 26)
			rmBtn.Position = UDim2.new(0, 6, 1, -32)
			rmBtn.BackgroundColor3 = Color3.fromRGB(224, 228, 238)
			rmBtn.Text = "Remove"
			rmBtn.TextColor3 = Color3.fromRGB(214, 48, 62)
			rmBtn.Font = Enum.Font.FredokaOne
			rmBtn.TextScaled = true
			rmBtn.ZIndex = 4
			rmBtn.Parent = box
			makeCorner(rmBtn, 6)
			makeStroke(rmBtn, 1.8, Color3.fromRGB(186, 46, 58))
			rmBtn.MouseButton1Click:Connect(function()
				playClickSFX()
				fuseSlotUids[slotNum] = nil
				renderFuseModal()
			end)
		else
			makeOutlinedLabel(box, "(Pet Needed)", UDim2.new(1, -8, 0, 24), UDim2.fromOffset(4, 10), Color3.fromRGB(230, 234, 242), 1.7).ZIndex = 3

			local addBtn = Instance.new("TextButton")
			addBtn.Name = "AddBtn_" .. slotNum
			addBtn.Size = UDim2.new(0.84, 0, 0, 32)
			addBtn.Position = UDim2.new(0.08, 0, 1, -40)
			addBtn.BackgroundColor3 = Color3.fromRGB(118, 232, 48)
			addBtn.Text = "Add"
			addBtn.TextColor3 = Color3.new(1, 1, 1)
			addBtn.Font = Enum.Font.FredokaOne
			addBtn.TextScaled = true
			addBtn.ZIndex = 4
			addBtn.Parent = box
			makeCorner(addBtn, 6)
			makeStroke(addBtn, 2)
			makeTextStroke(addBtn, 1.8)
			addBtn.MouseButton1Click:Connect(function()
				playClickSFX()
				fusePickerSlot = slotNum
				renderFuseModal()
			end)
		end
	end

	-- Center Result Output Box (Vertical Fill Bar 0/3 -> 3/3 + Output Preview + Exact Size/KG Growth Indicator!)
	local resultBox = Instance.new("Frame")
	resultBox.Name = "OutputChamber"
	resultBox.Size = UDim2.fromOffset(252, 118)
	resultBox.AnchorPoint = Vector2.new(0.5, 0)
	resultBox.Position = UDim2.new(0.5, 0, 0, 166)
	resultBox.BackgroundColor3 = Color3.fromRGB(14, 16, 20)
	resultBox.ClipsDescendants = true
	resultBox.ZIndex = 3
	resultBox.Parent = container
	makeCorner(resultBox, 8)
	makeStroke(resultBox, 2.5, if filledCount == 3 then Color3.fromRGB(92, 238, 255) else Color3.fromRGB(12, 14, 18))

	-- Progress fill bar rising from bottom
	local fillRatio = filledCount / 3
	if fillRatio > 0 then
		local fillBar = Instance.new("Frame")
		fillBar.Name = "ChargeFill"
		fillBar.Size = UDim2.fromScale(1, fillRatio)
		fillBar.AnchorPoint = Vector2.new(0, 1)
		fillBar.Position = UDim2.fromScale(0, 1)
		fillBar.BackgroundColor3 = Color3.fromRGB(148, 226, 248)
		fillBar.BorderSizePixel = 0
		fillBar.ZIndex = 3
		fillBar.Parent = resultBox
	end

	if activeSpecId then
		local selSpecObj = AnimalConfig.GetById(activeSpecId)
		local boostedSize, crateScale, chances, fMeta = GameConfig.ComputeMergeForecast(
			selectedInputs,
			selSpecObj and selSpecObj.baseWeightKg,
			selSpecObj and selSpecObj.rarity
		)

		local previewThumb = Instance.new("Frame")
		previewThumb.Size = UDim2.fromOffset(82, 66)
		previewThumb.AnchorPoint = Vector2.new(0.5, 0)
		previewThumb.Position = UDim2.new(0.5, 0, 0, 2)
		previewThumb.BackgroundTransparency = 1
		previewThumb.ZIndex = 4
		previewThumb.Parent = resultBox
		local topMut = (chances[1] and chances[1].mutation or "None") :: Types.AnimalMutation
		setViewportThumbnail(previewThumb, function()
			return AnimalVisualBuilder.BuildAnimalModel(activeSpecId, 1.0, if filledCount == 3 then topMut else "None", true)
		end)

		local chanceParts: { string } = {}
		for i = 1, math.min(2, #chances) do
			local c = chances[i]
			table.insert(chanceParts, string.format("%d%% %s", c.chance, if c.mutation == "None" then "Normal" else c.mutation))
		end
		makeOutlinedLabel(
			resultBox,
			string.format("+%d%% Size -> %.2fx (%s KG) | Crate %.2fx", fMeta.sizeGainPct, boostedSize, FormatUtil.Number(fMeta.expectedKg), crateScale),
			UDim2.new(1, -10, 0, 20),
			UDim2.new(0, 5, 1, -42),
			Color3.fromRGB(118, 255, 148),
			1.6
		).ZIndex = 5
		makeOutlinedLabel(
			resultBox,
			table.concat(chanceParts, " / "),
			UDim2.new(1, -10, 0, 18),
			UDim2.new(0, 5, 1, -21),
			Color3.fromRGB(255, 236, 128),
			1.5
		).ZIndex = 5
	end

	-- Bottom Merge CTA Button ("3 Pets Left" / "2 Pets Left" / "1 Pet Left" -> "Merge!")
	local remaining = math.max(0, 3 - filledCount)
	local mergeBtn = Instance.new("TextButton")
	mergeBtn.Name = "MergeExecuteButton"
	mergeBtn.Size = UDim2.fromOffset(238, 44)
	mergeBtn.AnchorPoint = Vector2.new(0.5, 1)
	mergeBtn.Position = UDim2.new(0.5, 0, 1, -10)
	mergeBtn.BackgroundColor3 = if remaining == 0 then Color3.fromRGB(72, 232, 82) else Color3.fromRGB(118, 232, 48)
	mergeBtn.Text = if remaining == 0 then "Merge!" else string.format("%d Pet%s Left", remaining, if remaining == 1 then "" else "s")
	mergeBtn.TextColor3 = Color3.new(1, 1, 1)
	mergeBtn.Font = Enum.Font.FredokaOne
	mergeBtn.TextScaled = true
	mergeBtn.ZIndex = 4
	mergeBtn.Parent = container
	makeCorner(mergeBtn, 8)
	makeStroke(mergeBtn, 2.4, if remaining == 0 then Color3.fromRGB(118, 255, 152) else Color3.fromRGB(16, 18, 22))
	makeTextStroke(mergeBtn, 2)
	mergeBtn.MouseButton1Click:Connect(function()
		playClickSFX()
		if #orderedUids < 3 then
			toastUI.show(string.format("Need %d more identical Backpack pet%s to Merge!", remaining, if remaining == 1 then "" else "s"), Color3.fromRGB(255, 112, 92))
			return
		end
		Remotes.Get("RequestMergeAnimals"):FireServer(orderedUids)
		table.clear(fuseSlotUids)
		fusePickerSlot = nil
		renderFuseModal()
	end)
end

-- A6. CLEAN REBIRTH (Gambar 2) + DAILY REWARDS GRID (Gambar 1) + AFK PLAYTIME GIFTS (1m -> 2h)
local rewardsUI: {
	rebirthWindow: Frame,
	dailyWindow: Frame,
	afkWindow: Frame,
	renderRebirth: () -> (),
	renderDaily: () -> (),
	renderAfk: () -> (),
	isDailyReady: (Types.PlayerProfileSchema?) -> (boolean, number),
	updateAfkLiveUI: () -> (),
}
do
	local RAINBOW_SEQ = ColorSequence.new({
		ColorSequenceKeypoint.new(0.0, Color3.fromRGB(255, 86, 178)),
		ColorSequenceKeypoint.new(0.33, Color3.fromRGB(255, 224, 72)),
		ColorSequenceKeypoint.new(0.67, Color3.fromRGB(78, 242, 168)),
		ColorSequenceKeypoint.new(1.0, Color3.fromRGB(72, 178, 255)),
	})

	local THEME_COLORS = {
		Blue = { c1 = Color3.fromRGB(118, 224, 255), c2 = Color3.fromRGB(36, 142, 232) },
		Purple = { c1 = Color3.fromRGB(238, 118, 255), c2 = Color3.fromRGB(168, 36, 228) },
		Gold = { c1 = Color3.fromRGB(255, 224, 72), c2 = Color3.fromRGB(238, 146, 24) },
	}

	local function formatDurationClock(secs: number): string
		local s = math.max(0, math.floor(secs))
		local hrs = math.floor(s / 3600)
		local mins = math.floor((s % 3600) / 60)
		local rem = s % 60
		if hrs > 0 then
			return string.format("%dh %02dm %02ds", hrs, mins, rem)
		end
		return string.format("%02d:%02d", mins, rem)
	end

	local function formatShortRewardText(templateOrText: string, baseCoins: number, rebirths: number): string
		if baseCoins > 0 and string.find(templateOrText, "%s", 1, true) then
			local mult = 1 + rebirths * GameConfig.ECONOMY.REBIRTH_INCOME_BONUS
			return string.format(templateOrText, FormatUtil.Number(math.floor(baseCoins * mult)))
		end
		return templateOrText
	end

	local function decorateModalHeader(win: Frame, header: Frame, iconAsset: string, rightPillBtnText: string?, onRightPillClick: (() -> ())?): TextButton?
		for _, ch in ipairs(header:GetChildren()) do
			if ch:IsA("TextLabel") then
				ch.Position = UDim2.new(0, 56, 0.09, 0)
				ch.Size = UDim2.new(1, -225, 0.82, 0)
			end
		end
		local cornerIcon = Instance.new("ImageLabel")
		cornerIcon.Name = "HeaderCornerIcon"
		cornerIcon.Size = UDim2.fromOffset(58, 58)
		cornerIcon.Position = UDim2.fromOffset(-12, -10)
		cornerIcon.BackgroundTransparency = 1
		cornerIcon.Image = iconAsset
		cornerIcon.ScaleType = Enum.ScaleType.Fit
		cornerIcon.ZIndex = 6
		cornerIcon.Parent = win

		if rightPillBtnText and onRightPillClick then
			local actBtn = Instance.new("TextButton")
			actBtn.Name = "HeaderActionButton"
			actBtn.Size = UDim2.fromOffset(124, 34)
			actBtn.Position = UDim2.new(1, -174, 0, 7)
			actBtn.BackgroundColor3 = Color3.new(1, 1, 1)
			actBtn.Text = rightPillBtnText
			actBtn.TextColor3 = Color3.new(1, 1, 1)
			actBtn.Font = Enum.Font.FredokaOne
			actBtn.TextScaled = false
			actBtn.TextSize = 17
			actBtn.ZIndex = 4
			actBtn.Parent = header
			makeCorner(actBtn, 8)
			makeStroke(actBtn, 2.2)
			makeTextStroke(actBtn, 2)
			makeGradient(actBtn, Color3.fromRGB(255, 224, 66), Color3.fromRGB(218, 138, 18), 90)
			actBtn.MouseButton1Click:Connect(function()
				playClickSFX()
				onRightPillClick()
			end)
			return actBtn
		end
		return nil
	end

	local function createRewardCard(
		parent: GuiObject,
		titleText: string,
		iconKey: string,
		subText: string,
		themeKey: string,
		isOP: boolean?,
		btnState: "CLAIMED" | "CLAIM" | "LOCKED",
		btnLabel: string,
		iconSizePx: number,
		titleSizePx: number,
		onClick: () -> ()
	): (Frame, TextButton)
		local card = Instance.new("Frame")
		card.BackgroundColor3 = Color3.new(1, 1, 1)
		card.Parent = parent
		makeCorner(card, 10)
		makeStroke(card, 2.6, if isOP then Color3.fromRGB(255, 228, 120) else Color3.fromRGB(16, 20, 28))

		if themeKey == "Rainbow" then
			local grad = Instance.new("UIGradient")
			grad.Rotation = 35
			grad.Color = RAINBOW_SEQ
			grad.Parent = card
		else
			local th = THEME_COLORS[themeKey] or THEME_COLORS.Blue
			makeGradient(card, th.c1, th.c2, 90)
		end

		if isOP then
			local opLbl = makeOutlinedLabel(card, "OP", UDim2.fromOffset(42, 24), UDim2.new(1, -32, 0, -6), Color3.fromRGB(255, 78, 52), 2.8)
			opLbl.Rotation = 16
			opLbl.ZIndex = 5
		end

		local titleLbl = makeOutlinedLabel(
			card,
			titleText,
			UDim2.new(1, -8, 0, titleSizePx + 6),
			UDim2.fromOffset(4, 4),
			if isOP then Color3.fromRGB(255, 228, 72) else Color3.new(1, 1, 1),
			2.6
		)
		titleLbl.TextScaled = false
		titleLbl.TextSize = titleSizePx

		local iconHolder = Instance.new("ImageLabel")
		iconHolder.AnchorPoint = Vector2.new(0.5, 0.5)
		iconHolder.Size = UDim2.fromOffset(iconSizePx, iconSizePx)
		iconHolder.Position = UDim2.fromScale(0.5, 0.42)
		iconHolder.BackgroundTransparency = 1
		iconHolder.Image = (RewardConfig.ICONS :: any)[iconKey] or RewardConfig.ICONS.Crate
		iconHolder.ScaleType = Enum.ScaleType.Fit
		iconHolder.ZIndex = 2
		iconHolder.Parent = card

		local subLbl = makeOutlinedLabel(card, subText, UDim2.new(1, -14, 0, 22), UDim2.new(0, 7, 1, -63), Color3.new(1, 1, 1), 2.1)
		subLbl.TextScaled = true
		subLbl.ZIndex = 3

		local btn = Instance.new("TextButton")
		btn.Size = UDim2.new(0.88, 0, 0, 32)
		btn.Position = UDim2.new(0.06, 0, 1, -38)
		btn.BackgroundColor3 = Color3.new(1, 1, 1)
		btn.Text = btnLabel
		btn.TextColor3 = Color3.new(1, 1, 1)
		btn.Font = Enum.Font.FredokaOne
		btn.TextScaled = true
		btn.ZIndex = 3
		btn.Parent = card
		makeCorner(btn, 7)
		makeStroke(btn, 2.2)
		makeTextStroke(btn, 2.0)
		local btnPad = Instance.new("UIPadding")
		btnPad.PaddingLeft = UDim.new(0, 6)
		btnPad.PaddingRight = UDim.new(0, 6)
		btnPad.PaddingTop = UDim.new(0, 2)
		btnPad.PaddingBottom = UDim.new(0, 2)
		btnPad.Parent = btn

		if btnState == "CLAIM" then
			makeGradient(btn, Color3.fromRGB(118, 255, 72), Color3.fromRGB(36, 198, 24), 90)
		elseif btnState == "CLAIMED" then
			makeGradient(btn, Color3.fromRGB(192, 198, 206), Color3.fromRGB(122, 128, 138), 90)
		else
			makeGradient(btn, Color3.fromRGB(255, 68, 92), Color3.fromRGB(212, 22, 54), 90)
		end

		btn.MouseButton1Click:Connect(function()
			playClickSFX()
			onClick()
		end)
		return card, btn
	end

	-- ----------------------------
	-- 1) CLEAN REBIRTH MODAL (Gambar 2 Style)
	-- ----------------------------
	local rebirthWindow = Instance.new("Frame")
	rebirthWindow.Name = "RebirthModal"
	rebirthWindow.AnchorPoint = Vector2.new(0.5, 0.5)
	rebirthWindow.Size = UDim2.fromOffset(560, 318)
	rebirthWindow.Position = UDim2.fromScale(0.5, 0.5)
	rebirthWindow.BackgroundColor3 = Color3.fromRGB(28, 30, 38)
	rebirthWindow.Visible = false
	rebirthWindow.Parent = gui
	makeCorner(rebirthWindow, 12)
	makeStroke(rebirthWindow, 3.2)

	local rebHeader = makeWindowHeader(rebirthWindow, "Rebirth", Color3.fromRGB(224, 76, 238), Color3.fromRGB(138, 28, 186), function()
		openModal(nil)
	end)
	decorateModalHeader(rebirthWindow, rebHeader, RewardConfig.ICONS.Rebirth, nil, nil)

	local rebirthBody = Instance.new("Frame")
	rebirthBody.Size = UDim2.new(1, -24, 1, -64)
	rebirthBody.Position = UDim2.fromOffset(12, 54)
	rebirthBody.BackgroundTransparency = 1
	rebirthBody.Parent = rebirthWindow

	local function makeRebMultTile(posScaleX: number, label: string, multText: string, topCol: Color3, botCol: Color3)
		local tile = Instance.new("Frame")
		tile.Size = UDim2.new(0.425, 0, 0, 74)
		tile.Position = UDim2.new(posScaleX, 0, 0, 12)
		tile.BackgroundColor3 = Color3.new(1, 1, 1)
		tile.Parent = rebirthBody
		makeCorner(tile, 8)
		makeStroke(tile, 2.5)
		makeGradient(tile, topCol, botCol, 90)

		local tag = makeOutlinedLabel(tile, label, UDim2.new(1, 0, 0, 22), UDim2.fromOffset(0, -12), Color3.new(1, 1, 1), 2.3)
		tag.TextScaled = false
		tag.TextSize = 16
		tag.ZIndex = 3

		local val = makeOutlinedLabel(tile, multText, UDim2.new(1, -12, 1, -12), UDim2.fromOffset(6, 8), Color3.new(1, 1, 1), 2.8)
		val.TextScaled = true
		val.ZIndex = 2
	end

	local lastRebirthClickAt = 0

	local function renderRebirthModal()
		for _, ch in ipairs(rebirthBody:GetChildren()) do ch:Destroy() end
		if not profile then return end

		local curReb = profile.rebirths or 0
		local reqSpd = math.floor(GameConfig.ECONOMY.REBIRTH_BASE_SPEED * math.pow(2.1, curReb))
		local reqCoins = math.floor(GameConfig.ECONOMY.REBIRTH_BASE_COINS * math.pow(GameConfig.ECONOMY.REBIRTH_GROWTH, curReb))
		local ready = (profile.speedStat >= reqSpd) and (profile.coins >= reqCoins)

		local curMult = 1 + curReb * GameConfig.ECONOMY.REBIRTH_INCOME_BONUS
		local nextMult = 1 + (curReb + 1) * GameConfig.ECONOMY.REBIRTH_INCOME_BONUS

		makeRebMultTile(0, "Rebirth " .. tostring(curReb), "X" .. FormatUtil.Multiplier(curMult) .. " Money", Color3.fromRGB(128, 255, 62), Color3.fromRGB(52, 198, 24))
		local arrowLbl = makeOutlinedLabel(rebirthBody, ">>", UDim2.new(0.15, 0, 0, 74), UDim2.new(0.425, 0, 0, 12), Color3.fromRGB(118, 212, 255), 3.0)
		arrowLbl.TextScaled = false
		arrowLbl.TextSize = 34
		makeRebMultTile(0.575, "Rebirth " .. tostring(curReb + 1), "X" .. FormatUtil.Multiplier(nextMult) .. " Money", Color3.fromRGB(142, 255, 72), Color3.fromRGB(58, 212, 28))

		local reqBox = Instance.new("Frame")
		reqBox.Size = UDim2.new(1, 0, 0, 82)
		reqBox.Position = UDim2.fromOffset(0, 96)
		reqBox.BackgroundColor3 = Color3.fromRGB(36, 40, 52)
		reqBox.Parent = rebirthBody
		makeCorner(reqBox, 8)
		makeStroke(reqBox, 2.2)

		local reqTitle = makeOutlinedLabel(reqBox, "Requirements:", UDim2.new(1, -16, 0, 22), UDim2.fromOffset(8, 4), Color3.new(1, 1, 1), 2.1)
		reqTitle.TextScaled = false
		reqTitle.TextSize = 17

		local reqDetail = makeOutlinedLabel(
			reqBox,
			string.format("👟 Speed: %s / %s   •   💵 Cash: $%s / $%s", FormatUtil.Number(profile.speedStat), FormatUtil.Number(reqSpd), FormatUtil.Number(profile.coins), FormatUtil.Number(reqCoins)),
			UDim2.new(1, -16, 0, 20),
			UDim2.fromOffset(8, 26),
			if ready then Color3.fromRGB(128, 255, 148) else Color3.fromRGB(235, 240, 248),
			1.7
		)
		reqDetail.TextScaled = true

		local pct = 0.5 * math.clamp(profile.speedStat / math.max(1, reqSpd), 0, 1) + 0.5 * math.clamp(profile.coins / math.max(1, reqCoins), 0, 1)
		local track = Instance.new("Frame")
		track.Size = UDim2.new(1, -20, 0, 24)
		track.Position = UDim2.fromOffset(10, 50)
		track.BackgroundColor3 = Color3.fromRGB(18, 20, 26)
		track.Parent = reqBox
		makeCorner(track, 6)
		makeStroke(track, 2.0)

		local fill = Instance.new("Frame")
		fill.Size = UDim2.fromScale(math.clamp(pct, 0.02, 1), 1)
		fill.BackgroundColor3 = Color3.new(1, 1, 1)
		fill.Parent = track
		makeCorner(fill, 6)
		if ready then
			makeGradient(fill, Color3.fromRGB(118, 255, 82), Color3.fromRGB(36, 198, 28), 0)
		else
			makeGradient(fill, Color3.fromRGB(255, 178, 34), Color3.fromRGB(238, 128, 16), 0)
		end

		-- Action Row: Rebirth OR Skip
		local doRebirthBtn = Instance.new("TextButton")
		doRebirthBtn.Size = UDim2.new(0.425, 0, 0, 54)
		doRebirthBtn.Position = UDim2.fromOffset(0, 188)
		doRebirthBtn.BackgroundColor3 = Color3.new(1, 1, 1)
		doRebirthBtn.Text = "Rebirth"
		doRebirthBtn.TextColor3 = Color3.new(1, 1, 1)
		doRebirthBtn.Font = Enum.Font.FredokaOne
		doRebirthBtn.TextScaled = false
		doRebirthBtn.TextSize = 27
		doRebirthBtn.Parent = rebirthBody
		makeCorner(doRebirthBtn, 8)
		makeStroke(doRebirthBtn, 2.6)
		makeTextStroke(doRebirthBtn, 2.4)
		if ready then
			makeGradient(doRebirthBtn, Color3.fromRGB(132, 255, 66), Color3.fromRGB(48, 202, 24), 90)
		else
			makeGradient(doRebirthBtn, Color3.fromRGB(112, 128, 108), Color3.fromRGB(68, 76, 68), 90)
		end
		doRebirthBtn.MouseButton1Click:Connect(function()
			local nowClk = os.clock()
			if (nowClk - lastRebirthClickAt) < 0.75 then
				return
			end
			lastRebirthClickAt = nowClk
			playClickSFX()
			Remotes.Get("RequestRebirth"):FireServer()
		end)

		local orLbl = makeOutlinedLabel(rebirthBody, "OR", UDim2.new(0.15, 0, 0, 54), UDim2.new(0.425, 0, 0, 188), Color3.new(1, 1, 1), 2.4)
		orLbl.TextScaled = false
		orLbl.TextSize = 24

		local skipBtn = Instance.new("TextButton")
		skipBtn.Size = UDim2.new(0.425, 0, 0, 54)
		skipBtn.Position = UDim2.new(0.575, 0, 0, 188)
		skipBtn.BackgroundColor3 = Color3.new(1, 1, 1)
		skipBtn.Text = ""
		skipBtn.Parent = rebirthBody
		makeCorner(skipBtn, 8)
		makeStroke(skipBtn, 2.6)
		makeGradient(skipBtn, Color3.fromRGB(224, 56, 255), Color3.fromRGB(138, 22, 232), 90)

		local skipTitle = makeOutlinedLabel(skipBtn, "Skip", UDim2.new(1, -12, 0, 30), UDim2.fromOffset(6, 4), Color3.new(1, 1, 1), 2.4)
		skipTitle.TextScaled = false
		skipTitle.TextSize = 26
		local skipSub = makeOutlinedLabel(skipBtn, "[keep your stats]", UDim2.new(1, -12, 0, 16), UDim2.fromOffset(6, 34), Color3.fromRGB(255, 198, 56), 1.8)
		skipSub.TextScaled = false
		skipSub.TextSize = 13

		local skipPrice = makeOutlinedLabel(skipBtn, "R$ 19", UDim2.fromOffset(58, 20), UDim2.new(1, -50, 0, -8), Color3.fromRGB(118, 255, 118), 2.2)
		skipPrice.TextScaled = false
		skipPrice.TextSize = 15
		skipPrice.ZIndex = 4

		skipBtn.MouseButton1Click:Connect(function()
			playClickSFX()
			Remotes.Get("PromptProduct"):FireServer("SkipRebirth")
		end)
	end

	-- ----------------------------
	-- 2) DAILY REWARDS MODAL (Gambar 1 Grid Style + Icons + Day 7 OP)
	-- ----------------------------
	local dailyWindow = Instance.new("Frame")
	dailyWindow.Name = "DailyModal"
	dailyWindow.AnchorPoint = Vector2.new(0.5, 0.5)
	dailyWindow.Size = UDim2.fromOffset(720, 446)
	dailyWindow.Position = UDim2.fromScale(0.5, 0.5)
	dailyWindow.BackgroundColor3 = Color3.fromRGB(24, 28, 38)
	dailyWindow.Visible = false
	dailyWindow.Parent = gui
	makeCorner(dailyWindow, 12)
	makeStroke(dailyWindow, 3.2)

	local dailyHeader = makeWindowHeader(dailyWindow, "Daily Rewards", Color3.fromRGB(64, 186, 255), Color3.fromRGB(24, 114, 218), function()
		openModal(nil)
	end)
	decorateModalHeader(dailyWindow, dailyHeader, RewardConfig.ICONS.Daily, "CLAIM ALL", function()
		Remotes.Get("ClaimDailyReward"):FireServer()
	end)

	local dailyBody = Instance.new("Frame")
	dailyBody.Size = UDim2.new(1, -24, 1, -64)
	dailyBody.Position = UDim2.fromOffset(12, 54)
	dailyBody.BackgroundTransparency = 1
	dailyBody.Parent = dailyWindow

	local function isDailyReady(p: Types.PlayerProfileSchema?): (boolean, number)
		if not p or not p.dailyReward then return false, 0 end
		local lastClaim = p.dailyReward.lastClaimTime or 0
		if lastClaim <= 0 then
			return true, 0
		end
		local srvNow = math.floor(Workspace:GetServerTimeNow())
		local elapsed = math.max(0, srvNow - lastClaim)
		if elapsed >= 86400 then
			return true, 0
		end
		return false, math.max(0, 86400 - elapsed)
	end

	local function renderDailyModal()
		for _, ch in ipairs(dailyBody:GetChildren()) do ch:Destroy() end
		if not profile or not profile.dailyReward then return end

		local canClaim, remSecs = isDailyReady(profile)
		local lastClaim = profile.dailyReward.lastClaimTime or 0
		local srvNow = math.floor(Workspace:GetServerTimeNow())
		local elapsed = if lastClaim > 0 then math.max(0, srvNow - lastClaim) else 0
		local curStreak = profile.dailyReward.streak or 0
		if lastClaim > 0 and elapsed > 86400 * 2 then
			curStreak = 0
		end
		local nextDay = (curStreak % #RewardConfig.DAILY) + 1
		local rebirths = profile.rebirths or 0

		for idx, def in ipairs(RewardConfig.DAILY) do
			local isDone = (not canClaim and idx <= curStreak) or (canClaim and idx < nextDay)
			local isNext = (idx == nextDay)
			local st: "CLAIMED" | "CLAIM" | "LOCKED" = if isDone then "CLAIMED" elseif isNext and canClaim then "CLAIM" else "LOCKED"
			local btnTxt = if st == "CLAIMED"
				then "CLAIMED"
				elseif st == "CLAIM" then "CLAIM"
				elseif isNext then formatDurationClock(remSecs)
				else "LOCKED"
			local subTxt = formatShortRewardText(def.shortLabel, def.baseCoins, rebirths)

			if idx < 7 then
				local col = (idx - 1) % 3
				local row = math.floor((idx - 1) / 3)
				local card = createRewardCard(
					dailyBody,
					"DAY " .. tostring(def.day),
					def.iconKey,
					subTxt,
					def.theme,
					def.isOP,
					st,
					btnTxt,
					74,
					20,
					function()
						if st == "CLAIMED" then
							toastUI.show("Day " .. tostring(def.day) .. " already claimed!", Color3.fromRGB(255, 196, 62))
						elseif st == "LOCKED" and not isNext then
							toastUI.show("Locked! Claim Day " .. tostring(nextDay) .. " first!", Color3.fromRGB(255, 112, 92))
						else
							Remotes.Get("ClaimDailyReward"):FireServer()
						end
					end
				)
				card.Size = UDim2.new(0.232, 0, 0.482, 0)
				card.Position = UDim2.fromScale(col * 0.242, row * 0.515)
			else
				local card = createRewardCard(
					dailyBody,
					"DAY 7",
					def.iconKey,
					subTxt,
					def.theme,
					true,
					st,
					btnTxt,
					108,
					28,
					function()
						if st == "CLAIMED" then
							toastUI.show("Day 7 already claimed!", Color3.fromRGB(255, 196, 62))
						elseif st == "LOCKED" and not isNext then
							toastUI.show("Locked! Claim Day " .. tostring(nextDay) .. " first!", Color3.fromRGB(255, 112, 92))
						else
							Remotes.Get("ClaimDailyReward"):FireServer()
						end
					end
				)
				card.Size = UDim2.fromScale(0.264, 0.997)
				card.Position = UDim2.fromScale(0.736, 0)
			end
		end
	end

	-- ----------------------------
	-- 3) AFK / PLAYTIME GIFTS MODAL (1m -> 2h, Increasing Rewards)
	-- ----------------------------
	local afkWindow = Instance.new("Frame")
	afkWindow.Name = "AfkModal"
	afkWindow.AnchorPoint = Vector2.new(0.5, 0.5)
	afkWindow.Size = UDim2.fromOffset(740, 492)
	afkWindow.Position = UDim2.fromScale(0.5, 0.5)
	afkWindow.BackgroundColor3 = Color3.fromRGB(24, 24, 38)
	afkWindow.Visible = false
	afkWindow.Parent = gui
	makeCorner(afkWindow, 12)
	makeStroke(afkWindow, 3.2)

	local function isAllAfkClaimed(p: Types.PlayerProfileSchema?): boolean
		if not p or not p.afkRewards or type(p.afkRewards.claimedTiers) ~= "table" then
			return false
		end
		for idx = 1, #RewardConfig.AFK_GIFTS do
			if not p.afkRewards.claimedTiers[tostring(idx)] then
				return false
			end
		end
		return true
	end

	local afkHeader = makeWindowHeader(afkWindow, "AFK Gifts", Color3.fromRGB(168, 92, 255), Color3.fromRGB(102, 34, 212), function()
		openModal(nil)
	end)
	local afkHeaderActBtn = decorateModalHeader(afkWindow, afkHeader, RewardConfig.ICONS.Gift, "CLAIM ALL", function()
		if isAllAfkClaimed(profile) then
			Remotes.Get("ResetAfkCycle"):FireServer()
		else
			Remotes.Get("ClaimAllAfkGifts"):FireServer()
		end
	end)

	local afkSessionBadge = makeOutlinedLabel(afkHeader, "00:00", UDim2.fromOffset(90, 28), UDim2.new(1, -276, 0, 10), Color3.fromRGB(134, 248, 172), 2.1)
	afkSessionBadge.TextScaled = false
	afkSessionBadge.TextSize = 18
	afkSessionBadge.TextXAlignment = Enum.TextXAlignment.Right
	afkSessionBadge.ZIndex = 4

	local afkBody = Instance.new("Frame")
	afkBody.Size = UDim2.new(1, -24, 1, -64)
	afkBody.Position = UDim2.fromOffset(12, 54)
	afkBody.BackgroundTransparency = 1
	afkBody.Parent = afkWindow

	local afkCardRefs: { { tier: number, btn: TextButton, wasReady: boolean, claimed: boolean } } = {}

	local function getLiveAfkElapsed(): number
		local attrSec = tonumber(localPlayer:GetAttribute("AfkSeconds")) or 0
		local profSec = if profile and profile.afkRewards then (tonumber(profile.afkRewards.elapsedSeconds) or 0) else 0
		return math.max(attrSec, profSec)
	end

	local function renderAfkModal()
		for _, ch in ipairs(afkBody:GetChildren()) do ch:Destroy() end
		table.clear(afkCardRefs)
		if not profile then return end

		local afkData = profile.afkRewards or { elapsedSeconds = 0, claimedTiers = {} }
		local claimedMap = afkData.claimedTiers or {}
		local elapsed = getLiveAfkElapsed()
		local rebirths = profile.rebirths or 0
		local allDone = isAllAfkClaimed(profile)

		if afkHeaderActBtn then
			afkHeaderActBtn.Text = if allDone then "NEW 2H CYCLE" else "CLAIM ALL"
		end
		afkSessionBadge.Text = formatDurationClock(elapsed)

		for idx, def in ipairs(RewardConfig.AFK_GIFTS) do
			local claimed = claimedMap[tostring(idx)] == true
			local ready = (not claimed) and (elapsed >= def.requiredSeconds)
			local st: "CLAIMED" | "CLAIM" | "LOCKED" = if claimed then "CLAIMED" elseif ready then "CLAIM" else "LOCKED"
			local btnTxt = if claimed
				then "CLAIMED"
				elseif ready then "CLAIM"
				else formatDurationClock(def.requiredSeconds - elapsed)
			local subTxt = formatShortRewardText(def.shortLabel, def.baseCoins, rebirths)

			local col = (idx - 1) % 3
			local row = math.floor((idx - 1) / 3)
			local card, btn = createRewardCard(
				afkBody,
				def.timeLabel,
				def.iconKey,
				subTxt,
				def.theme,
				def.isOP,
				st,
				btnTxt,
				56,
				18,
				function()
					Remotes.Get("ClaimAfkGift"):FireServer(idx)
				end
			)
			card.Size = UDim2.new(0.324, 0, 0.314, 0)
			card.Position = UDim2.fromScale(col * 0.338, row * 0.342)
			table.insert(afkCardRefs, { tier = idx, btn = btn, wasReady = ready, claimed = claimed })
		end
	end

	local function updateAfkLiveUI()
		local elapsed = getLiveAfkElapsed()
		local claimedMap = if profile and profile.afkRewards and profile.afkRewards.claimedTiers then profile.afkRewards.claimedTiers else {}
		local readyCount = 0
		local nextRem: number? = nil
		for idx, def in ipairs(RewardConfig.AFK_GIFTS) do
			local claimed = claimedMap[tostring(idx)] == true
			if not claimed then
				if elapsed >= def.requiredSeconds then
					readyCount += 1
				else
					local rem = def.requiredSeconds - elapsed
					if not nextRem or rem < nextRem then
						nextRem = rem
					end
				end
			end
		end

		if leftUI.afkBadge then
			leftUI.afkBadge.Visible = readyCount > 0
			if readyCount > 0 then
				leftUI.afkBadge.Text = tostring(readyCount)
			end
		end
		if leftUI.afkTimerLbl then
			if readyCount > 0 then
				leftUI.afkTimerLbl.Text = "READY!"
				leftUI.afkTimerLbl.TextColor3 = Color3.fromRGB(118, 255, 148)
			elseif nextRem then
				leftUI.afkTimerLbl.Text = formatDurationClock(nextRem)
				leftUI.afkTimerLbl.TextColor3 = Color3.fromRGB(255, 224, 98)
			else
				leftUI.afkTimerLbl.Text = "2H DONE"
				leftUI.afkTimerLbl.TextColor3 = Color3.fromRGB(142, 224, 255)
			end
		end

		if currentModal == "Afk" then
			afkSessionBadge.Text = formatDurationClock(elapsed)
			local needsRebuild = false
			for _, ref in ipairs(afkCardRefs) do
				if not ref.claimed then
					local def = RewardConfig.AFK_GIFTS[ref.tier]
					local nowReady = elapsed >= def.requiredSeconds
					if nowReady ~= ref.wasReady then
						needsRebuild = true
						break
					elseif not nowReady then
						ref.btn.Text = formatDurationClock(def.requiredSeconds - elapsed)
					end
				end
			end
			if needsRebuild then
				renderAfkModal()
			end
		end
	end

	rewardsUI = {
		rebirthWindow = rebirthWindow,
		dailyWindow = dailyWindow,
		afkWindow = afkWindow,
		renderRebirth = renderRebirthModal,
		renderDaily = renderDailyModal,
		renderAfk = renderAfkModal,
		isDailyReady = isDailyReady,
		updateAfkLiveUI = updateAfkLiveUI,
	}
end

-- B. PET INDEX MODAL (Steal-an-Egg Inspired Zone Banners + Cosmic+ Sunbursts + Dark Inspect Panel)
local indexWindow = Instance.new("Frame")
indexWindow.Name = "IndexModal"
indexWindow.AnchorPoint = Vector2.new(0.5, 0.5)
indexWindow.Size = UDim2.fromOffset(708, 458)
indexWindow.Position = UDim2.fromScale(0.5, 0.5)
indexWindow.BackgroundColor3 = Color3.fromRGB(26, 30, 40)
indexWindow.Visible = false
indexWindow.Parent = gui
makeCorner(indexWindow, 12)
makeStroke(indexWindow, 3, Color3.fromRGB(12, 14, 18))

-- Right External Filter Tabs sticking out of Index Window (Normal / Limited / Mutations)
local indexRightTabs = Instance.new("Frame")
indexRightTabs.Size = UDim2.fromOffset(106, 144)
indexRightTabs.Position = UDim2.new(1, 6, 0, 60)
indexRightTabs.BackgroundTransparency = 1
indexRightTabs.Parent = indexWindow

local indexScroll = Instance.new("ScrollingFrame")
indexScroll.Size = UDim2.new(0, 468, 1, -114)
indexScroll.Position = UDim2.fromOffset(10, 60)
indexScroll.BackgroundColor3 = Color3.fromRGB(20, 24, 32)
indexScroll.ScrollBarThickness = 7
indexScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
indexScroll.CanvasSize = UDim2.fromScale(0, 0)
indexScroll.Parent = indexWindow
makeCorner(indexScroll, 8)
makeStroke(indexScroll, 2, Color3.fromRGB(14, 16, 22))

local inspectPanel = Instance.new("Frame")
inspectPanel.Size = UDim2.new(1, -496, 1, -114)
inspectPanel.Position = UDim2.fromOffset(486, 60)
inspectPanel.BackgroundColor3 = Color3.fromRGB(24, 28, 38)
inspectPanel.Parent = indexWindow
makeCorner(inspectPanel, 8)
makeStroke(inspectPanel, 2.5, Color3.fromRGB(14, 16, 22))

local totalIndexBar = Instance.new("Frame")
totalIndexBar.Size = UDim2.new(1, -20, 0, 38)
totalIndexBar.Position = UDim2.new(0, 10, 1, -46)
totalIndexBar.BackgroundColor3 = Color3.fromRGB(20, 24, 32)
totalIndexBar.Parent = indexWindow
makeCorner(totalIndexBar, 8)
makeStroke(totalIndexBar, 2, Color3.fromRGB(14, 16, 22))

local renderIndexModal: () -> ()
do
	local RarityEffects = require(ReplicatedStorage.Modules.RarityEffects)

	local idxLayout = Instance.new("UIListLayout")
	idxLayout.Padding = UDim.new(0, 10)
	idxLayout.Parent = indexScroll
	local idxPad = Instance.new("UIPadding")
	idxPad.PaddingTop = UDim.new(0, 6)
	idxPad.PaddingLeft = UDim.new(0, 6)
	idxPad.PaddingRight = UDim.new(0, 6)
	idxPad.PaddingBottom = UDim.new(0, 6)
	idxPad.Parent = indexScroll

	-- Glossy Blue Top Header ("Pet Index" + Corner Book Icon + Green "CLAIM ALL (X)" + "X")
	local header = Instance.new("Frame")
	header.Name = "PetIndexHeader"
	header.Size = UDim2.new(1, 0, 0, 52)
	header.BackgroundColor3 = Color3.fromRGB(48, 162, 244)
	header.BorderSizePixel = 0
	header.Parent = indexWindow
	makeCorner(header, 11)
	makeStroke(header, 2.5, Color3.fromRGB(12, 14, 18))
	makeGradient(header, Color3.fromRGB(82, 204, 255), Color3.fromRGB(28, 128, 224), 90)

	local cornerBadge = Instance.new("Frame")
	cornerBadge.Size = UDim2.fromOffset(44, 44)
	cornerBadge.Position = UDim2.fromOffset(8, 4)
	cornerBadge.Rotation = -7
	cornerBadge.BackgroundColor3 = Color3.fromRGB(224, 242, 255)
	cornerBadge.ZIndex = 4
	cornerBadge.Parent = header
	makeCorner(cornerBadge, 8)
	makeStroke(cornerBadge, 2, Color3.fromRGB(12, 14, 18))

	local bookImg = Instance.new("ImageLabel")
	bookImg.Size = UDim2.fromScale(0.84, 0.84)
	bookImg.AnchorPoint = Vector2.new(0.5, 0.5)
	bookImg.Position = UDim2.fromScale(0.5, 0.45)
	bookImg.BackgroundTransparency = 1
	bookImg.ScaleType = Enum.ScaleType.Fit
	bookImg.Image = RewardConfig.ICONS.Index
	bookImg.ZIndex = 5
	bookImg.Parent = cornerBadge

	local titleLbl = makeOutlinedLabel(header, "Pet Index", UDim2.new(0.45, 0, 0.82, 0), UDim2.fromOffset(62, 4), Color3.new(1, 1, 1), 2.8)
	titleLbl.TextXAlignment = Enum.TextXAlignment.Left
	titleLbl.ZIndex = 4

	local headerClaimAllBtn = Instance.new("TextButton")
	headerClaimAllBtn.Size = UDim2.fromOffset(146, 36)
	headerClaimAllBtn.Position = UDim2.new(1, -196, 0.5, -18)
	headerClaimAllBtn.BackgroundColor3 = Color3.fromRGB(84, 226, 56)
	headerClaimAllBtn.Text = "CLAIM ALL (0)"
	headerClaimAllBtn.TextColor3 = Color3.new(1, 1, 1)
	headerClaimAllBtn.Font = Enum.Font.FredokaOne
	headerClaimAllBtn.TextScaled = true
	headerClaimAllBtn.ZIndex = 4
	headerClaimAllBtn.Parent = header
	makeCorner(headerClaimAllBtn, 8)
	makeStroke(headerClaimAllBtn, 2.2, Color3.fromRGB(12, 14, 18))
	makeTextStroke(headerClaimAllBtn, 2.0)
	local claimAllPad = Instance.new("UIPadding")
	claimAllPad.PaddingLeft = UDim.new(0, 6)
	claimAllPad.PaddingRight = UDim.new(0, 6)
	claimAllPad.Parent = headerClaimAllBtn
	headerClaimAllBtn.MouseButton1Click:Connect(function()
		playClickSFX()
		Remotes.Get("ClaimAllIndexRewards"):FireServer()
	end)

	local closeBtn = Instance.new("TextButton")
	closeBtn.Size = UDim2.fromOffset(36, 36)
	closeBtn.Position = UDim2.new(1, -42, 0.5, -18)
	closeBtn.BackgroundColor3 = Color3.fromRGB(238, 62, 72)
	closeBtn.Text = "X"
	closeBtn.TextColor3 = Color3.new(1, 1, 1)
	closeBtn.Font = Enum.Font.FredokaOne
	closeBtn.TextScaled = true
	closeBtn.ZIndex = 4
	closeBtn.Parent = header
	makeCorner(closeBtn, 8)
	makeStroke(closeBtn, 2.2, Color3.fromRGB(12, 14, 18))
	makeTextStroke(closeBtn, 2.2)
	closeBtn.MouseButton1Click:Connect(function()
		openModal(nil)
	end)

	local ZONE_SHORT_NAMES: { [string]: string } = {
		PineWoods = "Pine\nWoods",
		MangroveSwamp = "Mangrove\nSwamp",
		SavannaCamp = "Savanna\nCamp",
		AlpinePeaks = "Alpine\nPeaks",
		VolcanicJungle = "Volcanic\nJungle",
	}

	local ZONE_REWARD_TAGS: { [string]: string } = {
		PineWoods = "👟+15%",
		MangroveSwamp = "💵+25%",
		SavannaCamp = "+1 Cap",
		AlpinePeaks = "👟+50%",
		VolcanicJungle = "👟+100%",
	}

	local function buildInspectRewardTile(parent: Instance, pos: UDim2, iconAsset: string, valText: string, valColor: Color3)
		local tile = Instance.new("Frame")
		tile.Size = UDim2.fromOffset(82, 50)
		tile.Position = pos
		tile.BackgroundColor3 = Color3.fromRGB(40, 48, 56)
		tile.Parent = parent
		makeCorner(tile, 7)
		makeStroke(tile, 1.8, Color3.fromRGB(16, 20, 26))

		local img = Instance.new("ImageLabel")
		img.Size = UDim2.fromOffset(26, 26)
		img.AnchorPoint = Vector2.new(0.5, 0)
		img.Position = UDim2.new(0.5, 0, 0, 3)
		img.BackgroundTransparency = 1
		img.ScaleType = Enum.ScaleType.Fit
		img.Image = iconAsset
		img.Parent = tile

		local lbl = makeOutlinedLabel(tile, valText, UDim2.new(1, -6, 0, 17), UDim2.fromOffset(3, 30), valColor, 1.6)
		lbl.TextScaled = true
	end

	local indexGridSig = ""
	local indexCardStrokes: { [string]: UIStroke } = {}

	local function updateIndexSelectionStrokes()
		for spId, st in pairs(indexCardStrokes) do
			local isSel = (spId == selectedIndexSpeciesId)
			st.Thickness = if isSel then 3 else 2
			st.Color = if isSel then Color3.new(1, 1, 1) else Color3.fromRGB(14, 16, 20)
		end
	end

	local function renderInspectPanel()
		for _, ch in ipairs(inspectPanel:GetChildren()) do
			if not ch:IsA("UICorner") and not ch:IsA("UIStroke") and not ch:IsA("UIGradient") then ch:Destroy() end
		end
		if not profile then return end

		local selSpec = AnimalConfig.GetById(selectedIndexSpeciesId) or AnimalConfig.ALL[1]
		local selEntry = profile.discoveredIndex[selSpec.id]
		local selIsDisc = selEntry ~= nil
		local selMut: Types.AnimalMutation = "None"
		if selEntry and indexRightTab == "Mutations" then
			for mKey, found in pairs(selEntry.mutationsFound) do
				if found and mKey ~= "None" then selMut = mKey :: Types.AnimalMutation break end
			end
		end

		local showcaseCard = Instance.new("Frame")
		showcaseCard.Size = UDim2.new(1, -14, 0, 102)
		showcaseCard.Position = UDim2.fromOffset(7, 8)
		showcaseCard.ZIndex = 1
		showcaseCard.Parent = inspectPanel
		makeCorner(showcaseCard, 8)
		makeStroke(showcaseCard, 2.2, Color3.fromRGB(14, 16, 22))
		RarityEffects.ApplyThumbnailBackdrop(showcaseCard, selSpec.rarity, selIsDisc, selMut)

		local vpInspect = Instance.new("Frame")
		vpInspect.Size = UDim2.new(1, -10, 1, -8)
		vpInspect.Position = UDim2.fromOffset(5, 4)
		vpInspect.BackgroundTransparency = 1
		vpInspect.ZIndex = 3
		vpInspect.Parent = showcaseCard
		setViewportThumbnail(vpInspect, function()
			local m = AnimalVisualBuilder.BuildAnimalModel(selSpec.id, 1.0, selMut, true)
			if not selIsDisc then
				for _, d in ipairs(m:GetDescendants()) do
					if d:IsA("BasePart") then
						d.Color = Color3.fromRGB(14, 16, 22)
						d.Material = Enum.Material.SmoothPlastic
					end
				end
			end
			return m
		end)

		local insName = makeOutlinedLabel(inspectPanel, if selIsDisc then selSpec.name else "???", UDim2.new(1, -12, 0, 22), UDim2.fromOffset(6, 114), Color3.new(1, 1, 1), 2.2)
		if selIsDisc and GameConfig.IsCosmicOrAbove(selSpec.rarity) then
			RarityEffects.ApplyTextEffect(insName, selSpec.rarity)
		end

		local insRar = makeOutlinedLabel(inspectPanel, selSpec.rarity, UDim2.new(1, -12, 0, 20), UDim2.fromOffset(6, 136), GameConfig.RARITY_COLORS[selSpec.rarity] or Color3.new(1, 1, 1), 2.0)
		RarityEffects.ApplyTextEffect(insRar, selSpec.rarity)

		makeOutlinedLabel(
			inspectPanel,
			if selIsDisc then ("$" .. FormatUtil.Number(selSpec.baseIncomePerSec) .. "/s") else "$???/s",
			UDim2.new(1, -12, 0, 20),
			UDim2.fromOffset(6, 156),
			Color3.fromRGB(92, 248, 92),
			2.1
		)

		local idxPill = Instance.new("Frame")
		idxPill.Size = UDim2.fromOffset(72, 18)
		idxPill.Position = UDim2.new(0.5, -76, 0, 178)
		idxPill.BackgroundColor3 = Color3.fromRGB(52, 158, 245)
		idxPill.Parent = inspectPanel
		makeCorner(idxPill, 5)
		makeStroke(idxPill, 1.5, Color3.fromRGB(12, 14, 18))
		makeOutlinedLabel(idxPill, "#" .. string.format("%02d", selSpec.indexNumber), UDim2.fromScale(1, 1), UDim2.new(), Color3.new(1, 1, 1), 1.4)

		local wtPill = Instance.new("Frame")
		wtPill.Size = UDim2.fromOffset(82, 18)
		wtPill.Position = UDim2.new(0.5, 4, 0, 178)
		wtPill.BackgroundColor3 = Color3.fromRGB(142, 76, 245)
		wtPill.Parent = inspectPanel
		makeCorner(wtPill, 5)
		makeStroke(wtPill, 1.5, Color3.fromRGB(12, 14, 18))
		makeOutlinedLabel(wtPill, if selIsDisc then string.format("%.1fkg", selSpec.baseWeightKg) else "??? kg", UDim2.fromScale(1, 1), UDim2.new(), Color3.new(1, 1, 1), 1.4)

		local biomeName = selSpec.biomeId
		for _, b in ipairs(BiomeConfig) do
			if b.id == selSpec.biomeId then
				biomeName = b.name
				break
			end
		end
		makeOutlinedLabel(inspectPanel, "From " .. biomeName .. " crates", UDim2.new(1, -12, 0, 16), UDim2.fromOffset(6, 200), Color3.fromRGB(255, 162, 118), 1.6)

		-- Reward for finding it box (Cash + Speed Icons!)
		local rewBox = Instance.new("Frame")
		rewBox.Size = UDim2.new(1, -14, 0, 76)
		rewBox.Position = UDim2.fromOffset(7, 220)
		rewBox.BackgroundColor3 = Color3.fromRGB(30, 46, 38)
		rewBox.Parent = inspectPanel
		makeCorner(rewBox, 8)
		makeStroke(rewBox, 2, Color3.fromRGB(14, 18, 22))
		makeOutlinedLabel(rewBox, "Reward for finding it:", UDim2.new(1, -10, 0, 18), UDim2.fromOffset(6, 2), Color3.fromRGB(235, 245, 238), 1.6).TextXAlignment = Enum.TextXAlignment.Left

		local rewCoins, rewSpeed = AnimalConfig.ComputeIndexRewards(selSpec)
		buildInspectRewardTile(rewBox, UDim2.fromOffset(8, 22), RewardConfig.ICONS.Cash, FormatUtil.Number(rewCoins), Color3.fromRGB(118, 255, 118))
		buildInspectRewardTile(rewBox, UDim2.fromOffset(96, 22), RewardConfig.ICONS.Speed, "+" .. FormatUtil.Number(rewSpeed), Color3.fromRGB(255, 224, 92))

		local claimBtn = Instance.new("TextButton")
		claimBtn.Size = UDim2.new(1, -14, 0, 38)
		claimBtn.Position = UDim2.new(0, 7, 1, -44)
		claimBtn.BackgroundColor3 = if selIsDisc and not selEntry.rewardClaimed then Color3.fromRGB(78, 226, 56) elseif selIsDisc then Color3.fromRGB(132, 146, 164) else Color3.fromRGB(92, 100, 116)
		claimBtn.Text = if not selIsDisc then "NOT FOUND YET" elseif selEntry.rewardClaimed then "CLAIMED" else "CLAIM!"
		claimBtn.TextColor3 = Color3.new(1, 1, 1)
		claimBtn.Font = Enum.Font.FredokaOne
		claimBtn.TextScaled = true
		claimBtn.Parent = inspectPanel
		makeCorner(claimBtn, 8)
		makeStroke(claimBtn, 2.2, Color3.fromRGB(12, 14, 18))
		makeTextStroke(claimBtn, 2.0)
		claimBtn.MouseButton1Click:Connect(function()
			playClickSFX()
			if not selIsDisc then
				toastUI.show("Not found yet! Rescue crates in " .. biomeName .. " first!", Color3.fromRGB(255, 112, 92))
			elseif selEntry.rewardClaimed then
				toastUI.show("Index reward for " .. selSpec.name .. " already claimed!", Color3.fromRGB(255, 196, 62))
			else
				Remotes.Get("ClaimIndexReward"):FireServer(selSpec.id)
			end
		end)
	end

	renderIndexModal = function()
		if not profile then return end

		local totalUnlocked = 0
		local unclaimedRewards = 0
		local discSigParts = {}
		for spId, entry in pairs(profile.discoveredIndex) do
			totalUnlocked += 1
			if not entry.rewardClaimed then
				unclaimedRewards += 1
			end
			local mCnt = 0
			for mKey, found in pairs(entry.mutationsFound) do
				if found and mKey ~= "None" then mCnt += 1 end
			end
			table.insert(discSigParts, string.format("%s:%d:%d", spId, if entry.rewardClaimed then 1 else 0, mCnt))
		end
		table.sort(discSigParts)
		local zoneDone = 0
		for _, b in ipairs(BiomeConfig) do
			if profile.zoneIndexBonusesClaimed[b.id] then
				zoneDone += 1
			end
		end
		local nextGridSig = indexRightTab .. "|" .. tostring(zoneDone) .. "|" .. table.concat(discSigParts, ",")

		if nextGridSig == indexGridSig and next(indexCardStrokes) ~= nil then
			updateIndexSelectionStrokes()
			renderInspectPanel()
			return
		end
		indexGridSig = nextGridSig
		table.clear(indexCardStrokes)

		for _, ch in ipairs(indexRightTabs:GetChildren()) do ch:Destroy() end
		for _, ch in ipairs(indexScroll:GetChildren()) do
			if not ch:IsA("UIListLayout") and not ch:IsA("UIPadding") then ch:Destroy() end
		end
		for _, ch in ipairs(totalIndexBar:GetChildren()) do
			if not ch:IsA("UICorner") and not ch:IsA("UIStroke") then ch:Destroy() end
		end

		local rtDefs = {
			{ id = "Normal", col1 = Color3.fromRGB(82, 224, 255), col2 = Color3.fromRGB(28, 152, 238) },
			{ id = "Limited", col1 = Color3.fromRGB(255, 224, 72), col2 = Color3.fromRGB(224, 142, 28) },
			{ id = "Mutations", col1 = Color3.fromRGB(255, 96, 212), col2 = Color3.fromRGB(132, 68, 255) },
		}
		for i, rt in ipairs(rtDefs) do
			local b = Instance.new("TextButton")
			b.Size = UDim2.fromOffset(98, 36)
			b.Position = UDim2.fromOffset(0, (i - 1) * 42)
			b.BackgroundColor3 = Color3.new(1, 1, 1)
			b.Text = rt.id
			b.TextColor3 = Color3.new(1, 1, 1)
			b.Font = Enum.Font.FredokaOne
			b.TextScaled = true
			b.Parent = indexRightTabs
			makeCorner(b, 8)
			makeStroke(b, if indexRightTab == rt.id then 3 else 2, if indexRightTab == rt.id then Color3.fromRGB(255, 240, 120) else Color3.fromRGB(14, 15, 18))
			makeTextStroke(b, 2)
			makeGradient(b, rt.col1, rt.col2)
			b.MouseButton1Click:Connect(function()
				indexRightTab = rt.id
				renderIndexModal()
			end)
		end

		headerClaimAllBtn.Text = string.format("CLAIM ALL (%d)", unclaimedRewards)
		headerClaimAllBtn.BackgroundColor3 = if unclaimedRewards > 0 then Color3.fromRGB(84, 226, 56) else Color3.fromRGB(88, 96, 114)

		-- Badge "!" on Normal right tab when claimable index rewards exist
		local normalTab = indexRightTabs:FindFirstChildOfClass("TextButton")
		if normalTab and unclaimedRewards > 0 then
			local dot = makeOutlinedLabel(normalTab, "!", UDim2.fromOffset(20, 20), UDim2.new(1, -14, 0, -6), Color3.new(1, 1, 1), 2)
			dot.BackgroundColor3 = Color3.fromRGB(235, 36, 44)
			dot.BackgroundTransparency = 0
			dot.ZIndex = 5
			makeCorner(dot, 10)
			makeStroke(dot, 2)
		end

		-- Render Each Biome Row Card (Left Zone Illustration Banner + 4-Col Sunburst Grid + Zone Progress Bar)
		for _, biome in ipairs(BiomeConfig) do
			local pool = AnimalConfig.GetByBiome(biome.id)
			local rows = math.max(1, math.ceil(#pool / 4))
			local gridH = rows * 74 + math.max(0, rows - 1) * 5
			local containerH = math.max(158, 10 + gridH + 38)

			local zCard = Instance.new("Frame")
			zCard.Size = UDim2.new(1, 0, 0, containerH)
			zCard.BackgroundColor3 = Color3.fromRGB(36, 41, 54)
			zCard.Parent = indexScroll
			makeCorner(zCard, 9)
			makeStroke(zCard, 2, Color3.fromRGB(14, 16, 22))

			-- Left Vertical Biome Illustration Banner
			local banner = Instance.new("ImageLabel")
			banner.Name = "ZoneBanner"
			banner.Size = UDim2.new(0, 96, 1, -12)
			banner.Position = UDim2.fromOffset(6, 6)
			banner.BackgroundColor3 = biome.groundColor
			banner.Image = biome.bannerAssetId or ""
			banner.ScaleType = Enum.ScaleType.Crop
			banner.ClipsDescendants = true
			banner.Parent = zCard
			makeCorner(banner, 7)
			makeStroke(banner, 2, Color3.fromRGB(12, 14, 18))

			local shadeTop = Instance.new("Frame")
			shadeTop.Size = UDim2.new(1, 0, 0, 48)
			shadeTop.BackgroundColor3 = Color3.fromRGB(10, 12, 18)
			shadeTop.BackgroundTransparency = 0.45
			shadeTop.BorderSizePixel = 0
			shadeTop.ZIndex = 2
			shadeTop.Parent = banner

			local zTitle = makeOutlinedLabel(banner, ZONE_SHORT_NAMES[biome.id] or biome.id, UDim2.new(1, -6, 0, 44), UDim2.fromOffset(3, 3), Color3.new(1, 1, 1), 2.2)
			zTitle.ZIndex = 3

			local maxPill = Instance.new("Frame")
			maxPill.Size = UDim2.new(1, -8, 0, 22)
			maxPill.Position = UDim2.new(0, 4, 1, -26)
			maxPill.BackgroundColor3 = Color3.fromRGB(14, 18, 26)
			maxPill.BackgroundTransparency = 0.22
			maxPill.ZIndex = 3
			maxPill.Parent = banner
			makeCorner(maxPill, 5)
			makeStroke(maxPill, 1.5, GameConfig.RARITY_COLORS[biome.maxRarity] or Color3.new(1, 1, 1))
			local maxLbl = makeOutlinedLabel(maxPill, "Max: " .. biome.maxRarity, UDim2.new(1, -4, 1, -2), UDim2.fromOffset(2, 1), GameConfig.RARITY_COLORS[biome.maxRarity] or Color3.new(1, 1, 1), 1.6)
			maxLbl.ZIndex = 4
			RarityEffects.ApplyTextEffect(maxLbl, biome.maxRarity)

			-- Right Area Top: 4-Column Pet Thumbnail Grid
			local gridBox = Instance.new("Frame")
			gridBox.Size = UDim2.new(1, -114, 0, gridH)
			gridBox.Position = UDim2.fromOffset(108, 6)
			gridBox.BackgroundTransparency = 1
			gridBox.Parent = zCard
			local gl = Instance.new("UIGridLayout")
			gl.CellSize = UDim2.fromOffset(77, 74)
			gl.CellPadding = UDim2.fromOffset(5, 5)
			gl.Parent = gridBox

			local zUnlocked = 0
			for _, spec in ipairs(pool) do
				local entry = profile.discoveredIndex[spec.id]
				local isDisc = entry ~= nil
				if isDisc then zUnlocked += 1 end

				local btn = Instance.new("TextButton")
				btn.BackgroundTransparency = 1
				btn.Text = ""
				btn.Parent = gridBox

				local mutShow: Types.AnimalMutation = "None"
				if isDisc and indexRightTab == "Mutations" then
					for mKey, found in pairs(entry.mutationsFound) do
						if found and mKey ~= "None" then mutShow = mKey :: Types.AnimalMutation break end
					end
				end

				local cardFrame = Instance.new("Frame")
				cardFrame.Size = UDim2.fromScale(1, 1)
				cardFrame.ZIndex = 1
				cardFrame.Parent = btn
				makeCorner(cardFrame, 8)
				local isSel = (spec.id == selectedIndexSpeciesId)
				local cSt = makeStroke(cardFrame, if isSel then 3 else 2, if isSel then Color3.new(1, 1, 1) else Color3.fromRGB(14, 16, 20))
				indexCardStrokes[spec.id] = cSt
				RarityEffects.ApplyThumbnailBackdrop(cardFrame, spec.rarity, isDisc, mutShow)

				local vpHolder = Instance.new("Frame")
				vpHolder.Size = UDim2.new(1, -4, 1, -18)
				vpHolder.Position = UDim2.fromOffset(2, 16)
				vpHolder.BackgroundTransparency = 1
				vpHolder.ZIndex = 3
				vpHolder.Parent = cardFrame
				setViewportThumbnail(vpHolder, function()
					local m = AnimalVisualBuilder.BuildAnimalModel(spec.id, 1.0, mutShow, true)
					if not isDisc then
						for _, d in ipairs(m:GetDescendants()) do
							if d:IsA("BasePart") then
								d.Color = Color3.fromRGB(14, 16, 22)
								d.Material = Enum.Material.SmoothPlastic
							end
						end
					end
					return m
				end)

				local nameLbl = makeOutlinedLabel(cardFrame, if isDisc then spec.name else "???", UDim2.new(1, -4, 0, 18), UDim2.fromOffset(2, 2), Color3.new(1, 1, 1), 1.8)
				nameLbl.ZIndex = 4
				if isDisc and GameConfig.IsCosmicOrAbove(spec.rarity) then
					RarityEffects.ApplyTextEffect(nameLbl, spec.rarity)
				end

				if isDisc and not entry.rewardClaimed then
					local exDot = makeOutlinedLabel(cardFrame, "!", UDim2.fromOffset(18, 18), UDim2.new(1, -20, 1, -20), Color3.new(1, 1, 1), 1.8)
					exDot.BackgroundColor3 = Color3.fromRGB(235, 36, 44)
					exDot.BackgroundTransparency = 0
					exDot.ZIndex = 5
					makeCorner(exDot, 9)
					makeStroke(exDot, 1.8, Color3.fromRGB(14, 16, 22))
				end

				btn.MouseButton1Click:Connect(function()
					playClickSFX()
					selectedIndexSpeciesId = spec.id
					updateIndexSelectionStrokes()
					renderInspectPanel()
				end)
			end

			-- Right Area Bottom: Green Zone Progress Bar + Blue Completion Pill
			local pTrack = Instance.new("Frame")
			pTrack.Size = UDim2.new(1, -206, 0, 26)
			pTrack.Position = UDim2.new(0, 108, 1, -32)
			pTrack.BackgroundColor3 = Color3.fromRGB(48, 56, 68)
			pTrack.Parent = zCard
			makeCorner(pTrack, 6)
			makeStroke(pTrack, 2, Color3.fromRGB(14, 16, 22))

			local pFill = Instance.new("Frame")
			pFill.Size = UDim2.fromScale(math.clamp(zUnlocked / math.max(1, #pool), 0, 1), 1)
			pFill.BackgroundColor3 = Color3.fromRGB(92, 242, 62)
			pFill.BorderSizePixel = 0
			pFill.Parent = pTrack
			makeCorner(pFill, 6)
			makeGradient(pFill, Color3.fromRGB(132, 255, 84), Color3.fromRGB(58, 198, 34), 90)

			makeOutlinedLabel(pTrack, string.format("%d/%d", zUnlocked, #pool), UDim2.fromScale(1, 1), UDim2.new(), Color3.new(1, 1, 1), 2.1)

			local zClaimed = profile.zoneIndexBonusesClaimed[biome.id] == true
			local zRewBox = Instance.new("Frame")
			zRewBox.Size = UDim2.fromOffset(88, 26)
			zRewBox.Position = UDim2.new(1, -94, 1, -32)
			zRewBox.BackgroundColor3 = if zClaimed then Color3.fromRGB(78, 222, 52) else Color3.fromRGB(52, 162, 242)
			zRewBox.Parent = zCard
			makeCorner(zRewBox, 6)
			makeStroke(zRewBox, 2, Color3.fromRGB(14, 16, 22))
			makeOutlinedLabel(zRewBox, string.format("ALL %d: %s", #pool, ZONE_REWARD_TAGS[biome.id] or "🎁"), UDim2.fromScale(0.94, 0.9), UDim2.fromScale(0.03, 0.05), Color3.new(1, 1, 1), 1.5)
		end

		-- Bottom Overall Index Discovery Progress Bar (X / Total)
		local totIcon = Instance.new("ImageLabel")
		totIcon.Size = UDim2.fromOffset(28, 28)
		totIcon.Position = UDim2.fromOffset(6, 5)
		totIcon.BackgroundTransparency = 1
		totIcon.ScaleType = Enum.ScaleType.Fit
		totIcon.Image = RewardConfig.ICONS.Index
		totIcon.Parent = totalIndexBar

		local totTrack = Instance.new("Frame")
		totTrack.Size = UDim2.new(1, -46, 0, 24)
		totTrack.Position = UDim2.fromOffset(40, 7)
		totTrack.BackgroundColor3 = Color3.fromRGB(36, 42, 54)
		totTrack.Parent = totalIndexBar
		makeCorner(totTrack, 6)
		makeStroke(totTrack, 1.8, Color3.fromRGB(12, 14, 18))

		local totFill = Instance.new("Frame")
		totFill.Size = UDim2.fromScale(math.clamp(totalUnlocked / math.max(1, #AnimalConfig.ALL), 0, 1), 1)
		totFill.BackgroundColor3 = Color3.fromRGB(88, 238, 58)
		totFill.BorderSizePixel = 0
		totFill.Parent = totTrack
		makeCorner(totFill, 6)
		makeGradient(totFill, Color3.fromRGB(124, 255, 82), Color3.fromRGB(48, 188, 34), 90)

		local tick75 = Instance.new("Frame")
		tick75.Size = UDim2.new(0, 2, 1, 0)
		tick75.Position = UDim2.fromScale(0.75, 0)
		tick75.BackgroundColor3 = Color3.new(1, 1, 1)
		tick75.BorderSizePixel = 0
		tick75.ZIndex = 3
		tick75.Parent = totTrack

		local totLbl = makeOutlinedLabel(totTrack, string.format("Total Index Discovered: %d / %d", totalUnlocked, #AnimalConfig.ALL), UDim2.fromScale(1, 1), UDim2.new(), Color3.new(1, 1, 1), 2.0)
		totLbl.ZIndex = 4

		renderInspectPanel()
	end
end

-- C. CLEAN TRANSLUCENT FROSTED BACKPACK & DRAG-AND-DROP INVENTORY (Image 1 Style)
local invWindow = Instance.new("Frame")
invWindow.Name = "InventoryModal"
invWindow.AnchorPoint = Vector2.new(0.5, 0.5)
invWindow.Size = UDim2.fromOffset(664, 300)
invWindow.Position = UDim2.fromScale(0.5, 0.5)
invWindow.BackgroundColor3 = Color3.fromRGB(14, 16, 20)
invWindow.BackgroundTransparency = 0.22
invWindow.Visible = false
invWindow.Parent = gui
makeCorner(invWindow, 10)
do
	local invSt = makeStroke(invWindow, 1.8, Color3.new(1, 1, 1))
	invSt.Transparency = 0.80
end
invWindowRef = invWindow

local sellToggleBtn = Instance.new("TextButton")
sellToggleBtn.Size = UDim2.fromOffset(96, 36)
sellToggleBtn.Position = UDim2.fromOffset(0, -44)
sellToggleBtn.BackgroundColor3 = Color3.fromRGB(204, 42, 54)
sellToggleBtn.Text = "Sell"
sellToggleBtn.TextColor3 = Color3.new(1, 1, 1)
sellToggleBtn.Font = Enum.Font.FredokaOne
sellToggleBtn.TextSize = 17
sellToggleBtn.Parent = invWindow
makeCorner(sellToggleBtn, 8)
makeStroke(sellToggleBtn, 2.2)
makeTextStroke(sellToggleBtn, 2)

local invLeftTabs = Instance.new("Frame")
invLeftTabs.Size = UDim2.fromOffset(58, 260)
invLeftTabs.Position = UDim2.fromOffset(-66, 8)
invLeftTabs.BackgroundTransparency = 1
invLeftTabs.Parent = invWindow

local invTitleLbl = makeOutlinedLabel(invWindow, "All Pets", UDim2.fromOffset(220, 28), UDim2.fromOffset(16, 8), Color3.new(1, 1, 1), 2.2)
invTitleLbl.TextXAlignment = Enum.TextXAlignment.Left
invTitleLbl.TextScaled = false
invTitleLbl.TextSize = 20

local searchBox = Instance.new("TextBox")
searchBox.Size = UDim2.fromOffset(204, 30)
searchBox.Position = UDim2.new(1, -252, 0, 7)
searchBox.BackgroundColor3 = Color3.fromRGB(30, 36, 48)
searchBox.BackgroundTransparency = 0.15
searchBox.PlaceholderText = "Search..."
searchBox.PlaceholderColor3 = Color3.fromRGB(165, 178, 198)
searchBox.Text = ""
searchBox.TextXAlignment = Enum.TextXAlignment.Left
searchBox.TextColor3 = Color3.new(1, 1, 1)
searchBox.Font = Enum.Font.GothamBold
searchBox.TextSize = 14
searchBox.Parent = invWindow
makeCorner(searchBox, 7)
do
	local sbPad = Instance.new("UIPadding")
	sbPad.PaddingLeft = UDim.new(0, 10)
	sbPad.PaddingRight = UDim.new(0, 10)
	sbPad.Parent = searchBox
	local sbSt = makeStroke(searchBox, 1.4, Color3.fromRGB(82, 96, 124))
	sbSt.Transparency = 0.25
end

local invCloseBtn = Instance.new("TextButton")
invCloseBtn.Name = "BackpackCloseButton"
invCloseBtn.Size = UDim2.fromOffset(30, 30)
invCloseBtn.Position = UDim2.new(1, -38, 0, 7)
invCloseBtn.BackgroundColor3 = Color3.fromRGB(204, 42, 54)
invCloseBtn.BackgroundTransparency = 0.05
invCloseBtn.Text = "X"
invCloseBtn.TextColor3 = Color3.new(1, 1, 1)
invCloseBtn.Font = Enum.Font.FredokaOne
invCloseBtn.TextSize = 17
invCloseBtn.ZIndex = 12
invCloseBtn.Parent = invWindow
makeCorner(invCloseBtn, 8)
makeStroke(invCloseBtn, 2.0)
makeTextStroke(invCloseBtn, 1.8)
invCloseBtn.MouseButton1Click:Connect(function()
	playClickSFX()
	openModal(nil)
end)

local invScroll = Instance.new("ScrollingFrame")
invScroll.Size = UDim2.new(1, -20, 1, -50)
invScroll.Position = UDim2.fromOffset(10, 42)
invScroll.BackgroundTransparency = 1
invScroll.ScrollBarThickness = 6
invScroll.ScrollBarImageColor3 = Color3.fromRGB(210, 218, 232)
invScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
invScroll.CanvasSize = UDim2.fromScale(0, 0)
invScroll.Parent = invWindow
invScrollRef = invScroll
local invGrid = Instance.new("UIGridLayout")
invGrid.CellSize = UDim2.fromOffset(96, 94)
invGrid.CellPadding = UDim2.fromOffset(8, 8)
invGrid.Parent = invScroll
local invPad = Instance.new("UIPadding")
invPad.PaddingTop = UDim.new(0, 4)
invPad.PaddingLeft = UDim.new(0, 4)
invPad.Parent = invScroll

local invTabRefs: { [string]: { btn: TextButton, st: UIStroke } } = {}
local invGearListSig = ""
local invGearCards: { { id: string, btn: TextButton, stroke: UIStroke, accent: Color3 } } = {}

do
	local petCardPool: {
		[string]: {
			card: TextButton,
			cSt: UIStroke,
			lockBtn: TextButton,
			lockStroke: UIStroke,
			kgLbl: TextLabel,
			animal: Types.AnimalInstance,
			sig: string,
		}
	} = {}

	local function detachPooledPetCards()
		for _, rec in pairs(petCardPool) do
			rec.card.Parent = nil
		end
	end

	leftUI.clearInvPool = function()
		for _, rec in pairs(petCardPool) do
			if rec.card then
				rec.card:Destroy()
			end
		end
		table.clear(petCardPool)
	end

	renderInventoryModalRef = function()
		local catTabs = {
			{ id = "Pets", icon = "🐾", label = "Pets" },
			{ id = "Crates", icon = "🥚", label = "Crates" },
			{ id = "Mounts", icon = "🏇", label = "Mounted" },
			{ id = "Gear", icon = "🤠", label = "Lassos" },
		}
		if next(invTabRefs) == nil then
			for i, ct in ipairs(catTabs) do
				local b = Instance.new("TextButton")
				b.Size = UDim2.fromOffset(56, 56)
				b.Position = UDim2.fromOffset(0, (i - 1) * 62)
				b.BackgroundColor3 = Color3.fromRGB(14, 16, 20)
				b.Text = ""
				b.Parent = invLeftTabs
				makeCorner(b, 8)
				local tabSt = makeStroke(b, 1.4, Color3.fromRGB(0, 0, 0))
				makeOutlinedLabel(b, ct.icon, UDim2.fromScale(1, 0.58), UDim2.fromScale(0, 0.06), Color3.new(1, 1, 1), 1.4)
				makeOutlinedLabel(b, ct.label, UDim2.fromScale(0.94, 0.30), UDim2.fromScale(0.03, 0.66), Color3.new(1, 1, 1), 1.6)
				b.MouseButton1Click:Connect(function()
					playClickSFX()
					invLeftTab = ct.id
					invGearListSig = ""
					if renderInventoryModalRef then
						renderInventoryModalRef()
					end
				end)
				invTabRefs[ct.id] = { btn = b, st = tabSt }
			end
		end
		for _, ct in ipairs(catTabs) do
			local ref = invTabRefs[ct.id]
			if ref then
				local isAct = (invLeftTab == ct.id)
				ref.btn.BackgroundTransparency = if isAct then 0.14 else 0.30
				ref.st.Thickness = if isAct then 2.5 else 1.4
				ref.st.Color = if isAct then Color3.new(1, 1, 1) else Color3.fromRGB(0, 0, 0)
				ref.st.Transparency = if isAct then 0 else 0.45
			end
		end

		local canReuseGearGrid = (invLeftTab == "Mounts" or invLeftTab == "Gear") and profile ~= nil
		local isPetsTab = (invLeftTab == "Pets") and profile ~= nil
		if not canReuseGearGrid then
			invGearListSig = ""
			table.clear(invGearCards)
			detachPooledPetCards()
			for _, ch in ipairs(invScroll:GetChildren()) do
				if not ch:IsA("UIGridLayout") and not ch:IsA("UIPadding") then ch:Destroy() end
			end
		else
			detachPooledPetCards()
		end

		sellToggleBtn.Visible = (invLeftTab == "Pets")
		sellToggleBtn.Text = if sellModeActive then "SELL: ON" else "Sell"
		sellToggleBtn.BackgroundColor3 = if sellModeActive then Color3.fromRGB(255, 62, 62) else Color3.fromRGB(212, 36, 36)

		invGrid.CellSize = if (invLeftTab == "Mounts" or invLeftTab == "Gear") then UDim2.fromOffset(132, 134) else UDim2.fromOffset(96, 94)

		if not profile then return end

		if isPetsTab then
			local count = 0
			local q = string.lower(invSearchQuery)
			local sortedPets: { { uid: string, animal: Types.AnimalInstance, name: string, income: number } } = {}
			for uid, animal in pairs(profile.inventoryAnimals) do
				count += 1
				local spec = AnimalConfig.GetById(animal.speciesId)
				local nameStr = spec and spec.name or animal.speciesId
				if q == "" or string.find(string.lower(nameStr), q, 1, true) then
					table.insert(sortedPets, {
						uid = uid,
						animal = animal,
						name = nameStr,
						income = AnimalConfig.ComputeIncomePerSec(animal),
					})
				end
			end
			-- Clean up pool entries for removed pets
			for uid, rec in pairs(petCardPool) do
				if not profile.inventoryAnimals[uid] then
					rec.card:Destroy()
					petCardPool[uid] = nil
				else
					rec.card.Visible = false
				end
			end
			table.sort(sortedPets, function(a, b) return a.income > b.income end)

			local activeMountUid = tostring(localPlayer:GetAttribute("MountedAnimalUid") or "")
			for orderIdx, item in ipairs(sortedPets) do
				local uid = item.uid
				local animal = item.animal
				local nameStr = item.name
				local isPinned = isItemPinnedInHotbar(uid) ~= nil
				local isMounted = (activeMountUid == uid)
				local isLocked = (animal.locked == true)
				local cardSig = string.format("%s|%s", animal.speciesId, animal.mutation)

				local rec = petCardPool[uid]
				if rec and rec.sig == cardSig then
					rec.animal = animal
					rec.card.LayoutOrder = orderIdx
					rec.card.Visible = true
					rec.card.Parent = invScroll
					rec.cSt.Thickness = if isMounted or isPinned then 2.2 else 1.4
					rec.cSt.Color = if isMounted then Color3.fromRGB(84, 255, 132) elseif isPinned then Color3.new(1, 1, 1) else Color3.fromRGB(48, 58, 80)
					rec.cSt.Transparency = if isMounted or isPinned then 0 else 0.15
					rec.lockBtn.BackgroundColor3 = if isLocked then Color3.fromRGB(220, 48, 48) else Color3.fromRGB(28, 34, 48)
					rec.lockBtn.BackgroundTransparency = if isLocked then 0.12 else 0.50
					rec.lockBtn.Text = if isLocked then "🔒" else "🔓"
					rec.lockStroke.Color = if isLocked then Color3.fromRGB(255, 120, 120) else Color3.fromRGB(72, 84, 110)
					rec.lockStroke.Transparency = if isLocked then 0.1 else 0.4
					rec.kgLbl.Text = string.format("%s KG", FormatUtil.Number(math.floor(animal.weightKg + 0.5)))
				else
					if rec then
						rec.card:Destroy()
					end
					local card = Instance.new("TextButton")
					card.BackgroundColor3 = Color3.fromRGB(24, 30, 42)
					card.BackgroundTransparency = 0.10
					card.Text = ""
					card.AutoButtonColor = false
					card.LayoutOrder = orderIdx
					card.Parent = invScroll
					makeCorner(card, 8)
					local cSt = makeStroke(card, if isMounted or isPinned then 2.2 else 1.4, if isMounted then Color3.fromRGB(84, 255, 132) elseif isPinned then Color3.new(1, 1, 1) else Color3.fromRGB(48, 58, 80))
					cSt.Transparency = if isMounted or isPinned then 0 else 0.15

					local vpBox = Instance.new("Frame")
					vpBox.Size = UDim2.new(1, -12, 0, 50)
					vpBox.Position = UDim2.fromOffset(6, 4)
					vpBox.BackgroundTransparency = 1
					vpBox.Parent = card
					local builderFn = function()
						return AnimalVisualBuilder.BuildAnimalModel(animal.speciesId, 1.0, animal.mutation, true)
					end
					setViewportThumbnail(vpBox, builderFn)

					local petNameLbl = makeOutlinedLabel(card, nameStr, UDim2.new(1, -8, 0, 17), UDim2.new(0, 4, 1, -36), Color3.new(1, 1, 1), 1.6)
					petNameLbl.TextScaled = false
					petNameLbl.TextSize = 12
					petNameLbl.Font = Enum.Font.GothamBold
					petNameLbl.TextTruncate = Enum.TextTruncate.AtEnd

					local petKgLbl = makeOutlinedLabel(card, string.format("%s KG", FormatUtil.Number(math.floor(animal.weightKg + 0.5))), UDim2.new(1, -8, 0, 15), UDim2.new(0, 4, 1, -18), Color3.fromRGB(165, 185, 212), 1.4)
					petKgLbl.TextScaled = false
					petKgLbl.TextSize = 11
					petKgLbl.Font = Enum.Font.GothamBold

					local lockBtn = Instance.new("TextButton")
					lockBtn.Name = "PetLockBtn"
					lockBtn.Size = UDim2.fromOffset(24, 24)
					lockBtn.Position = UDim2.fromOffset(4, 4)
					lockBtn.ZIndex = 12
					lockBtn.AutoButtonColor = true
					lockBtn.BackgroundColor3 = if isLocked then Color3.fromRGB(220, 48, 48) else Color3.fromRGB(28, 34, 48)
					lockBtn.BackgroundTransparency = if isLocked then 0.12 else 0.50
					lockBtn.Text = if isLocked then "🔒" else "🔓"
					lockBtn.TextSize = 13
					lockBtn.Parent = card
					makeCorner(lockBtn, 6)
					local lockStroke = makeStroke(lockBtn, 1.5, if isLocked then Color3.fromRGB(255, 120, 120) else Color3.fromRGB(72, 84, 110))
					lockStroke.Transparency = if isLocked then 0.1 else 0.4

					local entryRec = {
						card = card,
						cSt = cSt,
						lockBtn = lockBtn,
						lockStroke = lockStroke,
						kgLbl = petKgLbl,
						animal = animal,
						sig = cardSig,
					}
					petCardPool[uid] = entryRec

					lockBtn.InputBegan:Connect(function(inp)
						if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
							activeDragPress = nil
						end
					end)
					lockBtn.MouseButton1Click:Connect(function()
						activeDragPress = nil
						entryRec.animal.locked = not entryRec.animal.locked
						Remotes.Get("ToggleLockAnimal"):FireServer(uid)
						if renderInventoryModalRef then
							renderInventoryModalRef()
						end
					end)

					attachDragAndDrop(card, {
						kind = "Pet",
						uid = uid,
						fromSlot = nil,
						label = nameStr,
						builder = builderFn,
						onClick = function()
							if sellModeActive then
								Remotes.Get("SellAnimal"):FireServer(uid)
							else
								assignOrSelectItemInHotbar("Pet", uid)
							end
						end,
					})
				end
			end
			invTitleLbl.Text = if sellModeActive then "Click Pet to Sell" else string.format("All Pets (%d/%d)", count, GameConfig.PEN.MAX_INVENTORY_FREE)
		elseif invLeftTab == "Crates" then
		local q = string.lower(invSearchQuery)
		local cnt = 0
		if type(profile.crateInventory) == "table" then
			for uid, crate in pairs(profile.crateInventory) do
				local sp = AnimalConfig.GetById(crate.speciesId)
				local varIdx = if sp then ((sp.indexNumber % 3) + 1) else 1
				local cTitle = AnimalVisualBuilder.GetCrateVariantInfo(crate.biomeId, crate.rarity, varIdx)
				if q == "" or string.find(string.lower(cTitle .. " " .. crate.rarity), q, 1, true) then
					cnt += 1
					local isPinned = isItemPinnedInHotbar(uid) ~= nil
					local rarCol = GameConfig.RARITY_COLORS[crate.rarity] or Color3.new(1, 1, 1)

					local card = Instance.new("TextButton")
					card.BackgroundColor3 = Color3.fromRGB(24, 30, 42)
					card.BackgroundTransparency = 0.10
					card.Text = ""
					card.AutoButtonColor = false
					card.Parent = invScroll
					makeCorner(card, 8)
					local cSt = makeStroke(card, if isPinned then 2.2 else 1.5, if isPinned then Color3.new(1, 1, 1) else rarCol)
					cSt.Transparency = if isPinned then 0 else 0.2

					local vpBox = Instance.new("Frame")
					vpBox.Size = UDim2.new(1, -12, 0, 50)
					vpBox.Position = UDim2.fromOffset(6, 4)
					vpBox.BackgroundTransparency = 1
					vpBox.Parent = card
					local crRef = crate
					local builderFn = function()
						return AnimalVisualBuilder.BuildCrateModel(crRef.rarity, crRef.biomeId, 1.0, {
							isBuried = false, canCollide = false, showBeacon = false, variant = varIdx,
						})
					end
					setViewportThumbnail(vpBox, builderFn)
					local mergePrefix = if crate.originSource == "Merge" then "⚡ " else ""
					local crTitleLbl = makeOutlinedLabel(card, mergePrefix .. cTitle, UDim2.new(1, -8, 0, 17), UDim2.new(0, 4, 1, -36), if crate.originSource == "Merge" then Color3.fromRGB(118, 240, 255) else Color3.new(1, 1, 1), 1.6)
					crTitleLbl.TextScaled = false
					crTitleLbl.TextSize = 12
					crTitleLbl.Font = Enum.Font.GothamBold
					crTitleLbl.TextTruncate = Enum.TextTruncate.AtEnd

					local crRarLbl = makeOutlinedLabel(card, crate.rarity, UDim2.new(1, -8, 0, 15), UDim2.new(0, 4, 1, -18), rarCol, 1.5)
					crRarLbl.TextScaled = false
					crRarLbl.TextSize = 11
					crRarLbl.Font = Enum.Font.GothamBold

					attachDragAndDrop(card, {
						kind = "Crate",
						uid = uid,
						fromSlot = nil,
						label = cTitle,
						builder = builderFn,
						onClick = function()
							assignOrSelectItemInHotbar("Crate", uid)
							openModal(nil)
							localPlayer:SetAttribute("ClientToastSeq", (tonumber(localPlayer:GetAttribute("ClientToastSeq")) or 0) + 1)
							localPlayer:SetAttribute("ClientToastText", "Click an open spot inside your Pen to place Crate!")
						end,
					})
				end
			end
		end
		invTitleLbl.Text = string.format("Crates (%d)", cnt)

	elseif invLeftTab == "Mounts" then
		invTitleLbl.Text = "Owned Mounts"
		local activeMountUid = tostring(localPlayer:GetAttribute("MountedAnimalUid") or "")
		local q = string.lower(invSearchQuery)
		local ownedIds: { string } = {}
		local ownedList: { Types.VehicleDefinition } = {}
		for _, v in ipairs(VehicleConfig) do
			if profile.ownedVehicles[v.id] == true and (q == "" or string.find(string.lower(v.name), q, 1, true)) then
				table.insert(ownedIds, v.id)
				table.insert(ownedList, v)
			end
		end
		local listSig = "Mounts|" .. activeMountUid .. "|" .. table.concat(ownedIds, ",")
		if listSig == invGearListSig and #invGearCards > 0 then
			for _, rec in ipairs(invGearCards) do
				local eq = profile.equippedVehicle == rec.id
				rec.btn.Text = if eq then "EQUIPPED" else "EQUIP"
				rec.btn.BackgroundColor3 = if eq then Color3.fromRGB(76, 178, 86) else Color3.fromRGB(48, 138, 224)
				rec.stroke.Thickness = if eq then 2.4 else 1.5
				rec.stroke.Color = if eq then Color3.new(1, 1, 1) else rec.accent
			end
			return
		end

		invGearListSig = listSig
		table.clear(invGearCards)
		for _, ch in ipairs(invScroll:GetChildren()) do
			if not ch:IsA("UIGridLayout") and not ch:IsA("UIPadding") then ch:Destroy() end
		end

		if activeMountUid ~= "" then
			local disBtn = Instance.new("TextButton")
			disBtn.BackgroundColor3 = Color3.fromRGB(168, 52, 42)
			disBtn.BackgroundTransparency = 0.15
			disBtn.Text = "🐎 Dismount\n" .. tostring(localPlayer:GetAttribute("MountedAnimalId") or "Pet")
			disBtn.TextColor3 = Color3.new(1, 1, 1)
			disBtn.Font = Enum.Font.FredokaOne
			disBtn.TextScaled = true
			disBtn.Parent = invScroll
			makeCorner(disBtn, 8)
			makeStroke(disBtn, 1.8)
			makeTextStroke(disBtn, 1.8)
			disBtn.MouseButton1Click:Connect(function()
				playClickSFX()
				Remotes.Get("MountAnimal"):FireServer("")
			end)
		end

		for _, v in ipairs(ownedList) do
			local eq = profile.equippedVehicle == v.id
			local vRef = v
			local card = Instance.new("Frame")
			card.BackgroundColor3 = Color3.fromRGB(24, 28, 34)
			card.BackgroundTransparency = 0.22
			card.Parent = invScroll
			makeCorner(card, 8)
			local cSt = makeStroke(card, if eq then 2.4 else 1.5, if eq then Color3.new(1, 1, 1) else v.primaryColor)

			local vpBox = Instance.new("Frame")
			vpBox.Size = UDim2.new(1, -16, 0, 56)
			vpBox.Position = UDim2.fromOffset(8, 4)
			vpBox.BackgroundTransparency = 1
			vpBox.Parent = card
			setViewportThumbnail(vpBox, function()
				return AnimalVisualBuilder.BuildVehicleModel(vRef, 1.0)
			end)

			local mNameLbl = makeOutlinedLabel(card, v.name, UDim2.new(1, -8, 0, 17), UDim2.new(0, 4, 0, 62), Color3.new(1, 1, 1), 1.5)
			mNameLbl.TextScaled = false
			mNameLbl.TextSize = 12
			mNameLbl.Font = Enum.Font.GothamBold
			mNameLbl.TextTruncate = Enum.TextTruncate.AtEnd

			local mStatLbl = makeOutlinedLabel(card, string.format("x%s Spd | %d Tow", FormatUtil.Number(v.speedMultiplier), v.towCapacity), UDim2.new(1, -8, 0, 15), UDim2.new(0, 4, 0, 80), v.primaryColor:Lerp(Color3.new(1, 1, 1), 0.35), 1.4)
			mStatLbl.TextScaled = false
			mStatLbl.TextSize = 11
			mStatLbl.Font = Enum.Font.GothamBold

			local eqBtn = Instance.new("TextButton")
			eqBtn.Size = UDim2.new(1, -14, 0, 26)
			eqBtn.Position = UDim2.new(0, 7, 1, -32)
			eqBtn.BackgroundColor3 = if eq then Color3.fromRGB(22, 163, 74) else Color3.fromRGB(37, 99, 235)
			eqBtn.Text = if eq then "EQUIPPED" else "EQUIP"
			eqBtn.TextColor3 = Color3.new(1, 1, 1)
			eqBtn.Font = Enum.Font.FredokaOne
			eqBtn.TextSize = 13
			eqBtn.Parent = card
			makeCorner(eqBtn, 6)
			makeStroke(eqBtn, 1.6)
			makeTextStroke(eqBtn, 1.5)
			eqBtn.MouseButton1Click:Connect(function()
				playClickSFX()
				if profile and profile.equippedVehicle ~= vRef.id then
					Remotes.Get("EquipVehicle"):FireServer(vRef.id)
				end
			end)
			table.insert(invGearCards, { id = v.id, btn = eqBtn, stroke = cSt, accent = v.primaryColor })
		end

	elseif invLeftTab == "Gear" then
		invTitleLbl.Text = "Owned Lassos"
		local q = string.lower(invSearchQuery)
		local ownedIds: { string } = {}
		local ownedList: { Types.LassoDefinition } = {}
		for _, l in ipairs(LassoConfig) do
			if profile.ownedLassos[l.id] == true and (q == "" or string.find(string.lower(l.name), q, 1, true)) then
				table.insert(ownedIds, l.id)
				table.insert(ownedList, l)
			end
		end
		local listSig = "Gear|" .. table.concat(ownedIds, ",")
		if listSig == invGearListSig and #invGearCards > 0 then
			for _, rec in ipairs(invGearCards) do
				local eq = profile.equippedLasso == rec.id
				rec.btn.Text = if eq then "EQUIPPED" else "EQUIP"
				rec.btn.BackgroundColor3 = if eq then Color3.fromRGB(76, 178, 86) else Color3.fromRGB(48, 138, 224)
				rec.stroke.Thickness = if eq then 2.4 else 1.5
				rec.stroke.Color = if eq then Color3.new(1, 1, 1) else rec.accent
			end
			return
		end

		invGearListSig = listSig
		table.clear(invGearCards)
		for _, ch in ipairs(invScroll:GetChildren()) do
			if not ch:IsA("UIGridLayout") and not ch:IsA("UIPadding") then ch:Destroy() end
		end

		for _, l in ipairs(ownedList) do
			local eq = profile.equippedLasso == l.id
			local lRef = l
			local card = Instance.new("Frame")
			card.BackgroundColor3 = Color3.fromRGB(24, 28, 34)
			card.BackgroundTransparency = 0.22
			card.Parent = invScroll
			makeCorner(card, 8)
			local cSt = makeStroke(card, if eq then 2.4 else 1.5, if eq then Color3.new(1, 1, 1) else l.beamColor)

			local vpBox = Instance.new("Frame")
			vpBox.Size = UDim2.new(1, -16, 0, 56)
			vpBox.Position = UDim2.fromOffset(8, 4)
			vpBox.BackgroundTransparency = 1
			vpBox.Parent = card
			setViewportThumbnail(vpBox, function()
				return AnimalVisualBuilder.BuildLassoModel(lRef.beamColor, 1.2)
			end)

			local lNameLbl = makeOutlinedLabel(card, l.name, UDim2.new(1, -8, 0, 17), UDim2.new(0, 4, 0, 62), Color3.new(1, 1, 1), 1.5)
			lNameLbl.TextScaled = false
			lNameLbl.TextSize = 12
			lNameLbl.Font = Enum.Font.GothamBold
			lNameLbl.TextTruncate = Enum.TextTruncate.AtEnd

			local lStatLbl = makeOutlinedLabel(card, string.format("⚡ %s | %dm", FormatUtil.Number(l.pullPower), l.maxRange), UDim2.new(1, -8, 0, 15), UDim2.new(0, 4, 0, 80), l.beamColor:Lerp(Color3.new(1, 1, 1), 0.3), 1.4)
			lStatLbl.TextScaled = false
			lStatLbl.TextSize = 11
			lStatLbl.Font = Enum.Font.GothamBold

			local eqBtn = Instance.new("TextButton")
			eqBtn.Size = UDim2.new(1, -14, 0, 26)
			eqBtn.Position = UDim2.new(0, 7, 1, -32)
			eqBtn.BackgroundColor3 = if eq then Color3.fromRGB(22, 163, 74) else Color3.fromRGB(37, 99, 235)
			eqBtn.Text = if eq then "EQUIPPED" else "EQUIP"
			eqBtn.TextColor3 = Color3.new(1, 1, 1)
			eqBtn.Font = Enum.Font.FredokaOne
			eqBtn.TextSize = 13
			eqBtn.Parent = card
			makeCorner(eqBtn, 6)
			makeStroke(eqBtn, 1.6)
			makeTextStroke(eqBtn, 1.5)
			eqBtn.MouseButton1Click:Connect(function()
				playClickSFX()
				if profile and profile.equippedLasso ~= lRef.id then
					Remotes.Get("EquipLasso"):FireServer(lRef.id)
				end
			end)
			table.insert(invGearCards, { id = l.id, btn = eqBtn, stroke = cSt, accent = l.beamColor })
		end
	end
	end
end

sellToggleBtn.MouseButton1Click:Connect(function()
	sellModeActive = not sellModeActive
	if renderInventoryModalRef then
		renderInventoryModalRef()
	end
end)
searchBox:GetPropertyChangedSignal("Text"):Connect(function()
	invSearchQuery = searchBox.Text
	if currentModal == "Inventory" and renderInventoryModalRef then
		renderInventoryModalRef()
	end
end)

-- D. SETTINGS MODAL (Screenshot 10 — Silver Header + Sliders + Switches + Graphics Quality)
local settingsWindow = Instance.new("Frame")
settingsWindow.Name = "SettingsModal"
settingsWindow.AnchorPoint = Vector2.new(0.5, 0.5)
settingsWindow.Size = UDim2.fromOffset(540, 425)
settingsWindow.Position = UDim2.fromScale(0.5, 0.5)
settingsWindow.BackgroundColor3 = Color3.fromRGB(36, 38, 44)
settingsWindow.Visible = false
settingsWindow.Parent = gui
makeCorner(settingsWindow, 12)
makeStroke(settingsWindow, 3)

makeWindowHeader(settingsWindow, "Settings", Color3.fromRGB(236, 240, 246), Color3.fromRGB(132, 138, 152), function()
	playClickSFX()
	openModal(nil)
end)

local settingsBody = Instance.new("ScrollingFrame")
settingsBody.Name = "SettingsScroll"
settingsBody.Size = UDim2.new(1, -24, 1, -64)
settingsBody.Position = UDim2.fromOffset(12, 54)
settingsBody.BackgroundColor3 = Color3.fromRGB(24, 26, 30)
settingsBody.BorderSizePixel = 0
settingsBody.ScrollBarThickness = 8
settingsBody.ScrollBarImageColor3 = Color3.fromRGB(190, 196, 210)
settingsBody.ScrollingDirection = Enum.ScrollingDirection.Y
settingsBody.CanvasSize = UDim2.fromOffset(0, 0)
settingsBody.AutomaticCanvasSize = Enum.AutomaticSize.Y
settingsBody.ClipsDescendants = true
settingsBody.Parent = settingsWindow
makeCorner(settingsBody, 8)
local sbLayout = Instance.new("UIListLayout")
sbLayout.Padding = UDim.new(0, 8)
sbLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
sbLayout.SortOrder = Enum.SortOrder.LayoutOrder
sbLayout.Parent = settingsBody
local sbPad = Instance.new("UIPadding")
sbPad.PaddingTop = UDim.new(0, 8)
sbPad.PaddingBottom = UDim.new(0, 12)
sbPad.Parent = settingsBody

local function renderSettingsModal()
	for _, ch in ipairs(settingsBody:GetChildren()) do
		if not ch:IsA("UIListLayout") and not ch:IsA("UIPadding") then ch:Destroy() end
	end
	if not profile then return end
	local s = profile.settings

	local function addSliderRow(titleStr: string, subStr: string, currentVal: number, onCommit: (number) -> ())
		local row = Instance.new("Frame")
		row.Size = UDim2.new(0.96, 0, 0, 52)
		row.BackgroundColor3 = Color3.fromRGB(48, 50, 56)
		row.Parent = settingsBody
		makeCorner(row, 6)
		makeStroke(row, 2)

		makeOutlinedLabel(row, titleStr, UDim2.fromOffset(180, 26), UDim2.fromOffset(10, 4), Color3.new(1, 1, 1), 2.2).TextXAlignment = Enum.TextXAlignment.Left
		makeOutlinedLabel(row, subStr, UDim2.fromOffset(180, 16), UDim2.fromOffset(10, 30), Color3.fromRGB(210, 215, 224), 1.6).TextXAlignment = Enum.TextXAlignment.Left

		local track = Instance.new("TextButton")
		track.Size = UDim2.new(0.52, 0, 0, 18)
		track.Position = UDim2.new(0.45, 0, 0.5, -9)
		track.BackgroundColor3 = Color3.fromRGB(24, 24, 28)
		track.Text = ""
		track.Parent = row
		makeCorner(track, 4)
		makeStroke(track, 2)

		local thumb = Instance.new("Frame")
		thumb.Size = UDim2.fromOffset(22, 24)
		thumb.Position = UDim2.new(math.clamp(currentVal, 0, 1), -11, 0.5, -12)
		thumb.BackgroundColor3 = Color3.fromRGB(248, 204, 34)
		thumb.Parent = track
		makeCorner(thumb, 4)
		makeStroke(thumb, 2)

		local function applyFromX(mouseX: number)
			local absPos = track.AbsolutePosition.X
			local absSize = math.max(1, track.AbsoluteSize.X)
			local ratio = math.clamp((mouseX - absPos) / absSize, 0, 1)
			thumb.Position = UDim2.new(ratio, -11, 0.5, -12)
			onCommit(math.floor(ratio * 100 + 0.5) / 100)
		end

		track.InputBegan:Connect(function(inp)
			if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
				applyFromX(inp.Position.X)
			end
		end)
	end

	local function addSwitchRow(titleStr: string, isOn: boolean, onToggle: () -> ())
		local row = Instance.new("Frame")
		row.Size = UDim2.new(0.96, 0, 0, 50)
		row.BackgroundColor3 = Color3.fromRGB(48, 50, 56)
		row.Parent = settingsBody
		makeCorner(row, 6)
		makeStroke(row, 2)

		makeOutlinedLabel(row, titleStr, UDim2.new(0.62, 0, 0.72, 0), UDim2.new(0, 12, 0.14, 0), Color3.new(1, 1, 1), 2.3).TextXAlignment = Enum.TextXAlignment.Left

		makeOutlinedLabel(row, if isOn then "ON" else "OFF", UDim2.fromOffset(52, 28), UDim2.new(0.64, 0, 0.5, -14), Color3.new(1, 1, 1), 2)

		local track = Instance.new("TextButton")
		track.Size = UDim2.fromOffset(74, 30)
		track.Position = UDim2.new(1, -86, 0.5, -15)
		track.BackgroundColor3 = Color3.fromRGB(28, 30, 36)
		track.Text = ""
		track.Parent = row
		makeCorner(track, 6)
		makeStroke(track, 2)

		local knob = Instance.new("Frame")
		knob.Size = UDim2.fromOffset(26, 22)
		knob.Position = if isOn then UDim2.fromOffset(44, 4) else UDim2.fromOffset(4, 4)
		knob.BackgroundColor3 = if isOn then Color3.fromRGB(78, 232, 72) else Color3.fromRGB(218, 46, 46)
		knob.Parent = track
		makeCorner(knob, 4)
		makeStroke(knob, 2)

		track.MouseButton1Click:Connect(onToggle)
	end

	addSliderRow("Music", "Background Music!", if s.musicEnabled then s.musicVolume else 0, function(val)
		Remotes.Get("UpdateSettings"):FireServer({ musicEnabled = val > 0.02, musicVolume = val })
	end)
	addSliderRow("SFX", "Sfx Volume!", if s.sfxEnabled then s.sfxVolume else 0, function(val)
		Remotes.Get("UpdateSettings"):FireServer({ sfxEnabled = val > 0.02, sfxVolume = val })
	end)
	-- Optimistic toggle: update local profile + UI instantly, then tell server (no wait for ProfileSync round-trip)
	local function flipSetting(key: string, invert: boolean?)
		playClickSFX()
		if not profile or type(profile.settings) ~= "table" then return end
		local cur = (profile.settings :: any)[key] == true
		local nextVal = not cur
		;(profile.settings :: any)[key] = nextVal
		if key == "hideOwnAnimals" or key == "hideOtherAnimals" then
			localPlayer:SetAttribute("LocalOverride_" .. key, nextVal)
		end
		Remotes.Get("UpdateSettings"):FireServer({ [key] = nextVal })
		renderSettingsModal()
	end
	addSwitchRow("View others Pets", not s.hideOtherAnimals, function()
		flipSetting("hideOtherAnimals")
	end)
	addSwitchRow("View my Pets", not s.hideOwnAnimals, function()
		flipSetting("hideOwnAnimals")
	end)
	addSwitchRow("View my Crates", viewCratesEnabled, function()
		playClickSFX()
		viewCratesEnabled = not viewCratesEnabled
		Remotes.Get("UpdateSettings"):FireServer({ lowVFX = not viewCratesEnabled })
		renderSettingsModal()
	end)
	local cutsceneOn = ((s :: any).hatchCutsceneEnabled ~= false)
	addSwitchRow("Hatch Cutscene (Epic+)", cutsceneOn, function()
		playClickSFX()
		local nextVal = not (profile and type(profile.settings) == "table" and (profile.settings :: any).hatchCutsceneEnabled ~= false)
		if profile and type(profile.settings) == "table" then
			(profile.settings :: any).hatchCutsceneEnabled = nextVal
		end
		Remotes.Get("UpdateSettings"):FireServer({ hatchCutsceneEnabled = nextVal })
		renderSettingsModal()
	end)
	local dofOn = ((s :: any).depthOfFieldEnabled ~= false)
	addSwitchRow("Depth of Field", dofOn, function()
		playClickSFX()
		local nextVal = not (profile and type(profile.settings) == "table" and (profile.settings :: any).depthOfFieldEnabled ~= false)
		if profile and type(profile.settings) == "table" then
			(profile.settings :: any).depthOfFieldEnabled = nextVal
		end
		localPlayer:SetAttribute("LocalOverride_depthOfFieldEnabled", nextVal)
		Remotes.Get("UpdateSettings"):FireServer({ depthOfFieldEnabled = nextVal })
		renderSettingsModal()
	end)

	-- Graphics Quality Cyclic Row (Low | Medium | High)
	local gRow = Instance.new("Frame")
	gRow.Name = "GraphicsQualityRow"
	gRow.Size = UDim2.new(0.96, 0, 0, 52)
	gRow.BackgroundColor3 = Color3.fromRGB(48, 50, 56)
	gRow.Parent = settingsBody
	makeCorner(gRow, 6)
	makeStroke(gRow, 2)

	makeOutlinedLabel(gRow, "Graphics Quality", UDim2.fromOffset(180, 26), UDim2.fromOffset(10, 4), Color3.new(1, 1, 1), 2.2).TextXAlignment = Enum.TextXAlignment.Left
	makeOutlinedLabel(gRow, "Colors, Bloom & VFX!", UDim2.fromOffset(180, 16), UDim2.fromOffset(10, 30), Color3.fromRGB(210, 215, 224), 1.6).TextXAlignment = Enum.TextXAlignment.Left

	local gVal = tostring((s :: any).graphicsQuality or "Medium")
	local gBtn = Instance.new("TextButton")
	gBtn.Name = "GraphicsQualityButton"
	gBtn.Size = UDim2.fromOffset(132, 34)
	gBtn.Position = UDim2.new(1, -144, 0.5, -17)
	gBtn.BackgroundColor3 = if gVal == "High" then Color3.fromRGB(72, 206, 88) elseif gVal == "Medium" then Color3.fromRGB(64, 152, 232) else Color3.fromRGB(168, 124, 52)
	gBtn.Text = string.upper(gVal)
	gBtn.TextColor3 = Color3.new(1, 1, 1)
	gBtn.Font = Enum.Font.FredokaOne
	gBtn.TextScaled = true
	gBtn.Parent = gRow
	makeCorner(gBtn, 6)
	makeStroke(gBtn, 2)
	makeTextStroke(gBtn, 1.8)
	gBtn.MouseButton1Click:Connect(function()
		playClickSFX()
		local curQ = if profile and type(profile.settings) == "table" then tostring((profile.settings :: any).graphicsQuality or "Medium") else "Medium"
		local nextVal = if curQ == "Low" then "Medium" elseif curQ == "Medium" then "High" else "Low"
		if profile and type(profile.settings) == "table" then
			(profile.settings :: any).graphicsQuality = nextVal
		end
		localPlayer:SetAttribute("LocalOverride_graphicsQuality", nextVal)
		Remotes.Get("UpdateSettings"):FireServer({ graphicsQuality = nextVal })
		renderSettingsModal()
	end)
end

-- Master Modal Switcher
renderActiveModal = function()
	shopWindow.Visible = (currentModal == "Shop")
	trailsWindow.Visible = (currentModal == "Trails")
	lassosWindow.Visible = (currentModal == "Lassos")
	vehiclesWindow.Visible = (currentModal == "Vehicles")
	fuseWindow.Visible = (currentModal == "Fuse")
	rewardsUI.rebirthWindow.Visible = (currentModal == "Rebirth")
	rewardsUI.dailyWindow.Visible = (currentModal == "Daily")
	rewardsUI.afkWindow.Visible = (currentModal == "Afk")
	indexWindow.Visible = (currentModal == "Index")
	invWindow.Visible = (currentModal == "Inventory")
	settingsWindow.Visible = (currentModal == "Settings")
	local showSideHud = (currentModal == nil)
	if leftUI.refreshLeftTreadmillMode then
		leftUI.refreshLeftTreadmillMode(false)
	else
		leftStack.Visible = showSideHud
	end
	rightDrawerWrap.Visible = showSideHud and (leftUI.drawerOpen == true)
	rightEdgeBtns.Visible = showSideHud

	if currentModal == "Shop" then renderShopModal()
	elseif currentModal == "Trails" then renderTrailsModal()
	elseif currentModal == "Lassos" then renderLassosModal()
	elseif currentModal == "Vehicles" then renderVehiclesModal()
	elseif currentModal == "Fuse" then renderFuseModal()
	elseif currentModal == "Rebirth" then rewardsUI.renderRebirth()
	elseif currentModal == "Daily" then rewardsUI.renderDaily()
	elseif currentModal == "Afk" then rewardsUI.renderAfk()
	elseif currentModal == "Index" then renderIndexModal()
	elseif currentModal == "Inventory" then
		if renderInventoryModalRef then
			renderInventoryModalRef()
		end
	elseif currentModal == "Settings" then renderSettingsModal() end
	refreshMountButton()
end

-- Bind Buttons & Hotbar Slots
leftUI.rebirthBtn.MouseButton1Click:Connect(function()
	playClickSFX()
	openModal("Rebirth")
end)
leftUI.shopBtn.MouseButton1Click:Connect(function()
	playClickSFX()
	openModal("Shop")
end)
if leftUI.treadShopBtn then
	leftUI.treadShopBtn.MouseButton1Click:Connect(function()
		playClickSFX()
		openModal("Shop")
	end)
end
leftUI.indexBtn.MouseButton1Click:Connect(function()
	playClickSFX()
	openModal("Index")
end)
leftUI.dailyBtn.MouseButton1Click:Connect(function()
	playClickSFX()
	openModal("Daily")
end)
if leftUI.afkBtn then
	leftUI.afkBtn.MouseButton1Click:Connect(function()
		playClickSFX()
		openModal("Afk")
	end)
end
if leftUI.afkTimerBtn and leftUI.afkTimerBtn ~= leftUI.afkBtn then
	leftUI.afkTimerBtn.MouseButton1Click:Connect(function()
		playClickSFX()
		openModal("Afk")
	end)
end
if leftUI.managePetsBtn then
	leftUI.managePetsBtn.MouseButton1Click:Connect(function()
		playClickSFX()
		openModal("Inventory")
	end)
end
do
	local bpBtn = topBarPillRow:FindFirstChild("TopBarBackpackButton")
	if bpBtn and bpBtn:IsA("TextButton") then
		bpBtn.MouseButton1Click:Connect(function()
			playClickSFX()
			openModal("Inventory")
		end)
	end
end
settingsTopBtn.MouseButton1Click:Connect(function()
	playClickSFX()
	openModal("Settings")
end)
speedIconBtn.MouseButton1Click:Connect(function()
	playClickSFX()
	openModal("Trails")
end)

refreshMountButton()

local refreshSpeedAndCashDisplay: () -> ()

localPlayer.AttributeChanged:Connect(function(attrName)
	if attrName == "IsRidingVehicle"
		or attrName == "MountedAnimalUid"
		or attrName == "MountedAnimalId"
		or attrName == "MountedAnimalMutation"
		or attrName == "TowedCrateCount"
		or attrName == "HeldItemType"
		or attrName == "HeldItemId"
		or attrName == "HeldItemSpecies"
		or attrName == "HeldItemMutation" then
		refreshMountButton()
		if refreshSpeedAndCashDisplay then
			refreshSpeedAndCashDisplay()
		end
		if (attrName == "MountedAnimalUid" or attrName == "IsRidingVehicle") and (not drawerCollapsed) and drawerMode == "Active" then
			renderRightDrawer()
		end
	elseif attrName == "ClearHeldSlotRequest" then
		local char = localPlayer.Character
		local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
		if hum then
			hum:UnequipTools()
		end
		refreshMountButton()
	elseif attrName == "ClientToastSeq" then
		local msg = tostring(localPlayer:GetAttribute("ClientToastText") or "")
		if msg ~= "" then
			toastUI.show(msg, Color3.fromRGB(255, 196, 62))
		end
	elseif attrName == "EffectiveSpeedStat"
		or attrName == "TotalSpeedMult"
		or attrName == "BaseSpeedMult"
		or attrName == "TrailSpeedMult"
		or attrName == "VehicleSpeedMult"
		or attrName == "MountSpeedMult"
		or attrName == "MountedAnimalSpeedMult"
		or attrName == "ActiveRideMode"
		or attrName == "EquippedTrail"
		or attrName == "CashMult"
		or attrName == "IncomePerSec"
		or attrName == "Coins"
		or attrName == "Rebirths" then
		if attrName == "IncomePerSec" then
			local srvInc = tonumber(localPlayer:GetAttribute("IncomePerSec"))
			if srvInc ~= nil then
				currentPenIncome = srvInc
			end
		end
		if refreshSpeedAndCashDisplay then
			refreshSpeedAndCashDisplay()
		end
	elseif attrName == "OnTreadmill" or attrName == "ClientOnTreadmill" or string.sub(attrName, 1, 9) == "OwnsPass_" then
		if attrName == "OnTreadmill" then
			leftUI.onTreadmillLocal = (localPlayer:GetAttribute("OnTreadmill") == true)
		end
		if leftUI.refreshLeftTreadmillMode then
			leftUI.refreshLeftTreadmillMode(attrName == "OnTreadmill" and localPlayer:GetAttribute("OnTreadmill") == true)
		end
	end
end)

Remotes.Get("TreadmillState").OnClientEvent:Connect(function(active: boolean)
	leftUI.onTreadmillLocal = (active == true)
	if leftUI.refreshLeftTreadmillMode then
		leftUI.refreshLeftTreadmillMode(active == true)
	end
end)

localPlayer.CharacterAdded:Connect(function()
	task.defer(function()
		refreshHotbarSelectionVisuals()
		syncHeldItemFromHotbar()
		refreshMountButton()
	end)
end)

Remotes.Get("PoacherAlertSync").OnClientEvent:Connect(function(active)
	local carryingCrates = (tonumber(localPlayer:GetAttribute("TowedCrateCount")) or 0) > 0
	isPoacherChasing = (active == true) and carryingCrates
end)

-- Open matching standalone modal when Hub ProximityPrompts trigger (NOT one merged universal shop)
ProximityPromptService.PromptTriggered:Connect(function(prompt, player)
	if player ~= localPlayer then return end
	if prompt.Name == "LassoShopPrompt" then
		currentModal = "Lassos"; renderActiveModal()
	elseif prompt.Name == "TrailShopPrompt" then
		if trailState.stopPreview then
			trailState.stopPreview()
		end
		currentModal = "Trails"; renderActiveModal()
	elseif prompt.Name == "VehicleShopPrompt" then
		currentModal = "Vehicles"; renderActiveModal()
	elseif prompt.Name == "FusePrompt" then
		fusePickerSlot = nil
		currentModal = "Fuse"; renderActiveModal()
	elseif prompt.Name == "RebirthPrompt" then
		currentModal = "Rebirth"; renderActiveModal()
	elseif prompt.Name == "IndexPrompt" then
		currentModal = "Index"; renderActiveModal()
	end
end)

-- ============================================================================
-- 7. REMOTES, FLOATING POPUPS, YOUR BASE MARKER & REALTIME TELEMETRY LOOP
-- ============================================================================
local currentPenIncome = 0
local currentSpeedMult = 1.0

local function spawnFloatingStepPop(gain: number, totalMult: number?, isTreadmill: boolean?)
	if profile and profile.settings and profile.settings.lowVFX then
		return
	end
	local char = localPlayer.Character
	local root = if char then char:FindFirstChild("HumanoidRootPart") else nil
	if not root or not root:IsA("BasePart") then return end

	local bb = Instance.new("BillboardGui")
	bb.Name = "StepPopVFX"
	bb.Size = UDim2.fromOffset(175, 42)
	local rx = (math.random(-24, 24)) / 10
	local ry = (math.random(18, 34)) / 10
	local rz = (math.random(-12, 12)) / 10
	bb.StudsOffsetWorldSpace = Vector3.new(rx, ry, rz)
	bb.AlwaysOnTop = true
	bb.Active = false
	bb.Parent = root

	local multTag = if totalMult and totalMult > 1.005 then string.format(" (x%s)", FormatUtil.Multiplier(totalMult)) else ""
	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.BackgroundTransparency = 1
	lbl.Text = string.format("+%s 👟%s", FormatUtil.Number(gain), multTag)
	lbl.TextColor3 = if isTreadmill then Color3.fromRGB(92, 198, 255) else Color3.fromRGB(118, 248, 132)
	lbl.Font = Enum.Font.FredokaOne
	lbl.TextScaled = true
	lbl.Parent = bb

	local st = Instance.new("UIStroke")
	st.Thickness = 2.6
	st.Color = Color3.fromRGB(12, 14, 18)
	st.Parent = lbl

	TweenService:Create(bb, TweenInfo.new(0.85, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		StudsOffsetWorldSpace = Vector3.new(rx, ry + 3.4, rz),
	}):Play()
	TweenService:Create(lbl, TweenInfo.new(0.85, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
		TextTransparency = 1,
	}):Play()
	TweenService:Create(st, TweenInfo.new(0.85, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
		Transparency = 1,
	}):Play()
	task.delay(0.9, function()
		if bb.Parent then
			bb:Destroy()
		end
	end)
end

local function spawnFloatingCashPop(_amount: number)
	-- Disabled per UX request: avoid distracting floating +$/s popups on bottom-left HUD
	return
end

-- Floating "Your Base" Hologram Marker over Player's Owned Plot
local yourBaseAnchor = Instance.new("Part")
yourBaseAnchor.Name = "YourBaseMarkerAnchor"
yourBaseAnchor.Size = Vector3.new(1, 1, 1)
yourBaseAnchor.Anchored = true
yourBaseAnchor.CanCollide = false
yourBaseAnchor.CanQuery = false
yourBaseAnchor.Transparency = 1
yourBaseAnchor.Parent = Workspace

local yourBaseGui = Instance.new("BillboardGui")
yourBaseGui.Name = "YourBaseBillboard"
yourBaseGui.Size = UDim2.fromOffset(145, 95)
yourBaseGui.AlwaysOnTop = true
yourBaseGui.Active = false
yourBaseGui.MaxDistance = 550
yourBaseGui.Enabled = false
yourBaseGui.Parent = yourBaseAnchor

local ybIcon = Instance.new("TextLabel")
ybIcon.Size = UDim2.fromScale(1, 0.62)
ybIcon.BackgroundTransparency = 1
ybIcon.Text = "🏠"
ybIcon.TextColor3 = Color3.fromRGB(82, 188, 255)
ybIcon.TextScaled = true
ybIcon.Parent = yourBaseGui

local ybText = Instance.new("TextLabel")
ybText.Size = UDim2.fromScale(1, 0.36)
ybText.Position = UDim2.fromScale(0, 0.62)
ybText.BackgroundTransparency = 1
ybText.Text = "Your Base"
ybText.TextColor3 = Color3.new(1, 1, 1)
ybText.Font = Enum.Font.FredokaOne
ybText.TextScaled = true
ybText.Parent = yourBaseGui
local ybStroke = Instance.new("UIStroke")
ybStroke.Thickness = 2.8
ybStroke.Color = Color3.fromRGB(12, 14, 18)
ybStroke.Parent = ybText

local lastDrawerSig = ""
local lastHotbarSig = ""
local lastModalContentSig = ""

local function computeProfileUISignatures(p: Types.PlayerProfileSchema): (string, string, string)
	local invCount = 0
	for _ in pairs(p.inventoryAnimals) do invCount += 1 end
	local crateCount = 0
	for _ in pairs(p.pendingCrates) do crateCount += 1 end
	local invCrateCount = 0
	local invCrateUids = {}
	if type(p.crateInventory) == "table" then
		for uid in pairs(p.crateInventory) do
			invCrateCount += 1
			table.insert(invCrateUids, uid)
		end
		table.sort(invCrateUids)
	end
	local discCount, claimedIdxCount, ownedTrailCount = 0, 0, 0
	for _, de in pairs(p.discoveredIndex) do
		discCount += 1
		if de.rewardClaimed then claimedIdxCount += 1 end
	end
	for _, owned in pairs(p.ownedTrails) do
		if owned then ownedTrailCount += 1 end
	end
	local roamStr = table.concat(p.roamingAnimalUids, ",")
	local crateSigStr = table.concat(invCrateUids, ",")
	local drawerSig = string.format("%s|%d|%d|%d|%d", roamStr, p.penCapacity, crateCount, invCount, invCrateCount)
	local hotbarSig = string.format("%s|%s|%d|%s|%s", p.equippedLasso, p.equippedVehicle, invCount, roamStr, crateSigStr)
	local afkClaimedCount = 0
	if p.afkRewards and type(p.afkRewards.claimedTiers) == "table" then
		for _, v in pairs(p.afkRewards.claimedTiers) do
			if v then afkClaimedCount += 1 end
		end
	end
	local modalSig = string.format("%s|%s|%s|%d|%d|%d|%d|%d|%d|%d|%d|%d|%d|%s|%s|%s",
		p.equippedLasso, p.equippedTrail, p.equippedVehicle, invCount, crateCount, invCrateCount, p.rebirths,
		discCount, claimedIdxCount, ownedTrailCount,
		if p.dailyReward then (p.dailyReward.streak or 0) else 0,
		if p.dailyReward then (p.dailyReward.lastClaimTime or 0) else 0,
		afkClaimedCount,
		tostring(p.settings and (p.settings :: any).graphicsQuality), tostring(p.settings and p.settings.lowVFX),
		tostring(p.settings and (p.settings :: any).depthOfFieldEnabled)
	)
	return drawerSig, hotbarSig, modalSig
end

refreshSpeedAndCashDisplay = function()
	if not profile then return end
	local trailMult = 1.0
	for _, t in ipairs(TrailConfig) do
		if t.id == profile.equippedTrail then
			trailMult = t.speedMultiplier
			break
		end
	end
	local isRidingVeh = localPlayer:GetAttribute("IsRidingVehicle") == true
	local vehMult = if isRidingVeh then findVehicleDefById(profile.equippedVehicle).speedMultiplier else 1.0

	local mountedUid = tostring(localPlayer:GetAttribute("MountedAnimalUid") or "")
	local isRidingPet = (not isRidingVeh) and (mountedUid ~= "")
	local mountMult = 1.0
	if isRidingPet then
		local attrMountMult = tonumber(localPlayer:GetAttribute("MountSpeedMult")) or tonumber(localPlayer:GetAttribute("MountedAnimalSpeedMult"))
		if attrMountMult and attrMountMult > 0 then
			mountMult = attrMountMult
		else
			local mountedAnimal = profile.inventoryAnimals and profile.inventoryAnimals[mountedUid]
			if mountedAnimal then
				mountMult = AnimalConfig.ComputeMountSpeedStats(mountedAnimal.speciesId, mountedAnimal.sizeRatio, mountedAnimal.mutation)
			else
				local sId = tostring(localPlayer:GetAttribute("MountedAnimalId") or "")
				if sId ~= "" then
					mountMult = AnimalConfig.ComputeMountSpeedStats(sId, tonumber(localPlayer:GetAttribute("MountedAnimalSize")) or 1, tostring(localPlayer:GetAttribute("MountedAnimalMutation") or "None"))
				end
			end
		end
	end

	local rideMult = if isRidingVeh then vehMult elseif isRidingPet then mountMult else 1.0
	local baseMultAttr = tonumber(localPlayer:GetAttribute("BaseSpeedMult"))
	local baseMult = if baseMultAttr and baseMultAttr > 0 then baseMultAttr else trailMult
	local fallbackMult = baseMult * rideMult
	local fallbackDisplayed = math.floor(profile.speedStat * trailMult * rideMult + 0.5)

	-- Trust authoritative server-computed EffectiveSpeedStat & TotalSpeedMult
	local srvEffective = tonumber(localPlayer:GetAttribute("EffectiveSpeedStat"))
	local srvTotalMult = tonumber(localPlayer:GetAttribute("TotalSpeedMult"))
	local displayedSpeed = if srvEffective ~= nil then srvEffective else fallbackDisplayed
	local effectiveMult = if srvTotalMult and srvTotalMult > 0 then srvTotalMult else fallbackMult

	local cashMultAttr = tonumber(localPlayer:GetAttribute("CashMult"))
	local cashMult = if cashMultAttr and cashMultAttr > 0 then cashMultAttr else 1

	currentSpeedMult = effectiveMult
	speedValLbl.Text = FormatUtil.Number(displayedSpeed)
	speedMultLbl.Text = "(x" .. FormatUtil.Multiplier(effectiveMult) .. ")"
	cashValLbl.Text = "$" .. FormatUtil.Number(profile.coins)
	cashMultLbl.Text = "(x" .. FormatUtil.Multiplier(cashMult) .. ")"

	do
		local speedRowObj = statsCorner:FindFirstChild("SpeedRow")
		local srcPill = if speedRowObj then speedRowObj:FindFirstChild("SpeedSourcePill") else nil
		if srcPill and srcPill:IsA("TextLabel") then
			local st = srcPill:FindFirstChildOfClass("UIStroke")
			if isRidingVeh then
				srcPill.Text = "🚙 x" .. FormatUtil.Multiplier(vehMult)
				srcPill.BackgroundColor3 = Color3.fromRGB(24, 128, 82)
				if st then st.Color = Color3.fromRGB(94, 248, 168) end
				srcPill.Visible = true
			elseif isRidingPet then
				srcPill.Text = "🐾 x" .. FormatUtil.Multiplier(mountMult)
				srcPill.BackgroundColor3 = Color3.fromRGB(24, 124, 148)
				if st then st.Color = Color3.fromRGB(102, 242, 232) end
				srcPill.Visible = true
			elseif trailMult > 1.0 then
				srcPill.Text = "⚡ x" .. FormatUtil.Multiplier(trailMult)
				srcPill.BackgroundColor3 = Color3.fromRGB(32, 92, 178)
				if st then st.Color = Color3.fromRGB(110, 220, 255) end
				srcPill.Visible = true
			else
				srcPill.Visible = false
			end
		end
	end

	if leftUI.refreshRebirthBadge then
		leftUI.refreshRebirthBadge()
	end
	if trailState.refreshLive then
		trailState.refreshLive()
	end
end

do
	local lastRebirthModalSig = ""
	Remotes.Get("ProfileSync").OnClientEvent:Connect(function(newProfile)
		if type(newProfile) ~= "table" then return end
		if profile and newProfile.speedStat > lastSpeedStat then
			lastStepGain = newProfile.speedStat - lastSpeedStat
		end
		lastSpeedStat = newProfile.speedStat
		profile = newProfile

		local cashMultAttr = tonumber(localPlayer:GetAttribute("CashMult"))
		local cashMult = if cashMultAttr and cashMultAttr > 0 then cashMultAttr else 1
		local srvIncome = tonumber(localPlayer:GetAttribute("IncomePerSec"))
		if srvIncome ~= nil then
			currentPenIncome = srvIncome
		else
			local penIncome = 0
			for _, uid in ipairs(newProfile.roamingAnimalUids) do
				local a = newProfile.inventoryAnimals[uid]
				if a then penIncome += AnimalConfig.ComputeIncomePerSec(a) end
			end
			currentPenIncome = math.floor(penIncome * cashMult)
		end

		if leftUI.indexBadge then
			local unclaimedIdx = 0
			for _, entry in pairs(newProfile.discoveredIndex or {}) do
				if entry and not entry.rewardClaimed then
					unclaimedIdx += 1
				end
			end
			leftUI.indexBadge.Visible = unclaimedIdx > 0
			if unclaimedIdx > 0 then
				leftUI.indexBadge.Text = if unclaimedIdx > 9 then "9+" else tostring(unclaimedIdx)
			end
		end
		if leftUI.dailyBadge then
			leftUI.dailyBadge.Visible = rewardsUI.isDailyReady(newProfile)
		end
		if leftUI.petsBadge then
			local petCount = 0
			for _ in pairs(newProfile.inventoryAnimals or {}) do
				petCount += 1
			end
			leftUI.petsBadge.Visible = petCount > 0
			leftUI.petsBadge.Text = if petCount > 999 then "999+" else tostring(petCount)
		end
		if leftUI.cratesBadge then
			local crateCount = 0
			for _ in pairs(newProfile.pendingCrates or {}) do
				crateCount += 1
			end
			leftUI.cratesBadge.Visible = crateCount > 0
			leftUI.cratesBadge.Text = if crateCount > 99 then "99+" else tostring(crateCount)
		end
		if leftUI.refreshRebirthBadge then
			leftUI.refreshRebirthBadge()
		end
		rewardsUI.updateAfkLiveUI()

		refreshSpeedAndCashDisplay()

		local dSig, hSig, mSig = computeProfileUISignatures(newProfile)
		if dSig ~= lastDrawerSig then
			lastDrawerSig = dSig
			renderRightDrawer()
		end
		if hSig ~= lastHotbarSig then
			lastHotbarSig = hSig
			renderHotbar()
		end
		refreshMountButton()

		local rebSig = string.format("%d|%d|%d", newProfile.rebirths or 0, math.floor(newProfile.coins or 0), math.floor(newProfile.speedStat or 0))
		if mSig ~= lastModalContentSig then
			lastModalContentSig = mSig
			lastRebirthModalSig = rebSig
			if currentModal then
				renderActiveModal()
			end
		elseif currentModal == "Rebirth" and rebSig ~= lastRebirthModalSig then
			lastRebirthModalSig = rebSig
			rewardsUI.renderRebirth()
		end
	end)
end

Remotes.Get("TrainingPulse").OnClientEvent:Connect(function(gain, totalMult, isTreadmill)
	if type(gain) == "number" then
		local multShown = if type(totalMult) == "number" then totalMult else currentSpeedMult
		spawnFloatingStepPop(gain, multShown, isTreadmill == true)
	end
end)

Remotes.Get("CrateDelivered").OnClientEvent:Connect(function(deliveredCount, firstCrateUid, isMergeCrate)
	local cnt = tonumber(deliveredCount) or 1
	local msg = if isMergeCrate == true
		then "⚡ MERGED CRATE IN HAND! Click Pen to place!"
		elseif cnt > 1 then string.format("You saved %d Animals!", cnt)
		else "You saved the Animal!"
	rescueSuccessLbl.Text = msg
	rescueSuccessLbl.Visible = true
	task.delay(3.0, function()
		if rescueSuccessLbl.Text == msg then
			rescueSuccessLbl.Visible = false
		end
	end)

	-- Auto-equip the rescued / merged crate Tool natively in player hands
	if type(firstCrateUid) == "string" and firstCrateUid ~= "" then
		task.spawn(function()
			local wantKey = "Crate:" .. firstCrateUid
			local deadline = os.clock() + 2.0
			while os.clock() < deadline do
				local bp = localPlayer:FindFirstChildOfClass("Backpack")
				local char = localPlayer.Character
				local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
				if bp and hum then
					for _, ch in ipairs(bp:GetChildren()) do
						if ch:IsA("Tool") and ch:GetAttribute("ToolKey") == wantKey then
							hum:EquipTool(ch)
							refreshMountButton()
							if isMergeCrate == true and currentModal == "Fuse" then
								openModal(nil)
							end
							return
						end
					end
				end
				task.wait(0.08)
			end
			if isMergeCrate == true and currentModal == "Fuse" then
				openModal(nil)
			end
		end)
	end
end)

local liveWavePhase = "OPEN"
local liveWaveEndsAt = os.time() + 300
Remotes.Get("BiomeWaveSync").OnClientEvent:Connect(function(info)
	if type(info) == "table" then
		if type(info.phase) == "string" then
			liveWavePhase = info.phase
		end
		if type(info.endsAt) == "number" then
			liveWaveEndsAt = info.endsAt
		elseif type(info.remainingSec) == "number" then
			liveWaveEndsAt = os.time() + info.remainingSec
		end
	end
end)

Remotes.Get("NotifyClient").OnClientEvent:Connect(function(msg, color)
	toastUI.show(tostring(msg), if typeof(color) == "Color3" then color else nil)
end)

Remotes.Get("GlobalEventBanner").OnClientEvent:Connect(function(msg, color, duration)
	local col = if typeof(color) == "Color3" then color else Color3.fromRGB(255, 214, 64)
	local dur = tonumber(duration) or 8
	eventBanner.Text = tostring(msg)
	eventBanner.TextColor3 = col
	eventBannerStroke.Color = col
	eventBanner:SetAttribute("ExpiresAt", os.clock() + dur + 0.25)
	eventBanner.Visible = true
	task.delay(dur, function()
		if eventBanner.Text == tostring(msg) then eventBanner.Visible = false end
	end)
end)

local function updateCrateAnnouncePosition()
	if leftUI.syncTopCenterOffset then
		leftUI.syncTopCenterOffset()
	end
end

do
	local feedLayout = Instance.new("UIListLayout")
	feedLayout.Padding = UDim.new(0, 2)
	feedLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	feedLayout.SortOrder = Enum.SortOrder.LayoutOrder
	feedLayout.Parent = crateAnnounceFeed

	local resetHeaderLbl = Instance.new("TextLabel")
	resetHeaderLbl.Name = "ResetHeader"
	resetHeaderLbl.LayoutOrder = 0
	resetHeaderLbl.Size = UDim2.new(1, 0, 0, 36)
	resetHeaderLbl.BackgroundTransparency = 1
	resetHeaderLbl.Text = "ALL CRATES RESET!"
	resetHeaderLbl.TextColor3 = Color3.new(1, 1, 1)
	resetHeaderLbl.Font = Enum.Font.FredokaOne
	resetHeaderLbl.TextScaled = true
	resetHeaderLbl.Visible = false
	resetHeaderLbl.ZIndex = 19
	resetHeaderLbl.Parent = crateAnnounceFeed
	local resetHeaderStroke = makeTextStroke(resetHeaderLbl, 3.2)
	local resetConstraint = Instance.new("UITextSizeConstraint")
	resetConstraint.MaxTextSize = 32
	resetConstraint.MinTextSize = 16
	resetConstraint.Parent = resetHeaderLbl

	local linesHolder = Instance.new("Frame")
	linesHolder.Name = "SpawnLines"
	linesHolder.LayoutOrder = 1
	linesHolder.Size = UDim2.new(1, 0, 0, 0)
	linesHolder.AutomaticSize = Enum.AutomaticSize.Y
	linesHolder.BackgroundTransparency = 1
	linesHolder.ZIndex = 19
	linesHolder.Parent = crateAnnounceFeed

	local linesLayout = Instance.new("UIListLayout")
	linesLayout.Padding = UDim.new(0, 2)
	linesLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	linesLayout.SortOrder = Enum.SortOrder.LayoutOrder
	linesLayout.Parent = linesHolder

	local RARITY_SOLID_HEX: { [string]: string } = {
		Common = "#C6D4CA",
		Uncommon = "#5AE87A",
		Rare = "#4CB2FF",
		Epic = "#C864FF",
		Legendary = "#FFD038",
	}

	local RARITY_GRADIENT_PAIR: { [string]: { Color3 } } = {
		Mythic = { Color3.fromRGB(255, 70, 88), Color3.fromRGB(255, 158, 66) },
		Cosmic = { Color3.fromRGB(140, 107, 255), Color3.fromRGB(64, 218, 255) },
		Secret = { Color3.fromRGB(32, 232, 198), Color3.fromRGB(88, 166, 255) },
		Eternal = { Color3.fromRGB(56, 232, 255), Color3.fromRGB(184, 107, 255) },
		Divine = { Color3.fromRGB(255, 248, 210), Color3.fromRGB(255, 204, 86) },
		Infinity = { Color3.fromRGB(255, 242, 166), Color3.fromRGB(88, 220, 255) },
		Astral = { Color3.fromRGB(196, 136, 255), Color3.fromRGB(82, 168, 255) },
		Omega = { Color3.fromRGB(255, 58, 92), Color3.fromRGB(255, 164, 56) },
		Singularity = { Color3.fromRGB(158, 72, 255), Color3.fromRGB(24, 218, 255) },
	}

	local BIOME_HEX: { [string]: string } = {
		PineWoods = "#62F28C",
		MangroveSwamp = "#4CE8B4",
		SavannaCamp = "#FFA844",
		AlpinePeaks = "#68DCFF",
		VolcanicJungle = "#FF6E48",
	}

	local MUTATION_ICONS: { [string]: string } = {
		Albino = "🤍",
		Silver = "🥈",
		Bloom = "🌸",
		Golden = "✨",
		Fractured = "🔮",
		Diamond = "💎",
		SpiritBloom = "🌸",
		Parasite = "🦠",
		Neon = "⚡",
		Scrambled = "🌀",
		Monstrous = "👹",
		Rainbow = "🌈",
		Celestial = "🌟",
	}

	local VOWEL_START_RARITY: { [string]: boolean } = {
		Uncommon = true,
		Epic = true,
		Eternal = true,
		Infinity = true,
		Astral = true,
		Omega = true,
	}

	local function escapeXml(s: string): string
		local r = string.gsub(s, "&", "&amp;")
		r = string.gsub(r, "<", "&lt;")
		r = string.gsub(r, ">", "&gt;")
		return r
	end

	local function color3ToHex(c: Color3): string
		local r = math.clamp(math.round(c.R * 255), 0, 255)
		local g = math.clamp(math.round(c.G * 255), 0, 255)
		local b = math.clamp(math.round(c.B * 255), 0, 255)
		return string.format("#%02X%02X%02X", r, g, b)
	end

	local function buildGradientSpan(text: string, c1: Color3, c2: Color3, isRainbow: boolean?): string
		local chars: { string } = {}
		for _, cp in utf8.codes(text) do
			table.insert(chars, utf8.char(cp))
		end
		local n = #chars
		if n <= 1 then
			return string.format('<font color="%s">%s</font>', color3ToHex(c1), escapeXml(text))
		end
		local parts: { string } = {}
		for idx, ch in ipairs(chars) do
			if ch == " " then
				table.insert(parts, " ")
			else
				local alpha = (idx - 1) / math.max(1, n - 1)
				local col = if isRainbow then Color3.fromHSV(alpha * 0.85, 0.80, 1) else c1:Lerp(c2, alpha)
				table.insert(parts, string.format('<font color="%s">%s</font>', color3ToHex(col), escapeXml(ch)))
			end
		end
		return table.concat(parts)
	end

	local function buildSpawnLineRichText(item: { rarity: string?, biomeId: string?, zoneName: string?, mutation: string? }): string
		local rarity = tostring(item.rarity or "Common")
		local biomeId = tostring(item.biomeId or "PineWoods")
		local zoneName = tostring(item.zoneName or biomeId)
		local mutation = tostring(item.mutation or "None")

		local article = if VOWEL_START_RARITY[rarity] then "An" else "A"
		local rarityLabel = rarity .. " Crate"
		local raritySpan: string
		if rarity == "Primordial" then
			raritySpan = buildGradientSpan(rarityLabel, Color3.fromRGB(255, 86, 86), Color3.fromRGB(168, 92, 255), true)
		elseif RARITY_GRADIENT_PAIR[rarity] then
			local pair = RARITY_GRADIENT_PAIR[rarity]
			raritySpan = buildGradientSpan(rarityLabel, pair[1], pair[2], false)
		else
			local hex = RARITY_SOLID_HEX[rarity] or color3ToHex((GameConfig.RARITY_COLORS :: any)[rarity] or Color3.new(1, 1, 1))
			raritySpan = string.format('<font color="%s">%s</font>', hex, escapeXml(rarityLabel))
		end

		local bHex = BIOME_HEX[biomeId] or "#FFE066"
		local biomeSpan = string.format('<font color="%s">%s</font>', bHex, escapeXml(zoneName))

		return string.format("%s %s Spawned In %s!", article, raritySpan, biomeSpan)
	end

	local nextOrder = 0
	local headerSerial = 0
	local activeLines: { { label: TextLabel, stroke: UIStroke } } = {}

	local function syncFeedVisibility()
		local hasLines = false
		for i = #activeLines, 1, -1 do
			if activeLines[i].label.Parent == linesHolder then
				hasLines = true
			else
				table.remove(activeLines, i)
			end
		end
		crateAnnounceFeed.Visible = resetHeaderLbl.Visible or hasLines
		if crateAnnounceFeed.Visible then
			updateCrateAnnouncePosition()
		end
	end

	local function pushSpawnLine(richText: string, holdSec: number)
		while #activeLines >= 5 do
			local oldest = table.remove(activeLines, 1)
			if oldest and oldest.label.Parent then
				oldest.label:Destroy()
			end
		end

		nextOrder += 1
		local lbl = Instance.new("TextLabel")
		lbl.Name = "SpawnLine_" .. nextOrder
		lbl.LayoutOrder = nextOrder
		lbl.Size = UDim2.new(1, 0, 0, 25)
		lbl.BackgroundTransparency = 1
		lbl.RichText = true
		lbl.Text = richText
		lbl.TextColor3 = Color3.new(1, 1, 1)
		lbl.Font = Enum.Font.FredokaOne
		lbl.TextScaled = true
		lbl.TextTransparency = 1
		lbl.ZIndex = 19
		lbl.Parent = linesHolder

		local st = makeTextStroke(lbl, 2.6)
		st.Transparency = 1
		local tc = Instance.new("UITextSizeConstraint")
		tc.MaxTextSize = 22
		tc.MinTextSize = 12
		tc.Parent = lbl

		local entry = { label = lbl, stroke = st }
		lbl:SetAttribute("ExpiresAt", os.clock() + holdSec + 0.5)
		table.insert(activeLines, entry)
		crateAnnounceFeed.Visible = true
		updateCrateAnnouncePosition()

		TweenService:Create(lbl, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			TextTransparency = 0,
		}):Play()
		TweenService:Create(st, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Transparency = 0,
		}):Play()

		task.delay(holdSec, function()
			if not lbl.Parent then
				syncFeedVisibility()
				return
			end
			TweenService:Create(lbl, TweenInfo.new(0.32, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
				TextTransparency = 1,
			}):Play()
			TweenService:Create(st, TweenInfo.new(0.32, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
				Transparency = 1,
			}):Play()
			task.wait(0.34)
			if lbl.Parent then
				lbl:Destroy()
			end
			syncFeedVisibility()
		end)
	end

	Remotes.Get("CrateSpawnAnnounce").OnClientEvent:Connect(function(payload)
		local minAnnounceTier = GameConfig.GetRarityTier("Mythic")
		if type(payload) == "table" and type(payload.items) == "table" and #payload.items > 0 then
			local filteredItems = {}
			for _, item in ipairs(payload.items) do
				if type(item) == "table" and GameConfig.GetRarityTier(tostring(item.rarity or "Common")) >= minAnnounceTier then
					table.insert(filteredItems, item)
				end
			end
			if #filteredItems == 0 then
				return
			end
			local isReset = (payload.isWaveReset == true)
			local holdSec = if isReset then 6.8 else 5.5

			if isReset then
				for _, entry in ipairs(activeLines) do
					if entry.label.Parent then
						entry.label:Destroy()
					end
				end
				table.clear(activeLines)

				headerSerial += 1
				local mySerial = headerSerial
				resetHeaderLbl.Text = tostring(payload.headerText or "ALL CRATES RESET!")
				resetHeaderLbl.TextTransparency = 1
				resetHeaderStroke.Transparency = 1
				resetHeaderLbl:SetAttribute("ExpiresAt", os.clock() + holdSec + 0.5)
				resetHeaderLbl.Visible = true
				crateAnnounceFeed.Visible = true
				updateCrateAnnouncePosition()

				TweenService:Create(resetHeaderLbl, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
					TextTransparency = 0,
				}):Play()
				TweenService:Create(resetHeaderStroke, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
					Transparency = 0,
				}):Play()

				task.delay(holdSec, function()
					if mySerial ~= headerSerial then return end
					TweenService:Create(resetHeaderLbl, TweenInfo.new(0.32, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
						TextTransparency = 1,
					}):Play()
					TweenService:Create(resetHeaderStroke, TweenInfo.new(0.32, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
						Transparency = 1,
					}):Play()
					task.wait(0.34)
					if mySerial == headerSerial then
						resetHeaderLbl.Visible = false
						syncFeedVisibility()
					end
				end)
			end

			for _, item in ipairs(filteredItems) do
				pushSpawnLine(buildSpawnLineRichText(item), holdSec)
			end
		else
			if type(payload) == "table" and payload.rarity ~= nil and GameConfig.GetRarityTier(tostring(payload.rarity)) < minAnnounceTier then
				return
			end
			local rawMsg = if type(payload) == "table" then tostring(payload.message or "") else tostring(payload)
			if rawMsg ~= "" then
				pushSpawnLine(escapeXml(rawMsg), 5.5)
			end
		end
	end)

	-- Watchdog cleanup so CrateSpawnBanner never remains stuck after waves or rapid weather spawns
	task.spawn(function()
		while crateAnnounceFeed.Parent do
			task.wait(0.25)
			local nowClk = os.clock()
			local changed = false
			if resetHeaderLbl.Visible and nowClk >= (tonumber(resetHeaderLbl:GetAttribute("ExpiresAt")) or 0) then
				resetHeaderLbl.Visible = false
				changed = true
			end
			for i = #activeLines, 1, -1 do
				local entry = activeLines[i]
				local expAt = tonumber(entry.label:GetAttribute("ExpiresAt")) or 0
				if not entry.label.Parent or nowClk >= expAt then
					if entry.label.Parent then
						entry.label:Destroy()
					end
					table.remove(activeLines, i)
					changed = true
				end
			end
			if changed then
				syncFeedVisibility()
			end
			if eventBanner.Visible and nowClk >= (tonumber(eventBanner:GetAttribute("ExpiresAt")) or 0) then
				eventBanner.Visible = false
			end
			toastUI.isVisible()
		end
	end)
end

-- Biome Entry Detection + Shop Green-Zone Auto Open/Close + RUN! Danger Vignette Pulse
do
	local checkAccum = 0
	local secAccum = 0
	local lastBiomeBannerId: string? = nil
	local biomeBannerExpiresAt = 0
	local cachedShopZones: { BasePart } = {}
	local zoneHubBound: Instance? = nil

	local function refreshCachedShopZones()
		table.clear(cachedShopZones)
		local gw = Workspace:FindFirstChild("GameWorld")
		local hub = if gw then gw:FindFirstChild("SanctuaryHub") else nil
		if not hub then return end
		if zoneHubBound ~= hub then
			zoneHubBound = hub
			hub.ChildAdded:Connect(function(ch)
				if ch:IsA("BasePart") and type(ch:GetAttribute("ShopZoneModal")) == "string" then
					table.insert(cachedShopZones, ch)
				end
			end)
			hub.ChildRemoved:Connect(function(ch)
				local idx = table.find(cachedShopZones, ch :: any)
				if idx then
					table.remove(cachedShopZones, idx)
				end
			end)
		end
		for _, ch in ipairs(hub:GetChildren()) do
			if ch:IsA("BasePart") and type(ch:GetAttribute("ShopZoneModal")) == "string" then
				table.insert(cachedShopZones, ch)
			end
		end
	end

	RunService.Heartbeat:Connect(function(dt: number)
		checkAccum += dt
		secAccum += dt
		updateCrateAnnouncePosition()

		local carryingCrates = (tonumber(localPlayer:GetAttribute("TowedCrateCount")) or 0) > 0
		if not carryingCrates then
			isPoacherChasing = false
		end
		local inDanger = carryingCrates
		dangerOverlayGui.Enabled = inDanger
		runVignette.Visible = inDanger
		runAlertBanner.Visible = inDanger
		if inDanger then
			local pulse = 0.5 + 0.5 * math.sin(os.clock() * 7.5)
			local edgeAlpha = 0.08 + pulse * 0.24
			runTint.BackgroundTransparency = 0.82 + pulse * 0.10
			for _, strip in ipairs(runEdgeStrips) do
				strip.bar.BackgroundTransparency = edgeAlpha
			end
			runAlertBanner.BackgroundColor3 = Color3.fromRGB(72 + math.round(pulse * 58), 28, 38)
			biomeBanner.Visible = false
		end

		-- Continuous Biome Entry & Exit Detection (runs every frame so leaving zone hides banner instantly)
		local char = localPlayer.Character
		local root = if char then char:FindFirstChild("HumanoidRootPart") else nil
		if not inDanger and root and root:IsA("BasePart") then
			local z = root.Position.Z
			-- Safe Zone check: If inside Safe Zone (Z <= 155), instantly hide the banner!
			if z <= GameConfig.WORLD.SAFE_ZONE_Z_MAX + 5 then
				biomeBanner.Visible = false
				lastBiomeBannerId = nil
			else
				local foundBiome = nil
				for _, b in ipairs(BiomeConfig) do
					if z >= b.zStart and z <= b.zEnd then
						foundBiome = b
						break
					end
				end
				if foundBiome then
					if foundBiome.id ~= lastBiomeBannerId then
						lastBiomeBannerId = foundBiome.id
						biomeBannerExpiresAt = os.clock() + 3.0
						local disp = BIOME_BANNER_DISPLAY[foundBiome.id] or { title = foundBiome.name, emoji = "⚠️" }
						biomeTitleLbl.Text = string.format("%s %s", disp.title, disp.emoji)
						biomeTitleLbl.TextColor3 = foundBiome.accentColor:Lerp(Color3.new(1, 1, 1), 0.55)
						biomeRecLbl.Text = string.format("Recommended: 👟 <font color=\"#52E0FF\">%s Speed</font>", FormatUtil.Number(foundBiome.recommendedSpeed))
						biomeBanner.Visible = true
					elseif os.clock() >= biomeBannerExpiresAt then
						biomeBanner.Visible = false
					end
				else
					lastBiomeBannerId = nil
					biomeBanner.Visible = false
				end
			end
		elseif not inDanger then
			biomeBanner.Visible = false
		end

		-- Fast Shop StandZone auto-open & auto-close (cached zone parts + StreamingEnabled safe!)
		if checkAccum < 0.14 then return end
		checkAccum = 0

		if root and root:IsA("BasePart") then
			if not zoneHubBound or not zoneHubBound.Parent then
				refreshCachedShopZones()
			end
			local activeZoneModal: string? = nil
			for _, ch in ipairs(cachedShopZones) do
				if ch.Parent then
					local modalTag = ch:GetAttribute("ShopZoneModal")
					if type(modalTag) == "string" then
						local rad = tonumber(ch:GetAttribute("ShopZoneRadius")) or 5.5
						local dx = root.Position.X - ch.Position.X
						local dz = root.Position.Z - ch.Position.Z
						if math.sqrt(dx * dx + dz * dz) <= rad and math.abs(root.Position.Y - ch.Position.Y) <= 10 then
							activeZoneModal = modalTag
							break
						end
					end
				end
			end
			if activeZoneModal then
				if activeZoneModal == "Trails" and trailState.activePreviewId ~= nil then
					-- Allow player to run freely near the Trail Shop plaza while previewing a trail
				elseif dismissedStandZoneModal ~= activeZoneModal and currentModal ~= activeZoneModal then
					lastAutoZoneModal = activeZoneModal
					openModal(activeZoneModal, true)
				elseif currentModal == activeZoneModal then
					lastAutoZoneModal = activeZoneModal
				end
			else
				if lastAutoZoneModal and currentModal == lastAutoZoneModal then
					openModal(nil, true)
				end
				lastAutoZoneModal = nil
				dismissedStandZoneModal = nil
			end
		end

		if secAccum >= 1.0 then
			secAccum = 0
			rewardsUI.updateAfkLiveUI()

			local luckyWidget = bottomCenterHud:FindFirstChild("LuckyCagesWidget")
			if luckyWidget then
				local opened = tonumber(localPlayer:GetAttribute("CratesOpened")) or 8
				local lCount = (opened % 10)
				local uCount = (opened % 25)
				local lTrack = luckyWidget:FindFirstChild("LuckyBarTrack")
				if lTrack then
					local fill = lTrack:FindFirstChild("Fill") :: Frame?
					local lbl = lTrack:FindFirstChild("Label") :: TextLabel?
					if fill then fill.Size = UDim2.fromScale(math.clamp(lCount / 10, 0.05, 1), 1) end
					if lbl then lbl.Text = string.format("LUCKY CAGE %d/10", lCount) end
				end
				local uTrack = luckyWidget:FindFirstChild("UltraBarTrack")
				if uTrack then
					local fill = uTrack:FindFirstChild("Fill") :: Frame?
					local lbl = uTrack:FindFirstChild("Label") :: TextLabel?
					if fill then fill.Size = UDim2.fromScale(math.clamp(uCount / 25, 0.05, 1), 1) end
					if lbl then lbl.Text = string.format("ULTRA LUCKY CAGE %d/25", uCount) end
				end
			end
			local gw = Workspace:FindFirstChild("GameWorld")
			local hub = if gw then gw:FindFirstChild("SanctuaryHub") else nil
			local plots = if hub then hub:FindFirstChild("Plots") else nil
			local foundPlot: Model? = nil
			if plots then
				for _, pm in ipairs(plots:GetChildren()) do
					if pm:IsA("Model") and pm:GetAttribute("OwnerUserId") == localPlayer.UserId then
						foundPlot = pm
						break
					end
				end
			end
			if foundPlot then
				local targetAnchorPart = (foundPlot:FindFirstChild("OpenPaddockFloor") or foundPlot.PrimaryPart) :: BasePart?
				if targetAnchorPart then
					yourBaseAnchor.Position = targetAnchorPart.Position + Vector3.new(0, 23.5, 0)
					yourBaseGui.Enabled = true
				else
					yourBaseGui.Enabled = false
				end
			else
				yourBaseGui.Enabled = false
			end
		end

		local rem = math.max(0, liveWaveEndsAt - os.time())
		local mins = math.floor(rem / 60)
		local secs = rem % 60
		if liveWavePhase == "RESETTING" then
			timerLbl.Text = string.format("Gate: %02d:%02d", mins, secs)
			timerLbl.TextColor3 = Color3.fromRGB(255, 118, 92)
		else
			timerLbl.Text = string.format("In: %02d:%02d", mins, secs)
			timerLbl.TextColor3 = Color3.new(1, 1, 1)
		end
	end)
end

-- Cleanup all owned ScreenGuis, card pools & world anchors if MainHUD is ever destroyed
script.Destroying:Connect(function()
	if leftUI.clearInvPool then
		leftUI.clearInvPool()
	end
	for _, uiName in ipairs({ "MainGameHUD", "TopBarControlsGui", "PopupToastGui", "DangerOverlayHUD" }) do
		local g = playerGui:FindFirstChild(uiName)
		if g then
			g:Destroy()
		end
	end
	if yourBaseAnchor and yourBaseAnchor.Parent then
		yourBaseAnchor:Destroy()
	end
end)

-- ============================================================================
-- 10. UNIFIED RESPONSIVE HUD ARCHITECTURE (1 Global UIScale + 5 Zones)
-- ============================================================================
do
	local function clearLegacyScale(obj: GuiObject)
		for _, ch in ipairs(obj:GetChildren()) do
			if ch:IsA("UIScale") then
				ch:Destroy()
			end
		end
	end

	local function ensureUiScale(target: GuiObject): UIScale
		local existing = target:FindFirstChildOfClass("UIScale")
		if existing then
			return existing
		end
		local s = Instance.new("UIScale")
		s.Name = "ResponsiveScale"
		s.Parent = target
		return s
	end

	-- Root scaled canvas matching 100% of MainGameHUD regardless of GlobalHudScale
	local hudRoot = Instance.new("Frame")
	hudRoot.Name = "HudRoot"
	hudRoot.AnchorPoint = Vector2.new(0, 0)
	hudRoot.Position = UDim2.fromScale(0, 0)
	hudRoot.Size = UDim2.fromScale(1, 1)
	hudRoot.BackgroundTransparency = 1
	hudRoot.Active = false
	hudRoot.ZIndex = 1
	hudRoot.Parent = gui

	local globalScale = Instance.new("UIScale")
	globalScale.Name = "GlobalHudScale"
	globalScale.Parent = hudRoot

	-- ZONE 1: Left Column (LeftActionSlot + Spacer + BottomLeftStats)
	local leftZone = Instance.new("Frame")
	leftZone.Name = "LeftHudZone"
	leftZone.AnchorPoint = Vector2.new(0, 1)
	leftZone.Position = UDim2.new(0, 12, 1, -8)
	leftZone.Size = UDim2.new(0, 260, 1, -16)
	leftZone.BackgroundTransparency = 1
	leftZone.Active = false
	leftZone.ClipsDescendants = false
	leftZone.Parent = hudRoot

	local leftZoneLayout = Instance.new("UIListLayout")
	leftZoneLayout.FillDirection = Enum.FillDirection.Vertical
	leftZoneLayout.HorizontalAlignment = Enum.HorizontalAlignment.Left
	leftZoneLayout.VerticalAlignment = Enum.VerticalAlignment.Bottom
	leftZoneLayout.Padding = UDim.new(0, 0)
	leftZoneLayout.SortOrder = Enum.SortOrder.LayoutOrder
	leftZoneLayout.Parent = leftZone

	local leftActionSlot = Instance.new("Frame")
	leftActionSlot.Name = "LeftActionSlot"
	leftActionSlot.LayoutOrder = 1
	leftActionSlot.Size = UDim2.fromOffset(174, 186)
	leftActionSlot.BackgroundTransparency = 1
	leftActionSlot.Active = false
	leftActionSlot.Parent = leftZone

	clearLegacyScale(leftStack)
	leftStack.AnchorPoint = Vector2.new(0, 0.5)
	leftStack.Position = UDim2.fromScale(0, 0.5)
	leftStack.Size = UDim2.fromOffset(142, 186)
	leftStack.Parent = leftActionSlot

	if leftUI.treadPromoStack then
		clearLegacyScale(leftUI.treadPromoStack)
		leftUI.treadPromoStack.AnchorPoint = Vector2.new(0, 0.5)
		leftUI.treadPromoStack.Position = UDim2.fromScale(0, 0.5)
		leftUI.treadPromoStack.Size = UDim2.fromOffset(174, 184)
		leftUI.treadPromoStack.Parent = leftActionSlot
	end

	local leftMidSpacer = Instance.new("Frame")
	leftMidSpacer.Name = "LeftMidSpacer"
	leftMidSpacer.LayoutOrder = 2
	leftMidSpacer.Size = UDim2.fromOffset(1, 20)
	leftMidSpacer.BackgroundTransparency = 1
	leftMidSpacer.Active = false
	leftMidSpacer.Parent = leftZone

	clearLegacyScale(statsCorner)
	statsCorner.LayoutOrder = 3
	statsCorner.Size = UDim2.fromOffset(0, 78)
	statsCorner.AutomaticSize = Enum.AutomaticSize.XY
	statsCorner.Active = false
	statsCorner.Parent = leftZone
	do
		local stLayout = statsCorner:FindFirstChildOfClass("UIListLayout")
		local fRow = statsCorner:FindFirstChild("FriendBoostRow")
		if stLayout then
			stLayout.FillDirection = Enum.FillDirection.Vertical
			stLayout.VerticalAlignment = Enum.VerticalAlignment.Bottom
			stLayout.Padding = UDim.new(0, 2)
		end
		if fRow and fRow:IsA("GuiObject") then
			fRow.Visible = true
		end
	end

	-- ZONE 2: Right Rail + Collapsible Drawer
	local rightZone = Instance.new("Frame")
	rightZone.Name = "RightHudZone"
	rightZone.AnchorPoint = Vector2.new(1, 0.5)
	rightZone.Position = UDim2.new(1, -12, 0.44, 0)
	rightZone.Size = UDim2.fromOffset(0, 312)
	rightZone.AutomaticSize = Enum.AutomaticSize.X
	rightZone.BackgroundTransparency = 1
	rightZone.Active = false
	rightZone.Parent = hudRoot

	local rightZoneLayout = Instance.new("UIListLayout")
	rightZoneLayout.FillDirection = Enum.FillDirection.Horizontal
	rightZoneLayout.HorizontalAlignment = Enum.HorizontalAlignment.Right
	rightZoneLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	rightZoneLayout.Padding = UDim.new(0, 10)
	rightZoneLayout.SortOrder = Enum.SortOrder.LayoutOrder
	rightZoneLayout.Parent = rightZone

	clearLegacyScale(rightDrawerWrap)
	rightDrawerWrap.LayoutOrder = 1
	rightDrawerWrap.Size = UDim2.fromOffset(276, 312)
	rightDrawerWrap.Active = false
	rightDrawerWrap.Visible = (leftUI.drawerOpen == true) and (currentModal == nil)
	rightDrawerWrap.Parent = rightZone

	clearLegacyScale(rightEdgeBtns)
	rightEdgeBtns.LayoutOrder = 2
	rightEdgeBtns.Size = UDim2.fromOffset(142, 156)
	rightEdgeBtns.Active = false
	rightEdgeBtns.Parent = rightZone

	-- ZONE 3: Top-Center Auto-Stack (Banners & Announcements)
	local topCenterZone = Instance.new("Frame")
	topCenterZone.Name = "TopCenterHudZone"
	topCenterZone.AnchorPoint = Vector2.new(0.5, 0)
	topCenterZone.Position = UDim2.new(0.5, 0, 0, 6)
	topCenterZone.Size = UDim2.new(1, -24, 0, 0)
	topCenterZone.AutomaticSize = Enum.AutomaticSize.Y
	topCenterZone.BackgroundTransparency = 1
	topCenterZone.Active = false
	topCenterZone.ZIndex = 18
	topCenterZone.Parent = hudRoot

	local topCenterConstraint = Instance.new("UISizeConstraint")
	topCenterConstraint.MaxSize = Vector2.new(700, 9999)
	topCenterConstraint.Parent = topCenterZone

	local topCenterLayout = Instance.new("UIListLayout")
	topCenterLayout.FillDirection = Enum.FillDirection.Vertical
	topCenterLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	topCenterLayout.VerticalAlignment = Enum.VerticalAlignment.Top
	topCenterLayout.Padding = UDim.new(0, 6)
	topCenterLayout.SortOrder = Enum.SortOrder.LayoutOrder
	topCenterLayout.Parent = topCenterZone

	local function placeTopBanner(obj: GuiObject, order: number, idealW: number, fixedH: number?)
		clearLegacyScale(obj)
		obj.LayoutOrder = order
		obj.AnchorPoint = Vector2.new(0.5, 0)
		if fixedH then
			obj.Size = UDim2.new(1, 0, 0, fixedH)
			obj.AutomaticSize = Enum.AutomaticSize.None
		else
			obj.Size = UDim2.new(1, 0, 0, 0)
			obj.AutomaticSize = Enum.AutomaticSize.Y
		end
		local c = obj:FindFirstChildOfClass("UISizeConstraint")
		if not c then
			c = Instance.new("UISizeConstraint")
			c.Parent = obj
		end
		c.MaxSize = Vector2.new(idealW, fixedH or 9999)
		obj.Parent = topCenterZone
	end

	placeTopBanner(biomeBanner, 1, 400, 58)
	if trailState.previewBar then
		placeTopBanner(trailState.previewBar, 2, 520, 50)
	end
	placeTopBanner(eventBanner, 3, 560, 34)
	placeTopBanner(rescueSuccessLbl, 4, 580, 44)
	placeTopBanner(crateAnnounceFeed, 5, 680, nil)

	do
		local lastTopOffset = -1
		leftUI.syncTopCenterOffset = function()
			local wantY = if runAlertBanner.Visible then 66 else 6
			if wantY ~= lastTopOffset then
				lastTopOffset = wantY
				topCenterZone.Position = UDim2.new(0.5, 0, 0, wantY)
			end
		end
		leftUI.syncTopCenterOffset()
	end

	-- ZONE 4: Bottom-Center HUD (Lucky Cages + Ride/Drop)
	clearLegacyScale(bottomCenterHud)
	bottomCenterHud.AnchorPoint = Vector2.new(0.5, 1)
	bottomCenterHud.Size = UDim2.fromOffset(340, 104)
	bottomCenterHud.Parent = hudRoot

	-- ZONE 5: Bottom-Right Event Countdown
	clearLegacyScale(eventTimerBox)
	eventTimerBox.AnchorPoint = Vector2.new(1, 1)
	eventTimerBox.Size = UDim2.fromOffset(164, 40)
	eventTimerBox.Parent = hudRoot

	local modalScaleTargets: { GuiObject } = {
		shopWindow,
		trailsWindow,
		lassosWindow,
		vehiclesWindow,
		fuseWindow,
		rewardsUI.rebirthWindow,
		rewardsUI.dailyWindow,
		rewardsUI.afkWindow,
		indexWindow,
		invWindow,
		settingsWindow,
	}

	local function updateResponsiveScales()
		local cam = Workspace.CurrentCamera
		local vp = gui.AbsoluteSize
		if vp.X < 100 or vp.Y < 100 then
			vp = if cam then cam.ViewportSize else Vector2.new(1280, 720)
		end
		if vp.X < 100 or vp.Y < 100 then
			vp = Vector2.new(1280, 720)
		end

		topLeftRow.Visible = false

		local hudScale = math.clamp(math.min(vp.X / 1280, vp.Y / 720), 0.52, 1.12)
		globalScale.Scale = hudScale
		hudRoot.Size = UDim2.fromScale(1 / hudScale, 1 / hudScale)
		local logicalW = vp.X / hudScale
		local logicalH = vp.Y / hudScale

		local isTouch = UserInputService.TouchEnabled
		local isPortraitPhone = (vp.X < 620)
		local isCompact = (vp.Y < 540) or isPortraitPhone or (isTouch and vp.X < 1050)
		local isShortOrTouch = isTouch or (logicalH < 640)

		topCenterConstraint.MaxSize = Vector2.new(if isPortraitPhone then 370 else 700, 9999)

		-- Left Column vertical spacing: Touch/short pushes actions to top-left above thumbstick; Desktop centers them
		local midSpacerH: number
		if isShortOrTouch then
			midSpacerH = math.max(14, math.floor(logicalH - 16 - 186 - 80 - 6))
		else
			local maxMid = math.max(16, math.floor(logicalH - 16 - 186 - 80 - 12))
			midSpacerH = math.clamp(math.floor(logicalH * 0.58 - 93 - 80 - 8), 16, maxMid)
		end
		leftMidSpacer.Size = UDim2.fromOffset(1, midSpacerH)

		-- Right Zone positioning + defensive drawer height clamp on ultra-short touch screens
		if isShortOrTouch then
			rightZone.AnchorPoint = Vector2.new(1, 0)
			rightZone.Position = UDim2.new(1, -12, 0, 8)
			rightZoneLayout.VerticalAlignment = Enum.VerticalAlignment.Top
			local maxDrawerH = math.clamp(math.floor(logicalH - math.round(104 / hudScale) - 58), 220, 312)
			rightDrawerWrap.Size = UDim2.fromOffset(276, maxDrawerH)
		else
			rightZone.AnchorPoint = Vector2.new(1, 0.5)
			rightZone.Position = UDim2.new(1, -12, 0.44, 0)
			rightZoneLayout.VerticalAlignment = Enum.VerticalAlignment.Center
			rightDrawerWrap.Size = UDim2.fromOffset(276, 312)
		end

		-- Bottom-Right Event Timer clears mobile Jump Button only when TouchEnabled
		if isTouch then
			eventTimerBox.Position = UDim2.new(1, -12, 1, -math.round(104 / hudScale))
		else
			eventTimerBox.Position = UDim2.new(1, -14, 1, -12)
		end

		-- Bottom-Center HUD clears Roblox 3-slot (touch) or 10-slot (desktop) CoreGui hotbar
		local physHotbarOffset = if isTouch then (if vp.X < 520 then 104 else 66) else 74
		bottomCenterHud.Position = UDim2.new(0.5, 0, 1, -math.round(physHotbarOffset / hudScale))

		-- High-DisplayOrder Overlays (PopupToastGui & DangerOverlayHUD) share global hudScale
		ensureUiScale(toastUI.stack).Scale = hudScale
		toastUI.stack.Size = UDim2.fromOffset(math.min(620, math.max(300, math.floor(logicalW - 24))), 150)
		toastUI.stack.Position = UDim2.new(0.5, 0, 0, math.round(10 * hudScale))
		ensureUiScale(runAlertBanner).Scale = hudScale
		runAlertBanner.Position = UDim2.new(0.5, 0, 0, math.round(8 * hudScale))
		if leftUI.syncTopCenterOffset then
			leftUI.syncTopCenterOffset()
		end

		-- Adaptive 2-col (narrow portrait phone) vs 3-col (landscape phone / tablet / desktop) grid modals
		do
			local trailGl = trailsScroll:FindFirstChildOfClass("UIGridLayout")
			local lassoGl = lassosScroll:FindFirstChildOfClass("UIGridLayout")
			local vehGl = vehiclesScroll:FindFirstChildOfClass("UIGridLayout")
			if isPortraitPhone then
				trailsWindow.Size = UDim2.fromOffset(456, 520)
				lassosWindow.Size = UDim2.fromOffset(456, 480)
				vehiclesWindow.Size = UDim2.fromOffset(456, 480)
				if trailGl then trailGl.CellSize = UDim2.fromOffset(200, 294) end
				if lassoGl then lassoGl.CellSize = UDim2.fromOffset(200, 228) end
				if vehGl then vehGl.CellSize = UDim2.fromOffset(200, 228) end
			elseif isCompact then
				trailsWindow.Size = UDim2.fromOffset(652, 446)
				lassosWindow.Size = UDim2.fromOffset(652, 420)
				vehiclesWindow.Size = UDim2.fromOffset(652, 420)
				if trailGl then trailGl.CellSize = UDim2.fromOffset(196, 294) end
				if lassoGl then lassoGl.CellSize = UDim2.fromOffset(196, 226) end
				if vehGl then vehGl.CellSize = UDim2.fromOffset(196, 226) end
			else
				trailsWindow.Size = UDim2.fromOffset(686, 492)
				lassosWindow.Size = UDim2.fromOffset(686, 456)
				vehiclesWindow.Size = UDim2.fromOffset(686, 456)
				if trailGl then trailGl.CellSize = UDim2.fromOffset(206, 296) end
				if lassoGl then lassoGl.CellSize = UDim2.fromOffset(206, 232) end
				if vehGl then vehGl.CellSize = UDim2.fromOffset(206, 232) end
			end
		end

		-- Fit centered modals including external protruding tabs (Index right tabs, Inventory left tabs + top Sell)
		for _, modal in ipairs(modalScaleTargets) do
			local mw = math.max(360, modal.Size.X.Offset)
			local mh = math.max(300, modal.Size.Y.Offset)
			local effW = mw
			local effH = mh
			local shiftX = 0
			local shiftY = 0
			if modal == indexWindow then
				effW = mw + 114
				shiftX = -57
			elseif modal == invWindow then
				effW = mw + 68
				effH = mh + 46
				shiftX = 34
				shiftY = 23
			end
			local perModalScale = math.clamp(math.min((vp.X - 24) / effW, (vp.Y - 24) / effH), 0.44, 1.12)
			ensureUiScale(modal).Scale = perModalScale
			modal.Position = UDim2.new(0.5, math.round(shiftX * perModalScale), 0.5, math.round(shiftY * perModalScale))
		end
	end

	local activeViewportConn: RBXScriptConnection? = nil
	local function bindCameraViewportSignal()
		if activeViewportConn then
			activeViewportConn:Disconnect()
			activeViewportConn = nil
		end
		local cam = Workspace.CurrentCamera
		if cam then
			activeViewportConn = cam:GetPropertyChangedSignal("ViewportSize"):Connect(updateResponsiveScales)
		end
		updateResponsiveScales()
	end

	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(updateResponsiveScales)
	Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(bindCameraViewportSignal)
	bindCameraViewportSignal()
	task.defer(updateResponsiveScales)
end
