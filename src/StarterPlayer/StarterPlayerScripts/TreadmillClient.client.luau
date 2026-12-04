--!strict
-- TreadmillClient.client.luau
-- Snaps character onto TreadmillStandAnchor when entering Treadmill zone,
-- plays looped Running animation + speed sparks, and lets player hop off by pressing Space / Jump.

local Debris = game:GetService("Debris")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local SoundConfig = require(ReplicatedStorage.Config.SoundConfig)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local localPlayer = Players.LocalPlayer
local playerGui = localPlayer:WaitForChild("PlayerGui")

local onTreadmill = false
local treadmillEnteredAt = 0
local snapCFrame: CFrame? = nil
local activeRunTrack: AnimationTrack? = nil
local hopOffGui: ScreenGui? = nil
local boostBadge: TextLabel? = nil
local activeBubble: TextButton? = nil
local footSparkEmitter: ParticleEmitter? = nil
local windStreakEmitter: ParticleEmitter? = nil
local savedAutoRotate = true
local standingHipHeight = 2.0

-- Camera Zoom-Out & High-Speed Rush VFX State (triggered on SpeedBoostBubble click)
local boostRushActive = false
local localRushGraceUntil = 0
local savedBaseFOV: number? = nil
local savedMinZoom: number? = nil
local zoomRestoreToken = 0
local activeFovTween: Tween? = nil
local rushBlur: BlurEffect? = nil
local speedLinesFrame: Frame? = nil
local impactFlash: Frame? = nil
type SpeedLineBar = { bar: Frame, baseW: number, phase: number }
local speedLineBars: { SpeedLineBar } = {}

local R15_RUN_ANIM = "rbxassetid://507767714"
local R6_RUN_ANIM = "rbxassetid://180426354"

local exitTreadmillClient: (boolean) -> ()
local startSpeedRushVFX: () -> ()
local stopSpeedRushVFX: (boolean?) -> ()

local function destroyActiveBubble()
	if activeBubble then
		activeBubble:Destroy()
		activeBubble = nil
	end
end

local function isBoostActive(): boolean
	local endsAt = tonumber(localPlayer:GetAttribute("TreadmillBoostEndsAt")) or 0
	return endsAt > math.floor(Workspace:GetServerTimeNow())
end

local function ensureHopOffUI()
	if hopOffGui and hopOffGui.Parent then return end
	local old = playerGui:FindFirstChild("TreadmillOverlay")
	if old then
		old:Destroy()
	end
	local sg = Instance.new("ScreenGui")
	sg.Name = "TreadmillOverlay"
	sg.ResetOnSpawn = false
	sg.IgnoreGuiInset = true
	sg.DisplayOrder = 25
	sg.Enabled = false
	sg.Parent = playerGui

	-- Full-screen Radial Speed Lines + Flash Overlay for high-speed rush feel
	local linesFrame = Instance.new("Frame")
	linesFrame.Name = "SpeedLinesOverlay"
	linesFrame.Size = UDim2.fromScale(1, 1)
	linesFrame.Position = UDim2.fromScale(0, 0)
	linesFrame.BackgroundTransparency = 1
	linesFrame.Active = false
	linesFrame.Interactable = false
	linesFrame.ZIndex = 4
	linesFrame.Visible = false
	linesFrame.Parent = sg
	speedLinesFrame = linesFrame
	table.clear(speedLineBars)

	local numStreaks = 16
	for i = 1, numStreaks do
		local ang = ((i - 1) / numStreaks) * math.pi * 2
		local rx = 0.5 + math.cos(ang) * 0.46
		local ry = 0.5 + math.sin(ang) * 0.46
		local bar = Instance.new("Frame")
		bar.Name = "SpeedStreak_" .. i
		bar.AnchorPoint = Vector2.new(0.5, 0.5)
		local baseW = if i % 2 == 0 then 96 else 68
		bar.Size = UDim2.fromOffset(baseW, if i % 2 == 0 then 4 else 3)
		bar.Position = UDim2.fromScale(rx, ry)
		bar.Rotation = math.deg(ang)
		bar.BackgroundColor3 = if i % 3 == 0 then Color3.fromRGB(168, 248, 255) else Color3.new(1, 1, 1)
		bar.BackgroundTransparency = 0.45
		bar.BorderSizePixel = 0
		bar.Active = false
		bar.Interactable = false
		bar.Parent = linesFrame
		Instance.new("UICorner", bar).CornerRadius = UDim.new(1, 0)
		table.insert(speedLineBars, { bar = bar, baseW = baseW, phase = i * 0.65 })
	end

	local flash = Instance.new("Frame")
	flash.Name = "ImpactFlash"
	flash.Size = UDim2.fromScale(1, 1)
	flash.Position = UDim2.fromScale(0, 0)
	flash.BackgroundColor3 = Color3.fromRGB(118, 242, 255)
	flash.BackgroundTransparency = 1
	flash.BorderSizePixel = 0
	flash.Active = false
	flash.Interactable = false
	flash.ZIndex = 3
	flash.Parent = sg
	impactFlash = flash

	-- Clean no-background outlined boost text matching HUD typography
	local badge = Instance.new("TextLabel")
	badge.Name = "BoostBadge"
	badge.AnchorPoint = Vector2.new(0.5, 0)
	badge.Position = UDim2.new(0.5, 0, 0, 74)
	badge.Size = UDim2.fromOffset(360, 40)
	badge.BackgroundTransparency = 1
	badge.Text = "3x TREADMILL SPEED (5s)"
	badge.TextColor3 = Color3.fromRGB(92, 238, 255)
	badge.Font = Enum.Font.FredokaOne
	badge.TextScaled = true
	badge.ZIndex = 8
	badge.Visible = false
	badge.Parent = sg
	local bSt = Instance.new("UIStroke")
	bSt.Thickness = 3.0
	bSt.Color = Color3.fromRGB(10, 14, 22)
	bSt.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	bSt.Parent = badge
	boostBadge = badge

	local badgeScale = Instance.new("UIScale")
	badgeScale.Name = "ResponsiveScale"
	badgeScale.Parent = badge

	local function updateHopOffResponsive()
		local cam = Workspace.CurrentCamera
		local vp = sg.AbsoluteSize
		if vp.X < 100 or vp.Y < 100 then
			vp = if cam then cam.ViewportSize else Vector2.new(1280, 720)
		end
		if vp.X < 100 or vp.Y < 100 then
			vp = Vector2.new(1280, 720)
		end
		local sc = math.clamp(math.min(vp.X / 1280, vp.Y / 720), 0.56, 1.12)
		badgeScale.Scale = sc
		badge.Position = UDim2.new(0.5, 0, 0, math.round(74 * sc))
	end

	local vpConn: RBXScriptConnection? = nil
	local function bindHopOffCamera()
		if vpConn then
			vpConn:Disconnect()
			vpConn = nil
		end
		local cam = Workspace.CurrentCamera
		if cam then
			vpConn = cam:GetPropertyChangedSignal("ViewportSize"):Connect(updateHopOffResponsive)
		end
		updateHopOffResponsive()
	end
	sg:GetPropertyChangedSignal("AbsoluteSize"):Connect(updateHopOffResponsive)
	Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(bindHopOffCamera)
	sg:GetPropertyChangedSignal("Enabled"):Connect(function()
		if sg.Enabled then
			updateHopOffResponsive()
		end
	end)
	bindHopOffCamera()
	task.defer(updateHopOffResponsive)

	hopOffGui = sg
