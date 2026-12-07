--!strict
-- MainHUD.client.luau
-- Complete Simulator HUD & Modal Suite styled to match reference screenshots:
-- Left Stack (Shop, Index, Slow Mode), Floating Bottom-Left Speed/Cash, Right Collapsible Active/Crates Drawer + Equip Best,
-- Bottom 3-Slot Hotbar, Top-Right Biome Recommended Banner, Bottom-Right Event Countdown,
-- Shop Modal (Featured + Passes + 10 Lassos + 10 Trails + 6 Vehicles + Fuse + Rebirth),
-- Index Modal (5 Zones, 63 Animals, Right External Tabs, Right Inspect Panel, Total Unlocked Bar),
-- All Pets Inventory Modal (Sell Toggle, Search, 6-Col Grid, Left External Tabs), & Settings Modal (Sliders + Switches).

local CollectionService = game:GetService("CollectionService")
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
local MissionConfig = require(ReplicatedStorage.Config.MissionConfig)
local RewardConfig = require(ReplicatedStorage.Config.RewardConfig)
local SoundConfig = require(ReplicatedStorage.Config.SoundConfig)
local FormatUtil = require(ReplicatedStorage.Modules.FormatUtil)
local AnimalVisualBuilder = require(ReplicatedStorage.Modules.AnimalVisualBuilder)
local RarityEffects = require(ReplicatedStorage.Modules.RarityEffects)
local AvatarCatalogModal = require(ReplicatedStorage.Modules.AvatarCatalogModal)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

RarityEffects.BindWorldCrateEffects()

local localPlayer = Players.LocalPlayer
local playerGui = localPlayer:WaitForChild("PlayerGui")

-- Lock mobile/tablet devices to automatic Landscape (auto-flips LandscapeLeft <-> LandscapeRight)
pcall(function()
	StarterGui.ScreenOrientation = Enum.ScreenOrientation.LandscapeSensor
	if playerGui:IsA("PlayerGui") then
		playerGui.ScreenOrientation = Enum.ScreenOrientation.LandscapeSensor
	end
end)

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

-- Disable Roblox's built-in text-only CoreGui Backpack; custom Thumbnail Hotbar & Inventory handle equip & drag/drop
local function disableCoreBackpack()
	pcall(function()
		StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false)
	end)
end
disableCoreBackpack()
task.delay(0.5, disableCoreBackpack)
task.delay(2.0, disableCoreBackpack)

-- Read-only server-replicated Admin & VIP Title chat prefix ([OWNER] / [ADMIN] / [👑 VIP RANGER])
pcall(function()
	TextChatService.OnIncomingMessage = function(message: TextChatMessage)
		local props = Instance.new("TextChatMessageProperties")
		local src = message.TextSource
		if src then
			local sender = Players:GetPlayerByUserId(src.UserId)
			if sender then
				local title = tostring(sender:GetAttribute("AdminTitle") or "")
				if title == "Owner" then
					props.PrefixText = "<font color='#FF6B35'><b>[</b></font><font color='#FFD54F'><b>👑 OWNER</b></font><font color='#FF6B35'><b>]</b></font> " .. message.PrefixText
				elseif title == "Admin" then
					props.PrefixText = "<font color='#FF4E80'><b>[🛡️ ADMIN]</b></font> " .. message.PrefixText
				elseif sender:GetAttribute("OwnsPass_VIP") == true then
					props.PrefixText = "<font color='#FFD54F'><b>[👑 VIP RANGER]</b></font> " .. message.PrefixText
				end
			end
		end
		return props
	end
end)

-- Global Server Chat Announcements (Cosmic+/Primordial Hatches & Admin Megaphone)
Remotes.Get("ServerChatAnnounce").OnClientEvent:Connect(function(payload)
	if type(payload) ~= "table" or typeof(payload.text) ~= "string" then
		return
	end
	local hex = if typeof(payload.colorHex) == "string" and string.sub(payload.colorHex, 1, 1) == "#" then payload.colorHex else "#FFD54F"
	local safeText = string.gsub(string.gsub(payload.text, "<", "&lt;"), ">", "&gt;")
	local richMsg = string.format("<font color='%s'><b>%s</b></font>", hex, safeText)
	local displayed = false
	pcall(function()
		local channels = TextChatService:FindFirstChild("TextChannels")
		local sysChan = if channels then (channels:FindFirstChild("RBXSystem") or channels:FindFirstChild("RBXGeneral")) else nil
		if sysChan and sysChan:IsA("TextChannel") then
			sysChan:DisplaySystemMessage(richMsg)
			displayed = true
		end
	end)
	if not displayed then
		pcall(function()
			StarterGui:SetCore("ChatMakeSystemMessage", {
				Text = payload.text,
				Color = Color3.fromHex(hex),
				Font = Enum.Font.FredokaOne,
				TextSize = 16,
			})
		end)
	end
end)

-- Smooth client-side overhead animations: VIP Gold Shimmer + Exclusive Owner Sliced-Image Flipbook & Imperial Aura
-- Event-driven CollectionService cache avoids 5x GetTagged() array allocations + FindFirstChildOfClass() at 25 Hz.
do
	local vipGrads: { [UIGradient]: boolean } = {}
	local flipLabels: { [ImageLabel]: boolean } = {}
	local ownerGrads: { [UIGradient]: boolean } = {}
	local pulseLabels: { [TextLabel]: UIStroke? } = {}
	local rainbowVfx: { [Instance]: boolean } = {}

	local function bindTag(tag: string, onAdd: (Instance) -> (), onRemove: (Instance) -> ())
		for _, inst in ipairs(CollectionService:GetTagged(tag)) do
			onAdd(inst)
		end
		CollectionService:GetInstanceAddedSignal(tag):Connect(onAdd)
		CollectionService:GetInstanceRemovedSignal(tag):Connect(onRemove)
	end

	bindTag("VipGoldShimmer", function(inst)
		if inst:IsA("UIGradient") then vipGrads[inst] = true end
	end, function(inst)
		if inst:IsA("UIGradient") then vipGrads[inst] = nil end
	end)
	bindTag("OwnerFlipbook", function(inst)
		if inst:IsA("ImageLabel") then flipLabels[inst] = true end
	end, function(inst)
		if inst:IsA("ImageLabel") then flipLabels[inst] = nil end
	end)
	bindTag("OwnerImperialShimmer", function(inst)
		if inst:IsA("UIGradient") then ownerGrads[inst] = true end
	end, function(inst)
		if inst:IsA("UIGradient") then ownerGrads[inst] = nil end
	end)
	bindTag("OwnerTitlePulse", function(inst)
		if inst:IsA("TextLabel") then pulseLabels[inst] = inst:FindFirstChildOfClass("UIStroke") end
	end, function(inst)
		if inst:IsA("TextLabel") then pulseLabels[inst] = nil end
	end)
	local titleRainbowGrads: { [UIGradient]: boolean } = {}
	local titleLiveDots: { [GuiObject]: boolean } = {}

	bindTag("OwnerVfxRainbow", function(inst)
		if inst:IsA("ParticleEmitter") or inst:IsA("Beam") then rainbowVfx[inst] = true end
	end, function(inst)
		rainbowVfx[inst] = nil
	end)
	bindTag("TitleRainbowGrad", function(inst)
		if inst:IsA("UIGradient") then titleRainbowGrads[inst] = true end
	end, function(inst)
		titleRainbowGrads[inst] = nil
	end)
	bindTag("TitleLiveBlink", function(inst)
		if inst:IsA("GuiObject") then titleLiveDots[inst] = true end
	end, function(inst)
		titleLiveDots[inst] = nil
	end)

	local shimmerAcc = 0
	RunService.Heartbeat:Connect(function(dt)
		shimmerAcc += dt
		if shimmerAcc < 0.04 then
			return
		end
		shimmerAcc = 0
		local now = os.clock()

		if next(vipGrads) ~= nil then
			local cycle = now % 2.8
			local offsetX = if cycle < 1.2 then (-0.85 + (cycle / 1.2) * 1.7) else -0.85
			local vec = Vector2.new(offsetX, 0)
			for inst in pairs(vipGrads) do
				if inst.Parent then
					inst.Offset = vec
				else
					vipGrads[inst] = nil
				end
			end
		end

		if next(flipLabels) ~= nil then
			for inst in pairs(flipLabels) do
				if inst.Parent then
					local cols = math.max(1, tonumber(inst:GetAttribute("FlipCols")) or 4)
					local total = math.max(1, tonumber(inst:GetAttribute("FlipFrames")) or 16)
					local cell = math.max(16, tonumber(inst:GetAttribute("FlipCell")) or 256)
					local fps = math.max(1, tonumber(inst:GetAttribute("FlipFPS")) or 16)
					local idx = math.floor(now * fps) % total
					local col = idx % cols
					local row = math.floor(idx / cols)
					inst.ImageRectOffset = Vector2.new(col * cell, row * cell)
				else
					flipLabels[inst] = nil
				end
			end
		end

		if next(ownerGrads) ~= nil then
			local cycle = now % 2.0
			local offsetX = -0.9 + (cycle / 2.0) * 1.8
			local rot = 16 + math.sin(now * 2.4) * 7
			local vec = Vector2.new(offsetX, 0)
			for inst in pairs(ownerGrads) do
				if inst.Parent then
					inst.Offset = vec
					inst.Rotation = rot
				else
					ownerGrads[inst] = nil
				end
			end
		end

		if next(pulseLabels) ~= nil then
			local wave = 0.5 + 0.5 * math.sin(now * 4.2)
			local tTrans = 0.34 + (1 - wave) * 0.30
			local sTrans = 0.36 + (1 - wave) * 0.32
			for inst, st in pairs(pulseLabels) do
				if inst.Parent then
					inst.TextTransparency = tTrans
					if st and st.Parent then
						st.Transparency = sTrans
					end
				else
					pulseLabels[inst] = nil
				end
			end
		end

		if next(rainbowVfx) ~= nil then
			local h1 = (now * 0.22) % 1
			local h2 = (h1 + 0.16) % 1
			local seq = ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.fromHSV(h1, 0.90, 1)),
				ColorSequenceKeypoint.new(1, Color3.fromHSV(h2, 0.90, 1)),
			})
			for inst in pairs(rainbowVfx) do
				if inst.Parent then
					(inst :: any).Color = seq
				else
					rainbowVfx[inst] = nil
				end
			end
		end

		if next(titleRainbowGrads) ~= nil then
			local h0 = (now * 0.28) % 1
			local seq = ColorSequence.new({
				ColorSequenceKeypoint.new(0.00, Color3.fromHSV(h0, 0.88, 1)),
				ColorSequenceKeypoint.new(0.25, Color3.fromHSV((h0 + 0.18) % 1, 0.85, 1)),
				ColorSequenceKeypoint.new(0.50, Color3.fromHSV((h0 + 0.36) % 1, 0.55, 1)),
				ColorSequenceKeypoint.new(0.75, Color3.fromHSV((h0 + 0.54) % 1, 0.85, 1)),
				ColorSequenceKeypoint.new(1.00, Color3.fromHSV((h0 + 0.72) % 1, 0.88, 1)),
			})
			for inst in pairs(titleRainbowGrads) do
				if inst.Parent then
					inst.Color = seq
				else
					titleRainbowGrads[inst] = nil
				end
			end
		end

		if next(titleLiveDots) ~= nil then
			local blink = 0.08 + (0.5 + 0.5 * math.sin(now * 6.4)) * 0.72
			for inst in pairs(titleLiveDots) do
				if inst.Parent then
					inst.BackgroundTransparency = blink
				else
					titleLiveDots[inst] = nil
				end
			end
		end
	end)
end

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
gui.IgnoreGuiInset = true
gui.ScreenInsets = Enum.ScreenInsets.None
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

local UI_STUD_TILE_ASSET = "rbxassetid://104108059408341"
local function applyStudOverlay(card: GuiObject, cornerRadius: number, imgTransp: number?, tilePx: number?)
	local studImg = Instance.new("ImageLabel")
	studImg.Name = "StudPatternOverlay"
	studImg.Size = UDim2.fromScale(1, 1)
	studImg.Position = UDim2.fromScale(0, 0)
	studImg.BackgroundTransparency = 1
	studImg.Image = UI_STUD_TILE_ASSET
	studImg.ImageTransparency = imgTransp or 0.25
	studImg.ScaleType = Enum.ScaleType.Tile
	local tp = tilePx or 22
	studImg.TileSize = UDim2.fromOffset(tp, tp)
	studImg.ZIndex = 1
	studImg.Active = false
	studImg.Interactable = false
	studImg.Parent = card
	makeCorner(studImg, cornerRadius)
	return studImg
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

local function setViewportThumbnail(
	holder: Instance,
	modelBuilder: () -> Model?,
	camOpts: { fov: number?, yawDeg: number?, pitchDeg: number?, fill: number?, aspect: number? }?
)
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

	-- Parent directly into ViewportFrame (no WorldModel physics world overhead for static UI thumbnails)
	m.Parent = vp

	AnimalVisualBuilder.FrameViewportCamera(vp, m, {
		fov = if camOpts and camOpts.fov then camOpts.fov else 30,
		yawDeg = if camOpts and camOpts.yawDeg then camOpts.yawDeg else 30,
		pitchDeg = if camOpts and camOpts.pitchDeg then camOpts.pitchDeg else 16,
		fill = if camOpts and camOpts.fill then camOpts.fill else 0.94,
		aspect = if camOpts then camOpts.aspect else nil,
	})
end

local function makeWindowHeader(parent: Frame, titleText: string, topCol: Color3, botCol: Color3, onClose: () -> ()): Frame
	local header = Instance.new("Frame")
	header.Name = "Header"
	header.Size = UDim2.new(1, 0, 0, 46)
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

	local title = makeOutlinedLabel(header, titleText, UDim2.new(1, -64, 0, 30), UDim2.new(0, 14, 0.5, -15), Color3.new(1, 1, 1), 2.1)
	title.TextScaled = false
	title.TextSize = 21
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.TextTruncate = Enum.TextTruncate.AtEnd
	title.ZIndex = 2

	local closeBtn = Instance.new("TextButton")
	closeBtn.Size = UDim2.fromOffset(32, 32)
	closeBtn.Position = UDim2.new(1, -39, 0.5, -16)
	closeBtn.BackgroundColor3 = Color3.fromRGB(224, 42, 54)
	closeBtn.Text = "×"
	closeBtn.TextColor3 = Color3.new(1, 1, 1)
	closeBtn.Font = Enum.Font.FredokaOne
	closeBtn.TextScaled = false
	closeBtn.TextSize = 22
	closeBtn.ZIndex = 3
	closeBtn.Parent = header
	makeCorner(closeBtn, 8)
	makeStroke(closeBtn, 2, Color3.fromRGB(20, 24, 34))
	makeTextStroke(closeBtn, 1.8)
	makeGradient(closeBtn, Color3.fromRGB(252, 86, 94), Color3.fromRGB(192, 26, 38))
	closeBtn.MouseButton1Click:Connect(onClose)

	return header
end

local function makeAnimalIconFrame(parent: Instance, speciesId: string, mutation: Types.AnimalMutation?, locked: boolean?): Frame
	local spec = AnimalConfig.GetById(speciesId) or AnimalConfig.ALL[1]
	local mut: Types.AnimalMutation = (mutation or "None") :: Types.AnimalMutation

	local box = Instance.new("Frame")
	box.Size = UDim2.fromScale(1, 1)
	box.ZIndex = 1
	box.Parent = parent
	makeCorner(box, 8)
	makeStroke(box, 2)
	RarityEffects.ApplyThumbnailBackdrop(box, spec.rarity, not locked, mut)

	local vpHolder = Instance.new("Frame")
	vpHolder.Size = UDim2.fromScale(0.98, 0.98)
	vpHolder.Position = UDim2.fromScale(0.01, 0.01)
	vpHolder.BackgroundTransparency = 1
	vpHolder.ZIndex = 3
	vpHolder.Parent = box

	setViewportThumbnail(vpHolder, function()
		return AnimalVisualBuilder.BuildViewportAnimalClone(spec.id, mut, locked == true)
	end)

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
local avatarShopTopBtn: TextButton
local dayNightTopBtn: TextButton
local refreshDayNightTopBtn: (mode: string) -> ()
local avatarCatalogModal: AvatarCatalogModal.CatalogController? = nil
do
	local UNIBAR_BG = Color3.fromRGB(18, 18, 22)
	local UNIBAR_HOVER_BG = Color3.fromRGB(36, 36, 44)
	local UNIBAR_PRESS_BG = Color3.fromRGB(12, 12, 16)

	local function makeTopBarCircleButton(name: string, orderIdx: number, onBgChange: ((Color3) -> ())?): TextButton
		local btn = Instance.new("TextButton")
		btn.Name = name
		btn.LayoutOrder = orderIdx
		btn.AnchorPoint = Vector2.new(0, 0)
		btn.Size = UDim2.fromOffset(44, 44)
		btn.BackgroundColor3 = UNIBAR_BG
		btn.BackgroundTransparency = 0.08
		btn.Text = ""
		btn.AutoButtonColor = false
		btn.Parent = topBarPillRow
		makeCorner(btn, 999)
		local ring = makeStroke(btn, 1, Color3.new(1, 1, 1))
		ring.Transparency = 0.92

		local function setVisual(bg: Color3, transp: number)
			btn.BackgroundColor3 = bg
			btn.BackgroundTransparency = transp
			if onBgChange then
				onBgChange(bg)
			end
		end

		btn.MouseEnter:Connect(function()
			setVisual(UNIBAR_HOVER_BG, 0.04)
		end)
		btn.MouseLeave:Connect(function()
			setVisual(UNIBAR_BG, 0.08)
		end)
		btn.MouseButton1Down:Connect(function()
			setVisual(UNIBAR_PRESS_BG, 0.02)
		end)
		btn.MouseButton1Up:Connect(function()
			setVisual(UNIBAR_BG, 0.08)
		end)
		return btn
	end

	local gearHoleRef: Frame? = nil
	local btn = makeTopBarCircleButton("TopBarSettingsButton", 1, function(bg: Color3)
		if gearHoleRef then
			gearHoleRef.BackgroundColor3 = bg
		end
	end)

	-- Crisp pure-white vector gear icon (matches Roblox native Unibar icon style on all platforms)
	local iconHolder = Instance.new("Frame")
	iconHolder.Name = "GearVectorIcon"
	iconHolder.AnchorPoint = Vector2.new(0.5, 0.5)
	iconHolder.Position = UDim2.fromScale(0.5, 0.5)
	iconHolder.Size = UDim2.fromScale(0.52, 0.52)
	iconHolder.BackgroundTransparency = 1
	iconHolder.Active = false
	iconHolder.Interactable = false
	iconHolder.Parent = btn

	for _, rot in ipairs({ 0, 45, 90, 135 }) do
		local tooth = Instance.new("Frame")
		tooth.Name = "Tooth_" .. tostring(rot)
		tooth.AnchorPoint = Vector2.new(0.5, 0.5)
		tooth.Position = UDim2.fromScale(0.5, 0.5)
		tooth.Size = UDim2.fromScale(0.22, 0.96)
		tooth.Rotation = rot
		tooth.BackgroundColor3 = Color3.new(1, 1, 1)
		tooth.BorderSizePixel = 0
		tooth.ZIndex = 2
		tooth.Active = false
		tooth.Interactable = false
		tooth.Parent = iconHolder
		local tc = Instance.new("UICorner")
		tc.CornerRadius = UDim.new(0.35, 0)
		tc.Parent = tooth
	end

	local gearBody = Instance.new("Frame")
	gearBody.Name = "GearBody"
	gearBody.AnchorPoint = Vector2.new(0.5, 0.5)
	gearBody.Position = UDim2.fromScale(0.5, 0.5)
	gearBody.Size = UDim2.fromScale(0.70, 0.70)
	gearBody.BackgroundColor3 = Color3.new(1, 1, 1)
	gearBody.BorderSizePixel = 0
	gearBody.ZIndex = 3
	gearBody.Active = false
	gearBody.Interactable = false
	gearBody.Parent = iconHolder
	local gbc = Instance.new("UICorner")
	gbc.CornerRadius = UDim.new(1, 0)
	gbc.Parent = gearBody

	local gearHole = Instance.new("Frame")
	gearHole.Name = "GearHole"
	gearHole.AnchorPoint = Vector2.new(0.5, 0.5)
	gearHole.Position = UDim2.fromScale(0.5, 0.5)
	gearHole.Size = UDim2.fromScale(0.36, 0.36)
	gearHole.BackgroundColor3 = UNIBAR_BG
	gearHole.BorderSizePixel = 0
	gearHole.ZIndex = 4
	gearHole.Active = false
	gearHole.Interactable = false
	gearHole.Parent = iconHolder
	local ghc = Instance.new("UICorner")
	ghc.CornerRadius = UDim.new(1, 0)
	ghc.Parent = gearHole
	gearHoleRef = gearHole

	settingsTopBtn = btn

	-- Avatar Catalog Shop Circle Button (directly to the right of Settings in TopBar)
	local shirtCollarRef: Frame? = nil
	local avBtn = makeTopBarCircleButton("TopBarAvatarShopButton", 2, function(bg: Color3)
		if shirtCollarRef then
			shirtCollarRef.BackgroundColor3 = bg
		end
	end)
	do
		local shirtHolder = Instance.new("Frame")
		shirtHolder.Name = "ShirtVectorIcon"
		shirtHolder.AnchorPoint = Vector2.new(0.5, 0.5)
		shirtHolder.Position = UDim2.fromScale(0.5, 0.51)
		shirtHolder.Size = UDim2.fromScale(0.56, 0.56)
		shirtHolder.BackgroundTransparency = 1
		shirtHolder.Active = false
		shirtHolder.Interactable = false
		shirtHolder.Parent = avBtn

		-- Torso
		local torso = Instance.new("Frame")
		torso.AnchorPoint = Vector2.new(0.5, 0)
		torso.Position = UDim2.fromScale(0.5, 0.14)
		torso.Size = UDim2.fromScale(0.54, 0.76)
		torso.BackgroundColor3 = Color3.new(1, 1, 1)
		torso.BorderSizePixel = 0
		torso.Active = false
		torso.Interactable = false
		torso.Parent = shirtHolder
		makeCorner(torso, 3)

		-- Left & Right Sleeves
		local sleeveL = Instance.new("Frame")
		sleeveL.AnchorPoint = Vector2.new(0.5, 0.5)
		sleeveL.Position = UDim2.fromScale(0.18, 0.30)
		sleeveL.Size = UDim2.fromScale(0.32, 0.28)
		sleeveL.Rotation = -28
		sleeveL.BackgroundColor3 = Color3.new(1, 1, 1)
		sleeveL.BorderSizePixel = 0
		sleeveL.Active = false
		sleeveL.Interactable = false
		sleeveL.Parent = shirtHolder
		makeCorner(sleeveL, 3)

		local sleeveR = Instance.new("Frame")
		sleeveR.AnchorPoint = Vector2.new(0.5, 0.5)
		sleeveR.Position = UDim2.fromScale(0.82, 0.30)
		sleeveR.Size = UDim2.fromScale(0.32, 0.28)
		sleeveR.Rotation = 28
		sleeveR.BackgroundColor3 = Color3.new(1, 1, 1)
		sleeveR.BorderSizePixel = 0
		sleeveR.Active = false
		sleeveR.Interactable = false
		sleeveR.Parent = shirtHolder
		makeCorner(sleeveR, 3)

		-- Collar Cutout
		local collar = Instance.new("Frame")
		collar.AnchorPoint = Vector2.new(0.5, 0.5)
		collar.Position = UDim2.fromScale(0.5, 0.14)
		collar.Size = UDim2.fromScale(0.24, 0.20)
		collar.BackgroundColor3 = UNIBAR_BG
		collar.BorderSizePixel = 0
		collar.ZIndex = 3
		collar.Active = false
		collar.Interactable = false
		collar.Parent = shirtHolder
		makeCorner(collar, 999)
		shirtCollarRef = collar
	end
	avatarShopTopBtn = avBtn

	-- Day / Night Toggle Circle Button (moved to Top-Right corner of TopBar)
	local moonCutoutRef: Frame? = nil
	local dnBtn = makeTopBarCircleButton("TopBarDayNightButton", 3, function(bg: Color3)
		if moonCutoutRef then
			moonCutoutRef.BackgroundColor3 = bg
		end
	end)
	dnBtn.AnchorPoint = Vector2.new(1, 0)
	dnBtn.Position = UDim2.new(1, -8, 0, 4)
	dnBtn.Parent = topBarGui

	local sunHolder = Instance.new("Frame")
	sunHolder.Name = "SunVectorIcon"
	sunHolder.AnchorPoint = Vector2.new(0.5, 0.5)
	sunHolder.Position = UDim2.fromScale(0.5, 0.5)
	sunHolder.Size = UDim2.fromScale(0.56, 0.56)
	sunHolder.BackgroundTransparency = 1
	sunHolder.Active = false
	sunHolder.Interactable = false
	sunHolder.Parent = dnBtn

	for _, rot in ipairs({ 0, 45, 90, 135 }) do
		local ray = Instance.new("Frame")
		ray.AnchorPoint = Vector2.new(0.5, 0.5)
		ray.Position = UDim2.fromScale(0.5, 0.5)
		ray.Size = UDim2.fromScale(0.14, 0.98)
		ray.Rotation = rot
		ray.BackgroundColor3 = Color3.fromRGB(255, 214, 78)
		ray.BorderSizePixel = 0
		ray.ZIndex = 2
		ray.Active = false
		ray.Interactable = false
		ray.Parent = sunHolder
		local rc = Instance.new("UICorner")
		rc.CornerRadius = UDim.new(1, 0)
		rc.Parent = ray
	end

	local sunRingGap = Instance.new("Frame")
	sunRingGap.AnchorPoint = Vector2.new(0.5, 0.5)
	sunRingGap.Position = UDim2.fromScale(0.5, 0.5)
	sunRingGap.Size = UDim2.fromScale(0.62, 0.62)
	sunRingGap.BackgroundColor3 = UNIBAR_BG
	sunRingGap.BorderSizePixel = 0
	sunRingGap.ZIndex = 3
	sunRingGap.Active = false
	sunRingGap.Interactable = false
	sunRingGap.Parent = sunHolder
	makeCorner(sunRingGap, 999)

	local sunCore = Instance.new("Frame")
	sunCore.AnchorPoint = Vector2.new(0.5, 0.5)
	sunCore.Position = UDim2.fromScale(0.5, 0.5)
	sunCore.Size = UDim2.fromScale(0.48, 0.48)
	sunCore.BackgroundColor3 = Color3.fromRGB(255, 224, 98)
	sunCore.BorderSizePixel = 0
	sunCore.ZIndex = 4
	sunCore.Active = false
	sunCore.Interactable = false
	sunCore.Parent = sunHolder
	makeCorner(sunCore, 999)

	local sunsetHolder = Instance.new("Frame")
	sunsetHolder.Name = "SunsetVectorIcon"
	sunsetHolder.AnchorPoint = Vector2.new(0.5, 0.5)
	sunsetHolder.Position = UDim2.fromScale(0.5, 0.5)
	sunsetHolder.Size = UDim2.fromScale(0.62, 0.62)
	sunsetHolder.BackgroundTransparency = 1
	sunsetHolder.Visible = false
	sunsetHolder.Active = false
	sunsetHolder.Interactable = false
	sunsetHolder.Parent = dnBtn

	local sunsetSun = Instance.new("Frame")
	sunsetSun.AnchorPoint = Vector2.new(0.5, 0.5)
	sunsetSun.Position = UDim2.fromScale(0.5, 0.42)
	sunsetSun.Size = UDim2.fromScale(0.56, 0.56)
	sunsetSun.BackgroundColor3 = Color3.fromRGB(255, 146, 56)
	sunsetSun.BorderSizePixel = 0
	sunsetSun.ZIndex = 2
	sunsetSun.Active = false
	sunsetSun.Interactable = false
	sunsetSun.Parent = sunsetHolder
	makeCorner(sunsetSun, 999)

	local sunsetBar = Instance.new("Frame")
	sunsetBar.AnchorPoint = Vector2.new(0.5, 0.5)
	sunsetBar.Position = UDim2.fromScale(0.5, 0.72)
	sunsetBar.Size = UDim2.fromScale(0.88, 0.16)
	sunsetBar.BackgroundColor3 = Color3.fromRGB(255, 206, 98)
	sunsetBar.BorderSizePixel = 0
	sunsetBar.ZIndex = 3
	sunsetBar.Active = false
	sunsetBar.Interactable = false
	sunsetBar.Parent = sunsetHolder
	makeCorner(sunsetBar, 999)

	local moonHolder = Instance.new("Frame")
	moonHolder.Name = "MoonVectorIcon"
	moonHolder.AnchorPoint = Vector2.new(0.5, 0.5)
	moonHolder.Position = UDim2.fromScale(0.5, 0.5)
	moonHolder.Size = UDim2.fromScale(0.54, 0.54)
	moonHolder.BackgroundTransparency = 1
	moonHolder.Visible = false
	moonHolder.Active = false
	moonHolder.Interactable = false
	moonHolder.Parent = dnBtn

	local moonBody = Instance.new("Frame")
	moonBody.AnchorPoint = Vector2.new(0.5, 0.5)
	moonBody.Position = UDim2.fromScale(0.46, 0.52)
	moonBody.Size = UDim2.fromScale(0.76, 0.76)
	moonBody.BackgroundColor3 = Color3.fromRGB(168, 212, 255)
	moonBody.BorderSizePixel = 0
	moonBody.ZIndex = 2
	moonBody.Active = false
	moonBody.Interactable = false
	moonBody.Parent = moonHolder
	makeCorner(moonBody, 999)

	local moonCutout = Instance.new("Frame")
	moonCutout.AnchorPoint = Vector2.new(0.5, 0.5)
	moonCutout.Position = UDim2.fromScale(0.64, 0.36)
	moonCutout.Size = UDim2.fromScale(0.64, 0.64)
	moonCutout.BackgroundColor3 = UNIBAR_BG
	moonCutout.BorderSizePixel = 0
	moonCutout.ZIndex = 3
	moonCutout.Active = false
	moonCutout.Interactable = false
	moonCutout.Parent = moonHolder
	makeCorner(moonCutout, 999)
	moonCutoutRef = moonCutout

	local starDot = Instance.new("Frame")
	starDot.AnchorPoint = Vector2.new(0.5, 0.5)
	starDot.Position = UDim2.fromScale(0.78, 0.24)
	starDot.Size = UDim2.fromScale(0.20, 0.20)
	starDot.Rotation = 45
	starDot.BackgroundColor3 = Color3.fromRGB(232, 244, 255)
	starDot.BorderSizePixel = 0
	starDot.ZIndex = 4
	starDot.Active = false
	starDot.Interactable = false
	starDot.Parent = moonHolder
	makeCorner(starDot, 2)

	refreshDayNightTopBtn = function(mode: string)
		sunHolder.Visible = (mode == "Day")
		sunsetHolder.Visible = (mode == "Sunset")
		moonHolder.Visible = (mode == "Night")
	end
	do
		local initSky = tostring(localPlayer:GetAttribute("Setting_skyMode") or "")
		if initSky ~= "Day" and initSky ~= "Sunset" and initSky ~= "Night" then
			initSky = if localPlayer:GetAttribute("Setting_nightMode") == true then "Night" else "Sunset"
		end
		refreshDayNightTopBtn(initSky)
	end
	dayNightTopBtn = dnBtn
end

do
	local function syncTopBarButtonSize()
		local ti = GuiService.TopbarInset
		local guiH = topBarGui.AbsoluteSize.Y
		local barH = if ti and ti.Height >= 32 and ti.Height <= 72 then ti.Height
			elseif guiH >= 32 and guiH <= 72 then guiH
			else 58
		-- Match Roblox native Unibar pill height (44px on 58px topbar, scaled cleanly on compact mobile)
		local sz = math.clamp(math.floor(barH - 12), 34, 44)
		local topY = math.max(4, barH - sz - 2)
		topBarPillRow.Size = UDim2.fromOffset(sz * 2 + 8, sz)
		topBarPillRow.Position = UDim2.fromOffset(8, topY)
		settingsTopBtn.Size = UDim2.fromOffset(sz, sz)
		avatarShopTopBtn.Size = UDim2.fromOffset(sz, sz)
		dayNightTopBtn.Size = UDim2.fromOffset(sz, sz)
		dayNightTopBtn.Position = UDim2.new(1, -8, 0, topY)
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
local toastUI: {
	stack: Frame,
	latestLabel: TextLabel,
	show: (string, Color3?) -> (),
	isVisible: () -> boolean,
}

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
	if not (okCan and canInvite and okPrompt) and toastUI then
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

local biomeTitleLbl = makeOutlinedLabel(biomeBanner, "Pine Woods", UDim2.new(1, 0, 0.56, 0), UDim2.fromScale(0, 0), Color3.new(1, 1, 1), 2.8)
biomeTitleLbl.TextXAlignment = Enum.TextXAlignment.Center
local biomeRecRow = Instance.new("Frame")
biomeRecRow.Name = "RecommendedRow"
biomeRecRow.Size = UDim2.new(1, 0, 0.42, 0)
biomeRecRow.Position = UDim2.new(0, 0, 0.56, 0)
biomeRecRow.BackgroundTransparency = 1
biomeRecRow.Parent = biomeBanner

local biomeRecLayout = Instance.new("UIListLayout")
biomeRecLayout.FillDirection = Enum.FillDirection.Horizontal
biomeRecLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
biomeRecLayout.VerticalAlignment = Enum.VerticalAlignment.Center
biomeRecLayout.SortOrder = Enum.SortOrder.LayoutOrder
biomeRecLayout.Padding = UDim.new(0, 5)
biomeRecLayout.Parent = biomeRecRow

local biomeRecPrefixLbl = makeOutlinedLabel(biomeRecRow, "Recommended:", UDim2.fromOffset(0, 22), UDim2.new(), Color3.new(1, 1, 1), 2.4)
biomeRecPrefixLbl.AutomaticSize = Enum.AutomaticSize.X
biomeRecPrefixLbl.TextScaled = false
biomeRecPrefixLbl.TextSize = 18
biomeRecPrefixLbl.LayoutOrder = 1

local biomeRecSpeedIcon = Instance.new("ImageLabel")
biomeRecSpeedIcon.Name = "SpeedIcon"
biomeRecSpeedIcon.Size = UDim2.fromOffset(20, 20)
biomeRecSpeedIcon.BackgroundTransparency = 1
biomeRecSpeedIcon.Image = RewardConfig.ICONS.Speed
biomeRecSpeedIcon.ScaleType = Enum.ScaleType.Fit
biomeRecSpeedIcon.LayoutOrder = 2
biomeRecSpeedIcon.Parent = biomeRecRow

local biomeRecLbl = makeOutlinedLabel(biomeRecRow, "50 Speed", UDim2.fromOffset(0, 22), UDim2.new(), Color3.new(1, 1, 1), 2.4)
biomeRecLbl.AutomaticSize = Enum.AutomaticSize.X
biomeRecLbl.TextScaled = false
biomeRecLbl.TextSize = 18
biomeRecLbl.RichText = true
biomeRecLbl.TextXAlignment = Enum.TextXAlignment.Left
biomeRecLbl.LayoutOrder = 3

local BIOME_BANNER_DISPLAY: { [string]: { title: string } } = {
	PineWoods = { title = "Pine Woods Zone" },
	MangroveSwamp = { title = "Swamp Zone" },
	SavannaCamp = { title = "Savanna Zone" },
	AlpinePeaks = { title = "Alpine Zone" },
	VolcanicJungle = { title = "Volcanic Zone" },
}

local function sanitizeNotifText(raw: string): string
	local out: { string } = {}
	local ok = pcall(function()
		for _, cp in utf8.codes(raw) do
			if cp == 0x2014 or cp == 0x2013 then
				table.insert(out, " - ")
			elseif cp == 0xFE0F or cp == 0x200D or cp == 0x21BA or (cp >= 0x2600 and cp <= 0x27BF) or cp >= 0x1F000 then
				-- Strip pictograph emojis and variation selectors
			else
				table.insert(out, utf8.char(cp))
			end
		end
	end)
	local s = if ok then table.concat(out) else raw
	s = string.gsub(s, "%s+", " ")
	s = string.gsub(s, "^%s+", "")
	s = string.gsub(s, "%s+$", "")
	return s
end

-- Center Top Global Event Banner Stack (clean outlined text, no rounded box background)
local eventBanner = Instance.new("Frame")
eventBanner.Name = "GlobalEventBanner"
eventBanner.AnchorPoint = Vector2.new(0.5, 0)
eventBanner.Size = UDim2.fromOffset(660, 0)
eventBanner.AutomaticSize = Enum.AutomaticSize.Y
eventBanner.Position = UDim2.new(0.5, 0, 0, 70)
eventBanner.BackgroundTransparency = 1
eventBanner.Visible = false
eventBanner.Active = false
eventBanner.Interactable = false
eventBanner.ZIndex = 20
eventBanner.Parent = gui

local eventBannerLayout = Instance.new("UIListLayout")
eventBannerLayout.FillDirection = Enum.FillDirection.Vertical
eventBannerLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
eventBannerLayout.VerticalAlignment = Enum.VerticalAlignment.Top
eventBannerLayout.Padding = UDim.new(0, 3)
eventBannerLayout.SortOrder = Enum.SortOrder.LayoutOrder
eventBannerLayout.Parent = eventBanner

local syncTopCenterOffsetFn: (() -> ())? = nil
local pushEventBannerLine: (msg: string, color: Color3?, duration: number?) -> ()
local pruneEventBannerLines: () -> ()
do
	type EventBannerEntry = {
		label: TextLabel,
		stroke: UIStroke,
		expiresAt: number,
	}
	local activeBannerLines: { EventBannerEntry } = {}
	local bannerOrder = 0

	local function syncBannerVisible()
		for i = #activeBannerLines, 1, -1 do
			if not activeBannerLines[i].label.Parent then
				table.remove(activeBannerLines, i)
			end
		end
		eventBanner.Visible = (#activeBannerLines > 0)
		if syncTopCenterOffsetFn then
			syncTopCenterOffsetFn()
		end
	end

	pruneEventBannerLines = function()
		local nowClk = os.clock()
		local changed = false
		for i = #activeBannerLines, 1, -1 do
			local ent = activeBannerLines[i]
			if not ent.label.Parent or nowClk >= ent.expiresAt then
				if ent.label.Parent then
					ent.label:Destroy()
				end
				table.remove(activeBannerLines, i)
				changed = true
			end
		end
		if changed or (eventBanner.Visible ~= (#activeBannerLines > 0)) then
			syncBannerVisible()
		end
	end

	pushEventBannerLine = function(rawMsg: string, color: Color3?, duration: number?)
		local cleanMsg = sanitizeNotifText(tostring(rawMsg or ""))
		if cleanMsg == "" then
			return
		end
		local col = if typeof(color) == "Color3" then color else Color3.fromRGB(255, 214, 64)
		local dur = math.max(1.5, tonumber(duration) or 8)

		while #activeBannerLines >= 3 do
			local oldest = table.remove(activeBannerLines, 1)
			if oldest and oldest.label.Parent then
				oldest.label:Destroy()
			end
		end

		bannerOrder += 1
		local lbl = Instance.new("TextLabel")
		lbl.Name = "EventBannerLine_" .. tostring(bannerOrder)
		lbl.LayoutOrder = bannerOrder
		lbl.Size = UDim2.new(1, 0, 0, 26)
		lbl.BackgroundTransparency = 1
		lbl.Font = Enum.Font.FredokaOne
		lbl.TextScaled = true
		lbl.Text = cleanMsg
		lbl.TextColor3 = col:Lerp(Color3.new(1, 1, 1), 0.16)
		lbl.TextTransparency = 1
		lbl.ZIndex = 20
		lbl.Active = false
		lbl.Interactable = false
		lbl.Parent = eventBanner

		local tc = Instance.new("UITextSizeConstraint")
		tc.MaxTextSize = 22
		tc.MinTextSize = 12
		tc.Parent = lbl

		local st = makeTextStroke(lbl, 2.8, Color3.fromRGB(10, 12, 18))
		st.Transparency = 1

		local entry: EventBannerEntry = {
			label = lbl,
			stroke = st,
			expiresAt = os.clock() + dur + 0.35,
		}
		table.insert(activeBannerLines, entry)
		syncBannerVisible()

		TweenService:Create(lbl, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			TextTransparency = 0,
		}):Play()
		TweenService:Create(st, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Transparency = 0,
		}):Play()

		task.delay(dur, function()
			if not lbl.Parent then
				syncBannerVisible()
				return
			end
			TweenService:Create(lbl, TweenInfo.new(0.28, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
				TextTransparency = 1,
			}):Play()
			TweenService:Create(st, TweenInfo.new(0.28, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
				Transparency = 1,
			}):Play()
			task.wait(0.30)
			if lbl.Parent then
				lbl:Destroy()
			end
			syncBannerVisible()
		end)
	end
end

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
		lbl: TextLabel,
		lblStroke: UIStroke,
		shadowLbl: TextLabel,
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
				Position = UDim2.new(0.5, 0, 0.5, -16),
			}):Play()
			TweenService:Create(entry.lbl, TweenInfo.new(0.28, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
				TextTransparency = 1,
			}):Play()
			TweenService:Create(entry.lblStroke, TweenInfo.new(0.28, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
				Transparency = 1,
			}):Play()
			TweenService:Create(entry.shadowLbl, TweenInfo.new(0.28, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
				TextTransparency = 1,
			}):Play()
			task.wait(0.30)
			if entry.serial == curSerial and entry.wrap.Parent then
				entry.wrap:Destroy()
				pruneEntries()
			end
		end)
	end

	local function showPopup(rawMsg: string, rawColor: Color3?)
		local msgStr = sanitizeNotifText(tostring(rawMsg or ""))
		if msgStr == "" then
			return
		end
		local col = if typeof(rawColor) == "Color3" then rawColor else Color3.new(1, 1, 1)
		local isWarnOrErr = (col.R > 0.85 and col.G <= 0.81 and col.B < 0.65)
		if isWarnOrErr then
			playDenySFX()
		end

		local displayMsg = msgStr

		compatLabel.Text = displayMsg
		compatLabel.TextColor3 = col

		pruneEntries()
		local newest = activeEntries[#activeEntries]
		if newest and newest.rawMsg == msgStr and newest.wrap.Parent then
			newest.serial += 1
			local curSerial = newest.serial
			newest.lbl.Text = displayMsg
			newest.lbl.TextTransparency = 0
			newest.lbl.TextColor3 = col:Lerp(Color3.new(1, 1, 1), 0.20)
			newest.lblStroke.Transparency = 0
			newest.shadowLbl.Text = displayMsg
			newest.shadowLbl.TextTransparency = 0.42
			newest.pill.Position = UDim2.fromScale(0.5, 0.5)
			newest.scale.Scale = 0.86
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

		local stackW = popupStack.AbsoluteSize.X
		local maxPillW = if stackW > 60 then math.max(240, math.floor(stackW - 16)) else 560
		local maxTextW = math.max(220, maxPillW - 16)

		orderSeq += 1
		local wrap = Instance.new("Frame")
		wrap.Name = "PopupEntry_" .. tostring(orderSeq)
		wrap.LayoutOrder = orderSeq
		wrap.Size = UDim2.new(1, 0, 0, 32)
		wrap.AutomaticSize = Enum.AutomaticSize.Y
		wrap.BackgroundTransparency = 1
		wrap.Active = false
		wrap.Interactable = false
		wrap.Parent = popupStack

		local pill = Instance.new("Frame")
		pill.Name = "PopupPill"
		pill.AnchorPoint = Vector2.new(0.5, 0.5)
		pill.Position = UDim2.fromScale(0.5, 0.5)
		pill.Size = UDim2.fromOffset(0, 0)
		pill.AutomaticSize = Enum.AutomaticSize.XY
		pill.BackgroundTransparency = 1
		pill.Active = false
		pill.Interactable = false
		pill.Parent = wrap

		local pMax = Instance.new("UISizeConstraint")
		pMax.MaxSize = Vector2.new(maxPillW, 96)
		pMax.Parent = pill

		local pScale = Instance.new("UIScale")
		pScale.Scale = 0.76
		pScale.Parent = pill

		local shadowLbl = Instance.new("TextLabel")
		shadowLbl.Name = "PopupShadow"
		shadowLbl.AutomaticSize = Enum.AutomaticSize.XY
		shadowLbl.Size = UDim2.fromOffset(0, 0)
		shadowLbl.Position = UDim2.fromOffset(0, 2)
		shadowLbl.BackgroundTransparency = 1
		shadowLbl.Font = Enum.Font.FredokaOne
		shadowLbl.TextSize = 21
		shadowLbl.TextXAlignment = Enum.TextXAlignment.Center
		shadowLbl.TextColor3 = Color3.fromRGB(0, 0, 0)
		shadowLbl.TextTransparency = 0.42
		shadowLbl.Text = displayMsg
		shadowLbl.TextWrapped = true
		shadowLbl.TextTruncate = Enum.TextTruncate.None
		shadowLbl.ZIndex = 1
		shadowLbl.Active = false
		shadowLbl.Interactable = false
		shadowLbl.Parent = pill
		local sMax = Instance.new("UISizeConstraint")
		sMax.MaxSize = Vector2.new(maxTextW, 92)
		sMax.Parent = shadowLbl

		local lbl = Instance.new("TextLabel")
		lbl.Name = "PopupText"
		lbl.AutomaticSize = Enum.AutomaticSize.XY
		lbl.Size = UDim2.fromOffset(0, 0)
		lbl.BackgroundTransparency = 1
		lbl.Font = Enum.Font.FredokaOne
		lbl.TextSize = 21
		lbl.TextXAlignment = Enum.TextXAlignment.Center
		lbl.TextColor3 = col:Lerp(Color3.new(1, 1, 1), 0.20)
		lbl.Text = displayMsg
		lbl.TextWrapped = true
		lbl.TextTruncate = Enum.TextTruncate.None
		lbl.ZIndex = 2
		lbl.Active = false
		lbl.Interactable = false
		lbl.Parent = pill
		local lblStroke = makeTextStroke(lbl, 3.2, Color3.fromRGB(10, 12, 18))
		local lblGrad = Instance.new("UIGradient")
		lblGrad.Rotation = 90
		lblGrad.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(224, 232, 244))
		lblGrad.Parent = lbl
		local lMax = Instance.new("UISizeConstraint")
		lMax.MaxSize = Vector2.new(maxTextW, 92)
		lMax.Parent = lbl

		local entry: PopupEntry = {
			rawMsg = msgStr,
			wrap = wrap,
			pill = pill,
			lbl = lbl,
			lblStroke = lblStroke,
			shadowLbl = shadowLbl,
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

-- Danger Red Edge Vignette & Bold "RUN!" Chase Banner (full edge-to-edge across all mobile safe areas)
local dangerOverlayGui = Instance.new("ScreenGui")
dangerOverlayGui.Name = "DangerOverlayHUD"
dangerOverlayGui.ResetOnSpawn = false
dangerOverlayGui.IgnoreGuiInset = true
dangerOverlayGui.ScreenInsets = Enum.ScreenInsets.None
dangerOverlayGui.ClipToDeviceSafeArea = false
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
runTint.BackgroundTransparency = 0.90
runTint.ZIndex = 1
runTint.Parent = runVignette

local runEdgeStrips: { { bar: Frame, grad: UIGradient } } = {}
do
	local edgeDefs = {
		{ size = UDim2.new(1, 0, 0.26, 0), pos = UDim2.fromScale(0, 0), rot = 90 },
		{ size = UDim2.new(1, 0, 0.26, 0), pos = UDim2.fromScale(0, 0.74), rot = 270 },
		{ size = UDim2.new(0.18, 0, 1, 0), pos = UDim2.fromScale(0, 0), rot = 0 },
		{ size = UDim2.new(0.18, 0, 1, 0), pos = UDim2.fromScale(0.82, 0), rot = 180 },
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
			NumberSequenceKeypoint.new(0.0, 0.12),
			NumberSequenceKeypoint.new(0.55, 0.68),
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
leftStack.Size = UDim2.fromOffset(160, 294)
leftStack.Position = UDim2.new(0, 14, 0.44, 0)
leftStack.BackgroundTransparency = 1
leftStack.Parent = gui

local leftUI: {
	rebirthBtn: TextButton,
	shopBtn: TextButton,
	indexBtn: TextButton,
	dailyBtn: TextButton,
	questsBtn: TextButton,
	codesBtn: TextButton,
	afkBtn: TextButton?,
	afkTimerBtn: TextButton?,
	afkTimerLbl: TextLabel?,
	rebirthBadge: Frame?,
	shopBadge: TextLabel?,
	indexBadge: TextLabel?,
	dailyBadge: TextLabel?,
	questsBadge: TextLabel?,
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
		btn.Size = UDim2.fromOffset(76, 82)
		btn.Position = UDim2.fromOffset(col * 84, row * 86)
		btn.BackgroundTransparency = 1
		btn.Text = ""
		btn.AutoButtonColor = true
		btn.Parent = leftStack

		local iconImg = Instance.new("ImageLabel")
		iconImg.Name = "Icon"
		iconImg.Size = UDim2.fromOffset(54, 54)
		iconImg.Position = UDim2.fromOffset(11, 2)
		iconImg.BackgroundTransparency = 1
		iconImg.Image = assetId
		iconImg.ScaleType = Enum.ScaleType.Fit
		iconImg.Parent = btn
		makeCorner(iconImg, 6)

		local lbl = makeOutlinedLabel(btn, labelText, UDim2.fromOffset(76, 18), UDim2.fromOffset(0, 58), Color3.new(1, 1, 1), 2.4)
		lbl.TextScaled = false
		lbl.TextSize = 14
		lbl.TextXAlignment = Enum.TextXAlignment.Center

		local badge: TextLabel? = nil
		if initialBadge ~= nil then
			local b = Instance.new("TextLabel")
			b.Name = "Badge"
			b.Size = UDim2.fromOffset(22, 22)
			b.Position = UDim2.fromOffset(50, -2)
			b.BackgroundColor3 = Color3.fromRGB(228, 38, 38)
			b.Text = initialBadge
			b.TextColor3 = Color3.new(1, 1, 1)
			b.Font = Enum.Font.FredokaOne
			b.TextScaled = true
			b.ZIndex = 3
			b.Parent = btn
			makeCorner(b, 11)
			makeStroke(b, 2.0)
			makeTextStroke(b, 1.5)
			badge = b
		end
		return btn, badge
	end

	local rebirthBtn = makeLeftIconButton("RebirthButton", RewardConfig.ICONS.Rebirth, "Rebirth", 0, 0, nil)
	local rebirthDot = Instance.new("Frame")
	rebirthDot.Name = "RebirthDotBadge"
	rebirthDot.Size = UDim2.fromOffset(16, 16)
	rebirthDot.Position = UDim2.fromOffset(52, 0)
	rebirthDot.BackgroundColor3 = Color3.fromRGB(238, 38, 48)
	rebirthDot.ZIndex = 4
	rebirthDot.Visible = false
	rebirthDot.Parent = rebirthBtn
	makeCorner(rebirthDot, 8)
	makeStroke(rebirthDot, 2.0, Color3.fromRGB(16, 18, 24))

	local shopBtn, shopBadge = makeLeftIconButton("ShopButton", RewardConfig.ICONS.Shop, "Shop", 1, 0, "!")
	local indexBtn, indexBadge = makeLeftIconButton("IndexButton", RewardConfig.ICONS.Index, "Index", 0, 1, "1")
	local dailyBtn, dailyBadge = makeLeftIconButton("DailyButton", RewardConfig.ICONS.Daily, "Daily", 1, 1, "!")
	if indexBadge then indexBadge.Visible = false end

	-- Row 3: Quests & Promo Codes (matching 2x3 Left Stack custom glossy icons)
	local questsBtn, questsBadge = makeLeftIconButton("QuestsButton", RewardConfig.ICONS.Quests, "Quests", 0, 2, "0")
	if questsBadge then
		questsBadge.BackgroundColor3 = Color3.fromRGB(46, 204, 113)
		questsBadge.Visible = false
	end
	local codesBtn = makeLeftIconButton("CodesButton", RewardConfig.ICONS.Codes, "Codes", 1, 2, nil)

	-- Slow Mode Switch Row directly below the 2x3 icons
	local slowSwitchTrack = Instance.new("TextButton")
	slowSwitchTrack.Name = "SlowModeSwitch"
	slowSwitchTrack.Size = UDim2.fromOffset(56, 26)
	slowSwitchTrack.Position = UDim2.fromOffset(4, 262)
	slowSwitchTrack.BackgroundColor3 = Color3.fromRGB(56, 72, 22)
	slowSwitchTrack.Text = ""
	slowSwitchTrack.Parent = leftStack
	makeCorner(slowSwitchTrack, 6)
	makeStroke(slowSwitchTrack, 2.0)

	local slowKnob = Instance.new("Frame")
	slowKnob.Size = UDim2.fromOffset(20, 18)
	slowKnob.Position = UDim2.fromOffset(4, 4)
	slowKnob.BackgroundColor3 = Color3.fromRGB(218, 46, 46)
	slowKnob.Active = false
	slowKnob.Interactable = false
	slowKnob.Parent = slowSwitchTrack
	makeCorner(slowKnob, 4)
	makeStroke(slowKnob, 1.8)

	local slowText = makeOutlinedLabel(leftStack, "Slow Mode", UDim2.fromOffset(92, 26), UDim2.fromOffset(66, 262), Color3.new(1, 1, 1), 2.0)
	slowText.TextScaled = false
	slowText.TextSize = 14
	slowText.TextXAlignment = Enum.TextXAlignment.Left

	local slowLabelBtn = Instance.new("TextButton")
	slowLabelBtn.Name = "SlowModeLabelButton"
	slowLabelBtn.Size = UDim2.fromOffset(92, 26)
	slowLabelBtn.Position = UDim2.fromOffset(66, 262)
	slowLabelBtn.BackgroundTransparency = 1
	slowLabelBtn.Text = ""
	slowLabelBtn.ZIndex = 4
	slowLabelBtn.Parent = leftStack

	local function updateSlowModeVisual(on: boolean)
		slowSwitchTrack.BackgroundColor3 = if on then Color3.fromRGB(48, 128, 48) else Color3.fromRGB(56, 72, 22)
		slowKnob.Position = if on then UDim2.fromOffset(32, 4) else UDim2.fromOffset(4, 4)
		slowKnob.BackgroundColor3 = if on then Color3.fromRGB(72, 224, 72) else Color3.fromRGB(218, 46, 46)
	end

	local function fireSlowModeToggle()
		localPlayer:SetAttribute("ToggleSlowModeRequest", not (localPlayer:GetAttribute("ToggleSlowModeRequest") == true))
	end

	slowSwitchTrack.MouseButton1Click:Connect(fireSlowModeToggle)
	slowLabelBtn.MouseButton1Click:Connect(fireSlowModeToggle)
	localPlayer.AttributeChanged:Connect(function(attr)
		if attr == "SlowMode" then
			updateSlowModeVisual(localPlayer:GetAttribute("SlowMode") == true)
		end
	end)
	updateSlowModeVisual(localPlayer:GetAttribute("SlowMode") == true)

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
	treadPromoStack.Size = UDim2.fromOffset(174, 200)
	treadPromoStack.Position = UDim2.new(0, 14, 0.44, 0)
	treadPromoStack.BackgroundTransparency = 1
	treadPromoStack.Visible = false
	treadPromoStack.Parent = gui

	do
		local tpLayout = Instance.new("UIListLayout")
		tpLayout.FillDirection = Enum.FillDirection.Vertical
		tpLayout.VerticalAlignment = Enum.VerticalAlignment.Center
		tpLayout.Padding = UDim.new(0, 12)
		tpLayout.SortOrder = Enum.SortOrder.LayoutOrder
		tpLayout.Parent = treadPromoStack
	end

	-- Card 1: Dismissible VIP Speed & Cash Pass Promo (Stud-Style Blue Card + Red X)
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
	applyStudOverlay(topPromoCard, 10, 0.22)

	local topCardIcon = Instance.new("ImageLabel")
	topCardIcon.Name = "TopCardSpeedIcon"
	topCardIcon.Size = UDim2.fromOffset(38, 38)
	topCardIcon.Position = UDim2.fromOffset(6, 5)
	topCardIcon.BackgroundTransparency = 1
	topCardIcon.Image = RewardConfig.ICONS.Speed
	topCardIcon.ScaleType = Enum.ScaleType.Fit
	topCardIcon.ZIndex = 2
	topCardIcon.Interactable = false
	topCardIcon.Parent = topPromoCard
	local topCardTitle = makeOutlinedLabel(topPromoCard, "VIP 1.5x Speed", UDim2.new(1, -56, 0, 20), UDim2.fromOffset(48, 4), Color3.fromRGB(162, 246, 255), 1.8)
	topCardTitle.TextXAlignment = Enum.TextXAlignment.Left
	topCardTitle.TextScaled = false
	topCardTitle.TextSize = 14
	topCardTitle.ZIndex = 2
	topCardTitle.Interactable = false
	local topCardSub = makeOutlinedLabel(topPromoCard, "+50% Cash • " .. tostring(MonetizationConfig.GAME_PASSES.VIP.priceRobux) .. " R$", UDim2.new(1, -56, 0, 16), UDim2.fromOffset(48, 25), Color3.fromRGB(255, 226, 98), 1.6)
	topCardSub.TextXAlignment = Enum.TextXAlignment.Left
	topCardSub.TextScaled = false
	topCardSub.TextSize = 11
	topCardSub.ZIndex = 2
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

	-- Card 2: Coral-Red Stud-Style "Shop" Button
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
	applyStudOverlay(treadShopBtn, 10, 0.22)
	do
		local icon = makeOutlinedLabel(treadShopBtn, "🛒", UDim2.fromOffset(32, 32), UDim2.fromOffset(16, 8), Color3.new(1, 1, 1), 1.6)
		icon.ZIndex = 2
		icon.Interactable = false
		local txt = makeOutlinedLabel(treadShopBtn, "Shop", UDim2.new(1, -56, 0, 30), UDim2.fromOffset(52, 9), Color3.new(1, 1, 1), 2.4)
		txt.TextXAlignment = Enum.TextXAlignment.Left
		txt.TextScaled = false
		txt.TextSize = 22
		txt.ZIndex = 2
		txt.Interactable = false
	end

	-- Card 3: Electric Cyan Stud-Style Multiplier Speed GamePass Card (2x -> 4x -> 16x Speed + Speed Aura)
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
	applyStudOverlay(speedPassCard, 11, 0.24)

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

	local activeSpeedPassKey = "SpeedTier1"
	local function refreshPromoPassCard()
		local ownsVip = localPlayer:GetAttribute("OwnsPass_VIP") == true
		topPromoCard.Visible = (not ownsVip) and (not promoDismissedThisVisit)

		local curTier = tonumber(localPlayer:GetAttribute("SpeedLadderTier"))
		if curTier == nil and profile then
			curTier = tonumber(profile.speedLadderTier) or 0
		end
		curTier = math.clamp(math.floor(curTier or 0), 0, #MonetizationConfig.SPEED_LADDER)
		local nextDef = MonetizationConfig.SPEED_LADDER[curTier + 1]

		if nextDef then
			activeSpeedPassKey = nextDef.key
			spTitle.Text = nextDef.name
			spSub.Text = string.format("%s (Lv.%d/%d)", nextDef.subtitle, nextDef.tier, #MonetizationConfig.SPEED_LADDER)
			spPrice.Text = "ONLY " .. tostring(nextDef.priceRobux) .. " R$"
			speedPassGrad.Color = ColorSequence.new(nextDef.topColor, nextDef.botColor)
		else
			activeSpeedPassKey = ""
			spTitle.Text = "MAX 32x!"
			spSub.Text = "Max Treadmill Speed Active"
			spPrice.Text = "OWNED ✓"
			speedPassGrad.Color = ColorSequence.new(Color3.fromRGB(98, 244, 118), Color3.fromRGB(36, 174, 62))
		end
	end

	speedPassCard.MouseButton1Click:Connect(function()
		playClickSFX()
		if activeSpeedPassKey ~= "" then
			Remotes.Get("PromptProduct"):FireServer(activeSpeedPassKey)
		else
			toastUI.show("You already unlocked MAX 32x Treadmill Speed!", Color3.fromRGB(118, 255, 148))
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
		questsBtn = questsBtn,
		codesBtn = codesBtn,
		afkBtn = nil,
		afkTimerBtn = nil,
		afkTimerLbl = nil,
		rebirthBadge = rebirthDot,
		shopBadge = shopBadge,
		indexBadge = indexBadge,
		dailyBadge = dailyBadge,
		questsBadge = questsBadge,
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

local friendLbl: TextLabel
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
	friendRow.Size = UDim2.fromOffset(0, 22)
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

	friendLbl = makeOutlinedLabel(friendRow, "Friend Boost: +0%", UDim2.fromOffset(0, 18), UDim2.fromOffset(0, 0), Color3.fromRGB(244, 247, 252), 1.8)
	friendLbl.LayoutOrder = 1
	friendLbl.AutomaticSize = Enum.AutomaticSize.X
	friendLbl.TextScaled = false
	friendLbl.TextSize = 13
	friendLbl.Active = false
	friendLbl.Interactable = false

	local friendPlusBtn = Instance.new("ImageButton")
	friendPlusBtn.Name = "FriendInviteButton"
	friendPlusBtn.LayoutOrder = 2
	friendPlusBtn.Size = UDim2.fromOffset(22, 22)
	friendPlusBtn.BackgroundTransparency = 1
	friendPlusBtn.Image = RewardConfig.ICONS.Invite
	friendPlusBtn.ScaleType = Enum.ScaleType.Fit
	friendPlusBtn.AutoButtonColor = true
	friendPlusBtn.Parent = friendRow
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
	speedRow.Size = UDim2.fromOffset(0, 30)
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
	speedIconBtn.Size = UDim2.fromOffset(30, 30)
	speedIconBtn.BackgroundTransparency = 1
	speedIconBtn.Text = ""
	speedIconBtn.Parent = speedRow
	local speedIconImg = Instance.new("ImageLabel")
	speedIconImg.Name = "IconImg"
	speedIconImg.Size = UDim2.fromOffset(28, 28)
	speedIconImg.Position = UDim2.fromOffset(1, 1)
	speedIconImg.BackgroundTransparency = 1
	speedIconImg.Image = RewardConfig.ICONS.Speed
	speedIconImg.ScaleType = Enum.ScaleType.Fit
	speedIconImg.Interactable = false
	speedIconImg.Parent = speedIconBtn
	local speedPlus = Instance.new("TextLabel")
	speedPlus.Size = UDim2.fromOffset(11, 11)
	speedPlus.Position = UDim2.fromOffset(17, 17)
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

	-- 3. Cash Row
	cashRow = Instance.new("Frame")
	cashRow.Name = "CashRow"
	cashRow.LayoutOrder = 3
	cashRow.Size = UDim2.fromOffset(0, 30)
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

	local cashIconImg = Instance.new("ImageLabel")
	cashIconImg.Name = "CashIconImg"
	cashIconImg.LayoutOrder = 1
	cashIconImg.Size = UDim2.fromOffset(28, 28)
	cashIconImg.BackgroundTransparency = 1
	cashIconImg.Image = RewardConfig.ICONS.Cash
	cashIconImg.ScaleType = Enum.ScaleType.Fit
	cashIconImg.Active = false
	cashIconImg.Interactable = false
	cashIconImg.Parent = cashRow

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
-- 4. RIGHT 3-BUTTON VERTICAL RAIL + "MY PETS" / "CAGES" DRAWER
-- ============================================================================
local rightEdgeBtns = Instance.new("Frame")
rightEdgeBtns.Name = "RightEdgeToggles"
rightEdgeBtns.AnchorPoint = Vector2.new(1, 0.5)
rightEdgeBtns.Size = UDim2.fromOffset(76, 272)
rightEdgeBtns.Position = UDim2.new(1, -12, 0.48, 0)
rightEdgeBtns.BackgroundTransparency = 1
rightEdgeBtns.Parent = gui

local rightDrawerWrap = Instance.new("Frame")
rightDrawerWrap.Name = "RightSideDrawer"
rightDrawerWrap.AnchorPoint = Vector2.new(1, 0.5)
rightDrawerWrap.Size = UDim2.fromOffset(416, 436)
rightDrawerWrap.Position = UDim2.new(1, -98, 0.48, 0)
rightDrawerWrap.BackgroundTransparency = 1
rightDrawerWrap.Active = false
rightDrawerWrap.Visible = false
rightDrawerWrap.Parent = gui

local renderRightDrawer: () -> ()
local refreshRightDrawerMountButtons: () -> ()
do
	local railLayout = Instance.new("UIListLayout")
	railLayout.FillDirection = Enum.FillDirection.Vertical
	railLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	railLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	railLayout.Padding = UDim.new(0, 8)
	railLayout.SortOrder = Enum.SortOrder.LayoutOrder
	railLayout.Parent = rightEdgeBtns

	local function makeRightIconSlot(name: string, labelText: string, orderIdx: number, slotH: number?): (TextButton, TextLabel)
		local btn = Instance.new("TextButton")
		btn.Name = name
		btn.LayoutOrder = orderIdx
		btn.Size = UDim2.fromOffset(76, slotH or 82)
		btn.BackgroundTransparency = 1
		btn.Text = ""
		btn.AutoButtonColor = true
		btn.Parent = rightEdgeBtns

		local lbl = makeOutlinedLabel(btn, labelText, UDim2.fromOffset(76, 18), UDim2.fromOffset(0, 58), Color3.new(1, 1, 1), 2.4)
		lbl.Name = "Label"
		lbl.TextScaled = false
		lbl.TextSize = 14
		lbl.TextXAlignment = Enum.TextXAlignment.Center
		lbl.Interactable = false
		return btn, lbl
	end

	local function makeRightCircleBadge(btn: TextButton, color: Color3): TextLabel
		local b = Instance.new("TextLabel")
		b.Name = "Badge"
		b.Size = UDim2.fromOffset(22, 22)
		b.Position = UDim2.fromOffset(50, -2)
		b.BackgroundColor3 = color
		b.Text = "0"
		b.TextColor3 = Color3.new(1, 1, 1)
		b.Font = Enum.Font.FredokaOne
		b.TextScaled = true
		b.ZIndex = 4
		b.Visible = false
		b.Interactable = false
		b.Parent = btn
		makeCorner(b, 11)
		makeStroke(b, 2.0)
		makeTextStroke(b, 1.5)
		return b
	end

	-- 1. Reward (AFK Time Rewards)
	local rewardsEdgeBtn, rewardsLbl = makeRightIconSlot("RewardsEdgeButton", "Reward", 1, 84)
	rewardsLbl.Position = UDim2.fromOffset(0, 51)
	rewardsLbl.Size = UDim2.fromOffset(76, 16)
	rewardsLbl.TextSize = 13
	do
		local iconImg = Instance.new("ImageLabel")
		iconImg.Name = "Icon"
		iconImg.Size = UDim2.fromOffset(52, 52)
		iconImg.Position = UDim2.fromOffset(12, 0)
		iconImg.BackgroundTransparency = 1
		iconImg.Image = RewardConfig.ICONS.Gift
		iconImg.ScaleType = Enum.ScaleType.Fit
		iconImg.Interactable = false
		iconImg.Parent = rewardsEdgeBtn
		makeCorner(iconImg, 8)
	end
	local afkTimerLbl = makeOutlinedLabel(rewardsEdgeBtn, "01:00", UDim2.fromOffset(76, 15), UDim2.fromOffset(0, 67), Color3.fromRGB(255, 224, 98), 1.8)
	afkTimerLbl.Name = "TimerLabel"
	afkTimerLbl.TextScaled = false
	afkTimerLbl.TextSize = 11
	afkTimerLbl.Interactable = false
	local afkBadge = makeRightCircleBadge(rewardsEdgeBtn, Color3.fromRGB(46, 204, 113))
	leftUI.afkBtn = rewardsEdgeBtn
	leftUI.afkTimerBtn = rewardsEdgeBtn
	leftUI.afkTimerLbl = afkTimerLbl
	leftUI.afkBadge = afkBadge

	-- 2. Cage (Growing Crates / Cages Drawer)
	local cratesEdgeBtn = makeRightIconSlot("CratesEdgeButton", "Cage", 2, 82)
	do
		local crateEdgeImg = Instance.new("ImageLabel")
		crateEdgeImg.Name = "CrateIcon"
		crateEdgeImg.Size = UDim2.fromOffset(54, 54)
		crateEdgeImg.Position = UDim2.fromOffset(11, 2)
		crateEdgeImg.BackgroundTransparency = 1
		crateEdgeImg.ScaleType = Enum.ScaleType.Fit
		crateEdgeImg.Image = RewardConfig.ICONS.Crate
		crateEdgeImg.Interactable = false
		crateEdgeImg.Parent = cratesEdgeBtn
		makeCorner(crateEdgeImg, 8)
	end
	leftUI.cratesBadge = makeRightCircleBadge(cratesEdgeBtn, Color3.fromRGB(56, 152, 248))

	-- 3. Pets (My Pets Drawer)
	local petsEdgeBtn = makeRightIconSlot("PetsEdgeButton", "Pets", 3, 82)
	do
		local petsEdgeImg = Instance.new("ImageLabel")
		petsEdgeImg.Name = "PetsIcon"
		petsEdgeImg.Size = UDim2.fromOffset(54, 54)
		petsEdgeImg.Position = UDim2.fromOffset(11, 2)
		petsEdgeImg.BackgroundTransparency = 1
		petsEdgeImg.ScaleType = Enum.ScaleType.Fit
		petsEdgeImg.Image = RewardConfig.ICONS.Pets
		petsEdgeImg.Interactable = false
		petsEdgeImg.Parent = petsEdgeBtn
	end
	leftUI.petsBadge = makeRightCircleBadge(petsEdgeBtn, Color3.fromRGB(46, 204, 113))

	-- Collapsible "My Pets" / "Cages" Drawer (Image 1 Style)
	local drawerBox = Instance.new("Frame")
	drawerBox.Name = "DrawerBox"
	drawerBox.Size = UDim2.fromScale(1, 1)
	drawerBox.BackgroundColor3 = Color3.fromRGB(30, 36, 48)
	drawerBox.BackgroundTransparency = 0.02
	drawerBox.Parent = rightDrawerWrap
	makeCorner(drawerBox, 12)
	makeStroke(drawerBox, 3.2, Color3.fromRGB(10, 12, 18))

	local drawerHead = Instance.new("Frame")
	drawerHead.Name = "Header"
	drawerHead.Size = UDim2.new(1, 0, 0, 48)
	drawerHead.BackgroundColor3 = Color3.new(1, 1, 1)
	drawerHead.ClipsDescendants = true
	drawerHead.Parent = drawerBox
	makeCorner(drawerHead, 10)
	makeStroke(drawerHead, 2.4, Color3.fromRGB(10, 12, 18))
	makeGradient(drawerHead, Color3.fromRGB(78, 202, 255), Color3.fromRGB(26, 136, 240), 90)

	local drawerHeadIcon = Instance.new("ImageLabel")
	drawerHeadIcon.Name = "HeaderIcon"
	drawerHeadIcon.Size = UDim2.fromOffset(34, 34)
	drawerHeadIcon.Position = UDim2.fromOffset(10, 7)
	drawerHeadIcon.BackgroundTransparency = 1
	drawerHeadIcon.ScaleType = Enum.ScaleType.Fit
	drawerHeadIcon.Image = RewardConfig.ICONS.Pets
	drawerHeadIcon.Interactable = false
	drawerHeadIcon.Parent = drawerHead
	local drawerTitleLbl = makeOutlinedLabel(drawerHead, "My Pets", UDim2.fromOffset(116, 30), UDim2.fromOffset(46, 9), Color3.new(1, 1, 1), 2.6)
	drawerTitleLbl.TextXAlignment = Enum.TextXAlignment.Left
	drawerTitleLbl.TextScaled = false
	drawerTitleLbl.TextSize = 21
	drawerTitleLbl.TextTruncate = Enum.TextTruncate.AtEnd

	local drawerTopActionBtn = Instance.new("TextButton")
	drawerTopActionBtn.Name = "TopActionBtn"
	drawerTopActionBtn.Size = UDim2.fromOffset(44, 28)
	drawerTopActionBtn.Position = UDim2.new(1, -156, 0.5, -14)
	drawerTopActionBtn.BackgroundColor3 = Color3.fromRGB(224, 152, 28)
	drawerTopActionBtn.Text = "+Cap"
	drawerTopActionBtn.TextColor3 = Color3.new(1, 1, 1)
	drawerTopActionBtn.Font = Enum.Font.FredokaOne
	drawerTopActionBtn.TextScaled = true
	drawerTopActionBtn.Parent = drawerHead
	makeCorner(drawerTopActionBtn, 7)
	makeStroke(drawerTopActionBtn, 1.8)
	makeTextStroke(drawerTopActionBtn, 1.5)
	do
		local c = Instance.new("UITextSizeConstraint")
		c.MinTextSize = 8
		c.MaxTextSize = 12
		c.Parent = drawerTopActionBtn
	end

	local drawerCountPill = Instance.new("TextLabel")
	drawerCountPill.Name = "CountPill"
	drawerCountPill.Size = UDim2.fromOffset(60, 32)
	drawerCountPill.Position = UDim2.new(1, -106, 0.5, -16)
	drawerCountPill.BackgroundColor3 = Color3.fromRGB(18, 46, 86)
	drawerCountPill.Text = "0/8"
	drawerCountPill.TextColor3 = Color3.fromRGB(255, 214, 64)
	drawerCountPill.Font = Enum.Font.FredokaOne
	drawerCountPill.TextSize = 15
	drawerCountPill.Parent = drawerHead
	makeCorner(drawerCountPill, 8)
	makeStroke(drawerCountPill, 2.0, Color3.fromRGB(10, 12, 18))
	makeTextStroke(drawerCountPill, 1.6)

	local drawerCloseBtn = Instance.new("TextButton")
	drawerCloseBtn.Name = "CloseBtn"
	drawerCloseBtn.Size = UDim2.fromOffset(34, 34)
	drawerCloseBtn.Position = UDim2.new(1, -40, 0.5, -17)
	drawerCloseBtn.BackgroundColor3 = Color3.new(1, 1, 1)
	drawerCloseBtn.Text = "X"
	drawerCloseBtn.TextColor3 = Color3.new(1, 1, 1)
	drawerCloseBtn.Font = Enum.Font.FredokaOne
	drawerCloseBtn.TextSize = 18
	drawerCloseBtn.Parent = drawerHead
	makeCorner(drawerCloseBtn, 8)
	makeStroke(drawerCloseBtn, 2.2)
	makeTextStroke(drawerCloseBtn, 1.8)
	makeGradient(drawerCloseBtn, Color3.fromRGB(255, 102, 102), Color3.fromRGB(204, 38, 48))

	local cageAutoToggleBar = Instance.new("Frame")
	cageAutoToggleBar.Name = "CageAutoToggleBar"
	cageAutoToggleBar.Size = UDim2.new(1, -14, 0, 34)
	cageAutoToggleBar.Position = UDim2.fromOffset(7, 54)
	cageAutoToggleBar.BackgroundTransparency = 1
	cageAutoToggleBar.Visible = false
	cageAutoToggleBar.Parent = drawerBox

	local autoUnboxDrawerBtn = Instance.new("TextButton")
	autoUnboxDrawerBtn.Name = "AutoUnboxToggleBtn"
	autoUnboxDrawerBtn.Size = UDim2.new(0.5, -3, 1, 0)
	autoUnboxDrawerBtn.Position = UDim2.fromOffset(0, 0)
	autoUnboxDrawerBtn.BackgroundColor3 = Color3.fromRGB(34, 178, 86)
	autoUnboxDrawerBtn.Text = "⚡ Auto-Unbox: ON"
	autoUnboxDrawerBtn.TextColor3 = Color3.new(1, 1, 1)
	autoUnboxDrawerBtn.Font = Enum.Font.FredokaOne
	autoUnboxDrawerBtn.TextScaled = true
	autoUnboxDrawerBtn.Parent = cageAutoToggleBar
	makeCorner(autoUnboxDrawerBtn, 8)
	makeStroke(autoUnboxDrawerBtn, 1.8)
	makeTextStroke(autoUnboxDrawerBtn, 1.5)
	do
		local c = Instance.new("UITextSizeConstraint")
		c.MinTextSize = 8
		c.MaxTextSize = 12
		c.Parent = autoUnboxDrawerBtn
	end

	local autoCollectDrawerBtn = Instance.new("TextButton")
	autoCollectDrawerBtn.Name = "AutoCollectToggleBtn"
	autoCollectDrawerBtn.Size = UDim2.new(0.5, -3, 1, 0)
	autoCollectDrawerBtn.Position = UDim2.new(0.5, 3, 0, 0)
	autoCollectDrawerBtn.BackgroundColor3 = Color3.fromRGB(34, 178, 86)
	autoCollectDrawerBtn.Text = "💰 Auto-Collect: ON"
	autoCollectDrawerBtn.TextColor3 = Color3.new(1, 1, 1)
	autoCollectDrawerBtn.Font = Enum.Font.FredokaOne
	autoCollectDrawerBtn.TextScaled = true
	autoCollectDrawerBtn.Parent = cageAutoToggleBar
	makeCorner(autoCollectDrawerBtn, 8)
	makeStroke(autoCollectDrawerBtn, 1.8)
	makeTextStroke(autoCollectDrawerBtn, 1.5)
	do
		local c = Instance.new("UITextSizeConstraint")
		c.MinTextSize = 8
		c.MaxTextSize = 12
		c.Parent = autoCollectDrawerBtn
	end

	local function refreshCageAutoToggleButtons()
		local ownsAuto = localPlayer:GetAttribute("OwnsPass_AutoUnboxCollect") == true
		local s = if profile and type(profile.settings) == "table" then (profile.settings :: any) else nil
		local unboxOn = not s or s.autoUnboxEnabled ~= false
		local collectOn = not s or s.autoCollectEnabled ~= false

		if ownsAuto then
			autoUnboxDrawerBtn.Text = if unboxOn then "⚡ Auto-Unbox: ON" else "⚡ Auto-Unbox: OFF"
			autoUnboxDrawerBtn.BackgroundColor3 = if unboxOn then Color3.fromRGB(34, 178, 86) else Color3.fromRGB(168, 52, 58)
			autoCollectDrawerBtn.Text = if collectOn then "💰 Auto-Collect: ON" else "💰 Auto-Collect: OFF"
			autoCollectDrawerBtn.BackgroundColor3 = if collectOn then Color3.fromRGB(34, 178, 86) else Color3.fromRGB(168, 52, 58)
		else
			autoUnboxDrawerBtn.Text = "🔒 Auto-Unbox"
			autoUnboxDrawerBtn.BackgroundColor3 = Color3.fromRGB(178, 122, 24)
			autoCollectDrawerBtn.Text = "🔒 Auto-Collect"
			autoCollectDrawerBtn.BackgroundColor3 = Color3.fromRGB(178, 122, 24)
		end
	end

	autoUnboxDrawerBtn.MouseButton1Click:Connect(function()
		playClickSFX()
		if localPlayer:GetAttribute("OwnsPass_AutoUnboxCollect") ~= true then
			Remotes.Get("PromptGamePass"):FireServer("AutoUnboxCollect")
			return
		end
		if not profile or type(profile.settings) ~= "table" then return end
		local nextVal = not ((profile.settings :: any).autoUnboxEnabled ~= false)
		;(profile.settings :: any).autoUnboxEnabled = nextVal
		Remotes.Get("UpdateSettings"):FireServer({ autoUnboxEnabled = nextVal })
		refreshCageAutoToggleButtons()
		toastUI.show(if nextVal then "Auto-Unbox Enabled" else "Auto-Unbox Disabled", if nextVal then Color3.fromRGB(84, 245, 148) else Color3.fromRGB(255, 168, 82))
	end)

	autoCollectDrawerBtn.MouseButton1Click:Connect(function()
		playClickSFX()
		if localPlayer:GetAttribute("OwnsPass_AutoUnboxCollect") ~= true then
			Remotes.Get("PromptGamePass"):FireServer("AutoUnboxCollect")
			return
		end
		if not profile or type(profile.settings) ~= "table" then return end
		local nextVal = not ((profile.settings :: any).autoCollectEnabled ~= false)
		;(profile.settings :: any).autoCollectEnabled = nextVal
		Remotes.Get("UpdateSettings"):FireServer({ autoCollectEnabled = nextVal })
		refreshCageAutoToggleButtons()
		toastUI.show(if nextVal then "Auto-Collect Enabled" else "Auto-Collect Disabled", if nextVal then Color3.fromRGB(84, 245, 148) else Color3.fromRGB(255, 168, 82))
	end)

	localPlayer:GetAttributeChangedSignal("OwnsPass_AutoUnboxCollect"):Connect(refreshCageAutoToggleButtons)

	local drawerScroll = Instance.new("ScrollingFrame")
	drawerScroll.Size = UDim2.new(1, -14, 1, -126)
	drawerScroll.Position = UDim2.fromOffset(7, 54)
	drawerScroll.BackgroundTransparency = 1
	drawerScroll.ScrollBarThickness = 5
	drawerScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	drawerScroll.CanvasSize = UDim2.fromScale(0, 0)
	drawerScroll.Parent = drawerBox

	local drawerListLayout = Instance.new("UIListLayout")
	drawerListLayout.Padding = UDim.new(0, 8)
	drawerListLayout.SortOrder = Enum.SortOrder.LayoutOrder
	drawerListLayout.Parent = drawerScroll

	local drawerFooter = Instance.new("Frame")
	drawerFooter.Name = "Footer"
	drawerFooter.Size = UDim2.new(1, -14, 0, 66)
	drawerFooter.Position = UDim2.new(0, 7, 1, -68)
	drawerFooter.BackgroundTransparency = 1
	drawerFooter.Parent = drawerBox

	do
		local noteLbl = makeOutlinedLabel(drawerFooter, "Your pet keeps earning money while you ride it!", UDim2.new(1, 0, 0, 16), UDim2.fromOffset(0, 0), Color3.fromRGB(168, 255, 118), 1.6)
		noteLbl.TextScaled = false
		noteLbl.TextSize = 11
		noteLbl.TextTruncate = Enum.TextTruncate.AtEnd
		noteLbl.Interactable = false
	end

	local footerButtons = Instance.new("Frame")
	footerButtons.Name = "FooterButtons"
	footerButtons.Position = UDim2.fromOffset(0, 20)
	footerButtons.Size = UDim2.new(1, 0, 0, 42)
	footerButtons.BackgroundTransparency = 1
	footerButtons.Parent = drawerFooter

	do
		local fbLayout = Instance.new("UIListLayout")
		fbLayout.FillDirection = Enum.FillDirection.Horizontal
		fbLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
		fbLayout.VerticalAlignment = Enum.VerticalAlignment.Center
		fbLayout.Padding = UDim.new(0, 4)
		fbLayout.SortOrder = Enum.SortOrder.LayoutOrder
		fbLayout.Parent = footerButtons
	end

	local function makeFooterBtn(name: string, orderIdx: number, text: string, cTop: Color3, cBot: Color3): (TextButton, UIGradient)
		local b = Instance.new("TextButton")
		b.Name = name
		b.LayoutOrder = orderIdx
		b.Size = UDim2.fromOffset(90, 40)
		b.BackgroundColor3 = Color3.new(1, 1, 1)
		b.Text = ""
		b.Parent = footerButtons
		makeCorner(b, 9)
		makeStroke(b, 2.2)
		local g = makeGradient(b, cTop, cBot)

		local lbl = Instance.new("TextLabel")
		lbl.Name = "BtnLabel"
		lbl.Size = UDim2.new(1, -8, 0.76, 0)
		lbl.Position = UDim2.new(0, 4, 0.12, 0)
		lbl.BackgroundTransparency = 1
		lbl.Text = text
		lbl.TextColor3 = Color3.new(1, 1, 1)
		lbl.Font = Enum.Font.FredokaOne
		lbl.TextScaled = true
		lbl.TextWrapped = false
		lbl.ZIndex = 2
		lbl.Interactable = false
		lbl.Parent = b
		local szCap = Instance.new("UITextSizeConstraint")
		szCap.Name = "SizeCap"
		szCap.MinTextSize = 10
		szCap.MaxTextSize = 15
		szCap.Parent = lbl
		makeTextStroke(lbl, 1.8, Color3.fromRGB(10, 12, 16))
		return b, g
	end

	local equipBestBtn = makeFooterBtn("EquipBestButton", 1, "EQUIP BEST", Color3.fromRGB(116, 242, 72), Color3.fromRGB(43, 184, 32))
	local unequipAllBtn = makeFooterBtn("UnequipAllButton", 2, "UNEQUIP ALL", Color3.fromRGB(255, 96, 96), Color3.fromRGB(204, 42, 54))
	local rideBestBtn = makeFooterBtn("RideBestButton", 3, "RIDE BEST", Color3.fromRGB(255, 213, 74), Color3.fromRGB(230, 153, 24))
	local stopRidingBtn = makeFooterBtn("StopRidingButton", 4, "STOP RIDING", Color3.fromRGB(255, 102, 102), Color3.fromRGB(196, 34, 44))
	leftUI.managePetsBtn = nil

	unequipAllBtn.MouseButton1Click:Connect(function()
		playClickSFX()
		Remotes.Get("UnequipPenAnimal"):FireServer("__ALL__")
	end)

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

	local function refreshRideBestButtons()
		local activeMountUid = tostring(localPlayer:GetAttribute("MountedAnimalUid") or "")
		local isVeh = localPlayer:GetAttribute("IsRidingVehicle") == true
		local isRidingAny = (activeMountUid ~= "") or isVeh
		local hasPets = getBestRideablePetUid() ~= nil
		local rideLbl = rideBestBtn:FindFirstChild("BtnLabel")
		if rideLbl and rideLbl:IsA("TextLabel") then
			rideLbl.Text = if hasPets then "RIDE BEST" else "RIDE CAR"
		end
		stopRidingBtn.Visible = isRidingAny
		stopRidingBtn.BackgroundTransparency = 0
		local btnSize = if isRidingAny then UDim2.new(0.25, -4, 0, 40) else UDim2.new(1 / 3, -4, 0, 40)
		local maxTxtSz = if isRidingAny then 13 else 15
		for _, btn in ipairs({ equipBestBtn, unequipAllBtn, rideBestBtn, stopRidingBtn }) do
			btn.Size = btnSize
			local lbl = btn:FindFirstChild("BtnLabel")
			local cap = if lbl then lbl:FindFirstChild("SizeCap") else nil
			if cap and cap:IsA("UITextSizeConstraint") then
				cap.MaxTextSize = maxTxtSz
			end
		end
	end
	leftUI.refreshRideBest = refreshRideBestButtons
	refreshRideBestButtons()

	rideBestBtn.MouseButton1Click:Connect(function()
		playClickSFX()
		local bestUid = getBestRideablePetUid()
		if bestUid then
			Remotes.Get("MountAnimal"):FireServer(bestUid)
		else
			localPlayer:SetAttribute("ToggleVehicleRequest", not (localPlayer:GetAttribute("ToggleVehicleRequest") == true))
		end
	end)

	stopRidingBtn.MouseButton1Click:Connect(function()
		playClickSFX()
		if tostring(localPlayer:GetAttribute("MountedAnimalUid") or "") ~= "" then
			Remotes.Get("MountAnimal"):FireServer("")
		end
		if localPlayer:GetAttribute("IsRidingVehicle") == true then
			localPlayer:SetAttribute("ToggleVehicleRequest", not (localPlayer:GetAttribute("ToggleVehicleRequest") == true))
		end
	end)

	type ActivePetCardEntry = {
		uid: string,
		card: Frame,
		vpWrap: Frame,
		vpSig: string,
		incLbl: TextLabel,
		speedTxt: TextLabel,
		rideGrad: UIGradient,
		rideLbl: TextLabel,
		isMounted: boolean,
	}
	local activePetCardsByUid: { [string]: ActivePetCardEntry } = {}
	local RIDE_GRAD_STOP = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 102, 102)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(204, 38, 48)),
	})
	local RIDE_GRAD_GO = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(102, 238, 84)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(48, 192, 52)),
	})

	local function applyMountStateToCard(entry: ActivePetCardEntry, mounted: boolean)
		entry.isMounted = mounted
		entry.rideLbl.Text = if mounted then "STOP" else "RIDE"
		entry.rideGrad.Color = if mounted then RIDE_GRAD_STOP else RIDE_GRAD_GO
	end

	refreshRightDrawerMountButtons = function()
		if drawerCollapsed or drawerMode ~= "Active" then
			return
		end
		local activeMountUid = tostring(localPlayer:GetAttribute("MountedAnimalUid") or "")
		for uid, entry in pairs(activePetCardsByUid) do
			if entry.card.Parent then
				applyMountStateToCard(entry, activeMountUid == uid)
			else
				activePetCardsByUid[uid] = nil
			end
		end
		refreshRideBestButtons()
	end

	renderRightDrawer = function()
	if drawerCollapsed then
		leftUI.drawerDirty = true
		return
	end
	leftUI.drawerDirty = false
	if not profile then
		for _, ch in ipairs(drawerScroll:GetChildren()) do
			if not ch:IsA("UIListLayout") then ch:Destroy() end
		end
		table.clear(activePetCardsByUid)
		return
	end

	if drawerMode == "Active" then
		drawerHeadIcon.Image = RewardConfig.ICONS.Pets
		drawerTitleLbl.Text = "My Pets"
		drawerCountPill.Text = string.format("%d/%d", #profile.roamingAnimalUids, profile.penCapacity)
		drawerTopActionBtn.Text = "+Cap"
		drawerTopActionBtn.BackgroundColor3 = Color3.fromRGB(224, 152, 28)
		drawerFooter.Visible = true
		cageAutoToggleBar.Visible = false
		drawerScroll.Position = UDim2.fromOffset(7, 54)
		drawerScroll.Size = UDim2.new(1, -14, 1, -126)

		-- Remove any non-pet cards (e.g. switching from Crates tab)
		for _, ch in ipairs(drawerScroll:GetChildren()) do
			if not ch:IsA("UIListLayout") then
				local cardUid = ch:GetAttribute("ActivePetCardUid")
				if type(cardUid) ~= "string" or not activePetCardsByUid[cardUid] then
					ch:Destroy()
				end
			end
		end

		local wantedUids: { [string]: boolean } = {}
		local activeMountUid = tostring(localPlayer:GetAttribute("MountedAnimalUid") or "")
		for idx, uid in ipairs(profile.roamingAnimalUids) do
			local animal = profile.inventoryAnimals[uid]
			if animal then
				wantedUids[uid] = true
				local spec = AnimalConfig.GetById(animal.speciesId)
				local inc = AnimalConfig.ComputeIncomePerSec(animal)
				local mountMult = AnimalConfig.ComputeMountSpeedStats(animal.speciesId, animal.sizeRatio, animal.mutation)
				local rarCol = if spec then (GameConfig.RARITY_COLORS[spec.rarity] or Color3.fromRGB(120, 190, 255)) else Color3.fromRGB(120, 190, 255)
				local isMounted = (activeMountUid == uid)
				local vpSig = tostring(animal.speciesId) .. "|" .. tostring(animal.mutation)

				local existing = activePetCardsByUid[uid]
				if existing and existing.card.Parent then
					existing.card.LayoutOrder = idx
					existing.incLbl.Text = FormatUtil.Number(inc) .. "/s"
					existing.speedTxt.Text = FormatUtil.Multiplier(mountMult) .. "x Speed"
					applyMountStateToCard(existing, isMounted)
					if existing.vpSig ~= vpSig then
						existing.vpSig = vpSig
						setViewportThumbnail(existing.vpWrap, function()
							return AnimalVisualBuilder.BuildViewportAnimalClone(animal.speciesId, animal.mutation)
						end)
					end
				else
					local card = Instance.new("Frame")
					card.Name = "PetCard_" .. uid
					card.LayoutOrder = idx
					card:SetAttribute("ActivePetCardUid", uid)
					card.Size = UDim2.new(1, -4, 0, 98)
					card.BackgroundColor3 = Color3.fromRGB(56, 66, 88)
					card.BackgroundTransparency = 0.02
					card.Parent = drawerScroll
					makeCorner(card, 10)
					makeStroke(card, 2.2, Color3.fromRGB(14, 18, 28))

					local iconHolder = Instance.new("Frame")
					iconHolder.Size = UDim2.fromOffset(58, 58)
					iconHolder.Position = UDim2.fromOffset(6, 6)
					iconHolder.BackgroundColor3 = Color3.new(1, 1, 1)
					iconHolder.Parent = card
					makeCorner(iconHolder, 8)
					makeStroke(iconHolder, 2.0, Color3.fromRGB(14, 18, 28))
					makeGradient(iconHolder, rarCol, rarCol:Lerp(Color3.fromRGB(14, 18, 28), 0.55))
					local vpWrap = Instance.new("Frame")
					vpWrap.Name = "PetViewportWrap"
					vpWrap.Size = UDim2.fromScale(1, 1)
					vpWrap.Position = UDim2.new()
					vpWrap.BackgroundTransparency = 1
					vpWrap.Interactable = false
					vpWrap.ZIndex = 2
					vpWrap.Parent = iconHolder
					setViewportThumbnail(vpWrap, function()
						return AnimalVisualBuilder.BuildViewportAnimalClone(animal.speciesId, animal.mutation)
					end)

					local nLbl = makeOutlinedLabel(card, spec and spec.name or animal.speciesId, UDim2.new(1, -242, 0, 22), UDim2.fromOffset(70, 7), rarCol:Lerp(Color3.new(1, 1, 1), 0.45), 2.2)
					nLbl.TextXAlignment = Enum.TextXAlignment.Left
					nLbl.TextScaled = false
					nLbl.TextSize = 15
					nLbl.TextTruncate = Enum.TextTruncate.AtEnd
					if spec and GameConfig.IsCosmicOrAbove(spec.rarity) then
						require(ReplicatedStorage.Modules.RarityEffects).ApplyTextEffect(nLbl, spec.rarity)
					end

					local incIcon = Instance.new("ImageLabel")
					incIcon.Name = "CashIcon"
					incIcon.Size = UDim2.fromOffset(16, 16)
					incIcon.Position = UDim2.fromOffset(70, 32)
					incIcon.BackgroundTransparency = 1
					incIcon.Image = RewardConfig.ICONS.Cash
					incIcon.ScaleType = Enum.ScaleType.Fit
					incIcon.Interactable = false
					incIcon.Parent = card

					local incLbl = makeOutlinedLabel(card, FormatUtil.Number(inc) .. "/s", UDim2.new(1, -261, 0, 18), UDim2.fromOffset(89, 31), Color3.fromRGB(122, 248, 128), 1.8)
					incLbl.TextXAlignment = Enum.TextXAlignment.Left
					incLbl.TextScaled = false
					incLbl.TextSize = 13
					incLbl.TextTruncate = Enum.TextTruncate.AtEnd

					local unequipBtn = Instance.new("TextButton")
					unequipBtn.Name = "UnequipButton"
					unequipBtn.Size = UDim2.fromOffset(76, 46)
					unequipBtn.Position = UDim2.new(1, -166, 0, 8)
					unequipBtn.BackgroundColor3 = Color3.new(1, 1, 1)
					unequipBtn.Text = ""
					unequipBtn.Parent = card
					makeCorner(unequipBtn, 9)
					makeStroke(unequipBtn, 2.2)
					makeGradient(unequipBtn, Color3.fromRGB(255, 96, 96), Color3.fromRGB(204, 42, 54))
					local uLbl = Instance.new("TextLabel")
					uLbl.Name = "BtnLabel"
					uLbl.Size = UDim2.new(1, -8, 1, 0)
					uLbl.Position = UDim2.fromOffset(4, 0)
					uLbl.BackgroundTransparency = 1
					uLbl.Text = "UNEQUIP"
					uLbl.TextColor3 = Color3.new(1, 1, 1)
					uLbl.Font = Enum.Font.FredokaOne
					uLbl.TextScaled = true
					uLbl.ZIndex = 2
					uLbl.Interactable = false
					uLbl.Parent = unequipBtn
					do
						local uCap = Instance.new("UITextSizeConstraint")
						uCap.MinTextSize = 10
						uCap.MaxTextSize = 15
						uCap.Parent = uLbl
					end
					makeTextStroke(uLbl, 1.8, Color3.fromRGB(10, 12, 16))
					unequipBtn.MouseButton1Click:Connect(function()
						playClickSFX()
						Remotes.Get("UnequipPenAnimal"):FireServer(uid)
					end)

					local rideBtn = Instance.new("TextButton")
					rideBtn.Name = "RideButton"
					rideBtn.Size = UDim2.fromOffset(76, 46)
					rideBtn.Position = UDim2.new(1, -84, 0, 8)
					rideBtn.BackgroundColor3 = Color3.new(1, 1, 1)
					rideBtn.Text = ""
					rideBtn.Parent = card
					makeCorner(rideBtn, 9)
					makeStroke(rideBtn, 2.4)
					local rideGrad = makeGradient(rideBtn, Color3.fromRGB(102, 238, 84), Color3.fromRGB(48, 192, 52))
					local rLbl = Instance.new("TextLabel")
					rLbl.Name = "BtnLabel"
					rLbl.Size = UDim2.fromScale(1, 1)
					rLbl.BackgroundTransparency = 1
					rLbl.Text = if isMounted then "STOP" else "RIDE"
					rLbl.TextColor3 = Color3.new(1, 1, 1)
					rLbl.Font = Enum.Font.FredokaOne
					rLbl.TextSize = 19
					rLbl.ZIndex = 2
					rLbl.Interactable = false
					rLbl.Parent = rideBtn
					makeTextStroke(rLbl, 2.0, Color3.fromRGB(10, 12, 16))

					local badgeRow = Instance.new("Frame")
					badgeRow.Name = "BadgeRow"
					badgeRow.Size = UDim2.new(1, -16, 0, 24)
					badgeRow.Position = UDim2.fromOffset(8, 66)
					badgeRow.BackgroundTransparency = 1
					badgeRow.Parent = card
					do
						local brLayout = Instance.new("UIListLayout")
						brLayout.FillDirection = Enum.FillDirection.Horizontal
						brLayout.VerticalAlignment = Enum.VerticalAlignment.Center
						brLayout.Padding = UDim.new(0, 6)
						brLayout.SortOrder = Enum.SortOrder.LayoutOrder
						brLayout.Parent = badgeRow
					end

					local function addStatBadge(order: number, bgCol: Color3, txt: string, iconAsset: string?): TextLabel
						local pill = Instance.new("Frame")
						pill.LayoutOrder = order
						pill.Size = UDim2.fromOffset(0, 24)
						pill.AutomaticSize = Enum.AutomaticSize.X
						pill.BackgroundColor3 = bgCol
						pill.Parent = badgeRow
						makeCorner(pill, 7)
						makeStroke(pill, 1.6, Color3.fromRGB(14, 18, 28))
						local pPad = Instance.new("UIPadding")
						pPad.PaddingLeft = UDim.new(0, 8)
						pPad.PaddingRight = UDim.new(0, 8)
						pPad.Parent = pill
						local pLay = Instance.new("UIListLayout")
						pLay.FillDirection = Enum.FillDirection.Horizontal
						pLay.VerticalAlignment = Enum.VerticalAlignment.Center
						pLay.Padding = UDim.new(0, 4)
						pLay.SortOrder = Enum.SortOrder.LayoutOrder
						pLay.Parent = pill
						if iconAsset then
							local pImg = Instance.new("ImageLabel")
							pImg.LayoutOrder = 1
							pImg.Size = UDim2.fromOffset(15, 15)
							pImg.BackgroundTransparency = 1
							pImg.Image = iconAsset
							pImg.ScaleType = Enum.ScaleType.Fit
							pImg.Interactable = false
							pImg.Parent = pill
						end
						local pTxt = Instance.new("TextLabel")
						pTxt.LayoutOrder = 2
						pTxt.Size = UDim2.fromOffset(0, 24)
						pTxt.AutomaticSize = Enum.AutomaticSize.X
						pTxt.BackgroundTransparency = 1
						pTxt.Text = txt
						pTxt.TextColor3 = Color3.new(1, 1, 1)
						pTxt.Font = Enum.Font.FredokaOne
						pTxt.TextSize = 13
						pTxt.Interactable = false
						pTxt.Parent = pill
						makeTextStroke(pTxt, 1.1, Color3.fromRGB(10, 14, 24))
						return pTxt
					end

					local speedTxt = addStatBadge(1, Color3.fromRGB(28, 128, 236), FormatUtil.Multiplier(mountMult) .. "x Speed", RewardConfig.ICONS.Speed)
					local traitText = if animal.mutation ~= "None" then ("✨ " .. animal.mutation) else ("⭐ " .. (if spec then spec.rarity else "Common"))
					addStatBadge(2, Color3.fromRGB(142, 62, 224), traitText)

					local entry: ActivePetCardEntry = {
						uid = uid,
						card = card,
						vpWrap = vpWrap,
						vpSig = vpSig,
						incLbl = incLbl,
						speedTxt = speedTxt,
						rideGrad = rideGrad,
						rideLbl = rLbl,
						isMounted = isMounted,
					}
					applyMountStateToCard(entry, isMounted)
					rideBtn.MouseButton1Click:Connect(function()
						playClickSFX()
						if entry.isMounted then
							Remotes.Get("MountAnimal"):FireServer("")
						else
							Remotes.Get("MountAnimal"):FireServer(uid)
						end
					end)
					activePetCardsByUid[uid] = entry
				end
			end
		end

		for uid, entry in pairs(activePetCardsByUid) do
			if not wantedUids[uid] then
				if entry.card.Parent then
					entry.card:Destroy()
				end
				activePetCardsByUid[uid] = nil
			end
		end
		refreshRideBestButtons()
	else
		for _, ch in ipairs(drawerScroll:GetChildren()) do
			if not ch:IsA("UIListLayout") then ch:Destroy() end
		end
		table.clear(activePetCardsByUid)
		local pendingList: { Types.CrateInstance } = {}
		for _, c in pairs(profile.pendingCrates) do
			table.insert(pendingList, c)
		end
		drawerHeadIcon.Image = RewardConfig.ICONS.Crate
		drawerTitleLbl.Text = "Cages"
		drawerCountPill.Text = tostring(#pendingList)
		drawerTopActionBtn.Text = "Open All"
		drawerTopActionBtn.BackgroundColor3 = Color3.fromRGB(202, 138, 24)
		drawerFooter.Visible = false
		cageAutoToggleBar.Visible = true
		refreshCageAutoToggleButtons()
		drawerScroll.Position = UDim2.fromOffset(7, 94)
		drawerScroll.Size = UDim2.new(1, -14, 1, -100)

		local nowUnix = math.floor(Workspace:GetServerTimeNow())
		local instantNow = (Workspace:GetAttribute("InstantUnboxParty") == true) or (localPlayer:GetAttribute("AdminInstantUnbox") == true)

		for _, crate in ipairs(pendingList) do
			local rem = math.max(0, (crate.unlockAt or 0) - nowUnix)
			local isReady = (rem <= 0) or instantNow
			local rarCol = GameConfig.RARITY_COLORS[crate.rarity] or Color3.new(1, 1, 1)
			local card = Instance.new("Frame")
			card.Name = "CrateCard_" .. crate.uid
			card:SetAttribute("CrateUnlockAt", crate.unlockAt or 0)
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

			local statusTxt = if rem <= 0
				then "READY TO OPEN!"
				elseif instantNow then "⚡ INSTANT HATCH READY!"
				else ("Ready in " .. FormatUtil.Time(rem))
			local statusCol = if rem <= 0
				then Color3.fromRGB(116, 255, 148)
				elseif instantNow then Color3.fromRGB(56, 224, 255)
				else Color3.fromRGB(215, 224, 238)
			local sLbl = makeOutlinedLabel(card, statusTxt, UDim2.new(1, -94, 0, 17), UDim2.fromOffset(14, 28), statusCol, 1.6)
			sLbl.Name = "CrateStatusLabel"
			sLbl.TextXAlignment = Enum.TextXAlignment.Left
			sLbl.TextScaled = false
			sLbl.TextSize = 12
			sLbl.TextTruncate = Enum.TextTruncate.AtEnd

			local opBtn = Instance.new("TextButton")
			opBtn.Name = "CrateOpenBtn"
			opBtn.Size = UDim2.fromOffset(70, 32)
			opBtn.Position = UDim2.new(1, -76, 0, 10)
			opBtn.BackgroundColor3 = if isReady then (if rem > 0 and instantNow then Color3.fromRGB(28, 178, 228) else Color3.fromRGB(34, 197, 94)) else Color3.fromRGB(71, 85, 105)
			opBtn.Text = if isReady then "OPEN" else FormatUtil.Time(rem)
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

local function refreshCageDrawerCooldowns()
	if drawerCollapsed or drawerMode ~= "Crates" then
		return
	end
	local nowUnix = math.floor(Workspace:GetServerTimeNow())
	local instantNow = (Workspace:GetAttribute("InstantUnboxParty") == true) or (localPlayer:GetAttribute("AdminInstantUnbox") == true)
	for _, card in ipairs(drawerScroll:GetChildren()) do
		if card:IsA("Frame") and card:GetAttribute("CrateUnlockAt") ~= nil then
			local unlockAt = tonumber(card:GetAttribute("CrateUnlockAt")) or 0
			local rem = math.max(0, unlockAt - nowUnix)
			local isReady = (rem <= 0) or instantNow
			local sLbl = card:FindFirstChild("CrateStatusLabel")
			if sLbl and sLbl:IsA("TextLabel") then
				if rem <= 0 then
					sLbl.Text = "READY TO OPEN!"
					sLbl.TextColor3 = Color3.fromRGB(116, 255, 148)
				elseif instantNow then
					sLbl.Text = "⚡ INSTANT HATCH READY!"
					sLbl.TextColor3 = Color3.fromRGB(56, 224, 255)
				else
					sLbl.Text = "Ready in " .. FormatUtil.Time(rem)
					sLbl.TextColor3 = Color3.fromRGB(215, 224, 238)
				end
			end
			local opBtn = card:FindFirstChild("CrateOpenBtn")
			if opBtn and opBtn:IsA("TextButton") then
				opBtn.Text = if isReady then "OPEN" else FormatUtil.Time(rem)
				opBtn.BackgroundColor3 = if isReady
					then (if rem > 0 and instantNow then Color3.fromRGB(28, 178, 228) else Color3.fromRGB(34, 197, 94))
					else Color3.fromRGB(71, 85, 105)
			end
		end
	end
end

Workspace:GetAttributeChangedSignal("InstantUnboxParty"):Connect(refreshCageDrawerCooldowns)
localPlayer:GetAttributeChangedSignal("AdminInstantUnbox"):Connect(refreshCageDrawerCooldowns)
task.spawn(function()
	while true do
		task.wait(1)
		refreshCageDrawerCooldowns()
	end
end)

drawerTopActionBtn.MouseButton1Click:Connect(function()
	playClickSFX()
	if drawerMode == "Active" then
		Remotes.Get("UpgradePen"):FireServer()
	elseif profile then
		local nowUnix = math.floor(Workspace:GetServerTimeNow())
		local instantNow = (Workspace:GetAttribute("InstantUnboxParty") == true) or (localPlayer:GetAttribute("AdminInstantUnbox") == true)
		local totalCount = 0
		local readyUids: { string } = {}
		local minRem: number? = nil
		for uid, c in pairs(profile.pendingCrates) do
			totalCount += 1
			local rem = math.max(0, (c.unlockAt or 0) - nowUnix)
			if rem <= 0 or instantNow then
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
		cageAutoToggleBar.Visible = (drawerMode == "Crates")
		if drawerMode == "Crates" then
			refreshCageAutoToggleButtons()
			drawerScroll.Position = UDim2.fromOffset(7, 94)
			drawerScroll.Size = UDim2.new(1, -14, 1, -100)
		else
			drawerScroll.Position = UDim2.fromOffset(7, 54)
			drawerScroll.Size = UDim2.new(1, -14, 1, -126)
		end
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
-- 5. BOTTOM-CENTER FLOATING HUD (DROP CRATE + LUCKY CAGES PROGRESS)
-- ============================================================================
local openShopToTab: ((string) -> ())? = nil
local bottomCenterHud = Instance.new("Frame")
bottomCenterHud.Name = "BottomCenterHUD"
bottomCenterHud.AnchorPoint = Vector2.new(0.5, 1)
bottomCenterHud.Size = UDim2.fromOffset(340, 124)
bottomCenterHud.Position = UDim2.new(0.5, 0, 1, -84)
bottomCenterHud.BackgroundTransparency = 1
bottomCenterHud.Parent = gui

local mountActionBtn = Instance.new("TextButton")
mountActionBtn.Name = "MountActionButton"
mountActionBtn.AnchorPoint = Vector2.new(0.5, 0)
mountActionBtn.Size = UDim2.fromOffset(220, 44)
mountActionBtn.Position = UDim2.new(0.5, 0, 0, 0)
mountActionBtn.BackgroundColor3 = Color3.new(1, 1, 1)
mountActionBtn.Text = ""
mountActionBtn.Visible = false
mountActionBtn.ZIndex = 10
mountActionBtn.Parent = bottomCenterHud
makeCorner(mountActionBtn, 10)
makeStroke(mountActionBtn, 3)
local mountBtnGrad = makeGradient(mountActionBtn, Color3.fromRGB(132, 255, 42), Color3.fromRGB(64, 198, 18))

local mountTextLbl = makeOutlinedLabel(mountActionBtn, "Ride", UDim2.new(1, -16, 1, -8), UDim2.fromOffset(8, 4), Color3.new(1, 1, 1), 2.8)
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
	-- Lucky Cages Progress Bars directly above Hotbar (clean vertical gap + internal bar padding)
	local luckyCagesFrame = Instance.new("Frame")
	luckyCagesFrame.Name = "LuckyCagesWidget"
	luckyCagesFrame.AnchorPoint = Vector2.new(0.5, 1)
	luckyCagesFrame.Size = UDim2.fromOffset(336, 74)
	luckyCagesFrame.Position = UDim2.new(0.5, 0, 1, 0)
	luckyCagesFrame.BackgroundTransparency = 1
	luckyCagesFrame.Parent = bottomCenterHud

	local luckySubLbl = makeOutlinedLabel(luckyCagesFrame, "Open Cages for Lucky Cages!", UDim2.new(1, 0, 0, 16), UDim2.fromOffset(0, 0), Color3.fromRGB(244, 247, 252), 1.5)
	luckySubLbl.TextScaled = false
	luckySubLbl.TextSize = 13

	-- Lucky Cage Bar (Green)
	local luckyTrack = Instance.new("Frame")
	luckyTrack.Name = "LuckyBarTrack"
	luckyTrack.Size = UDim2.new(1, -28, 0, 22)
	luckyTrack.Position = UDim2.fromOffset(0, 22)
	luckyTrack.BackgroundColor3 = Color3.fromRGB(18, 22, 28)
	luckyTrack.Parent = luckyCagesFrame
	makeCorner(luckyTrack, 7)
	makeStroke(luckyTrack, 1.8)

	local luckyFill = Instance.new("Frame")
	luckyFill.Name = "Fill"
	luckyFill.Size = UDim2.fromScale(0.8, 1)
	luckyFill.BackgroundColor3 = Color3.new(1, 1, 1)
	luckyFill.Parent = luckyTrack
	makeCorner(luckyFill, 7)
	makeGradient(luckyFill, Color3.fromRGB(112, 255, 96), Color3.fromRGB(36, 192, 48), 0)

	local luckyClover = makeOutlinedLabel(luckyTrack, "🍀", UDim2.fromOffset(16, 16), UDim2.new(0, 5, 0.5, -8), Color3.new(1, 1, 1), 1.2)
	luckyClover.BackgroundTransparency = 1

	local luckyText = makeOutlinedLabel(luckyTrack, "LUCKY CAGE 8/10", UDim2.new(1, -30, 0, 13), UDim2.new(0, 22, 0.5, -6), Color3.new(1, 1, 1), 1.6)
	luckyText.Name = "Label"
	local luckyCap = Instance.new("UITextSizeConstraint")
	luckyCap.MinTextSize = 9
	luckyCap.MaxTextSize = 13
	luckyCap.Parent = luckyText

	local luckyPlusBtn = Instance.new("TextButton")
	luckyPlusBtn.Size = UDim2.fromOffset(22, 22)
	luckyPlusBtn.Position = UDim2.new(1, 6, 0.5, -11)
	luckyPlusBtn.BackgroundColor3 = Color3.fromRGB(168, 76, 242)
	luckyPlusBtn.Text = "+"
	luckyPlusBtn.TextColor3 = Color3.new(1, 1, 1)
	luckyPlusBtn.Font = Enum.Font.FredokaOne
	luckyPlusBtn.TextScaled = true
	luckyPlusBtn.Parent = luckyTrack
	makeCorner(luckyPlusBtn, 11)
	makeStroke(luckyPlusBtn, 1.5)
	luckyPlusBtn.MouseButton1Click:Connect(function()
		playClickSFX()
		if openShopToTab then
			openShopToTab("Cages")
		else
			Remotes.Get("PromptProduct"):FireServer("LuckyCage1x")
		end
	end)

	-- Ultra Lucky Cage Bar (Purple)
	local ultraTrack = Instance.new("Frame")
	ultraTrack.Name = "UltraBarTrack"
	ultraTrack.Size = UDim2.new(1, -28, 0, 22)
	ultraTrack.Position = UDim2.fromOffset(0, 50)
	ultraTrack.BackgroundColor3 = Color3.fromRGB(18, 22, 28)
	ultraTrack.Parent = luckyCagesFrame
	makeCorner(ultraTrack, 7)
	makeStroke(ultraTrack, 1.8)

	local ultraFill = Instance.new("Frame")
	ultraFill.Name = "Fill"
	ultraFill.Size = UDim2.fromScale(0.32, 1)
	ultraFill.BackgroundColor3 = Color3.new(1, 1, 1)
	ultraFill.Parent = ultraTrack
	makeCorner(ultraFill, 7)
	makeGradient(ultraFill, Color3.fromRGB(216, 112, 255), Color3.fromRGB(138, 28, 224), 0)

	local ultraClover = makeOutlinedLabel(ultraTrack, "🍀", UDim2.fromOffset(16, 16), UDim2.new(0, 5, 0.5, -8), Color3.new(1, 1, 1), 1.2)
	ultraClover.BackgroundTransparency = 1

	local ultraText = makeOutlinedLabel(ultraTrack, "ULTRA LUCKY CAGE 8/25", UDim2.new(1, -30, 0, 13), UDim2.new(0, 22, 0.5, -6), Color3.new(1, 1, 1), 1.6)
	ultraText.Name = "Label"
	local ultraCap = Instance.new("UITextSizeConstraint")
	ultraCap.MinTextSize = 9
	ultraCap.MaxTextSize = 13
	ultraCap.Parent = ultraText

	local ultraPlusBtn = Instance.new("TextButton")
	ultraPlusBtn.Size = UDim2.fromOffset(22, 22)
	ultraPlusBtn.Position = UDim2.new(1, 6, 0.5, -11)
	ultraPlusBtn.BackgroundColor3 = Color3.fromRGB(168, 76, 242)
	ultraPlusBtn.Text = "+"
	ultraPlusBtn.TextColor3 = Color3.new(1, 1, 1)
	ultraPlusBtn.Font = Enum.Font.FredokaOne
	ultraPlusBtn.TextScaled = true
	ultraPlusBtn.Parent = ultraTrack
	makeCorner(ultraPlusBtn, 11)
	makeStroke(ultraPlusBtn, 1.5)
	ultraPlusBtn.MouseButton1Click:Connect(function()
		playClickSFX()
		if openShopToTab then
			openShopToTab("Cages")
		else
			Remotes.Get("PromptProduct"):FireServer("UltraLuckyCage1x")
		end
	end)
end

local refreshMountButton: () -> ()
local renderHotbar: () -> ()
local openModal: (string?, boolean?) -> ()
local invWindowRef: Frame? = nil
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
	if leftUI.bpCtrl then
		leftUI.bpCtrl.syncHeldToServer()
	end
end

	-- Mobile + PC Void Boost Pill Button (centered in BottomCenterHUD, visible exclusively while riding Primordial / boost-capable vehicles)
	local voidBoostBtn = Instance.new("TextButton")
	voidBoostBtn.Name = "VoidBoostButton"
	voidBoostBtn.AnchorPoint = Vector2.new(0.5, 0)
	voidBoostBtn.Size = UDim2.fromOffset(204, 42)
	voidBoostBtn.Position = UDim2.new(0.5, 0, 0, 1)
	voidBoostBtn.BackgroundColor3 = Color3.new(1, 1, 1)
	voidBoostBtn.Text = ""
	voidBoostBtn.Visible = false
	voidBoostBtn.ZIndex = 14
	voidBoostBtn.Parent = bottomCenterHud
	makeCorner(voidBoostBtn, 11)
	local voidBoostStroke = makeStroke(voidBoostBtn, 2.6, Color3.fromRGB(255, 206, 68))
	local voidBoostGrad = makeGradient(voidBoostBtn, Color3.fromRGB(142, 46, 224), Color3.fromRGB(72, 16, 148), 90)
	do
		local lbl = Instance.new("TextLabel")
		lbl.Name = "Label"
		lbl.Size = UDim2.fromScale(1, 1)
		lbl.BackgroundTransparency = 1
		lbl.Text = if UserInputService.TouchEnabled then "VOID BOOST" else "VOID BOOST [SHIFT]"
		lbl.TextColor3 = Color3.new(1, 1, 1)
		lbl.Font = Enum.Font.FredokaOne
		lbl.TextScaled = true
		lbl.TextWrapped = false
		lbl.ZIndex = 16
		lbl.Interactable = false
		lbl.Parent = voidBoostBtn
		makeTextStroke(lbl, 2.2, Color3.fromRGB(16, 8, 28))
		local pad = Instance.new("UIPadding")
		pad.PaddingLeft = UDim.new(0, 12)
		pad.PaddingRight = UDim.new(0, 12)
		pad.PaddingTop = UDim.new(0, 5)
		pad.PaddingBottom = UDim.new(0, 5)
		pad.Parent = lbl
		local cap = Instance.new("UITextSizeConstraint")
		cap.MinTextSize = 12
		cap.MaxTextSize = 18
		cap.Parent = lbl
	end
	voidBoostBtn.MouseButton1Click:Connect(function()
		playClickSFX()
		localPlayer:SetAttribute("TriggerVehicleBoostRequest", (tonumber(localPlayer:GetAttribute("TriggerVehicleBoostRequest")) or 0) + 1)
	end)

	refreshMountButton = function()
		local carryingCount = tonumber(localPlayer:GetAttribute("TowedCrateCount")) or 0
		local hideForInventory = (currentModal == "Inventory")
		local showDrop = carryingCount > 0 and not hideForInventory
		local isVeh = localPlayer:GetAttribute("IsRidingVehicle") == true
		local eqVehId = if profile and profile.equippedVehicle then profile.equippedVehicle else tostring(localPlayer:GetAttribute("EquippedVehicle") or "")
		local eqVehDef = findVehicleDefById(eqVehId)
		local showBoost = isVeh and (eqVehDef.boostDuration ~= nil and eqVehDef.boostDuration > 0) and (currentModal == nil)

		local heldType = tostring(localPlayer:GetAttribute("HeldItemType") or "")
		local heldId = tostring(localPlayer:GetAttribute("HeldItemId") or "")
		local activeMountUid = tostring(localPlayer:GetAttribute("MountedAnimalUid") or "")
		local showRideHeldPet = ((heldType == "Pet" and heldId ~= "") or activeMountUid ~= "") and (currentModal == nil) and (not isVeh) and (not showBoost)

		mountActionBtn.Visible = showRideHeldPet
		dropCrateBtn.Visible = showDrop
		voidBoostBtn.Visible = showBoost

		if showRideHeldPet then
			local isMountedNow = (activeMountUid ~= "")
			mountTextLbl.Text = if isMountedNow then "Dismount" else "Ride"
			mountBtnGrad.Color = if isMountedNow
				then ColorSequence.new(Color3.fromRGB(255, 118, 86), Color3.fromRGB(204, 42, 42))
				else ColorSequence.new(Color3.fromRGB(132, 255, 42), Color3.fromRGB(64, 198, 18))
		end

		if showDrop and showBoost then
			dropCrateBtn.Size = UDim2.fromOffset(162, 42)
			dropCrateBtn.Position = UDim2.new(0.5, -94, 0, 1)
			voidBoostBtn.Size = UDim2.fromOffset(196, 42)
			voidBoostBtn.Position = UDim2.new(0.5, 94, 0, 1)
		elseif showDrop and showRideHeldPet then
			dropCrateBtn.Size = UDim2.fromOffset(162, 42)
			dropCrateBtn.Position = UDim2.new(0.5, -92, 0, 1)
			mountActionBtn.Size = UDim2.fromOffset(172, 42)
			mountActionBtn.Position = UDim2.new(0.5, 92, 0, 1)
		elseif showDrop then
			dropCrateBtn.Size = UDim2.fromOffset(186, 42)
			dropCrateBtn.Position = UDim2.new(0.5, 0, 0, 1)
		elseif showBoost then
			voidBoostBtn.Size = UDim2.fromOffset(212, 42)
			voidBoostBtn.Position = UDim2.new(0.5, 0, 0, 1)
		elseif showRideHeldPet then
			mountActionBtn.Size = UDim2.fromOffset(186, 42)
			mountActionBtn.Position = UDim2.new(0.5, 0, 0, 1)
		end

		if showBoost then
			local now = Workspace:GetServerTimeNow()
			local boostEnd = tonumber(localPlayer:GetAttribute("VehicleBoostUntil")) or 0
			local cdEnd = tonumber(localPlayer:GetAttribute("VehicleBoostCooldownEnd")) or 0
			local lbl = voidBoostBtn:FindFirstChild("Label")
			local isDivineVeh = (eqVehDef.modelStyle == "DivineSeraph" or eqVehDef.id == "DivineSeraph")
			local isCosmicVeh = (eqVehDef.modelStyle == "CosmicNebula" or eqVehDef.id == "CosmicNebula")
			local isInfernoVeh = (eqVehDef.modelStyle == "InfernoBeast" or eqVehDef.id == "InfernoBeast")
			local isThunderVeh = (eqVehDef.modelStyle == "ThunderRacer" or eqVehDef.id == "ThunderRacer")
			local isCyberVeh = (eqVehDef.modelStyle == "CyberSpeedster" or eqVehDef.id == "CyberSpeedster")
			local isRallyVeh = (eqVehDef.modelStyle == "RallySport" or eqVehDef.id == "RallySport")
			if now < boostEnd then
				if lbl and lbl:IsA("TextLabel") then
					lbl.Text = if isDivineVeh then "SERAPH SURGE!" elseif isCosmicVeh then "WARP SURGE!" elseif isInfernoVeh then "INFERNAL OVERDRIVE!" elseif isThunderVeh then "THUNDER OVERDRIVE!" elseif isCyberVeh then "CYBER OVERDRIVE!" elseif isRallyVeh then "RALLY BOOST!" else "VOID SURGE!"
					lbl.TextColor3 = if isCosmicVeh or isThunderVeh or isCyberVeh or isRallyVeh then Color3.fromRGB(220, 252, 255) else Color3.fromRGB(255, 248, 186)
				end
				voidBoostStroke.Color = if isDivineVeh then Color3.fromRGB(168, 246, 255) elseif isCosmicVeh then Color3.fromRGB(78, 248, 255) elseif isInfernoVeh then Color3.fromRGB(255, 224, 92) elseif isThunderVeh then Color3.fromRGB(255, 228, 64) elseif isCyberVeh then Color3.fromRGB(38, 242, 255) elseif isRallyVeh then Color3.fromRGB(242, 246, 255) else Color3.fromRGB(255, 244, 156)
				voidBoostGrad.Color = if isDivineVeh
					then ColorSequence.new(Color3.fromRGB(255, 220, 102), Color3.fromRGB(224, 152, 32))
					elseif isCosmicVeh then ColorSequence.new(Color3.fromRGB(48, 212, 255), Color3.fromRGB(142, 48, 245))
					elseif isInfernoVeh then ColorSequence.new(Color3.fromRGB(255, 148, 28), Color3.fromRGB(214, 28, 22))
					elseif isThunderVeh then ColorSequence.new(Color3.fromRGB(42, 218, 255), Color3.fromRGB(248, 188, 24))
					elseif isCyberVeh then ColorSequence.new(Color3.fromRGB(38, 226, 255), Color3.fromRGB(224, 52, 248))
					elseif isRallyVeh then ColorSequence.new(Color3.fromRGB(58, 178, 255), Color3.fromRGB(24, 92, 224))
					else ColorSequence.new(Color3.fromRGB(204, 52, 236), Color3.fromRGB(116, 18, 198))
			elseif now < cdEnd then
				local rem = math.max(1, math.ceil(cdEnd - now))
				if lbl and lbl:IsA("TextLabel") then
					lbl.Text = string.format("BOOST (%ds)", rem)
					lbl.TextColor3 = Color3.fromRGB(224, 218, 238)
				end
				voidBoostStroke.Color = if isDivineVeh then Color3.fromRGB(148, 134, 106) elseif isCosmicVeh then Color3.fromRGB(78, 118, 156) elseif isInfernoVeh then Color3.fromRGB(154, 86, 62) elseif isThunderVeh then Color3.fromRGB(92, 134, 158) elseif isCyberVeh then Color3.fromRGB(112, 86, 148) elseif isRallyVeh then Color3.fromRGB(82, 116, 162) else Color3.fromRGB(122, 102, 162)
				voidBoostGrad.Color = if isDivineVeh
					then ColorSequence.new(Color3.fromRGB(86, 76, 56), Color3.fromRGB(48, 42, 32))
					elseif isCosmicVeh then ColorSequence.new(Color3.fromRGB(34, 52, 88), Color3.fromRGB(22, 28, 56))
					elseif isInfernoVeh then ColorSequence.new(Color3.fromRGB(82, 38, 28), Color3.fromRGB(44, 20, 18))
					elseif isThunderVeh then ColorSequence.new(Color3.fromRGB(36, 54, 72), Color3.fromRGB(24, 30, 44))
					elseif isCyberVeh then ColorSequence.new(Color3.fromRGB(46, 36, 74), Color3.fromRGB(24, 22, 46))
					elseif isRallyVeh then ColorSequence.new(Color3.fromRGB(36, 54, 82), Color3.fromRGB(24, 34, 54))
					else ColorSequence.new(Color3.fromRGB(64, 50, 92), Color3.fromRGB(34, 24, 54))
			else
				if lbl and lbl:IsA("TextLabel") then
					lbl.Text = if isDivineVeh
						then (if UserInputService.TouchEnabled then "DIVINE BOOST" else "DIVINE BOOST [SHIFT]")
						elseif isCosmicVeh then (if UserInputService.TouchEnabled then "WARP BOOST" else "WARP BOOST [SHIFT]")
						elseif isInfernoVeh then (if UserInputService.TouchEnabled then "OVERDRIVE" else "OVERDRIVE [SHIFT]")
						elseif isThunderVeh then (if UserInputService.TouchEnabled then "THUNDER" else "THUNDER [SHIFT]")
						elseif isCyberVeh then (if UserInputService.TouchEnabled then "CYBER BOOST" else "CYBER [SHIFT]")
						elseif isRallyVeh then (if UserInputService.TouchEnabled then "RALLY BOOST" else "RALLY [SHIFT]")
						else (if UserInputService.TouchEnabled then "VOID BOOST" else "VOID BOOST [SHIFT]")
					lbl.TextColor3 = Color3.new(1, 1, 1)
				end
				voidBoostStroke.Color = if isDivineVeh then Color3.fromRGB(154, 242, 255) elseif isCosmicVeh then Color3.fromRGB(48, 242, 255) elseif isInfernoVeh then Color3.fromRGB(255, 206, 56) elseif isThunderVeh then Color3.fromRGB(48, 238, 255) elseif isCyberVeh then Color3.fromRGB(238, 78, 255) elseif isRallyVeh then Color3.fromRGB(168, 224, 255) else Color3.fromRGB(255, 206, 68)
				voidBoostGrad.Color = if isDivineVeh
					then ColorSequence.new(Color3.fromRGB(244, 188, 66), Color3.fromRGB(178, 114, 24))
					elseif isCosmicVeh then ColorSequence.new(Color3.fromRGB(34, 126, 232), Color3.fromRGB(112, 42, 224))
					elseif isInfernoVeh then ColorSequence.new(Color3.fromRGB(234, 78, 24), Color3.fromRGB(154, 18, 22))
					elseif isThunderVeh then ColorSequence.new(Color3.fromRGB(32, 148, 238), Color3.fromRGB(232, 168, 22))
					elseif isCyberVeh then ColorSequence.new(Color3.fromRGB(48, 172, 236), Color3.fromRGB(162, 44, 228))
					elseif isRallyVeh then ColorSequence.new(Color3.fromRGB(36, 134, 244), Color3.fromRGB(18, 76, 186))
					else ColorSequence.new(Color3.fromRGB(142, 46, 224), Color3.fromRGB(72, 16, 148))
			end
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
	elseif heldType == "Pet" and heldId ~= "" then
		Remotes.Get("MountAnimal"):FireServer(if activeMountUid == heldId then "" else heldId)
	elseif activeMountUid ~= "" then
		Remotes.Get("MountAnimal"):FireServer("")
	elseif heldType == "Vehicle" then
		localPlayer:SetAttribute("ToggleVehicleRequest", not (localPlayer:GetAttribute("ToggleVehicleRequest") == true))
	end
end)

renderHotbar = function()
	if leftUI.bpCtrl then
		leftUI.bpCtrl.renderHotbar()
	end
end

local eventTimerBox = Instance.new("Frame")
eventTimerBox.Name = "BottomRightTimer"
eventTimerBox.AnchorPoint = Vector2.new(1, 1)
eventTimerBox.Size = UDim2.fromOffset(164, 40)
eventTimerBox.Position = UDim2.new(1, -12, 1, -10)
eventTimerBox.BackgroundTransparency = 1
eventTimerBox.Parent = gui
local eventTimerIcon = makeOutlinedLabel(eventTimerBox, "❄️", UDim2.fromOffset(36, 36), UDim2.fromOffset(0, 2), Color3.fromRGB(142, 234, 255), 2)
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
	if currentModal ~= nil and avatarCatalogModal then
		avatarCatalogModal.Close()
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
	scroll.Size = UDim2.new(1, -20, 1, -60)
	scroll.Position = UDim2.fromOffset(10, 52)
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

-- A1. FEATURED & ROBUX SHOP MODAL (5 Categorized Tabs: Featured/VIP, Exclusive Cages, Game Passes, Boosts/Events, Dynamic Cash Packs)
local shopWindow, shopScroll = makeDedicatedModal("ShopModal", "SHOP", Color3.fromRGB(132, 255, 42), Color3.fromRGB(64, 198, 18), false)
shopWindow.Size = UDim2.fromOffset(640, 426)
local renderShopModal: () -> ()
do
	local shopHeader = shopWindow:FindFirstChild("Header")
	if shopHeader then
		for _, ch in ipairs(shopHeader:GetChildren()) do
			if ch:IsA("TextLabel") then
				ch.Position = UDim2.new(0, 58, 0.5, -15)
				ch.Size = UDim2.new(1, -110, 0, 30)
			end
		end
		local cornerIcon = Instance.new("ImageLabel")
		cornerIcon.Name = "HeaderCornerIcon"
		cornerIcon.Size = UDim2.fromOffset(64, 64)
		cornerIcon.Position = UDim2.fromOffset(-12, -12)
		cornerIcon.BackgroundTransparency = 1
		cornerIcon.Image = RewardConfig.ICONS.Shop
		cornerIcon.ScaleType = Enum.ScaleType.Fit
		cornerIcon.ZIndex = 6
		cornerIcon.Parent = shopHeader.Parent
	end

	-- Compact 5-Tab Navigation Bar below Header
	local SHOP_TABS = {
		{ id = "Featured", label = "Featured", icon = "rbxassetid://96947640213643", activeCol = Color3.fromRGB(255, 196, 42) },
		{ id = "Cages", label = "Cages", icon = RewardConfig.ICONS.Crate, activeCol = Color3.fromRGB(186, 86, 255) },
		{ id = "Passes", label = "Passes", icon = "rbxassetid://122025347321410", activeCol = Color3.fromRGB(64, 214, 96) },
		{ id = "Boosts", label = "Boosts", icon = "rbxassetid://77659601987094", activeCol = Color3.fromRGB(52, 196, 255) },
		{ id = "Cash", label = "Cash/Spd", icon = RewardConfig.ICONS.Cash, activeCol = Color3.fromRGB(108, 232, 72) },
	}
	local activeShopTab = "Featured"
	local shopTabBtns: { [string]: { btn: TextButton, stroke: UIStroke, activeCol: Color3 } } = {}
	local shopTabContainers: { [string]: Frame } = {}

	local tabBar = Instance.new("Frame")
	tabBar.Name = "ShopTabBar"
	tabBar.Size = UDim2.new(1, -24, 0, 34)
	tabBar.Position = UDim2.fromOffset(12, 54)
	tabBar.BackgroundColor3 = Color3.fromRGB(20, 24, 34)
	tabBar.Parent = shopWindow
	makeCorner(tabBar, 9)
	makeStroke(tabBar, 1.6, Color3.fromRGB(48, 58, 78))

	local tabLay = Instance.new("UIListLayout")
	tabLay.FillDirection = Enum.FillDirection.Horizontal
	tabLay.HorizontalAlignment = Enum.HorizontalAlignment.Center
	tabLay.VerticalAlignment = Enum.VerticalAlignment.Center
	tabLay.Padding = UDim.new(0, 6)
	tabLay.Parent = tabBar

	shopScroll.Position = UDim2.fromOffset(10, 94)
	shopScroll.Size = UDim2.new(1, -20, 1, -104)

	-- Dynamic refs updated in-place whenever profile / pass attributes / boost timers update
	local passBuyButtons: { { key: string, btn: TextButton, price: number } } = {}
	local starterBtnRef: TextButton? = nil
	local speedLadderTitleRef: TextLabel? = nil
	local speedLadderSubRef: TextLabel? = nil
	local speedLadderBtnRef: TextButton? = nil
	local shopNextSpeedKey = "SpeedTier1"
	local pctCashAmountLabels: { { pct: number, minBase: number, lbl: TextLabel } } = {}
	local pctSpeedAmountLabels: { { pct: number, minBase: number, lbl: TextLabel } } = {}
	local cashPotionCostBtns: { { prodKey: string, baseCost: number, btn: TextButton } } = {}
	local boostStatusLabels: { { attr: string, lbl: TextLabel } } = {}

	local function makeCrateThumbBox(parent: Instance, rarity: Types.AnimalRarity, biomeId: string, sizePx: number): Frame
		local holder = Instance.new("Frame")
		holder.Size = UDim2.fromOffset(sizePx, sizePx)
		holder.BackgroundColor3 = Color3.fromRGB(18, 22, 34)
		holder.Parent = parent
		makeCorner(holder, 9)
		local rCol = (GameConfig.RARITY_COLORS :: any)[rarity] or Color3.fromRGB(255, 214, 72)
		makeStroke(holder, 2.0, rCol)

		local vp = Instance.new("ViewportFrame")
		vp.Size = UDim2.fromScale(1, 1)
		vp.BackgroundTransparency = 1
		vp.LightColor = Color3.fromRGB(255, 250, 240)
		vp.Ambient = Color3.fromRGB(185, 195, 215)
		vp.Parent = holder

		local crateModel = AnimalVisualBuilder.BuildViewportCrateClone(rarity, biomeId, 1)
		crateModel.Parent = vp
		AnimalVisualBuilder.FrameViewportCamera(vp, crateModel, { fov = 30, yawDeg = 34, pitchDeg = 20, fill = 0.92 })
		return holder
	end

	local function refreshShopDynamicState()
		if not profile then return end
		-- 1. Game Pass OWNED state
		for _, rec in ipairs(passBuyButtons) do
			local owned = localPlayer:GetAttribute("OwnsPass_" .. rec.key) == true
			if owned then
				rec.btn.Text = "OWNED ✓"
				rec.btn.BackgroundColor3 = Color3.fromRGB(52, 74, 62)
			else
				rec.btn.Text = "R$ " .. tostring(rec.price)
				rec.btn.BackgroundColor3 = Color3.fromRGB(64, 214, 52)
			end
		end
		-- 2. Starter Pack one-time owned check
		if starterBtnRef then
			local ownsStarter = profile.ownedLassos.TaserTether and profile.ownedVehicles.MudBuggy and profile.ownedTrails.SparkTrail
			if ownsStarter then
				starterBtnRef.Text = "OWNED ✓"
				starterBtnRef.BackgroundColor3 = Color3.fromRGB(52, 74, 62)
			else
				starterBtnRef.Text = "Buy Pack • R$ " .. tostring(MonetizationConfig.DEVELOPER_PRODUCTS.StarterPack.priceRobux)
				starterBtnRef.BackgroundColor3 = Color3.fromRGB(64, 214, 52)
			end
		end
		-- 3. Progressive Treadmill Speed Ladder Card in Passes Tab
		if speedLadderTitleRef and speedLadderSubRef and speedLadderBtnRef then
			local curTier = tonumber(localPlayer:GetAttribute("SpeedLadderTier"))
			if curTier == nil then
				curTier = tonumber(profile.speedLadderTier) or 0
			end
			curTier = math.clamp(math.floor(curTier or 0), 0, #MonetizationConfig.SPEED_LADDER)
			local curMult = MonetizationConfig.GetSpeedLadderMultiplier(curTier)
			local nextDef = MonetizationConfig.SPEED_LADDER[curTier + 1]
			if nextDef then
				shopNextSpeedKey = nextDef.key
				speedLadderTitleRef.Text = string.format("TREADMILL SPEED MULTIPLIER: %dx → %dx", curMult, nextDef.multiplier)
				speedLadderSubRef.Text = string.format("Step %d/%d • Step-by-step ladder (2x → 4x → 6x → 12x → 20x → 32x MAX)", nextDef.tier, #MonetizationConfig.SPEED_LADDER)
				speedLadderBtnRef.Text = string.format("Upgrade %dx • %d R$", nextDef.multiplier, nextDef.priceRobux)
				speedLadderBtnRef.BackgroundColor3 = Color3.fromRGB(64, 214, 52)
			else
				shopNextSpeedKey = ""
				speedLadderTitleRef.Text = "TREADMILL SPEED MULTIPLIER: MAX 32x!"
				speedLadderSubRef.Text = "All 6 Treadmill Speed Ladder tiers permanently unlocked!"
				speedLadderBtnRef.Text = "MAX OWNED ✓"
				speedLadderBtnRef.BackgroundColor3 = Color3.fromRGB(52, 74, 62)
			end
		end
		-- 4. Instant % Total Cash Now & % Total Speed Now live amounts
		for _, entry in ipairs(pctCashAmountLabels) do
			local gain = MonetizationConfig.ComputePctCashGain(profile.coins, entry.pct, entry.minBase, profile.rebirths, profile.penUpgradeLevel)
			entry.lbl.Text = "+$" .. FormatUtil.Number(gain)
		end
		for _, entry in ipairs(pctSpeedAmountLabels) do
			local gain = MonetizationConfig.ComputePctSpeedGain(profile.speedStat, entry.pct, entry.minBase, profile.rebirths)
			entry.lbl.Text = "+" .. FormatUtil.Number(gain) .. " Spd"
		end
		-- 5. Cash-purchasable 15m Potion Costs (2 Hours of current Passive Income)
		local curIncomePerSec = tonumber(localPlayer:GetAttribute("IncomePerSec")) or currentPenIncome or 0
		for _, entry in ipairs(cashPotionCostBtns) do
			local cost = MonetizationConfig.ComputeCashPotionCost(entry.baseCost, profile.rebirths, curIncomePerSec)
			local afford = (profile.coins or 0) >= cost
			entry.btn.Text = "$" .. FormatUtil.Number(cost)
			entry.btn.BackgroundColor3 = if afford then Color3.fromRGB(48, 178, 96) else Color3.fromRGB(72, 78, 92)
		end
		-- 5. Active personal boost badges
		local srvNow = Workspace:GetServerTimeNow()
		for _, entry in ipairs(boostStatusLabels) do
			local endsAt = tonumber(localPlayer:GetAttribute(entry.attr)) or 0
			local rem = math.floor(endsAt - srvNow)
			if rem > 0 then
				entry.lbl.Visible = true
				entry.lbl.Text = "ACTIVE • " .. FormatUtil.Time(rem)
			else
				entry.lbl.Visible = false
			end
		end
	end

	local function selectShopTab(tabId: string)
		activeShopTab = tabId
		for id, tb in pairs(shopTabBtns) do
			local isSel = (id == tabId)
			tb.btn.BackgroundColor3 = if isSel then tb.activeCol else Color3.fromRGB(38, 44, 60)
			tb.btn.TextColor3 = if isSel then Color3.new(1, 1, 1) else Color3.fromRGB(205, 215, 232)
			tb.stroke.Color = if isSel then Color3.new(1, 1, 1) else Color3.fromRGB(20, 24, 34)
		end
		for id, cont in pairs(shopTabContainers) do
			cont.Visible = (id == tabId)
		end
		shopScroll.CanvasPosition = Vector2.zero
		refreshShopDynamicState()
	end

	for idx, tabDef in ipairs(SHOP_TABS) do
		local tBtn = Instance.new("TextButton")
		tBtn.Name = "Tab_" .. tabDef.id
		tBtn.Size = UDim2.new(0.19, 0, 0, 26)
		tBtn.BackgroundColor3 = Color3.fromRGB(38, 44, 60)
		tBtn.Text = tabDef.label
		tBtn.TextColor3 = Color3.new(1, 1, 1)
		tBtn.Font = Enum.Font.FredokaOne
		tBtn.TextScaled = true
		tBtn.LayoutOrder = idx
		tBtn.Parent = tabBar
		makeCorner(tBtn, 7)
		local st = makeStroke(tBtn, 1.6, Color3.fromRGB(20, 24, 34))
		makeTextStroke(tBtn, 1.5)
		local tPad = Instance.new("UIPadding")
		tPad.PaddingLeft = UDim.new(0, 20)
		tPad.PaddingRight = UDim.new(0, 4)
		tPad.Parent = tBtn
		local tIco = Instance.new("ImageLabel")
		tIco.Size = UDim2.fromOffset(17, 17)
		tIco.Position = UDim2.new(0, -16, 0.5, -8)
		tIco.BackgroundTransparency = 1
		tIco.Image = tabDef.icon
		tIco.ScaleType = Enum.ScaleType.Fit
		tIco.ZIndex = 2
		tIco.Parent = tBtn
		local cap = Instance.new("UITextSizeConstraint")
		cap.MinTextSize = 10
		cap.MaxTextSize = 14
		cap.Parent = tBtn
		shopTabBtns[tabDef.id] = { btn = tBtn, stroke = st, activeCol = tabDef.activeCol }
		tBtn.MouseButton1Click:Connect(function()
			playClickSFX()
			selectShopTab(tabDef.id)
		end)
	end

	local shopBuilt = false
	local function makeTabContainer(id: string): Frame
		local f = Instance.new("Frame")
		f.Name = "ShopSection_" .. id
		f.Size = UDim2.new(0.98, 0, 0, 0)
		f.AutomaticSize = Enum.AutomaticSize.Y
		f.BackgroundTransparency = 1
		f.Visible = (id == activeShopTab)
		f.Parent = shopScroll
		local lay = Instance.new("UIListLayout")
		lay.HorizontalAlignment = Enum.HorizontalAlignment.Center
		lay.Padding = UDim.new(0, 8)
		lay.SortOrder = Enum.SortOrder.LayoutOrder
		lay.Parent = f
		shopTabContainers[id] = f
		return f
	end

	local function buildShopSkeleton()
		if shopBuilt then return end
		shopBuilt = true
		clearScrollItems(shopScroll)
		table.clear(passBuyButtons)
		table.clear(pctCashAmountLabels)
		table.clear(pctSpeedAmountLabels)
		table.clear(cashPotionCostBtns)
		table.clear(boostStatusLabels)

		-- =====================================================================
		-- TAB 1: FEATURED & VIP
		-- =====================================================================
		local featCont = makeTabContainer("Featured")
		local vipDef = MonetizationConfig.GAME_PASSES.VIP

		-- Hero VIP Banner Card (Icon Badge + Clean Aligned Layout)
		local vipCard = Instance.new("Frame")
		vipCard.LayoutOrder = 1
		vipCard.Size = UDim2.new(1, 0, 0, 134)
		vipCard.BackgroundColor3 = Color3.new(1, 1, 1)
		vipCard.Parent = featCont
		makeCorner(vipCard, 10)
		makeStroke(vipCard, 2.6, Color3.fromRGB(255, 224, 82))
		makeGradient(vipCard, Color3.fromRGB(255, 198, 42), Color3.fromRGB(196, 98, 16))

		local vipIconBox = Instance.new("Frame")
		vipIconBox.Size = UDim2.fromOffset(72, 72)
		vipIconBox.Position = UDim2.fromOffset(10, 10)
		vipIconBox.BackgroundColor3 = Color3.fromRGB(24, 28, 44)
		vipIconBox.BackgroundTransparency = 0.14
		vipIconBox.Parent = vipCard
		makeCorner(vipIconBox, 10)
		makeStroke(vipIconBox, 2.2, Color3.fromRGB(255, 224, 82))
		local vipIconImg = Instance.new("ImageLabel")
		vipIconImg.Size = UDim2.fromScale(0.86, 0.86)
		vipIconImg.Position = UDim2.fromScale(0.07, 0.07)
		vipIconImg.BackgroundTransparency = 1
		vipIconImg.Image = "rbxassetid://107104613960666"
		vipIconImg.ScaleType = Enum.ScaleType.Fit
		vipIconImg.Parent = vipIconBox

		local vipCrown = makeOutlinedLabel(vipCard, "VIP RANGER PASS", UDim2.new(1, -214, 0, 26), UDim2.fromOffset(92, 8), Color3.new(1, 1, 1), 2.2)
		vipCrown.TextScaled = false
		vipCrown.TextSize = 19
		vipCrown.TextXAlignment = Enum.TextXAlignment.Left

		local vipTag = makeOutlinedLabel(vipCard, "MOST POPULAR", UDim2.fromOffset(104, 20), UDim2.new(1, -114, 0, 10), Color3.new(1, 1, 1), 1.6)
		vipTag.TextScaled = false
		vipTag.TextSize = 11
		vipTag.BackgroundColor3 = Color3.fromRGB(224, 46, 56)
		vipTag.BackgroundTransparency = 0
		makeCorner(vipTag, 6)
		makeStroke(vipTag, 1.6)

		local perkLines = "• +50% Cash Income  • 1.5x Treadmill Speed  • Golden VIP Tag\n• Armored Golden Jeep  • +1 Free Lucky Cage every Daily Reward"
		local vipPerksLbl = makeOutlinedLabel(vipCard, perkLines, UDim2.new(1, -104, 0, 46), UDim2.fromOffset(92, 36), Color3.fromRGB(255, 250, 220), 1.5)
		vipPerksLbl.TextScaled = false
		vipPerksLbl.TextSize = 12
		vipPerksLbl.TextWrapped = true
		vipPerksLbl.TextXAlignment = Enum.TextXAlignment.Left
		vipPerksLbl.TextYAlignment = Enum.TextYAlignment.Top

		local vipBuyBtn = Instance.new("TextButton")
		vipBuyBtn.Size = UDim2.new(1, -20, 0, 34)
		vipBuyBtn.Position = UDim2.new(0, 10, 1, -42)
		vipBuyBtn.BackgroundColor3 = Color3.fromRGB(64, 214, 52)
		vipBuyBtn.Text = "R$ " .. tostring(vipDef.priceRobux)
		vipBuyBtn.TextColor3 = Color3.new(1, 1, 1)
		vipBuyBtn.Font = Enum.Font.FredokaOne
		vipBuyBtn.TextScaled = false
		vipBuyBtn.TextSize = 17
		vipBuyBtn.Parent = vipCard
		makeCorner(vipBuyBtn, 8)
		makeStroke(vipBuyBtn, 2.0)
		makeTextStroke(vipBuyBtn, 1.8)
		table.insert(passBuyButtons, { key = "VIP", btn = vipBuyBtn, price = vipDef.priceRobux })
		vipBuyBtn.MouseButton1Click:Connect(function()
			playClickSFX()
			Remotes.Get("PromptGamePass"):FireServer("VIP")
		end)

		-- Starter Ranger Pack (1x Purchase)
		local spDef = MonetizationConfig.DEVELOPER_PRODUCTS.StarterPack
		local starterCard = Instance.new("Frame")
		starterCard.LayoutOrder = 2
		starterCard.Size = UDim2.new(1, 0, 0, 90)
		starterCard.BackgroundColor3 = Color3.new(1, 1, 1)
		starterCard.Parent = featCont
		makeCorner(starterCard, 10)
		makeStroke(starterCard, 2.4, Color3.fromRGB(82, 232, 168))
		makeGradient(starterCard, Color3.fromRGB(32, 158, 124), Color3.fromRGB(22, 82, 88))

		local spCrateBox = makeCrateThumbBox(starterCard, "Legendary", "SavannaCamp", 68)
		spCrateBox.Position = UDim2.fromOffset(10, 11)

		local spTitle = makeOutlinedLabel(starterCard, "STARTER RANGER PACK (ONE-TIME)", UDim2.new(1, -230, 0, 22), UDim2.fromOffset(88, 10), Color3.fromRGB(255, 232, 92), 1.9)
		spTitle.TextScaled = false
		spTitle.TextSize = 15
		spTitle.TextXAlignment = Enum.TextXAlignment.Left

		local spDesc = makeOutlinedLabel(starterCard, spDef.description, UDim2.new(1, -230, 0, 44), UDim2.fromOffset(88, 34), Color3.fromRGB(236, 252, 244), 1.5)
		spDesc.TextScaled = false
		spDesc.TextSize = 12
		spDesc.TextWrapped = true
		spDesc.TextXAlignment = Enum.TextXAlignment.Left
		spDesc.TextYAlignment = Enum.TextYAlignment.Top

		local spBtn = Instance.new("TextButton")
		spBtn.Size = UDim2.fromOffset(128, 38)
		spBtn.Position = UDim2.new(1, -138, 0.5, -19)
		spBtn.BackgroundColor3 = Color3.fromRGB(64, 214, 52)
		spBtn.Text = "Buy Pack • R$ " .. tostring(spDef.priceRobux)
		spBtn.TextColor3 = Color3.new(1, 1, 1)
		spBtn.Font = Enum.Font.FredokaOne
		spBtn.TextScaled = true
		spBtn.Parent = starterCard
		makeCorner(spBtn, 8)
		makeStroke(spBtn, 2.0)
		makeTextStroke(spBtn, 1.7)
		local spCap = Instance.new("UITextSizeConstraint")
		spCap.MinTextSize = 11
		spCap.MaxTextSize = 14
		spCap.Parent = spBtn
		starterBtnRef = spBtn
		spBtn.MouseButton1Click:Connect(function()
			playClickSFX()
			Remotes.Get("PromptProduct"):FireServer("StarterPack")
		end)

		-- Fantasy Rescue Pack (3x Mythic+ Cages + Starlight Trail + Scaled Cash)
		local fpDef = MonetizationConfig.DEVELOPER_PRODUCTS.FantasyPack
		local featCard = Instance.new("Frame")
		featCard.LayoutOrder = 3
		featCard.Size = UDim2.new(1, 0, 0, 174)
		featCard.BackgroundColor3 = Color3.fromRGB(64, 88, 178)
		featCard.Parent = featCont
		makeCorner(featCard, 10)
		makeStroke(featCard, 2.6, Color3.fromRGB(255, 204, 52))
		makeGradient(featCard, Color3.fromRGB(88, 126, 232), Color3.fromRGB(38, 48, 118))

		local tagNew = makeOutlinedLabel(featCard, "LIMITED", UDim2.fromOffset(62, 20), UDim2.fromOffset(10, 9), Color3.new(1, 1, 1), 1.7)
		tagNew.TextScaled = false
		tagNew.TextSize = 11
		tagNew.BackgroundColor3 = Color3.fromRGB(218, 38, 38)
		tagNew.BackgroundTransparency = 0
		makeCorner(tagNew, 6)
		makeStroke(tagNew, 1.6)

		local fTitle = makeOutlinedLabel(featCard, "FANTASY RESCUE PACK", UDim2.new(1, -90, 0, 24), UDim2.fromOffset(78, 6), Color3.fromRGB(255, 214, 62), 2.1)
		fTitle.TextScaled = false
		fTitle.TextSize = 18
		fTitle.TextXAlignment = Enum.TextXAlignment.Left

		local fSub = makeOutlinedLabel(featCard, fpDef.description .. "  (" .. fpDef.oddsText .. ")", UDim2.new(1, -24, 0, 18), UDim2.fromOffset(12, 32), Color3.fromRGB(232, 242, 255), 1.5)
		fSub.TextScaled = true
		fSub.TextXAlignment = Enum.TextXAlignment.Left
		local fSubCap = Instance.new("UITextSizeConstraint")
		fSubCap.MinTextSize = 10
		fSubCap.MaxTextSize = 12
		fSubCap.Parent = fSub

		local featuredSpecies = {
			{ id = "SunfireRoc", chance = "Mythic" },
			{ id = "BlizzardGriffin", chance = "Mythic" },
			{ id = "CosmicPyroRaptor", chance = "Cosmic" },
			{ id = "SecretShadowWyrm", chance = "Secret" },
			{ id = "MythicWhiteTiger", chance = "Mythic" },
			{ id = "AncientFrostDragon", chance = "Primordial" },
		}
		local row = Instance.new("Frame")
		row.Size = UDim2.new(1, -16, 0, 72)
		row.Position = UDim2.fromOffset(8, 54)
		row.BackgroundTransparency = 1
		row.Parent = featCard
		local rLay = Instance.new("UIListLayout")
		rLay.FillDirection = Enum.FillDirection.Horizontal
		rLay.HorizontalAlignment = Enum.HorizontalAlignment.Center
		rLay.Padding = UDim.new(0, 6)
		rLay.Parent = row

		for _, item in ipairs(featuredSpecies) do
			local sc = Instance.new("Frame")
			sc.Size = UDim2.fromOffset(82, 70)
			sc.BackgroundTransparency = 1
			sc.Parent = row
			local box = makeAnimalIconFrame(sc, item.id, "None", false)
			local chLbl = makeOutlinedLabel(box, item.chance, UDim2.new(1, -6, 0, 16), UDim2.new(0, 3, 1, -18), Color3.new(1, 1, 1), 1.6)
			chLbl.TextScaled = true
			chLbl.TextXAlignment = Enum.TextXAlignment.Right
			local chCap = Instance.new("UITextSizeConstraint")
			chCap.MinTextSize = 9
			chCap.MaxTextSize = 12
			chCap.Parent = chLbl
		end

		local packBtn = Instance.new("TextButton")
		packBtn.Size = UDim2.fromOffset(250, 32)
		packBtn.Position = UDim2.new(0.5, -125, 1, -39)
		packBtn.BackgroundColor3 = Color3.fromRGB(64, 214, 48)
		packBtn.Text = "Buy Fantasy Pack • R$ " .. tostring(fpDef.priceRobux)
		packBtn.TextColor3 = Color3.new(1, 1, 1)
		packBtn.Font = Enum.Font.FredokaOne
		packBtn.TextScaled = false
		packBtn.TextSize = 15
		packBtn.Parent = featCard
		makeCorner(packBtn, 8)
		makeStroke(packBtn, 2.2)
		makeTextStroke(packBtn, 1.8)
		packBtn.MouseButton1Click:Connect(function()
			playClickSFX()
			Remotes.Get("PromptProduct"):FireServer("FantasyPack")
		end)

		-- =====================================================================
		-- TAB 2: EXCLUSIVE CAGES & INSTANT UNBOX
		-- =====================================================================
		local cagesCont = makeTabContainer("Cages")
		local cageOffers = {
			{
				title = "LUCKY CAGE",
				rarity = "Legendary" :: Types.AnimalRarity,
				biomeId = "SavannaCamp",
				topC = Color3.fromRGB(56, 198, 92),
				botC = Color3.fromRGB(24, 108, 56),
				key1 = "LuckyCage1x",
				key3 = "LuckyCage3x",
			},
			{
				title = "ULTRA LUCKY CAGE (3x MUTATION!)",
				rarity = "Mythic" :: Types.AnimalRarity,
				biomeId = "AlpinePeaks",
				topC = Color3.fromRGB(192, 74, 255),
				botC = Color3.fromRGB(96, 28, 172),
				key1 = "UltraLuckyCage1x",
				key3 = "UltraLuckyCage3x",
			},
			{
				title = "MYTHIC SOVEREIGN CAGE",
				rarity = "Cosmic" :: Types.AnimalRarity,
				biomeId = "VolcanicJungle",
				topC = Color3.fromRGB(255, 112, 48),
				botC = Color3.fromRGB(168, 34, 48),
				key1 = "MythicCage1x",
				key3 = nil,
			},
			{
				title = "PRIMORDIAL SINGULARITY CAGE (100% MUT!)",
				rarity = "Primordial" :: Types.AnimalRarity,
				biomeId = "VolcanicJungle",
				topC = Color3.fromRGB(255, 62, 186),
				botC = Color3.fromRGB(54, 24, 128),
				key1 = "PrimordialCage1x",
				key3 = nil,
			},
		}

		for idx, offer in ipairs(cageOffers) do
			local def1 = (MonetizationConfig.DEVELOPER_PRODUCTS :: any)[offer.key1]
			local def3 = if offer.key3 then (MonetizationConfig.DEVELOPER_PRODUCTS :: any)[offer.key3] else nil

			local card = Instance.new("Frame")
			card.LayoutOrder = idx
			card.Size = UDim2.new(1, 0, 0, 96)
			card.BackgroundColor3 = Color3.new(1, 1, 1)
			card.Parent = cagesCont
			makeCorner(card, 10)
			makeStroke(card, 2.2)
			makeGradient(card, offer.topC, offer.botC)

			local thumb = makeCrateThumbBox(card, offer.rarity, offer.biomeId, 74)
			thumb.Position = UDim2.fromOffset(10, 11)

			local cTitle = makeOutlinedLabel(card, offer.title, UDim2.new(1, -104, 0, 22), UDim2.fromOffset(94, 7), Color3.new(1, 1, 1), 1.9)
			cTitle.TextScaled = false
			cTitle.TextSize = 15
			cTitle.TextXAlignment = Enum.TextXAlignment.Left
			cTitle.TextTruncate = Enum.TextTruncate.AtEnd

			local oddsLbl = makeOutlinedLabel(card, "Odds: " .. tostring(def1.oddsText or ""), UDim2.new(1, -104, 0, 22), UDim2.fromOffset(94, 29), Color3.fromRGB(255, 244, 178), 1.5)
			oddsLbl.TextScaled = true
			oddsLbl.TextXAlignment = Enum.TextXAlignment.Left
			local oddsCap = Instance.new("UITextSizeConstraint")
			oddsCap.MinTextSize = 10
			oddsCap.MaxTextSize = 12
			oddsCap.Parent = oddsLbl

			local btnW = if def3 then UDim2.new(0.48, -50, 0, 30) else UDim2.new(1, -106, 0, 30)
			local btn1 = Instance.new("TextButton")
			btn1.Size = btnW
			btn1.Position = UDim2.fromOffset(94, 58)
			btn1.BackgroundColor3 = Color3.fromRGB(64, 214, 52)
			btn1.Text = "Buy 1x • R$ " .. tostring(def1.priceRobux)
			btn1.TextColor3 = Color3.new(1, 1, 1)
			btn1.Font = Enum.Font.FredokaOne
			btn1.TextScaled = false
			btn1.TextSize = 14
			btn1.Parent = card
			makeCorner(btn1, 7)
			makeStroke(btn1, 1.8)
			makeTextStroke(btn1, 1.6)
			btn1.MouseButton1Click:Connect(function()
				playClickSFX()
				Remotes.Get("PromptProduct"):FireServer(offer.key1)
			end)

			if def3 and offer.key3 then
				local k3 = offer.key3
				local btn3 = Instance.new("TextButton")
				btn3.Size = UDim2.new(0.50, -56, 0, 30)
				btn3.Position = UDim2.new(0.48, 52, 0, 58)
				btn3.BackgroundColor3 = Color3.fromRGB(255, 176, 28)
				btn3.Text = "Buy 3x • R$ " .. tostring(def3.priceRobux) .. " (SAVE!)"
				btn3.TextColor3 = Color3.new(1, 1, 1)
				btn3.Font = Enum.Font.FredokaOne
				btn3.TextScaled = true
				btn3.Parent = card
				makeCorner(btn3, 7)
				makeStroke(btn3, 1.8)
				makeTextStroke(btn3, 1.6)
				local b3Cap = Instance.new("UITextSizeConstraint")
				b3Cap.MinTextSize = 11
				b3Cap.MaxTextSize = 14
				b3Cap.Parent = btn3
				btn3.MouseButton1Click:Connect(function()
					playClickSFX()
					Remotes.Get("PromptProduct"):FireServer(k3)
				end)
			end
		end

		-- Instant Unbox Utility Card
		local iu1 = MonetizationConfig.DEVELOPER_PRODUCTS.InstantUnbox
		local iuAll = MonetizationConfig.DEVELOPER_PRODUCTS.InstantUnboxAll
		local iuCard = Instance.new("Frame")
		iuCard.LayoutOrder = 9
		iuCard.Size = UDim2.new(1, 0, 0, 74)
		iuCard.BackgroundColor3 = Color3.new(1, 1, 1)
		iuCard.Parent = cagesCont
		makeCorner(iuCard, 10)
		makeStroke(iuCard, 2.2, Color3.fromRGB(68, 224, 255))
		makeGradient(iuCard, Color3.fromRGB(36, 132, 206), Color3.fromRGB(22, 62, 124))

		local iuBadge = Instance.new("Frame")
		iuBadge.Size = UDim2.fromOffset(52, 52)
		iuBadge.Position = UDim2.fromOffset(10, 11)
		iuBadge.BackgroundColor3 = Color3.fromRGB(20, 26, 38)
		iuBadge.BackgroundTransparency = 0.2
		iuBadge.Parent = iuCard
		makeCorner(iuBadge, 10)
		makeStroke(iuBadge, 1.8)
		local iuImg = Instance.new("ImageLabel")
		iuImg.Size = UDim2.fromScale(0.84, 0.84)
		iuImg.Position = UDim2.fromScale(0.08, 0.08)
		iuImg.BackgroundTransparency = 1
		iuImg.Image = "rbxassetid://131873598241809"
		iuImg.ScaleType = Enum.ScaleType.Fit
		iuImg.Parent = iuBadge

		local iuTitle = makeOutlinedLabel(iuCard, "INSTANT UNBOX PEN CRATES", UDim2.new(1, -352, 0, 24), UDim2.fromOffset(72, 8), Color3.new(1, 1, 1), 1.9)
		iuTitle.TextScaled = false
		iuTitle.TextSize = 14
		iuTitle.TextXAlignment = Enum.TextXAlignment.Left
		iuTitle.TextTruncate = Enum.TextTruncate.AtEnd

		local iuSub = makeOutlinedLabel(iuCard, "Skip hatch countdowns on placed crates in your Pen!", UDim2.new(1, -352, 0, 32), UDim2.fromOffset(72, 34), Color3.fromRGB(218, 244, 255), 1.5)
		iuSub.TextScaled = false
		iuSub.TextSize = 11
		iuSub.TextWrapped = true
		iuSub.TextXAlignment = Enum.TextXAlignment.Left

		local iuBtn1 = Instance.new("TextButton")
		iuBtn1.Size = UDim2.fromOffset(124, 34)
		iuBtn1.Position = UDim2.new(1, -264, 0.5, -17)
		iuBtn1.BackgroundColor3 = Color3.fromRGB(64, 214, 52)
		iuBtn1.Text = "1 Crate • R$ " .. tostring(iu1.priceRobux)
		iuBtn1.TextColor3 = Color3.new(1, 1, 1)
		iuBtn1.Font = Enum.Font.FredokaOne
		iuBtn1.TextScaled = false
		iuBtn1.TextSize = 13
		iuBtn1.Parent = iuCard
		makeCorner(iuBtn1, 7)
		makeStroke(iuBtn1, 1.8)
		makeTextStroke(iuBtn1, 1.6)
		iuBtn1.MouseButton1Click:Connect(function()
			playClickSFX()
			Remotes.Get("PromptProduct"):FireServer("InstantUnbox")
		end)

		local iuBtnAll = Instance.new("TextButton")
		iuBtnAll.Size = UDim2.fromOffset(124, 34)
		iuBtnAll.Position = UDim2.new(1, -132, 0.5, -17)
		iuBtnAll.BackgroundColor3 = Color3.fromRGB(255, 176, 28)
		iuBtnAll.Text = "ALL • R$ " .. tostring(iuAll.priceRobux)
		iuBtnAll.TextColor3 = Color3.new(1, 1, 1)
		iuBtnAll.Font = Enum.Font.FredokaOne
		iuBtnAll.TextScaled = false
		iuBtnAll.TextSize = 13
		iuBtnAll.Parent = iuCard
		makeCorner(iuBtnAll, 7)
		makeStroke(iuBtnAll, 1.8)
		makeTextStroke(iuBtnAll, 1.6)
		iuBtnAll.MouseButton1Click:Connect(function()
			playClickSFX()
			Remotes.Get("PromptProduct"):FireServer("InstantUnboxAll")
		end)

		-- =====================================================================
		-- TAB 3: TREADMILL SPEED LADDER + 8 CORE GAME PASSES
		-- =====================================================================
		local passCont = makeTabContainer("Passes")

		-- Progressive Treadmill Speed Ladder Banner (2x -> 4x -> 6x -> 12x -> 20x -> 32x)
		local slCard = Instance.new("Frame")
		slCard.LayoutOrder = 0
		slCard.Size = UDim2.new(1, 0, 0, 74)
		slCard.BackgroundColor3 = Color3.new(1, 1, 1)
		slCard.Parent = passCont
		makeCorner(slCard, 10)
		makeStroke(slCard, 2.4, Color3.fromRGB(112, 244, 255))
		makeGradient(slCard, Color3.fromRGB(48, 206, 255), Color3.fromRGB(36, 78, 212))

		local slBadge = Instance.new("Frame")
		slBadge.Size = UDim2.fromOffset(52, 52)
		slBadge.Position = UDim2.fromOffset(10, 11)
		slBadge.BackgroundColor3 = Color3.fromRGB(20, 26, 38)
		slBadge.BackgroundTransparency = 0.2
		slBadge.Parent = slCard
		makeCorner(slBadge, 10)
		makeStroke(slBadge, 1.8)
		local slImg = Instance.new("ImageLabel")
		slImg.Size = UDim2.fromScale(0.84, 0.84)
		slImg.Position = UDim2.fromScale(0.08, 0.08)
		slImg.BackgroundTransparency = 1
		slImg.Image = RewardConfig.ICONS.Speed
		slImg.ScaleType = Enum.ScaleType.Fit
		slImg.Parent = slBadge

		local slTitle = makeOutlinedLabel(slCard, "TREADMILL SPEED MULTIPLIER: 1x → 2x", UDim2.new(1, -248, 0, 22), UDim2.fromOffset(72, 8), Color3.new(1, 1, 1), 1.9)
		slTitle.TextScaled = true
		slTitle.TextXAlignment = Enum.TextXAlignment.Left
		local slTCap = Instance.new("UITextSizeConstraint")
		slTCap.MinTextSize = 11
		slTCap.MaxTextSize = 15
		slTCap.Parent = slTitle
		speedLadderTitleRef = slTitle

		local slSub = makeOutlinedLabel(slCard, "Step-by-step ladder (2x → 4x → 6x → 12x → 20x → 32x MAX)", UDim2.new(1, -248, 0, 32), UDim2.fromOffset(72, 34), Color3.fromRGB(224, 248, 255), 1.4)
		slSub.TextScaled = false
		slSub.TextSize = 11
		slSub.TextWrapped = true
		slSub.TextXAlignment = Enum.TextXAlignment.Left
		speedLadderSubRef = slSub

		local slBtn = Instance.new("TextButton")
		slBtn.Size = UDim2.fromOffset(158, 38)
		slBtn.Position = UDim2.new(1, -168, 0.5, -19)
		slBtn.BackgroundColor3 = Color3.fromRGB(64, 214, 52)
		slBtn.Text = "Upgrade 2x • 2 R$"
		slBtn.TextColor3 = Color3.new(1, 1, 1)
		slBtn.Font = Enum.Font.FredokaOne
		slBtn.TextScaled = true
		slBtn.Parent = slCard
		makeCorner(slBtn, 8)
		makeStroke(slBtn, 1.9)
		makeTextStroke(slBtn, 1.6)
		local slBCap = Instance.new("UITextSizeConstraint")
		slBCap.MinTextSize = 11
		slBCap.MaxTextSize = 14
		slBCap.Parent = slBtn
		speedLadderBtnRef = slBtn
		slBtn.MouseButton1Click:Connect(function()
			playClickSFX()
			if shopNextSpeedKey ~= "" then
				Remotes.Get("PromptProduct"):FireServer(shopNextSpeedKey)
			else
				toastUI.show("MAX 32x Treadmill Speed already unlocked!", Color3.fromRGB(118, 255, 148))
			end
		end)

		local gpConfigs = {
			{ key = "DoubleCash", icon = "rbxassetid://114208508456921", topC = Color3.fromRGB(58, 224, 96), botC = Color3.fromRGB(24, 134, 62) },
			{ key = "VIP", icon = "rbxassetid://95171795624663", topC = Color3.fromRGB(255, 212, 62), botC = Color3.fromRGB(224, 122, 22) },
			{ key = "PersonalLuck", icon = "rbxassetid://99875220370358", topC = Color3.fromRGB(112, 238, 72), botC = Color3.fromRGB(38, 148, 52) },
			{ key = "DoublePull", icon = "rbxassetid://103550393547659", topC = Color3.fromRGB(48, 214, 242), botC = Color3.fromRGB(24, 118, 198) },
			{ key = "DualTowHook", icon = "rbxassetid://90023016797817", topC = Color3.fromRGB(72, 232, 162), botC = Color3.fromRGB(28, 142, 102) },
			{ key = "AutoUnboxCollect", icon = "rbxassetid://111762209270142", topC = Color3.fromRGB(255, 168, 52), botC = Color3.fromRGB(212, 68, 42) },
			{ key = "ExtraZooCapacity", icon = "rbxassetid://81876541751634", topC = Color3.fromRGB(255, 112, 178), botC = Color3.fromRGB(176, 48, 118) },
			{ key = "StealthCloak", icon = "rbxassetid://106672694243460", topC = Color3.fromRGB(118, 138, 238), botC = Color3.fromRGB(46, 56, 128) },
		}

		local rows = math.ceil(#gpConfigs / 2)
		local gpGridHolder = Instance.new("Frame")
		gpGridHolder.LayoutOrder = 1
		gpGridHolder.Size = UDim2.new(1, 0, 0, rows * 106 + math.max(0, rows - 1) * 8)
		gpGridHolder.BackgroundTransparency = 1
		gpGridHolder.Parent = passCont
		local gpGrid = Instance.new("UIGridLayout")
		gpGrid.CellSize = UDim2.fromOffset(286, 106)
		gpGrid.CellPadding = UDim2.fromOffset(8, 8)
		gpGrid.HorizontalAlignment = Enum.HorizontalAlignment.Center
		gpGrid.Parent = gpGridHolder

		for _, gpc in ipairs(gpConfigs) do
			local def = (MonetizationConfig.GAME_PASSES :: any)[gpc.key]
			local card = Instance.new("Frame")
			card.BackgroundColor3 = Color3.new(1, 1, 1)
			card.Parent = gpGridHolder
			makeCorner(card, 10)
			makeStroke(card, 2.2)
			makeGradient(card, gpc.topC, gpc.botC)

			local badge = Instance.new("Frame")
			badge.Size = UDim2.fromOffset(52, 52)
			badge.Position = UDim2.fromOffset(9, 10)
			badge.BackgroundColor3 = Color3.fromRGB(22, 28, 42)
			badge.BackgroundTransparency = 0.18
			badge.Parent = card
			makeCorner(badge, 26)
			makeStroke(badge, 2.0)
			local badgeImg = Instance.new("ImageLabel")
			badgeImg.Size = UDim2.fromScale(0.84, 0.84)
			badgeImg.Position = UDim2.fromScale(0.08, 0.08)
			badgeImg.BackgroundTransparency = 1
			badgeImg.Image = gpc.icon
			badgeImg.ScaleType = Enum.ScaleType.Fit
			badgeImg.Parent = badge

			local gpTitle = makeOutlinedLabel(card, def.name, UDim2.new(1, -74, 0, 22), UDim2.fromOffset(68, 6), Color3.new(1, 1, 1), 1.9)
			gpTitle.TextScaled = false
			gpTitle.TextSize = 14
			gpTitle.TextXAlignment = Enum.TextXAlignment.Left
			gpTitle.TextTruncate = Enum.TextTruncate.AtEnd

			local desc = makeOutlinedLabel(card, def.description, UDim2.new(1, -74, 0, 36), UDim2.fromOffset(68, 28), Color3.fromRGB(238, 255, 240), 1.4)
			desc.TextScaled = false
			desc.TextSize = 11
			desc.TextWrapped = true
			desc.TextXAlignment = Enum.TextXAlignment.Left
			desc.TextYAlignment = Enum.TextYAlignment.Top

			local buyBtn = Instance.new("TextButton")
			buyBtn.Size = UDim2.new(1, -78, 0, 28)
			buyBtn.Position = UDim2.fromOffset(68, 70)
			buyBtn.BackgroundColor3 = Color3.fromRGB(64, 214, 52)
			buyBtn.Text = "R$ " .. tostring(def.priceRobux)
			buyBtn.TextColor3 = Color3.new(1, 1, 1)
			buyBtn.Font = Enum.Font.FredokaOne
			buyBtn.TextScaled = false
			buyBtn.TextSize = 15
			buyBtn.Parent = card
			makeCorner(buyBtn, 7)
			makeStroke(buyBtn, 1.8)
			makeTextStroke(buyBtn, 1.7)
			table.insert(passBuyButtons, { key = gpc.key, btn = buyBtn, price = def.priceRobux })
			buyBtn.MouseButton1Click:Connect(function()
				playClickSFX()
				Remotes.Get("PromptGamePass"):FireServer(gpc.key)
			end)
		end

		-- =====================================================================
		-- TAB 4: TIMED BOOSTS / POTIONS & SERVER EVENTS
		-- =====================================================================
		local boostsCont = makeTabContainer("Boosts")
		local boostDefs = {
			{ key = "CashPotion15m", icon = "rbxassetid://84137979772384", attr = "PersonalBoost_Cash2x", topC = Color3.fromRGB(48, 206, 112), botC = Color3.fromRGB(22, 112, 64), isServer = false },
			{ key = "SpeedPotion15m", icon = "rbxassetid://77659601987094", attr = "PersonalBoost_Speed2x", topC = Color3.fromRGB(48, 186, 255), botC = Color3.fromRGB(24, 88, 178), isServer = false },
			{ key = "RainbowPotion15m", icon = "rbxassetid://105582749718875", attr = "PersonalBoost_RainbowMut", topC = Color3.fromRGB(224, 78, 255), botC = Color3.fromRGB(118, 32, 188), isServer = false },
			{ key = "ServerLuckBoost", icon = "rbxassetid://79797501520977", attr = nil, topC = Color3.fromRGB(186, 68, 255), botC = Color3.fromRGB(82, 28, 152), isServer = true },
			{ key = "CosmicCrateRain", icon = "rbxassetid://99169106570041", attr = nil, topC = Color3.fromRGB(255, 118, 48), botC = Color3.fromRGB(142, 34, 96), isServer = true },
		}

		for idx, bd in ipairs(boostDefs) do
			local def = (MonetizationConfig.DEVELOPER_PRODUCTS :: any)[bd.key]
			local card = Instance.new("Frame")
			card.LayoutOrder = idx
			card.Size = UDim2.new(1, 0, 0, 82)
			card.BackgroundColor3 = Color3.new(1, 1, 1)
			card.Parent = boostsCont
			makeCorner(card, 10)
			makeStroke(card, 2.2)
			makeGradient(card, bd.topC, bd.botC)

			local iconBox = Instance.new("Frame")
			iconBox.Size = UDim2.fromOffset(54, 54)
			iconBox.Position = UDim2.fromOffset(10, 14)
			iconBox.BackgroundColor3 = Color3.fromRGB(20, 26, 38)
			iconBox.BackgroundTransparency = 0.2
			iconBox.Parent = card
			makeCorner(iconBox, 10)
			makeStroke(iconBox, 1.8)
			local iconImg = Instance.new("ImageLabel")
			iconImg.Size = UDim2.fromScale(0.84, 0.84)
			iconImg.Position = UDim2.fromScale(0.08, 0.08)
			iconImg.BackgroundTransparency = 1
			iconImg.Image = bd.icon
			iconImg.ScaleType = Enum.ScaleType.Fit
			iconImg.Parent = iconBox

			local bTitle = makeOutlinedLabel(card, def.name, UDim2.new(1, -240, 0, 22), UDim2.fromOffset(74, 8), Color3.new(1, 1, 1), 1.9)
			bTitle.TextScaled = false
			bTitle.TextSize = 15
			bTitle.TextXAlignment = Enum.TextXAlignment.Left
			bTitle.TextTruncate = Enum.TextTruncate.AtEnd

			local descTxt = tostring(def.description or "")
			if def.cashCostBase then
				descTxt = descTxt .. "  (Cash: 2h Income)"
			end
			local bDesc = makeOutlinedLabel(card, descTxt, UDim2.new(1, -240, 0, 42), UDim2.fromOffset(74, 32), Color3.fromRGB(235, 248, 255), 1.4)
			bDesc.TextScaled = false
			bDesc.TextSize = 11
			bDesc.TextWrapped = true
			bDesc.TextXAlignment = Enum.TextXAlignment.Left
			bDesc.TextYAlignment = Enum.TextYAlignment.Top

			if bd.isServer then
				local srvTag = makeOutlinedLabel(card, "ALL SERVER", UDim2.fromOffset(78, 18), UDim2.new(1, -88, 0, 6), Color3.new(1, 1, 1), 1.5)
				srvTag.TextScaled = false
				srvTag.TextSize = 10
				srvTag.BackgroundColor3 = Color3.fromRGB(232, 62, 142)
				srvTag.BackgroundTransparency = 0
				makeCorner(srvTag, 5)
				makeStroke(srvTag, 1.4)
			elseif bd.attr then
				local actTag = makeOutlinedLabel(card, "ACTIVE", UDim2.fromOffset(108, 18), UDim2.new(1, -118, 0, 6), Color3.new(1, 1, 1), 1.5)
				actTag.TextScaled = false
				actTag.TextSize = 10
				actTag.BackgroundColor3 = Color3.fromRGB(36, 188, 86)
				actTag.BackgroundTransparency = 0
				actTag.Visible = false
				makeCorner(actTag, 5)
				makeStroke(actTag, 1.4)
				table.insert(boostStatusLabels, { attr = bd.attr, lbl = actTag })
			end

			if def.cashCostBase then
				local cashBtn = Instance.new("TextButton")
				cashBtn.Size = UDim2.fromOffset(104, 32)
				cashBtn.Position = UDim2.new(1, -218, 1, -40)
				cashBtn.BackgroundColor3 = Color3.fromRGB(48, 178, 96)
				cashBtn.Text = "$0"
				cashBtn.TextColor3 = Color3.new(1, 1, 1)
				cashBtn.Font = Enum.Font.FredokaOne
				cashBtn.TextScaled = true
				cashBtn.Parent = card
				makeCorner(cashBtn, 7)
				makeStroke(cashBtn, 1.8)
				makeTextStroke(cashBtn, 1.5)
				local cCap = Instance.new("UITextSizeConstraint")
				cCap.MinTextSize = 10
				cCap.MaxTextSize = 13
				cCap.Parent = cashBtn
				table.insert(cashPotionCostBtns, { prodKey = bd.key, baseCost = def.cashCostBase, btn = cashBtn })
				cashBtn.MouseButton1Click:Connect(function()
					playClickSFX()
					Remotes.Get("BuyCashBoost"):FireServer(bd.key)
				end)

				local rbxBtn = Instance.new("TextButton")
				rbxBtn.Size = UDim2.fromOffset(98, 32)
				rbxBtn.Position = UDim2.new(1, -108, 1, -40)
				rbxBtn.BackgroundColor3 = Color3.fromRGB(64, 214, 52)
				rbxBtn.Text = "R$ " .. tostring(def.priceRobux)
				rbxBtn.TextColor3 = Color3.new(1, 1, 1)
				rbxBtn.Font = Enum.Font.FredokaOne
				rbxBtn.TextScaled = false
				rbxBtn.TextSize = 14
				rbxBtn.Parent = card
				makeCorner(rbxBtn, 7)
				makeStroke(rbxBtn, 1.8)
				makeTextStroke(rbxBtn, 1.6)
				rbxBtn.MouseButton1Click:Connect(function()
					playClickSFX()
					Remotes.Get("PromptProduct"):FireServer(bd.key)
				end)
			else
				local rbxBtn = Instance.new("TextButton")
				rbxBtn.Size = UDim2.fromOffset(132, 34)
				rbxBtn.Position = UDim2.new(1, -142, 1, -42)
				rbxBtn.BackgroundColor3 = Color3.fromRGB(64, 214, 52)
				rbxBtn.Text = "Activate • R$ " .. tostring(def.priceRobux)
				rbxBtn.TextColor3 = Color3.new(1, 1, 1)
				rbxBtn.Font = Enum.Font.FredokaOne
				rbxBtn.TextScaled = true
				rbxBtn.Parent = card
				makeCorner(rbxBtn, 7)
				makeStroke(rbxBtn, 1.8)
				makeTextStroke(rbxBtn, 1.6)
				local rCap = Instance.new("UITextSizeConstraint")
				rCap.MinTextSize = 11
				rCap.MaxTextSize = 14
				rCap.Parent = rbxBtn
				rbxBtn.MouseButton1Click:Connect(function()
					playClickSFX()
					Remotes.Get("PromptProduct"):FireServer(bd.key)
				end)
			end
		end

		-- =====================================================================
		-- TAB 5: INSTANT % TOTAL CASH NOW & % TOTAL SPEED NOW PACKS
		-- =====================================================================
		local cashCont = makeTabContainer("Cash")

		local function buildPctSection(
			orderBase: number,
			headerIcon: string,
			headerTxt: string,
			headerCol: Color3,
			isCash: boolean,
			items: { { key: string, icon: string, topC: Color3, botC: Color3 } }
		)
			local hdrRow = Instance.new("Frame")
			hdrRow.LayoutOrder = orderBase
			hdrRow.Size = UDim2.new(1, 0, 0, 24)
			hdrRow.BackgroundTransparency = 1
			hdrRow.Parent = cashCont
			local hdrLay = Instance.new("UIListLayout")
			hdrLay.FillDirection = Enum.FillDirection.Horizontal
			hdrLay.HorizontalAlignment = Enum.HorizontalAlignment.Center
			hdrLay.VerticalAlignment = Enum.VerticalAlignment.Center
			hdrLay.Padding = UDim.new(0, 6)
			hdrLay.Parent = hdrRow
			local hdrImg = Instance.new("ImageLabel")
			hdrImg.Size = UDim2.fromOffset(20, 20)
			hdrImg.BackgroundTransparency = 1
			hdrImg.Image = headerIcon
			hdrImg.ScaleType = Enum.ScaleType.Fit
			hdrImg.Parent = hdrRow
			local hdr = makeOutlinedLabel(hdrRow, headerTxt, UDim2.fromOffset(0, 22), UDim2.new(), headerCol, 1.8)
			hdr.AutomaticSize = Enum.AutomaticSize.X
			hdr.TextScaled = false
			hdr.TextSize = 15

			local gridHolder = Instance.new("Frame")
			gridHolder.LayoutOrder = orderBase + 1
			gridHolder.Size = UDim2.new(1, 0, 0, 152)
			gridHolder.BackgroundTransparency = 1
			gridHolder.Parent = cashCont
			local g = Instance.new("UIGridLayout")
			g.CellSize = UDim2.fromOffset(140, 148)
			g.CellPadding = UDim2.fromOffset(8, 8)
			g.HorizontalAlignment = Enum.HorizontalAlignment.Center
			g.Parent = gridHolder

			for _, item in ipairs(items) do
				local def = (MonetizationConfig.DEVELOPER_PRODUCTS :: any)[item.key]
				local pct = if isCash then def.cashPercent else def.speedPercent
				local card = Instance.new("Frame")
				card.BackgroundColor3 = Color3.new(1, 1, 1)
				card.Parent = gridHolder
				makeCorner(card, 10)
				makeStroke(card, 2.2)
				makeGradient(card, item.topC, item.botC)

				local pctBadge = makeOutlinedLabel(card, string.format("+%d%%", math.round(pct * 100)), UDim2.new(1, -12, 0, 26), UDim2.fromOffset(6, 6), Color3.new(1, 1, 1), 2.1)
				pctBadge.TextScaled = false
				pctBadge.TextSize = 21

				local ico = Instance.new("ImageLabel")
				ico.Size = UDim2.fromOffset(38, 38)
				ico.Position = UDim2.new(0.5, -19, 0, 33)
				ico.BackgroundTransparency = 1
				ico.Image = item.icon
				ico.ScaleType = Enum.ScaleType.Fit
				ico.Parent = card

				local amtLbl = makeOutlinedLabel(card, if isCash then "+$0" else "+0 Spd", UDim2.new(1, -10, 0, 26), UDim2.fromOffset(5, 74), Color3.fromRGB(255, 244, 128), 1.8)
				amtLbl.TextScaled = true
				local aCap = Instance.new("UITextSizeConstraint")
				aCap.MinTextSize = 11
				aCap.MaxTextSize = 16
				aCap.Parent = amtLbl
				if isCash then
					table.insert(pctCashAmountLabels, { pct = def.cashPercent, minBase = def.minBaseCoins, lbl = amtLbl })
				else
					table.insert(pctSpeedAmountLabels, { pct = def.speedPercent, minBase = def.minBaseSpeed, lbl = amtLbl })
				end

				local buyBtn = Instance.new("TextButton")
				buyBtn.Size = UDim2.new(1, -14, 0, 30)
				buyBtn.Position = UDim2.new(0, 7, 1, -38)
				buyBtn.BackgroundColor3 = Color3.fromRGB(64, 214, 52)
				buyBtn.Text = "R$ " .. tostring(def.priceRobux)
				buyBtn.TextColor3 = Color3.new(1, 1, 1)
				buyBtn.Font = Enum.Font.FredokaOne
				buyBtn.TextScaled = false
				buyBtn.TextSize = 15
				buyBtn.Parent = card
				makeCorner(buyBtn, 7)
				makeStroke(buyBtn, 1.8)
				makeTextStroke(buyBtn, 1.6)
				buyBtn.MouseButton1Click:Connect(function()
					playClickSFX()
					Remotes.Get("PromptProduct"):FireServer(item.key)
				end)
			end
		end

		buildPctSection(0, RewardConfig.ICONS.Cash, "INSTANT +TOTAL CASH NOW (Live % of your Cash)", Color3.fromRGB(132, 255, 148), true, {
			{ key = "CashPct20", icon = RewardConfig.ICONS.Cash, topC = Color3.fromRGB(72, 212, 118), botC = Color3.fromRGB(28, 128, 72) },
			{ key = "CashPct40", icon = "rbxassetid://116893812774345", topC = Color3.fromRGB(58, 206, 178), botC = Color3.fromRGB(24, 112, 112) },
			{ key = "CashPct100", icon = RewardConfig.ICONS.OpChest, topC = Color3.fromRGB(58, 186, 242), botC = Color3.fromRGB(24, 88, 178) },
			{ key = "CashPct225", icon = "rbxassetid://71310761779466", topC = Color3.fromRGB(255, 198, 46), botC = Color3.fromRGB(214, 102, 24) },
		})

		buildPctSection(2, RewardConfig.ICONS.Speed, "INSTANT +TOTAL SPEED NOW (Live % of your Speed)", Color3.fromRGB(118, 232, 255), false, {
			{ key = "SpeedPct20", icon = RewardConfig.ICONS.Speed, topC = Color3.fromRGB(68, 206, 255), botC = Color3.fromRGB(24, 106, 198) },
			{ key = "SpeedPct40", icon = "rbxassetid://77659601987094", topC = Color3.fromRGB(122, 148, 255), botC = Color3.fromRGB(52, 68, 196) },
			{ key = "SpeedPct100", icon = "rbxassetid://131873598241809", topC = Color3.fromRGB(206, 86, 255), botC = Color3.fromRGB(108, 34, 192) },
			{ key = "SpeedPct225", icon = "rbxassetid://139625974528133", topC = Color3.fromRGB(255, 96, 62), botC = Color3.fromRGB(186, 32, 68) },
		})

		selectShopTab(activeShopTab)
	end

	renderShopModal = function()
		if not profile then return end
		buildShopSkeleton()
		refreshShopDynamicState()
	end

	openShopToTab = function(tabId: string)
		activeShopTab = tabId
		openModal("Shop")
		if shopBuilt then
			selectShopTab(tabId)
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
		local rarName = l.rarity or "Common"
		local rarAccent = ((GameConfig.RARITY_COLORS :: any)[rarName] :: Color3?) or l.beamColor
		local btn = addShopGridCard(
			lassosScroll,
			string.format("T%d: %s", l.tier, l.name),
			string.format("%s • Power: %s", rarName, FormatUtil.Number(l.pullPower)),
			"Range: " .. tostring(l.maxRange) .. " studs",
			rarAccent,
			if eq then "EQUIPPED" elseif owned then "EQUIP" elseif l.cost == 0 then "FREE" else "$" .. FormatUtil.Number(l.cost),
			if eq then Color3.fromRGB(82, 92, 112) elseif owned then Color3.fromRGB(58, 168, 232) else Color3.fromRGB(64, 206, 98),
			function(previewFrame)
				if lassoRef.iconAsset and lassoRef.iconAsset ~= "" then
					local img = Instance.new("ImageLabel")
					img.Name = "LassoSpriteIcon"
					img.AnchorPoint = Vector2.new(0.5, 0.5)
					img.Position = UDim2.fromScale(0.5, 0.5)
					img.Size = UDim2.fromScale(0.92, 0.92)
					img.BackgroundTransparency = 1
					img.ScaleType = Enum.ScaleType.Fit
					img.Image = lassoRef.iconAsset
					img.Interactable = false
					img.ZIndex = previewFrame.ZIndex + 1
					img.Parent = previewFrame
				else
					setViewportThumbnail(previewFrame, function()
						return AnimalVisualBuilder.BuildViewportLassoClone(lassoRef)
					end)
				end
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
				local isPrim = (v.rarity == "Primordial")
				local isDiv = (v.rarity == "Divine")
				local isCos = (v.rarity == "Cosmic")
				local isInf = (v.modelStyle == "InfernoBeast")
				local isThu = (v.modelStyle == "ThunderRacer")
				local isCyb = (v.modelStyle == "CyberSpeedster")
				local isRal = (v.modelStyle == "RallySport")
				btn.Text = if eq then "EQUIPPED" elseif owned then "EQUIP" elseif v.cost == 0 then "FREE" else "$" .. FormatUtil.Number(v.cost)
				btn.BackgroundColor3 = if eq
					then Color3.fromRGB(82, 92, 112)
					elseif owned then Color3.fromRGB(58, 168, 232)
					elseif isPrim then Color3.fromRGB(168, 52, 245)
					elseif isDiv then Color3.fromRGB(228, 166, 42)
					elseif isCos then Color3.fromRGB(54, 156, 248)
					elseif isInf then Color3.fromRGB(228, 68, 26)
					elseif isThu then Color3.fromRGB(232, 178, 22)
					elseif isCyb then Color3.fromRGB(168, 52, 238)
					elseif isRal then Color3.fromRGB(36, 134, 244)
					else Color3.fromRGB(64, 198, 98)
			end
		end
		return
	end
	clearScrollItems(vehiclesScroll)
	for idx, v in ipairs(VehicleConfig) do
		local owned = profile.ownedVehicles[v.id] == true
		local eq = profile.equippedVehicle == v.id
		local vRef = v
		local isPrim = (v.rarity == "Primordial")
		local isDiv = (v.rarity == "Divine")
		local isCos = (v.rarity == "Cosmic")
		local isInf = (v.modelStyle == "InfernoBeast")
		local isThu = (v.modelStyle == "ThunderRacer")
		local isCyb = (v.modelStyle == "CyberSpeedster")
		local isRal = (v.modelStyle == "RallySport")
		local isSpecial = isPrim or isDiv or isCos or isInf or isThu or isCyb or isRal
		local accentCol = if isPrim then Color3.fromRGB(198, 86, 255) elseif isDiv then Color3.fromRGB(255, 206, 86) elseif isCos then Color3.fromRGB(56, 224, 255) elseif isInf then Color3.fromRGB(255, 118, 24) elseif isThu then Color3.fromRGB(255, 212, 28) elseif isCyb then Color3.fromRGB(178, 56, 255) elseif isRal then Color3.fromRGB(48, 148, 255) else v.primaryColor
		local subLine = if isPrim
			then "✨ Halo • Wings • Void Boost • 3 Shields"
			elseif isDiv then "✨ Twin Halos • Wings • Divine Boost • 2 Shields"
			elseif isCos then "✨ Nebula Reactor • Fins • Warp Boost • 2 Shields"
			elseif isInf then "🔥 Twin Engines • Shocks • Overdrive • 2 Shields"
			elseif isThu then "⚡ Hood Coils • Active Spoiler • Thunder Boost"
			elseif isCyb then "🏍️ Cyber Lean • Hex Reactor • Cyber Boost"
			elseif isRal then "🏁 Off-Road Shocks • Rally Lights • Rally Boost"
			elseif v.shieldHits > 0 then (tostring(v.shieldHits) .. " Tackle Shield(s)")
			elseif v.ignoresTerrainPenalty then "Ignores Mud/Ice"
			else "Starter Quadbike"
		local btn = addShopGridCard(
			vehiclesScroll,
			v.name,
			string.format("%s x%s Speed | %d Tow", if isPrim then "🐉" elseif isDiv then "🪽" elseif isCos then "🌌" elseif isInf then "🔥" elseif isThu then "⚡" elseif isCyb then "🏍️" elseif isRal then "🏁" else "🚙", FormatUtil.Number(v.speedMultiplier), v.towCapacity),
			subLine,
			accentCol,
			if eq then "EQUIPPED" elseif owned then "EQUIP" elseif v.cost == 0 then "FREE" else "$" .. FormatUtil.Number(v.cost),
			if eq then Color3.fromRGB(82, 92, 112) elseif owned then Color3.fromRGB(58, 168, 232) elseif isPrim then Color3.fromRGB(168, 52, 245) elseif isDiv then Color3.fromRGB(228, 166, 42) elseif isCos then Color3.fromRGB(54, 156, 248) elseif isInf then Color3.fromRGB(228, 68, 26) elseif isThu then Color3.fromRGB(232, 178, 22) elseif isCyb then Color3.fromRGB(168, 52, 238) elseif isRal then Color3.fromRGB(36, 134, 244) else Color3.fromRGB(64, 198, 98),
			function(previewFrame)
				local thumbTarget: Frame = previewFrame
				if isSpecial then
					local RarityEffects = require(ReplicatedStorage.Modules.RarityEffects)
					local specialRarity = if isPrim then "Primordial" elseif isDiv then "Divine" elseif isCos then "Cosmic" elseif isInf then "Mythic" elseif isThu then "Legendary" elseif isCyb then "Epic" else "Rare"
					RarityEffects.ApplyThumbnailBackdrop(previewFrame, specialRarity, true, "None")
					local cardParent = previewFrame.Parent
					if cardParent then
						for _, ch in ipairs(cardParent:GetChildren()) do
							if ch:IsA("TextLabel") and ch.Text == vRef.name then
								RarityEffects.ApplyTextEffect(ch, specialRarity)
								break
							end
						end
					end
					local vpWrap = Instance.new("Frame")
					vpWrap.Name = if isPrim then "PrimordialVpWrap" elseif isDiv then "DivineVpWrap" elseif isCos then "CosmicVpWrap" elseif isInf then "InfernoVpWrap" elseif isThu then "ThunderVpWrap" elseif isCyb then "CyberVpWrap" else "RallyVpWrap"
					vpWrap.Size = UDim2.fromScale(1, 1)
					vpWrap.BackgroundTransparency = 1
					vpWrap.ZIndex = 3
					vpWrap.Parent = previewFrame
					thumbTarget = vpWrap

					local badge = makeOutlinedLabel(
						previewFrame,
						if isPrim then "★ PRIMORDIAL" elseif isDiv then "✦ DIVINE" elseif isCos then "✦ COSMIC" elseif isInf then "🔥 MYTHIC" elseif isThu then "⚡ LEGENDARY" elseif isCyb then "🏍️ EPIC" else "🏁 RARE",
						UDim2.fromOffset(if isPrim or isThu then 92 elseif isCyb or isRal then 68 else 74, 17),
						UDim2.fromOffset(4, 4),
						if isPrim then Color3.fromRGB(255, 224, 96) elseif isDiv then Color3.fromRGB(255, 248, 212) elseif isCos then Color3.fromRGB(168, 248, 255) elseif isInf then Color3.fromRGB(255, 226, 128) else Color3.fromRGB(228, 248, 255),
						1.4
					)
					badge.TextScaled = false
					badge.TextSize = 10
					badge.BackgroundTransparency = 0.14
					badge.BackgroundColor3 = if isPrim then Color3.fromRGB(46, 16, 78) elseif isDiv then Color3.fromRGB(92, 62, 16) elseif isCos then Color3.fromRGB(22, 34, 82) elseif isInf then Color3.fromRGB(92, 20, 18) elseif isThu then Color3.fromRGB(26, 44, 72) elseif isCyb then Color3.fromRGB(42, 18, 68) else Color3.fromRGB(22, 46, 86)
					badge.ZIndex = 6
					makeCorner(badge, 6)
					makeStroke(badge, 1.4, if isPrim then Color3.fromRGB(255, 196, 52) elseif isDiv then Color3.fromRGB(154, 240, 255) elseif isCos then Color3.fromRGB(48, 242, 255) elseif isInf then Color3.fromRGB(255, 134, 32) elseif isThu then Color3.fromRGB(255, 214, 28) elseif isCyb then Color3.fromRGB(38, 242, 255) else Color3.fromRGB(128, 204, 255))
				end
				local camOpts = if isSpecial then { fov = 30, yawDeg = 34, pitchDeg = 18, fill = 0.94, aspect = 1.75 } else nil
				if AnimalVisualBuilder.IsVehicleViewportReady(vRef) then
					setViewportThumbnail(thumbTarget, function()
						return AnimalVisualBuilder.BuildViewportVehicleClone(vRef)
					end, camOpts)
				else
					task.spawn(function()
						local built = AnimalVisualBuilder.BuildViewportVehicleClone(vRef)
						if not thumbTarget.Parent then
							built:Destroy()
							return
						end
						setViewportThumbnail(thumbTarget, function()
							return built
						end, camOpts)
					end)
				end
			end,
			function()
				local nowClk = os.clock()
				if nowClk - (tonumber(vehiclesWindow:GetAttribute("LastVehActionAt")) or 0) < 0.45 then
					return
				end
				vehiclesWindow:SetAttribute("LastVehActionAt", nowClk)
				local isOwned = profile and profile.ownedVehicles and profile.ownedVehicles[vRef.id] == true
				if isOwned then
					Remotes.Get("EquipVehicle"):FireServer(vRef.id)
				else
					Remotes.Get("BuyVehicle"):FireServer(vRef.id)
				end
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
			thumb.Size = UDim2.new(1, -4, 0, 74)
			thumb.Position = UDim2.fromOffset(2, 2)
			thumb.BackgroundTransparency = 1
			thumb.Parent = card
			setViewportThumbnail(thumb, function()
				return AnimalVisualBuilder.BuildViewportAnimalClone(a.speciesId, a.mutation)
			end)

			if a.mutation ~= "None" then
				makeOutlinedLabel(card, a.mutation, UDim2.new(1, -8, 0, 14), UDim2.fromOffset(4, 2), Color3.new(1, 1, 1), 1.6).TextXAlignment = Enum.TextXAlignment.Left
			end
			makeOutlinedLabel(card, sp and sp.name or a.speciesId, UDim2.new(1, -8, 0, 18), UDim2.new(0, 4, 1, -38), Color3.new(1, 1, 1), 1.8)
			makeOutlinedLabel(card, string.format("(%s KG)", FormatUtil.Weight(a.weightKg)), UDim2.new(1, -8, 0, 18), UDim2.new(0, 4, 1, -20), Color3.fromRGB(118, 224, 255), 1.8)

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
			thumb.Size = UDim2.fromOffset(56, 52)
			thumb.Position = UDim2.new(1, -58, 0, 24)
			thumb.BackgroundTransparency = 1
			thumb.ZIndex = 3
			thumb.Parent = box
			setViewportThumbnail(thumb, function()
				return AnimalVisualBuilder.BuildViewportAnimalClone(a.speciesId, a.mutation)
			end)
			makeOutlinedLabel(box, sp and sp.name or a.speciesId, UDim2.new(1, -10, 0, 20), UDim2.fromOffset(5, 4), Color3.new(1, 1, 1), 1.6).ZIndex = 3
			makeOutlinedLabel(box, string.format("%s%s kg", mutText, FormatUtil.Weight(a.weightKg)), UDim2.new(1, -58, 0, 18), UDim2.fromOffset(6, 26), Color3.fromRGB(168, 224, 255), 1.4).ZIndex = 3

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
		previewThumb.Size = UDim2.fromOffset(104, 72)
		previewThumb.AnchorPoint = Vector2.new(0.5, 0)
		previewThumb.Position = UDim2.new(0.5, 0, 0, 2)
		previewThumb.BackgroundTransparency = 1
		previewThumb.ZIndex = 4
		previewThumb.Parent = resultBox
		local topMut = (chances[1] and chances[1].mutation or "None") :: Types.AnimalMutation
		setViewportThumbnail(previewThumb, function()
			return AnimalVisualBuilder.BuildViewportAnimalClone(activeSpecId, if filledCount == 3 then topMut else "None")
		end, { aspect = 1.44 })

		local chanceParts: { string } = {}
		for i = 1, math.min(2, #chances) do
			local c = chances[i]
			table.insert(chanceParts, string.format("%d%% %s", c.chance, if c.mutation == "None" then "Normal" else c.mutation))
		end
		makeOutlinedLabel(
			resultBox,
			string.format("+%d%% Size -> %.2fx (%s KG) | Crate %.2fx", fMeta.sizeGainPct, boostedSize, FormatUtil.Weight(fMeta.expectedKg), crateScale),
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
	offlineWindow: Frame?,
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
			local mult = GameConfig.ComputeRebirthCashMultiplier(rebirths)
			return string.format(templateOrText, FormatUtil.Number(math.floor(baseCoins * mult)))
		end
		return templateOrText
	end

	local function decorateModalHeader(win: Frame, header: Frame, iconAsset: string, rightPillBtnText: string?, onRightPillClick: (() -> ())?): TextButton?
		for _, ch in ipairs(header:GetChildren()) do
			if ch:IsA("TextLabel") then
				ch.Position = UDim2.new(0, 48, 0.5, -15)
				ch.Size = UDim2.new(1, -210, 0, 30)
			end
		end
		local cornerIcon = Instance.new("ImageLabel")
		cornerIcon.Name = "HeaderCornerIcon"
		cornerIcon.Size = UDim2.fromOffset(48, 48)
		cornerIcon.Position = UDim2.fromOffset(-8, -6)
		cornerIcon.BackgroundTransparency = 1
		cornerIcon.Image = iconAsset
		cornerIcon.ScaleType = Enum.ScaleType.Fit
		cornerIcon.ZIndex = 6
		cornerIcon.Parent = win

		if rightPillBtnText and onRightPillClick then
			local actBtn = Instance.new("TextButton")
			actBtn.Name = "HeaderActionButton"
			actBtn.Size = UDim2.fromOffset(112, 30)
			actBtn.Position = UDim2.new(1, -158, 0.5, -15)
			actBtn.BackgroundColor3 = Color3.new(1, 1, 1)
			actBtn.Text = rightPillBtnText
			actBtn.TextColor3 = Color3.new(1, 1, 1)
			actBtn.Font = Enum.Font.FredokaOne
			actBtn.TextScaled = false
			actBtn.TextSize = 15
			actBtn.ZIndex = 4
			actBtn.Parent = header
			makeCorner(actBtn, 8)
			makeStroke(actBtn, 2.0)
			makeTextStroke(actBtn, 1.8)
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
		onClick: () -> (),
		studStyle: boolean?
	): (Frame, TextButton)
		local card = Instance.new("Frame")
		card.BackgroundColor3 = Color3.new(1, 1, 1)
		card.Parent = parent
		makeCorner(card, 10)
		makeStroke(card, if studStyle then 2.8 else 2.4, if isOP then Color3.fromRGB(255, 228, 120) else Color3.fromRGB(16, 20, 28))

		if themeKey == "Rainbow" then
			local grad = Instance.new("UIGradient")
			grad.Rotation = 35
			grad.Color = RAINBOW_SEQ
			grad.Parent = card
		else
			local th = THEME_COLORS[themeKey] or THEME_COLORS.Blue
			makeGradient(card, th.c1, th.c2, 90)
		end

		if studStyle then
			applyStudOverlay(card, 10, if themeKey == "Rainbow" then 0.30 else 0.22, 22)
		end

		if isOP then
			local opLbl = makeOutlinedLabel(card, "OP", UDim2.fromOffset(36, 20), UDim2.new(1, -28, 0, -5), Color3.fromRGB(255, 78, 52), 2.2)
			opLbl.TextScaled = false
			opLbl.TextSize = 14
			opLbl.Rotation = 16
			opLbl.ZIndex = 5
		end

		local titleLbl = makeOutlinedLabel(
			card,
			titleText,
			UDim2.new(1, -8, 0, titleSizePx + 6),
			UDim2.fromOffset(4, 3),
			if isOP then Color3.fromRGB(255, 228, 72) else Color3.new(1, 1, 1),
			2.2
		)
		titleLbl.TextScaled = false
		titleLbl.TextSize = titleSizePx
		titleLbl.ZIndex = 3

		local iconHolder = Instance.new("ImageLabel")
		iconHolder.AnchorPoint = Vector2.new(0.5, 0.5)
		iconHolder.Size = UDim2.fromOffset(iconSizePx, iconSizePx)
		iconHolder.Position = UDim2.fromScale(0.5, 0.43)
		iconHolder.BackgroundTransparency = 1
		iconHolder.Image = (RewardConfig.ICONS :: any)[iconKey] or RewardConfig.ICONS.Crate
		iconHolder.ScaleType = Enum.ScaleType.Fit
		iconHolder.ZIndex = 3
		iconHolder.Parent = card

		local subLbl = makeOutlinedLabel(card, subText, UDim2.new(1, -12, 0, 18), UDim2.new(0, 6, 1, -54), Color3.new(1, 1, 1), 1.8)
		subLbl.TextScaled = true
		subLbl.ZIndex = 3
		local subCap = Instance.new("UITextSizeConstraint")
		subCap.MinTextSize = 10
		subCap.MaxTextSize = 14
		subCap.Parent = subLbl

		local btn = Instance.new("TextButton")
		btn.Size = UDim2.new(0.88, 0, 0, 28)
		btn.Position = UDim2.new(0.06, 0, 1, -33)
		btn.BackgroundColor3 = Color3.new(1, 1, 1)
		btn.Text = btnLabel
		btn.TextColor3 = Color3.new(1, 1, 1)
		btn.Font = Enum.Font.FredokaOne
		btn.TextScaled = true
		btn.ZIndex = 3
		btn.Parent = card
		makeCorner(btn, 7)
		makeStroke(btn, if studStyle then 2.2 else 2.0)
		makeTextStroke(btn, 1.8)
		local btnCap = Instance.new("UITextSizeConstraint")
		btnCap.MinTextSize = 10
		btnCap.MaxTextSize = 14
		btnCap.Parent = btn
		local btnPad = Instance.new("UIPadding")
		btnPad.PaddingLeft = UDim.new(0, 5)
		btnPad.PaddingRight = UDim.new(0, 5)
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

		if studStyle then
			local bStud = applyStudOverlay(btn, 7, 0.68, 16)
			bStud.ZIndex = 3
		end

		btn.MouseButton1Click:Connect(function()
			playClickSFX()
			onClick()
		end)
		return card, btn
	end

	-- ----------------------------
	-- 1) CLEAN REBIRTH MODAL (Compact & Uniform Typography)
	-- ----------------------------
	local rebirthWindow = Instance.new("Frame")
	rebirthWindow.Name = "RebirthModal"
	rebirthWindow.AnchorPoint = Vector2.new(0.5, 0.5)
	rebirthWindow.Size = UDim2.fromOffset(500, 306)
	rebirthWindow.Position = UDim2.fromScale(0.5, 0.5)
	rebirthWindow.BackgroundColor3 = Color3.fromRGB(28, 30, 38)
	rebirthWindow.Visible = false
	rebirthWindow.Parent = gui
	makeCorner(rebirthWindow, 12)
	makeStroke(rebirthWindow, 3.0)

	local rebHeader = makeWindowHeader(rebirthWindow, "Rebirth", Color3.fromRGB(224, 76, 238), Color3.fromRGB(138, 28, 186), function()
		openModal(nil)
	end)
	decorateModalHeader(rebirthWindow, rebHeader, RewardConfig.ICONS.Rebirth, nil, nil)

	local rebirthBody = Instance.new("Frame")
	rebirthBody.Size = UDim2.new(1, -24, 1, -58)
	rebirthBody.Position = UDim2.fromOffset(12, 50)
	rebirthBody.BackgroundTransparency = 1
	rebirthBody.Parent = rebirthWindow

	local function makeRebMultTile(posScaleX: number, label: string, multText: string, topCol: Color3, botCol: Color3)
		local tile = Instance.new("Frame")
		tile.Size = UDim2.new(0.425, 0, 0, 64)
		tile.Position = UDim2.new(posScaleX, 0, 0, 10)
		tile.BackgroundColor3 = Color3.new(1, 1, 1)
		tile.Parent = rebirthBody
		makeCorner(tile, 8)
		makeStroke(tile, 2.2)
		makeGradient(tile, topCol, botCol, 90)

		local tag = makeOutlinedLabel(tile, label, UDim2.new(1, 0, 0, 20), UDim2.fromOffset(0, -10), Color3.new(1, 1, 1), 2.0)
		tag.TextScaled = false
		tag.TextSize = 14
		tag.ZIndex = 3

		local val = makeOutlinedLabel(tile, multText, UDim2.new(1, -12, 1, -12), UDim2.fromOffset(6, 7), Color3.new(1, 1, 1), 2.2)
		val.TextScaled = true
		val.ZIndex = 2
		local valCap = Instance.new("UITextSizeConstraint")
		valCap.MinTextSize = 13
		valCap.MaxTextSize = 21
		valCap.Parent = val
	end

	local lastRebirthClickAt = 0

	local function renderRebirthModal()
		for _, ch in ipairs(rebirthBody:GetChildren()) do ch:Destroy() end
		if not profile then return end

		local curReb = profile.rebirths or 0
		local reqSpd = math.floor(GameConfig.ECONOMY.REBIRTH_BASE_SPEED * math.pow(2.1, curReb))
		local reqCoins = math.floor(GameConfig.ECONOMY.REBIRTH_BASE_COINS * math.pow(GameConfig.ECONOMY.REBIRTH_GROWTH, curReb))
		local ready = (profile.speedStat >= reqSpd) and (profile.coins >= reqCoins)

		local curMult = GameConfig.ComputeRebirthCashMultiplier(curReb)
		local nextMult = GameConfig.ComputeRebirthCashMultiplier(curReb + 1)

		makeRebMultTile(0, "Rebirth " .. tostring(curReb), "X" .. FormatUtil.Multiplier(curMult) .. " Money", Color3.fromRGB(128, 255, 62), Color3.fromRGB(52, 198, 24))
		local arrowLbl = makeOutlinedLabel(rebirthBody, ">>", UDim2.new(0.15, 0, 0, 64), UDim2.new(0.425, 0, 0, 10), Color3.fromRGB(118, 212, 255), 2.5)
		arrowLbl.TextScaled = false
		arrowLbl.TextSize = 26
		makeRebMultTile(0.575, "Rebirth " .. tostring(curReb + 1), "X" .. FormatUtil.Multiplier(nextMult) .. " Money", Color3.fromRGB(142, 255, 72), Color3.fromRGB(58, 212, 28))

		local reqBox = Instance.new("Frame")
		reqBox.Size = UDim2.new(1, 0, 0, 74)
		reqBox.Position = UDim2.fromOffset(0, 84)
		reqBox.BackgroundColor3 = Color3.fromRGB(36, 40, 52)
		reqBox.Parent = rebirthBody
		makeCorner(reqBox, 8)
		makeStroke(reqBox, 2.0)

		local reqTitle = makeOutlinedLabel(reqBox, "Requirements:", UDim2.new(1, -16, 0, 20), UDim2.fromOffset(8, 4), Color3.new(1, 1, 1), 1.9)
		reqTitle.TextScaled = false
		reqTitle.TextSize = 15

		local reqDetail = makeOutlinedLabel(
			reqBox,
			string.format("👟 Speed: %s / %s   •   💵 Cash: $%s / $%s", FormatUtil.Number(profile.speedStat), FormatUtil.Number(reqSpd), FormatUtil.Number(profile.coins), FormatUtil.Number(reqCoins)),
			UDim2.new(1, -16, 0, 18),
			UDim2.fromOffset(8, 24),
			if ready then Color3.fromRGB(128, 255, 148) else Color3.fromRGB(235, 240, 248),
			1.6
		)
		reqDetail.TextScaled = true
		local reqDetailCap = Instance.new("UITextSizeConstraint")
		reqDetailCap.MinTextSize = 11
		reqDetailCap.MaxTextSize = 14
		reqDetailCap.Parent = reqDetail

		local pct = 0.5 * math.clamp(profile.speedStat / math.max(1, reqSpd), 0, 1) + 0.5 * math.clamp(profile.coins / math.max(1, reqCoins), 0, 1)
		local track = Instance.new("Frame")
		track.Size = UDim2.new(1, -20, 0, 20)
		track.Position = UDim2.fromOffset(10, 46)
		track.BackgroundColor3 = Color3.fromRGB(18, 20, 26)
		track.Parent = reqBox
		makeCorner(track, 6)
		makeStroke(track, 1.8)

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

		local curTreadLv = math.clamp(math.floor(tonumber(profile.treadmillLevel) or 1), 1, GameConfig.TREADMILL.MAX_LEVEL)
		local resetNote = makeOutlinedLabel(
			rebirthBody,
			string.format("⚠ Resets: Cash & Treadmill (Lv.%d -> Lv.1)  •  Keeps: Speed, Pets & Gear", curTreadLv),
			UDim2.new(1, 0, 0, 18),
			UDim2.fromOffset(0, 163),
			Color3.fromRGB(255, 206, 118),
			1.5
		)
		resetNote.TextScaled = true
		local resetNoteCap = Instance.new("UITextSizeConstraint")
		resetNoteCap.MinTextSize = 10
		resetNoteCap.MaxTextSize = 13
		resetNoteCap.Parent = resetNote

		-- Action Row: Rebirth OR Skip
		local doRebirthBtn = Instance.new("TextButton")
		doRebirthBtn.Size = UDim2.new(0.425, 0, 0, 48)
		doRebirthBtn.Position = UDim2.fromOffset(0, 188)
		doRebirthBtn.BackgroundColor3 = Color3.new(1, 1, 1)
		doRebirthBtn.Text = "Rebirth"
		doRebirthBtn.TextColor3 = Color3.new(1, 1, 1)
		doRebirthBtn.Font = Enum.Font.FredokaOne
		doRebirthBtn.TextScaled = false
		doRebirthBtn.TextSize = 21
		doRebirthBtn.Parent = rebirthBody
		makeCorner(doRebirthBtn, 8)
		makeStroke(doRebirthBtn, 2.2)
		makeTextStroke(doRebirthBtn, 2.0)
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

		local orLbl = makeOutlinedLabel(rebirthBody, "OR", UDim2.new(0.15, 0, 0, 48), UDim2.new(0.425, 0, 0, 188), Color3.new(1, 1, 1), 2.1)
		orLbl.TextScaled = false
		orLbl.TextSize = 18

		local skipBtn = Instance.new("TextButton")
		skipBtn.Size = UDim2.new(0.425, 0, 0, 48)
		skipBtn.Position = UDim2.new(0.575, 0, 0, 188)
		skipBtn.BackgroundColor3 = Color3.new(1, 1, 1)
		skipBtn.Text = ""
		skipBtn.Parent = rebirthBody
		makeCorner(skipBtn, 8)
		makeStroke(skipBtn, 2.2)
		makeGradient(skipBtn, Color3.fromRGB(224, 56, 255), Color3.fromRGB(138, 22, 232), 90)

		local skipTitle = makeOutlinedLabel(skipBtn, "Skip", UDim2.new(1, -12, 0, 26), UDim2.fromOffset(6, 4), Color3.new(1, 1, 1), 2.0)
		skipTitle.TextScaled = false
		skipTitle.TextSize = 20
		local skipSub = makeOutlinedLabel(skipBtn, "[bypass reqs]", UDim2.new(1, -12, 0, 15), UDim2.fromOffset(6, 29), Color3.fromRGB(255, 198, 56), 1.6)
		skipSub.TextScaled = false
		skipSub.TextSize = 12

		local skipPrice = makeOutlinedLabel(skipBtn, "R$ 19", UDim2.fromOffset(54, 18), UDim2.new(1, -46, 0, -7), Color3.fromRGB(118, 255, 118), 2.0)
		skipPrice.TextScaled = false
		skipPrice.TextSize = 14
		skipPrice.ZIndex = 4

		skipBtn.MouseButton1Click:Connect(function()
			playClickSFX()
			Remotes.Get("PromptProduct"):FireServer("SkipRebirth")
		end)
	end

	-- ----------------------------
	-- 2) DAILY REWARDS MODAL (Compact 7-Day Grid)
	-- ----------------------------
	local dailyWindow = Instance.new("Frame")
	dailyWindow.Name = "DailyModal"
	dailyWindow.AnchorPoint = Vector2.new(0.5, 0.5)
	dailyWindow.Size = UDim2.fromOffset(640, 386)
	dailyWindow.Position = UDim2.fromScale(0.5, 0.5)
	dailyWindow.BackgroundColor3 = Color3.fromRGB(24, 28, 38)
	dailyWindow.Visible = false
	dailyWindow.Parent = gui
	makeCorner(dailyWindow, 12)
	makeStroke(dailyWindow, 3.0)

	local dailyHeader = makeWindowHeader(dailyWindow, "Daily Rewards", Color3.fromRGB(64, 186, 255), Color3.fromRGB(24, 114, 218), function()
		openModal(nil)
	end)
	decorateModalHeader(dailyWindow, dailyHeader, RewardConfig.ICONS.Daily, "CLAIM ALL", function()
		Remotes.Get("ClaimDailyReward"):FireServer()
	end)

	local dailyBody = Instance.new("Frame")
	dailyBody.Size = UDim2.new(1, -20, 1, -58)
	dailyBody.Position = UDim2.fromOffset(10, 50)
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
		local scaleCtx: RewardConfig.RewardScaleContext = {
			incomePerSec = tonumber(localPlayer:GetAttribute("IncomePerSec")) or currentPenIncome,
			speedStat = tonumber(profile.speedStat) or 0,
			effectiveSpeed = tonumber(localPlayer:GetAttribute("EffectiveSpeedStat")) or (tonumber(profile.speedStat) or 0),
			stepGainPerPulse = tonumber(localPlayer:GetAttribute("StepGainPerPulse")) or GameConfig.GetTreadmillBaseStep(profile.treadmillLevel),
			rebirths = profile.rebirths or 0,
		}

		for idx, def in ipairs(RewardConfig.DAILY) do
			local isDone = (not canClaim and idx <= curStreak) or (canClaim and idx < nextDay)
			local isNext = (idx == nextDay)
			local st: "CLAIMED" | "CLAIM" | "LOCKED" = if isDone then "CLAIMED" elseif isNext and canClaim then "CLAIM" else "LOCKED"
			local btnTxt = if st == "CLAIMED"
				then "CLAIMED"
				elseif st == "CLAIM" then "CLAIM"
				elseif isNext then formatDurationClock(remSecs)
				else "LOCKED"
			local subTxt = RewardConfig.FormatBundleText(def, scaleCtx)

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
					56,
					16,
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
					84,
					20,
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
	-- 3) AFK / PLAYTIME GIFTS MODAL (Compact 3x3 Grid)
	-- ----------------------------
	local afkWindow = Instance.new("Frame")
	afkWindow.Name = "AfkModal"
	afkWindow.AnchorPoint = Vector2.new(0.5, 0.5)
	afkWindow.Size = UDim2.fromOffset(640, 404)
	afkWindow.Position = UDim2.fromScale(0.5, 0.5)
	afkWindow.BackgroundColor3 = Color3.fromRGB(24, 24, 38)
	afkWindow.Visible = false
	afkWindow.Parent = gui
	makeCorner(afkWindow, 12)
	makeStroke(afkWindow, 3.2)
	applyStudOverlay(afkWindow, 12, 0.84, 24)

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
	afkHeader.ZIndex = 2
	applyStudOverlay(afkHeader, 12, 0.24, 22)
	local afkHeaderActBtn = decorateModalHeader(afkWindow, afkHeader, RewardConfig.ICONS.Gift, "CLAIM ALL", function()
		if isAllAfkClaimed(profile) then
			Remotes.Get("ResetAfkCycle"):FireServer()
		else
			Remotes.Get("ClaimAllAfkGifts"):FireServer()
		end
	end)
	if afkHeaderActBtn then
		applyStudOverlay(afkHeaderActBtn, 8, 0.68, 18)
	end

	local afkSessionBadge = makeOutlinedLabel(afkHeader, "00:00", UDim2.fromOffset(80, 26), UDim2.new(1, -246, 0.5, -13), Color3.fromRGB(134, 248, 172), 1.9)
	afkSessionBadge.TextScaled = false
	afkSessionBadge.TextSize = 15
	afkSessionBadge.TextXAlignment = Enum.TextXAlignment.Right
	afkSessionBadge.ZIndex = 4

	local afkBody = Instance.new("Frame")
	afkBody.Size = UDim2.new(1, -20, 1, -58)
	afkBody.Position = UDim2.fromOffset(10, 50)
	afkBody.BackgroundTransparency = 1
	afkBody.ZIndex = 2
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
		local allDone = isAllAfkClaimed(profile)
		local scaleCtx: RewardConfig.RewardScaleContext = {
			incomePerSec = tonumber(localPlayer:GetAttribute("IncomePerSec")) or currentPenIncome,
			speedStat = tonumber(profile.speedStat) or 0,
			effectiveSpeed = tonumber(localPlayer:GetAttribute("EffectiveSpeedStat")) or (tonumber(profile.speedStat) or 0),
			stepGainPerPulse = tonumber(localPlayer:GetAttribute("StepGainPerPulse")) or GameConfig.GetTreadmillBaseStep(profile.treadmillLevel),
			rebirths = profile.rebirths or 0,
		}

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
			local subTxt = RewardConfig.FormatBundleText(def, scaleCtx)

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
				44,
				15,
				function()
					Remotes.Get("ClaimAfkGift"):FireServer(idx)
				end,
				true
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
indexRightTabs.Position = UDim2.new(1, 6, 0, 54)
indexRightTabs.BackgroundTransparency = 1
indexRightTabs.Parent = indexWindow

local indexScroll = Instance.new("ScrollingFrame")
indexScroll.Size = UDim2.new(0, 468, 1, -108)
indexScroll.Position = UDim2.fromOffset(10, 54)
indexScroll.BackgroundColor3 = Color3.fromRGB(20, 24, 32)
indexScroll.ScrollBarThickness = 7
indexScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
indexScroll.CanvasSize = UDim2.fromScale(0, 0)
indexScroll.Parent = indexWindow
makeCorner(indexScroll, 8)
makeStroke(indexScroll, 2, Color3.fromRGB(14, 16, 22))

local inspectPanel = Instance.new("Frame")
inspectPanel.Size = UDim2.new(1, -496, 1, -108)
inspectPanel.Position = UDim2.fromOffset(486, 54)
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

	-- Glossy Blue Top Header ("Pet Index" — uniform 46px height & typography matching all other modals)
	local header = Instance.new("Frame")
	header.Name = "PetIndexHeader"
	header.Size = UDim2.new(1, 0, 0, 46)
	header.BackgroundColor3 = Color3.fromRGB(48, 162, 244)
	header.BorderSizePixel = 0
	header.Parent = indexWindow
	makeCorner(header, 11)
	makeStroke(header, 2.2, Color3.fromRGB(12, 14, 18))
	makeGradient(header, Color3.fromRGB(82, 204, 255), Color3.fromRGB(28, 128, 224), 90)

	local cornerBadge = Instance.new("Frame")
	cornerBadge.Size = UDim2.fromOffset(38, 38)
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

	local titleLbl = makeOutlinedLabel(header, "Pet Index", UDim2.new(0.45, 0, 0, 30), UDim2.new(0, 54, 0.5, -15), Color3.new(1, 1, 1), 2.1)
	titleLbl.TextScaled = false
	titleLbl.TextSize = 21
	titleLbl.TextXAlignment = Enum.TextXAlignment.Left
	titleLbl.ZIndex = 4

	local headerClaimAllBtn = Instance.new("TextButton")
	headerClaimAllBtn.Size = UDim2.fromOffset(132, 30)
	headerClaimAllBtn.Position = UDim2.new(1, -178, 0.5, -15)
	headerClaimAllBtn.BackgroundColor3 = Color3.fromRGB(84, 226, 56)
	headerClaimAllBtn.Text = "CLAIM ALL (0)"
	headerClaimAllBtn.TextColor3 = Color3.new(1, 1, 1)
	headerClaimAllBtn.Font = Enum.Font.FredokaOne
	headerClaimAllBtn.TextScaled = false
	headerClaimAllBtn.TextSize = 14
	headerClaimAllBtn.ZIndex = 4
	headerClaimAllBtn.Parent = header
	makeCorner(headerClaimAllBtn, 8)
	makeStroke(headerClaimAllBtn, 2.0, Color3.fromRGB(12, 14, 18))
	makeTextStroke(headerClaimAllBtn, 1.8)
	local claimAllPad = Instance.new("UIPadding")
	claimAllPad.PaddingLeft = UDim.new(0, 6)
	claimAllPad.PaddingRight = UDim.new(0, 6)
	claimAllPad.Parent = headerClaimAllBtn
	headerClaimAllBtn.MouseButton1Click:Connect(function()
		playClickSFX()
		Remotes.Get("ClaimAllIndexRewards"):FireServer()
	end)

	local closeBtn = Instance.new("TextButton")
	closeBtn.Size = UDim2.fromOffset(32, 32)
	closeBtn.Position = UDim2.new(1, -39, 0.5, -16)
	closeBtn.BackgroundColor3 = Color3.fromRGB(238, 62, 72)
	closeBtn.Text = "×"
	closeBtn.TextColor3 = Color3.new(1, 1, 1)
	closeBtn.Font = Enum.Font.FredokaOne
	closeBtn.TextScaled = false
	closeBtn.TextSize = 22
	closeBtn.ZIndex = 4
	closeBtn.Parent = header
	makeCorner(closeBtn, 8)
	makeStroke(closeBtn, 2.0, Color3.fromRGB(12, 14, 18))
	makeTextStroke(closeBtn, 1.8)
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

	type IndexTileRefs = {
		cardFrame: Frame,
		stroke: UIStroke,
		vpHolder: Frame,
		nameLbl: TextLabel,
		exDot: TextLabel,
		thumbSig: string,
		textEffectApplied: boolean,
	}
	type IndexZoneRefs = {
		biomeId: string,
		poolCount: number,
		pFill: Frame,
		pLbl: TextLabel,
		zRewBox: Frame,
	}
	type IndexRightTabRef = {
		id: string,
		stroke: UIStroke,
		dot: TextLabel?,
	}

	local indexBuilt = false
	local indexCardStrokes: { [string]: UIStroke } = {}
	local indexTileRefs: { [string]: IndexTileRefs } = {}
	local indexZoneRefs: { IndexZoneRefs } = {}
	local indexRightTabRefs: { IndexRightTabRef } = {}
	local indexTotalFill: Frame? = nil
	local indexTotalLbl: TextLabel? = nil
	local lastInspectSig = ""

	local function updateIndexSelectionStrokes()
		for spId, st in pairs(indexCardStrokes) do
			local isSel = (spId == selectedIndexSpeciesId)
			st.Thickness = if isSel then 3 else 2
			st.Color = if isSel then Color3.new(1, 1, 1) else Color3.fromRGB(14, 16, 20)
		end
	end

	local function renderInspectPanel()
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

		local nextInspectSig = string.format("%s|%d|%d|%s", selSpec.id, if selIsDisc then 1 else 0, if selEntry and selEntry.rewardClaimed then 1 else 0, tostring(selMut))
		if nextInspectSig == lastInspectSig and inspectPanel:FindFirstChild("InspectShowcaseCard") then
			return
		end
		lastInspectSig = nextInspectSig

		for _, ch in ipairs(inspectPanel:GetChildren()) do
			if not ch:IsA("UICorner") and not ch:IsA("UIStroke") and not ch:IsA("UIGradient") then ch:Destroy() end
		end

		local showcaseCard = Instance.new("Frame")
		showcaseCard.Name = "InspectShowcaseCard"
		showcaseCard.Size = UDim2.new(1, -14, 0, 102)
		showcaseCard.Position = UDim2.fromOffset(7, 8)
		showcaseCard.ZIndex = 1
		showcaseCard.Parent = inspectPanel
		makeCorner(showcaseCard, 8)
		makeStroke(showcaseCard, 2.2, Color3.fromRGB(14, 16, 22))
		RarityEffects.ApplyThumbnailBackdrop(showcaseCard, selSpec.rarity, selIsDisc, selMut)

		local vpInspect = Instance.new("Frame")
		vpInspect.Size = UDim2.new(1, -2, 1, 0)
		vpInspect.Position = UDim2.fromOffset(1, 0)
		vpInspect.BackgroundTransparency = 1
		vpInspect.ZIndex = 3
		vpInspect.Parent = showcaseCard
		setViewportThumbnail(vpInspect, function()
			return AnimalVisualBuilder.BuildViewportAnimalClone(selSpec.id, selMut, not selIsDisc)
		end, { fill = 0.94, aspect = 1.65 })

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
		makeOutlinedLabel(wtPill, if selIsDisc then (FormatUtil.Weight(selSpec.baseWeightKg) .. " kg") else "??? kg", UDim2.fromScale(1, 1), UDim2.new(), Color3.new(1, 1, 1), 1.4)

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

	local function ensureIndexSkeletonBuilt()
		if indexBuilt then
			return
		end
		indexBuilt = true
		table.clear(indexCardStrokes)
		table.clear(indexTileRefs)
		table.clear(indexZoneRefs)
		table.clear(indexRightTabRefs)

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
			local tabStroke = makeStroke(b, if indexRightTab == rt.id then 3 else 2, if indexRightTab == rt.id then Color3.fromRGB(255, 240, 120) else Color3.fromRGB(14, 15, 18))
			makeTextStroke(b, 2)
			makeGradient(b, rt.col1, rt.col2)
			local dot: TextLabel? = nil
			if i == 1 then
				local d = makeOutlinedLabel(b, "!", UDim2.fromOffset(20, 20), UDim2.new(1, -14, 0, -6), Color3.new(1, 1, 1), 2)
				d.BackgroundColor3 = Color3.fromRGB(235, 36, 44)
				d.BackgroundTransparency = 0
				d.ZIndex = 5
				d.Visible = false
				makeCorner(d, 10)
				makeStroke(d, 2)
				dot = d
			end
			table.insert(indexRightTabRefs, { id = rt.id, stroke = tabStroke, dot = dot })
			b.MouseButton1Click:Connect(function()
				indexRightTab = rt.id
				renderIndexModal()
			end)
		end

		-- Build Biome Row Cards + Pooled 85 Species Tiles ONCE (Zero Destroy/Rebuild on Claim or Tab Switch!)
		for _, biome in ipairs(BiomeConfig) do
			local pool = AnimalConfig.GetByBiome(biome.id)
			local rows = math.max(1, math.ceil(#pool / 4))
			local gridH = rows * 88 + math.max(0, rows - 1) * 5
			local containerH = math.max(166, 10 + gridH + 38)

			local zCard = Instance.new("Frame")
			zCard.Size = UDim2.new(1, 0, 0, containerH)
			zCard.BackgroundColor3 = Color3.fromRGB(36, 41, 54)
			zCard.Parent = indexScroll
			makeCorner(zCard, 9)
			makeStroke(zCard, 2, Color3.fromRGB(14, 16, 22))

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

			local gridBox = Instance.new("Frame")
			gridBox.Size = UDim2.new(1, -114, 0, gridH)
			gridBox.Position = UDim2.fromOffset(108, 6)
			gridBox.BackgroundTransparency = 1
			gridBox.Parent = zCard
			local gl = Instance.new("UIGridLayout")
			gl.CellSize = UDim2.fromOffset(79, 88)
			gl.CellPadding = UDim2.fromOffset(4, 5)
			gl.Parent = gridBox

			for _, spec in ipairs(pool) do
				local btn = Instance.new("TextButton")
				btn.BackgroundTransparency = 1
				btn.Text = ""
				btn.Parent = gridBox

				local cardFrame = Instance.new("Frame")
				cardFrame.Size = UDim2.fromScale(1, 1)
				cardFrame.ZIndex = 1
				cardFrame.Parent = btn
				makeCorner(cardFrame, 8)
				local isSel = (spec.id == selectedIndexSpeciesId)
				local cSt = makeStroke(cardFrame, if isSel then 3 else 2, if isSel then Color3.new(1, 1, 1) else Color3.fromRGB(14, 16, 20))
				indexCardStrokes[spec.id] = cSt

				local vpHolder = Instance.new("Frame")
				vpHolder.Size = UDim2.new(1, 0, 1, -10)
				vpHolder.Position = UDim2.fromOffset(0, 10)
				vpHolder.BackgroundTransparency = 1
				vpHolder.ZIndex = 3
				vpHolder.Parent = cardFrame

				local nameLbl = makeOutlinedLabel(cardFrame, "???", UDim2.new(1, -4, 0, 16), UDim2.fromOffset(2, 1), Color3.new(1, 1, 1), 1.8)
				nameLbl.ZIndex = 4

				local exDot = makeOutlinedLabel(cardFrame, "!", UDim2.fromOffset(18, 18), UDim2.new(1, -20, 1, -20), Color3.new(1, 1, 1), 1.8)
				exDot.BackgroundColor3 = Color3.fromRGB(235, 36, 44)
				exDot.BackgroundTransparency = 0
				exDot.ZIndex = 5
				exDot.Visible = false
				makeCorner(exDot, 9)
				makeStroke(exDot, 1.8, Color3.fromRGB(14, 16, 22))

				indexTileRefs[spec.id] = {
					cardFrame = cardFrame,
					stroke = cSt,
					vpHolder = vpHolder,
					nameLbl = nameLbl,
					exDot = exDot,
					thumbSig = "",
					textEffectApplied = false,
				}

				btn.MouseButton1Click:Connect(function()
					playClickSFX()
					selectedIndexSpeciesId = spec.id
					updateIndexSelectionStrokes()
					renderInspectPanel()
				end)
			end

			local pTrack = Instance.new("Frame")
			pTrack.Size = UDim2.new(1, -206, 0, 26)
			pTrack.Position = UDim2.new(0, 108, 1, -32)
			pTrack.BackgroundColor3 = Color3.fromRGB(48, 56, 68)
			pTrack.Parent = zCard
			makeCorner(pTrack, 6)
			makeStroke(pTrack, 2, Color3.fromRGB(14, 16, 22))

			local pFill = Instance.new("Frame")
			pFill.Size = UDim2.fromScale(0, 1)
			pFill.BackgroundColor3 = Color3.fromRGB(92, 242, 62)
			pFill.BorderSizePixel = 0
			pFill.Parent = pTrack
			makeCorner(pFill, 6)
			makeGradient(pFill, Color3.fromRGB(132, 255, 84), Color3.fromRGB(58, 198, 34), 90)

			local pLbl = makeOutlinedLabel(pTrack, string.format("0/%d", #pool), UDim2.fromScale(1, 1), UDim2.new(), Color3.new(1, 1, 1), 2.1)

			local zRewBox = Instance.new("Frame")
			zRewBox.Size = UDim2.fromOffset(88, 26)
			zRewBox.Position = UDim2.new(1, -94, 1, -32)
			zRewBox.BackgroundColor3 = Color3.fromRGB(52, 162, 242)
			zRewBox.Parent = zCard
			makeCorner(zRewBox, 6)
			makeStroke(zRewBox, 2, Color3.fromRGB(14, 16, 22))
			makeOutlinedLabel(zRewBox, string.format("ALL %d: %s", #pool, ZONE_REWARD_TAGS[biome.id] or "🎁"), UDim2.fromScale(0.94, 0.9), UDim2.fromScale(0.03, 0.05), Color3.new(1, 1, 1), 1.5)

			table.insert(indexZoneRefs, {
				biomeId = biome.id,
				poolCount = #pool,
				pFill = pFill,
				pLbl = pLbl,
				zRewBox = zRewBox,
			})
		end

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
		totFill.Size = UDim2.fromScale(0, 1)
		totFill.BackgroundColor3 = Color3.fromRGB(88, 238, 58)
		totFill.BorderSizePixel = 0
		totFill.Parent = totTrack
		makeCorner(totFill, 6)
		makeGradient(totFill, Color3.fromRGB(124, 255, 82), Color3.fromRGB(48, 188, 34), 90)
		indexTotalFill = totFill

		local tick75 = Instance.new("Frame")
		tick75.Size = UDim2.new(0, 2, 1, 0)
		tick75.Position = UDim2.fromScale(0.75, 0)
		tick75.BackgroundColor3 = Color3.new(1, 1, 1)
		tick75.BorderSizePixel = 0
		tick75.ZIndex = 3
		tick75.Parent = totTrack

		local totLbl = makeOutlinedLabel(totTrack, string.format("Total Index Discovered: 0 / %d", #AnimalConfig.ALL), UDim2.fromScale(1, 1), UDim2.new(), Color3.new(1, 1, 1), 2.0)
		totLbl.ZIndex = 4
		indexTotalLbl = totLbl
	end

	local indexThumbBuildSeq = 0
	renderIndexModal = function()
		if not profile then return end
		ensureIndexSkeletonBuilt()

		local totalUnlocked = 0
		local unclaimedRewards = 0
		for _, entry in pairs(profile.discoveredIndex) do
			totalUnlocked += 1
			if not entry.rewardClaimed then
				unclaimedRewards += 1
			end
		end

		for _, tabRef in ipairs(indexRightTabRefs) do
			local active = (indexRightTab == tabRef.id)
			tabRef.stroke.Thickness = if active then 3 else 2
			tabRef.stroke.Color = if active then Color3.fromRGB(255, 240, 120) else Color3.fromRGB(14, 15, 18)
			if tabRef.dot then
				tabRef.dot.Visible = unclaimedRewards > 0
			end
		end

		headerClaimAllBtn.Text = string.format("CLAIM ALL (%d)", unclaimedRewards)
		headerClaimAllBtn.BackgroundColor3 = if unclaimedRewards > 0 then Color3.fromRGB(84, 226, 56) else Color3.fromRGB(88, 96, 114)

		-- In-place update of all pooled biome rows & 85 species tiles; stagger 3D ViewportFrame builds (4/frame) to avoid 300-900ms UI freeze!
		local pendingThumbJobs: { { tile: any, spec: any, mutShow: Types.AnimalMutation, isDisc: boolean } } = {}
		for _, zRef in ipairs(indexZoneRefs) do
			local pool = AnimalConfig.GetByBiome(zRef.biomeId)
			local zUnlocked = 0
			for _, spec in ipairs(pool) do
				local entry = profile.discoveredIndex[spec.id]
				local isDisc = entry ~= nil
				if isDisc then zUnlocked += 1 end

				local mutShow: Types.AnimalMutation = "None"
				if isDisc and indexRightTab == "Mutations" then
					for mKey, found in pairs(entry.mutationsFound) do
						if found and mKey ~= "None" then mutShow = mKey :: Types.AnimalMutation break end
					end
				end

				local tile = indexTileRefs[spec.id]
				if tile then
					tile.nameLbl.Text = if isDisc then spec.name else "???"
					tile.exDot.Visible = isDisc and (not entry.rewardClaimed)
					if isDisc and not tile.textEffectApplied and GameConfig.IsCosmicOrAbove(spec.rarity) then
						tile.textEffectApplied = true
						RarityEffects.ApplyTextEffect(tile.nameLbl, spec.rarity)
					end

					local nextThumbSig = (if isDisc then "1" else "0") .. "|" .. tostring(mutShow)
					if tile.thumbSig ~= nextThumbSig then
						tile.thumbSig = nextThumbSig
						RarityEffects.ApplyThumbnailBackdrop(tile.cardFrame, spec.rarity, isDisc, mutShow)
						table.insert(pendingThumbJobs, {
							tile = tile,
							spec = spec,
							mutShow = mutShow,
							isDisc = isDisc,
						})
					end
				end
			end

			zRef.pFill.Size = UDim2.fromScale(math.clamp(zUnlocked / math.max(1, zRef.poolCount), 0, 1), 1)
			zRef.pLbl.Text = string.format("%d/%d", zUnlocked, zRef.poolCount)
			local zClaimed = profile.zoneIndexBonusesClaimed[zRef.biomeId] == true
			zRef.zRewBox.BackgroundColor3 = if zClaimed then Color3.fromRGB(78, 222, 52) else Color3.fromRGB(52, 162, 242)
		end

		if #pendingThumbJobs > 0 then
			indexThumbBuildSeq += 1
			local mySeq = indexThumbBuildSeq
			task.spawn(function()
				for i, job in ipairs(pendingThumbJobs) do
					if mySeq ~= indexThumbBuildSeq then
						return
					end
					setViewportThumbnail(job.tile.vpHolder, function()
						return AnimalVisualBuilder.BuildViewportAnimalClone(job.spec.id, job.mutShow, not job.isDisc)
					end)
					if i % 4 == 0 then
						task.wait()
					end
				end
			end)
		end

		if indexTotalFill then
			indexTotalFill.Size = UDim2.fromScale(math.clamp(totalUnlocked / math.max(1, #AnimalConfig.ALL), 0, 1), 1)
		end
		if indexTotalLbl then
			indexTotalLbl.Text = string.format("Total Index Discovered: %d / %d", totalUnlocked, #AnimalConfig.ALL)
		end

		updateIndexSelectionStrokes()
		renderInspectPanel()
	end
end

-- C. CLEAN DENSE THUMBNAIL BACKPACK & DRAG-AND-DROP INVENTORY (Image 2 Style, Managed by BackpackHotbarController)
local invWindow = Instance.new("Frame")
invWindow.Name = "InventoryModal"
invWindow.AnchorPoint = Vector2.new(0.5, 0.5)
invWindow.Size = UDim2.fromOffset(664, 386)
invWindow.Position = UDim2.fromScale(0.5, 0.5)
invWindow.BackgroundColor3 = Color3.fromRGB(24, 28, 40)
invWindow.BackgroundTransparency = 0.06
invWindow.Visible = false
invWindow.Parent = gui
invWindowRef = invWindow

renderInventoryModalRef = function()
	if leftUI.bpCtrl then
		leftUI.bpCtrl.renderInventory()
	end
end

-- D. SETTINGS MODAL (Compact Silver Header + Tabbed General / Performance / Automation)
local settingsWindow = Instance.new("Frame")
settingsWindow.Name = "SettingsModal"
settingsWindow.AnchorPoint = Vector2.new(0.5, 0.5)
settingsWindow.Size = UDim2.fromOffset(470, 368)
settingsWindow.Position = UDim2.fromScale(0.5, 0.5)
settingsWindow.BackgroundColor3 = Color3.fromRGB(36, 38, 44)
settingsWindow.Visible = false
settingsWindow.Parent = gui
makeCorner(settingsWindow, 12)
makeStroke(settingsWindow, 2.8)

makeWindowHeader(settingsWindow, "Settings", Color3.fromRGB(236, 240, 246), Color3.fromRGB(132, 138, 152), function()
	playClickSFX()
	openModal(nil)
end)

local activeSettingsTab: "General" | "Performance" | "Automation" = "General"
local settingsTabBar = Instance.new("Frame")
settingsTabBar.Name = "SettingsTabBar"
settingsTabBar.Size = UDim2.new(1, -20, 0, 32)
settingsTabBar.Position = UDim2.fromOffset(10, 48)
settingsTabBar.BackgroundTransparency = 1
settingsTabBar.Parent = settingsWindow
local settingsTabLayout = Instance.new("UIListLayout")
settingsTabLayout.FillDirection = Enum.FillDirection.Horizontal
settingsTabLayout.Padding = UDim.new(0, 6)
settingsTabLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
settingsTabLayout.Parent = settingsTabBar

local settingsTabBtns: { [string]: { btn: TextButton, stroke: UIStroke } } = {}
local renderSettingsModalRef: (() -> ())? = nil
for _, tabDef in ipairs({
	{ id = "General", label = "General", col = Color3.fromRGB(72, 154, 240) },
	{ id = "Performance", label = "Performance", col = Color3.fromRGB(72, 206, 98) },
	{ id = "Automation", label = "Automation", col = Color3.fromRGB(240, 172, 46) },
}) do
	local tBtn = Instance.new("TextButton")
	tBtn.Name = "Tab_" .. tabDef.id
	tBtn.Size = UDim2.new(1 / 3, -4, 1, 0)
	tBtn.BackgroundColor3 = Color3.fromRGB(48, 52, 62)
	tBtn.Text = tabDef.label
	tBtn.TextColor3 = Color3.new(1, 1, 1)
	tBtn.Font = Enum.Font.FredokaOne
	tBtn.TextScaled = false
	tBtn.TextSize = 14
	tBtn.AutoButtonColor = false
	tBtn.Parent = settingsTabBar
	makeCorner(tBtn, 7)
	local tSt = makeStroke(tBtn, 1.8, Color3.fromRGB(20, 22, 28))
	makeTextStroke(tBtn, 1.5)
	settingsTabBtns[tabDef.id] = { btn = tBtn, stroke = tSt }
	local tabId = tabDef.id :: "General" | "Performance" | "Automation"
	tBtn.MouseButton1Click:Connect(function()
		playClickSFX()
		if activeSettingsTab ~= tabId then
			activeSettingsTab = tabId
			if renderSettingsModalRef then
				renderSettingsModalRef()
			end
		end
	end)
end

local settingsBody = Instance.new("ScrollingFrame")
settingsBody.Name = "SettingsScroll"
settingsBody.Size = UDim2.new(1, -20, 1, -94)
settingsBody.Position = UDim2.fromOffset(10, 86)
settingsBody.BackgroundColor3 = Color3.fromRGB(24, 26, 30)
settingsBody.BorderSizePixel = 0
settingsBody.ScrollBarThickness = 6
settingsBody.ScrollBarImageColor3 = Color3.fromRGB(190, 196, 210)
settingsBody.ScrollingDirection = Enum.ScrollingDirection.Y
settingsBody.CanvasSize = UDim2.fromOffset(0, 0)
settingsBody.AutomaticCanvasSize = Enum.AutomaticSize.Y
settingsBody.ClipsDescendants = true
settingsBody.Parent = settingsWindow
makeCorner(settingsBody, 8)
local sbLayout = Instance.new("UIListLayout")
sbLayout.Padding = UDim.new(0, 6)
sbLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
sbLayout.SortOrder = Enum.SortOrder.LayoutOrder
sbLayout.Parent = settingsBody
local sbPad = Instance.new("UIPadding")
sbPad.PaddingTop = UDim.new(0, 7)
sbPad.PaddingBottom = UDim.new(0, 9)
sbPad.Parent = settingsBody

local isDraggingSettingsSlider = false
local pendingSettingsRefreshAfterDrag = false

local function renderSettingsModal()
	if isDraggingSettingsSlider then
		pendingSettingsRefreshAfterDrag = true
		return
	end
	local tabAccent: { [string]: Color3 } = {
		General = Color3.fromRGB(64, 148, 236),
		Performance = Color3.fromRGB(62, 198, 92),
		Automation = Color3.fromRGB(232, 162, 42),
	}
	for id, ref in pairs(settingsTabBtns) do
		local isAct = (activeSettingsTab == id)
		ref.btn.BackgroundColor3 = if isAct then (tabAccent[id] or Color3.fromRGB(64, 148, 236)) else Color3.fromRGB(46, 50, 60)
		ref.btn.TextColor3 = if isAct then Color3.new(1, 1, 1) else Color3.fromRGB(190, 196, 210)
		ref.stroke.Color = if isAct then Color3.new(1, 1, 1) else Color3.fromRGB(18, 20, 26)
		ref.stroke.Thickness = if isAct then 2.2 else 1.6
	end
	settingsBody.CanvasPosition = Vector2.new(0, 0)
	for _, ch in ipairs(settingsBody:GetChildren()) do
		if not ch:IsA("UIListLayout") and not ch:IsA("UIPadding") then ch:Destroy() end
	end
	if not profile then return end
	local s = profile.settings

	local function addSliderRow(titleStr: string, subStr: string, currentVal: number, fallbackVol: number, onPreview: (number) -> (), onCommit: (number) -> ())
		local row = Instance.new("Frame")
		row.Size = UDim2.new(0.96, 0, 0, 48)
		row.BackgroundColor3 = Color3.fromRGB(48, 50, 56)
		row.Parent = settingsBody
		makeCorner(row, 6)
		makeStroke(row, 1.8)

		local titleLbl = makeOutlinedLabel(row, titleStr, UDim2.fromOffset(156, 22), UDim2.fromOffset(10, 5), Color3.new(1, 1, 1), 1.9)
		titleLbl.TextScaled = false
		titleLbl.TextSize = 16
		titleLbl.TextXAlignment = Enum.TextXAlignment.Left

		local subLbl = makeOutlinedLabel(row, subStr, UDim2.fromOffset(156, 14), UDim2.fromOffset(10, 27), Color3.fromRGB(210, 215, 224), 1.4)
		subLbl.TextScaled = false
		subLbl.TextSize = 11
		subLbl.TextXAlignment = Enum.TextXAlignment.Left

		-- Visual track (spacious, with edge-to-edge thumb + fill bar)
		local track = Instance.new("Frame")
		track.Size = UDim2.new(0.41, 0, 0, 12)
		track.Position = UDim2.new(0.43, 0, 0.5, -6)
		track.BackgroundColor3 = Color3.fromRGB(22, 24, 30)
		track.Parent = row
		makeCorner(track, 6)
		makeStroke(track, 1.8)

		local fill = Instance.new("Frame")
		fill.Size = UDim2.fromScale(math.clamp(currentVal, 0, 1), 1)
		fill.BackgroundColor3 = if currentVal > 0 then Color3.fromRGB(82, 224, 96) else Color3.fromRGB(185, 58, 58)
		fill.BorderSizePixel = 0
		fill.Parent = track
		makeCorner(fill, 6)

		local thumb = Instance.new("Frame")
		thumb.AnchorPoint = Vector2.new(0.5, 0.5)
		thumb.Size = UDim2.fromOffset(22, 22)
		thumb.Position = UDim2.fromScale(math.clamp(currentVal, 0, 1), 0.5)
		thumb.BackgroundColor3 = Color3.fromRGB(252, 206, 42)
		thumb.ZIndex = 3
		thumb.Parent = track
		makeCorner(thumb, 11)
		makeStroke(thumb, 1.8)

		-- Tall + horizontally padded invisible hit box so grabbing 0% or 100% is effortless
		local hitArea = Instance.new("TextButton")
		hitArea.Size = UDim2.new(1, 24, 0, 34)
		hitArea.Position = UDim2.new(0, -12, 0.5, -17)
		hitArea.BackgroundTransparency = 1
		hitArea.Text = ""
		hitArea.ZIndex = 4
		hitArea.Parent = track

		-- 1-click Mute / Percentage Toggle Pill on the right
		local muteBtn = Instance.new("TextButton")
		muteBtn.Size = UDim2.fromOffset(58, 28)
		muteBtn.Position = UDim2.new(1, -66, 0.5, -14)
		muteBtn.BackgroundColor3 = if currentVal > 0 then Color3.fromRGB(46, 178, 86) else Color3.fromRGB(192, 48, 56)
		muteBtn.Text = if currentVal > 0 then (tostring(math.round(currentVal * 100)) .. "%") else "OFF"
		muteBtn.TextColor3 = Color3.new(1, 1, 1)
		muteBtn.Font = Enum.Font.FredokaOne
		muteBtn.TextScaled = false
		muteBtn.TextSize = 13
		muteBtn.Parent = row
		makeCorner(muteBtn, 6)
		makeStroke(muteBtn, 1.6)
		makeTextStroke(muteBtn, 1.5)

		local curSliderVal = math.clamp(currentVal, 0, 1)
		local lastNonZero = if curSliderVal > 0.04 then curSliderVal else fallbackVol

		local function setVisualRatio(v: number)
			local c = math.clamp(v, 0, 1)
			curSliderVal = c
			if c > 0.04 then
				lastNonZero = c
			end
			fill.Size = UDim2.fromScale(c, 1)
			fill.BackgroundColor3 = if c > 0 then Color3.fromRGB(82, 224, 96) else Color3.fromRGB(185, 58, 58)
			thumb.Position = UDim2.fromScale(c, 0.5)
			muteBtn.BackgroundColor3 = if c > 0 then Color3.fromRGB(46, 178, 86) else Color3.fromRGB(192, 48, 56)
			muteBtn.Text = if c > 0 then (tostring(math.round(c * 100)) .. "%") else "OFF"
		end

		local function computeSnappedVal(mouseX: number): number
			local absPos = track.AbsolutePosition.X
			local absSize = math.max(1, track.AbsoluteSize.X)
			local raw = (mouseX - absPos) / absSize
			if raw <= 0.05 then
				return 0
			elseif raw >= 0.96 then
				return 1
			end
			return math.floor(math.clamp(raw, 0, 1) * 100 + 0.5) / 100
		end

		local activeInput: InputObject? = nil
		local moveConn: RBXScriptConnection? = nil
		local endConn: RBXScriptConnection? = nil
		local lastPreviewVal = -1

		local function finishDrag()
			if not activeInput then
				return
			end
			activeInput = nil
			if moveConn then moveConn:Disconnect(); moveConn = nil end
			if endConn then endConn:Disconnect(); endConn = nil end
			isDraggingSettingsSlider = false
			onCommit(curSliderVal)
			if pendingSettingsRefreshAfterDrag then
				pendingSettingsRefreshAfterDrag = false
				task.defer(renderSettingsModal)
			end
		end

		hitArea.InputBegan:Connect(function(inp)
			if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
				if activeInput then
					finishDrag()
				end
				activeInput = inp
				isDraggingSettingsSlider = true
				local v = computeSnappedVal(inp.Position.X)
				setVisualRatio(v)
				lastPreviewVal = v
				onPreview(v)

				moveConn = UserInputService.InputChanged:Connect(function(ch)
					if not activeInput then return end
					if ch.UserInputType == Enum.UserInputType.MouseMovement or (ch.UserInputType == Enum.UserInputType.Touch and ch == activeInput) then
						local nextV = computeSnappedVal(ch.Position.X)
						setVisualRatio(nextV)
						if math.abs(nextV - lastPreviewVal) >= 0.01 then
							lastPreviewVal = nextV
							onPreview(nextV)
						end
					end
				end)
				endConn = UserInputService.InputEnded:Connect(function(ended)
					if ended == activeInput or ended.UserInputType == Enum.UserInputType.MouseButton1 then
						finishDrag()
					end
				end)
			end
		end)

		row.Destroying:Connect(function()
			if activeInput then
				activeInput = nil
				if moveConn then moveConn:Disconnect(); moveConn = nil end
				if endConn then endConn:Disconnect(); endConn = nil end
				isDraggingSettingsSlider = false
			end
		end)

		muteBtn.MouseButton1Click:Connect(function()
			playClickSFX()
			local targetVal = if curSliderVal > 0 then 0 else math.max(0.25, lastNonZero)
			setVisualRatio(targetVal)
			onPreview(targetVal)
			onCommit(targetVal)
		end)
	end

	local function addSwitchRow(titleStr: string, isOn: boolean, onToggle: () -> ())
		local row = Instance.new("Frame")
		row.Size = UDim2.new(0.96, 0, 0, 40)
		row.BackgroundColor3 = Color3.fromRGB(48, 50, 56)
		row.Parent = settingsBody
		makeCorner(row, 6)
		makeStroke(row, 1.8)

		local titleLbl = makeOutlinedLabel(row, titleStr, UDim2.new(1, -138, 0, 24), UDim2.new(0, 10, 0.5, -12), Color3.new(1, 1, 1), 1.9)
		titleLbl.TextScaled = false
		titleLbl.TextSize = 16
		titleLbl.TextXAlignment = Enum.TextXAlignment.Left
		titleLbl.TextTruncate = Enum.TextTruncate.AtEnd

		local stateLbl = makeOutlinedLabel(row, if isOn then "ON" else "OFF", UDim2.fromOffset(42, 22), UDim2.new(1, -122, 0.5, -11), Color3.new(1, 1, 1), 1.8)
		stateLbl.TextScaled = false
		stateLbl.TextSize = 15

		local track = Instance.new("TextButton")
		track.Size = UDim2.fromOffset(64, 26)
		track.Position = UDim2.new(1, -74, 0.5, -13)
		track.BackgroundColor3 = Color3.fromRGB(28, 30, 36)
		track.Text = ""
		track.Parent = row
		makeCorner(track, 6)
		makeStroke(track, 1.8)

		local knob = Instance.new("Frame")
		knob.Size = UDim2.fromOffset(22, 18)
		knob.Position = if isOn then UDim2.fromOffset(38, 4) else UDim2.fromOffset(4, 4)
		knob.BackgroundColor3 = if isOn then Color3.fromRGB(78, 232, 72) else Color3.fromRGB(218, 46, 46)
		knob.Parent = track
		makeCorner(knob, 4)
		makeStroke(knob, 1.8)

		track.MouseButton1Click:Connect(onToggle)
	end

	-- Optimistic toggle: update local profile + UI instantly, then tell server (no wait for ProfileSync round-trip)
	local function flipSetting(key: string, defaultTrue: boolean?)
		playClickSFX()
		if not profile or type(profile.settings) ~= "table" then return end
		local cur = if defaultTrue then ((profile.settings :: any)[key] ~= false) else ((profile.settings :: any)[key] == true)
		local nextVal = not cur
		;(profile.settings :: any)[key] = nextVal
		if key == "hideOwnAnimals" or key == "hideOtherAnimals" or key == "compactPetSize" or key == "disableVFX" or key == "disableShadows" or key == "showPetNames" then
			localPlayer:SetAttribute("LocalOverride_" .. key, nextVal)
		end
		Remotes.Get("UpdateSettings"):FireServer({ [key] = nextVal })
		renderSettingsModal()
	end

	if activeSettingsTab == "General" then
		addSliderRow("Music", "Background Music!", if s.musicEnabled then s.musicVolume else 0, 0.45, function(val)
			local en = val > 0.02
			s.musicEnabled = en
			s.musicVolume = val
			localPlayer:SetAttribute("LocalOverride_musicEnabled", en)
			localPlayer:SetAttribute("LocalOverride_musicVolume", val)
		end, function(val)
			local en = val > 0.02
			s.musicEnabled = en
			s.musicVolume = val
			localPlayer:SetAttribute("LocalOverride_musicEnabled", en)
			localPlayer:SetAttribute("LocalOverride_musicVolume", val)
			Remotes.Get("UpdateSettings"):FireServer({ musicEnabled = en, musicVolume = val })
		end)
		addSliderRow("SFX", "Sfx Volume!", if s.sfxEnabled then s.sfxVolume else 0, 0.75, function(val)
			local en = val > 0.02
			s.sfxEnabled = en
			s.sfxVolume = val
			localPlayer:SetAttribute("LocalOverride_sfxEnabled", en)
			localPlayer:SetAttribute("LocalOverride_sfxVolume", val)
		end, function(val)
			local en = val > 0.02
			s.sfxEnabled = en
			s.sfxVolume = val
			localPlayer:SetAttribute("LocalOverride_sfxEnabled", en)
			localPlayer:SetAttribute("LocalOverride_sfxVolume", val)
			Remotes.Get("UpdateSettings"):FireServer({ sfxEnabled = en, sfxVolume = val })
		end)
		addSwitchRow("Show Pet Names", (s :: any).showPetNames ~= false, function()
			flipSetting("showPetNames", true)
		end)
		addSwitchRow("View my Pets", not s.hideOwnAnimals, function()
			flipSetting("hideOwnAnimals")
		end)
		addSwitchRow("View others Pets", not s.hideOtherAnimals, function()
			flipSetting("hideOtherAnimals")
		end)
		addSwitchRow("View my Crates", viewCratesEnabled, function()
			playClickSFX()
			viewCratesEnabled = not viewCratesEnabled
			renderSettingsModal()
		end)
		local skyRow = Instance.new("Frame")
		skyRow.Name = "SkyModeRow"
		skyRow.Size = UDim2.new(0.96, 0, 0, 44)
		skyRow.BackgroundColor3 = Color3.fromRGB(48, 50, 56)
		skyRow.Parent = settingsBody
		makeCorner(skyRow, 6)
		makeStroke(skyRow, 1.8)

		local skyTitle = makeOutlinedLabel(skyRow, "Sky Mode", UDim2.fromOffset(180, 22), UDim2.fromOffset(10, 4), Color3.new(1, 1, 1), 1.9)
		skyTitle.TextScaled = false
		skyTitle.TextSize = 16
		skyTitle.TextXAlignment = Enum.TextXAlignment.Left

		local skySub = makeOutlinedLabel(skyRow, "Day, Sunset, or Starry Night!", UDim2.fromOffset(190, 14), UDim2.fromOffset(10, 26), Color3.fromRGB(210, 215, 224), 1.4)
		skySub.TextScaled = false
		skySub.TextSize = 11
		skySub.TextXAlignment = Enum.TextXAlignment.Left

		local curSky = tostring((s :: any).skyMode or (if (s :: any).nightMode == true then "Night" else "Sunset"))
		local skyBtn = Instance.new("TextButton")
		skyBtn.Name = "SkyModeButton"
		skyBtn.Size = UDim2.fromOffset(112, 28)
		skyBtn.Position = UDim2.new(1, -122, 0.5, -14)
		skyBtn.BackgroundColor3 = if curSky == "Day"
			then Color3.fromRGB(64, 178, 244)
			elseif curSky == "Sunset" then Color3.fromRGB(238, 142, 48)
			else Color3.fromRGB(72, 86, 168)
		skyBtn.Text = string.upper(curSky)
		skyBtn.TextColor3 = Color3.new(1, 1, 1)
		skyBtn.Font = Enum.Font.FredokaOne
		skyBtn.TextScaled = false
		skyBtn.TextSize = 15
		skyBtn.Parent = skyRow
		makeCorner(skyBtn, 6)
		makeStroke(skyBtn, 1.8)
		makeTextStroke(skyBtn, 1.6)
		skyBtn.MouseButton1Click:Connect(function()
			playClickSFX()
			local ov = localPlayer:GetAttribute("LocalOverride_skyMode")
			local curM = if (ov == "Day" or ov == "Sunset" or ov == "Night")
				then tostring(ov)
				elseif profile and type(profile.settings) == "table" and ((profile.settings :: any).skyMode == "Day" or (profile.settings :: any).skyMode == "Sunset" or (profile.settings :: any).skyMode == "Night") then tostring((profile.settings :: any).skyMode)
				else "Sunset"
			local nextM = if curM == "Sunset" then "Night" elseif curM == "Night" then "Day" else "Sunset"
			if profile and type(profile.settings) == "table" then
				(profile.settings :: any).skyMode = nextM
				;(profile.settings :: any).nightMode = (nextM == "Night")
			end
			localPlayer:SetAttribute("LocalOverride_skyMode", nextM)
			refreshDayNightTopBtn(nextM)
			Remotes.Get("UpdateSettings"):FireServer({ skyMode = nextM, nightMode = (nextM == "Night") })
			renderSettingsModal()
		end)

		local cutsceneOn = ((s :: any).hatchCutsceneEnabled ~= false)
		addSwitchRow("Hatch Cutscene (Mythic+)", cutsceneOn, function()
			playClickSFX()
			local nextVal = not (profile and type(profile.settings) == "table" and (profile.settings :: any).hatchCutsceneEnabled ~= false)
			if profile and type(profile.settings) == "table" then
				(profile.settings :: any).hatchCutsceneEnabled = nextVal
			end
			localPlayer:SetAttribute("LocalOverride_hatchCutsceneEnabled", nextVal)
			Remotes.Get("UpdateSettings"):FireServer({ hatchCutsceneEnabled = nextVal })
			renderSettingsModal()
		end)
	elseif activeSettingsTab == "Performance" then
		-- Graphics Quality Cyclic Row (Low | Medium | High)
		local gRow = Instance.new("Frame")
		gRow.Name = "GraphicsQualityRow"
		gRow.Size = UDim2.new(0.96, 0, 0, 44)
		gRow.BackgroundColor3 = Color3.fromRGB(48, 50, 56)
		gRow.Parent = settingsBody
		makeCorner(gRow, 6)
		makeStroke(gRow, 1.8)

		local gTitle = makeOutlinedLabel(gRow, "Graphics Quality", UDim2.fromOffset(180, 22), UDim2.fromOffset(10, 4), Color3.new(1, 1, 1), 1.9)
		gTitle.TextScaled = false
		gTitle.TextSize = 16
		gTitle.TextXAlignment = Enum.TextXAlignment.Left

		local gSub = makeOutlinedLabel(gRow, "Colors, Bloom & VFX!", UDim2.fromOffset(180, 14), UDim2.fromOffset(10, 26), Color3.fromRGB(210, 215, 224), 1.4)
		gSub.TextScaled = false
		gSub.TextSize = 11
		gSub.TextXAlignment = Enum.TextXAlignment.Left

		local gVal = tostring((s :: any).graphicsQuality or "Medium")
		local gBtn = Instance.new("TextButton")
		gBtn.Name = "GraphicsQualityButton"
		gBtn.Size = UDim2.fromOffset(112, 28)
		gBtn.Position = UDim2.new(1, -122, 0.5, -14)
		gBtn.BackgroundColor3 = if gVal == "High" then Color3.fromRGB(72, 206, 88) elseif gVal == "Medium" then Color3.fromRGB(64, 152, 232) else Color3.fromRGB(168, 124, 52)
		gBtn.Text = string.upper(gVal)
		gBtn.TextColor3 = Color3.new(1, 1, 1)
		gBtn.Font = Enum.Font.FredokaOne
		gBtn.TextScaled = false
		gBtn.TextSize = 15
		gBtn.Parent = gRow
		makeCorner(gBtn, 6)
		makeStroke(gBtn, 1.8)
		makeTextStroke(gBtn, 1.6)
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

		addSwitchRow("Normal Pet Size (No Giant)", (s :: any).compactPetSize == true, function()
			flipSetting("compactPetSize")
		end)
		addSwitchRow("Disable Pet Names", (s :: any).showPetNames == false, function()
			flipSetting("showPetNames", true)
		end)
		local vfxEnabled = ((s :: any).disableVFX ~= true)
		addSwitchRow("VFX", vfxEnabled, function()
			playClickSFX()
			if not profile or type(profile.settings) ~= "table" then return end
			local nextDisable = ((profile.settings :: any).disableVFX ~= true)
			;(profile.settings :: any).disableVFX = nextDisable
			profile.settings.lowVFX = nextDisable
			localPlayer:SetAttribute("LocalOverride_disableVFX", nextDisable)
			Remotes.Get("UpdateSettings"):FireServer({ disableVFX = nextDisable, lowVFX = nextDisable })
			renderSettingsModal()
		end)
		addSwitchRow("Disable Shadows", (s :: any).disableShadows == true, function()
			flipSetting("disableShadows")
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
	else
		local ownsAutoPass = localPlayer:GetAttribute("OwnsPass_AutoUnboxCollect") == true
		local autoUnboxOn = ownsAutoPass and ((s :: any).autoUnboxEnabled ~= false)
		addSwitchRow(if ownsAutoPass then "Auto-Unbox Cages" else "Auto-Unbox Cages (Pass)", autoUnboxOn, function()
			playClickSFX()
			if localPlayer:GetAttribute("OwnsPass_AutoUnboxCollect") ~= true then
				Remotes.Get("PromptGamePass"):FireServer("AutoUnboxCollect")
				return
			end
			if not profile or type(profile.settings) ~= "table" then return end
			local nextVal = not ((profile.settings :: any).autoUnboxEnabled ~= false)
			;(profile.settings :: any).autoUnboxEnabled = nextVal
			Remotes.Get("UpdateSettings"):FireServer({ autoUnboxEnabled = nextVal })
			renderSettingsModal()
		end)
		local autoCollectOn = ownsAutoPass and ((s :: any).autoCollectEnabled ~= false)
		addSwitchRow(if ownsAutoPass then "Auto-Collect Pen Cash" else "Auto-Collect Cash (Pass)", autoCollectOn, function()
			playClickSFX()
			if localPlayer:GetAttribute("OwnsPass_AutoUnboxCollect") ~= true then
				Remotes.Get("PromptGamePass"):FireServer("AutoUnboxCollect")
				return
			end
			if not profile or type(profile.settings) ~= "table" then return end
			local nextVal = not ((profile.settings :: any).autoCollectEnabled ~= false)
			;(profile.settings :: any).autoCollectEnabled = nextVal
			Remotes.Get("UpdateSettings"):FireServer({ autoCollectEnabled = nextVal })
			renderSettingsModal()
		end)

		-- Player Feature #3: Auto-Sell Low Rarity on Unbox Checklist (Mutated & Mythic+ always safe!)
		local asCard = Instance.new("Frame")
		asCard.Name = "AutoSellRow"
		asCard.Size = UDim2.new(0.96, 0, 0, 86)
		asCard.BackgroundColor3 = Color3.fromRGB(48, 50, 56)
		asCard.Parent = settingsBody
		makeCorner(asCard, 6)
		makeStroke(asCard, 1.8)

		local asTitle = makeOutlinedLabel(asCard, "Auto-Sell on Unbox", UDim2.new(1, -20, 0, 22), UDim2.fromOffset(10, 4), Color3.fromRGB(255, 224, 92), 1.9)
		asTitle.TextScaled = false
		asTitle.TextSize = 15
		asTitle.TextXAlignment = Enum.TextXAlignment.Left

		local asSub = makeOutlinedLabel(asCard, "Mutated & Mythic+ pets are ALWAYS kept safe!", UDim2.new(1, -20, 0, 14), UDim2.fromOffset(10, 24), Color3.fromRGB(168, 224, 186), 1.3)
		asSub.TextScaled = false
		asSub.TextSize = 11
		asSub.TextXAlignment = Enum.TextXAlignment.Left

		local asRow = Instance.new("Frame")
		asRow.Size = UDim2.new(1, -16, 0, 32)
		asRow.Position = UDim2.fromOffset(8, 46)
		asRow.BackgroundTransparency = 1
		asRow.Parent = asCard
		local asLayout = Instance.new("UIListLayout")
		asLayout.FillDirection = Enum.FillDirection.Horizontal
		asLayout.Padding = UDim.new(0, 5)
		asLayout.Parent = asRow

		local autoSellMap = if type((s :: any).autoSellRarities) == "table" then (s :: any).autoSellRarities else {}
		for _, rar in ipairs(MissionConfig.AUTO_SELL_ALLOWED_RARITIES) do
			local isOn = autoSellMap[rar] == true
			local rCol: Color3 = (GameConfig.RARITY_COLORS :: any)[rar] or Color3.fromRGB(160, 170, 185)
			local chip = Instance.new("TextButton")
			chip.Size = UDim2.new(0.2, -4, 1, 0)
			chip.BackgroundColor3 = if isOn then rCol else Color3.fromRGB(30, 32, 38)
			chip.Text = (if isOn then "✓ " else "") .. string.sub(rar, 1, 6)
			chip.TextColor3 = if isOn then Color3.new(1, 1, 1) else Color3.fromRGB(172, 180, 196)
			chip.Font = Enum.Font.FredokaOne
			chip.TextScaled = false
			chip.TextSize = 12
			chip.Parent = asRow
			makeCorner(chip, 6)
			makeStroke(chip, if isOn then 2.0 else 1.4, if isOn then Color3.new(1, 1, 1) else Color3.fromRGB(20, 22, 28))
			makeTextStroke(chip, 1.5)
			chip.MouseButton1Click:Connect(function()
				playClickSFX()
				if not profile or type(profile.settings) ~= "table" then return end
				if type((profile.settings :: any).autoSellRarities) ~= "table" then
					(profile.settings :: any).autoSellRarities = {}
				end
				local m = (profile.settings :: any).autoSellRarities
				local nextState = not (m[rar] == true)
				m[rar] = nextState
				Remotes.Get("UpdateSettings"):FireServer({ autoSellRarities = { [rar] = nextState } })
				renderSettingsModal()
			end)
		end
	end
end
renderSettingsModalRef = renderSettingsModal

-- ============================================================================
-- A11. WELCOME BACK — OFFLINE AFK CASH POPUP (Compact AFK Gifts Style + Unified Responsive Scaling)
-- ============================================================================
do
	local offlineWindow = Instance.new("Frame")
	offlineWindow.Name = "OfflineAfkCashPopup"
	offlineWindow.AnchorPoint = Vector2.new(0.5, 0.5)
	offlineWindow.Size = UDim2.fromOffset(416, 266)
	offlineWindow.Position = UDim2.fromScale(0.5, 0.5)
	offlineWindow.BackgroundColor3 = Color3.fromRGB(24, 24, 38)
	offlineWindow.Visible = false
	offlineWindow.ZIndex = 40
	offlineWindow.Parent = gui
	makeCorner(offlineWindow, 12)
	makeStroke(offlineWindow, 3.0)
	applyStudOverlay(offlineWindow, 12, 0.84, 24)
	rewardsUI.offlineWindow = offlineWindow

	local offHeader = makeWindowHeader(offlineWindow, "AFK Cash", Color3.fromRGB(255, 206, 56), Color3.fromRGB(224, 126, 18), function()
		playClickSFX()
		offlineWindow.Visible = false
	end)
	offHeader.ZIndex = 2
	applyStudOverlay(offHeader, 12, 0.24, 22)

	for _, ch in ipairs(offHeader:GetChildren()) do
		if ch:IsA("TextLabel") then
			ch.Position = UDim2.new(0, 44, 0.5, -15)
			ch.Size = UDim2.new(1, -196, 0, 30)
		end
	end

	local offCornerIcon = Instance.new("ImageLabel")
	offCornerIcon.Name = "HeaderCornerIcon"
	offCornerIcon.Size = UDim2.fromOffset(46, 46)
	offCornerIcon.Position = UDim2.fromOffset(-7, -6)
	offCornerIcon.BackgroundTransparency = 1
	offCornerIcon.Image = RewardConfig.ICONS.Cash
	offCornerIcon.ScaleType = Enum.ScaleType.Fit
	offCornerIcon.ZIndex = 6
	offCornerIcon.Parent = offlineWindow

	local offTimePill = Instance.new("Frame")
	offTimePill.Name = "OfflineDurationPill"
	offTimePill.Size = UDim2.fromOffset(102, 24)
	offTimePill.Position = UDim2.new(1, -148, 0.5, -12)
	offTimePill.BackgroundColor3 = Color3.fromRGB(20, 22, 34)
	offTimePill.BackgroundTransparency = 0.18
	offTimePill.ZIndex = 4
	offTimePill.Parent = offHeader
	makeCorner(offTimePill, 7)
	makeStroke(offTimePill, 1.5, Color3.fromRGB(255, 228, 120))

	local offTimeLbl = makeOutlinedLabel(offTimePill, "0m AFK", UDim2.new(1, -8, 1, 0), UDim2.fromOffset(4, 0), Color3.fromRGB(134, 248, 172), 1.6)
	offTimeLbl.TextScaled = false
	offTimeLbl.TextSize = 13
	offTimeLbl.TextTruncate = Enum.TextTruncate.AtEnd
	offTimeLbl.ZIndex = 5

	local offBody = Instance.new("Frame")
	offBody.Name = "Body"
	offBody.Size = UDim2.new(1, -20, 1, -60)
	offBody.Position = UDim2.fromOffset(10, 52)
	offBody.BackgroundTransparency = 1
	offBody.ZIndex = 2
	offBody.Parent = offlineWindow

	local cashCard = Instance.new("Frame")
	cashCard.Name = "CashSummaryCard"
	cashCard.Size = UDim2.new(1, 0, 0, 110)
	cashCard.Position = UDim2.fromOffset(0, 0)
	cashCard.BackgroundColor3 = Color3.new(1, 1, 1)
	cashCard.ZIndex = 2
	cashCard.Parent = offBody
	makeCorner(cashCard, 10)
	makeStroke(cashCard, 2.6, Color3.fromRGB(255, 212, 74))
	makeGradient(cashCard, Color3.fromRGB(36, 42, 64), Color3.fromRGB(18, 22, 36), 90)
	applyStudOverlay(cashCard, 10, 0.78, 22)

	local iconBox = Instance.new("Frame")
	iconBox.Name = "CashIconBox"
	iconBox.AnchorPoint = Vector2.new(0, 0.5)
	iconBox.Size = UDim2.fromOffset(66, 66)
	iconBox.Position = UDim2.new(0, 12, 0.5, 0)
	iconBox.BackgroundColor3 = Color3.new(1, 1, 1)
	iconBox.ZIndex = 3
	iconBox.Parent = cashCard
	makeCorner(iconBox, 10)
	makeStroke(iconBox, 2.0, Color3.fromRGB(255, 214, 72))
	makeGradient(iconBox, Color3.fromRGB(255, 220, 74), Color3.fromRGB(218, 128, 22), 90)
	applyStudOverlay(iconBox, 10, 0.30, 18)

	local cashIcon = Instance.new("ImageLabel")
	cashIcon.AnchorPoint = Vector2.new(0.5, 0.5)
	cashIcon.Position = UDim2.fromScale(0.5, 0.5)
	cashIcon.Size = UDim2.fromOffset(52, 52)
	cashIcon.BackgroundTransparency = 1
	cashIcon.Image = RewardConfig.ICONS.Cash
	cashIcon.ScaleType = Enum.ScaleType.Fit
	cashIcon.ZIndex = 4
	cashIcon.Parent = iconBox

	local infoCol = Instance.new("Frame")
	infoCol.Name = "InfoCol"
	infoCol.Size = UDim2.new(1, -96, 1, -18)
	infoCol.Position = UDim2.fromOffset(88, 9)
	infoCol.BackgroundTransparency = 1
	infoCol.ZIndex = 3
	infoCol.Parent = cashCard

	local cashTag = makeOutlinedLabel(infoCol, "OFFLINE AFK EARNINGS", UDim2.new(1, 0, 0, 18), UDim2.fromOffset(0, 2), Color3.fromRGB(255, 224, 102), 1.5)
	cashTag.TextScaled = false
	cashTag.TextSize = 12
	cashTag.TextXAlignment = Enum.TextXAlignment.Left
	cashTag.TextTruncate = Enum.TextTruncate.AtEnd
	cashTag.ZIndex = 4

	local offAmountLbl = makeOutlinedLabel(infoCol, "+$0", UDim2.new(1, 0, 0, 44), UDim2.fromOffset(0, 22), Color3.fromRGB(108, 255, 138), 2.4)
	offAmountLbl.TextScaled = true
	offAmountLbl.TextXAlignment = Enum.TextXAlignment.Left
	offAmountLbl.ZIndex = 4
	do
		local c = Instance.new("UITextSizeConstraint")
		c.MinTextSize = 16
		c.MaxTextSize = 34
		c.Parent = offAmountLbl
	end

	local offCapNote = makeOutlinedLabel(infoCol, "Rate: $0/s • Max 24h", UDim2.new(1, 0, 0, 18), UDim2.fromOffset(0, 70), Color3.fromRGB(186, 210, 238), 1.4)
	offCapNote.TextScaled = false
	offCapNote.TextSize = 12
	offCapNote.TextXAlignment = Enum.TextXAlignment.Left
	offCapNote.TextTruncate = Enum.TextTruncate.AtEnd
	offCapNote.ZIndex = 4

	local btnRow = Instance.new("Frame")
	btnRow.Name = "ActionRow"
	btnRow.Size = UDim2.new(1, 0, 0, 50)
	btnRow.Position = UDim2.fromOffset(0, 118)
	btnRow.BackgroundTransparency = 1
	btnRow.ZIndex = 2
	btnRow.Parent = offBody

	local claim1xBtn = Instance.new("TextButton")
	claim1xBtn.Name = "Claim1xBtn"
	claim1xBtn.Size = UDim2.new(0.47, -4, 1, 0)
	claim1xBtn.Position = UDim2.fromOffset(0, 0)
	claim1xBtn.BackgroundColor3 = Color3.new(1, 1, 1)
	claim1xBtn.Text = "CLAIM\n+$0"
	claim1xBtn.TextColor3 = Color3.new(1, 1, 1)
	claim1xBtn.Font = Enum.Font.FredokaOne
	claim1xBtn.TextScaled = true
	claim1xBtn.ZIndex = 3
	claim1xBtn.Parent = btnRow
	makeCorner(claim1xBtn, 9)
	makeStroke(claim1xBtn, 2.2)
	makeTextStroke(claim1xBtn, 1.8)
	makeGradient(claim1xBtn, Color3.fromRGB(72, 232, 118), Color3.fromRGB(24, 156, 68), 90)
	applyStudOverlay(claim1xBtn, 9, 0.68, 18)
	do
		local c = Instance.new("UITextSizeConstraint")
		c.MinTextSize = 10
		c.MaxTextSize = 15
		c.Parent = claim1xBtn
	end

	local claim2xBtn = Instance.new("TextButton")
	claim2xBtn.Name = "Claim2xRobuxBtn"
	claim2xBtn.Size = UDim2.new(0.53, -4, 1, 0)
	claim2xBtn.Position = UDim2.new(0.47, 4, 0, 0)
	claim2xBtn.BackgroundColor3 = Color3.new(1, 1, 1)
	claim2xBtn.Text = "2x CLAIM (+$0)\n12 Robux"
	claim2xBtn.TextColor3 = Color3.new(1, 1, 1)
	claim2xBtn.Font = Enum.Font.FredokaOne
	claim2xBtn.TextScaled = true
	claim2xBtn.ZIndex = 3
	claim2xBtn.Parent = btnRow
	makeCorner(claim2xBtn, 9)
	makeStroke(claim2xBtn, 2.4, Color3.fromRGB(255, 240, 148))
	makeTextStroke(claim2xBtn, 1.8)
	makeGradient(claim2xBtn, Color3.fromRGB(255, 210, 52), Color3.fromRGB(230, 108, 18), 90)
	applyStudOverlay(claim2xBtn, 9, 0.64, 18)
	do
		local c = Instance.new("UITextSizeConstraint")
		c.MinTextSize = 10
		c.MaxTextSize = 15
		c.Parent = claim2xBtn
	end

	local footNote = makeOutlinedLabel(offBody, "Max 24h AFK Cash • Timer resets every login", UDim2.new(1, 0, 0, 18), UDim2.fromOffset(0, 174), Color3.fromRGB(168, 182, 208), 1.3)
	footNote.TextScaled = false
	footNote.TextSize = 11
	footNote.TextTruncate = Enum.TextTruncate.AtEnd
	footNote.ZIndex = 3

	claim1xBtn.MouseButton1Click:Connect(function()
		playClickSFX()
		Remotes.Get("ClaimOfflineCash"):FireServer()
	end)

	claim2xBtn.MouseButton1Click:Connect(function()
		playClickSFX()
		Remotes.Get("PromptProduct"):FireServer("DoubleOfflineCash")
	end)

	local function fmtOfflineDuration(sec: number): string
		local s = math.max(0, math.floor(sec))
		local d = math.floor(s / 86400)
		local h = math.floor((s % 86400) / 3600)
		local m = math.floor((s % 3600) / 60)
		if d > 0 then
			return string.format("%dd %dh", d, h)
		elseif h > 0 then
			return string.format("%dh %dm", h, m)
		else
			return string.format("%dm", math.max(1, m))
		end
	end

	Remotes.Get("OfflineCashOffer").OnClientEvent:Connect(function(offer)
		if type(offer) ~= "table" or (tonumber(offer.amount) or 0) <= 0 then
			offlineWindow.Visible = false
			return
		end
		local amt = math.floor(tonumber(offer.amount) or 0)
		local dbl = amt * 2
		local cappedSec = math.floor(tonumber(offer.offlineSeconds) or 0)
		local rawSec = math.floor(tonumber(offer.rawOfflineSeconds) or cappedSec)
		local rate = tonumber(offer.ratePerSec) or 0
		local maxSec = math.floor(tonumber(offer.maxSeconds) or 86400)
		local rPrice = math.floor(tonumber(offer.doubleRobuxPrice) or 12)

		if rawSec > maxSec then
			offTimeLbl.Text = "24h MAX!"
			offTimeLbl.TextColor3 = Color3.fromRGB(255, 224, 84)
			offCapNote.Text = string.format("Rate: $%s/s • Capped at 24h", FormatUtil.Number(math.floor(rate)))
		else
			offTimeLbl.Text = fmtOfflineDuration(cappedSec) .. " AFK"
			offTimeLbl.TextColor3 = Color3.fromRGB(134, 248, 172)
			offCapNote.Text = string.format("Rate: $%s/s • Max 24h", FormatUtil.Number(math.floor(rate)))
		end
		offAmountLbl.Text = "+$" .. FormatUtil.Number(amt)
		claim1xBtn.Text = string.format("CLAIM\n+$%s", FormatUtil.Number(amt))
		claim2xBtn.Text = string.format("2x CLAIM (+$%s)\n%d Robux", FormatUtil.Number(dbl), rPrice)
		offlineWindow.Visible = true
	end)
end

-- ============================================================================
-- A9. RANGER QUESTS MODAL (Daily 24h Reset + Permanent Milestones)
-- ============================================================================
local questsWindow = Instance.new("Frame")
questsWindow.Name = "QuestsModal"
questsWindow.AnchorPoint = Vector2.new(0.5, 0.5)
questsWindow.Size = UDim2.fromOffset(556, 428)
questsWindow.Position = UDim2.fromScale(0.5, 0.5)
questsWindow.BackgroundColor3 = Color3.fromRGB(32, 36, 48)
questsWindow.Visible = false
questsWindow.Parent = gui
makeCorner(questsWindow, 14)
makeStroke(questsWindow, 3.0)

local questsHeader = makeWindowHeader(questsWindow, "       Ranger Quests", Color3.fromRGB(84, 206, 255), Color3.fromRGB(28, 112, 232), function()
	playClickSFX()
	openModal(nil)
end)
do
	local qIcon = Instance.new("ImageLabel")
	qIcon.Name = "HeaderIcon"
	qIcon.Size = UDim2.fromOffset(34, 34)
	qIcon.Position = UDim2.new(0, 10, 0.5, -17)
	qIcon.BackgroundTransparency = 1
	qIcon.Image = RewardConfig.ICONS.Quests
	qIcon.ScaleType = Enum.ScaleType.Fit
	qIcon.ZIndex = 4
	qIcon.Parent = questsHeader
end
local questsResetLbl = makeOutlinedLabel(questsHeader, "Daily Reset: --h --m", UDim2.fromOffset(170, 22), UDim2.new(1, -214, 0.5, -11), Color3.fromRGB(255, 236, 132), 1.8)
questsResetLbl.TextScaled = false
questsResetLbl.TextSize = 13
questsResetLbl.TextXAlignment = Enum.TextXAlignment.Right

local questsScroll = Instance.new("ScrollingFrame")
questsScroll.Name = "QuestsScroll"
questsScroll.Size = UDim2.new(1, -20, 1, -60)
questsScroll.Position = UDim2.fromOffset(10, 52)
questsScroll.BackgroundColor3 = Color3.fromRGB(22, 26, 36)
questsScroll.BorderSizePixel = 0
questsScroll.ScrollBarThickness = 6
questsScroll.ScrollBarImageColor3 = Color3.fromRGB(118, 186, 255)
questsScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
questsScroll.CanvasSize = UDim2.fromOffset(0, 0)
questsScroll.Parent = questsWindow
makeCorner(questsScroll, 10)
do
	local ql = Instance.new("UIListLayout")
	ql.Padding = UDim.new(0, 8)
	ql.HorizontalAlignment = Enum.HorizontalAlignment.Center
	ql.SortOrder = Enum.SortOrder.LayoutOrder
	ql.Parent = questsScroll
	local qp = Instance.new("UIPadding")
	qp.PaddingTop = UDim.new(0, 8)
	qp.PaddingBottom = UDim.new(0, 10)
	qp.Parent = questsScroll
end

local function computeMissionReadyCount(prof: Types.PlayerProfileSchema?): number
	if not prof or type(prof.missions) ~= "table" then
		return 0
	end
	local curDay = MissionConfig.GetCurrentDayKey()
	local st = prof.missions
	local sameDay = (tonumber(st.dayKey) or 0) == curDay
	local ready = 0
	for _, def in ipairs(MissionConfig.ALL) do
		local isDailyStale = (def.kind == "Daily") and (not sameDay)
		local claimed = (not isDailyStale) and (st.claimed and st.claimed[def.id] == true)
		local prog = if isDailyStale then 0 else math.floor(tonumber(st.progress and st.progress[def.id]) or 0)
		if (not claimed) and prog >= def.goal then
			ready += 1
		end
	end
	return ready
end

local function renderQuestsModal()
	for _, ch in ipairs(questsScroll:GetChildren()) do
		if not ch:IsA("UIListLayout") and not ch:IsA("UIPadding") then ch:Destroy() end
	end
	local nowUnix = os.time()
	local remSec = 86400 - (nowUnix % 86400)
	questsResetLbl.Text = string.format("Resets: %dh %02dm", math.floor(remSec / 3600), math.floor((remSec % 3600) / 60))
	if not profile then return end

	local curDay = MissionConfig.GetCurrentDayKey(nowUnix)
	local st = profile.missions
	local sameDay = st ~= nil and (tonumber(st.dayKey) or 0) == curDay
	local order = 0

	local function addSectionHeader(labelTxt: string, accent: Color3)
		order += 1
		local lbl = makeOutlinedLabel(questsScroll, labelTxt, UDim2.new(0.96, 0, 0, 22), UDim2.fromOffset(0, 0), accent, 2.0)
		lbl.LayoutOrder = order
		lbl.TextScaled = false
		lbl.TextSize = 15
		lbl.TextXAlignment = Enum.TextXAlignment.Left
	end

	local function addMissionCard(def: MissionConfig.MissionDef)
		order += 1
		local isDailyStale = (def.kind == "Daily") and (not sameDay)
		local claimed = (not isDailyStale) and (st ~= nil and st.claimed ~= nil and st.claimed[def.id] == true)
		local prog = if isDailyStale or not st or not st.progress then 0 else math.min(def.goal, math.floor(tonumber(st.progress[def.id]) or 0))
		local canClaim = (not claimed) and prog >= def.goal

		local card = Instance.new("Frame")
		card.LayoutOrder = order
		card.Size = UDim2.new(0.96, 0, 0, 74)
		card.BackgroundColor3 = if canClaim then Color3.fromRGB(36, 56, 44) elseif claimed then Color3.fromRGB(34, 38, 46) else Color3.fromRGB(40, 46, 62)
		card.Parent = questsScroll
		makeCorner(card, 10)
		makeStroke(card, 2.2, if canClaim then Color3.fromRGB(84, 245, 148) else Color3.fromRGB(16, 18, 26))

		local iconBox = Instance.new("Frame")
		iconBox.Size = UDim2.fromOffset(44, 44)
		iconBox.Position = UDim2.fromOffset(10, 15)
		iconBox.BackgroundColor3 = Color3.fromRGB(24, 30, 44)
		iconBox.Parent = card
		makeCorner(iconBox, 10)
		makeStroke(iconBox, 1.8)

		local iconImg = Instance.new("ImageLabel")
		iconImg.Size = UDim2.fromScale(0.82, 0.82)
		iconImg.Position = UDim2.fromScale(0.09, 0.09)
		iconImg.BackgroundTransparency = 1
		iconImg.Image = def.icon
		iconImg.ScaleType = Enum.ScaleType.Fit
		iconImg.Parent = iconBox

		local tLbl = makeOutlinedLabel(card, def.title, UDim2.new(1, -178, 0, 20), UDim2.fromOffset(62, 6), Color3.new(1, 1, 1), 1.9)
		tLbl.TextScaled = false
		tLbl.TextSize = 15
		tLbl.TextXAlignment = Enum.TextXAlignment.Left

		local rLbl = makeOutlinedLabel(card, "Reward: " .. def.rewardLabel, UDim2.new(1, -178, 0, 16), UDim2.fromOffset(62, 26), Color3.fromRGB(255, 224, 86), 1.5)
		rLbl.TextScaled = false
		rLbl.TextSize = 12
		rLbl.TextXAlignment = Enum.TextXAlignment.Left
		rLbl.TextTruncate = Enum.TextTruncate.AtEnd

		local barBg = Instance.new("Frame")
		barBg.Size = UDim2.new(1, -184, 0, 18)
		barBg.Position = UDim2.fromOffset(62, 48)
		barBg.BackgroundColor3 = Color3.fromRGB(18, 22, 30)
		barBg.Parent = card
		makeCorner(barBg, 6)
		makeStroke(barBg, 1.6)

		local frac = math.clamp(prog / math.max(1, def.goal), 0, 1)
		local barFill = Instance.new("Frame")
		barFill.Size = UDim2.fromScale(frac, 1)
		barFill.BackgroundColor3 = if claimed then Color3.fromRGB(120, 134, 152) elseif canClaim then Color3.fromRGB(64, 232, 118) else Color3.fromRGB(56, 172, 255)
		barFill.BorderSizePixel = 0
		barFill.Parent = barBg
		makeCorner(barFill, 5)

		local progLbl = makeOutlinedLabel(barBg, string.format("%d / %d", prog, def.goal), UDim2.fromScale(1, 1), UDim2.fromOffset(0, 0), Color3.new(1, 1, 1), 1.5)
		progLbl.TextScaled = false
		progLbl.TextSize = 12
		progLbl.ZIndex = 3

		local actBtn = Instance.new("TextButton")
		actBtn.Size = UDim2.fromOffset(102, 40)
		actBtn.Position = UDim2.new(1, -112, 0.5, -20)
		actBtn.Font = Enum.Font.FredokaOne
		actBtn.TextScaled = false
		actBtn.TextSize = 15
		actBtn.TextColor3 = Color3.new(1, 1, 1)
		actBtn.Parent = card
		makeCorner(actBtn, 9)
		makeStroke(actBtn, 2.2)
		makeTextStroke(actBtn, 1.8)

		if claimed then
			actBtn.Text = "CLAIMED"
			actBtn.BackgroundColor3 = Color3.fromRGB(92, 98, 112)
		elseif canClaim then
			actBtn.Text = "CLAIM!"
			actBtn.BackgroundColor3 = Color3.fromRGB(46, 208, 92)
			actBtn.MouseButton1Click:Connect(function()
				playClickSFX()
				Remotes.Get("ClaimMission"):FireServer(def.id)
			end)
		else
			actBtn.Text = string.format("%d%%", math.floor(frac * 100))
			actBtn.BackgroundColor3 = Color3.fromRGB(54, 64, 84)
		end
	end

	addSectionHeader("☀️ DAILY MISSIONS (Resets Every 24h)", Color3.fromRGB(118, 224, 255))
	for _, def in ipairs(MissionConfig.ALL) do
		if def.kind == "Daily" then addMissionCard(def) end
	end
	addSectionHeader("🏆 MILESTONE MISSIONS (Permanent Rewards)", Color3.fromRGB(255, 214, 72))
	for _, def in ipairs(MissionConfig.ALL) do
		if def.kind == "Milestone" then addMissionCard(def) end
	end
end

-- ============================================================================
-- A10. PROMO CODES MODAL (Redeem Starter & Live Owner Codes)
-- ============================================================================
local codesWindow = Instance.new("Frame")
codesWindow.Name = "CodesModal"
codesWindow.AnchorPoint = Vector2.new(0.5, 0.5)
codesWindow.Size = UDim2.fromOffset(456, 326)
codesWindow.Position = UDim2.fromScale(0.5, 0.5)
codesWindow.BackgroundColor3 = Color3.fromRGB(34, 34, 48)
codesWindow.Visible = false
codesWindow.Parent = gui
makeCorner(codesWindow, 14)
makeStroke(codesWindow, 3.0)

local codesHeader = makeWindowHeader(codesWindow, "       Promo Codes", Color3.fromRGB(204, 118, 255), Color3.fromRGB(118, 42, 224), function()
	playClickSFX()
	openModal(nil)
end)
do
	local cIcon = Instance.new("ImageLabel")
	cIcon.Name = "HeaderIcon"
	cIcon.Size = UDim2.fromOffset(34, 34)
	cIcon.Position = UDim2.new(0, 10, 0.5, -17)
	cIcon.BackgroundTransparency = 1
	cIcon.Image = RewardConfig.ICONS.Codes
	cIcon.ScaleType = Enum.ScaleType.Fit
	cIcon.ZIndex = 4
	cIcon.Parent = codesHeader
end

local codesBody = Instance.new("Frame")
codesBody.Size = UDim2.new(1, -24, 1, -64)
codesBody.Position = UDim2.fromOffset(12, 54)
codesBody.BackgroundColor3 = Color3.fromRGB(22, 24, 36)
codesBody.Parent = codesWindow
makeCorner(codesBody, 10)

local codeHintLbl = makeOutlinedLabel(codesBody, "Enter a Promo Code for Free Cash, Potions, or Lucky Cages!", UDim2.new(1, -20, 0, 24), UDim2.fromOffset(10, 12), Color3.fromRGB(230, 238, 255), 1.8)
codeHintLbl.TextScaled = false
codeHintLbl.TextSize = 14

local codeTipLbl = makeOutlinedLabel(codesBody, "Try starter codes: RELEASE • WILDRESCUE • RANGER100", UDim2.new(1, -20, 0, 18), UDim2.fromOffset(10, 38), Color3.fromRGB(255, 224, 92), 1.5)
codeTipLbl.TextScaled = false
codeTipLbl.TextSize = 12

local codeInputBox = Instance.new("TextBox")
codeInputBox.Name = "CodeInput"
codeInputBox.Size = UDim2.new(1, -138, 0, 44)
codeInputBox.Position = UDim2.fromOffset(14, 68)
codeInputBox.BackgroundColor3 = Color3.fromRGB(14, 16, 26)
codeInputBox.PlaceholderText = "TYPE CODE HERE..."
codeInputBox.PlaceholderColor3 = Color3.fromRGB(130, 142, 166)
codeInputBox.Text = ""
codeInputBox.ClearTextOnFocus = false
codeInputBox.TextColor3 = Color3.new(1, 1, 1)
codeInputBox.Font = Enum.Font.FredokaOne
codeInputBox.TextSize = 18
codeInputBox.Parent = codesBody
makeCorner(codeInputBox, 9)
makeStroke(codeInputBox, 2.2, Color3.fromRGB(148, 92, 255))

local redeemCodeBtn = Instance.new("TextButton")
redeemCodeBtn.Name = "RedeemButton"
redeemCodeBtn.Size = UDim2.fromOffset(108, 44)
redeemCodeBtn.Position = UDim2.new(1, -118, 0, 68)
redeemCodeBtn.BackgroundColor3 = Color3.fromRGB(46, 208, 92)
redeemCodeBtn.Text = "REDEEM"
redeemCodeBtn.TextColor3 = Color3.new(1, 1, 1)
redeemCodeBtn.Font = Enum.Font.FredokaOne
redeemCodeBtn.TextSize = 18
redeemCodeBtn.Parent = codesBody
makeCorner(redeemCodeBtn, 9)
makeStroke(redeemCodeBtn, 2.2)
makeTextStroke(redeemCodeBtn, 2.0)

redeemCodeBtn.MouseButton1Click:Connect(function()
	playClickSFX()
	local txt = string.gsub(codeInputBox.Text, "^%s*(.-)%s*$", "%1")
	if txt == "" then
		toastUI.show("Type a promo code first!", Color3.fromRGB(255, 196, 62))
		return
	end
	Remotes.Get("RedeemCode"):FireServer(txt)
	codeInputBox.Text = ""
end)

local redeemedTitle = makeOutlinedLabel(codesBody, "Redeemed Codes:", UDim2.new(1, -24, 0, 20), UDim2.fromOffset(14, 126), Color3.fromRGB(172, 186, 212), 1.6)
redeemedTitle.TextScaled = false
redeemedTitle.TextSize = 13
redeemedTitle.TextXAlignment = Enum.TextXAlignment.Left

local redeemedScroll = Instance.new("ScrollingFrame")
redeemedScroll.Size = UDim2.new(1, -28, 1, -156)
redeemedScroll.Position = UDim2.fromOffset(14, 148)
redeemedScroll.BackgroundColor3 = Color3.fromRGB(16, 18, 28)
redeemedScroll.BorderSizePixel = 0
redeemedScroll.ScrollBarThickness = 5
redeemedScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
redeemedScroll.CanvasSize = UDim2.fromOffset(0, 0)
redeemedScroll.Parent = codesBody
makeCorner(redeemedScroll, 8)
do
	local rGrid = Instance.new("UIGridLayout")
	rGrid.CellSize = UDim2.fromOffset(122, 28)
	rGrid.CellPadding = UDim2.fromOffset(6, 6)
	rGrid.Parent = redeemedScroll
	local rPad = Instance.new("UIPadding")
	rPad.PaddingLeft = UDim.new(0, 8)
	rPad.PaddingTop = UDim.new(0, 8)
	rPad.PaddingBottom = UDim.new(0, 8)
	rPad.Parent = redeemedScroll
end

local function renderCodesModal()
	for _, ch in ipairs(redeemedScroll:GetChildren()) do
		if not ch:IsA("UIGridLayout") and not ch:IsA("UIPadding") then ch:Destroy() end
	end
	if not profile or type(profile.redeemedCodes) ~= "table" then return end
	local list: { string } = {}
	for codeKey in pairs(profile.redeemedCodes) do
		table.insert(list, codeKey)
	end
	table.sort(list)
	if #list == 0 then
		local emptyLbl = Instance.new("TextLabel")
		emptyLbl.Size = UDim2.fromOffset(220, 26)
		emptyLbl.BackgroundTransparency = 1
		emptyLbl.Text = "No codes redeemed yet!"
		emptyLbl.TextColor3 = Color3.fromRGB(142, 152, 174)
		emptyLbl.Font = Enum.Font.FredokaOne
		emptyLbl.TextSize = 14
		emptyLbl.Parent = redeemedScroll
		return
	end
	for _, cName in ipairs(list) do
		local pill = Instance.new("TextLabel")
		pill.BackgroundColor3 = Color3.fromRGB(36, 64, 48)
		pill.Text = "✓ " .. cName
		pill.TextColor3 = Color3.fromRGB(132, 255, 168)
		pill.Font = Enum.Font.FredokaOne
		pill.TextSize = 13
		pill.TextTruncate = Enum.TextTruncate.AtEnd
		pill.Parent = redeemedScroll
		makeCorner(pill, 6)
		makeStroke(pill, 1.5)
	end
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
	questsWindow.Visible = (currentModal == "Quests")
	codesWindow.Visible = (currentModal == "Codes")
	local showSideHud = (currentModal == nil)
	if leftUI.refreshLeftTreadmillMode then
		leftUI.refreshLeftTreadmillMode(false)
	else
		leftStack.Visible = showSideHud
	end
	rightDrawerWrap.Visible = showSideHud and (leftUI.drawerOpen == true)
	rightEdgeBtns.Visible = showSideHud
	if leftUI.syncTopCenterOffset then
		leftUI.syncTopCenterOffset()
	end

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
	elseif currentModal == "Settings" then renderSettingsModal()
	elseif currentModal == "Quests" then renderQuestsModal()
	elseif currentModal == "Codes" then renderCodesModal() end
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
leftUI.questsBtn.MouseButton1Click:Connect(function()
	playClickSFX()
	openModal("Quests")
end)
leftUI.codesBtn.MouseButton1Click:Connect(function()
	playClickSFX()
	openModal("Codes")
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
avatarCatalogModal = AvatarCatalogModal.Mount(playerGui, function(isOpen: boolean)
	if isOpen then
		openModal(nil)
	end
	gui.Enabled = not isOpen
end)

settingsTopBtn.MouseButton1Click:Connect(function()
	playClickSFX()
	openModal("Settings")
end)
avatarShopTopBtn.MouseButton1Click:Connect(function()
	playClickSFX()
	if avatarCatalogModal then
		avatarCatalogModal.Toggle()
	end
end)
dayNightTopBtn.MouseButton1Click:Connect(function()
	playClickSFX()
	local ov = localPlayer:GetAttribute("LocalOverride_skyMode")
	local curMode = if (ov == "Day" or ov == "Sunset" or ov == "Night")
		then tostring(ov)
		elseif profile and type(profile.settings) == "table" and ((profile.settings :: any).skyMode == "Day" or (profile.settings :: any).skyMode == "Sunset" or (profile.settings :: any).skyMode == "Night") then tostring((profile.settings :: any).skyMode)
		elseif tostring(localPlayer:GetAttribute("Setting_skyMode") or "") ~= "" then tostring(localPlayer:GetAttribute("Setting_skyMode"))
		elseif localPlayer:GetAttribute("Setting_nightMode") == true then "Night"
		else "Sunset"
	local nextMode = if curMode == "Sunset" then "Night" elseif curMode == "Night" then "Day" else "Sunset"
	if profile and type(profile.settings) == "table" then
		(profile.settings :: any).skyMode = nextMode
		;(profile.settings :: any).nightMode = (nextMode == "Night")
	end
	localPlayer:SetAttribute("LocalOverride_skyMode", nextMode)
	refreshDayNightTopBtn(nextMode)
	toastUI.show("Sky Mode: " .. nextMode, if nextMode == "Sunset" then Color3.fromRGB(255, 178, 86) elseif nextMode == "Night" then Color3.fromRGB(132, 186, 255) else Color3.fromRGB(118, 232, 255))
	Remotes.Get("UpdateSettings"):FireServer({ skyMode = nextMode, nightMode = (nextMode == "Night") })
end)
speedIconBtn.MouseButton1Click:Connect(function()
	playClickSFX()
	openModal("Trails")
end)

refreshMountButton()

local refreshSpeedAndCashDisplay: () -> ()

localPlayer.AttributeChanged:Connect(function(attrName)
	if attrName == "IsRidingVehicle"
		or attrName == "EquippedVehicle"
		or attrName == "VehicleBoostUntil"
		or attrName == "VehicleBoostCooldownEnd"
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
		if currentModal == "Shop" then
			renderShopModal()
		end
		if (attrName == "MountedAnimalUid" or attrName == "IsRidingVehicle") and (not drawerCollapsed) and drawerMode == "Active" then
			refreshRightDrawerMountButtons()
		end
		if leftUI.bpCtrl then
			leftUI.bpCtrl.updateSlotVisuals()
		end
	elseif attrName == "ClearHeldSlotRequest" then
		if leftUI.bpCtrl then
			leftUI.bpCtrl.clearSelection()
		end
		refreshMountButton()
	elseif attrName == "ClientToastSeq" then
		local msg = tostring(localPlayer:GetAttribute("ClientToastText") or "")
		if msg ~= "" then
			toastUI.show(msg, Color3.fromRGB(255, 196, 62))
		end
	elseif attrName == "EffectiveSpeedStat"
		or attrName == "RawSpeedStat"
		or attrName == "TotalSpeedMult"
		or attrName == "BaseSpeedMult"
		or attrName == "TrailSpeedMult"
		or attrName == "VehicleSpeedMult"
		or attrName == "MountSpeedMult"
		or attrName == "MountedAnimalSpeedMult"
		or attrName == "ActiveRideMode"
		or attrName == "ActualWalkSpeed"
		or attrName == "BiomeSpeedFactor"
		or attrName == "AppliedCrateWeightPct"
		or attrName == "TowedCrateWeightKg"
		or attrName == "EquippedTrail"
		or attrName == "CashMult"
		or attrName == "IncomePerSec"
		or attrName == "Coins"
		or attrName == "Rebirths"
		or attrName == "SlowMode" then
		if attrName == "IncomePerSec" then
			local srvInc = tonumber(localPlayer:GetAttribute("IncomePerSec"))
			if srvInc ~= nil then
				currentPenIncome = srvInc
			end
		elseif attrName == "RawSpeedStat" then
			local srvRaw = tonumber(localPlayer:GetAttribute("RawSpeedStat"))
			if srvRaw ~= nil and profile then
				if srvRaw > lastSpeedStat then
					lastStepGain = srvRaw - lastSpeedStat
				end
				lastSpeedStat = srvRaw
				profile.speedStat = srvRaw
				if currentModal == "Rebirth" then
					rewardsUI.renderRebirth()
				end
			end
		end
		if refreshSpeedAndCashDisplay then
			refreshSpeedAndCashDisplay()
		end
		if currentModal == "Shop" then
			renderShopModal()
		end
	elseif attrName == "OnTreadmill" or attrName == "ClientOnTreadmill" or attrName == "SpeedLadderTier" or string.sub(attrName, 1, 9) == "OwnsPass_" or string.sub(attrName, 1, 14) == "PersonalBoost_" then
		if attrName == "OnTreadmill" then
			leftUI.onTreadmillLocal = (localPlayer:GetAttribute("OnTreadmill") == true)
		end
		if leftUI.refreshLeftTreadmillMode then
			leftUI.refreshLeftTreadmillMode(attrName == "OnTreadmill" and localPlayer:GetAttribute("OnTreadmill") == true)
		end
		if currentModal == "Shop" then
			renderShopModal()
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
		if leftUI.bpCtrl then
			leftUI.bpCtrl.clearSelection()
		end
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
	local char = localPlayer.Character
	local root = if char then char:FindFirstChild("HumanoidRootPart") else nil
	if not root or not root:IsA("BasePart") then return end

	local bb = Instance.new("BillboardGui")
	bb.Name = "StepPopVFX"
	bb.Adornee = root
	bb.Size = UDim2.fromOffset(148, 42)
	local rx = (math.random(-22, 22)) / 10
	local ry = (math.random(22, 36)) / 10
	local rz = (math.random(-10, 10)) / 10
	bb.StudsOffsetWorldSpace = Vector3.new(rx, ry, rz)
	bb.AlwaysOnTop = true
	bb.Active = false
	bb.Parent = root

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.BackgroundTransparency = 1
	lbl.Text = "+" .. FormatUtil.Number(gain)
	lbl.TextColor3 = if isTreadmill then Color3.fromRGB(92, 224, 255) else Color3.fromRGB(118, 248, 132)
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
yourBaseGui.Size = UDim2.fromOffset(145, 112)
yourBaseGui.AlwaysOnTop = true
yourBaseGui.Active = false
yourBaseGui.MaxDistance = 550
yourBaseGui.Enabled = false
yourBaseGui.Parent = yourBaseAnchor

local ybIcon = Instance.new("ImageLabel")
ybIcon.Name = "BaseIcon"
ybIcon.Size = UDim2.fromScale(0.68, 0.68)
ybIcon.AnchorPoint = Vector2.new(0.5, 0)
ybIcon.Position = UDim2.fromScale(0.5, 0)
ybIcon.BackgroundTransparency = 1
ybIcon.Image = RewardConfig.ICONS.Base
ybIcon.ScaleType = Enum.ScaleType.Fit
ybIcon.Parent = yourBaseGui

local ybText = Instance.new("TextLabel")
ybText.Size = UDim2.fromScale(1, 0.32)
ybText.Position = UDim2.fromScale(0, 0.68)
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
	local discCount, claimedIdxCount, ownedTrailCount, ownedVehCount, ownedLassoCount = 0, 0, 0, 0, 0
	for _, de in pairs(p.discoveredIndex) do
		discCount += 1
		if de.rewardClaimed then claimedIdxCount += 1 end
	end
	for _, owned in pairs(p.ownedTrails or {}) do
		if owned then ownedTrailCount += 1 end
	end
	for _, owned in pairs(p.ownedVehicles or {}) do
		if owned then ownedVehCount += 1 end
	end
	for _, owned in pairs(p.ownedLassos or {}) do
		if owned then ownedLassoCount += 1 end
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
	local missionSum, missionClaimed, codeCount = 0, 0, 0
	if type(p.missions) == "table" then
		if type(p.missions.progress) == "table" then
			for _, pv in pairs(p.missions.progress) do
				missionSum += math.floor(tonumber(pv) or 0)
			end
		end
		if type(p.missions.claimed) == "table" then
			for _, cv in pairs(p.missions.claimed) do
				if cv then missionClaimed += 1 end
			end
		end
	end
	if type(p.redeemedCodes) == "table" then
		for _ in pairs(p.redeemedCodes) do codeCount += 1 end
	end
	local autoSellMask = 0
	if p.settings and type((p.settings :: any).autoSellRarities) == "table" then
		for idx, rar in ipairs(MissionConfig.AUTO_SELL_ALLOWED_RARITIES) do
			if (p.settings :: any).autoSellRarities[rar] == true then
				autoSellMask += bit32.lshift(1, idx)
			end
		end
	end
	local modalSig = table.concat({
		tostring(p.equippedLasso),
		tostring(p.equippedTrail),
		tostring(p.equippedVehicle),
		tostring(invCount),
		tostring(crateCount),
		tostring(invCrateCount),
		tostring(p.rebirths),
		tostring(discCount),
		tostring(claimedIdxCount),
		tostring(ownedTrailCount),
		tostring(ownedVehCount),
		tostring(ownedLassoCount),
		tostring(if p.dailyReward then (p.dailyReward.streak or 0) else 0),
		tostring(if p.dailyReward then (p.dailyReward.lastClaimTime or 0) else 0),
		tostring(afkClaimedCount),
		tostring(p.settings and (p.settings :: any).graphicsQuality),
		tostring(p.settings and p.settings.lowVFX),
		tostring(p.settings and (p.settings :: any).compactPetSize),
		tostring(p.settings and (p.settings :: any).disableVFX),
		tostring(p.settings and (p.settings :: any).disableShadows),
		tostring(p.settings and (p.settings :: any).showPetNames),
		tostring(p.settings and (p.settings :: any).depthOfFieldEnabled),
		tostring(missionSum),
		tostring(missionClaimed),
		tostring(codeCount),
		tostring(autoSellMask),
	}, "|")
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
	local fallbackDisplayed = math.floor(profile.speedStat * fallbackMult + 0.5)

	-- Trust authoritative server-computed EffectiveSpeedStat & TotalSpeedMult
	local srvEffective = tonumber(localPlayer:GetAttribute("EffectiveSpeedStat"))
	local srvTotalMult = tonumber(localPlayer:GetAttribute("TotalSpeedMult"))
	local displayedSpeed = if srvEffective ~= nil then srvEffective else fallbackDisplayed
	local effectiveMult = if srvTotalMult and srvTotalMult > 0 then srvTotalMult else fallbackMult

	local cashMultAttr = tonumber(localPlayer:GetAttribute("CashMult"))
	local cashMult = if cashMultAttr and cashMultAttr > 0 then cashMultAttr else 1

	currentSpeedMult = effectiveMult
	local isSlowModeOn = (localPlayer:GetAttribute("SlowMode") == true)
	local biomeFactor = tonumber(localPlayer:GetAttribute("BiomeSpeedFactor")) or 1.0
	local weightPct = tonumber(localPlayer:GetAttribute("AppliedCrateWeightPct")) or 0
	local weightKg = tonumber(localPlayer:GetAttribute("TowedCrateWeightKg")) or 0
	speedValLbl.Text = FormatUtil.Number(displayedSpeed)
	if isSlowModeOn then
		speedMultLbl.Text = "(SLOW x1)"
		speedMultLbl.TextColor3 = Color3.fromRGB(255, 196, 72)
	elseif weightPct > 0 then
		local kgTag = FormatUtil.Weight(weightKg) .. " kg"
		speedMultLbl.Text = string.format("(-%d%% Heavy %s)", weightPct, kgTag)
		speedMultLbl.TextColor3 = Color3.fromRGB(255, 178, 82)
	elseif biomeFactor < 0.96 then
		local dragPct = math.max(1, math.round((1 - biomeFactor) * 100))
		speedMultLbl.Text = string.format("(x%s • -%d%% Drag)", FormatUtil.Multiplier(effectiveMult), dragPct)
		speedMultLbl.TextColor3 = Color3.fromRGB(255, 134, 92)
	else
		speedMultLbl.Text = "(x" .. FormatUtil.Multiplier(effectiveMult) .. ")"
		speedMultLbl.TextColor3 = Color3.fromRGB(96, 248, 108)
	end
	cashValLbl.Text = "$" .. FormatUtil.Number(profile.coins)
	cashMultLbl.Text = "(x" .. FormatUtil.Multiplier(cashMult) .. ")"

	local friendBoost = tonumber(localPlayer:GetAttribute("FriendBoost")) or 0
	local friendPct = math.round(friendBoost * 100)
	local friendCount = tonumber(localPlayer:GetAttribute("FriendCount")) or 0
	if friendLbl then
		if friendPct > 0 then
			friendLbl.Text = string.format("Friend Boost: +%d%% (%d)", friendPct, friendCount)
			friendLbl.TextColor3 = Color3.fromRGB(108, 255, 138)
		else
			friendLbl.Text = "Friend Boost: +0%"
			friendLbl.TextColor3 = Color3.fromRGB(244, 247, 252)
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
	-- Lightweight Coins-only attribute listener (pairs with PlotService auto-collect without needing full ProfileSync payloads!)
	localPlayer:GetAttributeChangedSignal("FriendBoost"):Connect(function()
		local fb = tonumber(localPlayer:GetAttribute("FriendBoost")) or 0
		local pct = math.round(fb * 100)
		local cnt = tonumber(localPlayer:GetAttribute("FriendCount")) or 0
		if friendLbl then
			if pct > 0 then
				friendLbl.Text = string.format("Friend Boost: +%d%% (%d)", pct, cnt)
				friendLbl.TextColor3 = Color3.fromRGB(108, 255, 138)
			else
				friendLbl.Text = "Friend Boost: +0%"
				friendLbl.TextColor3 = Color3.fromRGB(244, 247, 252)
			end
		end
	end)
	localPlayer:GetAttributeChangedSignal("CashMult"):Connect(function()
		local cm = tonumber(localPlayer:GetAttribute("CashMult"))
		if cm and cm > 0 and cashMultLbl then
			cashMultLbl.Text = "(x" .. FormatUtil.Multiplier(cm) .. ")"
		end
	end)
	localPlayer:GetAttributeChangedSignal("Coins"):Connect(function()
		local c = tonumber(localPlayer:GetAttribute("Coins"))
		if c ~= nil then
			if profile then
				profile.coins = c
			end
			cashValLbl.Text = "$" .. FormatUtil.Number(c)
			if leftUI.refreshRebirthBadge then
				leftUI.refreshRebirthBadge()
			end
		end
	end)

	Remotes.Get("ProfileSync").OnClientEvent:Connect(function(newProfile)
		if type(newProfile) ~= "table" then return end
		if profile and newProfile.speedStat > lastSpeedStat then
			lastStepGain = newProfile.speedStat - lastSpeedStat
		end
		lastSpeedStat = newProfile.speedStat
		profile = newProfile
		do
			local ovSky = localPlayer:GetAttribute("LocalOverride_skyMode")
			local skyNow = if (ovSky == "Day" or ovSky == "Sunset" or ovSky == "Night")
				then tostring(ovSky)
				elseif type(newProfile.settings) == "table" and ((newProfile.settings :: any).skyMode == "Day" or (newProfile.settings :: any).skyMode == "Sunset" or (newProfile.settings :: any).skyMode == "Night") then tostring((newProfile.settings :: any).skyMode)
				elseif type(newProfile.settings) == "table" and ((newProfile.settings :: any).nightMode == true) then "Night"
				else "Sunset"
			refreshDayNightTopBtn(skyNow)
		end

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
		if leftUI.questsBadge then
			local readyQuests = computeMissionReadyCount(newProfile)
			leftUI.questsBadge.Visible = readyQuests > 0
			leftUI.questsBadge.Text = tostring(readyQuests)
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

		local rebSig = string.format("%d|%.6g|%.6g|%d", newProfile.rebirths or 0, tonumber(newProfile.coins) or 0, tonumber(newProfile.speedStat) or 0, math.floor(tonumber(newProfile.treadmillLevel) or 1))
		if mSig ~= lastModalContentSig then
			lastModalContentSig = mSig
			lastRebirthModalSig = rebSig
			if currentModal then
				renderActiveModal()
			end
		elseif currentModal == "Rebirth" and rebSig ~= lastRebirthModalSig then
			lastRebirthModalSig = rebSig
			rewardsUI.renderRebirth()
		elseif currentModal == "Shop" and rebSig ~= lastRebirthModalSig then
			lastRebirthModalSig = rebSig
			renderShopModal()
		end
	end)
	-- Request immediate initial ProfileSync + AllPlotsSync once MainHUD listener is bound (prevents empty inventory on join!)
	task.spawn(function()
		local reqRemote = Remotes.Get("RequestInitialSync")
		reqRemote:FireServer()
		for _, delaySec in ipairs({ 0.8, 1.2, 2.0, 2.5, 3.5, 4.5, 5.0, 6.0, 8.0, 10.0 }) do
			task.wait(delaySec)
			if profile ~= nil then
				break
			end
			reqRemote:FireServer()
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
	local cleanMsg = sanitizeNotifText(tostring(msg or ""))
	pushEventBannerLine(cleanMsg, if typeof(color) == "Color3" then color else nil, tonumber(duration) or 8)
	if string.find(cleanMsg, "[OWNER ", 1, true) or string.find(cleanMsg, "[ADMIN ", 1, true) then
		playClickSFX()
	end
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
			if pruneEventBannerLines then
				pruneEventBannerLines()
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

	-- Read-only client mirror of Owner-tuned Speed & Biome Recommended values (never writable from client)
	Remotes.Get("OwnerBalanceSync").OnClientEvent:Connect(function(snap)
		if type(snap) ~= "table" then return end
		if type(snap.baseWalkSpeed) == "number" then GameConfig.SPEED.BASE_WALK_SPEED = snap.baseWalkSpeed end
		if type(snap.logScale) == "number" then GameConfig.SPEED.STAT_TO_WALKSPEED_LOG_SCALE = snap.logScale end
		if type(snap.maxWalkSpeed) == "number" then GameConfig.SPEED.MAX_EFFECTIVE_WALKSPEED = snap.maxWalkSpeed end
		if type(snap.guardChaseRatio) == "number" then GameConfig.SPEED.GUARD_CHASE_RATIO = snap.guardChaseRatio end
		if type(snap.bossChaseRatio) == "number" then GameConfig.SPEED.BOSS_CHASE_RATIO = snap.bossChaseRatio end
		if type(snap.petIncomeMult) == "number" then GameConfig.ECONOMY_TUNING.PET_INCOME_MULT = snap.petIncomeMult end
		if type(snap.treadmillCostMult) == "number" then GameConfig.ECONOMY_TUNING.TREADMILL_COST_MULT = snap.treadmillCostMult end
		if type(snap.penCostMult) == "number" then GameConfig.ECONOMY_TUNING.PEN_COST_MULT = snap.penCostMult end
		if type(snap.rebirthBaseCoins) == "number" then GameConfig.ECONOMY.REBIRTH_BASE_COINS = snap.rebirthBaseCoins end
		if type(snap.rebirthGrowth) == "number" then GameConfig.ECONOMY.REBIRTH_GROWTH = snap.rebirthGrowth end
		if type(snap.rebirthBaseSpeed) == "number" then GameConfig.ECONOMY.REBIRTH_BASE_SPEED = snap.rebirthBaseSpeed end
		if type(snap.rebirthIncomeBonus) == "number" then GameConfig.ECONOMY.REBIRTH_INCOME_BONUS = snap.rebirthIncomeBonus end
		if type(snap.biomes) == "table" then
			for _, b in ipairs(BiomeConfig) do
				local entry = snap.biomes[b.id]
				if type(entry) == "table" then
					if type(entry.recommendedSpeed) == "number" then b.recommendedSpeed = entry.recommendedSpeed end
					if type(entry.speedPenalty) == "number" then b.speedPenalty = entry.speedPenalty end
					if type(entry.poacherSpeed) == "number" then b.poacherSpeed = entry.poacherSpeed end
					if type(entry.bossSpeed) == "number" then b.bossSpeed = entry.bossSpeed end
				end
			end
		end
		lastBiomeBannerId = nil
		if leftUI.refreshRebirthBadge then
			leftUI.refreshRebirthBadge()
		end
		refreshSpeedAndCashDisplay()
		if currentModal == "Rebirth" then
			rewardsUI.renderRebirth()
		elseif currentModal == "Shop" then
			renderShopModal()
		end
	end)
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

	local lastInDanger = false
	local dangerPulseAccum = 0
	local biomePollAccum = 0

	RunService.Heartbeat:Connect(function(dt: number)
		checkAccum += dt
		secAccum += dt
		biomePollAccum += dt

		local carryingCrates = (tonumber(localPlayer:GetAttribute("TowedCrateCount")) or 0) > 0
		if not carryingCrates then
			isPoacherChasing = false
		end
		local inDanger = carryingCrates
		if inDanger ~= lastInDanger then
			lastInDanger = inDanger
			dangerOverlayGui.Enabled = inDanger
			runVignette.Visible = inDanger
			runAlertBanner.Visible = inDanger
			-- Hide full-screen fill layer on Low/LowVFX to prevent mobile GPU fill-rate drop
			local isLow = (profile and profile.settings and (profile.settings.lowVFX or profile.settings.graphicsQuality == "Low")) == true
			runTint.Visible = inDanger and not isLow
			runTint.BackgroundTransparency = 0.91
			if inDanger then
				biomeBanner.Visible = false
			end
			dangerPulseAccum = 0.1
		end
		if inDanger then
			dangerPulseAccum += dt
			if dangerPulseAccum >= 0.08 then
				dangerPulseAccum = 0
				local pulse = 0.5 + 0.5 * math.sin(os.clock() * 7.5)
				local edgeAlpha = 0.10 + pulse * 0.24
				for _, strip in ipairs(runEdgeStrips) do
					strip.bar.BackgroundTransparency = edgeAlpha
				end
				runAlertBanner.BackgroundColor3 = Color3.fromRGB(72 + math.round(pulse * 58), 28, 38)
			end
		end

		local char = localPlayer.Character
		local root = if char then char:FindFirstChild("HumanoidRootPart") else nil

		-- Throttled (~10 Hz) Biome Entry & Exit Detection + Announce Bar layout sync (avoids 60 Hz UI & loop polling)
		if biomePollAccum >= 0.10 then
			biomePollAccum = 0
			updateCrateAnnouncePosition()
			if not inDanger and root and root:IsA("BasePart") then
				local z = root.Position.Z
				if z <= GameConfig.WORLD.SAFE_ZONE_Z_MAX + 5 then
					if biomeBanner.Visible then
						biomeBanner.Visible = false
					end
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
							local disp = BIOME_BANNER_DISPLAY[foundBiome.id] or { title = foundBiome.name }
							biomeTitleLbl.Text = disp.title
							biomeTitleLbl.TextColor3 = foundBiome.accentColor:Lerp(Color3.new(1, 1, 1), 0.55)
							local curEffSpd = tonumber(localPlayer:GetAttribute("EffectiveSpeedStat")) or (if profile then profile.speedStat else 0)
							local zFactor = GameConfig.ComputeBiomeSpeedFactor(curEffSpd, foundBiome.recommendedSpeed)
							local recColorHex = if curEffSpd >= foundBiome.recommendedSpeed then "#58F287" else "#FF7868"
							local statusTag = if zFactor < 0.96
								then string.format(" • <font color=\"#FF8A65\">Zone Drag -%d%%</font>", math.max(1, math.round((1 - zFactor) * 100)))
								elseif zFactor > 1.02 then string.format(" • <font color=\"#58F287\">+%d%% Overdrive</font>", math.round((zFactor - 1) * 100))
								else " • <font color=\"#58F287\">Full Speed</font>"
							biomeRecLbl.Text = string.format("<font color=\"%s\">%s Speed</font>%s", recColorHex, FormatUtil.Number(foundBiome.recommendedSpeed), statusTag)
							biomeBanner.Visible = true
						elseif os.clock() >= biomeBannerExpiresAt and biomeBanner.Visible then
							biomeBanner.Visible = false
						end
					else
						lastBiomeBannerId = nil
						if biomeBanner.Visible then
							biomeBanner.Visible = false
						end
					end
				end
			elseif not inDanger and biomeBanner.Visible then
				biomeBanner.Visible = false
			end
		end

		-- Fast Shop StandZone auto-open & auto-close (cached zone parts + StreamingEnabled safe!)
		if checkAccum < 0.14 then return end
		checkAccum = 0

		if localPlayer:GetAttribute("IsRidingVehicle") == true and (tonumber(localPlayer:GetAttribute("VehicleBoostCooldownEnd")) or 0) > Workspace:GetServerTimeNow() - 0.5 then
			refreshMountButton()
		end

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

	-- ZONE 1: Left Action Rail (Vertically Centered Symmetrically with Right Rail) + Bottom-Left Stats Corner
	local leftActionSlot = Instance.new("Frame")
	leftActionSlot.Name = "LeftActionSlot"
	leftActionSlot.AnchorPoint = Vector2.new(0, 0.5)
	leftActionSlot.Position = UDim2.new(0, 14, 0.46, 0)
	leftActionSlot.Size = UDim2.fromOffset(174, 294)
	leftActionSlot.BackgroundTransparency = 1
	leftActionSlot.Active = false
	leftActionSlot.Parent = hudRoot

	clearLegacyScale(leftStack)
	leftStack.AnchorPoint = Vector2.new(0, 0.5)
	leftStack.Position = UDim2.fromScale(0, 0.5)
	leftStack.Size = UDim2.fromOffset(160, 294)
	leftStack.Parent = leftActionSlot

	if leftUI.treadPromoStack then
		clearLegacyScale(leftUI.treadPromoStack)
		leftUI.treadPromoStack.AnchorPoint = Vector2.new(0, 0.5)
		leftUI.treadPromoStack.Position = UDim2.fromScale(0, 0.5)
		leftUI.treadPromoStack.Size = UDim2.fromOffset(174, 200)
		leftUI.treadPromoStack.Parent = leftActionSlot
	end

	clearLegacyScale(statsCorner)
	statsCorner.AnchorPoint = Vector2.new(0, 1)
	statsCorner.Position = UDim2.new(0, 14, 1, -10)
	statsCorner.Size = UDim2.fromOffset(0, 78)
	statsCorner.AutomaticSize = Enum.AutomaticSize.XY
	statsCorner.Active = false
	statsCorner.Parent = hudRoot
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
	rightZone.Position = UDim2.new(1, -12, 0.48, 0)
	rightZone.Size = UDim2.fromOffset(0, 436)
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
	rightDrawerWrap.Size = UDim2.fromOffset(416, 436)
	rightDrawerWrap.Active = false
	rightDrawerWrap.Visible = (leftUI.drawerOpen == true) and (currentModal == nil)
	rightDrawerWrap.Parent = rightZone

	clearLegacyScale(rightEdgeBtns)
	rightEdgeBtns.LayoutOrder = 2
	rightEdgeBtns.Size = UDim2.fromOffset(76, 272)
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
	placeTopBanner(eventBanner, 3, 660, nil)
	placeTopBanner(rescueSuccessLbl, 4, 580, 44)
	placeTopBanner(crateAnnounceFeed, 5, 680, nil)

	local currentTopLogical = 56
	local currentHudScale = 1
	do
		local lastTopOffset = -1
		local lastToastOffset = -1
		leftUI.syncTopCenterOffset = function()
			local wantY = currentTopLogical + (if runAlertBanner.Visible then 64 else 6)
			if wantY ~= lastTopOffset then
				lastTopOffset = wantY
				topCenterZone.Position = UDim2.new(0.5, 0, 0, wantY)
			end
			local toastY: number
			if currentModal ~= nil then
				toastY = math.round(12 * currentHudScale)
			else
				local zoneH = math.ceil(topCenterZone.AbsoluteSize.Y)
				local padPx = if zoneH > 1 then math.round(6 * currentHudScale) else 0
				toastY = math.round(wantY * currentHudScale) + zoneH + padPx
			end
			if toastY ~= lastToastOffset then
				lastToastOffset = toastY
				toastUI.stack.Position = UDim2.new(0.5, 0, 0, toastY)
			end
		end
		syncTopCenterOffsetFn = leftUI.syncTopCenterOffset
		topCenterZone:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
			if leftUI.syncTopCenterOffset then
				leftUI.syncTopCenterOffset()
			end
		end)
		leftUI.syncTopCenterOffset()
	end

	-- ZONE 4: Bottom-Center Floating HUD (Drop + Lucky Cages, sitting cleanly above BottomHotbar)
	clearLegacyScale(bottomCenterHud)
	bottomCenterHud.AnchorPoint = Vector2.new(0.5, 1)
	bottomCenterHud.Size = UDim2.fromOffset(340, 124)
	bottomCenterHud.Parent = hudRoot

	-- Mount Custom Thumbnail Hotbar + Dense Backpack UI inside hudRoot / invWindow (0 new top-level locals!)
	do
		local BackpackHotbarController = require(ReplicatedStorage.Modules.BackpackHotbarController)
		leftUI.bpCtrl = BackpackHotbarController.Create({
			gui = gui,
			hudRoot = hudRoot,
			playerGui = playerGui,
			invWindow = invWindow,
			getProfile = function()
				return profile
			end,
			getCurrentModal = function()
				return currentModal
			end,
			openModal = openModal,
			playClickSFX = playClickSFX,
			onSelectionChanged = refreshMountButton,
			showToast = function(msg: string)
				toastUI.show(msg, Color3.fromRGB(255, 196, 62))
			end,
		})
		leftUI.clearInvPool = function()
			if leftUI.bpCtrl then
				leftUI.bpCtrl.destroy()
			end
		end
	end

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
		questsWindow,
		codesWindow,
	}
	if rewardsUI.offlineWindow then
		table.insert(modalScaleTargets, rewardsUI.offlineWindow)
	end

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

		local isTouch = UserInputService.TouchEnabled
		local baseScale = math.min(vp.X / 1280, vp.Y / 720)
		-- Boost mobile HUD scale so icons stay crisp & comfortable without tiny cramping
		local hudScale = if isTouch
			then math.clamp(baseScale * 1.26, 0.66, 1.06)
			else math.clamp(baseScale, 0.60, 1.12)
		globalScale.Scale = hudScale
		currentHudScale = hudScale
		hudRoot.Size = UDim2.fromScale(1 / hudScale, 1 / hudScale)
		local logicalW = vp.X / hudScale
		local logicalH = vp.Y / hudScale

		local topInsetVec = GuiService:GetGuiInset()
		local topInsetPx = math.max(if isTouch then 44 else 36, topInsetVec.Y)
		currentTopLogical = math.round(topInsetPx / hudScale)

		local isPortraitPhone = (vp.X < 620)
		local isCompact = (vp.Y < 540) or isPortraitPhone or (isTouch and vp.X < 1050)
		local isWideNotchPhone = isTouch and (vp.X / math.max(1, vp.Y) >= 1.85) and (vp.Y <= 520)

		-- Tight, balanced edge padding (no giant 60px side gaps on modern notch phones!)
		local leftEdgePad = if isWideNotchPhone then 38 elseif isTouch then 16 else 14
		local rightEdgePad = 14
		local railCenterY = if isTouch then 0.46 else 0.48

		topCenterConstraint.MaxSize = Vector2.new(if isPortraitPhone then 370 else 700, 9999)

		-- Left Action Rail & Right Action Rail stay symmetrically centered vertically!
		leftActionSlot.AnchorPoint = Vector2.new(0, 0.5)
		leftActionSlot.Position = UDim2.new(0, leftEdgePad, railCenterY, 0)
		statsCorner.Position = UDim2.new(0, leftEdgePad, 1, if isTouch then -8 else -10)

		rightZone.AnchorPoint = Vector2.new(1, 0.5)
		rightZone.Position = UDim2.new(1, -rightEdgePad, railCenterY, 0)
		rightZoneLayout.VerticalAlignment = Enum.VerticalAlignment.Center
		if isTouch then
			local maxDrawerH = math.clamp(math.floor(logicalH - currentTopLogical - 110), 220, 436)
			rightDrawerWrap.Size = UDim2.fromOffset(388, maxDrawerH)
		else
			rightDrawerWrap.Size = UDim2.fromOffset(416, 436)
		end

		-- Bottom-Right Event Timer: sit low at bottom (left of mobile JumpButton on landscape touch) so countdown + active event icons never climb into the Pets rail
		local timerStroke = timerLbl:FindFirstChildOfClass("UIStroke")
		local iconStroke = eventTimerIcon:FindFirstChildOfClass("UIStroke")
		if isTouch then
			eventTimerBox.Size = UDim2.fromOffset(116, 26)
			eventTimerIcon.Size = UDim2.fromOffset(22, 22)
			eventTimerIcon.Position = UDim2.fromOffset(0, 2)
			timerLbl.Size = UDim2.fromOffset(90, 22)
			timerLbl.Position = UDim2.fromOffset(24, 2)
			if timerStroke then timerStroke.Thickness = 1.8 end
			if iconStroke then iconStroke.Thickness = 1.5 end
			if isPortraitPhone then
				eventTimerBox.Position = UDim2.new(1, -rightEdgePad, 1, -54)
			else
				-- Stay at bottom edge, tucked just left of the touch Jump button so active event icons stack well below the Pets UI
				eventTimerBox.Position = UDim2.new(1, -(rightEdgePad + 86), 1, -10)
			end
		else
			eventTimerBox.Size = UDim2.fromOffset(164, 40)
			eventTimerIcon.Size = UDim2.fromOffset(36, 36)
			eventTimerIcon.Position = UDim2.fromOffset(0, 2)
			timerLbl.Size = UDim2.fromOffset(122, 34)
			timerLbl.Position = UDim2.fromOffset(40, 3)
			if timerStroke then timerStroke.Thickness = 2.5 end
			if iconStroke then iconStroke.Thickness = 2 end
			eventTimerBox.Position = UDim2.new(1, -rightEdgePad, 1, -12)
		end

		-- Bottom-Center HUD clears custom BottomHotbar (62px at -8px = 70px) cleanly on all devices
		bottomCenterHud.Position = UDim2.new(0.5, 0, 1, -84)
		if leftUI.bpCtrl then
			leftUI.bpCtrl.updateScale(hudScale, vp)
		end

		-- High-DisplayOrder Overlays (PopupToastGui & DangerOverlayHUD) share global hudScale
		ensureUiScale(toastUI.stack).Scale = hudScale
		toastUI.stack.Size = UDim2.fromOffset(math.min(620, math.max(300, math.floor(logicalW - 24))), 150)
		ensureUiScale(runAlertBanner).Scale = hudScale
		runAlertBanner.Position = UDim2.new(0.5, 0, 0, topInsetPx + math.round(6 * hudScale))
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

		-- Fit ALL centered modals strictly inside the safe vertical band between Topbar & Bottom Hotbar (Mobile + Desktop)
		local topSafeY = topInsetPx + (if isTouch then 10 else 14)
		local hotbarReservePx = math.round((if isTouch then 78 else 86) * hudScale)
		local bottomSafeY = vp.Y - hotbarReservePx - (if isTouch then 8 else 14)
		local safeBandH = math.max(170, bottomSafeY - topSafeY)
		local safeCenterOffsetY = math.round((topSafeY + bottomSafeY) * 0.5 - vp.Y * 0.5)
		local safeW = math.max(260, vp.X - (if isTouch then 36 else 64))
		local maxModalScale = if isTouch then 0.88 else 0.92
		local availModalH = safeBandH * 0.94

		for _, modal in ipairs(modalScaleTargets) do
			local mw = math.max(360, modal.Size.X.Offset)
			local mh = math.max(260, modal.Size.Y.Offset)
			local effW = mw
			local shiftX = 0
			if modal == indexWindow then
				effW = mw + 114
				shiftX = -57
			elseif modal == invWindow then
				effW = if isPortraitPhone then mw else (mw + 118)
				shiftX = if isPortraitPhone then 0 else 56
			end
			local perModalScale = math.clamp(math.min(safeW / effW, availModalH / mh), 0.40, maxModalScale)
			ensureUiScale(modal).Scale = perModalScale
			modal.Position = UDim2.new(0.5, math.round(shiftX * perModalScale), 0.5, safeCenterOffsetY)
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
