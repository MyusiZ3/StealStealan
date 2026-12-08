--!strict
-- WeatherCinematicController.luau
-- Backwards-compatible facade over WorldEvents.WorldEventController / WorldEvents.CinematicController.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local WorldEventController = require(ReplicatedStorage.Modules.WorldEvents.WorldEventController)

local WeatherCinematicController = {}

function WeatherCinematicController.IsPlaying(): boolean
	return WorldEventController.IsCinematicPlaying()
end

function WeatherCinematicController.Play(_weatherId: string, onClimax: (() -> ())?)
	WorldEventController.Start()
	if onClimax then
		pcall(onClimax)
	end
end

return WeatherCinematicController