end

stopSpeedRushVFX = function(immediate: boolean?)
	if not boostRushActive and savedBaseFOV == nil and savedMinZoom == nil then
		return
	end
	boostRushActive = false
	localRushGraceUntil = 0
	zoomRestoreToken += 1

	if savedMinZoom ~= nil then
		localPlayer.CameraMinZoomDistance = savedMinZoom
		savedMinZoom = nil
	end
	if activeFovTween then
		activeFovTween:Cancel()
		activeFovTween = nil
	end
	local cam = Workspace.CurrentCamera
	if cam and savedBaseFOV ~= nil then
		local targetFOV = savedBaseFOV
		savedBaseFOV = nil
		if immediate then
			cam.FieldOfView = targetFOV
		else
			local tw = TweenService:Create(cam, TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				FieldOfView = targetFOV,
			})
			activeFovTween = tw
			tw:Play()
		end
	end
	if speedLinesFrame then
		speedLinesFrame.Visible = false
	end
	if impactFlash then
		impactFlash.BackgroundTransparency = 1
	end
	if rushBlur then
		rushBlur:Destroy()
		rushBlur = nil
	end
	if windStreakEmitter then
		windStreakEmitter.Enabled = false
	end
	if footSparkEmitter then
		footSparkEmitter.Rate = 18
		footSparkEmitter.Speed = NumberRange.new(4, 9)
		footSparkEmitter.Color = ColorSequence.new(Color3.fromRGB(64, 224, 255), Color3.fromRGB(255, 255, 255))
	end
end

startSpeedRushVFX = function()
	ensureHopOffUI()
	localRushGraceUntil = os.clock() + 1.25
	if boostRushActive then
		return
	end
	boostRushActive = true

	-- 1. Crisp Speed Boost SFX
	local s = Instance.new("Sound")
	s.SoundId = SoundConfig.SFX.CratePop
	local sfxGroup = SoundService:FindFirstChild(SoundConfig.GROUPS.SFX)
	if sfxGroup and sfxGroup:IsA("SoundGroup") then
		s.SoundGroup = sfxGroup
	end
	s.Volume = 0.72
	s.PlaybackSpeed = 1.42
	s.Parent = SoundService
	s:Play()
	Debris:AddItem(s, 3)

	-- 2. Camera Zoom-Out Push + Wide-Angle FOV Surge
	local cam = Workspace.CurrentCamera
	local char = localPlayer.Character
	local root = if char then char:FindFirstChild("HumanoidRootPart") else nil
	if cam then
		if savedBaseFOV == nil then
			savedBaseFOV = math.clamp(cam.FieldOfView, 55, 76)
		end
		if savedMinZoom == nil then
			savedMinZoom = localPlayer.CameraMinZoomDistance
		end
		if root and root:IsA("BasePart") then
			local curZoom = (cam.CFrame.Position - root.Position).Magnitude
			local maxZ = localPlayer.CameraMaxZoomDistance
			local pushDist = math.clamp(curZoom + 5.5, 13.5, math.min(26, maxZ))
			zoomRestoreToken += 1
			local myToken = zoomRestoreToken
			localPlayer.CameraMinZoomDistance = pushDist
			task.delay(0.28, function()
				if myToken == zoomRestoreToken and savedMinZoom ~= nil then
					localPlayer.CameraMinZoomDistance = savedMinZoom
					savedMinZoom = nil
				end
			end)
		end
		if activeFovTween then
			activeFovTween:Cancel()
		end
		local punchTween = TweenService:Create(cam, TweenInfo.new(0.24, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), {
			FieldOfView = 88,
		})
		activeFovTween = punchTween
		punchTween:Play()
		task.delay(0.25, function()
			if boostRushActive and Workspace.CurrentCamera == cam then
				local settleTween = TweenService:Create(cam, TweenInfo.new(0.42, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
					FieldOfView = 83,
				})
				activeFovTween = settleTween
				settleTween:Play()
			end
		end)
	end

	-- 3. Brief Motion Blur & Cyan Impact Flash + Radial Speed Lines
	if rushBlur then
		rushBlur:Destroy()
	end
	local blur = Instance.new("BlurEffect")
	blur.Name = "TreadmillRushBlur"
	blur.Size = 5
	blur.Parent = Lighting
	rushBlur = blur
	TweenService:Create(blur, TweenInfo.new(0.28, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = 0 }):Play()
	task.delay(0.30, function()
		if rushBlur == blur then
			rushBlur:Destroy()
			rushBlur = nil
		end
	end)

	if impactFlash then
		impactFlash.BackgroundTransparency = 0.68
		TweenService:Create(impactFlash, TweenInfo.new(0.28, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			BackgroundTransparency = 1,
		}):Play()
	end
	if speedLinesFrame then
		speedLinesFrame.Visible = true
	end

	-- 4. Ramp Runner Foot Sparks & High-Speed Wind Streaks
	if footSparkEmitter then
		footSparkEmitter.Rate = 58
		footSparkEmitter.Speed = NumberRange.new(18, 30)
		footSparkEmitter.Color = ColorSequence.new(Color3.fromRGB(255, 234, 96), Color3.fromRGB(48, 224, 255))
	end
	if windStreakEmitter then
		windStreakEmitter.Enabled = true
	end
