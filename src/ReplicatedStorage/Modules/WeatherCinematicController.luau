--!strict
-- WeatherCinematicController.luau
-- Dramatic 4.2-second live sky cutscene whenever BloodMoon, VoidStorm, or Aurora weather activates!
-- Features:
-- - BloodMoon: Silver Full Moon -> Eclipse Shockwave -> Ignites into Giant Crimson Blood Moon
-- - VoidStorm: Sky darkens -> 3 Giant Jagged Lightning Bolts rip across the sky with thunder & flash
-- - Aurora: Starry sky -> 5 Glowing 3D Aurora Borealis ribbons unfurl & wave across the heavens
-- Safe: respects Hatch Cinematic, includes Skip button, & guarantees clean gameplay camera restore.

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local SoundConfig = require(ReplicatedStorage.Config.SoundConfig)

local WeatherCinematicController = {}

local GUI_NAME = "WeatherEventCinematicGui"
local activeGen = 0
local isPlaying = false

type WeatherMeta = {
	title: string,
	subtitle: string,
	accent: Color3,
	flashColor: Color3,
	climaxTime: number,
	duration: number,
	climaxSfx: string,
	introSfx: string,
}

local WEATHER_META: { [string]: WeatherMeta } = {
	BloodMoon = {
		title = "BLOOD MOON RISES",
		subtitle = "The moon bleeds crimson across the sanctuary sky!",
		accent = Color3.fromRGB(255, 64, 78),
		flashColor = Color3.fromRGB(220, 28, 42),
		climaxTime = 1.15,
		duration = 4.3,
		introSfx = SoundConfig.VEHICLE_PRIMORDIAL.EnergyHum,
		climaxSfx = SoundConfig.VEHICLE_PRIMORDIAL.BoostBurn,
	},
	VoidStorm = {
		title = "VOID STORM UNLEASHED",
		subtitle = "Lightning shatters the clouds — storm energy surges!",
		accent = Color3.fromRGB(168, 128, 255),
		flashColor = Color3.fromRGB(214, 228, 255),
		climaxTime = 0.85,
		duration = 4.1,
		introSfx = SoundConfig.VEHICLE_PRIMORDIAL.Summon,
		climaxSfx = SoundConfig.SFX.PoacherCatch,
	},
	Aurora = {
		title = "AURORA BOREALIS AWAKENS",
		subtitle = "Celestial ribbons shimmer across the starry heavens!",
		accent = Color3.fromRGB(84, 248, 214),
		flashColor = Color3.fromRGB(118, 255, 232),
		climaxTime = 0.95,
		duration = 4.3,
		introSfx = SoundConfig.VEHICLE_PRIMORDIAL.Summon,
		climaxSfx = SoundConfig.VEHICLE_PRIMORDIAL.EnergyHum,
	},
}

local function playSfx(soundId: string, volume: number, speed: number?)
	pcall(function()
		local snd = Instance.new("Sound")
		snd.SoundId = soundId
		snd.Volume = volume
		snd.PlaybackSpeed = speed or 1.0
		local sfxGroup = SoundService:FindFirstChild(SoundConfig.GROUPS.SFX)
		if sfxGroup and sfxGroup:IsA("SoundGroup") then
			snd.SoundGroup = sfxGroup
		end
		snd.Parent = SoundService
		snd:Play()
		Debris:AddItem(snd, 4.5)
	end)
end

local function makePart(parent: Instance, size: Vector3, cf: CFrame, col: Color3, mat: Enum.Material, shape: Enum.PartType?, transp: number?): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = mat
	p.Color = col
	p.Transparency = transp or 0
	p.Size = size
	if shape then
		p.Shape = shape
	end
	p.CFrame = cf
	p.Parent = parent
	return p
end

local function spawnJaggedBolt(parent: Instance, startPos: Vector3, endPos: Vector3, col: Color3): { Part }
	local parts: { Part } = {}
	local segs = 9
	local prev = startPos
	for i = 1, segs do
		local frac = i / segs
		local target = startPos:Lerp(endPos, frac)
		if i < segs then
			target += Vector3.new(math.random(-14, 14), math.random(-4, 4), math.random(-14, 14))
		end
		local diff = target - prev
		local len = math.max(0.5, diff.Magnitude)
		local mid = prev + diff * 0.5
		local cf = CFrame.lookAt(mid, target)
		table.insert(parts, makePart(parent, Vector3.new(1.5, 1.5, len + 0.5), cf, Color3.fromRGB(244, 248, 255), Enum.Material.Neon, nil, 0))
		table.insert(parts, makePart(parent, Vector3.new(3.8, 3.8, len + 0.8), cf, col, Enum.Material.Neon, nil, 0.5))
		prev = target
	end
	return parts
