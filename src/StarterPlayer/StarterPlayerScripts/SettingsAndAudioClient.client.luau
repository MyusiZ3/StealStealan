--!strict
-- SettingsAndAudioClient.client.luau
-- Manages Music (BGMGroup) looping per zone, SFX (SFXGroup) cues, and audio settings sync.

local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")

local GameConfig = require(ReplicatedStorage.Config.GameConfig)
local SoundConfig = require(ReplicatedStorage.Config.SoundConfig)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local playSFX = require(ReplicatedStorage.Modules.GameplaySFX).Play

local localPlayer = Players.LocalPlayer

local function ensureGroup(name: string): SoundGroup
	local g = SoundService:FindFirstChild(name)
	if g and g:IsA("SoundGroup") then
		return g
	end
	local sg = Instance.new("SoundGroup")
	sg.Name = name
	sg.Volume = 1
	sg.Parent = SoundService
	return sg
end

local bgmGroup = ensureGroup(SoundConfig.GROUPS.BGM)
local sfxGroup = ensureGroup(SoundConfig.GROUPS.SFX)

local bgmPlayer = Instance.new("Sound")
bgmPlayer.Name = "MainBGMPlayer"
bgmPlayer.Looped = true
bgmPlayer.Volume = 0.5
bgmPlayer.SoundGroup = bgmGroup
bgmPlayer.SoundId = SoundConfig.BGM.Hub
bgmPlayer.Parent = SoundService

local currentTrackId = SoundConfig.BGM.Hub


local function switchBGM(trackId: string)
	if currentTrackId == trackId and bgmPlayer.IsPlaying then
		return
	end
	currentTrackId = trackId
	bgmPlayer.SoundId = trackId
	pcall(function()
		bgmPlayer:Play()
	end)
end

local lastSettingsSnapshot: any = GameConfig.DEFAULT_SETTINGS

local function reconcileAudioOverride(attrName: string, serverVal: any)
	local ov = localPlayer:GetAttribute(attrName)
	if ov ~= nil then
		if type(serverVal) == "number" and type(ov) == "number" then
			if math.abs(serverVal - ov) <= 0.015 then
				localPlayer:SetAttribute(attrName, nil)
			else
				return ov
			end
		elseif serverVal == ov then
			localPlayer:SetAttribute(attrName, nil)
		else
			return ov
		end
	end
	return serverVal
end

local function applyAudioSettings(settings: any)
	lastSettingsSnapshot = settings
	local mEnabled = reconcileAudioOverride("LocalOverride_musicEnabled", settings.musicEnabled == true) == true
	local mVol = tonumber(reconcileAudioOverride("LocalOverride_musicVolume", tonumber(settings.musicVolume) or 0.45)) or 0.45
	local sEnabled = reconcileAudioOverride("LocalOverride_sfxEnabled", settings.sfxEnabled == true) == true
	local sVol = tonumber(reconcileAudioOverride("LocalOverride_sfxVolume", tonumber(settings.sfxVolume) or 0.75)) or 0.75

	bgmGroup.Volume = if mEnabled then math.clamp(mVol, 0, 1) else 0
	sfxGroup.Volume = if sEnabled then math.clamp(sVol, 0, 1) else 0
	if bgmGroup.Volume > 0 then
		if not bgmPlayer.IsPlaying then
			pcall(function()
				bgmPlayer:Play()
			end)
		end
	else
		if bgmPlayer.IsPlaying then
			pcall(function()
				bgmPlayer:Pause()
			end)
		end
	end
end

applyAudioSettings(GameConfig.DEFAULT_SETTINGS)

for _, attr in ipairs({ "LocalOverride_musicEnabled", "LocalOverride_musicVolume", "LocalOverride_sfxEnabled", "LocalOverride_sfxVolume" }) do
	localPlayer:GetAttributeChangedSignal(attr):Connect(function()
		applyAudioSettings(lastSettingsSnapshot)
	end)
end

Remotes.Get("ProfileSync").OnClientEvent:Connect(function(profile)
	if type(profile) == "table" and type(profile.settings) == "table" then
		applyAudioSettings(profile.settings)
	end
end)

local chaseLoopSound = Instance.new("Sound")
chaseLoopSound.Name = "PoacherChaseLoopSFX"
chaseLoopSound.Looped = true
chaseLoopSound.Volume = 0.45
chaseLoopSound.SoundGroup = sfxGroup
chaseLoopSound.SoundId = SoundConfig.SFX.PoacherChaseLoop
chaseLoopSound.Parent = SoundService

local chaseActive = false
local danger = false
local nextBeat = 0
local nextAccent: number? = nil
local heartbeatSounds: { [number]: Sound } = {}

