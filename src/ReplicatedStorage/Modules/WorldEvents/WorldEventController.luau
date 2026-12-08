--!strict
-- WorldEventController.luau
-- Authoritative Client Lifecycle Controller for Global World Events:
--   - Manages Inactive / Anticipation / IntroCinematic / Active / Ending / EnvironmentRestoration
--   - Handles Server Sync + Late-Join + Respawn Persistence + Player Activity Protection
--   - Owns a single centralized RenderStepped loop driving Environment, Audio, Announcement, Cinematic, & 3D VFX

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Remotes = require(ReplicatedStorage.Shared.Remotes)
local SharedTypes = require(ReplicatedStorage.Shared.Types)

local EventConfiguration = require(script.Parent.EventConfiguration)
local EnvironmentController = require(script.Parent.EnvironmentController)
local AudioController = require(script.Parent.AudioController)
local CameraController = require(script.Parent.CameraController)
local EventAnnouncementController = require(script.Parent.EventAnnouncementController)
local CinematicController = require(script.Parent.CinematicController)
local SkyAssets = require(script.Parent.SkyAssets)

local BloodMoonEffects = require(script.Parent.Effects.BloodMoonEffects)
local AuroraEffects = require(script.Parent.Effects.AuroraEffects)
local ThunderEffects = require(script.Parent.Effects.ThunderEffects)
local BlackHoleEffects = require(script.Parent.Effects.BlackHoleEffects)

local WorldEventController = {}

local localPlayer = Players.LocalPlayer
local started = false

local activeEventId = "None"
local lastAppliedEventId = "None"
local currentPhase = EventConfiguration.PHASES.Inactive
local currentEndsAt = 0
local currentBuffSummary = ""
local lastPhaseSeq = -1
local activeEffect: any = nil

local userQuality: SharedTypes.GraphicsQuality = "Medium"
local userLowVFX = false
local userDisableVFX = false
local userReducedMotion = false

local totalClock = 0.0
local endingElapsed = 0.0
local endingDuration = 1.8
local skyRefPos: Vector3? = nil
local skyDirection = Vector3.zAxis

local function createEffectForEvent(eventId: string): any
	local norm = EventConfiguration.NormalizeEventId(eventId)
	local cfg = EventConfiguration.Get(norm)
	if not cfg then
		return nil
	end
	if norm == "BloodMoon" then
		return BloodMoonEffects.Create(cfg, userQuality, userLowVFX, userDisableVFX)
	elseif norm == "Aurora" then
		return AuroraEffects.Create(cfg, userQuality, userLowVFX, userDisableVFX)
	elseif norm == "VoidStorm" then
		return ThunderEffects.Create(cfg, userQuality, userLowVFX, userDisableVFX, function()
			AudioController.PlayCue(cfg.audio.distantThunderId, cfg.audio.ambientBoltVolume, 0.50 + math.random() * 0.14, 2.5)
			EnvironmentController.PulseFlash(cfg.colors.pulseColor, 0.16, 4.8)
		end)
	elseif norm == "BlackHole" then
		return BlackHoleEffects.Create(cfg, userQuality, userLowVFX, userDisableVFX)
	end
	return nil
end

local function destroyActiveEffect()
	if activeEffect then
		pcall(function()
			activeEffect.Destroy()
		end)
		activeEffect = nil
	end
end

