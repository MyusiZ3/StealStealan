--!strict
-- RescueClient.client.luau
-- Renders the glowing Lasso Beam during crate extraction, Pull Progress + Tap Boost UI, Slow Mode brake, & 60s Onboarding Arrow

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local RunService = game:GetService("RunService")
local LassoConfig = require(ReplicatedStorage.Config.LassoConfig)
local GameConfig = require(ReplicatedStorage.Config.GameConfig)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local localPlayer = Players.LocalPlayer

local equippedLassoId = "RopeLasso"
local isSlowMode = false
local beamPart: Part? = nil
local ropeBeam: Beam? = nil
local ropeAttach0Part: Part? = nil
local ropeAttach1Part: Part? = nil
local loopRingParts: { Part } = {}
local digVfxPart: Part? = nil
local digDirtEmitter: ParticleEmitter? = nil
local digSparkEmitter: ParticleEmitter? = nil
local isPullActive = false
local activeCratePos: Vector3? = nil
local activePullGui: ScreenGui? = nil
local pullFillBar: Frame? = nil
local pullLabel: TextLabel? = nil

local function getLassoColors(): (Color3, Color3)
	for _, l in ipairs(LassoConfig) do
		if l.id == equippedLassoId then
			return l.beamColor, l.secondaryColor or Color3.new(1, 1, 1)
		end
	end
	return Color3.fromRGB(255, 206, 72), Color3.new(1, 1, 1)
end

local function updatePullLayout()
	if not activePullGui or not activePullGui.Parent then
		return
	end
	local pnl = activePullGui:FindFirstChild("PullPanel") :: Frame?
	local scObj = if pnl then pnl:FindFirstChild("ResponsiveScale") :: UIScale? else nil
	if not pnl or not scObj then
		return
	end
	local cam = Workspace.CurrentCamera
	local vp = activePullGui.AbsoluteSize
	if vp.X < 100 or vp.Y < 100 then
		vp = if cam then cam.ViewportSize else Vector2.new(1280, 720)
	end
	if vp.X < 100 or vp.Y < 100 then
		vp = Vector2.new(1280, 720)
	end
	local hudScale = math.clamp(math.min(vp.X / 1280, vp.Y / 720), 0.52, 1.12)
	scObj.Scale = hudScale
	local physHotbar = math.round(84 * hudScale)
	local luckyClearance = math.round(88 * hudScale)
	pnl.Position = UDim2.new(0.5, 0, 1, -(physHotbar + luckyClearance))
end