local function applyBgmVolume()
	local baseVol = if chaseActive then 0.18 else 0.50
	local eventMult = tonumber(SoundService:GetAttribute("WorldEventBgmMult")) or 1.0
	bgmPlayer.Volume = baseVol * math.clamp(eventMult, 0.05, 1.0)
end

SoundService:GetAttributeChangedSignal("WorldEventBgmMult"):Connect(applyBgmVolume)

local function setChaseAudio(active: boolean)
	if active then
		if not chaseActive then
			playSFX(SoundConfig.SFX.PoacherAlarm, 0.62, 1.05, nil, "PoacherChaseStart")
			nextBeat = math.min(nextBeat, os.clock() + 0.16)
		end
		chaseActive = true
		applyBgmVolume()
		if sfxGroup.Volume > 0 and not chaseLoopSound.IsPlaying then
			pcall(function()
				chaseLoopSound:Play()
			end)
		end
	else
		chaseActive = false
		applyBgmVolume()
		if chaseLoopSound.IsPlaying then
			pcall(function()
				chaseLoopSound:Stop()
			end)
		end
	end
end

Remotes.Get("CrateDelivered").OnClientEvent:Connect(function(count)
	if type(count) == "number" and count <= 0 then return end
	setChaseAudio(false)
	playSFX(SoundConfig.SFX.CrateDelivered, 0.78, 1.04, nil, "CrateDeliveredSFX")
	playSFX(SoundConfig.SFX.CrateDeliveredChime, 0.52, 1.08, nil, "CrateDeliveredChimeSFX")
end)

local REBIRTH_SFX_COOLDOWN_SEC = 1.25

local function playRebirthSFX()
	local lastAt = tonumber(SoundService:GetAttribute("LastRebirthSFXAt")) or 0
	if (os.clock() - lastAt) < REBIRTH_SFX_COOLDOWN_SEC then
		return
	end
	SoundService:SetAttribute("LastRebirthSFXAt", os.clock())
	playSFX(SoundConfig.SFX.RebirthAscend, 0.85, 1.04, nil, "RebirthAscendSFX")
	playSFX(SoundConfig.SFX.RebirthShimmer, 0.72, 1.05, nil, "RebirthShimmerSFX")
end

-- Preload core SFX asynchronously at startup so Rebirth & hatch audio triggers with zero download lag
task.spawn(function()
	local preloadSounds = {}
	for _, key in ipairs({ "RebirthAscend", "RebirthShimmer", "HatchReveal", "HatchSparkle", "PurchaseSuccess", "CrateDelivered", "CoinCollect", "CoinCollectSparkle" }) do
		local id = (SoundConfig.SFX :: any)[key]
		if type(id) == "string" and id ~= "" then
			local s = Instance.new("Sound")
			s.SoundId = id
			table.insert(preloadSounds, s)
		end
	end
	if #preloadSounds > 0 then
		pcall(function()
			ContentProvider:PreloadAsync(preloadSounds)
		end)
		for _, s in ipairs(preloadSounds) do
			s:Destroy()
		end
	end
end)

Remotes.Get("PlayWorldVFX").OnClientEvent:Connect(function(vfxType, data)
	if vfxType == "CashPileSuction" then
		-- Lively layered cash-register pop + ascending rapid coin chime cascade synced with flying suction coins
		local bundles = if type(data) == "table" then math.clamp(tonumber(data.bundleCount) or 8, 5, 18) else 8
		local chimeSteps = if bundles >= 12 then 5 elseif bundles >= 8 then 4 else 3
		playSFX(SoundConfig.SFX.PurchaseSuccess, 0.44, 1.08, nil, "CoinCollectCashSFX")
		playSFX(SoundConfig.SFX.CoinCollect, 0.64, 1.00, nil, "CoinCollectChime0")
		for i = 1, chimeSteps do
			local pitch = 1.07 + (i - 1) * 0.085
			local vol = math.max(0.32, 0.62 - (i - 1) * 0.06)
			task.delay(i * 0.075, function()
				playSFX(SoundConfig.SFX.CoinCollect, vol, pitch, nil, "CoinCollectChime" .. tostring(i))
				if i == chimeSteps then
					playSFX(SoundConfig.SFX.CoinCollectSparkle, 0.45, pitch + 0.06, nil, "CoinCollectTailSFX")
				end
			end)
		end
	elseif type(vfxType) == "table" and vfxType.kind == "RebirthAscend" then
		if tonumber(vfxType.userId) == localPlayer.UserId then
			playRebirthSFX()
		end
	elseif type(vfxType) == "table" and vfxType.kind == "TreadmillUpgrade" then
		if tonumber(vfxType.userId) == localPlayer.UserId then
			local lv = tonumber(vfxType.level) or 2
			local pitch = 1.0 + math.min(0.32, (lv - 1) * 0.028)
			playSFX(SoundConfig.SFX.PurchaseSuccess, 0.72, 1.04, nil, "TreadmillUpgradeBuySFX")
			playSFX(SoundConfig.SFX.RebirthShimmer, 0.76, pitch, nil, "TreadmillUpgradeChimeSFX")
			playSFX(SoundConfig.SFX.HatchSparkle, 0.55, pitch + 0.08, nil, "TreadmillUpgradeSparkleSFX")
		end
	end
end)

