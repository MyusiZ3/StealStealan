--!strict
-- LeaderboardClient.client.luau
-- Renders up to 100 entries on each of the 3 3D Hub Leaderboards (Top Money/s, Top Speed, Top Playtime)
-- with avatar thumbnails, rank badges, formatted values, StreamingEnabled re-render recovery, and 10-minute refresh countdown.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local FormatUtil = require(ReplicatedStorage.Modules.FormatUtil)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local localPlayer = Players.LocalPlayer
local playerGui = localPlayer:WaitForChild("PlayerGui")

local boardGuiFolder = playerGui:FindFirstChild("LeaderboardBoardsGui") :: Folder?
if not boardGuiFolder then
	local f = Instance.new("Folder")
	f.Name = "LeaderboardBoardsGui"
	f.Parent = playerGui
	boardGuiFolder = f
end

local currentPayload: any = nil
local nextRefreshAt = math.floor(Workspace:GetServerTimeNow()) + 600
local renderedScrollByBoard: { [string]: ScrollingFrame } = {}
local boardGuisByName: { [string]: SurfaceGui } = {}
local renderedPayloadSeq = 0
local payloadSeq = 0

local function formatPlaytime(seconds: number): string
	local s = math.max(0, math.floor(seconds))
	local days = math.floor(s / 86400)
	local hours = math.floor((s % 86400) / 3600)
	local mins = math.floor((s % 3600) / 60)
	if days > 0 then
		return string.format("%dd %dh", days, hours)
	elseif hours > 0 then
		return string.format("%dh %dm", hours, mins)
	else
		return string.format("%dm %ds", mins, s % 60)
	end
end

local function makeStroke(inst: Instance, thickness: number, color: Color3?)
	local st = Instance.new("UIStroke")
	st.Thickness = thickness
	st.Color = color or Color3.fromRGB(12, 14, 18)
	st.Parent = inst
end

local function configureInteractiveSurfaceGui(gui: SurfaceGui, screenPart: BasePart, boardName: string): ScrollingFrame?
	screenPart.CanQuery = true
	gui.Name = "BoardGui_" .. boardName
	gui.Adornee = screenPart
	gui.Active = true
	gui.ResetOnSpawn = false
	gui.MaxDistance = 65
	if gui.Parent ~= boardGuiFolder then
		-- Destroy any older clone when StreamingEnabled / rebuild recreates DisplaySurface.BoardGui
		local existing = boardGuisByName[boardName]
		if existing and existing ~= gui then
			existing:Destroy()
		end
		gui.Parent = boardGuiFolder
	end
	boardGuisByName[boardName] = gui

	local scroll = gui:FindFirstChild("ScrollList", true)
	if not scroll or not scroll:IsA("ScrollingFrame") then
		return nil
	end
	scroll.Active = true
	scroll.ScrollingEnabled = true
	scroll.ScrollingDirection = Enum.ScrollingDirection.Y
	scroll.VerticalScrollBarInset = Enum.ScrollBarInset.ScrollBar
	scroll.ElasticBehavior = Enum.ElasticBehavior.WhenScrollable
	scroll.ScrollBarThickness = 14
	scroll.ClipsDescendants = true
	return scroll
end

local function resolveBoardGui(wall: Instance?, boardName: string): (SurfaceGui?, ScrollingFrame?)
	local boardModel = if wall then wall:FindFirstChild(boardName) else nil
	local screenPart = if boardModel then boardModel:FindFirstChild("DisplaySurface") else nil
	if not screenPart or not screenPart:IsA("BasePart") then
		local tracked = boardGuisByName[boardName]
		if tracked then
			tracked.Adornee = nil
		end
		return tracked, nil
	end

	local worldGui = screenPart:FindFirstChild("BoardGui")
	if worldGui and worldGui:IsA("SurfaceGui") then
		local scroll = configureInteractiveSurfaceGui(worldGui, screenPart, boardName)
		return worldGui, scroll
	end

	local tracked = boardGuisByName[boardName]
	if tracked and tracked.Parent then
		local scroll = configureInteractiveSurfaceGui(tracked, screenPart, boardName)
		return tracked, scroll
	end
	return nil, nil
end

