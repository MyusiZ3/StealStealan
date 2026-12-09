--!strict
-- CinematicController.luau
-- Runs the multi-phase (~6.7s) transformation experience for BloodMoon, Aurora, and Thunder/VoidStorm.
-- Automatically selects Full Camera Cinematic (when safe) or Non-Blocking Intro (when busy or reducedMotion),
-- supports Skip & safety interrupts, and restores gameplay camera/controls cleanly.

local Players = game:GetService("Players")
local EventConfiguration = require(script.Parent.EventConfiguration)
local EnvironmentController = require(script.Parent.EnvironmentController)
local CameraController = require(script.Parent.CameraController)
local SkyLayout = require(script.Parent.SkyLayout)
local AudioController = require(script.Parent.AudioController)
local EventAnnouncementController = require(script.Parent.EventAnnouncementController)

local CinematicController = {}

export type IntroMode = "FullCinematic" | "NonBlocking"

local active = false
local mode: IntroMode = "NonBlocking"
local currentEventId = "None"
local currentCfg: any = nil
local currentEffect: any = nil
local currentEndsAt = 0
local currentBuffSummary = ""
local currentReducedMotion = false

local introElapsed = 0.0
local phase = "Anticipation" :: "Anticipation" | "IntroCinematic"
local climaxFired = false
local revealFired = false
local distantBoltFired = false
local nextHeartbeatAt = 0.0
local skyCenterPos = Vector3.new(0, 148, 290)
local skyLookDir = Vector3.new(0, 0, 1)
local cinematicAnchorPos: Vector3? = nil
local hiddenGui: { ScreenGui } = {}

local function hideGameplayGui()
	local playerGui = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
	if not playerGui then return end
	for _, gui in playerGui:GetChildren() do
		if gui:IsA("ScreenGui") and gui.Enabled and gui.Name ~= "WorldEventAnnouncementGui"
			and gui.Name ~= "TouchGui" and gui.Name ~= "BubbleChat" and gui.Name ~= "Freecam" then
			gui.Enabled = false
			table.insert(hiddenGui, gui)
		end
	end
end

local function restoreGameplayGui()
	for _, gui in hiddenGui do
		if gui.Parent then gui.Enabled = true end
	end
	table.clear(hiddenGui)
end

local function enterReveal(isFull: boolean)
	if revealFired or not currentCfg then
		return
	end
	revealFired = true
	EventAnnouncementController.ShowAnnouncement(currentEventId, currentEndsAt, currentBuffSummary, isFull)
end

