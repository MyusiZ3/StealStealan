--!strict
-- SavannaHare.luau (Savanna Camp #24 — Common)
-- Desert HopperCritter Scrub Hare with extra-long wind-rune ears and fluffy cream tail.

local VoxelPetsRoot = game:GetService("ReplicatedStorage").Modules.VoxelPets
local RigCore = require(VoxelPetsRoot.RigCore)

type VoxelSpec = RigCore.VoxelSpec

local C_TAN = Color3.fromRGB(198, 158, 108)
local C_CREAM = Color3.fromRGB(245, 234, 214)
local C_RUNE = Color3.fromRGB(118, 224, 255)
local C_DARK = Color3.fromRGB(28, 22, 18)

local SavannaHare = {
	Id = "SavannaHare",
	DisplayName = "Savanna Scrub Hare",
	Archetype = "HopperCritter" :: RigCore.ArchetypeId,
	DefaultScale = 1.02,
	AccentColor = C_TAN,
}

function SavannaHare.Build(s: number, ctx: RigCore.MutContext, isStatic: boolean, model: Model): RigCore.RigSession
	local session = RigCore.CreateSession(model, s, ctx, isStatic, Vector3.new(0.96, 0.96, 1.32), C_TAN)

	local torso = session:AddBone("Torso", Vector3.new(0, 0.78, 0), {
		{ p = { 0, 0, 0 }, sz = { 0.88, 0.66, 1.14 }, c = C_TAN, tint = "primary" },
		{ p = { 0, -0.20, -0.04 }, sz = { 0.70, 0.28, 0.98 }, c = C_CREAM, tint = "secondary" },
		{ p = { 0, 0.08, 0.62 }, sz = { 0.34, 0.34, 0.32 }, c = C_CREAM, tint = "secondary" },
	})

	local neck = session:AddBone("Neck", Vector3.new(0, 0.96, -0.52), {
		{ p = { 0, 0, 0 }, sz = { 0.56, 0.42, 0.38 }, c = C_TAN, tint = "primary" },
	})

	local head = session:AddBone("Head", Vector3.new(0, 1.24, -0.64), {
		{ p = { 0, 0, 0 }, sz = { 0.74, 0.58, 0.68 }, c = C_TAN, tint = "primary" },
		{ p = { 0, -0.10, -0.34 }, sz = { 0.44, 0.26, 0.24 }, c = C_CREAM, tint = "secondary" },
		{ p = { 0, -0.04, -0.47 }, sz = { 0.14, 0.10, 0.08 }, c = C_DARK, tint = "keep" },
		{ p = { -0.38, 0.06, -0.14 }, sz = { 0.08, 0.16, 0.16 }, c = C_DARK, tint = "keep" },
		{ p = { 0.38, 0.06, -0.14 }, sz = { 0.08, 0.16, 0.16 }, c = C_DARK, tint = "keep" },
	})

	local function makeLongEar(side: number): { VoxelSpec }
		return {
			{ p = { side * 0.04, 0.34, 0.06 }, sz = { 0.18, 0.72, 0.14 }, c = C_TAN, r = { -10, 0, side * -8 }, tint = "primary" },
			{ p = { side * 0.04, 0.36, -0.02 }, sz = { 0.10, 0.52, 0.08 }, c = C_CREAM, r = { -10, 0, side * -8 }, tint = "secondary" },
			{ p = { side * 0.08, 0.72, 0.12 }, sz = { 0.14, 0.14, 0.14 }, c = C_RUNE, m = Enum.Material.Neon, r = { -10, 0, side * -8 }, tint = "keep" },
		}
	end

	local earL = session:AddBone("EarL", Vector3.new(-0.22, 1.50, -0.52), makeLongEar(-1))
	local earR = session:AddBone("EarR", Vector3.new(0.22, 1.50, -0.52), makeLongEar(1))

	local legFL = session:AddBone("LegFL", Vector3.new(-0.30, 0.27, -0.38), {
		{ p = { 0, 0.10, 0 }, sz = { 0.22, 0.44, 0.22 }, c = C_TAN, tint = "primary" },
		{ p = { 0, -0.18, -0.04 }, sz = { 0.26, 0.18, 0.28 }, c = C_CREAM, tint = "secondary" },
	})
	local legFR = session:AddBone("LegFR", Vector3.new(0.30, 0.27, -0.38), {
		{ p = { 0, 0.10, 0 }, sz = { 0.22, 0.44, 0.22 }, c = C_TAN, tint = "primary" },
		{ p = { 0, -0.18, -0.04 }, sz = { 0.26, 0.18, 0.28 }, c = C_CREAM, tint = "secondary" },
	})
	local legBL = session:AddBone("LegBL", Vector3.new(-0.34, 0.27, 0.38), {
		{ p = { 0, 0.14, 0.04 }, sz = { 0.30, 0.50, 0.38 }, c = C_TAN, tint = "primary" },
		{ p = { 0, -0.18, -0.08 }, sz = { 0.34, 0.18, 0.52 }, c = C_CREAM, tint = "secondary" },
	})
	local legBR = session:AddBone("LegBR", Vector3.new(0.34, 0.27, 0.38), {
		{ p = { 0, 0.14, 0.04 }, sz = { 0.30, 0.50, 0.38 }, c = C_TAN, tint = "primary" },
		{ p = { 0, -0.18, -0.08 }, sz = { 0.34, 0.18, 0.52 }, c = C_CREAM, tint = "secondary" },
	})

	if not isStatic then
		session:AttachMotor("RootJoint", session.Root, torso, Vector3.new(0, 0.78, 0))
		session:AttachMotor("NeckJoint", torso, neck, Vector3.new(0, 0.90, -0.46))
		session:AttachMotor("HeadJoint", neck, head, Vector3.new(0, 1.16, -0.58))
		session:AttachMotor("EarLJoint", head, earL, Vector3.new(-0.22, 1.48, -0.52))
		session:AttachMotor("EarRJoint", head, earR, Vector3.new(0.22, 1.48, -0.52))
		session:AttachMotor("LegFLJoint", torso, legFL, Vector3.new(-0.30, 0.54, -0.38))
		session:AttachMotor("LegFRJoint", torso, legFR, Vector3.new(0.30, 0.54, -0.38))
		session:AttachMotor("LegBLJoint", torso, legBL, Vector3.new(-0.34, 0.56, 0.38))
		session:AttachMotor("LegBRJoint", torso, legBR, Vector3.new(0.34, 0.56, 0.38))
	end

	return session
end

return SavannaHare
