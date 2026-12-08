--!strict
-- ArmoredRescue4x4Builder.luau — Tier 5 Epic stylized Armored Rescue 4x4

local CustomBlenderVehicleFactory = require(script.Parent.CustomBlenderVehicleFactory)

return CustomBlenderVehicleFactory.NewBuilder({
	modelStyle = "ArmoredRescue4x4",
	templateName = "ArmoredRescue4x4Template",
	readyAttr = "ArmoredRescue4x4Ready",
	rarity = "Epic",
	geometryModule = script.Parent:WaitForChild("ArmoredRescue4x4Geometry") :: ModuleScript,
	isMotorcycle = false,
	seatHeightOffset = 1.34,
	seatOffsetZ = -0.22,
	seatHipBonusR15 = 0.04,
	seatHipR6 = 0.64,
	trailColor = Color3.fromRGB(255, 192, 68),
	lightColor = Color3.fromRGB(255, 232, 168),
	exhaustY = 1.75,
	exhaustZ = 3.85,
	exhaustSpreadX = 1.65,
	idleSpeed = 0.68,
	driveSpeed = 0.74,
	eqLow = 5,
	eqMid = 2,
	eqHigh = -5,
	highSpeedThreshold = 38,
	maxSteerDeg = 27,
})