local function triggerClimax()
	if climaxFired or not currentCfg then
		return
	end
	climaxFired = true
	EnvironmentController.ApplyEventState(
		currentCfg.lightingActive,
		currentCfg.sky,
		1.15
	)

	if currentEventId == "BloodMoon" then
		if currentEffect and currentEffect.TriggerTransformWave then
			currentEffect.TriggerTransformWave()
		end
		EnvironmentController.PulseFlash(currentCfg.colors.pulseColor, 0.24, 2.8)
		AudioController.PlayCue(currentCfg.audio.transformSoundId, currentCfg.audio.transformVolume, currentCfg.audio.transformSpeed, 3.8)
		AudioController.PlayCue(currentCfg.audio.shimmerSoundId, currentCfg.audio.shimmerVolume, currentCfg.audio.shimmerSpeed, 3.8)
		AudioController.StartLoop("EventAmbience", currentCfg.audio.ambienceLoopId, currentCfg.audio.ambienceVolume, currentCfg.audio.ambienceSpeed, 1.4)
		if mode == "FullCinematic" then
			CameraController.AddShake(0.68)
			EventAnnouncementController.PulseOverlay(currentCfg.colors.pulseColor, 0.22, 0.65)
		end
	elseif currentEventId == "Aurora" then
		EnvironmentController.PulseFlash(currentCfg.colors.pulseColor, 0.14, 2.2)
		AudioController.PlayCue(currentCfg.audio.revealChimeId, currentCfg.audio.revealChimeVolume, currentCfg.audio.revealChimeSpeed, 4.0)
		AudioController.PlayCue(currentCfg.audio.sparkleId, currentCfg.audio.sparkleVolume, currentCfg.audio.sparkleSpeed, 3.5)
		AudioController.StartLoop("EventAmbience", currentCfg.audio.ambienceLoopId, currentCfg.audio.ambienceVolume, currentCfg.audio.ambienceSpeed, 1.5)
		if mode == "FullCinematic" then
			CameraController.AddShake(0.18)
			EventAnnouncementController.PulseOverlay(currentCfg.colors.pulseColor, 0.14, 0.70)
		end
	elseif currentEventId == "BlackHole" then
		if currentEffect and currentEffect.TriggerCollapseWave then
			currentEffect.TriggerCollapseWave()
		end
		EnvironmentController.PulseFlash(currentCfg.colors.pulseColor, 0.34, 3.2)
		AudioController.PlayCue(currentCfg.audio.collapseSoundId, currentCfg.audio.collapseVolume, currentCfg.audio.collapseSpeed, 4.0)
		AudioController.PlayCue(currentCfg.audio.shimmerSoundId, currentCfg.audio.shimmerVolume, currentCfg.audio.shimmerSpeed, 3.8)
		AudioController.StartLoop("EventAmbience", currentCfg.audio.ambienceLoopId, currentCfg.audio.ambienceVolume, currentCfg.audio.ambienceSpeed, 1.4)
		if mode == "FullCinematic" then
			CameraController.AddShake(0.84)
			EventAnnouncementController.PulseOverlay(currentCfg.colors.pulseColor, 0.26, 0.65)
		end
	else -- VoidStorm / Thunder
		if currentEffect and currentEffect.TriggerMainStrike then
			currentEffect.TriggerMainStrike(cinematicAnchorPos or Vector3.zero, skyLookDir)
		end
		EnvironmentController.PulseFlash(currentCfg.colors.pulseColor, 0.42, 4.5)
		AudioController.PlayCue(currentCfg.audio.mainCrackId, currentCfg.audio.mainCrackVolume, currentCfg.audio.mainCrackSpeed, 3.2)
		AudioController.PlayCue(currentCfg.audio.mainBoomId, currentCfg.audio.mainBoomVolume, currentCfg.audio.mainBoomSpeed, 4.0)
		if mode == "FullCinematic" then
			CameraController.AddShake(0.95)
			EventAnnouncementController.PulseOverlay(currentCfg.colors.pulseColor, 0.28, 0.42)
		end
	end
end

function CinematicController.IsPlaying(): boolean
	return active
end

function CinematicController.IsFullCameraPlaying(): boolean
	return active and mode == "FullCinematic" and CameraController.IsActive()
end

function CinematicController.BeginAnticipation(opts: {
	eventId: string,
	effect: any,
	endsAt: number,
	buffSummary: string,
	reducedMotion: boolean,
	disableVFX: boolean,
	canUseCamera: boolean,
	playerRefPos: Vector3,
	onFinished: (() -> ())?,
})
	CinematicController.Cancel(false)

	local normId = EventConfiguration.NormalizeEventId(opts.eventId)
	local cfg = EventConfiguration.Get(normId)
	if not cfg then
		return
	end

	active = true
	phase = "Anticipation"
	currentEventId = normId
	currentCfg = cfg
	currentEffect = opts.effect
	currentEndsAt = opts.endsAt
	currentBuffSummary = opts.buffSummary
	currentReducedMotion = opts.reducedMotion or opts.disableVFX
	introElapsed = 0
	climaxFired = false
	revealFired = false
	distantBoltFired = false
	nextHeartbeatAt = 0.25

	local ctx = CameraController.ResolveAnchorContext()
	cinematicAnchorPos = if opts.canUseCamera and not currentReducedMotion then ctx.anchorPos else opts.playerRefPos
	skyLookDir = ctx.lookDir
	skyCenterPos = SkyLayout.Subject(normId, cinematicAnchorPos, skyLookDir)

	mode = if opts.canUseCamera and not currentReducedMotion then "FullCinematic" else "NonBlocking"

	-- Transition Environment & Audio smoothly into Anticipation
	EnvironmentController.ApplyEventState(cfg.lightingAnticipation, cfg.sky, cfg.timings.anticipationDuration)
	-- Mute BGM completely during event start & reveal cinematic so event reveal SFX are crystal clear
	AudioController.SetBgmDuck(0.0, 0.35)

	if normId == "BloodMoon" then
		AudioController.StartLoop("EventWind", cfg.audio.windSoundId, cfg.audio.windIntroVolume, cfg.audio.windSpeed, 1.1)
	elseif normId == "Aurora" then
		AudioController.PlayCue(cfg.audio.introChimeId, cfg.audio.introChimeVolume, cfg.audio.introChimeSpeed, 3.2)
	elseif normId == "BlackHole" then
		AudioController.StartLoop("EventWind", cfg.audio.windSoundId, cfg.audio.windIntroVolume, cfg.audio.windSpeed, 1.1)
	else
		AudioController.StartLoop("EventWind", cfg.audio.windSoundId, cfg.audio.windIntroVolume, cfg.audio.windSpeed, 1.0)
		AudioController.PlayCue(cfg.audio.distantThunderId, cfg.audio.distantThunderVolume * 0.75, cfg.audio.distantThunderSpeed, 3.0)
	end

	-- Non-blocking mode reveals header softly early so busy players know immediately why sky changed
	if mode == "NonBlocking" then
		enterReveal(false)
	end