end

local UI_STUD_TILE_ASSET = "rbxassetid://104108059408341"

local BUBBLE_TIER_STYLES: { [number]: { topC: Color3, botC: Color3, accentText: Color3, rimC: Color3 } } = {
	[2] = {
		topC = Color3.fromRGB(78, 244, 255),
		botC = Color3.fromRGB(16, 148, 232),
		accentText = Color3.fromRGB(255, 246, 138),
		rimC = Color3.fromRGB(16, 22, 34),
	},
	[3] = {
		topC = Color3.fromRGB(255, 224, 72),
		botC = Color3.fromRGB(238, 126, 20),
		accentText = Color3.new(1, 1, 1),
		rimC = Color3.fromRGB(26, 18, 12),
	},
	[4] = {
		topC = Color3.fromRGB(255, 92, 224),
		botC = Color3.fromRGB(148, 28, 228),
		accentText = Color3.fromRGB(255, 236, 98),
		rimC = Color3.fromRGB(22, 12, 34),
	},
}

local serverDisableVFX = false
Remotes.Get("ProfileSync").OnClientEvent:Connect(function(profile)
	if type(profile) == "table" and type(profile.settings) == "table" then
		serverDisableVFX = ((profile.settings :: any).disableVFX == true)
	end
end)

local function isPotatoVFXOff(): boolean
	local ov = localPlayer:GetAttribute("LocalOverride_disableVFX")
	if type(ov) == "boolean" then
		return ov
	end
	return serverDisableVFX
end

local function spawnSpeedBubble(token: string, serverMult: number, serverDur: number)
	if not onTreadmill and localPlayer:GetAttribute("OnTreadmill") ~= true then return end
	ensureHopOffUI()
	if not hopOffGui then return end
	hopOffGui.Enabled = true
	destroyActiveBubble()

	local chosenMult = if (serverMult == 2 or serverMult == 3 or serverMult == 4) then serverMult else 3
	local _chosenDur = math.clamp(math.floor(serverDur), 4, 5)
	local style = BUBBLE_TIER_STYLES[chosenMult] or BUBBLE_TIER_STYLES[3]

	local rx = 0.25 + math.random() * 0.50
	local b = Instance.new("TextButton")
	b.Name = "SpeedBoostBubble"
	b.AnchorPoint = Vector2.new(0.5, 0.5)
	b.Position = UDim2.fromScale(rx, 0.58)
	b.Size = UDim2.fromOffset(116, 116)
	b.BackgroundColor3 = Color3.new(1, 1, 1)
	b.BackgroundTransparency = 0
	b.AutoButtonColor = true
	b.Text = ""
	b.ClipsDescendants = true
	b.ZIndex = 20
	b.Parent = hopOffGui
	Instance.new("UICorner", b).CornerRadius = UDim.new(0, 24)

	local grad = Instance.new("UIGradient")
	grad.Color = ColorSequence.new(style.topC, style.botC)
	grad.Rotation = 90
	grad.Parent = b

	-- Classic Roblox Stud Texture Overlay
	local studImg = Instance.new("ImageLabel")
	studImg.Name = "StudPatternOverlay"
	studImg.Size = UDim2.fromScale(1, 1)
	studImg.BackgroundTransparency = 1
	studImg.Image = UI_STUD_TILE_ASSET
	studImg.ImageTransparency = 0.22
	studImg.ScaleType = Enum.ScaleType.Tile
	studImg.TileSize = UDim2.fromOffset(22, 22)
	studImg.ZIndex = 21
	studImg.Active = false
	studImg.Interactable = false
	studImg.Parent = b
	Instance.new("UICorner", studImg).CornerRadius = UDim.new(0, 24)

	-- Classic dark outer outline
	local st = Instance.new("UIStroke")
	st.Thickness = 3.2
	st.Color = style.rimC
	st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	st.Parent = b

	local multLbl = Instance.new("TextLabel")
	multLbl.Size = UDim2.new(1, -12, 0, 48)
	multLbl.Position = UDim2.fromOffset(6, 22)
	multLbl.BackgroundTransparency = 1
	multLbl.Text = string.format("%dx", chosenMult)
	multLbl.TextColor3 = style.accentText
	multLbl.Font = Enum.Font.FredokaOne
	multLbl.TextScaled = true
	multLbl.ZIndex = 23
	multLbl.Active = false
	multLbl.Interactable = false
	multLbl.Parent = b
	local mSt = Instance.new("UIStroke")
	mSt.Thickness = 2.8
	mSt.Color = Color3.fromRGB(10, 14, 22)
	mSt.Parent = multLbl

	local spdLbl = Instance.new("TextLabel")
	spdLbl.Size = UDim2.new(1, -12, 0, 28)
	spdLbl.Position = UDim2.fromOffset(6, 68)
	spdLbl.BackgroundTransparency = 1
	spdLbl.Text = "Speed"
	spdLbl.TextColor3 = Color3.new(1, 1, 1)
	spdLbl.Font = Enum.Font.FredokaOne
	spdLbl.TextScaled = true
	spdLbl.ZIndex = 23
	spdLbl.Active = false
	spdLbl.Interactable = false
	spdLbl.Parent = b
	local sSt = Instance.new("UIStroke")
	sSt.Thickness = 2.4
	sSt.Color = Color3.fromRGB(10, 14, 22)
	sSt.Parent = spdLbl

	activeBubble = b
	TweenService:Create(b, TweenInfo.new(5.5, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), {
		Position = UDim2.fromScale(rx, 0.32),
	}):Play()

	local claimed = false
	b.MouseButton1Click:Connect(function()
		if claimed or not b.Parent then return end
		claimed = true
		startSpeedRushVFX()
		Remotes.Get("TrainingTapOrb"):FireServer("BubbleBoost", token)
		TweenService:Create(b, TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
			Size = UDim2.fromOffset(146, 146),
			BackgroundTransparency = 1,
		}):Play()
		TweenService:Create(studImg, TweenInfo.new(0.16), { ImageTransparency = 1 }):Play()
		TweenService:Create(multLbl, TweenInfo.new(0.16), { TextTransparency = 1 }):Play()
		TweenService:Create(spdLbl, TweenInfo.new(0.16), { TextTransparency = 1 }):Play()
		task.delay(0.2, function()
			if activeBubble == b then
				activeBubble = nil
			end
			if b.Parent then b:Destroy() end
		end)
	end)

	task.delay(5.5, function()
		if b.Parent and not claimed then
			if activeBubble == b then activeBubble = nil end
			b:Destroy()
		end
	end)
