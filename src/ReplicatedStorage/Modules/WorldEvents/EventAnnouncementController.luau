--!strict
-- EventAnnouncementController.luau
-- Authentic Wild Rescue Global World Event HUD:
--   - Clean floating FredokaOne typography with thick outlines & UIGradient (NO dark AI-slop boxes!)
--   - High-res uploaded event emblem ImageLabel (no emoji placeholders)
--   - Smooth Skip button during full cinematic; compact active countdown lives cleanly in ActiveEventBuffsHUD
--   - Lightweight outlined Ending notice

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local EventConfiguration = require(script.Parent.EventConfiguration)

local EventAnnouncementController = {}

local GUI_NAME = "WorldEventAnnouncementGui"
local localPlayer = Players.LocalPlayer

local gui: ScreenGui? = nil
local uiScale: UIScale? = nil
local topBar: Frame? = nil
local botBar: Frame? = nil
local flashOverlay: Frame? = nil
local skipBtn: TextButton? = nil

local bannerWrap: Frame? = nil
local iconImg: ImageLabel? = nil
local iconScale: UIScale? = nil
local bannerTitle: TextLabel? = nil
local bannerTitleGrad: UIGradient? = nil
local bannerSubtitle: TextLabel? = nil
local bannerModifiers: TextLabel? = nil

local endingLabel: TextLabel? = nil
local endingStroke: UIStroke? = nil

local onSkipCallback: (() -> ())? = nil
local bannerVisibleUntil = 0
local endingVisibleUntil = 0
local animClock = 0

local function updateScale()
	if not uiScale or not gui then
		return
	end
	local cam = Workspace.CurrentCamera
	local vp = gui.AbsoluteSize
	if vp.X < 100 or vp.Y < 100 then
		vp = if cam then cam.ViewportSize else Vector2.new(1280, 720)
	end
	if vp.X < 100 or vp.Y < 100 then
		vp = Vector2.new(1280, 720)
	end
	uiScale.Scale = math.clamp(math.min(vp.X / 1280, vp.Y / 720), 0.58, 1.08)
end

