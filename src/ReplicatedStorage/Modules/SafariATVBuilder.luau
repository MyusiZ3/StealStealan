--!strict
-- SafariATVBuilder.luau — Tier 1 Common stylized Safari ATV Quadbike

local CustomBlenderVehicleFactory = require(script.Parent.CustomBlenderVehicleFactory)

return CustomBlenderVehicleFactory.NewBuilder({
	modelStyle = "SafariATV",
	templateName = "SafariATVTemplate",
	readyAttr = "SafariATVReady",
	rarity = "Common",
	geometryModule = script.Parent:WaitForChild("SafariATVGeometry") :: ModuleScript,
	isMotorcycle = false,
	seatHeightOffset = 2.07,
	seatOffsetZ = -0.62,
	seatHipBonusR15 = 0.45,
	seatHipR6 = 1.00,
	trailColor = Color3.fromRGB(98, 224, 108),
	lightColor = Color3.fromRGB(255, 242, 184),
	exhaustY = 1.48,
	exhaustZ = 2.90,
	exhaustSpreadX = 1.25,
	idleSpeed = 0.72,
	driveSpeed = 0.76,
	eqLow = 2,
	eqMid = 3,
	eqHigh = -5,
	highSpeedThreshold = 28,
	maxSteerDeg = 30,
})