local function ensurePullUI()
	if activePullGui and activePullGui.Parent then return end
	local pg = localPlayer:WaitForChild("PlayerGui")
	local old = pg:FindFirstChild("LassoPullOverlay")
	if old then
		old:Destroy()
	end
	local sg = Instance.new("ScreenGui")
	sg.Name = "LassoPullOverlay"
	sg.DisplayOrder = 30
	sg.IgnoreGuiInset = false
	sg.ResetOnSpawn = false
	sg.Enabled = false
	sg.Parent = pg

	local panel = Instance.new("Frame")
	panel.Name = "PullPanel"
	panel.AnchorPoint = Vector2.new(0.5, 1)
	panel.Size = UDim2.fromOffset(272, 82)
	panel.Position = UDim2.new(0.5, 0, 1, -176)
	panel.BackgroundColor3 = Color3.fromRGB(20, 24, 34)
	panel.BackgroundTransparency = 0.12
	panel.Parent = sg
	Instance.new("UICorner", panel).CornerRadius = UDim.new(0, 12)

	local respScale = Instance.new("UIScale")
	respScale.Name = "ResponsiveScale"
	respScale.Scale = 1
	respScale.Parent = panel

	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(255, 206, 72)
	stroke.Thickness = 2
	stroke.Parent = panel

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.new(1, -24, 0, 20)
	lbl.Position = UDim2.fromOffset(12, 6)
	lbl.BackgroundTransparency = 1
	lbl.Text = "CLICK / TAP FAST TO PULL!"
	lbl.TextColor3 = Color3.new(1, 1, 1)
	lbl.Font = Enum.Font.FredokaOne
	lbl.TextScaled = true
	lbl.Parent = panel
	local lblCap = Instance.new("UITextSizeConstraint")
	lblCap.MinTextSize = 10
	lblCap.MaxTextSize = 16
	lblCap.Parent = lbl
	pullLabel = lbl

	local track = Instance.new("Frame")
	track.Size = UDim2.new(1, -28, 0, 14)
	track.Position = UDim2.fromOffset(14, 30)
	track.BackgroundColor3 = Color3.fromRGB(40, 46, 62)
	track.Parent = panel
	Instance.new("UICorner", track).CornerRadius = UDim.new(0, 7)

	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(0, 1)
	fill.BackgroundColor3 = Color3.fromRGB(84, 245, 148)
	fill.Parent = track
	Instance.new("UICorner", fill).CornerRadius = UDim.new(0, 7)
	pullFillBar = fill

	local tapBtn = Instance.new("TextButton")
	tapBtn.Size = UDim2.new(0.82, 0, 0, 26)
	tapBtn.Position = UDim2.new(0.09, 0, 0, 50)
	tapBtn.BackgroundColor3 = Color3.fromRGB(255, 178, 44)
	tapBtn.Text = "CLICK / TAP / SPACE TO PULL!"
	tapBtn.TextColor3 = Color3.fromRGB(22, 22, 26)
	tapBtn.Font = Enum.Font.FredokaOne
	tapBtn.TextScaled = true
	tapBtn.Parent = panel
	Instance.new("UICorner", tapBtn).CornerRadius = UDim.new(0, 7)
	local tapPad = Instance.new("UIPadding")
	tapPad.PaddingTop = UDim.new(0, 3)
	tapPad.PaddingBottom = UDim.new(0, 3)
	tapPad.PaddingLeft = UDim.new(0, 8)
	tapPad.PaddingRight = UDim.new(0, 8)
	tapPad.Parent = tapBtn
	local tapCap = Instance.new("UITextSizeConstraint")
	tapCap.MinTextSize = 10
	tapCap.MaxTextSize = 14
	tapCap.Parent = tapBtn
	tapBtn.MouseButton1Click:Connect(function()
		lastTapBoostAnimAt = os.clock()
		localPlayer:SetAttribute("LastLassoTapAt", lastTapBoostAnimAt)
		Remotes.Get("LassoTapBoost"):FireServer()
	end)

	activePullGui = sg
	sg:GetPropertyChangedSignal("AbsoluteSize"):Connect(updatePullLayout)
	updatePullLayout()
end

local function destroyLassoRopeVisuals()
	if beamPart then
		beamPart:Destroy()
		beamPart = nil
	end
	if ropeBeam then
		ropeBeam:Destroy()
		ropeBeam = nil
	end
	if ropeAttach0Part then
		ropeAttach0Part:Destroy()
		ropeAttach0Part = nil
	end
	if ropeAttach1Part then
		ropeAttach1Part:Destroy()
		ropeAttach1Part = nil
	end
	for _, seg in ipairs(loopRingParts) do
		if seg then seg:Destroy() end
	end
	table.clear(loopRingParts)
	if digVfxPart then
		digVfxPart:Destroy()
		digVfxPart = nil
		digDirtEmitter = nil
		digSparkEmitter = nil
	end
	localPlayer:SetAttribute("ClientPullingCrate", false)
end

