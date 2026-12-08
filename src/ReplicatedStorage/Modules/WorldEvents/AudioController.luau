--!strict
-- AudioController.luau
-- Centralized audio design & ambient stem management for Global World Events.
-- Ducks BGM softly via SoundService attribute ("WorldEventBgmMult"), preloads cues, and cleans up reliably.

local ContentProvider = game:GetService("ContentProvider")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local SoundConfig = require(ReplicatedStorage.Config.SoundConfig)
local EventConfiguration = require(script.Parent.EventConfiguration)

local AudioController = {}

local localPlayer = Players.LocalPlayer
local preloaded = false

type ActiveLoopEntry = {
	sound: Sound,
	currentVol: number,
	targetVol: number,
	fadeSpeed: number,
}

local activeLoops: { [string]: ActiveLoopEntry } = {}
local currentBgmMult = 1.0
local targetBgmMult = 1.0
local bgmFadeSpeed = 1.2

local function getSfxGroup(): SoundGroup?
	local g = SoundService:FindFirstChild(SoundConfig.GROUPS.SFX)
	return if g and g:IsA("SoundGroup") then g else nil
end

local function isAudioMuted(): boolean
	if localPlayer and localPlayer:GetAttribute("Setting_muteAudio") == true then
		return true
	end
	return false
end

function AudioController.PreloadAssets()
	if preloaded then
		return
	end
	preloaded = true
	task.spawn(function()
		local seen: { [string]: boolean } = {}
		local batch: { Instance } = {}
		for _, evId in ipairs({ "BloodMoon", "Aurora", "VoidStorm", "BlackHole" }) do
			local cfg = EventConfiguration.Get(evId)
			if cfg and type(cfg.audio) == "table" then
				for _, val in pairs(cfg.audio) do
					if type(val) == "string" and string.sub(val, 1, 13) == "rbxassetid://" and not seen[val] then
						seen[val] = true
						local s = Instance.new("Sound")
						s.SoundId = val
						table.insert(batch, s)
					end
				end
			end
		end
		if #batch > 0 then
			pcall(function()
				ContentProvider:PreloadAsync(batch)
			end)
			for _, inst in ipairs(batch) do
				inst:Destroy()
			end
		end
	end)
end

function AudioController.SetBgmDuck(mult: number, durationSec: number?)
	targetBgmMult = math.clamp(mult, 0.05, 1.0)
	local dur = math.max(0.05, durationSec or 0.8)
	bgmFadeSpeed = math.abs(targetBgmMult - currentBgmMult) / dur
	if bgmFadeSpeed < 0.15 then
		bgmFadeSpeed = 0.5
	end
end

function AudioController.PlayCue(soundId: string?, volume: number, speed: number?, lifeSec: number?)
	if isAudioMuted() or type(soundId) ~= "string" or soundId == "" then
		return
	end
	pcall(function()
		local snd = Instance.new("Sound")
		snd.Name = "WorldEventCueSFX"
		snd.SoundId = soundId
		snd.Volume = math.clamp(volume, 0, 1.5)
		snd.PlaybackSpeed = speed or 1.0
		local grp = getSfxGroup()
		if grp then
			snd.SoundGroup = grp
		end
		snd.Parent = SoundService
		snd:Play()
		Debris:AddItem(snd, lifeSec or 4.5)
	end)
end

