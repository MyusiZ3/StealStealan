--!strict
-- PoacherArmorClient.client.luau
-- 1) Renders lightweight 3D energy shield VFX around any player whose PoacherArmorActive == true
-- 2) Plays shield-absorb burst when PoacherArmorHitSeq increments
-- 3) Mounts a compact Armor Shield icon + charge count (e.g. 3/3) + 5:00 recharge countdown
--    directly to the LEFT of the Lucky Cages progress bars so it takes zero extra HUD space.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local localPlayer = Players.LocalPlayer
local playerGui = localPlayer:WaitForChild("PlayerGui")

local ARMOR_ICON_ASSET = "rbxassetid://126689916406034"

type ShieldRig = {
	player: Player,
	char: Model,
	root: BasePart,
	bubble: Part,
	ring: Part,
	ringMotor: Motor6D,
}

local shieldRigs: { [Player]: ShieldRig } = {}
local playerConns: { [Player]: { RBXScriptConnection } } = {}

local function isVFXDisabled(): boolean
	local ov = localPlayer:GetAttribute("LocalOverride_disableVFX")
	if type(ov) == "boolean" then
		return ov
	end
	return localPlayer:GetAttribute("Setting_disableVFX") == true
end

local function clearShieldVFX(p: Player)
	local rig = shieldRigs[p]
	if rig then
		if rig.bubble.Parent then
			rig.bubble:Destroy()
		end
		if rig.ring.Parent then
			rig.ring:Destroy()
		end
		if rig.ringMotor.Parent then
			rig.ringMotor:Destroy()
		end
		shieldRigs[p] = nil
	end
end

local function playShieldHitBurst(p: Player)
	if isVFXDisabled() then
		return
	end
	local char = p.Character
	local root = if char then char:FindFirstChild("HumanoidRootPart") else nil
	if not root or not root:IsA("BasePart") then
		return
	end
	local burst = Instance.new("Part")
	burst.Name = "PoacherShieldBurst"
	burst.Shape = Enum.PartType.Ball
	burst.Size = Vector3.new(6.2, 6.2, 6.2)
	burst.CFrame = root.CFrame
	burst.Material = Enum.Material.ForceField
	burst.Color = Color3.fromRGB(96, 232, 255)
	burst.Transparency = 0.15
	burst.Anchored = true
	burst.CanCollide = false
	burst.CanQuery = false
	burst.CanTouch = false
	burst.CastShadow = false
	burst.Parent = Workspace

	local tw = TweenService:Create(
		burst,
		TweenInfo.new(0.32, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Size = Vector3.new(10.0, 10.0, 10.0), Transparency = 1 }
	)
	tw.Completed:Connect(function()
		if burst.Parent then
			burst:Destroy()
		end
	end)
	tw:Play()
end

local function syncShieldVFX(p: Player)
	local active = (p:GetAttribute("PoacherArmorActive") == true)
	local char = p.Character
	local root = if char then char:FindFirstChild("HumanoidRootPart") else nil
	if not active or isVFXDisabled() or not char or not root or not root:IsA("BasePart") then
		clearShieldVFX(p)
		return
	end

	local existing = shieldRigs[p]
	if existing and existing.char == char and existing.root == root and existing.bubble.Parent and existing.ring.Parent then
		return
	end
	clearShieldVFX(p)

	local bubble = Instance.new("Part")
	bubble.Name = "PoacherArmorShieldBubble"
	bubble.Shape = Enum.PartType.Ball
	bubble.Size = Vector3.new(6.2, 6.2, 6.2)
	bubble.Material = Enum.Material.ForceField
	bubble.Color = Color3.fromRGB(64, 218, 255)
	bubble.Transparency = 0.50
	bubble.Anchored = false
	bubble.CanCollide = false
	bubble.CanQuery = false
	bubble.CanTouch = false
	bubble.Massless = true
	bubble.CastShadow = false
	bubble.CFrame = root.CFrame
	bubble.Parent = char

	local weld = Instance.new("WeldConstraint")
	weld.Part0 = root
	weld.Part1 = bubble
	weld.Parent = bubble

	local ring = Instance.new("Part")
	ring.Name = "PoacherArmorShieldRing"
	ring.Shape = Enum.PartType.Cylinder
	ring.Size = Vector3.new(0.16, 6.5, 6.5)
	ring.Material = Enum.Material.Neon
	ring.Color = Color3.fromRGB(88, 230, 255)
	ring.Transparency = 0.58
	ring.Anchored = false
	ring.CanCollide = false
	ring.CanQuery = false
	ring.CanTouch = false
	ring.Massless = true
	ring.CastShadow = false
	ring.CFrame = root.CFrame * CFrame.Angles(0, 0, math.rad(90))
	ring.Parent = char

	local motor = Instance.new("Motor6D")
	motor.Name = "PoacherArmorRingMotor"
	motor.Part0 = root
	motor.Part1 = ring
	motor.C0 = CFrame.new(0, -0.15, 0) * CFrame.Angles(0, 0, math.rad(90))
	motor.C1 = CFrame.identity
	motor.Parent = root

	shieldRigs[p] = {
		player = p,
		char = char,
		root = root,
		bubble = bubble,
		ring = ring,
		ringMotor = motor,
	}
