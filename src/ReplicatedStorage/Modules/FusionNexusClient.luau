--!nonstrict
-- The shared station is anchored. Each client poses its own cosmetic copy of the moving parts.
local CollectionService = game:GetService("CollectionService")
local ContentProvider = game:GetService("ContentProvider")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local GameConfig = require(ReplicatedStorage.Config.GameConfig)
local SoundConfig = require(ReplicatedStorage.Config.SoundConfig)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local AnimalVisualBuilder = require(script.Parent.AnimalVisualBuilder)
local GameplaySFX = require(script.Parent.GameplaySFX)

local Fusion = {}
local player = Players.LocalPlayer
local CYAN = Color3.fromRGB(0, 229, 255)
local VIOLET = Color3.fromRGB(147, 51, 255)
local WHITE = Color3.fromRGB(174, 250, 255)
local ERROR = Color3.fromRGB(255, 91, 113)
local CHARGE_END = 1.25
local MERGE_END = 3.0
local RESULT_END = 4.70
local END_TIME = 5.45
local FX_RADIUS = 95
local PHASE_AUDIO = {
	Charging = {
		{ "ChargeRise", SoundConfig.VEHICLE_PRIMORDIAL.Summon, 0.78, 1.46 },
		{ "StabilizerLock", SoundConfig.SFX.LassoExtract, 0.32, 1.16 },
	},
	Merging = {
		{ "FusionSurge", SoundConfig.VEHICLE_PRIMORDIAL.Boost, 0.76, 0.98 },
		{ "FusionReactor", SoundConfig.VEHICLE_PRIMORDIAL.EnergyHum, 0.38, 1.15 },
	},
	ResultReveal = {
		{ "FusionImpact", SoundConfig.SFX.DangerPulse, 0.43, 1.18 },
		{ "FusionSuccess", SoundConfig.SFX.HatchReveal, 0.72, 1.05 },
	},
	Cooldown = {
		{ "ReactorRelease", SoundConfig.VEHICLE_PRIMORDIAL.Brake, 0.24, 1.14 },
	},
}
local station
local request
local sequence
local shot
local selectionKey = ""
local menuOpen = false
local errorUntil = 0
local previews = {}
local previewParts = {}
local selectionCount = 0
local result
local phase = "Idle"
local accumulated = 0

local function sound(id, volume, speed)
	if type(id) == "string" and id ~= "" then
		GameplaySFX.Play(id, volume, speed, nil, "FusionNexus")
	end
end

local function clearPreviews()
	for _, entry in previews do entry.model:Destroy() end
	table.clear(previews)
	table.clear(previewParts)
	selectionKey = ""
	selectionCount = 0
end

local function clearResult()
	if result then result:Destroy(); result = nil end
end

local function stopPhaseAudio(machine)
	for _, cue in machine.playingCues do
		if cue.Parent then cue:Destroy() end
	end
	table.clear(machine.playingCues)
end

local function stopCamera()
	local active = shot
	shot = nil
	if not active then return end
	active.gui:Destroy()
	for gui, wasEnabled in active.hidden do
		if gui.Parent then gui.Enabled = wasEnabled end
	end
	if Workspace.CurrentCamera == active.camera and active.camera.CameraType == Enum.CameraType.Scriptable then
		active.camera.CFrame = active.frame
		active.camera.Focus = active.focus
		active.camera.FieldOfView = active.fov
		active.camera.CameraSubject = active.subject
		active.camera.CameraType = active.kind
	end
	if active.controls then active.controls:Enable() end
end

local function finish()
	if station then
		stopPhaseAudio(station)
		station.hum.Volume = 0.13
	end
	stopCamera()
	clearPreviews()
	clearResult()
	sequence = nil
end

local function anchor(parent, name, cf)
	local p = Instance.new("Part")
	p.Name = name
	p.Size = Vector3.one * 0.1
	p.CFrame = cf
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Transparency = 1
	p.Parent = parent
	local a = Instance.new("Attachment")
	a.Parent = p
	return p, a
