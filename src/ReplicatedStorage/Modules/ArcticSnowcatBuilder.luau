--!strict
-- ArcticSnowcatBuilder.luau — Tier 7 Legendary stylized Arctic Snowcat Cruiser

local CustomBlenderVehicleFactory = require(script.Parent.CustomBlenderVehicleFactory)

return CustomBlenderVehicleFactory.NewBuilder({
	modelStyle = "ArcticSnowcat",
	templateName = "ArcticSnowcatTemplate",
	readyAttr = "ArcticSnowcatReady",
	rarity = "Legendary",
	geometryModule = script.Parent:WaitForChild("ArcticSnowcatGeometry") :: ModuleScript,
	isMotorcycle = false,
	seatHeightOffset = 1.38,
	seatOffsetZ = -0.24,
	seatHipBonusR15 = 0.06,
	seatHipR6 = 0.66,
	trailColor = Color3.fromRGB(72, 224, 255),
	lightColor = Color3.fromRGB(168, 244, 255),
	exhaustY = 1.95,
	exhaustZ = 4.30,
	exhaustSpreadX = 1.78,
	idleSpeed = 0.64,
	driveSpeed = 0.70,
	eqLow = 6,
	eqMid = 1,
	eqHigh = -6,
	highSpeedThreshold = 42,
	maxSteerDeg = 25,
})