local function updateBeam(cratePos: Vector3?)
	if not cratePos then
		destroyLassoRopeVisuals()
		return
	end
	local char = localPlayer.Character
	local root = if char then char:FindFirstChild("HumanoidRootPart") else nil
	if not root or not root:IsA("BasePart") then return end

	-- Anchor rope visually at held Lasso model or player's Right Hand (R15 RightHand / R6 Right Arm palm)!
	local heldModel = if char then char:FindFirstChild("ClientHeldItemModel") else nil
	local heldPrimary = if heldModel and heldModel:IsA("Model") then (heldModel.PrimaryPart or heldModel:FindFirstChildWhichIsA("BasePart", true)) else nil
	local hand = if char then (char:FindFirstChild("RightHand") or char:FindFirstChild("Right Arm")) else nil
	local startPos: Vector3
	if heldPrimary and heldPrimary:IsA("BasePart") then
		startPos = heldPrimary.Position
	elseif hand and hand:IsA("BasePart") then
		local handY = if hand.Name == "Right Arm" then -0.95 else -0.15
		startPos = (hand.CFrame * CFrame.new(0, handY, -0.35)).Position
	else
		startPos = (root.CFrame * CFrame.new(1.1, 0.3, -0.6)).Position
	end
	local targetLoopPos = cratePos + Vector3.new(0, 0.45, 0)
	local lassoCol, lassoSec = getLassoColors()

	if not beamPart then
		local p = Instance.new("Part")
		p.Name = "ClientLassoRope3D"
		p.Shape = Enum.PartType.Cylinder
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.Material = Enum.Material.Neon
		p.Parent = Workspace
		beamPart = p
	end

	if not ropeAttach0Part then
		local a0p = Instance.new("Part")
		a0p.Name = "LassoAttachA0"
		a0p.Size = Vector3.new(0.2, 0.2, 0.2)
		a0p.Transparency = 1
		a0p.Anchored = true
		a0p.CanCollide = false
		a0p.CanQuery = false
		a0p.Parent = Workspace
		local att0 = Instance.new("Attachment", a0p)
		att0.Name = "Att0"
		ropeAttach0Part = a0p

		local a1p = Instance.new("Part")
		a1p.Name = "LassoAttachA1"
		a1p.Size = Vector3.new(0.2, 0.2, 0.2)
		a1p.Transparency = 1
		a1p.Anchored = true
		a1p.CanCollide = false
		a1p.CanQuery = false
		a1p.Parent = Workspace
		local att1 = Instance.new("Attachment", a1p)
		att1.Name = "Att1"
		ropeAttach1Part = a1p

		local b = Instance.new("Beam")
		b.Name = "LassoEnergyBeam"
		b.Attachment0 = att0
		b.Attachment1 = att1
		b.Width0 = 0.42
		b.Width1 = 0.56
		b.LightEmission = 0.9
		b.FaceCamera = true
		b.Parent = a0p
		ropeBeam = b
	end

	if #loopRingParts == 0 then
		for i = 1, 6 do
			local seg = Instance.new("Part")
			seg.Name = "LassoLoopSeg_" .. i
			seg.Size = Vector3.new(0.26, 0.26, 2.2)
			seg.Anchored = true
			seg.CanCollide = false
			seg.CanQuery = false
			seg.CanTouch = false
			seg.CastShadow = false
			seg.Material = Enum.Material.Neon
			seg.Parent = Workspace
			table.insert(loopRingParts, seg)
		end
	end

	local delta = targetLoopPos - startPos
	local dist = math.max(0.2, delta.Magnitude)
	local mid = (startPos + targetLoopPos) * 0.5

	local bp = beamPart :: Part
	bp.Size = Vector3.new(dist, 0.26, 0.26)
	bp.Color = lassoCol
	bp.CFrame = CFrame.lookAt(mid, targetLoopPos) * CFrame.Angles(0, math.pi * 0.5, 0)

	if ropeAttach0Part and ropeAttach1Part and ropeBeam then
		ropeAttach0Part.Position = startPos
		ropeAttach1Part.Position = targetLoopPos
		ropeBeam.Color = ColorSequence.new(lassoCol, lassoSec)
		local t = os.clock() * 14
		ropeBeam.CurveSize0 = math.sin(t) * 1.4
		ropeBeam.CurveSize1 = math.cos(t) * 1.2
	end

	local spin = os.clock() * 5.2
	local radius = 2.65
	local segCount = #loopRingParts
	for i, seg in ipairs(loopRingParts) do
		local a = spin + ((i - 1) / segCount) * math.pi * 2
		local ringPos = targetLoopPos + Vector3.new(math.cos(a) * radius, math.sin(spin * 1.3 + i) * 0.2, math.sin(a) * radius)
		seg.Color = lassoCol
		seg.CFrame = CFrame.lookAt(ringPos, targetLoopPos) * CFrame.Angles(0, math.pi * 0.5, 0)
	end

	-- Active Digging Earth Dust + Lasso Spark VFX around the crate being pulled
	if not digVfxPart then
		local dp = Instance.new("Part")
		dp.Name = "LassoDigVFXPart"
		dp.Size = Vector3.new(3.2, 0.4, 3.2)
		dp.Transparency = 1
		dp.Anchored = true
		dp.CanCollide = false
		dp.CanQuery = false
		dp.CanTouch = false
		dp.Parent = Workspace
		digVfxPart = dp

		local dirt = Instance.new("ParticleEmitter")
		dirt.Name = "DigDirtEmitter"
		dirt.Rate = 30
		dirt.Lifetime = NumberRange.new(0.45, 0.9)
		dirt.Speed = NumberRange.new(8, 17)
		dirt.SpreadAngle = Vector2.new(58, 58)
		dirt.Acceleration = Vector3.new(0, -32, 0)
		dirt.EmissionDirection = Enum.NormalId.Top
		dirt.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(1, 0) })
		dirt.Color = ColorSequence.new(Color3.fromRGB(148, 106, 68), Color3.fromRGB(92, 66, 42))
		dirt.RotSpeed = NumberRange.new(-180, 180)
		dirt.Parent = dp
		digDirtEmitter = dirt

		local sparks = Instance.new("ParticleEmitter")
		sparks.Name = "DigSparkEmitter"
		sparks.Rate = 24
		sparks.Lifetime = NumberRange.new(0.3, 0.65)
		sparks.Speed = NumberRange.new(10, 22)
		sparks.SpreadAngle = Vector2.new(70, 70)
		sparks.Acceleration = Vector3.new(0, -14, 0)
		sparks.EmissionDirection = Enum.NormalId.Top
		sparks.LightEmission = 1
		sparks.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.38), NumberSequenceKeypoint.new(1, 0) })
		sparks.Color = ColorSequence.new(lassoCol, Color3.new(1, 1, 1))
		sparks.Parent = dp
		digSparkEmitter = sparks
	end
	if digVfxPart then
		digVfxPart.Position = Vector3.new(cratePos.X, math.max(0.4, cratePos.Y - 0.6), cratePos.Z)
		local activeRar = tostring(localPlayer:GetAttribute("ActivePullRarity") or "")
		local activeTag = tostring(localPlayer:GetAttribute("ActivePullVFXTag") or "")
		if activeTag == "CelestialGuardian" or activeRar == "Primordial" then
			if digSparkEmitter then
				local pulse = 0.5 + 0.5 * math.sin(os.clock() * 11)
				digSparkEmitter.Rate = math.floor(30 + pulse * 36)
				digSparkEmitter.Color = ColorSequence.new({
					ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 76, 240)),
					ColorSequenceKeypoint.new(0.5, Color3.fromRGB(170, 56, 255)),
					ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 204, 72)),
				})
			end
			-- Rhythmic capture resistance ring expansion
			local ringPart = digVfxPart:FindFirstChild("CelestialCapturePulseRing")
			if not ringPart then
				local rp = Instance.new("Part")
				rp.Name = "CelestialCapturePulseRing"
				rp.Shape = Enum.PartType.Cylinder
				rp.Color = Color3.fromRGB(224, 68, 255)
				rp.Material = Enum.Material.Neon
				rp.Anchored = true
				rp.CanCollide = false
				rp.CanQuery = false
				rp.CanTouch = false
				rp.CastShadow = false
				rp.Parent = digVfxPart
				ringPart = rp
			end
			if ringPart and ringPart:IsA("BasePart") then
				local wave = (os.clock() * 2.2) % 1
				local dia = 3.2 + wave * 7.5
				ringPart.Size = Vector3.new(0.14, dia, dia)
				ringPart.Transparency = 0.15 + wave * 0.82
				ringPart.CFrame = CFrame.new(cratePos.X, math.max(0.45, cratePos.Y - 0.35), cratePos.Z) * CFrame.Angles(0, 0, math.rad(90))
			end
		else
			if digSparkEmitter then
				digSparkEmitter.Color = ColorSequence.new(lassoCol, Color3.new(1, 1, 1))
			end
			local oldRing = digVfxPart:FindFirstChild("CelestialCapturePulseRing")
			if oldRing then
				oldRing:Destroy()
			end
		end
	end