end

function WeatherCinematicController.IsPlaying(): boolean
	return isPlaying
end

function WeatherCinematicController.Play(weatherId: string, onClimax: (() -> ())?)
	local meta = WEATHER_META[weatherId]
	if not meta then
		if onClimax then onClimax() end
		return
	end

	local localPlayer = Players.LocalPlayer
	if not localPlayer then
		if onClimax then onClimax() end
		return
	end
	local playerGui = localPlayer:FindFirstChildOfClass("PlayerGui")
	-- Do not interrupt an active Crate Hatch Cinematic; apply weather lighting immediately instead
	if playerGui and playerGui:FindFirstChild("CrateHatchCinematicGui") then
		if onClimax then onClimax() end
		return
	end

	activeGen += 1
	local myGen = activeGen
	isPlaying = true

	local climaxFired = false
	local function fireClimaxOnce()
		if not climaxFired then
			climaxFired = true
			if onClimax then
				pcall(onClimax)
			end
		end
	end

	local cam = Workspace.CurrentCamera
	if not cam or not playerGui then
		fireClimaxOnce()
		isPlaying = false
		return
	end

	-- Snapshot gameplay camera safely
	local rawCamType = cam.CameraType
	local origCamType = if rawCamType == Enum.CameraType.Scriptable or rawCamType == Enum.CameraType.Fixed
		then Enum.CameraType.Custom
		else rawCamType
	local origCamSubject = cam.CameraSubject
	local origFOV = if cam.FieldOfView >= 60 and cam.FieldOfView <= 90 then cam.FieldOfView else 70

	local char = localPlayer.Character
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	local originPos = if hrp then (hrp.Position + Vector3.new(0, 6, 0)) else cam.CFrame.Position
	local lookFlat = Vector3.new(cam.CFrame.LookVector.X, 0, cam.CFrame.LookVector.Z)
	if lookFlat.Magnitude < 0.05 then
		lookFlat = Vector3.new(0, 0, -1)
	else
		lookFlat = lookFlat.Unit
	end

	-- Sky anchor 165 studs ahead and 96 studs up in the sky
	local skyCenter = originPos + lookFlat * 165 + Vector3.new(0, 96, 0)
	local startCamCF = CFrame.lookAt(originPos + Vector3.new(0, 2, 0), originPos + lookFlat * 100 + Vector3.new(0, 14, 0))
	local skyCamCF = CFrame.lookAt(originPos + Vector3.new(0, 6, 0), skyCenter)

	-- Build Temporary 3D Sky Spectacle Folder
	local vfxFolder = Instance.new("Folder")
	vfxFolder.Name = "TempWeatherCinematicVFX"
	vfxFolder.Parent = Workspace

	-- Build Cinematic Overlay GUI (Letterbox bars, Flash, Dramatic Title, Skip Pill)
	local oldGui = playerGui:FindFirstChild(GUI_NAME)
	if oldGui then oldGui:Destroy() end

	local gui = Instance.new("ScreenGui")
	gui.Name = GUI_NAME
	gui.IgnoreGuiInset = true
	gui.ScreenInsets = Enum.ScreenInsets.None
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 32
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = playerGui

	local topBar = Instance.new("Frame")
	topBar.Size = UDim2.new(1, 0, 0, 58)
	topBar.Position = UDim2.fromOffset(0, -60)
	topBar.BackgroundColor3 = Color3.new(0, 0, 0)
	topBar.BorderSizePixel = 0
	topBar.ZIndex = 5
	topBar.Parent = gui

	local botBar = Instance.new("Frame")
	botBar.AnchorPoint = Vector2.new(0, 1)
	botBar.Size = UDim2.new(1, 0, 0, 58)
	botBar.Position = UDim2.new(0, 0, 1, 60)
	botBar.BackgroundColor3 = Color3.new(0, 0, 0)
	botBar.BorderSizePixel = 0
	botBar.ZIndex = 5
	botBar.Parent = gui

	local flashFrame = Instance.new("Frame")
	flashFrame.Size = UDim2.fromScale(1, 1)
	flashFrame.BackgroundColor3 = meta.flashColor
	flashFrame.BackgroundTransparency = 1
	flashFrame.BorderSizePixel = 0
	flashFrame.ZIndex = 4
	flashFrame.Parent = gui

	local titleWrap = Instance.new("Frame")
	titleWrap.AnchorPoint = Vector2.new(0.5, 1)
	titleWrap.Position = UDim2.new(0.5, 0, 1, -74)
	titleWrap.Size = UDim2.new(0.86, 0, 0, 74)
	titleWrap.BackgroundTransparency = 1
	titleWrap.Visible = false
	titleWrap.ZIndex = 6
	titleWrap.Parent = gui

	local titleLbl = Instance.new("TextLabel")
	titleLbl.Size = UDim2.new(1, 0, 0, 44)
	titleLbl.BackgroundTransparency = 1
	titleLbl.Text = meta.title
	titleLbl.Font = Enum.Font.FredokaOne
	titleLbl.TextScaled = true
	titleLbl.TextColor3 = meta.accent
	titleLbl.ZIndex = 7
	titleLbl.Parent = titleWrap
	local tStroke = Instance.new("UIStroke")
	tStroke.Thickness = 3
	tStroke.Color = Color3.new(0, 0, 0)
	tStroke.Parent = titleLbl

	local subLbl = Instance.new("TextLabel")
	subLbl.Position = UDim2.fromOffset(0, 44)
	subLbl.Size = UDim2.new(1, 0, 0, 24)
	subLbl.BackgroundTransparency = 1
	subLbl.Text = meta.subtitle
	subLbl.Font = Enum.Font.GothamBold
	subLbl.TextSize = 15
	subLbl.TextColor3 = Color3.fromRGB(242, 246, 255)
	subLbl.ZIndex = 7
	subLbl.Parent = titleWrap
	local sStroke = Instance.new("UIStroke")
	sStroke.Thickness = 1.6
	sStroke.Color = Color3.new(0, 0, 0)
	sStroke.Parent = subLbl

	local skipBtn = Instance.new("TextButton")
	skipBtn.AnchorPoint = Vector2.new(1, 1)
	skipBtn.Position = UDim2.new(1, -18, 1, -12)
	skipBtn.Size = UDim2.fromOffset(92, 32)
	skipBtn.BackgroundColor3 = Color3.fromRGB(22, 26, 38)
	skipBtn.BackgroundTransparency = 0.15
	skipBtn.Text = "Skip >>"
	skipBtn.Font = Enum.Font.GothamBold
	skipBtn.TextSize = 13
	skipBtn.TextColor3 = Color3.fromRGB(230, 238, 255)
	skipBtn.ZIndex = 10
	skipBtn.Parent = gui
	local sc = Instance.new("UICorner")
	sc.CornerRadius = UDim.new(0, 8)
	sc.Parent = skipBtn
	local ss = Instance.new("UIStroke")
	ss.Thickness = 1.5
	ss.Color = meta.accent
	ss.Transparency = 0.3
	ss.Parent = skipBtn

	-- Slide in letterbox bars
	TweenService:Create(topBar, TweenInfo.new(0.45, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {
		Position = UDim2.fromOffset(0, 0),
	}):Play()
	TweenService:Create(botBar, TweenInfo.new(0.45, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {
		Position = UDim2.new(0, 0, 1, 0),
	}):Play()

	-- Build Weather-Specific 3D Sky Props
	local moonOrb: Part? = nil
	local moonHalo: Part? = nil
	local shockRing1: Part? = nil
	local shockRing2: Part? = nil
	local moonEmbers: ParticleEmitter? = nil
	local auroraRibbons: { { part: Part, baseCF: CFrame, idx: number } } = {}
	local stormBoltTimes = { 0.85, 1.48, 2.15 }
	local stormBoltsFired = { false, false, false }
	local stormBoltParts: { { parts: { Part }, born: number } } = {}

	local skyFacingCF = CFrame.lookAt(skyCenter, originPos)

	if weatherId == "BloodMoon" then
		-- Starts as a pale silver-white Full Moon, then transforms into a glowing Crimson Blood Moon at climax!
		moonOrb = makePart(vfxFolder, Vector3.new(26, 26, 26), skyFacingCF, Color3.fromRGB(238, 242, 255), Enum.Material.Neon, Enum.PartType.Ball, 0)
		moonHalo = makePart(vfxFolder, Vector3.new(34, 34, 34), skyFacingCF, Color3.fromRGB(210, 224, 255), Enum.Material.Neon, Enum.PartType.Ball, 0.72)
		shockRing1 = makePart(vfxFolder, Vector3.new(2, 2, 0.6), skyFacingCF, Color3.fromRGB(255, 58, 72), Enum.Material.Neon, Enum.PartType.Cylinder, 1)
		shockRing2 = makePart(vfxFolder, Vector3.new(2, 2, 0.6), skyFacingCF, Color3.fromRGB(185, 18, 36), Enum.Material.Neon, Enum.PartType.Cylinder, 1)
		local em = Instance.new("ParticleEmitter")
		em.Color = ColorSequence.new(Color3.fromRGB(255, 72, 82), Color3.fromRGB(160, 16, 28))
		em.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.8), NumberSequenceKeypoint.new(1, 0) })
		em.Lifetime = NumberRange.new(1.4, 2.4)
		em.Speed = NumberRange.new(12, 26)
		em.SpreadAngle = Vector2.new(180, 180)
		em.Rate = 0
		em.LightEmission = 1
		em.Parent = moonOrb
		moonEmbers = em
	elseif weatherId == "Aurora" then
		local ribbonColors = {
			Color3.fromRGB(64, 255, 184),
			Color3.fromRGB(56, 224, 255),
			Color3.fromRGB(132, 118, 255),
			Color3.fromRGB(72, 255, 220),
			Color3.fromRGB(178, 96, 255),
		}
		for i = 1, 5 do
			local offX = (i - 3) * 28
			local offY = math.abs(i - 3) * 6 - 4
			local offZ = (i % 2) * 14
			local rCF = skyFacingCF * CFrame.new(offX, offY, offZ) * CFrame.Angles(0, 0, math.rad((i - 3) * 8))
			local rb = makePart(vfxFolder, Vector3.new(4, 18, 1.2), rCF, ribbonColors[i], Enum.Material.Neon, nil, 1)
			table.insert(auroraRibbons, { part = rb, baseCF = rCF, idx = i })
		end
	end

	playSfx(meta.introSfx, 0.35, 0.95)

	local skipped = false
	local finished = false
	local renderConn: RBXScriptConnection? = nil

	local function cleanup()
		if finished then
			return
		end
		finished = true
		fireClimaxOnce()
		if renderConn then
			renderConn:Disconnect()
			renderConn = nil
		end
		if vfxFolder.Parent then
			vfxFolder:Destroy()
		end
		if gui.Parent then
			gui:Destroy()
		end

		local curCam = Workspace.CurrentCamera
		if curCam then
			curCam.CameraType = origCamType
			curCam.FieldOfView = origFOV
			local curChar = localPlayer.Character
			local curHum = if curChar then curChar:FindFirstChildOfClass("Humanoid") else nil
			if curHum then
				curCam.CameraSubject = curHum
			elseif origCamSubject and origCamSubject.Parent then
				curCam.CameraSubject = origCamSubject
			end
		end
		if activeGen == myGen then
			isPlaying = false
		end
		task.defer(function()
			if not isPlaying then
				local c = Workspace.CurrentCamera
				if c and c.CameraType == Enum.CameraType.Scriptable then
					c.CameraType = Enum.CameraType.Custom
				end
			end
		end)
	end

	skipBtn.MouseButton1Click:Connect(function()
		skipped = true
		cleanup()
	end)

	local startClock = os.clock()
	local shakeMag = 0

	renderConn = RunService.RenderStepped:Connect(function(dt: number)
		if finished or skipped or activeGen ~= myGen then
			cleanup()
			return
		end
		local elapsed = os.clock() - startClock
		if elapsed >= meta.duration then
			cleanup()
			return
		end

		local curCam = Workspace.CurrentCamera
		if curCam then
			curCam.CameraType = Enum.CameraType.Scriptable
			-- Smoothly pan up toward the sky spectacle
			local panAlpha = math.clamp(elapsed / 0.95, 0, 1)
			local easedPan = 1 - math.pow(1 - panAlpha, 3)
			local baseCF = startCamCF:Lerp(skyCamCF, easedPan)

			-- Fade out smoothly back toward player view in the final 0.55s
			local tailStart = meta.duration - 0.55
			if elapsed > tailStart then
				local outAlpha = math.clamp((elapsed - tailStart) / 0.55, 0, 1)
				baseCF = skyCamCF:Lerp(startCamCF, outAlpha * outAlpha)
			end

			if shakeMag > 0.01 then
				shakeMag = math.max(0, shakeMag - dt * 4.5)
				baseCF = baseCF * CFrame.new(
					(math.random() - 0.5) * shakeMag,
					(math.random() - 0.5) * shakeMag,
					0
				)
			end
			curCam.CFrame = baseCF
			curCam.FieldOfView = origFOV - easedPan * 8
		end

		-- Trigger Climax moment
		if not climaxFired and elapsed >= meta.climaxTime then
			fireClimaxOnce()
			playSfx(meta.climaxSfx, 0.55, if weatherId == "BloodMoon" then 0.78 else 1.0)
			shakeMag = if weatherId == "Aurora" then 0.35 else 1.35
			flashFrame.BackgroundTransparency = if weatherId == "VoidStorm" then 0.25 else 0.48
			TweenService:Create(flashFrame, TweenInfo.new(0.65, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				BackgroundTransparency = 1,
			}):Play()

			titleWrap.Visible = true
			titleWrap.Position = UDim2.new(0.5, 0, 1, -54)
			TweenService:Create(titleWrap, TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
				Position = UDim2.new(0.5, 0, 1, -74),
			}):Play()

			if weatherId == "BloodMoon" and moonOrb and moonHalo then
				TweenService:Create(moonOrb, TweenInfo.new(0.7, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
					Color = Color3.fromRGB(228, 22, 34),
					Size = Vector3.new(38, 38, 38),
				}):Play()
				TweenService:Create(moonHalo, TweenInfo.new(0.8, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
					Color = Color3.fromRGB(255, 42, 54),
					Size = Vector3.new(54, 54, 54),
					Transparency = 0.62,
				}):Play()
				if moonEmbers then
					moonEmbers.Rate = 75
					moonEmbers:Emit(40)
				end
				if shockRing1 then
					shockRing1.Transparency = 0.15
					shockRing1.CFrame = skyFacingCF * CFrame.Angles(0, math.rad(90), 0)
					TweenService:Create(shockRing1, TweenInfo.new(1.1, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {
						Size = Vector3.new(0.6, 130, 130),
						Transparency = 1,
					}):Play()
				end
				if shockRing2 then
					shockRing2.Transparency = 0.25
					shockRing2.CFrame = skyFacingCF * CFrame.Angles(0, math.rad(90), 0)
					TweenService:Create(shockRing2, TweenInfo.new(1.45, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {
						Size = Vector3.new(0.6, 165, 165),
						Transparency = 1,
					}):Play()
				end
			end
		end

		-- Ongoing per-frame animations for Aurora & VoidStorm
		if weatherId == "Aurora" and climaxFired then
			local aElapsed = elapsed - meta.climaxTime
			local grow = math.clamp(aElapsed / 1.1, 0, 1)
			for _, rb in ipairs(auroraRibbons) do
				local wave = math.sin(elapsed * 2.2 + rb.idx * 1.1)
				rb.part.Size = Vector3.new(4 + grow * 78, 18 + grow * 22 + wave * 4, 1.4)
				rb.part.Transparency = 1 - grow * 0.62
				rb.part.CFrame = rb.baseCF * CFrame.new(0, wave * 5, 0) * CFrame.Angles(0, math.rad(wave * 10), 0)
			end
		elseif weatherId == "VoidStorm" then
			for i, bTime in ipairs(stormBoltTimes) do
				if not stormBoltsFired[i] and elapsed >= bTime then
					stormBoltsFired[i] = true
					local xOff = (i - 2) * 44 + math.random(-12, 12)
					local topPt = (skyFacingCF * CFrame.new(xOff, 68, 0)).Position
					local botPt = (skyFacingCF * CFrame.new(xOff + math.random(-18, 18), -52, 0)).Position
					local col = if i % 2 == 0 then Color3.fromRGB(168, 108, 255) else Color3.fromRGB(118, 224, 255)
					local parts = spawnJaggedBolt(vfxFolder, topPt, botPt, col)
					table.insert(stormBoltParts, { parts = parts, born = elapsed })
					shakeMag = 1.4
					flashFrame.BackgroundTransparency = 0.32
					TweenService:Create(flashFrame, TweenInfo.new(0.38, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
						BackgroundTransparency = 1,
					}):Play()
					if i > 1 then
						playSfx(SoundConfig.SFX.PoacherCatch, 0.45, 0.85 + math.random() * 0.25)
					end
				end
			end
			for i = #stormBoltParts, 1, -1 do
				local entry = stormBoltParts[i]
				local age = elapsed - entry.born
				if age >= 0.45 then
					for _, p in ipairs(entry.parts) do
						p:Destroy()
					end
					table.remove(stormBoltParts, i)
				else
					local tr = math.clamp(age / 0.45, 0, 1)
					for _, p in ipairs(entry.parts) do
						p.Transparency = tr
					end
				end
			end
		end
	end)
end

return WeatherCinematicController