end

local function beam(parent, a, b, width, transparency)
	local v = Instance.new("Beam")
	v.Attachment0 = a
	v.Attachment1 = b
	v.FaceCamera = true
	v.Width0 = width
	v.Width1 = width * 0.63
	v.LightEmission = 1
	v.Transparency = NumberSequence.new(transparency)
	v.Color = ColorSequence.new(CYAN, WHITE)
	v.Enabled = false
	v.Parent = parent
	return v
end

local function attach(model)
	if station or not model:IsA("Model") or not model:IsDescendantOf(Workspace) then return end
	local base = model:FindFirstChild("NexusOrigin")
	if not base then return end
	local fx = Instance.new("Folder")
	fx.Name = "LocalFusionEffects"
	fx.Parent = model
	local s = model:GetAttribute("NexusScale") or 1
	local cf = base.CFrame
	local function at(v) return cf * CFrame.new(v * s) end
	local center, centerAttachment = anchor(fx, "CoreEnergyTarget", at(Vector3.new(0, 3.62, 0)))
	local bright = Instance.new("PointLight")
	bright.Color = CYAN
	bright.Range = 12
	bright.Brightness = 0.45
	bright.Parent = center
	local arms = {}
	local fusionBeams = {}
	for _, tag in { "TL", "TR", "BL", "BR" } do
		local group = model:FindFirstChild("Arm" .. tag)
		if group then
			local sx = if tag:sub(2) == "L" then -1 else 1
			local sy = if tag:sub(1, 1) == "T" then 1 else -1
			local tip, attachment = anchor(fx, "StabilizerBeam" .. tag, group:GetPivot())
			table.insert(arms, {
				model = group, rest = group:GetPivot(), tip = tip,
				direction = cf:VectorToWorldSpace(Vector3.new(-sx, -sy, 0).Unit),
			})
			table.insert(fusionBeams, beam(fx, attachment, centerAttachment, 0.19, 0.19))
		end
	end
	local scans = {}
	local inputs = { Vector3.new(-3.72, 0.84, 2.0), Vector3.new(3.72, 0.84, 2.0) }
	for i, pos in inputs do
		local _, a = anchor(fx, "Input" .. i, at(pos))
		local _, top = anchor(fx, "Scanner" .. i, at(pos + Vector3.new(0, 1.22, 0)))
		scans[i] = beam(fx, top, a, 0.26, 0.58)
		table.insert(fusionBeams, beam(fx, a, centerAttachment, 0.25, 0.23))
	end
	local output = Vector3.new(0, 0.79, 2.33)
	local _, outputAttachment = anchor(fx, "Output", at(output))
	local _, aboveOutput = anchor(fx, "Hologram", at(output + Vector3.new(0, 2.55, 0)))
	local hologram = beam(fx, aboveOutput, outputAttachment, 1.12, 0.76)
	local sparks = Instance.new("ParticleEmitter")
	sparks.Name = "VoxelMaterialization"
	sparks.Texture = "rbxassetid://14032952906" -- Existing Wild Rescue VFX texture.
	sparks.Rate = 0
	sparks.Lifetime = NumberRange.new(0.23, 0.56)
	sparks.Speed = NumberRange.new(3, 8)
	sparks.SpreadAngle = Vector2.new(155, 155)
	sparks.LightEmission = 1
	sparks.Size = NumberSequence.new(0.15, 0)
	sparks.Parent = outputAttachment
	local stream = sparks:Clone()
	stream.Name = "ReactorMotes"
	stream.Lifetime = NumberRange.new(0.24, 0.43)
	stream.Speed = NumberRange.new(0.6, 2.0)
	stream.Rate = 1
	stream.Enabled = false
	stream.Parent = centerAttachment
	local ring = model:FindFirstChild("Ring")
	local core = model:FindFirstChild("Core")
	local orbit = model:FindFirstChild("Orbit")
	local pulse = orbit and orbit:Clone()
	local pulseParts = {}
	if pulse then
		pulse.Name = "ResultShockwave"
		for _, p in pulse:GetDescendants() do
			if p:IsA("BasePart") then p.Transparency = 1; table.insert(pulseParts, p) end
		end
		pulse.Parent = fx
	end
	local motes = {}
	for i = 1, 6 do
		local p = anchor(fx, "FusionMote" .. i, cf)
		p.Material = Enum.Material.Neon
		p.Size = Vector3.one * 0.15
		table.insert(motes, p)
	end
	local hum = Instance.new("Sound")
	hum.Name = "ReactorHum"
	hum.SoundId = SoundConfig.VEHICLE_PRIMORDIAL.EngineIdle
	hum.Volume = 0.13
	hum.Looped = true
	hum.RollOffMaxDistance = 46
	hum.RollOffMinDistance = 7
	local soundGroup = SoundService:FindFirstChild(SoundConfig.GROUPS.SFX)
	if soundGroup and soundGroup:IsA("SoundGroup") then hum.SoundGroup = soundGroup end
	hum.Parent = center
	local phaseCues, toPreload = {}, {}
	for state, definitions in PHASE_AUDIO do
		local cues = {}
		phaseCues[state] = cues
		for _, definition in definitions do
			table.insert(cues, definition)
			local preview = Instance.new("Sound")
			preview.SoundId = definition[2]
			table.insert(toPreload, preview)
		end
	end
	task.defer(function()
		if center.Parent then
			pcall(function() ContentProvider:PreloadAsync(toPreload) end)
		end
		for _, preview in toPreload do preview:Destroy() end
	end)
	local tint, conduits = {}, {}
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") and p:GetAttribute("NexusTint") then
			local order = tonumber(p.Name:match("^NX_Conduit(%d+)"))
			if order then conduits[p] = (order - 1) % 5 else table.insert(tint, p) end
		end
	end
	station = {
		model = model, fx = fx, cf = cf, scale = s, at = at, core = core, ring = ring, orbit = orbit,
		arms = arms, center = center, light = bright, sparks = sparks, stream = stream, pulse = pulse,
		pulseParts = pulseParts, motes = motes,
		fusionBeams = fusionBeams, scans = scans, inputs = inputs, output = output, hologram = hologram,
		tint = tint, conduits = conduits, hum = hum, status = model:FindFirstChild("State", true),
		phaseCues = phaseCues, playingCues = {},
		spin = 0, shellSpin = 0, enabled = false,
	}
	phase = ""