function AudioController.StartLoop(key: string, soundId: string?, targetVol: number, speed: number?, fadeSec: number?)
	if type(soundId) ~= "string" or soundId == "" then
		return
	end
	local vol = if isAudioMuted() then 0 else math.clamp(targetVol, 0, 1.0)
	local fade = math.max(0.08, fadeSec or 1.0)
	local existing = activeLoops[key]
	if existing and existing.sound.Parent then
		if existing.sound.SoundId ~= soundId then
			existing.sound.SoundId = soundId
			pcall(function()
				existing.sound:Play()
			end)
		elseif not existing.sound.IsPlaying and vol > 0 then
			pcall(function()
				existing.sound:Play()
			end)
		end
		existing.sound.PlaybackSpeed = speed or 1.0
		existing.targetVol = vol
		existing.fadeSpeed = math.max(0.05, math.abs(vol - existing.currentVol) / fade)
		return
	end

	local snd = Instance.new("Sound")
	snd.Name = "WorldEventLoop_" .. key
	snd.SoundId = soundId
	snd.Looped = true
	snd.Volume = 0
	snd.PlaybackSpeed = speed or 1.0
	local grp = getSfxGroup()
	if grp then
		snd.SoundGroup = grp
	end
	snd.Parent = SoundService
	pcall(function()
		snd:Play()
	end)

	activeLoops[key] = {
		sound = snd,
		currentVol = 0,
		targetVol = vol,
		fadeSpeed = math.max(0.05, vol / fade),
	}
end

function AudioController.FadeLoop(key: string, targetVol: number, fadeSec: number?)
	local entry = activeLoops[key]
	if not entry then
		return
	end
	local vol = if isAudioMuted() then 0 else math.clamp(targetVol, 0, 1.0)
	local fade = math.max(0.08, fadeSec or 0.9)
	entry.targetVol = vol
	entry.fadeSpeed = math.max(0.05, math.abs(vol - entry.currentVol) / fade)
end

function AudioController.StopLoop(key: string, fadeSec: number?)
	local entry = activeLoops[key]
	if not entry then
		return
	end
	if not fadeSec or fadeSec <= 0.02 then
		pcall(function()
			entry.sound:Stop()
			entry.sound:Destroy()
		end)
		activeLoops[key] = nil
		return
	end
	entry.targetVol = 0
	entry.fadeSpeed = math.max(0.05, entry.currentVol / fadeSec)
end

function AudioController.StopAll(fadeSec: number?)
	for key in pairs(activeLoops) do
		AudioController.StopLoop(key, fadeSec)
	end
	AudioController.SetBgmDuck(1.0, fadeSec or 1.1)
end

function AudioController.Update(dt: number)
	if math.abs(currentBgmMult - targetBgmMult) > 0.002 then
		local step = bgmFadeSpeed * dt
		if currentBgmMult < targetBgmMult then
			currentBgmMult = math.min(targetBgmMult, currentBgmMult + step)
		else
			currentBgmMult = math.max(targetBgmMult, currentBgmMult - step)
		end
		SoundService:SetAttribute("WorldEventBgmMult", currentBgmMult)
	elseif SoundService:GetAttribute("WorldEventBgmMult") ~= currentBgmMult then
		SoundService:SetAttribute("WorldEventBgmMult", currentBgmMult)
	end

	local muted = isAudioMuted()
	local toRemove: { string }? = nil
	for key, entry in pairs(activeLoops) do
		if not entry.sound.Parent then
			if not toRemove then
				toRemove = {}
			end
			table.insert(toRemove, key)
		else
			local goal = if muted then 0 else entry.targetVol
			if math.abs(entry.currentVol - goal) > 0.002 then
				local step = entry.fadeSpeed * dt
				if entry.currentVol < goal then
					entry.currentVol = math.min(goal, entry.currentVol + step)
				else
					entry.currentVol = math.max(goal, entry.currentVol - step)
				end
				entry.sound.Volume = entry.currentVol
			end
			if goal <= 0.001 and entry.currentVol <= 0.003 then
				if not toRemove then
					toRemove = {}
				end
				table.insert(toRemove, key)
			end
		end
	end
	if toRemove then
		for _, key in ipairs(toRemove) do
			local entry = activeLoops[key]
			if entry and entry.sound.Parent then
				pcall(function()
					entry.sound:Stop()
					entry.sound:Destroy()
				end)
			end
			activeLoops[key] = nil
		end
	end
end

return AudioController