local function ensureGui()
	if gui and gui.Parent then
		return
	end
	local pg = localPlayer:FindFirstChildOfClass("PlayerGui") or localPlayer:WaitForChild("PlayerGui", 10)
	if not pg then
		return
	end
	local old = pg:FindFirstChild(GUI_NAME)
	if old then
		old:Destroy()
	end

	local g = Instance.new("ScreenGui")
	g.Name = GUI_NAME
	g.ResetOnSpawn = false
	g.IgnoreGuiInset = true
	g.ScreenInsets = Enum.ScreenInsets.None
	g.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	g.DisplayOrder = 29
	g.Parent = pg
	gui = g

	local sc = Instance.new("UIScale")
	sc.Name = "ResponsiveScale"
	sc.Scale = 1
	sc.Parent = g
	uiScale = sc
	updateScale()
	g:GetPropertyChangedSignal("AbsoluteSize"):Connect(updateScale)

	-- Subtle cinematic letterbox bars (only visible during full cinematic camera)
	local tBar = Instance.new("Frame")
	tBar.Name = "LetterboxTop"
	tBar.Size = UDim2.new(1, 0, 0, 48)
	tBar.Position = UDim2.fromOffset(0, -52)
	tBar.BackgroundColor3 = Color3.new(0, 0, 0)
	tBar.BorderSizePixel = 0
	tBar.ZIndex = 4
	tBar.Parent = g
	topBar = tBar

	local bBar = Instance.new("Frame")
	bBar.Name = "LetterboxBot"
	bBar.AnchorPoint = Vector2.new(0, 1)
	bBar.Size = UDim2.new(1, 0, 0, 48)
	bBar.Position = UDim2.new(0, 0, 1, 52)
	bBar.BackgroundColor3 = Color3.new(0, 0, 0)
	bBar.BorderSizePixel = 0
	bBar.ZIndex = 4
	bBar.Parent = g
	botBar = bBar

	local flash = Instance.new("Frame")
	flash.Name = "ScreenPulse"
	flash.Size = UDim2.fromScale(1, 1)
	flash.BackgroundColor3 = Color3.new(1, 1, 1)
	flash.BackgroundTransparency = 1
	flash.BorderSizePixel = 0
	flash.Active = false
	flash.Interactable = false
	flash.ZIndex = 3
	flash.Parent = g
	flashOverlay = flash

	-- Wild Rescue Stud-style Skip Cinematic button
	local sBtn = Instance.new("TextButton")
	sBtn.Name = "SkipWorldEventCinematic"
	sBtn.AnchorPoint = Vector2.new(1, 1)
	sBtn.Position = UDim2.new(1, -24, 1, -62)
	sBtn.Size = UDim2.fromOffset(108, 36)
	sBtn.BackgroundColor3 = Color3.fromRGB(34, 42, 64)
	sBtn.Text = "Skip >>"
	sBtn.Font = Enum.Font.FredokaOne
	sBtn.TextSize = 16
	sBtn.TextColor3 = Color3.new(1, 1, 1)
	sBtn.Visible = false
	sBtn.ZIndex = 35
	sBtn.Parent = g
	Instance.new("UICorner", sBtn).CornerRadius = UDim.new(0, 10)
	local skipBorder = Instance.new("UIStroke")
	skipBorder.Thickness = 2.4
	skipBorder.Color = Color3.fromRGB(12, 14, 22)
	skipBorder.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	skipBorder.Parent = sBtn
	local skipTextStroke = Instance.new("UIStroke")
	skipTextStroke.Thickness = 1.8
	skipTextStroke.Color = Color3.fromRGB(12, 14, 22)
	skipTextStroke.Parent = sBtn
	skipBtn = sBtn

	sBtn.MouseButton1Click:Connect(function()
		if onSkipCallback then
			onSkipCallback()
		end
	end)

	-- Clean Box-Free Floating Cinematic Announcement Stack (matches Wild Rescue BiomeBanner / GlobalEventBanner)
	local wrap = Instance.new("Frame")
	wrap.Name = "EventTitleStack"
	wrap.AnchorPoint = Vector2.new(0.5, 1)
	wrap.Position = UDim2.new(0.5, 0, 1, -64)
	wrap.Size = UDim2.fromOffset(640, 142)
	wrap.BackgroundTransparency = 1
	wrap.Visible = false
	wrap.Active = false
	wrap.Interactable = false
	wrap.ZIndex = 20
	wrap.Parent = g
	bannerWrap = wrap

	local stackLayout = Instance.new("UIListLayout")
	stackLayout.FillDirection = Enum.FillDirection.Vertical
	stackLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	stackLayout.VerticalAlignment = Enum.VerticalAlignment.Bottom
	stackLayout.SortOrder = Enum.SortOrder.LayoutOrder
	stackLayout.Padding = UDim.new(0, 2)
	stackLayout.Parent = wrap

	local emblem = Instance.new("ImageLabel")
	emblem.Name = "EventEmblemIcon"
	emblem.LayoutOrder = 1
	emblem.Size = UDim2.fromOffset(52, 52)
	emblem.BackgroundTransparency = 1
	emblem.ScaleType = Enum.ScaleType.Fit
	emblem.Image = ""
	emblem.ZIndex = 22
	emblem.Parent = wrap
	local eSc = Instance.new("UIScale")
	eSc.Scale = 1
	eSc.Parent = emblem
	iconImg = emblem
	iconScale = eSc

	local titleLbl = Instance.new("TextLabel")
	titleLbl.Name = "TitleLabel"
	titleLbl.LayoutOrder = 2
	titleLbl.Size = UDim2.new(1, 0, 0, 44)
	titleLbl.BackgroundTransparency = 1
	titleLbl.Font = Enum.Font.FredokaOne
	titleLbl.TextScaled = true
	titleLbl.TextColor3 = Color3.new(1, 1, 1)
	titleLbl.Text = ""
	titleLbl.ZIndex = 22
	titleLbl.Parent = wrap
	local tc = Instance.new("UITextSizeConstraint")
	tc.MaxTextSize = 38
	tc.MinTextSize = 18
	tc.Parent = titleLbl
	local tSt = Instance.new("UIStroke")
	tSt.Thickness = 3.4
	tSt.Color = Color3.fromRGB(10, 12, 18)
	tSt.Parent = titleLbl
	local tGrad = Instance.new("UIGradient")
	tGrad.Rotation = 90
	tGrad.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(255, 80, 92))
	tGrad.Parent = titleLbl
	bannerTitle = titleLbl
	bannerTitleGrad = tGrad

	local subLbl = Instance.new("TextLabel")
	subLbl.Name = "SubtitleLabel"
	subLbl.LayoutOrder = 3
	subLbl.Size = UDim2.new(1, 0, 0, 22)
	subLbl.BackgroundTransparency = 1
	subLbl.Font = Enum.Font.GothamBold
	subLbl.TextSize = 15
	subLbl.TextColor3 = Color3.fromRGB(242, 246, 255)
	subLbl.Text = ""
	subLbl.ZIndex = 22
	subLbl.Parent = wrap
	local sSt = Instance.new("UIStroke")
	sSt.Thickness = 2.0
	sSt.Color = Color3.fromRGB(10, 12, 18)
	sSt.Parent = subLbl
	bannerSubtitle = subLbl

	local modLbl = Instance.new("TextLabel")
	modLbl.Name = "ModifierLabel"
	modLbl.LayoutOrder = 4
	modLbl.Size = UDim2.new(1, 0, 0, 20)
	modLbl.BackgroundTransparency = 1
	modLbl.Font = Enum.Font.FredokaOne
	modLbl.TextSize = 14
	modLbl.TextColor3 = Color3.fromRGB(255, 226, 98)
	modLbl.Text = ""
	modLbl.ZIndex = 22
	modLbl.Parent = wrap
	local mSt = Instance.new("UIStroke")
	mSt.Thickness = 1.8
	mSt.Color = Color3.fromRGB(10, 12, 18)
	mSt.Parent = modLbl
	bannerModifiers = modLbl

	-- Clean Outlined Ending Restoration Text (matches GlobalEventBanner style; zero box)
	local endLbl = Instance.new("TextLabel")
	endLbl.Name = "EventEndingText"
	endLbl.AnchorPoint = Vector2.new(0.5, 0)
	endLbl.Position = UDim2.new(0.5, 0, 0, 118)
	endLbl.Size = UDim2.fromOffset(620, 28)
	endLbl.BackgroundTransparency = 1
	endLbl.Font = Enum.Font.FredokaOne
	endLbl.TextSize = 18
	endLbl.TextColor3 = Color3.fromRGB(224, 240, 255)
	endLbl.Text = ""
	endLbl.Visible = false
	endLbl.Active = false
	endLbl.Interactable = false
	endLbl.ZIndex = 24
	endLbl.Parent = g
	local elSt = Instance.new("UIStroke")
	elSt.Thickness = 2.4
	elSt.Color = Color3.fromRGB(10, 12, 18)
	elSt.Parent = endLbl
	endingLabel = endLbl
	endingStroke = elSt
