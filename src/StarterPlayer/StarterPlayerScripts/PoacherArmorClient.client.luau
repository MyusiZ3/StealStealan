--!strict
-- PoacherArmorClient.client.luau
-- 1) Plays a crisp multi-layered Impact Shield Block VFX ONLY when a Poacher hits the player (PoacherArmorHitSeq)
-- 2) Mounts a compact Armor Shield icon + charge count (e.g. 3/3) + 5:00 recharge countdown
--    directly to the LEFT of the Lucky Cages progress bars inside MainGameHUD.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local localPlayer = Players.LocalPlayer
local playerGui = localPlayer:WaitForChild("PlayerGui")

local ARMOR_ICON_ASSET = "rbxassetid://126689916406034"
local SHIELD_PARRY_SFX = "rbxassetid://9126072453"

local playerConns: { [Player]: { RBXScriptConnection } } = {}

local function isVFXDisabled(): boolean
	local ov = localPlayer:GetAttribute("LocalOverride_disableVFX")
	if type(ov) == "boolean" then
		return ov
	end
	return localPlayer:GetAttribute("Setting_disableVFX") == true
end

local function playShieldHitVFX(p: Player)
	if isVFXDisabled() then
		return
	end
	local char = p.Character
	local root = if char then char:FindFirstChild("HumanoidRootPart") else nil
	if not root or not root:IsA("BasePart") then
		return
	end

	-- Crisp parry sound for local player
	if p == localPlayer then
		local s = Instance.new("Sound")
		s.SoundId = SHIELD_PARRY_SFX
		s.Volume = 0.65
		s.PlaybackSpeed = 1.25
		s.Parent = SoundService
		s:Play()
		task.delay(1.5, function()
			if s.Parent then
				s:Destroy()
			end
		end)
	end

	-- 1. Brief Impact Energy Dome welded to player (appears ONLY on Poacher hit, fades in 0.55s)
	local dome = Instance.new("Part")
	dome.Name = "PoacherShieldImpactDome"
	dome.Shape = Enum.PartType.Ball
	dome.Size = Vector3.new(5.8, 5.8, 5.8)
	dome.CFrame = root.CFrame
	dome.Material = Enum.Material.ForceField
	dome.Color = Color3.fromRGB(72, 224, 255)
	dome.Transparency = 0.12
	dome.Anchored = false
	dome.CanCollide = false
	dome.CanQuery = false
	dome.CanTouch = false
	dome.Massless = true
	dome.CastShadow = false
	dome.Parent = char

	local weld = Instance.new("WeldConstraint")
	weld.Part0 = root
	weld.Part1 = dome
	weld.Parent = dome

	-- Spark burst on the dome
	local sparks = Instance.new("ParticleEmitter")
	sparks.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 240, 148)),
		ColorSequenceKeypoint.new(0.5, Color3.fromRGB(72, 224, 255)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(36, 128, 255)),
	})
	sparks.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.36),
		NumberSequenceKeypoint.new(0.5, 0.22),
		NumberSequenceKeypoint.new(1, 0),
	})
	sparks.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(1, 1),
	})
	sparks.Lifetime = NumberRange.new(0.32, 0.58)
	sparks.Speed = NumberRange.new(12, 24)
	sparks.SpreadAngle = Vector2.new(180, 180)
	sparks.LightEmission = 1
	sparks.Drag = 4
	sparks.Rate = 0
	sparks.Parent = dome
	sparks:Emit(24)

	local domeTw = TweenService:Create(
		dome,
		TweenInfo.new(0.52, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Size = Vector3.new(7.6, 7.6, 7.6), Transparency = 1, Color = Color3.fromRGB(255, 214, 96) }
	)
	domeTw.Completed:Connect(function()
		task.delay(0.35, function()
			if dome.Parent then
				dome:Destroy()
			end
		end)
	end)
	domeTw:Play()

	-- 2. Two crossed expanding Neon shockwave rings
	local baseCF = root.CFrame
	for i, tiltDeg in ipairs({ 26, -26 }) do
		local ring = Instance.new("Part")
		ring.Name = "PoacherShieldRing_" .. tostring(i)
		ring.Shape = Enum.PartType.Cylinder
		ring.Size = Vector3.new(0.18, 3.6, 3.6)
		ring.CFrame = baseCF * CFrame.Angles(math.rad(tiltDeg), 0, math.rad(90))
		ring.Material = Enum.Material.Neon
		ring.Color = if i == 1 then Color3.fromRGB(88, 232, 255) else Color3.fromRGB(255, 218, 92)
		ring.Transparency = 0.15
		ring.Anchored = true
		ring.CanCollide = false
		ring.CanQuery = false
		ring.CanTouch = false
		ring.CastShadow = false
		ring.Parent = Workspace

		local ringTw = TweenService:Create(
			ring,
			TweenInfo.new(0.40, Enum.EasingStyle.Quart, Enum.EasingDirection.Out),
			{ Size = Vector3.new(0.06, 11.8, 11.8), Transparency = 1 }
		)
		ringTw.Completed:Connect(function()
			if ring.Parent then
				ring:Destroy()
			end
		end)
		ringTw:Play()
	end