end

local function stopTreadmillAnim()
	stopSpeedRushVFX(false)
	destroyActiveBubble()
	if boostBadge then
		boostBadge.Visible = false
	end
	if activeRunTrack then
		pcall(function()
			activeRunTrack:Stop(0.15)
			activeRunTrack:Destroy()
		end)
		activeRunTrack = nil
	end
	if windStreakEmitter then
		windStreakEmitter.Enabled = false
		windStreakEmitter:Destroy()
		windStreakEmitter = nil
	end
	if footSparkEmitter then
		footSparkEmitter.Enabled = false
		footSparkEmitter:Destroy()
		footSparkEmitter = nil
	end
	if hopOffGui then
		hopOffGui.Enabled = false
	end
end

exitTreadmillClient = function(notifyServer: boolean)
	if not onTreadmill and not snapCFrame then
		return
	end
	onTreadmill = false
	localPlayer:SetAttribute("ClientOnTreadmill", false)
	local exitCF = snapCFrame
	snapCFrame = nil
	stopTreadmillAnim()

	local char = localPlayer.Character
	local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
	local root = if char then char:FindFirstChild("HumanoidRootPart") else nil
	if hum then
		hum.AutoRotate = savedAutoRotate
	end
	if root and root:IsA("BasePart") then
		root.Anchored = false
		root.AssemblyLinearVelocity = Vector3.zero
		root.AssemblyAngularVelocity = Vector3.zero
		if exitCF then
			-- Step cleanly behind the treadmill deck (+7.8 behind local look direction)
			root.CFrame = exitCF * CFrame.new(0, 0.5, 7.8)
		end
	end
	if notifyServer then
		Remotes.Get("TreadmillState"):FireServer(false)
	end
end

local function startTreadmillAnim()
	stopTreadmillAnim()
	ensureHopOffUI()
	if hopOffGui then
		hopOffGui.Enabled = true
	end

	local char = localPlayer.Character
	local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
	local root = if char then char:FindFirstChild("HumanoidRootPart") else nil
	if not hum or not root or not root:IsA("BasePart") then return end

	local animator = hum:FindFirstChildOfClass("Animator")
	if not animator then
		animator = Instance.new("Animator")
		animator.Parent = hum
	end

	local anim = Instance.new("Animation")
	anim.AnimationId = if hum.RigType == Enum.HumanoidRigType.R15 then R15_RUN_ANIM else R6_RUN_ANIM
	local ok, track = pcall(function()
		return (animator :: Animator):LoadAnimation(anim)
	end)
	anim:Destroy()
	if ok and track then
		track.Priority = Enum.AnimationPriority.Action
		track.Looped = true
		track:Play(0.1, 1, 2.2)
		activeRunTrack = track
	end

	if not isPotatoVFXOff() then
		local sparks = Instance.new("ParticleEmitter")
		sparks.Name = "TreadmillSparks"
		sparks.Rate = 18
		sparks.Lifetime = NumberRange.new(0.25, 0.45)
		sparks.Speed = NumberRange.new(4, 9)
		sparks.Color = ColorSequence.new(Color3.fromRGB(64, 224, 255), Color3.fromRGB(255, 255, 255))
		sparks.Size = NumberSequence.new(0.4, 0)
		sparks.EmissionDirection = Enum.NormalId.Back
		sparks.Parent = root
		footSparkEmitter = sparks

		local wind = Instance.new("ParticleEmitter")
		wind.Name = "BoostWindStreaks"
		wind.Rate = 40
		wind.Lifetime = NumberRange.new(0.18, 0.34)
		wind.Speed = NumberRange.new(24, 36)
		wind.SpreadAngle = Vector2.new(18, 18)
		wind.Squash = NumberSequence.new(-2.4)
		wind.Size = NumberSequence.new(0.22, 0.04)
		wind.Color = ColorSequence.new(Color3.fromRGB(142, 248, 255), Color3.fromRGB(255, 255, 255))
		wind.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.15), NumberSequenceKeypoint.new(1, 1) })
		wind.LightEmission = 0.65
		wind.EmissionDirection = Enum.NormalId.Back
		wind.Enabled = false
		wind.Parent = root
		windStreakEmitter = wind
	end

	if isBoostActive() and not isPotatoVFXOff() then
		startSpeedRushVFX()
	end
