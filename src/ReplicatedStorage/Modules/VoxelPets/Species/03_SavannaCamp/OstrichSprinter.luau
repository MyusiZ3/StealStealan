--!strict
-- OstrichSprinter.luau (Savanna Camp #27 — Uncommon)
-- Swift WingedAvian Ostrich with bronze leg greaves, long curved neck, and fiery fan tail.

local VoxelPetsRoot = game:GetService("ReplicatedStorage").Modules.VoxelPets
local RigCore = require(VoxelPetsRoot.RigCore)

type VoxelSpec = RigCore.VoxelSpec

local C_BLACK = Color3.fromRGB(48, 46, 54)
local C_PEACH = Color3.fromRGB(242, 174, 158)
local C_GOLD = Color3.fromRGB(255, 214, 72)
local C_BRONZE = Color3.fromRGB(186, 128, 64)
local C_WHITE = Color3.fromRGB(244, 244, 248)
local C_DARK = Color3.fromRGB(20, 20, 24)

local OstrichSprinter = {
	Id = "OstrichSprinter",
	DisplayName = "Ostrich Sprinter",
	Archetype = "WingedAvian" :: RigCore.ArchetypeId,
	DefaultScale = 1.12,
	AccentColor = C_GOLD,
}

function OstrichSprinter.Build(s: number, ctx: RigCore.MutContext, isStatic: boolean, model: Model): RigCore.RigSession
	local session = RigCore.CreateSession(model, s, ctx, isStatic, Vector3.new(1.06, 1.38, 1.46), C_BLACK)

	local torso = session:AddBone("Torso", Vector3.new(0, 1.04, 0), {
		{ p = { 0, 0, 0 }, sz = { 0.88, 0.74, 1.14 }, c = C_BLACK, tint = "primary" },
		{ p = { 0, -0.24, -0.06 }, sz = { 0.74, 0.30, 0.94 }, c = C_WHITE, tint = "secondary" },
	})

	local neck = session:AddBone("Neck", Vector3.new(0, 1.46, -0.52), {
		{ p = { 0, 0.16, 0 }, sz = { 0.24, 0.74, 0.24 }, c = C_PEACH, tint = "secondary" },
		{ p = { 0, -0.14, 0 }, sz = { 0.32, 0.18, 0.32 }, c = C_WHITE, tint = "primary" },
	})

	local head = session:AddBone("Head", Vector3.new(0, 1.94, -0.58), {
		{ p = { 0, 0, 0 }, sz = { 0.44, 0.36, 0.48 }, c = C_PEACH, tint = "secondary" },
		{ p = { 0, -0.04, -0.30 }, sz = { 0.28, 0.14, 0.28 }, c = C_GOLD, tint = "keep" },
		{ p = { 0, 0.22, 0.04 }, sz = { 0.16, 0.16, 0.24 }, c = C_GOLD, tint = "keep" },
		{ p = { -0.22, 0.06, -0.10 }, sz = { 0.08, 0.14, 0.14 }, c = C_DARK, tint = "keep" },
		{ p = { 0.22, 0.06, -0.10 }, sz = { 0.08, 0.14, 0.14 }, c = C_DARK, tint = "keep" },
	})

	local function makeWing(side: number): { VoxelSpec }
		return {
			{ p = { side * 0.14, -0.04, 0.10 }, sz = { 0.16, 0.44, 0.74 }, c = C_BLACK, r = { -10, 0, side * -12 }, tint = "primary" },
			{ p = { side * 0.18, -0.08, 0.20 }, sz = { 0.12, 0.34, 0.56 }, c = C_WHITE, r = { -10, 0, side * -12 }, tint = "secondary" },
		}
	end

	local wingL = session:AddBone("WingL", Vector3.new(-0.46, 1.08, -0.04), makeWing(-1))
	local wingR = session:AddBone("WingR", Vector3.new(0.46, 1.08, -0.04), makeWing(1))

	-- Tall sprinter legs: hub Y = 0.44; sole relY = -0.35, szY = 0.18 -> 0.44 - 0.35 - 0.09 = 0.00
	local function makeOstrichLeg(): { VoxelSpec }
		return {
			{ p = { 0, 0.16, 0 }, sz = { 0.18, 0.76, 0.18 }, c = C_PEACH, tint = "secondary" },
			{ p = { 0, 0.06, 0 }, sz = { 0.24, 0.34, 0.24 }, c = C_BRONZE, tint = "keep" },
			{ p = { 0, -0.35, -0.08 }, sz = { 0.26, 0.18, 0.36 }, c = C_BRONZE, tint = "keep" },
		}
	end

	local legFL = session:AddBone("LegFL", Vector3.new(-0.24, 0.44, 0.04), makeOstrichLeg())
	local legFR = session:AddBone("LegFR", Vector3.new(0.24, 0.44, 0.04), makeOstrichLeg())

	local tail1 = session:AddBone("Tail1", Vector3.new(0, 1.12, 0.62), {
		{ p = { 0, 0.12, 0.22 }, sz = { 0.54, 0.34, 0.48 }, c = C_WHITE, r = { 24, 0, 0 }, tint = "secondary" },
		{ p = { 0, 0.20, 0.34 }, sz = { 0.38, 0.22, 0.34 }, c = C_GOLD, r = { 28, 0, 0 }, tint = "keep" },
	})

	if not isStatic then
		session:AttachMotor("RootJoint", session.Root, torso, Vector3.new(0, 1.04, 0))
		session:AttachMotor("NeckJoint", torso, neck, Vector3.new(0, 1.24, -0.48))
		session:AttachMotor("HeadJoint", neck, head, Vector3.new(0, 1.84, -0.54))
		session:AttachMotor("WingLJoint", torso, wingL, Vector3.new(-0.44, 1.10, -0.06))
		session:AttachMotor("WingRJoint", torso, wingR, Vector3.new(0.44, 1.10, -0.06))
		session:AttachMotor("LegFLJoint", torso, legFL, Vector3.new(-0.24, 0.80, 0.04))
		session:AttachMotor("LegFRJoint", torso, legFR, Vector3.new(0.24, 0.80, 0.04))
		session:AttachMotor("Tail1Joint", torso, tail1, Vector3.new(0, 1.10, 0.56))
	end

	return session
end

return OstrichSprinter