local function syncDanger()
	local carrying = (tonumber(localPlayer:GetAttribute("TowedCrateCount")) or 0) > 0
	if carrying == danger then return end
	danger = carrying
	if carrying then
		nextBeat = os.clock()
	else
		setChaseAudio(false)
		nextAccent = nil
		for _, sound in pairs(heartbeatSounds) do sound:Destroy() end
		table.clear(heartbeatSounds)
	end
end

local function beat(index: number, volume: number, speed: number)
	local old = heartbeatSounds[index]
	if old then old:Destroy() end
	if sfxGroup.Volume > 0 then
		heartbeatSounds[index] = playSFX(SoundConfig.SFX.DangerPulse, volume, speed, nil, "RescueHeartbeat")
	else
		heartbeatSounds[index] = nil
	end
end

Remotes.Get("PoacherAlertSync").OnClientEvent:Connect(function(active)
	localPlayer:SetAttribute("PoacherChasing", active == true)
	syncDanger()
	if active == true then
		setChaseAudio(true)
	else
		setChaseAudio(false)
	end
end)

localPlayer:GetAttributeChangedSignal("TowedCrateCount"):Connect(syncDanger)
syncDanger()

Remotes.Get("PlayerKnockback").OnClientEvent:Connect(function()
	setChaseAudio(false)
	playSFX(SoundConfig.SFX.PoacherCatch, 0.9)
end)

Remotes.Get("NotifyClient").OnClientEvent:Connect(function(msg)
	if type(msg) ~= "string" then
		return
	end
	if string.find(msg, "MERGED!", 1, true) or string.find(msg, "CROSS-FUSE", 1, true) then
		playSFX(SoundConfig.SFX.MergeSuccess, 0.9)
	elseif (string.sub(msg, 1, 9) == "Unlocked " and string.sub(msg, -1) == "!") or string.sub(msg, 1, 10) == "Purchased " then
		playSFX(SoundConfig.SFX.PurchaseSuccess, 0.85)
	end
end)

local pullingCrateId: string? = nil
local throwCue: thread? = nil
Remotes.Get("PullProgressSync").OnClientEvent:Connect(function(data)
	if type(data) ~= "table" then return end
	if data.active then
		local id = tostring(data.crateId or "")
		if pullingCrateId ~= id then
			pullingCrateId = id
			if throwCue then task.cancel(throwCue) end
			throwCue = task.delay(0.08, function()
				throwCue = nil
				playSFX(SoundConfig.SFX.LassoThrow, 0.78, 1.15, nil, "LassoThrowSFX")
			end)
		end
	else
		pullingCrateId = nil
		if throwCue then
			task.cancel(throwCue)
			throwCue = nil
		end
	end
	if data.completed then
		playSFX(SoundConfig.SFX.LassoExtract, 0.75, 1.15, nil, "LassoExtractSFX")
	end
end)

-- Single seamless BGM loop using SoundConfig.BGM.Hub across all biomes (prevents transition glitches)
local accum = 0
RunService.Heartbeat:Connect(function(dt: number)
	if danger or chaseActive then
		local now = os.clock()
		if nextAccent and now >= nextAccent then
			beat(2, if chaseActive then 0.23 else 0.15, 1.82)
			nextAccent = nil
		end
		if now >= nextBeat then
			beat(1, if chaseActive then 0.42 else 0.28, 1.57)
			nextAccent = now + (if chaseActive then 0.16 else 0.21)
			nextBeat = now + (if chaseActive then 0.69 else 1.04)
		end
	end
	if chaseActive then
		if sfxGroup.Volume > 0 and not chaseLoopSound.IsPlaying then
			pcall(function()
				chaseLoopSound:Play()
			end)
		elseif sfxGroup.Volume <= 0 and chaseLoopSound.IsPlaying then
			pcall(function()
				chaseLoopSound:Stop()
			end)
		end
	end
	accum += dt
	if accum < 1.0 then return end
	accum = 0
	if currentTrackId ~= SoundConfig.BGM.Hub then
		switchBGM(SoundConfig.BGM.Hub)
	elseif bgmGroup.Volume > 0 and not bgmPlayer.IsPlaying then
		pcall(function()
			bgmPlayer:Play()
		end)
	end
end)