end

local function trackPlayer(p: Player)
	if playerConns[p] then
		return
	end
	local conns: { RBXScriptConnection } = {}
	playerConns[p] = conns

	table.insert(conns, p:GetAttributeChangedSignal("PoacherArmorHitSeq"):Connect(function()
		playShieldHitVFX(p)
	end))
end

local function untrackPlayer(p: Player)
	local conns = playerConns[p]
	if conns then
		for _, c in ipairs(conns) do
			c:Disconnect()
		end
		playerConns[p] = nil
	end
end

for _, p in ipairs(Players:GetPlayers()) do
	trackPlayer(p)
end
Players.PlayerAdded:Connect(trackPlayer)
Players.PlayerRemoving:Connect(untrackPlayer)

-- =========================================================================
-- COMPACT ARMOR SHIELD ICON BADGE (LEFT OF LUCKY CAGES PROGRESS BARS)
-- =========================================================================
local oldFallbackGui = playerGui:FindFirstChild("PoacherArmorHudGui")
if oldFallbackGui then
	oldFallbackGui:Destroy()
end

local card = Instance.new("Frame")
card.Name = "ArmorShieldLuckBadge"
card.AnchorPoint = Vector2.new(1, 1)
card.Position = UDim2.new(0, -8, 1, 0)
card.Size = UDim2.fromOffset(54, 54)
card.BackgroundTransparency = 1
card.BorderSizePixel = 0
card.Visible = false

local iconImg = Instance.new("ImageLabel")
iconImg.Name = "ArmorIcon"
iconImg.AnchorPoint = Vector2.new(0.5, 0)
iconImg.Position = UDim2.new(0.5, 0, 0, -2)
iconImg.Size = UDim2.fromOffset(40, 40)
iconImg.BackgroundTransparency = 1
iconImg.Image = ARMOR_ICON_ASSET
iconImg.ScaleType = Enum.ScaleType.Fit
iconImg.Parent = card

local countBadge = Instance.new("TextLabel")
countBadge.Name = "ChargeCount"
countBadge.AnchorPoint = Vector2.new(1, 0)
countBadge.Position = UDim2.new(1, -2, 0, 1)
countBadge.Size = UDim2.fromOffset(26, 15)
countBadge.BackgroundTransparency = 1
countBadge.Font = Enum.Font.FredokaOne
countBadge.TextSize = 12
countBadge.TextColor3 = Color3.fromRGB(232, 248, 255)
countBadge.TextXAlignment = Enum.TextXAlignment.Right
countBadge.Text = "3/3"
countBadge.ZIndex = 3
countBadge.Parent = card

local countStroke = Instance.new("UIStroke")
countStroke.Thickness = 1.8
countStroke.Color = Color3.fromRGB(8, 12, 20)
countStroke.Parent = countBadge

local timerLbl = Instance.new("TextLabel")
timerLbl.Name = "CooldownTimer"
timerLbl.AnchorPoint = Vector2.new(0.5, 1)
timerLbl.Position = UDim2.new(0.5, 0, 1, -5)
timerLbl.Size = UDim2.new(1, -4, 0, 14)
timerLbl.BackgroundTransparency = 1
timerLbl.Font = Enum.Font.FredokaOne
timerLbl.TextSize = 11
timerLbl.TextColor3 = Color3.fromRGB(165, 243, 252)
timerLbl.Text = "READY"
timerLbl.ZIndex = 3
timerLbl.Parent = card

local timerStroke = Instance.new("UIStroke")
timerStroke.Thickness = 1.6
timerStroke.Color = Color3.fromRGB(8, 12, 20)
timerStroke.Parent = timerLbl