-- Inspect player state to prevent interrupting active crate rescues, chases, hatch cinematics, or respawning.
-- Players riding vehicles, riding mounted pets, or sitting on benches DO receive the full sky cinematic!
local function isPlayerSafeForFullCinematic(): boolean
	local pg = localPlayer:FindFirstChildOfClass("PlayerGui")
	if pg then
		if pg:FindFirstChild("HatchCinematicGui") or pg:FindFirstChild("CrateHatchCinematicGui") or pg:FindFirstChild("NexusCinematicControl") then
			return false
		end
	end
	if localPlayer:GetAttribute("ClientPullingCrate") == true then
		return false
	end
	if (tonumber(localPlayer:GetAttribute("TowedCrateCount")) or 0) > 0 then
		return false
	end
	if localPlayer:GetAttribute("PoacherChasing") == true then
		return false
	end

	local char = localPlayer.Character
	local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	if not char or not hum or not hrp or hum.Health <= 0 then
		return false
	end
	local humState = hum:GetState()
	if humState == Enum.HumanoidStateType.Dead or humState == Enum.HumanoidStateType.FallingDown then
		return false
	end
	local cam = Workspace.CurrentCamera
	if not cam or cam.CameraType == Enum.CameraType.Scriptable then
		return false
	end
	return true
end

local function getPlayerPos(): Vector3
	local char = localPlayer.Character
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	if hrp then
		return hrp.Position
	end
	local cam = Workspace.CurrentCamera
	if cam then
		return cam.CFrame.Position
	end
	return Vector3.new(0, 8, -6)
end

local function enterActiveSteadyState(eventId: string, endsAt: number, buffSummary: string)
	local cfg = EventConfiguration.Get(eventId)
	if not cfg then
		return
	end
	EnvironmentController.ApplyEventState(cfg.lightingActive, cfg.sky, 0.8)
	if activeEffect then
		if eventId == "BloodMoon" then
			activeEffect.SetAlpha(1, 0, 1, 0)
		else
			activeEffect.SetAlpha(1, 1, 0)
		end
	end
	AudioController.SetBgmDuck(cfg.audio.bgmDuckActive, 1.2)
	if eventId == "BloodMoon" or eventId == "BlackHole" then
		AudioController.StartLoop("EventWind", cfg.audio.windSoundId, cfg.audio.windActiveVolume, cfg.audio.windSpeed, 1.2)
		AudioController.StartLoop("EventAmbience", cfg.audio.ambienceLoopId, cfg.audio.ambienceVolume, cfg.audio.ambienceSpeed, 1.2)
	elseif eventId == "Aurora" then
		AudioController.StartLoop("EventAmbience", cfg.audio.ambienceLoopId, cfg.audio.ambienceVolume, cfg.audio.ambienceSpeed, 1.2)
	else
		AudioController.StartLoop("EventWind", cfg.audio.windSoundId, cfg.audio.windActiveVolume, cfg.audio.windSpeed, 1.2)
	end
	EventAnnouncementController.ShowCompact(eventId, endsAt, buffSummary)
end