end

local function trackPlayer(p: Player)
	if playerConns[p] then
		return
	end
	local conns: { RBXScriptConnection } = {}
	playerConns[p] = conns

	table.insert(conns, p.CharacterAdded:Connect(function()
		task.defer(function()
			task.wait(0.15)
			if p.Parent then
				syncShieldVFX(p)
			end
		end)
	end))
	table.insert(conns, p.CharacterRemoving:Connect(function()
		clearShieldVFX(p)
	end))
	table.insert(conns, p:GetAttributeChangedSignal("PoacherArmorActive"):Connect(function()
		syncShieldVFX(p)
	end))
	table.insert(conns, p:GetAttributeChangedSignal("PoacherArmorHitSeq"):Connect(function()
		playShieldHitBurst(p)
	end))

	syncShieldVFX(p)
end

local function untrackPlayer(p: Player)
	clearShieldVFX(p)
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

localPlayer:GetAttributeChangedSignal("Setting_disableVFX"):Connect(function()
	for _, p in ipairs(Players:GetPlayers()) do
		syncShieldVFX(p)
	end
end)
localPlayer:GetAttributeChangedSignal("LocalOverride_disableVFX"):Connect(function()
	for _, p in ipairs(Players:GetPlayers()) do
		syncShieldVFX(p)
	end
end)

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
card.Size = UDim2.fromOffset(54, 52)
card.BackgroundColor3 = Color3.fromRGB(18, 22, 32)
card.BackgroundTransparency = 0.08
card.Visible = false

local cardCorner = Instance.new("UICorner")
cardCorner.CornerRadius = UDim.new(0, 9)
cardCorner.Parent = card

local cardStroke = Instance.new("UIStroke")
cardStroke.Thickness = 2
cardStroke.Color = Color3.fromRGB(56, 189, 248)
cardStroke.Transparency = 0.05
cardStroke.Parent = card

local iconImg = Instance.new("ImageLabel")
iconImg.Name = "ArmorIcon"
iconImg.AnchorPoint = Vector2.new(0.5, 0)
iconImg.Position = UDim2.new(0.5, 0, 0, 2)
iconImg.Size = UDim2.fromOffset(34, 34)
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
	local mainHud = playerGui:FindFirstChild("MainHUD")
	local luckyWidget = if mainHud then mainHud:FindFirstChild("LuckyCagesWidget", true) else nil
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
	local now = os.clock()
	for p, rig in pairs(shieldRigs) do
		if not p.Parent or not rig.bubble.Parent or not rig.ring.Parent or not rig.ringMotor.Parent then
			clearShieldVFX(p)
		else
			local bob = math.sin(now * 2.6) * 0.25
			rig.ringMotor.Transform = CFrame.Angles(now * 1.4, 0, 0) * CFrame.new(bob, 0, 0)
			rig.bubble.Transparency = 0.48 + math.sin(now * 3.0) * 0.06
		end
	end

	hudAccum += dt
	if hudAccum < 0.15 then
		return
	end
	hudAccum = 0

	if not card.Parent then
		if not tryMountNextToLuckBar() then
			return
		end
	end

	local maxHits = tonumber(localPlayer:GetAttribute("ArmorShieldMax")) or 0
	local curHits = tonumber(localPlayer:GetAttribute("ArmorShields")) or 0
	local cdUntil = tonumber(localPlayer:GetAttribute("PoacherArmorCdUntil")) or 0
	local cdDur = math.max(1, tonumber(localPlayer:GetAttribute("PoacherArmorCdDuration")) or 300)

	if maxHits <= 0 then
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
			cardStroke.Color = Color3.fromRGB(245, 158, 11)
			barFill.BackgroundColor3 = Color3.fromRGB(245, 158, 11)
		else
			iconImg.ImageTransparency = 0
			countBadge.TextColor3 = Color3.fromRGB(224, 248, 255)
			timerLbl.TextColor3 = Color3.fromRGB(253, 224, 71)
			cardStroke.Color = Color3.fromRGB(56, 189, 248)
			barFill.BackgroundColor3 = Color3.fromRGB(245, 158, 11)
		end
	else
		iconImg.ImageTransparency = 0
		countBadge.TextColor3 = Color3.fromRGB(224, 248, 255)
		timerLbl.Text = "READY"
		timerLbl.TextColor3 = Color3.fromRGB(134, 239, 172)
		cardStroke.Color = Color3.fromRGB(56, 189, 248)
		barFill.BackgroundColor3 = Color3.fromRGB(56, 189, 248)
		barFill.Size = UDim2.fromScale(1, 1)
	end
end)
