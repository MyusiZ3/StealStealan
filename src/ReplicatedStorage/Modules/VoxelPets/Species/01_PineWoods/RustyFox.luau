--!strict
-- RustyFox.luau (Pine Woods #01 — Common)
-- Fantasy Voxel Fox with layered emerald leaf scarf, fluffy white-tipped tail, and pointed ears.

local VoxelPetsRoot = game:GetService("ReplicatedStorage").Modules.VoxelPets
local RigCore = require(VoxelPetsRoot.RigCore)
local VFXPresets = require(VoxelPetsRoot.VFXPresets)

type VoxelSpec = RigCore.VoxelSpec

local C_ORANGE = Color3.fromRGB(228, 108, 44)
local C_RUST = Color3.fromRGB(186, 74, 30)
local C_CREAM = Color3.fromRGB(248, 240, 224)
local C_LEAF = Color3.fromRGB(76, 214, 118)
local C_DARK = Color3.fromRGB(28, 24, 26)

local RustyFox = {
	Id = "RustyFox",
	DisplayName = "Rusty Fox",
	Archetype = "QuadrupedFeline" :: RigCore.ArchetypeId,
	DefaultScale = 1.08,
	AccentColor = C_ORANGE,
}

function RustyFox.Build(s: number, ctx: RigCore.MutContext, isStatic: boolean, model: Model): RigCore.RigSession
	local session = RigCore.CreateSession(model, s, ctx, isStatic, Vector3.new(1.18, 0.96, 1.66), C_ORANGE)

	local torso = session:AddBone("Torso", Vector3.new(0, 0.96, 0), {
		{ p = { 0, 0, 0 }, sz = { 1.12, 0.86, 1.62 }, c = C_ORANGE, tint = "primary" },
		{ p = { 0, 0.34, 0.05 }, sz = { 0.84, 0.24, 1.38 }, c = C_RUST, tint = "primary" },
		{ p = { 0, -0.28, -0.06 }, sz = { 0.86, 0.32, 1.36 }, c = C_CREAM, tint = "secondary" },
		{ p = { 0, 0.08, -0.78 }, sz = { 1.04, 0.72, 0.42 }, c = C_CREAM, tint = "secondary" },
	})

	local bow = session:AddBone("BowRibbon", Vector3.new(0, 1.14, -0.78), {
		{ p = { 0, 0, 0 }, sz = { 1.02, 0.20, 0.46 }, c = C_LEAF, tint = "keep" },
		{ p = { -0.34, -0.18, -0.22 }, sz = { 0.26, 0.42, 0.14 }, c = C_LEAF, r = { -12, 0, -14 }, tint = "keep" },
		{ p = { 0.28, -0.12, -0.24 }, sz = { 0.20, 0.28, 0.14 }, c = C_LEAF, r = { -8, 0, 18 }, tint = "keep" },
	})

	local neck = session:AddBone("Neck", Vector3.new(0, 1.34, -0.74), {
		{ p = { 0, 0.14, 0 }, sz = { 0.62, 0.52, 0.60 }, c = C_ORANGE, tint = "primary" },
		{ p = { 0, 0.36, -0.04 }, sz = { 0.44, 0.26, 0.44 }, c = C_ORANGE, tint = "primary" },
	})

	local head = session:AddBone("Head", Vector3.new(0, 1.92, -0.96), {
		{ p = { 0, 0.04, -0.02 }, sz = { 0.96, 0.76, 0.88 }, c = C_ORANGE, tint = "primary" },
		{ p = { -0.44, -0.14, -0.10 }, sz = { 0.24, 0.32, 0.48 }, c = C_CREAM, tint = "secondary" },
		{ p = { 0.44, -0.14, -0.10 }, sz = { 0.24, 0.32, 0.48 }, c = C_CREAM, tint = "secondary" },
		{ p = { 0, -0.14, -0.54 }, sz = { 0.46, 0.30, 0.40 }, c = C_CREAM, tint = "secondary" },
		{ p = { 0, -0.04, -0.74 }, sz = { 0.18, 0.14, 0.12 }, c = C_DARK, tint = "keep" },
		{ p = { -0.49, 0.08, -0.24 }, sz = { 0.08, 0.22, 0.22 }, c = C_DARK, tint = "keep" },
		{ p = { 0.49, 0.08, -0.24 }, sz = { 0.08, 0.22, 0.22 }, c = C_DARK, tint = "keep" },
		{ p = { -0.49, 0.13, -0.28 }, sz = { 0.09, 0.08, 0.08 }, c = Color3.new(1, 1, 1), tint = "keep" },
		{ p = { 0.49, 0.13, -0.28 }, sz = { 0.09, 0.08, 0.08 }, c = Color3.new(1, 1, 1), tint = "keep" },
	})

	local earL = session:AddBone("EarL", Vector3.new(-0.34, 2.34, -0.84), {
		{ p = { 0, 0.16, 0 }, sz = { 0.28, 0.42, 0.22 }, c = C_ORANGE, r = { 0, 0, 12 }, tint = "primary" },
		{ p = { 0, 0.34, 0 }, sz = { 0.16, 0.18, 0.14 }, c = C_DARK, r = { 0, 0, 12 }, tint = "keep" },
		{ p = { 0, 0.14, -0.08 }, sz = { 0.14, 0.26, 0.10 }, c = C_CREAM, r = { 0, 0, 12 }, tint = "secondary" },
	})
	local earR = session:AddBone("EarR", Vector3.new(0.34, 2.34, -0.84), {
		{ p = { 0, 0.16, 0 }, sz = { 0.28, 0.42, 0.22 }, c = C_ORANGE, r = { 0, 0, -12 }, tint = "primary" },
		{ p = { 0, 0.34, 0 }, sz = { 0.16, 0.18, 0.14 }, c = C_DARK, r = { 0, 0, -12 }, tint = "keep" },
		{ p = { 0, 0.14, -0.08 }, sz = { 0.14, 0.26, 0.10 }, c = C_CREAM, r = { 0, 0, -12 }, tint = "secondary" },
	})

	local function legVoxels(): { VoxelSpec }
		return {
			{ p = { 0, 0.10, 0 }, sz = { 0.30, 0.46, 0.30 }, c = C_ORANGE, tint = "primary" },
			{ p = { 0, -0.18, -0.02 }, sz = { 0.34, 0.18, 0.38 }, c = C_DARK, tint = "keep" },
		}
	end

	local legFL = session:AddBone("LegFL", Vector3.new(-0.40, 0.27, -0.54), legVoxels())
	local legFR = session:AddBone("LegFR", Vector3.new(0.40, 0.27, -0.54), legVoxels())
	local legBL = session:AddBone("LegBL", Vector3.new(-0.42, 0.27, 0.54), legVoxels())
	local legBR = session:AddBone("LegBR", Vector3.new(0.42, 0.27, 0.54), legVoxels())

	local tail1 = session:AddBone("Tail1", Vector3.new(0, 0.98, 0.84), {
		{ p = { 0, 0.10, 0.28 }, sz = { 0.44, 0.44, 0.64 }, c = C_ORANGE, r = { 18, 0, 0 }, tint = "primary" },
	})
	local tail2 = session:AddBone("Tail2", Vector3.new(0, 1.16, 1.38), {
		{ p = { 0, 0.12, 0.26 }, sz = { 0.54, 0.54, 0.64 }, c = C_ORANGE, r = { 24, 0, 0 }, tint = "primary" },
		{ p = { 0, 0.24, 0.54 }, sz = { 0.44, 0.44, 0.36 }, c = C_CREAM, r = { 24, 0, 0 }, tint = "secondary" },
	})

	if not isStatic then
		session:AttachMotor("RootJoint", session.Root, torso, Vector3.new(0, 0.96, 0))
		session:AttachMotor("BowJoint", torso, bow, Vector3.new(0, 1.14, -0.78))
		session:AttachMotor("NeckJoint", torso, neck, Vector3.new(0, 1.24, -0.70))
		session:AttachMotor("HeadJoint", neck, head, Vector3.new(0, 1.72, -0.88))
		session:AttachMotor("EarLJoint", head, earL, Vector3.new(-0.34, 2.24, -0.84))
		session:AttachMotor("EarRJoint", head, earR, Vector3.new(0.34, 2.24, -0.84))
		session:AttachMotor("LegFLJoint", torso, legFL, Vector3.new(-0.40, 0.62, -0.54))
		session:AttachMotor("LegFRJoint", torso, legFR, Vector3.new(0.40, 0.62, -0.54))
		session:AttachMotor("LegBLJoint", torso, legBL, Vector3.new(-0.42, 0.62, 0.54))
		session:AttachMotor("LegBRJoint", torso, legBR, Vector3.new(0.42, 0.62, 0.54))
		session:AttachMotor("Tail1Joint", torso, tail1, Vector3.new(0, 0.98, 0.78))
		session:AttachMotor("Tail2Joint", tail1, tail2, Vector3.new(0, 1.14, 1.30))
	end

	return session
end

return RustyFox
