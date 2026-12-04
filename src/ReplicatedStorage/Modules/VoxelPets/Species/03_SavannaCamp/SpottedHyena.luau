--!strict
-- SpottedHyena.luau (Savanna Camp #28 — Uncommon)
-- Spotted Laughing Hyena with jagged dorsal ridge mane and glowing amber eyes.

local VoxelPetsRoot = game:GetService("ReplicatedStorage").Modules.VoxelPets
local RigCore = require(VoxelPetsRoot.RigCore)

type VoxelSpec = RigCore.VoxelSpec

local C_TAN = Color3.fromRGB(178, 138, 88)
local C_DARK = Color3.fromRGB(64, 48, 36)
local C_AMBER = Color3.fromRGB(255, 192, 64)
local C_NOSE = Color3.fromRGB(24, 20, 18)

local SpottedHyena = {
	Id = "SpottedHyena",
	DisplayName = "Laughing Hyena",
	Archetype = "QuadrupedFeline" :: RigCore.ArchetypeId,
	DefaultScale = 1.08,
	AccentColor = C_AMBER,
}

function SpottedHyena.Build(s: number, ctx: RigCore.MutContext, isStatic: boolean, model: Model): RigCore.RigSession
	local session = RigCore.CreateSession(model, s, ctx, isStatic, Vector3.new(0.98, 1.04, 1.56), C_TAN)

	local torso = session:AddBone("Torso", Vector3.new(0, 0.86, 0), {
		{ p = { 0, 0, 0 }, sz = { 0.86, 0.68, 1.32 }, c = C_TAN, tint = "primary" },
		-- Jagged dark dorsal mane
		{ p = { 0, 0.42, -0.34 }, sz = { 0.22, 0.24, 0.36 }, c = C_DARK, r = { 16, 0, 0 }, tint = "secondary" },
		{ p = { 0, 0.40, 0.04 }, sz = { 0.20, 0.22, 0.34 }, c = C_DARK, r = { 16, 0, 0 }, tint = "secondary" },
		{ p = { 0, 0.38, 0.38 }, sz = { 0.16, 0.18, 0.28 }, c = C_DARK, r = { 16, 0, 0 }, tint = "secondary" },
		-- Hyena spots
		{ p = { -0.44, 0.04, -0.22 }, sz = { 0.06, 0.18, 0.18 }, c = C_DARK, tint = "secondary" },
		{ p = { 0.44, 0.04, -0.22 }, sz = { 0.06, 0.18, 0.18 }, c = C_DARK, tint = "secondary" },
		{ p = { -0.44, -0.06, 0.24 }, sz = { 0.06, 0.18, 0.18 }, c = C_DARK, tint = "secondary" },
		{ p = { 0.44, -0.06, 0.24 }, sz = { 0.06, 0.18, 0.18 }, c = C_DARK, tint = "secondary" },
	})

	local neck = session:AddBone("Neck", Vector3.new(0, 1.06, -0.66), {
		{ p = { 0, 0.04, -0.02 }, sz = { 0.62, 0.56, 0.44 }, c = C_TAN, r = { 12, 0, 0 }, tint = "primary" },
		{ p = { 0, 0.22, 0.18 }, sz = { 0.22, 0.38, 0.22 }, c = C_DARK, r = { 12, 0, 0 }, tint = "secondary" },
	})

	local head = session:AddBone("Head", Vector3.new(0, 1.24, -1.00), {
		{ p = { 0, 0, 0 }, sz = { 0.72, 0.56, 0.66 }, c = C_TAN, tint = "primary" },
		{ p = { 0, -0.08, -0.38 }, sz = { 0.46, 0.32, 0.30 }, c = C_DARK, tint = "secondary" },
		{ p = { 0, -0.02, -0.54 }, sz = { 0.16, 0.12, 0.08 }, c = C_NOSE, tint = "keep" },
		{ p = { -0.37, 0.08, -0.14 }, sz = { 0.08, 0.14, 0.16 }, c = C_AMBER, m = Enum.Material.Neon, tint = "keep" },
		{ p = { 0.37, 0.08, -0.14 }, sz = { 0.08, 0.14, 0.16 }, c = C_AMBER, m = Enum.Material.Neon, tint = "keep" },
	})

	local earL = session:AddBone("EarL", Vector3.new(-0.28, 1.54, -0.88), {
		{ p = { 0, 0.12, 0 }, sz = { 0.16, 0.26, 0.14 }, c = C_DARK, tint = "secondary" },
	})
	local earR = session:AddBone("EarR", Vector3.new(0.28, 1.54, -0.88), {
		{ p = { 0, 0.12, 0 }, sz = { 0.16, 0.26, 0.14 }, c = C_DARK, tint = "secondary" },
	})

	local function makeLeg(): { VoxelSpec }
		return {
			{ p = { 0, 0.10, 0 }, sz = { 0.24, 0.48, 0.24 }, c = C_TAN, tint = "primary" },
			{ p = { 0, -0.18, -0.04 }, sz = { 0.28, 0.18, 0.30 }, c = C_DARK, tint = "secondary" },
		}
	end

	local legFL = session:AddBone("LegFL", Vector3.new(-0.30, 0.27, -0.46), makeLeg())
	local legFR = session:AddBone("LegFR", Vector3.new(0.30, 0.27, -0.46), makeLeg())
	local legBL = session:AddBone("LegBL", Vector3.new(-0.30, 0.27, 0.46), makeLeg())
	local legBR = session:AddBone("LegBR", Vector3.new(0.30, 0.27, 0.46), makeLeg())

	local tail1 = session:AddBone("Tail1", Vector3.new(0, 0.90, 0.68), {
		{ p = { 0, -0.08, 0.20 }, sz = { 0.18, 0.18, 0.46 }, c = C_DARK, r = { -22, 0, 0 }, tint = "secondary" },
	})

	if not isStatic then
		session:AttachMotor("RootJoint", session.Root, torso, Vector3.new(0, 0.86, 0))
		session:AttachMotor("NeckJoint", torso, neck, Vector3.new(0, 0.98, -0.58))
		session:AttachMotor("HeadJoint", neck, head, Vector3.new(0, 1.16, -0.86))
		session:AttachMotor("EarLJoint", head, earL, Vector3.new(-0.28, 1.50, -0.88))
		session:AttachMotor("EarRJoint", head, earR, Vector3.new(0.28, 1.50, -0.88))
		session:AttachMotor("LegFLJoint", torso, legFL, Vector3.new(-0.30, 0.56, -0.46))
		session:AttachMotor("LegFRJoint", torso, legFR, Vector3.new(0.30, 0.56, -0.46))
		session:AttachMotor("LegBLJoint", torso, legBL, Vector3.new(-0.30, 0.56, 0.46))
		session:AttachMotor("LegBRJoint", torso, legBR, Vector3.new(0.30, 0.56, 0.46))
		session:AttachMotor("Tail1Joint", torso, tail1, Vector3.new(0, 0.88, 0.64))
	end

	return session
end

return SpottedHyena