local function populateBoard(boardName: string, entries: { any }, iconStr: string, accentColor: Color3, formatFn: (number) -> string)
	local gw = Workspace:FindFirstChild("GameWorld")
	local hub = if gw then gw:FindFirstChild("SanctuaryHub") else nil
	local wall = if hub then hub:FindFirstChild("LeaderboardWall") else nil
	local _, scroll = resolveBoardGui(wall, boardName)
	if not scroll then
		renderedScrollByBoard[boardName] = nil
		return
	end
	renderedScrollByBoard[boardName] = scroll
	local prevCanvasY = scroll.CanvasPosition.Y

	for _, ch in ipairs(scroll:GetChildren()) do
		if not ch:IsA("UIListLayout") and not ch:IsA("UIPadding") then
			ch:Destroy()
		end
	end

	local count = math.min(100, #entries)
	local totalHeight = 14
	for i = 1, count do
		local entry = entries[i]
		local isTop3 = (i <= 3)
		local rowH = if isTop3 then 62 else 54
		totalHeight += rowH + (if i > 1 then 8 else 0)
		local row = Instance.new("Frame")
		row.Name = "Row_" .. tostring(i)
		row.LayoutOrder = i
		row.Active = false
		row.Size = UDim2.new(1, -8, 0, rowH)
		row.BackgroundColor3 = if isTop3
			then Color3.fromRGB(255, 248, 234)
			elseif i % 2 == 1 then Color3.fromRGB(246, 232, 206)
			else Color3.fromRGB(236, 218, 188)
		row.BackgroundTransparency = 0.04
		row.Parent = scroll

		local rc = Instance.new("UICorner")
		rc.CornerRadius = UDim.new(0, 10)
		rc.Parent = row
		makeStroke(
			row,
			if isTop3 then 2.8 else 1.5,
			if i == 1 then Color3.fromRGB(244, 186, 42)
				elseif i == 2 then Color3.fromRGB(172, 186, 206)
				elseif i == 3 then Color3.fromRGB(214, 126, 62)
				else Color3.fromRGB(212, 186, 146)
		)

		-- Rank Badge: Gold/Silver/Bronze Crown Pill for 1-3, crisp bold number for 4-100
		if isTop3 then
			local rankPill = Instance.new("Frame")
			rankPill.Name = "RankPill"
			rankPill.Size = UDim2.fromOffset(48, 44)
			rankPill.Position = UDim2.fromOffset(8, 9)
			rankPill.BackgroundColor3 = Color3.new(1, 1, 1)
			rankPill.Parent = row
			local rpc = Instance.new("UICorner")
			rpc.CornerRadius = UDim.new(0, 9)
			rpc.Parent = rankPill
			makeStroke(rankPill, 2.2, Color3.fromRGB(72, 46, 24))

			local rpg = Instance.new("UIGradient")
			rpg.Rotation = 90
			if i == 1 then
				rpg.Color = ColorSequence.new(Color3.fromRGB(255, 228, 78), Color3.fromRGB(228, 152, 22))
			elseif i == 2 then
				rpg.Color = ColorSequence.new(Color3.fromRGB(238, 244, 252), Color3.fromRGB(164, 178, 198))
			else
				rpg.Color = ColorSequence.new(Color3.fromRGB(248, 168, 98), Color3.fromRGB(186, 94, 34))
			end
			rpg.Parent = rankPill

			local rankLbl = Instance.new("TextLabel")
			rankLbl.Size = UDim2.fromScale(0.92, 0.88)
			rankLbl.Position = UDim2.fromScale(0.04, 0.06)
			rankLbl.BackgroundTransparency = 1
			rankLbl.Text = "#" .. tostring(i)
			rankLbl.TextColor3 = Color3.new(1, 1, 1)
			rankLbl.Font = Enum.Font.FredokaOne
			rankLbl.TextScaled = true
			rankLbl.Parent = rankPill
			makeStroke(rankLbl, 2.0, Color3.fromRGB(48, 28, 14))
		else
			local rankLbl = Instance.new("TextLabel")
			rankLbl.Size = UDim2.fromOffset(44, 34)
			rankLbl.Position = UDim2.fromOffset(8, 10)
			rankLbl.BackgroundTransparency = 1
			rankLbl.Text = tostring(i)
			rankLbl.TextColor3 = Color3.fromRGB(92, 54, 26)
			rankLbl.Font = Enum.Font.FredokaOne
			rankLbl.TextScaled = true
			rankLbl.Parent = row
			local rtsc = Instance.new("UITextSizeConstraint")
			rtsc.MinTextSize = 14
			rtsc.MaxTextSize = 26
			rtsc.Parent = rankLbl
		end

		-- Player Avatar Headshot
		local avSz = if isTop3 then 44 else 38
		local avatar = Instance.new("ImageLabel")
		avatar.Size = UDim2.fromOffset(avSz, avSz)
		avatar.Position = UDim2.fromOffset(if isTop3 then 64 else 58, if isTop3 then 9 else 8)
		avatar.BackgroundColor3 = Color3.fromRGB(218, 196, 164)
		avatar.Image = string.format("rbxthumb://type=AvatarHeadShot&id=%d&w=100&h=100", tonumber(entry.userId) or 1)
		avatar.Parent = row
		local ac = Instance.new("UICorner")
		ac.CornerRadius = UDim.new(0, 8)
		ac.Parent = avatar
		makeStroke(avatar, 1.8, Color3.fromRGB(118, 78, 44))

		local leftX = if isTop3 then 116 else 104
		-- Player Username (Left-Middle, High-Contrast Dark Brown on Cream)
		local nameLbl = Instance.new("TextLabel")
		nameLbl.Size = UDim2.new(0.48, -leftX * 0.45, 1, -10)
		nameLbl.Position = UDim2.fromOffset(leftX, 5)
		nameLbl.BackgroundTransparency = 1
		nameLbl.Text = "@" .. tostring(entry.username or "Ranger")
		nameLbl.TextColor3 = Color3.fromRGB(64, 36, 18)
		nameLbl.Font = Enum.Font.FredokaOne
		nameLbl.TextScaled = true
		nameLbl.TextTruncate = Enum.TextTruncate.AtEnd
		nameLbl.TextXAlignment = Enum.TextXAlignment.Left
		nameLbl.Parent = row
		local ntsc = Instance.new("UITextSizeConstraint")
		ntsc.MinTextSize = 13
		ntsc.MaxTextSize = if isTop3 then 24 else 21
		ntsc.Parent = nameLbl

		-- Ranked Stat Value (Right-Aligned, Rich Saturated Theme Color)
		local valLbl = Instance.new("TextLabel")
		valLbl.Size = UDim2.new(0.48, -14, 1, -10)
		valLbl.Position = UDim2.new(0.52, 0, 0, 5)
		valLbl.BackgroundTransparency = 1
		valLbl.Text = iconStr .. " " .. formatFn(tonumber(entry.value) or 0)
		valLbl.TextColor3 = accentColor
		valLbl.Font = Enum.Font.FredokaOne
		valLbl.TextScaled = true
		valLbl.TextXAlignment = Enum.TextXAlignment.Right
		valLbl.Parent = row
		local vtsc = Instance.new("UITextSizeConstraint")
		vtsc.MinTextSize = 14
		vtsc.MaxTextSize = if isTop3 then 26 else 22
		vtsc.Parent = valLbl
		makeStroke(valLbl, 1.4, Color3.fromRGB(40, 24, 12))
	end

	scroll.AutomaticCanvasSize = Enum.AutomaticSize.None
	scroll.CanvasSize = UDim2.fromOffset(0, totalHeight)
	local maxScrollY = math.max(0, totalHeight - scroll.AbsoluteWindowSize.Y)
	scroll.CanvasPosition = Vector2.new(0, math.clamp(prevCanvasY, 0, maxScrollY))
end

local function renderAllBoards()
	if type(currentPayload) ~= "table" then
		return
	end
	renderedPayloadSeq = payloadSeq
	populateBoard("TopMoneyBoard", currentPayload.moneyPerSec or {}, "", Color3.fromRGB(28, 162, 62), function(v)
		return "$" .. FormatUtil.Number(v) .. "/s"
	end)
	populateBoard("TopSpeedBoard", currentPayload.speed or {}, "", Color3.fromRGB(24, 118, 228), function(v)
		return FormatUtil.Number(v)
	end)
	populateBoard("TopPlaytimeBoard", currentPayload.playtime or {}, "", Color3.fromRGB(154, 42, 192), function(v)
		return formatPlaytime(v)
	end)
end

Remotes.Get("LeaderboardSync").OnClientEvent:Connect(function(payload)
	if type(payload) ~= "table" then
		return
	end
	currentPayload = payload
	payloadSeq += 1
	if type(payload.nextRefreshAt) == "number" then
		nextRefreshAt = payload.nextRefreshAt
	end
	renderAllBoards()
end)

-- Update "Updates in: MM:SS" footer every second + recover boards after StreamingEnabled stream-in
local accum = 0
RunService.Heartbeat:Connect(function(dt: number)
	accum += dt
	if accum < 1.0 then return end
	accum = 0

	local gw = Workspace:FindFirstChild("GameWorld")
	local hub = if gw then gw:FindFirstChild("SanctuaryHub") else nil
	local wall = if hub then hub:FindFirstChild("LeaderboardWall") else nil
	if not wall then return end

	local needsRender = false
	local rem = math.max(0, nextRefreshAt - math.floor(Workspace:GetServerTimeNow()))
	local txt = string.format("Top 100 • Updates in %d:%02d", math.floor(rem / 60), rem % 60)
	for _, bName in ipairs({ "TopMoneyBoard", "TopSpeedBoard", "TopPlaytimeBoard" }) do
		local bg, scroll = resolveBoardGui(wall, bName)
		local board = wall:FindFirstChild(bName)
		local footerSurface = if board then board:FindFirstChild("FooterSurface") else nil
		local foot = if footerSurface then footerSurface:FindFirstChild("FooterLabel", true) else nil
		if not foot and bg then
			foot = bg:FindFirstChild("FooterLabel", true)
		end
		if foot and foot:IsA("TextLabel") then
			foot.Text = txt
		end
		if type(currentPayload) == "table" and scroll then
			if renderedScrollByBoard[bName] ~= scroll or renderedPayloadSeq ~= payloadSeq then
				needsRender = true
			end
		end
	end
	if needsRender then
		renderAllBoards()
	end
end)