end

function EventAnnouncementController.SetCinematicBars(visible: boolean, allowSkip: boolean, onSkip: (() -> ())?)
	ensureGui()
	onSkipCallback = onSkip
	if skipBtn then
		skipBtn.Visible = visible and allowSkip
	end
	if topBar then
		TweenService:Create(topBar, TweenInfo.new(0.40, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {
			Position = if visible then UDim2.fromOffset(0, 0) else UDim2.fromOffset(0, -52),
		}):Play()
	end
	if botBar then
		TweenService:Create(botBar, TweenInfo.new(0.40, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {
			Position = if visible then UDim2.new(0, 0, 1, 0) else UDim2.new(0, 0, 1, 52),
		}):Play()
	end
end

function EventAnnouncementController.PulseOverlay(color: Color3, maxOpacity: number, fadeSec: number?)
	ensureGui()
	if not flashOverlay then
		return
	end
	local clampedOpacity = math.clamp(maxOpacity, 0, 0.50)
	flashOverlay.BackgroundColor3 = color
	flashOverlay.BackgroundTransparency = 1 - clampedOpacity
	TweenService:Create(flashOverlay, TweenInfo.new(fadeSec or 0.55, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		BackgroundTransparency = 1,
	}):Play()
end

function EventAnnouncementController.ShowAnnouncement(eventId: string, _endsAt: number, buffSummary: string, isFullCinematic: boolean)
	ensureGui()
	local cfg = EventConfiguration.Get(eventId)
	if not cfg or not bannerWrap or not bannerTitle or not bannerSubtitle or not bannerModifiers then
		return
	end

	bannerVisibleUntil = os.clock() + (if isFullCinematic then 3.2 else 3.8)
	if endingLabel then
		endingLabel.Visible = false
	end

	bannerTitle.Text = cfg.title
	bannerSubtitle.Text = cfg.subtitle
	bannerModifiers.Text = if buffSummary ~= "" then buffSummary else ""
	bannerModifiers.Visible = (buffSummary ~= "")

	if bannerTitleGrad then
		bannerTitleGrad.Color = ColorSequence.new(cfg.colors.titleTop, cfg.colors.accent)
	end
	if iconImg then
		local assetId = tostring(cfg.iconAssetId or "")
		iconImg.Image = assetId
		iconImg.Visible = (assetId ~= "")
	end

	if isFullCinematic then
		bannerWrap.AnchorPoint = Vector2.new(0.5, 1)
		bannerWrap.Position = UDim2.new(0.5, 0, 1, -46)
		bannerWrap.Visible = true
		TweenService:Create(bannerWrap, TweenInfo.new(0.42, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
			Position = UDim2.new(0.5, 0, 1, -64),
		}):Play()
	else
		-- Safe top-center below TopBar & HopOff badge so it never collides with Settings/Currency HUD
		bannerWrap.AnchorPoint = Vector2.new(0.5, 0)
		bannerWrap.Position = UDim2.new(0.5, 0, 0, 114)
		bannerWrap.Visible = true
		TweenService:Create(bannerWrap, TweenInfo.new(0.42, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
			Position = UDim2.new(0.5, 0, 0, 130),
		}):Play()
	end
end

function EventAnnouncementController.ShowCompact(_eventId: string, _endsAt: number, _buffSummary: string)
	-- Active event emblem & live countdown already live cleanly in ActiveEventBuffsHUD (bottom-right),
	-- so hide the big cinematic title smoothly without cluttering top-center HUD.
	if bannerWrap then
		bannerWrap.Visible = false
	end
end

function EventAnnouncementController.ShowEndingNotice(eventId: string)
	ensureGui()
	local cfg = EventConfiguration.Get(eventId)
	if bannerWrap then
		bannerWrap.Visible = false
	end
	EventAnnouncementController.SetCinematicBars(false, false, nil)
	if not endingLabel then
		return
	end

	endingLabel.Text = if cfg then cfg.endingMessage else "Sanctuary skies restored."
	endingLabel.TextColor3 = if cfg then cfg.colors.titleTop else Color3.fromRGB(224, 240, 255)
	if endingStroke then
		endingStroke.Transparency = 0
	end
	endingLabel.TextTransparency = 0
	endingVisibleUntil = os.clock() + 2.6
	endingLabel.Position = UDim2.new(0.5, 0, 0, 102)
	endingLabel.Visible = true
	TweenService:Create(endingLabel, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Position = UDim2.new(0.5, 0, 0, 118),
	}):Play()
end

function EventAnnouncementController.HideAll()
	onSkipCallback = nil
	if skipBtn then skipBtn.Visible = false end
	if bannerWrap then bannerWrap.Visible = false end
	if endingLabel then endingLabel.Visible = false end
	EventAnnouncementController.SetCinematicBars(false, false, nil)
end

function EventAnnouncementController.Update(dt: number)
	animClock += dt
	local nowClk = os.clock()

	if bannerWrap and bannerWrap.Visible then
		if iconScale then
			iconScale.Scale = 1 + 0.06 * math.sin(animClock * 4.2)
		end
		if nowClk >= bannerVisibleUntil then
			bannerWrap.Visible = false
		end
	end

	if endingLabel and endingLabel.Visible and nowClk >= endingVisibleUntil then
		endingLabel.Visible = false
	end
end

return EventAnnouncementController