end

Remotes.Get("TreadmillState").OnClientEvent:Connect(function(active: boolean, targetCF: CFrame?, beltSurfaceY: number?)
	local char = localPlayer.Character
	local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
	local root = if char then char:FindFirstChild("HumanoidRootPart") else nil
	if active and targetCF then
		if onTreadmill then return end
		onTreadmill = true
		localPlayer:SetAttribute("ClientOnTreadmill", true)
		treadmillEnteredAt = os.clock()
		local finalCF = targetCF
		if hum and root and root:IsA("BasePart") then
			savedAutoRotate = hum.AutoRotate
			hum.AutoRotate = false
			-- Always use clean standing hipHeight so feet sit 0.00 studs flush on belt without up/down bounce
			local attrHip = tonumber(localPlayer:GetAttribute("StandingHipHeight"))
			local cleanHip = if attrHip and (attrHip > 0.4 or hum.RigType == Enum.HumanoidRigType.R6)
				then attrHip
				elseif localPlayer:GetAttribute("IsRidingVehicle") ~= true and tostring(localPlayer:GetAttribute("MountedAnimalUid") or "") == ""
				then hum.HipHeight
				else standingHipHeight
			standingHipHeight = cleanHip
			hum.HipHeight = cleanHip
			if type(beltSurfaceY) == "number" then
				local footOffset = if hum.RigType == Enum.HumanoidRigType.R6 then 3.0 else (cleanHip + root.Size.Y * 0.5)
				local rotOnly = targetCF - targetCF.Position
				finalCF = CFrame.new(targetCF.Position.X, beltSurfaceY + footOffset, targetCF.Position.Z) * rotOnly
			end
			-- Ensure any attached held/carried parts are completely massless & non-colliding
			for _, desc in ipairs(char:GetDescendants()) do
				if desc:IsA("BasePart") and (desc.Name == "ClientHeldItemModel" or string.find(desc.Name, "Crate") or desc:FindFirstAncestor("ClientHeldItemModel") or desc:FindFirstAncestor("ClientCarriedCrate")) then
					desc.CanCollide = false
					desc.CanTouch = false
					desc.CanQuery = false
					desc.Massless = true
				end
			end
		end
		snapCFrame = finalCF
		if root and root:IsA("BasePart") then
			root.AssemblyLinearVelocity = Vector3.zero
			root.AssemblyAngularVelocity = Vector3.zero
			root.CFrame = finalCF
			root.Anchored = true
		end
		if hum then
			hum:Move(Vector3.zero)
			pcall(function()
				hum:ChangeState(Enum.HumanoidStateType.Running)
			end)
		end
		startTreadmillAnim()
	else
		exitTreadmillClient(false)
	end
end)

Remotes.Get("TrainingTapOrb").OnClientEvent:Connect(function(mode: any, token: any, mult: any, dur: any)
	if mode == "SpawnBubble" and typeof(token) == "string" and typeof(mult) == "number" and typeof(dur) == "number" then
		spawnSpeedBubble(token, mult, dur)
	end
end)

UserInputService.JumpRequest:Connect(function()
	if onTreadmill then
		exitTreadmillClient(true)
	end
end)

-- Client-side Voxel Treadmill Belt + LV 8-12 SpecialEffects Animator across visible SanctuaryHub Plots
type BeltRigCache = {
	model: Model,
	level: number,
	originCF: CFrame,
	beltStartZ: number,
	beltEndZ: number,
	beltY: number,
	beltSpeed: number,
	beltPhase: number,
	currentSpeed: number,
	segments: { { startFrac: number, parts: { { part: BasePart, relToPrimary: CFrame } } } },
	rings: { { centerY: number, centerZ: number, radius: number, tiltRad: number, spinSpeed: number, parts: { { part: BasePart, baseAngle: number } } } },
	bobs: { { part: BasePart, baseLocalPos: Vector3, phase: number, isFragment: boolean } },
	portal: { centerY: number, centerZ: number, core: BasePart?, rimParts: { { part: BasePart, baseAngle: number, radius: number } } }?,
	primordialCore: { part: BasePart, mesh: SpecialMesh, baseScale: Vector3 }?,
	chains: { { part: BasePart, baseLocalPos: Vector3, linkIdx: number, side: number } },
	signature: string,
}
local function rigSignature(tm: Model): string
	local segFolder = tm:FindFirstChild("BeltSegments")
	local n = if segFolder then #segFolder:GetDescendants() else 0
	local p = tm:GetPivot().Position
	return string.format("%d|%.3f|%.2f|%.2f|%.2f", n, tm:GetScale(), p.X, p.Y, p.Z)