end

function CinematicController.BeginIntroCamera(onSkip: (() -> ())?, canUseCamera: boolean?)
	if not active or not currentCfg then
		return
	end
	phase = "IntroCinematic"
	introElapsed = 0
	if canUseCamera == false then mode = "NonBlocking" end

	if mode == "FullCinematic" then
		local okCam = CameraController.Begin({
			eventId = currentEventId,
			skyAnchorPos = skyCenterPos,
			skyLookDir = skyLookDir,
			anchorPos = cinematicAnchorPos,
			introDuration = currentCfg.timings.introDuration,
			focusAt = currentCfg.timings.phase2FocusAt,
			transformAt = currentCfg.timings.phase3TransformAt,
			revealAt = currentCfg.timings.phase4RevealAt,
			reducedMotion = currentReducedMotion,
			maxShake = currentCfg.qualityBudgets.Medium.maxShake,
		})
		if okCam then
			hideGameplayGui()
			EventAnnouncementController.SetCinematicBars(true, true, function()
				CinematicController.SkipLocalOnly()
				if onSkip then
					onSkip()
				end
			end)
		else
			mode = "NonBlocking"
			enterReveal(false)
		end
	else
		enterReveal(false)
	end
end

function CinematicController.SkipLocalOnly()
	if not active then
		return
	end
	CameraController.End()
	restoreGameplayGui()
	EventAnnouncementController.SetCinematicBars(false, false, nil)
	if currentCfg then
		EnvironmentController.ApplyEventState(currentCfg.lightingActive, currentCfg.sky, 0.45)
		EventAnnouncementController.ShowCompact(currentEventId, currentEndsAt, currentBuffSummary)
	end
	if currentEffect then
		if currentEventId == "BloodMoon" then
			currentEffect.SetAlpha(1, 0, 1, 0)
		elseif currentEventId == "Aurora" then
			currentEffect.SetAlpha(1, 1, 0)
		else
			currentEffect.SetAlpha(1, 1, 0)
		end
	end
	active = false
end

function CinematicController.DowngradeToNonBlocking()
	-- Called when a player starts rescuing/riding/merging/respawning mid-cinematic
	if not active or mode == "NonBlocking" then
		return
	end
	mode = "NonBlocking"
	CameraController.End()
	restoreGameplayGui()
	EventAnnouncementController.SetCinematicBars(false, false, nil)
	EventAnnouncementController.ShowCompact(currentEventId, currentEndsAt, currentBuffSummary)
end

function CinematicController.Cancel(silent: boolean?)
	local wasActive = active
	CameraController.End()
	restoreGameplayGui()
	if wasActive or not silent then
		EventAnnouncementController.SetCinematicBars(false, false, nil)
	end
	active = false
	currentCfg = nil
	currentEffect = nil
	currentEventId = "None"
	cinematicAnchorPos = nil
end