end

local lastTapBoostAnimAt = 0

localPlayer.CharacterRemoving:Connect(function()
	destroyLassoRopeVisuals()
end)

local function updatePullingCharacterPose(cratePos: Vector3?)
	if not isPullActive or not cratePos then
		return
	end
	local char = localPlayer.Character
	local root = if char then char:FindFirstChild("HumanoidRootPart") else nil
	if not char or not root or not root:IsA("BasePart") then
		return
	end

	-- Face the crate smoothly while pulling (arm & upper-body pulling animations are applied via Motor6D.Transform on Stepped in VehicleAndTrailClient so they work cleanly both on foot AND while seated in vehicles/mounts!)
	local flatTarget = Vector3.new(cratePos.X, root.Position.Y, cratePos.Z)
	if (flatTarget - root.Position).Magnitude > 0.5 then
		root.CFrame = root.CFrame:Lerp(CFrame.lookAt(root.Position, flatTarget), 0.25)
	end
end

RunService.RenderStepped:Connect(function()
	if isPullActive and activeCratePos then
		updateBeam(activeCratePos)
		updatePullingCharacterPose(activeCratePos)
	else
		if beamPart then
			destroyLassoRopeVisuals()
		end
		updatePullingCharacterPose(nil)
	end
end)

Remotes.Get("ProfileSync").OnClientEvent:Connect(function(profile)
	if type(profile) == "table" and profile.equippedLasso then
		equippedLassoId = profile.equippedLasso
	end
end)

