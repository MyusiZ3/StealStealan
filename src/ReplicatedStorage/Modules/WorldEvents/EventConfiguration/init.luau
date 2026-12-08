--!strict
-- EventConfiguration/init.luau
-- Registry, canonical ID normalization, and authoritative lifecycle phase constants.

local BloodMoonConfig = require(script.BloodMoonConfig)
local AuroraConfig = require(script.AuroraConfig)
local ThunderConfig = require(script.ThunderConfig)
local BlackHoleConfig = require(script.BlackHoleConfig)

export type EventLifecyclePhase =
	"Inactive"
	| "Anticipation"
	| "IntroCinematic"
	| "Active"
	| "Ending"
	| "EnvironmentRestoration"

local EventConfiguration = {}

EventConfiguration.PHASES = {
	Inactive = "Inactive",
	Anticipation = "Anticipation",
	IntroCinematic = "IntroCinematic",
	Active = "Active",
	Ending = "Ending",
	EnvironmentRestoration = "EnvironmentRestoration",
}

EventConfiguration.BloodMoon = BloodMoonConfig
EventConfiguration.Aurora = AuroraConfig
EventConfiguration.Thunder = ThunderConfig
EventConfiguration.VoidStorm = ThunderConfig
EventConfiguration.BlackHole = BlackHoleConfig

local BY_ID: { [string]: any } = {
	BloodMoon = BloodMoonConfig,
	Aurora = AuroraConfig,
	VoidStorm = ThunderConfig,
	Thunder = ThunderConfig,
	BlackHole = BlackHoleConfig,
}

function EventConfiguration.NormalizeEventId(rawId: string?): string
	if rawId == "Thunder" or rawId == "VoidStorm" then
		return "VoidStorm"
	elseif rawId == "BloodMoon" or rawId == "Aurora" or rawId == "BlackHole" then
		return rawId
	end
	return "None"
end

function EventConfiguration.IsValidEventId(rawId: string?): boolean
	return EventConfiguration.NormalizeEventId(rawId) ~= "None"
end

function EventConfiguration.Get(rawId: string?): any?
	local norm = EventConfiguration.NormalizeEventId(rawId)
	return BY_ID[norm]
end

return EventConfiguration
