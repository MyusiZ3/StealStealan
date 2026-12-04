--!strict
-- LemmingJumper.luau (Alpine Peaks #36 — Common)
-- Plump snow-white & frost-blue HopperCritter Lemming with tiny ice ears and rosy nose.

local VoxelPetsRoot = game:GetService("ReplicatedStorage").Modules.VoxelPets
local RigCore = require(VoxelPetsRoot.RigCore)

type VoxelSpec = RigCore.VoxelSpec

local C_SNOW = Color3.fromRGB(224, 232, 242)
local C_BLUE = Color3.fromRGB(138, 168, 204)
local C_ICE = Color3.fromRGB(178, 228, 255)
local C_DARK = Color3.fromRGB(32, 44, 68)

local LemmingJumper = {
	Id = "LemmingJumper",
	DisplayName = "Frost Lemming",
	Archetype = "HopperCritter" :: RigCore.ArchetypeId,
	DefaultScale = 0.96,
	AccentColor = C_BLUE,
}

function LemmingJumper.Build(s: number, ctx: RigCore.MutContext, isStatic: boolean, model: Model): RigCore.RigSession
	local session = RigCore.CreateSession(model, s, ctx, isStatic, Vector3.new(0.92, 0.84, 1.12), C_SNOW)

	local torso = session:AddBone("Torso", Vector3.new(0, 0.68, 0), {
		{ p = { 0, 0, 0 }, sz = { 0.86, 0.62, 0.98 }, c = C_SNOW, tint = "primary" },
		{ p = { 0, 0.24, 0.08 }, sz = { 0.54, 0.20, 0.72 }, c = C_BLUE, tint = "secondary" },
		{ p = { 0, 0.04, 0.52 }, sz = { 0.24, 0.22, 0.20 }, c = C_SNOW, tint = "primary" },
	})

	local neck = session:AddBone("Neck", Vector3.new(0, 0.78, -0.44), {
		{ p = { 0, 0, 0 }, sz = { 0.62, 0.44, 0.34 }, c = C_SNOW, tint = "primary" },
	})

	local head = session:AddBone("Head", Vector3.new(0, 0.98, -0.58), {
		{ p = { 0, 0, 0 }, sz = { 0.76, 0.56, 0.62 }, c = C_SNOW, tint = "primary" },
		{ p = { 0, -0.06, -0.34 }, sz = { 0.20, 0.14, 0.12 }, c = C_DARK, tint = "keep" },
		{ p = { -0.39, 0.06, -0.14 }, sz = { 0.08, 0.14, 0.14 }, c = C_DARK, tint = "keep" },
		{ p = { 0.39, 0.06, -0.14 }, sz = { 0.08, 0.14, 0.14 }, c = C_DARK, tint = "keep" },
	})

	local earL = session:AddBone("EarL", Vector3.new(-0.28, 1.28, -0.50), {
		{ p = { 0, 0.08, 0 }, sz = { 0.16, 0.18, 0.12 }, c = C_ICE, tint = "keep" },
	})
	local earR = session:AddBone("EarR", Vector3.new(0.28, 1.28, -0.50), {
		{ p = { 0, 0.08, 0 }, sz = { 0.16, 0.18, 0.12 }, c = C_ICE, tint = "keep" },
	})

	local function makeLeg(): { VoxelSpec }
		return {
			{ p = { 0, 0.10, 0 }, sz = { 0.22, 0.40, 0.22 }, c = C_SNOW, tint = "primary" },
			{ p = { 0, -0.18, -0.04 }, sz = { 0.26, 0.18, 0.28 }, c = C_BLUE, tint = "secondary" },
		}
	end

	local legFL = session:AddBone("LegFL", Vector3.new(-0.28, 0.27, -0.30), makeLeg())
	local legFR = session:AddBone("LegFR", Vector3.new(0.28, 0.27, -0.30), makeLeg())
	local legBL = session:AddBone("LegBL", Vector3.new(-0.30, 0.27, 0.30), makeLeg())
	local legBR = session:AddBone("LegBR", Vector3.new(0.30, 0.27, 0.30), makeLeg())

	if not isStatic then
		session:AttachMotor("RootJoint", session.Root, torso, Vector3.new(0, 0.68, 0))
		session:AttachMotor("NeckJoint", torso, neck, Vector3.new(0, 0.74, -0.38))
		session:AttachMotor("HeadJoint", neck, head, Vector3.new(0, 0.92, -0.52))
		session:AttachMotor("EarLJoint", head, earL, Vector3.new(-0.28, 1.24, -0.50))
		session:AttachMotor("EarRJoint", head, earR, Vector3.new(0.28, 1.24, -0.50))
		session:AttachMotor("LegFLJoint", torso, legFL, Vector3.new(-0.28, 0.50, -0.30))
		session:AttachMotor("LegFRJoint", torso, legFR, Vector3.new(0.28, 0.50, -0.30))
		session:AttachMotor("LegBLJoint", torso, legBL, Vector3.new(-0.30, 0.50, 0.30))
		session:AttachMotor("LegBRJoint", torso, legBR, Vector3.new(0.30, 0.50, 0.30))
	end

	return session
end

return LemmingJumper