Remotes.Get("PullProgressSync").OnClientEvent:Connect(function(data)
	ensurePullUI()
	if not activePullGui then return end
	if data.active then
		isPullActive = true
		activeCratePos = data.cratePos
		localPlayer:SetAttribute("ClientPullingCrate", true)
		localPlayer:SetAttribute("ActivePullRarity", tostring(data.rarity or ""))
		local gw = Workspace:FindFirstChild("GameWorld")
		local cratesFolder = if gw then gw:FindFirstChild("ActiveCrates") else nil
		local crateInst = if cratesFolder and data.crateId then cratesFolder:FindFirstChild("Crate_" .. tostring(data.crateId)) else nil
		localPlayer:SetAttribute("ActivePullVFXTag", if crateInst then tostring(crateInst:GetAttribute("WildVFXTag") or "") else "")
		updatePullLayout()
		activePullGui.Enabled = true
		local weak = data.tooWeak == true
		if pullFillBar then
			pullFillBar.Size = UDim2.fromScale(math.clamp(data.progress or 0, 0, 1), 1)
			pullFillBar.BackgroundColor3 = if weak then Color3.fromRGB(255, 76, 68) else Color3.fromRGB(84, 245, 148)
		end
		if pullLabel then
			local pct = math.floor((data.progress or 0) * 100)
			if weak then
				pullLabel.Text = string.format("⚠️ LASSO TOO WEAK! [%s] %d%%", string.upper(tostring(data.rarity or "")), pct)
				pullLabel.TextColor3 = Color3.fromRGB(255, 118, 108)
			else
				pullLabel.Text = string.format("TAP FAST! [%s] %d%%", string.upper(tostring(data.rarity or "")), pct)
				pullLabel.TextColor3 = Color3.new(1, 1, 1)
			end
		end
		updateBeam(data.cratePos)
	else
		isPullActive = false
		activeCratePos = nil
		localPlayer:SetAttribute("ClientPullingCrate", false)
		activePullGui.Enabled = false
		updateBeam(nil)
	end
end)