end

local function detach(model)
	if not station or station.model ~= model then return end
	finish()
	station.fx:Destroy()
	station = nil
end

for _, model in CollectionService:GetTagged("FusionNexusX") do attach(model) end
CollectionService:GetInstanceAddedSignal("FusionNexusX"):Connect(attach)
CollectionService:GetInstanceRemovedSignal("FusionNexusX"):Connect(detach)

local function positionPreview(model, cf, maxSize, parent)
	local size = model:GetExtentsSize()
	local longest = math.max(size.X, size.Y, size.Z)
	if longest <= 0 then model:Destroy(); return nil end
	model:ScaleTo(model:GetScale() * maxSize / longest)
	model:PivotTo(CFrame.identity)
	local box, bounds = model:GetBoundingBox()
	local offset = CFrame.new(-box.X, -(box.Y - bounds.Y / 2), -box.Z)
	model:PivotTo(cf * offset)
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") then
			p.Anchored = true
			p.CanCollide = false
			p.CanTouch = false
			p.CanQuery = false
		end
	end
	model.Parent = parent
	return offset
end

function Fusion.SetMenuVisible(visible)
	menuOpen = visible
	if not visible then
		if request and not sequence then request.cinematic = false end
		if not request and not sequence then clearPreviews() end
	end
end