local function applyServerState(payload: {
	eventId: string,
	prevEventId: string?,
	phase: string,
	endsAt: number,
	buffSummary: string,
	phaseSeq: number?,
	isLateJoin: boolean?,
})
	local seq = tonumber(payload.phaseSeq) or 0
	if seq > 0 and seq <= lastPhaseSeq then
		return
	end
	if seq > 0 then
		lastPhaseSeq = seq
	end

	local rawEv = payload.eventId
	local normId = EventConfiguration.NormalizeEventId(rawEv)
	local prevEv = EventConfiguration.NormalizeEventId(payload.prevEventId)
	local phase = tostring(payload.phase or EventConfiguration.PHASES.Inactive)
	currentEndsAt = tonumber(payload.endsAt) or 0
	currentBuffSummary = tostring(payload.buffSummary or "")

	if phase == EventConfiguration.PHASES.Inactive or (normId == "None" and phase == EventConfiguration.PHASES.Inactive) then
		if activeEventId ~= "None" or currentPhase ~= EventConfiguration.PHASES.Inactive then
			CinematicController.Cancel(false)
			destroyActiveEffect()
			AudioController.StopAll(1.0)
			EnvironmentController.RestoreBaseline(1.2)
			EventAnnouncementController.HideAll()
		end
		activeEventId = "None"
		currentPhase = EventConfiguration.PHASES.Inactive
		return
	end

	if phase == EventConfiguration.PHASES.Ending then
		local endTargetId = if prevEv ~= "None" then prevEv elseif activeEventId ~= "None" then activeEventId else lastAppliedEventId
		local cfg = EventConfiguration.Get(endTargetId)
		endingElapsed = 0
		endingDuration = if cfg then cfg.timings.endingDuration else 1.8
		currentPhase = EventConfiguration.PHASES.Ending
		activeEventId = "None"
		CinematicController.Cancel(false)
		AudioController.StopAll(endingDuration)
		if endTargetId ~= "None" then
			EventAnnouncementController.ShowEndingNotice(endTargetId)
		end
		return
	end

	if phase == EventConfiguration.PHASES.EnvironmentRestoration then
		local endTargetId = if prevEv ~= "None" then prevEv elseif lastAppliedEventId ~= "None" then lastAppliedEventId else "BloodMoon"
		local cfg = EventConfiguration.Get(endTargetId)
		currentPhase = EventConfiguration.PHASES.EnvironmentRestoration
		activeEventId = "None"
		CinematicController.Cancel(false)
		AudioController.StopAll(1.0)
		EnvironmentController.RestoreBaseline(if cfg then cfg.timings.restorationDuration else 1.5)
		return
	end

	if normId == "None" then
		return
	end

	-- Transitioning into an active event phase (Anticipation -> IntroCinematic -> Active)
	local eventChanged = (normId ~= activeEventId)
	local prevPhase = currentPhase
	activeEventId = normId
	lastAppliedEventId = normId
	currentPhase = phase

	if eventChanged or not activeEffect then
		CinematicController.Cancel(true)
		destroyActiveEffect()
		activeEffect = createEffectForEvent(normId)
		skyRefPos = nil
	end

	if payload.isLateJoin or phase == EventConfiguration.PHASES.Active then
		if CinematicController.IsPlaying() then
			-- Wait cleanly if client's own intro just reached Active or snap if joined mid-event
			if payload.isLateJoin then
				CinematicController.Cancel(false)
				enterActiveSteadyState(normId, currentEndsAt, currentBuffSummary)
			end
		elseif prevPhase ~= EventConfiguration.PHASES.IntroCinematic then
			enterActiveSteadyState(normId, currentEndsAt, currentBuffSummary)
		else
			local cfg = EventConfiguration.Get(normId)
			if cfg then
				AudioController.SetBgmDuck(cfg.audio.bgmDuckActive, 1.0)
			end
		end
		return
	end

	if phase == EventConfiguration.PHASES.Anticipation then
		local canCam = isPlayerSafeForFullCinematic()
		CinematicController.BeginAnticipation({
			eventId = normId,
			effect = activeEffect,
			endsAt = currentEndsAt,
			buffSummary = currentBuffSummary,
			reducedMotion = userReducedMotion,
			disableVFX = userDisableVFX,
			canUseCamera = canCam,
			playerRefPos = getPlayerPos(),
		})
	elseif phase == EventConfiguration.PHASES.IntroCinematic then
		if not CinematicController.IsPlaying() then
			CinematicController.BeginAnticipation({
				eventId = normId,
				effect = activeEffect,
				endsAt = currentEndsAt,
				buffSummary = currentBuffSummary,
				reducedMotion = userReducedMotion,
				disableVFX = userDisableVFX,
				canUseCamera = isPlayerSafeForFullCinematic(),
				playerRefPos = getPlayerPos(),
			})
		end
		CinematicController.BeginIntroCamera(function()
			-- Skip only ends local intro camera cleanly
			enterActiveSteadyState(normId, currentEndsAt, currentBuffSummary)
		end, isPlayerSafeForFullCinematic())
	end
end

