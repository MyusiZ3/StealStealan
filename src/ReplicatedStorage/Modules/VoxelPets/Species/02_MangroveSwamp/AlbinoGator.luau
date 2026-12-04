--!strict
-- AlbinoGator.luau (Mangrove Swamp #21 — Epic)
-- Pearl-white & pale-jade-bellied Albino Alligator with ruby-crimson eyes,
-- jagged dorsal scutes, wide toothed snout, 3-segment ridged tail, and misty Epic aura.

local VoxelPetsRoot = game:GetService("ReplicatedStorage").Modules.VoxelPets
local RigCore = require(VoxelPetsRoot.RigCore)
local VFXPresets = require(VoxelPetsRoot.VFXPresets)

type VoxelSpec = RigCore.VoxelSpec

local C_PEARL = Color3.fromRGB(238, 242, 245)
local C_JADE = Color3.fromRGB(196, 224, 216)
local C_RUBY = Color3.fromRGB(245, 76, 98)
local C_IVORY = Color3.fromRGB(252, 250, 240)
local C_DARK = Color3.fromRGB(36, 18, 24)

local AlbinoGator = {
	Id = "AlbinoGator",
	DisplayName = "Albino Gator",
	Archetype = "QuadrupedBeast" :: RigCore.ArchetypeId,
	DefaultScale = 1.24,
	AccentColor = C_RUBY,
}

function AlbinoGator.Build(s: number, ctx: RigCore.MutContext, isStatic: boolean, model: Model): RigCore.RigSession
	local session = RigCore.CreateSession(model, s, ctx, isStatic, Vector3.new(1.36, 0.88, 2.24), C_PEARL)

	local torso = session:AddBone("Torso", Vector3.new(0, 0.66, 0), {
		{ p = { 0, 0, 0 }, sz = { 1.24, 0.62, 1.88 }, c = C_PEARL, tint = "primary" },
		{ p = { 0, -0.28, 0 }, sz = { 1.04, 0.18, 1.74 }, c = C_JADE, tint = "secondary" },
		-- Jagged pearl-jade dorsal scute rows
		{ p = { -0.26, 0.38, -0.54 }, sz = { 0.16, 0.18, 0.28 }, c = C_JADE, tint = "secondary" },
		{ p = { 0.26, 0.38, -0.54 }, sz = { 0.16, 0.18, 0.28 }, c = C_JADE, tint = "secondary" },
		{ p = { -0.26, 0.38, 0.02 }, sz = { 0.16, 0.20, 0.28 }, c = C_JADE, tint = "secondary" },
		{ p = { 0.26, 0.38, 0.02 }, sz = { 0.16, 0.20, 0.28 }, c = C_JADE, tint = "secondary" },
		{ p = { -0.26, 0.38, 0.56 }, sz = { 0.16, 0.18, 0.28 }, c = C_JADE, tint = "secondary" },
		{ p = { 0.26, 0.38, 0.56 }, sz = { 0.16, 0.18, 0.28 }, c = C_JADE, tint = "secondary" },
	})

	local neck = session:AddBone("Neck", Vector3.new(0, 0.70, -1.04), {
		{ p = { 0, 0, 0 }, sz = { 0.94, 0.52, 0.44 }, c = C_PEARL, tint = "primary" },
		{ p = { 0, -0.22, 0 }, sz = { 0.78, 0.16, 0.38 }, c = C_JADE, tint = "secondary" },
	})

	local head = session:AddBone("Head", Vector3.new(0, 0.76, -1.48), {
		{ p = { 0, 0.04, 0 }, sz = { 0.96, 0.46, 0.76 }, c = C_PEARL, tint = "primary" },
		-- Wide toothed alligator snout
		{ p = { 0, -0.02, -0.66 }, sz = { 0.72, 0.28, 0.72 }, c = C_PEARL, tint = "primary" },
		{ p = { 0, -0.20, -0.64 }, sz = { 0.66, 0.14, 0.68 }, c = C_JADE, tint = "secondary" },
		-- Interlocking ivory teeth
		{ p = { -0.30, -0.14, -0.44 }, sz = { 0.08, 0.12, 0.10 }, c = C_IVORY, tint = "keep" },
		{ p = { 0.30, -0.14, -0.44 }, sz = { 0.08, 0.12, 0.10 }, c = C_IVORY, tint = "keep" },
		{ p = { -0.28, -0.14, -0.76 }, sz = { 0.08, 0.12, 0.10 }, c = C_IVORY, tint = "keep" },
		{ p = { 0.28, -0.14, -0.76 }, sz = { 0.08, 0.12, 0.10 }, c = C_IVORY, tint = "keep" },
		-- Raised ruby eye ridges
		{ p = { -0.32, 0.28, -0.14 }, sz = { 0.22, 0.16, 0.26 }, c = C_PEARL, tint = "primary" },
		{ p = { 0.32, 0.28, -0.14 }, sz = { 0.22, 0.16, 0.26 }, c = C_PEARL, tint = "primary" },
		{ p = { -0.42, 0.24, -0.16 }, sz = { 0.08, 0.14, 0.16 }, c = C_RUBY, m = Enum.Material.Neon, tint = "keep" },
		{ p = { 0.42, 0.24, -0.16 }, sz = { 0.08, 0.14, 0.16 }, c = C_RUBY, m = Enum.Material.Neon, tint = "keep" },
		{ p = { -0.44, 0.24, -0.16 }, sz = { 0.06, 0.10, 0.06 }, c = C_DARK, tint = "keep" },
		{ p = { 0.44, 0.24, -0.16 }, sz = { 0.06, 0.10, 0.06 }, c = C_DARK, tint = "keep" },
	})

	local function makeGatorLeg(): { VoxelSpec }
		return {
			{ p = { 0, 0.10, 0 }, sz = { 0.34, 0.46, 0.34 }, c = C_PEARL, tint = "primary" },
			{ p = { 0, -0.18, -0.04 }, sz = { 0.38, 0.18, 0.44 }, c = C_JADE, tint = "secondary" },
			{ p = { -0.10, -0.20, -0.30 }, sz = { 0.08, 0.10, 0.12 }, c = C_IVORY, tint = "keep" },
			{ p = { 0.10, -0.20, -0.30 }, sz = { 0.08, 0.10, 0.12 }, c = C_IVORY, tint = "keep" },
		}
	end

	local legFL = session:AddBone("LegFL", Vector3.new(-0.58, 0.27, -0.60), makeGatorLeg())
	local legFR = session:AddBone("LegFR", Vector3.new(0.58, 0.27, -0.60), makeGatorLeg())
	local legBL = session:AddBone("LegBL", Vector3.new(-0.58, 0.27, 0.62), makeGatorLeg())
	local legBR = session:AddBone("LegBR", Vector3.new(0.58, 0.27, 0.62), makeGatorLeg())

	local tail1 = session:AddBone("Tail1", Vector3.new(0, 0.56, 0.96), {
		{ p = { 0, 0, 0.36 }, sz = { 0.78, 0.46, 0.82 }, c = C_PEARL, tint = "primary" },
		{ p = { 0, 0.28, 0.36 }, sz = { 0.18, 0.16, 0.56 }, c = C_JADE, tint = "secondary" },
	})
	local tail2 = session:AddBone("Tail2", Vector3.new(0, 0.52, 1.72), {
		{ p = { 0, 0, 0.34 }, sz = { 0.52, 0.34, 0.76 }, c = C_PEARL, tint = "primary" },
		{ p = { 0, 0.22, 0.34 }, sz = { 0.14, 0.14, 0.50 }, c = C_JADE, tint = "secondary" },
	})
	local tail3 = session:AddBone("Tail3", Vector3.new(0, 0.48, 2.40), {
		{ p = { 0, 0, 0.30 }, sz = { 0.28, 0.22, 0.66 }, c = C_JADE, tint = "secondary" },
	})

	if not isStatic then
		session:AttachMotor("RootJoint", session.Root, torso, Vector3.new(0, 0.66, 0))
		session:AttachMotor("NeckJoint", torso, neck, Vector3.new(0, 0.68, -0.92))
		session:AttachMotor("HeadJoint", neck, head, Vector3.new(0, 0.74, -1.24))
		session:AttachMotor("LegFLJoint", torso, legFL, Vector3.new(-0.58, 0.52, -0.60))
		session:AttachMotor("LegFRJoint", torso, legFR, Vector3.new(0.58, 0.52, -0.60))
		session:AttachMotor("LegBLJoint", torso, legBL, Vector3.new(-0.58, 0.52, 0.62))
		session:AttachMotor("LegBRJoint", torso, legBR, Vector3.new(0.58, 0.52, 0.62))
		session:AttachMotor("Tail1Joint", torso, tail1, Vector3.new(0, 0.56, 0.92))
		session:AttachMotor("Tail2Joint", tail1, tail2, Vector3.new(0, 0.52, 1.68))
		session:AttachMotor("Tail3Joint", tail2, tail3, Vector3.new(0, 0.48, 2.36))

		VFXPresets.AttachBodyAura(torso, s, Vector3.new(0, 0.24, 0), "AlbinoMistVFX", { C_PEARL, C_JADE, C_RUBY }, 7, 0.24)
	end

	return session
end

return AlbinoGator
