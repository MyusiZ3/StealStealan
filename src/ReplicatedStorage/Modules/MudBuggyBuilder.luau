--!strict
-- MudBuggyBuilder.luau — Tier 3 Rare stylized off-road Baja Mud Buggy

local CustomBlenderVehicleFactory = require(script.Parent.CustomBlenderVehicleFactory)

return CustomBlenderVehicleFactory.NewBuilder({
	modelStyle = "MudBuggy",
	templateName = "MudBuggyTemplate",
	readyAttr = "MudBuggyReady",
	rarity = "Rare",
	geometryModule = script.Parent:WaitForChild("MudBuggyGeometry") :: ModuleScript,
	isMotorcycle = false,
	seatHeightOffset = 1.25,
	seatOffsetZ = -0.24,
	seatHipBonusR15 = 0.04,
	seatHipR6 = 0.62,
	trailColor = Color3.fromRGB(78, 198, 255),
	lightColor = Color3.fromRGB(255, 228, 152),
	exhaustY = 1.88,
	exhaustZ = 3.38,
	exhaustSpreadX = 1.55,
	idleSpeed = 0.78,
	driveSpeed = 0.84,
	eqLow = 3,
	eqMid = 4,
	eqHigh = -4,
	highSpeedThreshold = 35,
	maxSteerDeg = 29,
})