function WorldEventController.SetUserSettings(opts: {
	skyMode: SharedTypes.SkyMode?,
	graphicsQuality: SharedTypes.GraphicsQuality?,
	disableVFX: boolean?,
	lowVFX: boolean?,
	disableShadows: boolean?,
	depthOfFieldEnabled: boolean?,
	reducedMotion: boolean?,
})
	EnvironmentController.SetUserSettings({
		skyMode = opts.skyMode,
		graphicsQuality = opts.graphicsQuality,
		disableVFX = opts.disableVFX,
		lowVFX = opts.lowVFX,
		disableShadows = opts.disableShadows,
		depthOfFieldEnabled = opts.depthOfFieldEnabled,
	})

	local rebuildNeeded = false
	if opts.graphicsQuality and opts.graphicsQuality ~= userQuality then
		userQuality = opts.graphicsQuality
		rebuildNeeded = true
	end
	if opts.lowVFX ~= nil and opts.lowVFX ~= userLowVFX then
		userLowVFX = opts.lowVFX
		rebuildNeeded = true
	end
	if opts.disableVFX ~= nil and opts.disableVFX ~= userDisableVFX then
		userDisableVFX = opts.disableVFX
		rebuildNeeded = true
	end
	if opts.reducedMotion ~= nil then
		userReducedMotion = opts.reducedMotion
		if userReducedMotion and CinematicController.IsFullCameraPlaying() then
			CinematicController.DowngradeToNonBlocking()
		end
	end

	if rebuildNeeded and activeEventId ~= "None" and currentPhase == EventConfiguration.PHASES.Active then
		destroyActiveEffect()
		activeEffect = createEffectForEvent(activeEventId)
		enterActiveSteadyState(activeEventId, currentEndsAt, currentBuffSummary)
	end
end

function WorldEventController.IsCinematicPlaying(): boolean
	return CinematicController.IsPlaying()
end