local function toggleSlowMode()
	local nextState = not (localPlayer:GetAttribute("SlowMode") == true)
	isSlowMode = nextState
	localPlayer:SetAttribute("SlowMode", nextState)
	Remotes.Get("SetMovementState"):FireServer("SlowMode", nextState)
	local char = localPlayer.Character
	local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
	if hum and nextState
		and localPlayer:GetAttribute("FrozenByAdmin") ~= true
		and localPlayer:GetAttribute("OnTreadmill") ~= true
		and os.clock() >= (tonumber(localPlayer:GetAttribute("StunnedUntil")) or 0) then
		hum.WalkSpeed = GameConfig.SPEED.BASE_WALK_SPEED
	end
end

UserInputService.InputBegan:Connect(function(input, gp)
	if isPullActive and (input.KeyCode == Enum.KeyCode.Space or (not gp and (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch))) then
		lastTapBoostAnimAt = os.clock()
		localPlayer:SetAttribute("LastLassoTapAt", lastTapBoostAnimAt)
		Remotes.Get("LassoTapBoost"):FireServer()
		return
	end
	if gp then return end
	if input.KeyCode == Enum.KeyCode.LeftControl or input.KeyCode == Enum.KeyCode.RightControl then
		toggleSlowMode()
	end
end)

localPlayer.AttributeChanged:Connect(function(attr)
	if attr == "ToggleSlowModeRequest" then
		toggleSlowMode()
	end
end)

-- Smooth long parabolic Ragdoll / Knockback handler when tackled by Poacher or Boss
local lastKnockbackTick = 0
local lastTouchReportTick = 0

local function executeKnockback(knockVel: Vector3, stunDuration: number, isFromServer: boolean)
	local now = os.clock()
	if isFromServer and (now - lastKnockbackTick) < 0.55 then
		return
	end
	local char = localPlayer.Character
	local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
	local root = if char then char:FindFirstChild("HumanoidRootPart") else nil
	if not hum or hum.Health <= 0 or not root or not root:IsA("BasePart") then
		return
	end

	lastKnockbackTick = now
	hum.PlatformStand = true
	pcall(function()
		hum:ChangeState(Enum.HumanoidStateType.Physics)
	end)
	-- Lift slightly off ground so floor friction never kills frame-1 parabolic impulse
	root.CFrame = root.CFrame + Vector3.new(0, 1.1, 0)
	root.AssemblyLinearVelocity = knockVel
	root.AssemblyAngularVelocity = Vector3.new(-10, math.random(-8, 8), math.random(-8, 8))

	local att = Instance.new("Attachment")
	att.Name = "KnockbackThrustAtt"
	att.Parent = root
	local lv = Instance.new("LinearVelocity")
	lv.Name = "KnockbackLinearVel"
	lv.Attachment0 = att
	lv.MaxForce = 1e6
	lv.VectorVelocity = knockVel
	lv.RelativeTo = Enum.ActuatorRelativeTo.World
	lv.Parent = root
	Debris:AddItem(lv, 0.20)
	Debris:AddItem(att, 0.22)

	task.delay(tonumber(stunDuration) or 1.55, function()
		if hum.Parent then
			hum.PlatformStand = false
			pcall(function()
				hum:ChangeState(Enum.HumanoidStateType.GettingUp)
			end)
		end
	end)
end