end
local beltRigs: { [Model]: BeltRigCache } = {}

local function registerPlotTreadmillRig(tm: Model)
	if beltRigs[tm] or not tm:IsA("Model") then return end
	if tm:GetAttribute("VoxelTreadmill") ~= true then return end
	local sc = tonumber(tm:GetAttribute("TreadScale")) or 1.0
	local lv = tonumber(tm:GetAttribute("Level")) or 1
	local originCF = tm:GetPivot()
	local invOrigin = originCF:Inverse()

	local runningBelt = tm:FindFirstChild("RunningBelt")
	local beltBed = if runningBelt then runningBelt:FindFirstChild("BeltBed") else nil
	local beltStartZ = (if beltBed then tonumber(beltBed:GetAttribute("BeltStartZ")) else nil or 4.7) * sc
	local beltEndZ = (if beltBed then tonumber(beltBed:GetAttribute("BeltEndZ")) else nil or -5.8) * sc
	local beltY = (if beltBed then tonumber(beltBed:GetAttribute("BeltY")) else nil or 1.325) * sc

	local segments = {}
	local segFolder = tm:FindFirstChild("BeltSegments")
	if segFolder then
		for _, segModel in ipairs(segFolder:GetChildren()) do
			if segModel:IsA("Model") and segModel.PrimaryPart then
				local invP = segModel.PrimaryPart.CFrame:Inverse()
				local parts = {}
				for _, d in ipairs(segModel:GetDescendants()) do
					if d:IsA("BasePart") then
						table.insert(parts, { part = d, relToPrimary = invP * d.CFrame })
					end
				end
				table.insert(segments, {
					startFrac = tonumber(segModel:GetAttribute("StartFrac")) or 0,
					parts = parts,
				})
			end
		end
	end

	local rings, bobs, chains = {}, {}, {}
	local portal: any = nil
	local primordialCore: any = nil
	local sf = tm:FindFirstChild("SpecialEffects")
	if sf and lv >= 8 then
		for _, child in ipairs(sf:GetChildren()) do
			if child:IsA("Model") and (string.find(child.Name, "Ring") or child.Name == "DivineHalo") then
				local cY = (tonumber(child:GetAttribute("RingCenterY")) or 5.0) * sc
				local cZ = (tonumber(child:GetAttribute("RingCenterZ")) or 4.8) * sc
				local rad = (tonumber(child:GetAttribute("RingRadius")) or 3.5) * sc
				local tilt = math.rad(tonumber(child:GetAttribute("TiltDeg")) or 0)
				local spd = tonumber(child:GetAttribute("SpinSpeed")) or 1.0
				local rParts = {}
				for _, p in ipairs(child:GetChildren()) do
					if p:IsA("BasePart") then
						local lp = (invOrigin * p.CFrame).Position
						table.insert(rParts, { part = p, baseAngle = math.atan2(lp.Z - cZ, lp.X) })
					end
				end
				table.insert(rings, { centerY = cY, centerZ = cZ, radius = rad, tiltRad = tilt, spinSpeed = spd, parts = rParts })
			elseif child:IsA("BasePart") and (string.find(child.Name, "FloatingOrb") or string.find(child.Name, "FloatingFrag")) then
				table.insert(bobs, {
					part = child,
					baseLocalPos = (invOrigin * child.CFrame).Position,
					phase = tonumber(child:GetAttribute("Phase")) or 0,
					isFragment = string.find(child.Name, "FloatingFrag") ~= nil,
				})
			elseif child:IsA("Model") and child.Name == "SingularityPortal" then
				local cY = (tonumber(child:GetAttribute("PortalCenterY")) or 6.9) * sc
				local cZ = (tonumber(child:GetAttribute("PortalCenterZ")) or 5.0) * sc
				local rimParts = {}
				local corePart: BasePart? = nil
				for _, p in ipairs(child:GetChildren()) do
					if p:IsA("BasePart") then
						if p.Name == "BlackHoleCore" then
							corePart = p
						else
							local lp = (invOrigin * p.CFrame).Position
							table.insert(rimParts, { part = p, baseAngle = math.atan2(lp.Y - cY, lp.X), radius = Vector2.new(lp.X, lp.Y - cY).Magnitude })
						end
					end
				end
				portal = { centerY = cY, centerZ = cZ, core = corePart, rimParts = rimParts }
			elseif child:IsA("BasePart") and child.Name == "PrimordialCore" then
				local coreMesh = child:FindFirstChildOfClass("SpecialMesh")
				if not coreMesh then
					coreMesh = Instance.new("SpecialMesh")
					local partShape = if child:IsA("Part") then child.Shape else Enum.PartType.Block
					coreMesh.MeshType = if partShape == Enum.PartType.Ball
						then Enum.MeshType.Sphere
						elseif partShape == Enum.PartType.Cylinder then Enum.MeshType.Cylinder
						else Enum.MeshType.Brick
					coreMesh.Scale = Vector3.one
					coreMesh.Parent = child
				end
				primordialCore = { part = child, mesh = coreMesh, baseScale = coreMesh.Scale }
			elseif child:IsA("Model") and string.find(child.Name, "PrimordialChain") then
				local side = tonumber(child:GetAttribute("BaseSide")) or 1
				for _, p in ipairs(child:GetChildren()) do
					if p:IsA("BasePart") then
						table.insert(chains, { part = p, baseLocalPos = (invOrigin * p.CFrame).Position, linkIdx = tonumber(p:GetAttribute("LinkIdx")) or 0, side = side })
					end
				end
			end
		end
	end

	-- Streaming/scale race: never cache a half-streamed treadmill, retry on next scan
	if #segments == 0 then
		return
	end

	beltRigs[tm] = {
		signature = rigSignature(tm),
		model = tm,
		level = lv,
		originCF = originCF,
		beltStartZ = beltStartZ,
		beltEndZ = beltEndZ,
		beltY = beltY,
		beltSpeed = 0.42 + (lv - 1) * 0.04,
		beltPhase = 0,
		currentSpeed = 0,
		segments = segments,
		rings = rings,
		bobs = bobs,
		portal = portal,
		primordialCore = primordialCore,
		chains = chains,
	}