function WorldEventController.Start()
	if started then
		return
	end
	started = true

	EnvironmentController.Init()
	AudioController.PreloadAssets()
	SkyAssets.Preload()

	local function readWorkspaceAttributesAndSync(isLateJoin: boolean)
		local evId = tostring(Workspace:GetAttribute("ActiveEventId") or Workspace:GetAttribute("WorldWeather") or "Clear")
		local prevId = tostring(Workspace:GetAttribute("PreviousEventId") or "None")
		local ph = tostring(Workspace:GetAttribute("CurrentEventPhase") or "")
		local endsAt = tonumber(Workspace:GetAttribute("EventEndTime") or Workspace:GetAttribute("WorldWeatherEndsAt")) or 0
		local summary = tostring(Workspace:GetAttribute("WorldWeatherBuffSummary") or "")
		local seq = tonumber(Workspace:GetAttribute("EventPhaseSeq")) or 0

		if ph == "" then
			local norm = EventConfiguration.NormalizeEventId(evId)
			ph = if norm == "None" then EventConfiguration.PHASES.Inactive else EventConfiguration.PHASES.Active
		end
		applyServerState({
			eventId = evId,
			prevEventId = prevId,
			phase = ph,
			endsAt = endsAt,
			buffSummary = summary,
			phaseSeq = seq,
			isLateJoin = isLateJoin,
		})
	end

	-- Authoritative sync via WorldEventSync RemoteEvent (includes immediate late-join snapshot)
	Remotes.Get("WorldEventSync").OnClientEvent:Connect(function(payload)
		if type(payload) ~= "table" then
			return
		end
		applyServerState({
			eventId = tostring(payload.eventId or "None"),
			prevEventId = tostring(payload.prevEventId or "None"),
			phase = tostring(payload.phase or EventConfiguration.PHASES.Inactive),
			endsAt = tonumber(payload.endsAt) or 0,
			buffSummary = tostring(payload.buffSummary or ""),
			phaseSeq = tonumber(payload.phaseSeq) or 0,
			isLateJoin = payload.isLateJoin == true,
		})
	end)

	-- Fallback sync when EventPhaseSeq attribute updates via Workspace replication
	Workspace:GetAttributeChangedSignal("EventPhaseSeq"):Connect(function()
		readWorkspaceAttributesAndSync(false)
	end)

	-- Respawn & safety interruption guards
	localPlayer.CharacterRemoving:Connect(function()
		if CinematicController.IsFullCameraPlaying() then
			CinematicController.DowngradeToNonBlocking()
		end
	end)

	localPlayer.CharacterAdded:Connect(function(char)
		local hum = char:FindFirstChildOfClass("Humanoid") or char:WaitForChild("Humanoid", 5)
		if hum and hum:IsA("Humanoid") then
			hum.Died:Connect(function()
				if CinematicController.IsFullCameraPlaying() then
					CinematicController.DowngradeToNonBlocking()
				end
			end)
		end
	end)

	local pg = localPlayer:FindFirstChildOfClass("PlayerGui")
	if pg then
		pg.ChildAdded:Connect(function(ch)
			if (ch.Name == "HatchCinematicGui" or ch.Name == "CrateHatchCinematicGui" or ch.Name == "NexusCinematicControl") and CinematicController.IsFullCameraPlaying() then
				CinematicController.DowngradeToNonBlocking()
			end
		end)
	end

	for _, attr in ipairs({ "ClientPullingCrate", "TowedCrateCount", "PoacherChasing" }) do
		localPlayer:GetAttributeChangedSignal(attr):Connect(function()
			if CinematicController.IsFullCameraPlaying() and not isPlayerSafeForFullCinematic() then
				CinematicController.DowngradeToNonBlocking()
			end
		end)
	end

	-- Initial join check against already replicated Workspace attributes
	task.defer(function()
		readWorkspaceAttributesAndSync(true)
	end)

	-- Single unified frame loop
	RunService.RenderStepped:Connect(function(dt: number)
		local safeDt = math.min(dt, 0.1)
		totalClock += safeDt

		EnvironmentController.Update(safeDt)
		AudioController.Update(safeDt)
		EventAnnouncementController.Update(safeDt)

		local pPos = getPlayerPos()
		local wasPlayingIntro = CinematicController.IsPlaying()
		local stillPlayingIntro = CinematicController.Update(safeDt, pPos)
		if not stillPlayingIntro and activeEventId ~= "None"
			and (currentPhase == EventConfiguration.PHASES.IntroCinematic
				or (wasPlayingIntro and currentPhase == EventConfiguration.PHASES.Active)) then
			currentPhase = EventConfiguration.PHASES.Active
			enterActiveSteadyState(activeEventId, currentEndsAt, currentBuffSummary)
		end

		if activeEffect then
			if currentPhase == EventConfiguration.PHASES.Ending then
				endingElapsed += safeDt
				local end01 = math.clamp(endingElapsed / math.max(0.2, endingDuration), 0, 1)
				if lastAppliedEventId == "BloodMoon" then
					activeEffect.SetAlpha(1, 0, 1 - end01 * 0.5, end01)
				else
					activeEffect.SetAlpha(1, 1, end01)
				end
			elseif currentPhase == EventConfiguration.PHASES.EnvironmentRestoration then
				if lastAppliedEventId == "BloodMoon" then
					activeEffect.SetAlpha(0, 0, 0, 1)
				else
					activeEffect.SetAlpha(0, 0, 1)
				end
			end

			local cam = Workspace.CurrentCamera
			local camPos = if cam then cam.CFrame.Position else pPos
			if not skyRefPos or stillPlayingIntro
				or (currentPhase == EventConfiguration.PHASES.Active and (pPos - skyRefPos).Magnitude > 520) then
				skyRefPos, skyDirection = CinematicController.GetEffectAnchorPos(pPos)
			end
			activeEffect.Update(safeDt, totalClock, camPos, pPos, skyDirection, skyRefPos)
		end
	end)
end

return WorldEventController