function Fusion.SetSelection(animals, slots)
	if sequence or request or not station or not menuOpen then return end
	local filled = {}
	for i = 1, 3 do
		local uid = slots[i]
		local data = uid and animals[uid]
		if data then table.insert(filled, data) end
	end
	local key = table.concat({ slots[1] or "", slots[2] or "", slots[3] or "" }, "|")
	if key == selectionKey then return end
	clearPreviews()
	selectionKey = key
	selectionCount = #filled
	for i = 1, math.min(#filled, 2) do
		local pet = filled[i]
		local model = AnimalVisualBuilder.BuildViewportAnimalClone(pet.speciesId, pet.mutation)
		local offset = positionPreview(model, station.at(station.inputs[i]), 2.4, station.fx)
		if offset then
			table.insert(previews, { model = model, offset = offset, input = station.inputs[i] })
			for _, part in model:GetDescendants() do
				if part:IsA("BasePart") then table.insert(previewParts, { part, part.Transparency }) end
			end
		end
	end
	if #previews > 0 then sound(SoundConfig.SFX.LassoCatchChime, 0.28, 1.18) end
end

function Fusion.Submit(uids, settings)
	if request or sequence then return false end
	local token = HttpService:GenerateGUID(false)
	request = {
		token = token, sent = os.clock(),
		cinematic = not settings or settings.hatchCutsceneEnabled ~= false,
		lowVFX = (settings and (settings.lowVFX == true or settings.graphicsQuality == "Low"))
			or player:GetAttribute("LocalOverride_graphicsQuality") == "Low",
	}
	Remotes.Get("RequestMergeAnimals"):FireServer(uids, token)
	return true
end

local function startCamera()
	local cam = Workspace.CurrentCamera
	local pg = player:FindFirstChildOfClass("PlayerGui")
	local character = player.Character
	local rootPart = character and character:FindFirstChild("HumanoidRootPart")
	if not pg or not cam or not rootPart or cam.CameraType == Enum.CameraType.Scriptable
		or (rootPart.Position - station.cf.Position).Magnitude > 32 then return end
	local gui = Instance.new("ScreenGui")
	gui.Name = "NexusCinematicControl"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.ScreenInsets = Enum.ScreenInsets.None
	gui.ClipToDeviceSafeArea = false
	gui.DisplayOrder = 120
	gui.Parent = pg
	local hidden = {}
	for _, overlay in pg:GetChildren() do
		if overlay:IsA("ScreenGui") and overlay ~= gui and overlay.Enabled
			and overlay.Name ~= "TouchGui" and overlay.Name ~= "BubbleChat" then
			hidden[overlay] = true
			overlay.Enabled = false
		end
	end
	for _, bottom in { false, true } do
		local bar = Instance.new("Frame")
		bar.Name = if bottom then "LetterboxBottom" else "LetterboxTop"
		bar.AnchorPoint = Vector2.new(0.5, if bottom then 1 else 0)
		bar.Position = UDim2.new(0.5, 0, if bottom then 1 else 0, if bottom then 2 else -2)
		bar.Size = UDim2.new(1, 8, 0.082, 4)
		bar.BackgroundColor3 = Color3.fromRGB(6, 8, 15)
		bar.BorderSizePixel = 0
		bar.ZIndex = 2
		bar.Parent = gui
	end
	local skip = Instance.new("TextButton")
	skip.Name = "Skip"
	skip.AnchorPoint = Vector2.new(1, 1)
	skip.Position = UDim2.new(1, -28, 1, -54)
	skip.Size = UDim2.fromOffset(108, 44)
	skip.Text = "Skip >>"
	skip.Font = Enum.Font.FredokaOne
	skip.TextSize = 18
	skip.TextColor3 = Color3.new(1, 1, 1)
	skip.BackgroundColor3 = Color3.fromRGB(20, 41, 82)
	skip.ZIndex = 5
	skip.Parent = gui
	Instance.new("UICorner", skip).CornerRadius = UDim.new(0, 10)
	local skipStroke = Instance.new("UIStroke")
	skipStroke.Thickness = 2.2
	skipStroke.Color = Color3.fromRGB(12, 14, 22)
	skipStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	skipStroke.Parent = skip
	local controls
	local scripts = player:FindFirstChild("PlayerScripts")
	local module = scripts and scripts:FindFirstChild("PlayerModule")
	if module then
		local ok, value = pcall(require, module)
		if ok then controls = value:GetControls() end
	end
	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Exclude
	rayParams.FilterDescendantsInstances = { station.model, character }
	rayParams.RespectCanCollide = true
	shot = {
		camera = cam, gui = gui, frame = cam.CFrame, focus = cam.Focus,
		fov = cam.FieldOfView, subject = cam.CameraSubject, kind = cam.CameraType,
		character = character, controls = controls, rayParams = rayParams, hidden = hidden,
	}
	cam.CameraType = Enum.CameraType.Scriptable
	if controls then controls:Disable() end
	skip.Activated:Connect(stopCamera)
end

Remotes.Get("PlayWorldVFX").OnClientEvent:Connect(function(packet)
	if type(packet) ~= "table" or packet.kind ~= "FusionNexusResult" or not request
		or packet.requestId ~= request.token then return end
	local pending = request
	request = nil
	if not packet.success then
		errorUntil = os.clock() + 1.3
		sound(SoundConfig.SFX.ButtonClick, 0.38, 0.66)
		if not menuOpen then clearPreviews() end
		return
	end
	if not station then clearPreviews(); return end
	sequence = {
		start = os.clock(), rarity = packet.rarity or "Common", biomeId = packet.biomeId or "PineWoods",
		color = GameConfig.RARITY_COLORS[packet.rarity] or WHITE, low = pending.lowVFX,
	}
	if pending.cinematic then startCamera() end
end)

UserInputService.InputBegan:Connect(function(input, processed)
	if not processed and shot and (input.KeyCode == Enum.KeyCode.Escape or input.KeyCode == Enum.KeyCode.ButtonB) then
		stopCamera()
	end
end)
player.CharacterRemoving:Connect(function()
	request = nil
	finish()
end)

local function poseCamera(t, dt)
	if not shot then return end
	local cam = shot.camera
	if Workspace.CurrentCamera ~= cam or player.Character ~= shot.character or cam.CameraType ~= Enum.CameraType.Scriptable then
		stopCamera()
		return
	end
	local from, target, fov
	if t < 0.62 then
		from, target, fov = Vector3.new(4.8, 5.2, 10.1), Vector3.new(0, 2.8, 0.8), 57
	elseif t < CHARGE_END then
		from, target, fov = Vector3.new(2.5, 3.15, 7.9), Vector3.new(0, 1.8, 1.5), 53
	elseif t < MERGE_END then
		from, target, fov = Vector3.new(1.4, 4.3, 7.5), Vector3.new(0, 3.45, 0.38), 47
	elseif t < RESULT_END then
		local arc = (t - MERGE_END) / (RESULT_END - MERGE_END)
		from, target, fov = Vector3.new(1.85 - 3.1 * arc, 2.8, 6.85), Vector3.new(0, 1.46, 2.33), 51
	else
		from, target, fov = nil, nil, shot.fov
	end
	local desired, focus
	if from then
		focus = station.at(target).Position
		local eye = station.at(from).Position
		local dir = eye - focus
		local hit = Workspace:Raycast(focus, dir, shot.rayParams)
		if hit and hit.Distance > 1 then eye = hit.Position - dir.Unit * 0.55 end
		desired = CFrame.lookAt(eye, focus)
	else
		desired, focus = shot.frame, shot.focus.Position
	end
	local alpha = 1 - math.exp(-dt * 8.5)
	cam.CFrame = cam.CFrame:Lerp(desired, alpha)
	cam.Focus = CFrame.new(focus)
	cam.FieldOfView += (fov - cam.FieldOfView) * alpha
end

local function onPhase(nextPhase)
	if phase == nextPhase then return end
	phase = nextPhase
	local m = station
	stopPhaseAudio(m)
	local cues = m.phaseCues[nextPhase]
	m.hum.Volume = if cues then 0.055 else 0.13
	if cues then
		for _, cue in cues do
			local name, id, volume, speed = table.unpack(cue)
			if name == "FusionSuccess" then
				local tier = GameConfig.GetRarityTier(sequence.rarity)
				speed = math.clamp(0.88 + tier * 0.035, 0.9, 1.22)
			end
			GameplaySFX.Play(id, volume, speed, m.playingCues, name)
		end
	end
	if m.status then
		m.status.Text = if nextPhase == "ResultReveal" then "SUCCESS" else string.upper(nextPhase)
		m.status.TextColor3 = if nextPhase == "Error" then ERROR else CYAN
	end
	if nextPhase == "Ready" and menuOpen then
		sound(SoundConfig.SFX.ButtonClick, 0.25, 1.12)
	elseif nextPhase == "ResultReveal" then
		local tier = GameConfig.GetRarityTier(sequence.rarity)
		clearPreviews()
		local crate = AnimalVisualBuilder.BuildViewportCrateClone(sequence.rarity, sequence.biomeId)
		local offset = positionPreview(crate, m.at(m.output), 3.15, m.fx)
		if offset then result = crate; sequence.resultOffset = offset end
		m.sparks.Color = ColorSequence.new(WHITE, sequence.color)
		m.sparks:Emit(if sequence.low then 6 else math.clamp(8 + tier * 2, 9, 30))
	elseif nextPhase == "Cooldown" then
		clearResult()
	end
end

local function setEnabled(m, enabled)
	if m.enabled == enabled then return end
	m.enabled = enabled
	m.light.Enabled = enabled
	if enabled then m.hum:Play() else m.hum:Stop() end
	if not enabled then
		m.stream.Enabled = false
		m.hologram.Enabled = false
		for _, b in m.fusionBeams do b.Enabled = false end
		for _, b in m.scans do b.Enabled = false end
		for _, p in m.motes do p.Transparency = 1 end
	end
end

RunService.Heartbeat:Connect(function(dt)
	if not station then return end
	local m = station
	local now = os.clock()
	if request and now - request.sent > 10 then
		request = nil
		errorUntil = now + 1.2
		clearPreviews()
	end
	if sequence and now - sequence.start >= END_TIME then finish() end
	local c = Workspace.CurrentCamera
	local near = c and (c.CFrame.Position - m.cf.Position).Magnitude < FX_RADIUS
	setEnabled(m, near or sequence ~= nil)
	if not m.enabled then return end
	local t = if sequence then now - sequence.start else 0
	if sequence then poseCamera(t, dt) end
	accumulated += dt
	if accumulated < 1 / 30 then return end
	local step = math.min(accumulated, 0.10)
	accumulated = 0
	local state = if sequence then
		(if t < CHARGE_END then "Charging" elseif t < MERGE_END then "Merging"
			elseif t < RESULT_END then "ResultReveal" else "Cooldown")
		elseif now < errorUntil then "Error"
		elseif menuOpen or request then "Ready" else "Idle"
	onPhase(state)
	local charge = math.clamp(t / CHARGE_END, 0, 1)
	local power = if state == "Charging" then charge * charge * (3 - 2 * charge)
		elseif state == "Merging" then 1
		elseif state == "ResultReveal" then 1 - math.clamp((t - MERGE_END) / 1.25, 0, 1)
		else 0
	m.spin = (m.spin + step * (0.4 + 3.8 * power)) % (2 * math.pi)
	m.shellSpin = (m.shellSpin + step * (0.26 + 2.15 * power)) % (2 * math.pi)
	local centerCF = m.at(Vector3.new(0, 3.62 + math.sin(now * 2.2) * 0.08, 0))
	if m.core then m.core:PivotTo(centerCF * CFrame.Angles(0.08 * math.sin(now * 1.4), m.spin, 0)) end
	if m.orbit then m.orbit:PivotTo(centerCF * CFrame.Angles(0.075, -m.spin, 0)) end
	if m.ring then m.ring:PivotTo(m.at(Vector3.new(0, 3.62, 0)) * CFrame.Angles(0, 0, m.shellSpin)) end
	m.center.CFrame = centerCF
	local color = CYAN:Lerp(VIOLET, math.clamp(0.07 + power * 0.80 + 0.07 * math.sin(now * 2.1), 0, 1))
	if state == "Error" then color = ERROR elseif state == "ResultReveal" then color = WHITE:Lerp(sequence.color, 0.36) end
	m.light.Color = color
	m.light.Brightness = (if state == "Ready" and selectionCount == 3 then 0.78 else 0.45) + power * 1.35
	for _, a in m.arms do
		local target = a.rest + a.direction * (0.29 * m.scale * power)
		a.model:PivotTo(target)
		a.tip.CFrame = target + a.direction * (0.83 * m.scale)
	end
	local beamColor = if state == "Merging" then ColorSequence.new(color, WHITE) else nil
	for i, b in m.fusionBeams do
		b.Enabled = beamColor ~= nil and (not sequence.low or i > 4)
		if b.Enabled then b.Color = beamColor end
	end
	for i, b in m.scans do b.Enabled = (state == "Ready" or state == "Charging") and previews[i] ~= nil end
	m.stream.Enabled = not (sequence and sequence.low) and player:GetAttribute("LocalOverride_graphicsQuality") ~= "Low"
	m.stream.Rate = if state == "Merging" then 13 elseif state == "Charging" then 4 else 1
	m.hologram.Enabled = state == "ResultReveal"
	for i, p in m.motes do
		local visible = (state == "Charging" or state == "Merging") and (not sequence.low or i <= 2)
		p.Transparency = if visible then 0.06 else 1
		if visible then
			local a = (t * (if state == "Charging" then 1.2 else 2.3) - i * 0.214) % 1
			local input = m.inputs[1 + i % 2] + Vector3.new(0, 0.38, 0)
			local flight = input:Lerp(Vector3.new(0, 3.62, 0), a) + Vector3.new(0, math.sin(a * math.pi) * 0.30, 0)
			p.CFrame = m.at(flight) * CFrame.Angles(t * 2, i + t * 3, t)
			p.Color = color
		end
	end
	for _, p in m.tint do p.Color = color:Lerp(p:GetAttribute("NexusBaseColor") or CYAN, 0.26) end
	for p, index in m.conduits do
		local wave = (now * (1.6 + power * 4) - index * 0.28) % 1
		p.Color = color:Lerp(WHITE, math.max(0, 1 - wave * 3) * (0.24 + power * 0.43))
	end
	if state == "Merging" then
		local a = math.clamp((t - CHARGE_END) / 0.67, 0, 1)
		for _, entry in previewParts do entry[1].Transparency = entry[2] + (1 - entry[2]) * a end
	end
	if result and sequence then
		local age = t - MERGE_END
		result:PivotTo(m.at(m.output + Vector3.new(0, 0.17 + math.sin(age * 3.8) * 0.075, 0))
			* CFrame.Angles(0, age * 0.52, 0) * sequence.resultOffset)
	end
	if m.pulse then
		local pulseTime = if state == "ResultReveal" then (t - MERGE_END) / 0.60 else 1
		local visible = pulseTime < 1
		if visible then
			m.pulse:ScaleTo(m.scale * (0.48 + pulseTime * 2.8))
			m.pulse:PivotTo(m.at(m.output + Vector3.new(0, 0.10, 0)))
		end
		if visible or m.pulseVisible then
			for _, part in m.pulseParts do
				part.Color = color
				part.Transparency = if visible then pulseTime else 1
			end
			m.pulseVisible = visible
		end
	end
end)

return Fusion
