--!strict
-- RangerDirtBikeBuilder.luau — Tier 2 Uncommon stylized 2-wheel Motocross Dirt Bike

local CustomBlenderVehicleFactory = require(script.Parent.CustomBlenderVehicleFactory)

return CustomBlenderVehicleFactory.NewBuilder({
	modelStyle = "RangerDirtBike",
	templateName = "RangerDirtBikeTemplate",
	readyAttr = "RangerDirtBikeReady",
	rarity = "Uncommon",
	geometryModule = script.Parent:WaitForChild("RangerDirtBikeGeometry") :: ModuleScript,
	isMotorcycle = true,
	seatHeightOffset = 2.21,
	seatOffsetZ = -0.48,
	seatHipBonusR15 = 0.56,
	seatHipR6 = 1.18,
	trailColor = Color3.fromRGB(255, 148, 64),
	lightColor = Color3.fromRGB(255, 244, 200),
	exhaustY = 1.72,
	exhaustZ = 2.60,
	exhaustSpreadX = 0,
	idleSpeed = 0.92,
	driveSpeed = 1.02,
	eqLow = 0,
	eqMid = 5,
	eqHigh = -2,
	highSpeedThreshold = 32,
	maxSteerDeg = 32,
})
