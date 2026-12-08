--!strict
local Debris = game:GetService("Debris")
local SoundService = game:GetService("SoundService")
local SoundConfig = require(script.Parent.Parent.Config.SoundConfig)

local GameplaySFX = {}

function GameplaySFX.Play(assetId: string, volume: number?, speed: number?, activeSounds: { Sound }?, name: string?): Sound
	local sound = Instance.new("Sound")
	sound.Name = name or "GameplaySFX"
	sound.SoundId = assetId
	sound.Volume = volume or 0.75
	sound.PlaybackSpeed = speed or 1
	local group = SoundService:FindFirstChild(SoundConfig.GROUPS.SFX)
	if group and group:IsA("SoundGroup") then sound.SoundGroup = group end
	sound.Parent = SoundService
	if activeSounds then table.insert(activeSounds, sound) end
	sound.Ended:Once(function() sound:Destroy() end)
	Debris:AddItem(sound, 12)
	sound:Play()
	return sound
end

return GameplaySFX