local barTrack = Instance.new("Frame")
barTrack.Name = "RechargeTrack"
barTrack.AnchorPoint = Vector2.new(0.5, 1)
barTrack.Position = UDim2.new(0.5, 0, 1, -2)
barTrack.Size = UDim2.new(1, -10, 0, 3)
barTrack.BackgroundColor3 = Color3.fromRGB(36, 46, 68)
barTrack.BorderSizePixel = 0
barTrack.Parent = card
local trackCorner = Instance.new("UICorner")
trackCorner.CornerRadius = UDim.new(1, 0)
trackCorner.Parent = barTrack

local barFill = Instance.new("Frame")
barFill.Name = "RechargeFill"
barFill.Size = UDim2.fromScale(1, 1)
barFill.BackgroundColor3 = Color3.fromRGB(56, 189, 248)
barFill.BorderSizePixel = 0
barFill.Parent = barTrack
local fillCorner = Instance.new("UICorner")
fillCorner.CornerRadius = UDim.new(1, 0)
fillCorner.Parent = barFill

local function tryMountNextToLuckBar(): boolean
	local mainHud = playerGui:FindFirstChild("MainGameHUD") or playerGui:FindFirstChild("MainHUD")
	local luckyWidget = if mainHud
		then mainHud:FindFirstChild("LuckyCagesWidget", true)
		else playerGui:FindFirstChild("LuckyCagesWidget", true)
	if luckyWidget and luckyWidget:IsA("GuiObject") then
		local existing = luckyWidget:FindFirstChild("ArmorShieldLuckBadge")
		if existing and existing ~= card then
			existing:Destroy()
		end
		if card.Parent ~= luckyWidget then
			card.Parent = luckyWidget
		end
		return true
	end
	return false
end

local function formatMMSS(secTotal: number): string
	local s = math.max(0, math.ceil(secTotal))
	local m = math.floor(s / 60)
	local r = s % 60
	return string.format("%d:%02d", m, r)
end

tryMountNextToLuckBar()

local hudAccum = 0
RunService.Heartbeat:Connect(function(dt: number)
	hudAccum += dt
	if hudAccum < 0.15 then
		return
	end
	hudAccum = 0

	if not card.Parent or not card:IsDescendantOf(playerGui) then
		if not tryMountNextToLuckBar() then
			return
		end
	end

	local ownsPass = (localPlayer:GetAttribute("OwnsStealthCloak") == true)
	local maxHits = tonumber(localPlayer:GetAttribute("ArmorShieldMax")) or 0
	local curHits = tonumber(localPlayer:GetAttribute("ArmorShields")) or 0
	local cdUntil = tonumber(localPlayer:GetAttribute("PoacherArmorCdUntil")) or 0
	local cdDur = math.max(1, tonumber(localPlayer:GetAttribute("PoacherArmorCdDuration")) or 300)

	if not ownsPass or maxHits <= 0 then
		card.Visible = false
		return
	end

	card.Visible = true
	countBadge.Text = string.format("%d/%d", curHits, maxHits)

	local nowSrv = Workspace:GetServerTimeNow()
	local rem = math.max(0, cdUntil - nowSrv)

	if curHits < maxHits and rem > 0 then
		local frac = math.clamp(1 - (rem / cdDur), 0, 1)
		timerLbl.Text = formatMMSS(rem)
		barFill.Size = UDim2.fromScale(frac, 1)
		if curHits <= 0 then
			iconImg.ImageTransparency = 0.42
			countBadge.TextColor3 = Color3.fromRGB(253, 224, 71)
			timerLbl.TextColor3 = Color3.fromRGB(253, 224, 71)
			barFill.BackgroundColor3 = Color3.fromRGB(245, 158, 11)
		else
			iconImg.ImageTransparency = 0
			countBadge.TextColor3 = Color3.fromRGB(224, 248, 255)
			timerLbl.TextColor3 = Color3.fromRGB(253, 224, 71)
			barFill.BackgroundColor3 = Color3.fromRGB(245, 158, 11)
		end
	else
		iconImg.ImageTransparency = 0
		countBadge.TextColor3 = Color3.fromRGB(224, 248, 255)
		timerLbl.Text = "READY"
		timerLbl.TextColor3 = Color3.fromRGB(134, 239, 172)
		barFill.BackgroundColor3 = Color3.fromRGB(56, 189, 248)
		barFill.Size = UDim2.fromScale(1, 1)
	end
end)