end

local rigScanAccum = 0
local farRigAccum = 0
local animElapsed = 0
local bulkParts: { BasePart } = {}
local bulkCFs: { CFrame } = {}

RunService.Heartbeat:Connect(function(dt: number)
	animElapsed += dt
	rigScanAccum += dt
	farRigAccum += dt
	local stepFarRigs = farRigAccum >= (1 / 20)
	if stepFarRigs then
		farRigAccum = 0
	end
	if rigScanAccum >= 0.8 then
		rigScanAccum = 0
		for tm, rig in pairs(beltRigs) do
			if not tm.Parent then
				beltRigs[tm] = nil
			elseif rig.signature ~= rigSignature(tm) then
				-- Parts streamed in / model rescaled / rebuilt: drop stale cache, re-register below
				beltRigs[tm] = nil
			end
		end
		local gw = Workspace:FindFirstChild("GameWorld")
		local hub = if gw then gw:FindFirstChild("SanctuaryHub") else nil
		local plots = if hub then hub:FindFirstChild("Plots") else nil
		if plots then
			for _, plotM in ipairs(plots:GetChildren()) do
				local tm = plotM:FindFirstChild("TreadmillVisual")
				if tm and tm:IsA("Model") and not beltRigs[tm] then
					registerPlotTreadmillRig(tm)
				end
			end
		end
	end

	local cam = Workspace.CurrentCamera
	local camPos = if cam then cam.CFrame.Position else Vector3.zero
	local boosted = isBoostActive()
	local nowUnix = math.floor(Workspace:GetServerTimeNow())
	table.clear(bulkParts)
	table.clear(bulkCFs)
	local bulkCount = 0

	for tm, rig in pairs(beltRigs) do
		local hasVisibleSkin = tm:GetAttribute("WildTreadmillDesign") ~= nil
		if tm.Parent and (hasVisibleSkin or not rig.model.PrimaryPart or rig.model.PrimaryPart.Transparency < 1) then
			local rigDist = (rig.originCF.Position - camPos).Magnitude
			if rigDist > 145 then
				continue
			end
			if rigDist > 70 and not stepFarRigs then
				continue
			end
			local plotM = tm.Parent
			local ownerId = if plotM then (tonumber(plotM:GetAttribute("OwnerUserId")) or 0) else 0
			local ownerPlr = if ownerId > 0 then Players:GetPlayerByUserId(ownerId) else nil
			local isOccupied = if ownerId == localPlayer.UserId
				then onTreadmill
				elseif ownerPlr ~= nil then (ownerPlr:GetAttribute("OnTreadmill") == true)
				else false
			local ownerBoosted = if ownerId == localPlayer.UserId
				then boosted
				elseif ownerPlr ~= nil then ((tonumber(ownerPlr:GetAttribute("TreadmillBoostEndsAt")) or 0) > nowUnix)
				else false

			local targetSpeed = if isOccupied then (rig.beltSpeed * (if ownerBoosted then 2.6 else 1.0)) else 0
			rig.currentSpeed += (targetSpeed - rig.currentSpeed) * math.min(1, dt * 8.0)
			if not isOccupied and rig.currentSpeed < 0.01 then
				rig.currentSpeed = 0
			end

			local originCF = rig.originCF
			if rig.currentSpeed > 0 then
				rig.beltPhase = (rig.beltPhase + dt * rig.currentSpeed) % 1
				local spanZ = rig.beltStartZ - rig.beltEndZ
				for _, seg in ipairs(rig.segments) do
					local frac = (seg.startFrac + rig.beltPhase) % 1
					local zLocal = rig.beltStartZ - frac * spanZ
					local pWorld = originCF * CFrame.new(0, rig.beltY, zLocal)
					for _, po in ipairs(seg.parts) do
						if po.part.Parent then
							bulkCount += 1
							bulkParts[bulkCount] = po.part
							bulkCFs[bulkCount] = pWorld * po.relToPrimary
						end
					end
				end
			end
			if rig.level >= 8 then
				for _, ring in ipairs(rig.rings) do
					local centerCF = originCF * CFrame.new(0, ring.centerY, ring.centerZ) * CFrame.Angles(ring.tiltRad, 0, ring.tiltRad * 0.6)
					local spin = animElapsed * ring.spinSpeed
					for _, rp in ipairs(ring.parts) do
						if rp.part.Parent then
							local ang = rp.baseAngle + spin
							local lp = Vector3.new(math.cos(ang) * ring.radius, 0, math.sin(ang) * ring.radius)
							bulkCount += 1
							bulkParts[bulkCount] = rp.part
							bulkCFs[bulkCount] = centerCF * CFrame.lookAt(lp, Vector3.zero)
						end
					end
				end
				for _, bob in ipairs(rig.bobs) do
					if bob.part.Parent then
						local yWave = math.sin(animElapsed * 2.4 + bob.phase) * 0.30
						local rotY = animElapsed * (if bob.isFragment then 1.8 else 1.2) + bob.phase
						bulkCount += 1
						bulkParts[bulkCount] = bob.part
						bulkCFs[bulkCount] = originCF * CFrame.new(bob.baseLocalPos + Vector3.new(0, yWave, 0)) * CFrame.Angles(rotY * 0.4, rotY, 0)
					end
				end
				if rig.portal then
					local prt = rig.portal
					local centerCF = originCF * CFrame.new(0, prt.centerY, prt.centerZ)
					for _, rp in ipairs(prt.rimParts) do
						if rp.part.Parent then
							local ang = rp.baseAngle + animElapsed * 2.2
							bulkCount += 1
							bulkParts[bulkCount] = rp.part
							bulkCFs[bulkCount] = centerCF * CFrame.new(math.cos(ang) * rp.radius, math.sin(ang) * rp.radius, 0) * CFrame.Angles(0, 0, ang)
						end
					end
					if prt.core and prt.core.Parent then
						bulkCount += 1
						bulkParts[bulkCount] = prt.core
						bulkCFs[bulkCount] = centerCF * CFrame.Angles(0, 0, -animElapsed * 1.5)
					end
				end
				if rig.primordialCore and rig.primordialCore.part.Parent and rig.primordialCore.mesh.Parent then
					local pulse = 1.0 + math.sin(animElapsed * 4.5) * 0.16
					rig.primordialCore.mesh.Scale = rig.primordialCore.baseScale * pulse
				end
				for _, link in ipairs(rig.chains) do
					if link.part.Parent then
						local sway = math.sin(animElapsed * 2.2 + link.linkIdx * 0.45) * 0.10 * link.side
						local rot = math.rad(if link.linkIdx % 2 == 0 then 25 else -25) + sway * 0.5
						bulkCount += 1
						bulkParts[bulkCount] = link.part
						bulkCFs[bulkCount] = originCF * CFrame.new(link.baseLocalPos + Vector3.new(sway, 0, 0)) * CFrame.Angles(0, 0, rot)
					end
				end
			end
		end
	end
	if bulkCount > 0 then
		Workspace:BulkMoveTo(bulkParts, bulkCFs, Enum.BulkMoveMode.FireCFrameChanged)
	end

	if not onTreadmill or not snapCFrame then
		if boostRushActive then
			stopSpeedRushVFX(false)
		end
		return
	end
	local nowClk = os.clock()
	if boosted or nowClk < localRushGraceUntil then
		if not boostRushActive then
			startSpeedRushVFX()
		end
		for _, sl in ipairs(speedLineBars) do
			if sl.bar.Parent then
				local pulse = 0.5 + 0.5 * math.sin(nowClk * 24 + sl.phase)
				sl.bar.BackgroundTransparency = 0.22 + (1 - pulse) * 0.52
				sl.bar.Size = UDim2.fromOffset(math.round(sl.baseW * (0.85 + pulse * 0.55)), sl.bar.Size.Y.Offset)
			end
		end
	elseif boostRushActive then
		stopSpeedRushVFX(false)
	end

	if boostBadge then
		local endsAt = tonumber(localPlayer:GetAttribute("TreadmillBoostEndsAt")) or 0
		local rem = math.max(0, endsAt - nowUnix)
		if rem > 0 then
			local mult = math.clamp(math.floor(tonumber(localPlayer:GetAttribute("TreadmillBoostMult")) or 3), 2, 4)
			boostBadge.Visible = true
			boostBadge.Text = string.format("%dx TREADMILL SPEED (%ds)", mult, rem)
			boostBadge.TextColor3 = if mult == 4
				then Color3.fromRGB(255, 138, 242)
				elseif mult == 3 then Color3.fromRGB(255, 224, 72)
				else Color3.fromRGB(92, 238, 255)
		else
			boostBadge.Visible = false
		end
	end
	if activeRunTrack then
		activeRunTrack:AdjustSpeed(if (boosted or nowClk < localRushGraceUntil) then 3.8 else 2.2)
	end

	local char = localPlayer.Character
	local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
	local root = if char then char:FindFirstChild("HumanoidRootPart") else nil
	if hum then
		hum.AutoRotate = false
		hum:Move(Vector3.zero)
	end
	if root and root:IsA("BasePart") then
		root.Anchored = true
		root.CFrame = snapCFrame
		root.AssemblyLinearVelocity = Vector3.zero
		root.AssemblyAngularVelocity = Vector3.zero
	end
end)

localPlayer.CharacterAdded:Connect(function(char)
	onTreadmill = false
	localPlayer:SetAttribute("ClientOnTreadmill", false)
	snapCFrame = nil
	stopTreadmillAnim()
	local hum = char:WaitForChild("Humanoid", 5)
	if hum and hum:IsA("Humanoid") then
		standingHipHeight = hum.HipHeight
	end
end)

-- AFK Auto-Reconnect before Roblox's 20-minute idle kick: reconnects directly onto the player's Treadmill
local lastAfkReconnectAt = 0
localPlayer.Idled:Connect(function(idleSeconds: number)
	if idleSeconds >= 1080 then
		local nowClk = os.clock()
		if nowClk - lastAfkReconnectAt < 60 then
			return
		end
		lastAfkReconnectAt = nowClk
		Remotes.Get("AfkReconnect"):FireServer()
	end
end)
if localPlayer.Character then
	local hum = localPlayer.Character:FindFirstChildOfClass("Humanoid")
	if hum then
		standingHipHeight = hum.HipHeight
	end
end
script.Destroying:Connect(function()
	stopSpeedRushVFX(true)
end)
