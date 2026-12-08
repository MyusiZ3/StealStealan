--!strict
-- CyberHovertruckBuilder.luau — Tier 9 Mythic stylized Cyber Hovertruck

local CustomBlenderVehicleFactory = require(script.Parent.CustomBlenderVehicleFactory)

return CustomBlenderVehicleFactory.NewBuilder({
	modelStyle = "CyberHovertruck",
	templateName = "CyberHovertruckTemplate",
	readyAttr = "CyberHovertruckReady",
	rarity = "Mythic",
	geometryModule = script.Parent:WaitForChild("CyberHovertruckGeometry") :: ModuleScript,
	isMotorcycle = false,
	seatHeightOffset = 1.33,
	seatOffsetZ = 0.10,
	seatHipBonusR15 = 0.04,
	seatHipR6 = 0.64,
	trailColor = Color3.fromRGB(0, 244, 214),
	lightColor = Color3.fromRGB(92, 248, 255),
	exhaustY = 1.78,
	exhaustZ = 4.46,
	exhaustSpreadX = 1.72,
	idleSpeed = 1.06,
	driveSpeed = 1.12,
	eqLow = -2,
	eqMid = 3,
	eqHigh = 4,
	highSpeedThreshold = 46,
	maxSteerDeg = 28,
})
