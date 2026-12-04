--!strict
-- RedBoar.luau (Pine Woods #07 — Uncommon)
-- Fantasy Voxel Forest Boar with moss-covered hump, curved ivory tusks, and wooden thorn mane.

local VoxelPetsRoot = game:GetService("ReplicatedStorage").Modules.VoxelPets
local RigCore = require(VoxelPetsRoot.RigCore)
local VFXPresets = require(VoxelPetsRoot.VFXPresets)

type VoxelSpec = RigCore.VoxelSpec

local C_RED = Color3.fromRGB(134, 66, 46)
local C_DARK = Color3.fromRGB(64, 34, 28)
local C_TUSK = Color3.fromRGB(242, 232, 206)
local C_MOSS = Color3.fromRGB(82, 186, 86)
local C_EYE = Color3.fromRGB(255, 138, 52)

local RedBoar = {
	Id = "RedBoar",
	DisplayName = "Forest Red Boar",
	Archetype = "QuadrupedBeast" :: RigCore.ArchetypeId,
	DefaultScale = 1.18,
	AccentColor = C_RED,
}

function RedBoar.Build(s: number, ctx: RigCore.MutContext, isStatic: boolean, model: Model): RigCore.RigSession
	local session = RigCore.CreateSession(model, s, ctx, isStatic, Vector3.new(1.36, 1.04, 1.78), C_RED)

	local torso = session:AddBone("Torso", Vector3.new(0, 1.00, 0), {
		{ p = { 0, 0, 0 }, sz = { 1.34, 1.00, 1.72 }, c = C_RED, tint = "primary" },
		{ p = { 0, 0.44, -0.24 }, sz = { 1.06, 0.32, 0.96 }, c = C_MOSS, tint = "keep" },
		{ p = { 0, 0.62, -0.10 }, sz = { 0.24, 0.30, 0.88 }, c = C_DARK, tint = "primary" },
		{ p = { 0, -0.36, 0 }, sz = { 1.08, 0.24, 1.48 }, c = C_DARK, tint = "primary" },
	})

	local neck = session:AddBone("Neck", Vector3.new(0, 1.18, -0.88), {
		{ p = { 0, 0.08, 0 }, sz = { 0.88, 0.72, 0.48 }, c = C_RED, tint = "primary" },
	})

	local head = session:AddBone("Head", Vector3.new(0, 1.30, -1.18), {
		{ p = { 0, 0.04, 0 }, sz = { 1.04, 0.82, 0.86 }, c = C_RED, tint = "primary" },
		{ p = { 0, 0.48, 0.08 }, sz = { 0.26, 0.24, 0.66 }, c = C_DARK, tint = "primary" },
		-- Snout disc
		{ p = { 0, -0.14, -0.52 }, sz = { 0.62, 0.40, 0.34 }, c = C_DARK, tint = "primary" },
		-- Curved ivory tusks
		{ p = { -0.34, -0.16, -0.58 }, sz = { 0.14, 0.28, 0.20 }, c = C_TUSK, r = { 24, 0, 12 }, tint = "secondary" },
		{ p = { 0.34, -0.16, -0.58 }, sz = { 0.14, 0.28, 0.20 }, c = C_TUSK, r = { 24, 0, -12 }, tint = "secondary" },
		{ p = { -0.38, 0.04, -0.64 }, sz = { 0.12, 0.26, 0.14 }, c = C_TUSK, r = { -18, 0, 16 }, tint = "secondary" },
		{ p = { 0.38, 0.04, -0.64 }, sz = { 0.12, 0.26, 0.14 }, c = C_TUSK, r = { -18, 0, -16 }, tint = "secondary" },
		-- Glowing fiery eyes
		{ p = { -0.53, 0.12, -0.22 }, sz = { 0.08, 0.18, 0.18 }, c = C_EYE, m = Enum.Material.Neon, tint = "keep" },
		{ p = { 0.53, 0.12, -0.22 }, sz = { 0.08, 0.18, 0.18 }, c = C_EYE, m = Enum.Material.Neon, tint = "keep" },
	})

	local earL = session:AddBone("EarL", Vector3.new(-0.46, 1.66, -0.94), {
		{ p = { -0.12, 0.08, 0 }, sz = { 0.28, 0.24, 0.16 }, c = C_RED, r = { 0, 0, 28 }, tint = "primary" },
	})
	local earR = session:AddBone("EarR", Vector3.new(0.46, 1.66, -0.94), {
		{ p = { 0.12, 0.08, 0 }, sz = { 0.28, 0.24, 0.16 }, c = C_RED, r = { 0, 0, -28 }, tint = "primary" },
	})

	local function hoofLeg(): { VoxelSpec }
		return {
			{ p = { 0, 0.10, 0 }, sz = { 0.36, 0.46, 0.36 }, c = C_RED, tint = "primary" },
			{ p = { 0, -0.18, -0.02 }, sz = { 0.38, 0.18, 0.38 }, c = C_DARK, tint = "keep" },
		}
	end

	local legFL = session:AddBone("LegFL", Vector3.new(-0.48, 0.27, -0.58), hoofLeg())
	local legFR = session:AddBone("LegFR", Vector3.new(0.48, 0.27, -0.58), hoofLeg())
	local legBL = session:AddBone("LegBL", Vector3.new(-0.48, 0.27, 0.58), hoofLeg())
	local legBR = session:AddBone("LegBR", Vector3.new(0.48, 0.27, 0.58), hoofLeg())

	local tail1 = session:AddBone("Tail1", Vector3.new(0, 1.04, 0.90), {
		{ p = { 0, 0.08, 0.18 }, sz = { 0.18, 0.18, 0.40 }, c = C_DARK, r = { 24, 0, 0 }, tint = "primary" },
	})

	if not isStatic then
		session:AttachMotor("RootJoint", session.Root, torso, Vector3.new(0, 1.00, 0))
		session:AttachMotor("NeckJoint", torso, neck, Vector3.new(0, 1.14, -0.82))
		session:AttachMotor("HeadJoint", neck, head, Vector3.new(0, 1.24, -1.08))
		session:AttachMotor("EarLJoint", head, earL, Vector3.new(-0.44, 1.62, -0.94))
		session:AttachMotor("EarRJoint", head, earR, Vector3.new(0.44, 1.62, -0.94))
		session:AttachMotor("LegFLJoint", torso, legFL, Vector3.new(-0.48, 0.62, -0.58))
		session:AttachMotor("LegFRJoint", torso, legFR, Vector3.new(0.48, 0.62, -0.58))
		session:AttachMotor("LegBLJoint", torso, legBL, Vector3.new(-0.48, 0.62, 0.58))
		session:AttachMotor("LegBRJoint", torso, legBR, Vector3.new(0.48, 0.62, 0.58))
		session:AttachMotor("Tail1Joint", torso, tail1, Vector3.new(0, 1.02, 0.84))
	end

	return session
end

return RedBoar