Remotes.Get("PlayerKnockback").OnClientEvent:Connect(function(knockVel: Vector3, stunDuration: number)
	isPullActive = false
	activeCratePos = nil
	localPlayer:SetAttribute("ClientPullingCrate", false)
	if activePullGui then
		activePullGui.Enabled = false
	end
	updateBeam(nil)
	executeKnockback(knockVel, stunDuration, true)
end)

-- Low-overhead local contact detection (20 Hz throttled + cached folder) ONLY when carrying a crate & chased
local cachedActivePoachers: Instance? = nil
local poacherCheckAccum = 0
RunService.Heartbeat:Connect(function(dt: number)
	poacherCheckAccum += dt
	if poacherCheckAccum < 0.05 then
		return
	end
	poacherCheckAccum = 0

	local now = os.clock()
	if (now - lastKnockbackTick) <= 1.15 then
		return
	end
	if localPlayer:GetAttribute("GodMode") == true or localPlayer:GetAttribute("AdminGodMode") == true then
		return
	end
	local towedCount = tonumber(localPlayer:GetAttribute("TowedCrateCount")) or 0
	if towedCount <= 0 then
		return
	end
	local aggroCsv = tostring(localPlayer:GetAttribute("AggroBiomesCsv") or "")
	if aggroCsv == "" then
		return
	end
	local char = localPlayer.Character
	local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
	local root = if char then char:FindFirstChild("HumanoidRootPart") else nil
	if not hum or hum.Health <= 0 or not root or not root:IsA("BasePart") then
		return
	end
	if root.Position.Z <= GameConfig.WORLD.SAFE_ZONE_Z_MAX + 2 then
		return
	end

	if not cachedActivePoachers or not cachedActivePoachers.Parent then
		local gw = Workspace:FindFirstChild("GameWorld")
		cachedActivePoachers = if gw then gw:FindFirstChild("ActivePoachers") else nil
	end
	local activePoachers = cachedActivePoachers
	if not activePoachers then
		return
	end

	for _, poacherModel in ipairs(activePoachers:GetChildren()) do
		if poacherModel:IsA("Model") then
			local hitbox = poacherModel:FindFirstChild("HitboxTrigger")
			local poacherBiomeId = if hitbox then tostring(hitbox:GetAttribute("PoacherBiomeId") or "") else ""
			if poacherBiomeId == "" or not string.find(aggroCsv, "," .. poacherBiomeId .. ",", 1, true) then
				continue
			end

			local pRoot = poacherModel:FindFirstChild("HumanoidRootPart") or hitbox
			if pRoot and pRoot:IsA("BasePart") then
				local checkY = if hitbox and hitbox:IsA("BasePart") then hitbox.Position.Y else pRoot.Position.Y
				local maxDy = if hitbox and hitbox:IsA("BasePart") then (hitbox.Size.Y * 0.5 + 2.5) else 6.0
				local dy = math.abs(root.Position.Y - checkY)
				if dy <= maxDy then
					local isBoss = (hitbox and hitbox:GetAttribute("IsBoss") == true) == true
					local inBox = false
					if hitbox and hitbox:IsA("BasePart") then
						local localHit = hitbox.CFrame:PointToObjectSpace(root.Position)
						inBox = math.abs(localHit.X) <= (hitbox.Size.X * 0.5)
							and math.abs(localHit.Z) <= (hitbox.Size.Z * 0.5)
							and math.abs(localHit.Y) <= (hitbox.Size.Y * 0.5 + 0.5)
					end
					local catchRadius = (if hitbox then tonumber(hitbox:GetAttribute("CatchRadius")) else nil) or (if isBoss then 4.8 else 3.4)
					local xzDist = Vector2.new(root.Position.X - pRoot.Position.X, root.Position.Z - pRoot.Position.Z).Magnitude
					if inBox or xzDist <= catchRadius then
						if (now - lastTouchReportTick) >= 0.25 then
							lastTouchReportTick = now
							Remotes.Get("PlayerTouchedPoacher"):FireServer(poacherModel.Name)
						end
						break
					end
				end
			end
		end
	end
end)