function CinematicController.Update(dt: number, livePlayerPos: Vector3): boolean
	if not active or not currentCfg then
		return false
	end
	introElapsed += dt
	local tCfg = currentCfg.timings

	if phase == "Anticipation" then
		local a01 = math.clamp(introElapsed / math.max(0.1, tCfg.anticipationDuration), 0, 1)
		if currentEffect then
			if currentEventId == "BloodMoon" then
				currentEffect.SetAlpha(a01 * 0.65, 0, 0, 0)
			elseif currentEventId == "Aurora" then
				currentEffect.SetAlpha(a01 * 0.55, a01 * 0.12, 0)
			else
				currentEffect.SetAlpha(a01 * 0.72, a01 * 0.18, 0)
			end
		end
		if currentEventId == "BloodMoon" and introElapsed >= nextHeartbeatAt then
			nextHeartbeatAt = introElapsed + 0.85
			AudioController.PlayCue(currentCfg.audio.heartbeatSoundId, currentCfg.audio.heartbeatVolume, currentCfg.audio.heartbeatSpeed, 1.5)
		elseif currentEventId == "BlackHole" and introElapsed >= nextHeartbeatAt then
			nextHeartbeatAt = introElapsed + 0.92
			AudioController.PlayCue(currentCfg.audio.pulseSoundId, currentCfg.audio.pulseVolume, currentCfg.audio.pulseSpeed, 1.6)
		end
		return true
	end

	-- IntroCinematic Phase
	local totalIntro = math.max(0.5, tCfg.introDuration)
	local p01 = math.clamp(introElapsed / totalIntro, 0, 1)

	if mode == "FullCinematic" and CameraController.IsActive() then
		CameraController.Update(introElapsed, dt)
		if not CameraController.IsActive() then CinematicController.DowngradeToNonBlocking() end
	end

	if currentEventId == "BloodMoon" then
		if p01 < tCfg.phase3TransformAt and introElapsed >= nextHeartbeatAt then
			nextHeartbeatAt = introElapsed + 0.78
			AudioController.PlayCue(currentCfg.audio.heartbeatSoundId, currentCfg.audio.heartbeatVolume, currentCfg.audio.heartbeatSpeed, 1.5)
		end
		local alpha = math.clamp(0.65 + p01 * 0.55, 0, 1)
		local eclipse = math.clamp((p01 - tCfg.phase2FocusAt) / math.max(0.05, tCfg.phase3TransformAt - tCfg.phase2FocusAt + 0.14), 0, 1)
		local transform = math.clamp((p01 - tCfg.phase3TransformAt) / 0.24, 0, 1)
		if currentEffect then
			currentEffect.SetAlpha(alpha, eclipse, transform, 0)
		end
	elseif currentEventId == "Aurora" then
		local alpha = math.clamp(0.55 + p01 * 0.75, 0, 1)
		local ribbon = math.clamp((p01 - tCfg.phase2FocusAt) / 0.42, 0, 1)
		if currentEffect then
			currentEffect.SetAlpha(alpha, ribbon, 0)
		end
	elseif currentEventId == "BlackHole" then
		if p01 < tCfg.phase3TransformAt and introElapsed >= nextHeartbeatAt then
			nextHeartbeatAt = introElapsed + 0.82
			AudioController.PlayCue(currentCfg.audio.pulseSoundId, currentCfg.audio.pulseVolume, currentCfg.audio.pulseSpeed, 1.6)
		end
		local alpha = math.clamp(0.68 + p01 * 0.52, 0, 1)
		local collapse = math.clamp((p01 - tCfg.phase2FocusAt) / math.max(0.08, tCfg.phase3TransformAt - tCfg.phase2FocusAt + 0.22), 0, 1)
		if currentEffect then
			currentEffect.SetAlpha(alpha, collapse, 0)
		end
	else -- VoidStorm / Thunder
		if not distantBoltFired and p01 >= tCfg.phase2FocusAt + 0.04 then
			distantBoltFired = true
			if currentEffect and currentEffect.TriggerDistantArc then
				currentEffect.TriggerDistantArc(if mode == "FullCinematic" then cinematicAnchorPos or livePlayerPos else livePlayerPos)
			end
			AudioController.PlayCue(currentCfg.audio.distantThunderId, currentCfg.audio.distantThunderVolume, 0.56, 2.5)
		end
		local alpha = math.clamp(0.72 + p01 * 0.55, 0, 1)
		local storm = math.clamp(0.18 + (p01 - tCfg.phase2FocusAt) / 0.38, 0.18, 1)
		if currentEffect then
			currentEffect.SetAlpha(alpha, storm, 0)
		end
	end

	if not climaxFired and p01 >= tCfg.phase3TransformAt then
		triggerClimax()
	end

	if not revealFired and p01 >= tCfg.phase4RevealAt then
		enterReveal(mode == "FullCinematic")
	end

	if p01 >= 1 then
		CinematicController.SkipLocalOnly()
		return false
	end
	return true
end

function CinematicController.GetEffectAnchorPos(livePlayerPos: Vector3): (Vector3, Vector3)
	if cinematicAnchorPos then
		return cinematicAnchorPos, skyLookDir
	end
	local ctx = CameraController.ResolveAnchorContext()
	return if ctx.useLandmark then ctx.anchorPos else livePlayerPos, ctx.lookDir
end

return CinematicController
