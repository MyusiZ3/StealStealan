--!strict
-- MossbackGrizzly.luau (Pine Woods #64 — Epic)
-- Ancient Fantasy Voxel Grizzly Bear with stone-moss back armor, glowing mushrooms, and amber crystal claws.

local VoxelPetsRoot = game:GetService("ReplicatedStorage").Modules.VoxelPets
local RigCore = require(VoxelPetsRoot.RigCore)
local VFXPresets = require(VoxelPetsRoot.VFXPresets)

type VoxelSpec = RigCore.VoxelSpec

local C_BROWN = Color3.fromRGB(102, 78, 56)
local C_STONE = Color3.fromRGB(118, 126, 118)
local C_MOSS = Color3.fromRGB(84, 178, 72)
local C_SHROOM = Color3.fromRGB(255, 220, 74)
local C_SNOUT = Color3.fromRGB(178, 146, 112)
local C_DARK = Color3.fromRGB(24, 20, 18)

local MossbackGrizzly = {
	Id = "MossbackGrizzly",
	DisplayName = "Mossback Grizzly",
	Archetype = "QuadrupedBeast" :: RigCore.ArchetypeId,
	DefaultScale = 1.36,
	AccentColor = C_MOSS,
}

function MossbackGrizzly.Build(s: number, ctx: RigCore.MutContext, isStatic: boolean, model: Model): RigCore.RigSession
	local session = RigCore.CreateSession(model, s, ctx, isStatic, Vector3.new(1.58, 1.24, 2.02), C_BROWN)

	local torso = session:AddBone("Torso", Vector3.new(0, 1.18, 0), {
		{ p = { 0, 0, 0 }, sz = { 1.54, 1.18, 1.98 }, c = C_BROWN, tint = "primary" },
		-- Stone & moss back armor
		{ p = { 0, 0.56, 0.08 }, sz = { 1.36, 0.34, 1.62 }, c = C_STONE, tint = "keep" },
		{ p = { 0, 0.72, 0.08 }, sz = { 1.24, 0.20, 1.48 }, c = C_MOSS, tint = "secondary" },
		-- Glowing forest mushrooms on back
		{ p = { -0.34, 0.90, 0.24 }, sz = { 0.12, 0.20, 0.12 }, c = C_SNOUT, tint = "keep" },
		{ p = { -0.34, 1.04, 0.24 }, sz = { 0.34, 0.14, 0.34 }, c = C_SHROOM, m = Enum.Material.Neon, tint = "keep" },
		{ p = { 0.30, 0.88, -0.18 }, sz = { 0.10, 0.18, 0.10 }, c = C_SNOUT, tint = "keep" },
		{ p = { 0.30, 1.00, -0.18 }, sz = { 0.28, 0.12, 0.28 }, c = C_SHROOM, m = Enum.Material.Neon, tint = "keep" },
	})

	local neck = session:AddBone("Neck", Vector3.new(0, 1.44, -0.98), {
		{ p = { 0, 0.10, 0 }, sz = { 1.04, 0.84, 0.56 }, c = C_BROWN, tint = "primary" },
	})

	local head = session:AddBone("Head", Vector3.new(0, 1.72, -1.32), {
		{ p = { 0, 0.04, 0 }, sz = { 1.18, 0.96, 0.96 }, c = C_BROWN, tint = "primary" },
		{ p = { 0, 0.48, 0.08 }, sz = { 0.92, 0.20, 0.72 }, c = C_MOSS, tint = "secondary" },
		{ p = { 0, -0.16, -0.54 }, sz = { 0.64, 0.42, 0.38 }, c = C_SNOUT, tint = "keep" },
		{ p = { 0, -0.02, -0.74 }, sz = { 0.24, 0.18, 0.12 }, c = C_DARK, tint = "keep" },
		{ p = { -0.60, 0.14, -0.24 }, sz = { 0.08, 0.22, 0.22 }, c = C_SHROOM, m = Enum.Material.Neon, tint = "keep" },
		{ p = { 0.60, 0.14, -0.24 }, sz = { 0.08, 0.22, 0.22 }, c = C_SHROOM, m = Enum.Material.Neon, tint = "keep" },
	})

	local earL = session:AddBone("EarL", Vector3.new(-0.46, 2.22, -1.14), {
		{ p = { 0, 0.10, 0 }, sz = { 0.28, 0.28, 0.18 }, c = C_BROWN, tint = "primary" },
	})
	local earR = session:AddBone("EarR", Vector3.new(0.46, 2.22, -1.14), {
		{ p = { 0, 0.10, 0 }, sz = { 0.28, 0.28, 0.18 }, c = C_BROWN, tint = "primary" },
	})

	local function bearLeg(): { VoxelSpec }
		return {
			{ p = { 0, 0.16, 0 }, sz = { 0.48, 0.60, 0.48 }, c = C_BROWN, tint = "primary" },
			{ p = { 0, -0.18, -0.04 }, sz = { 0.52, 0.18, 0.54 }, c = C_STONE, tint = "keep" },
			{ p = { -0.14, -0.20, -0.34 }, sz = { 0.10, 0.10, 0.16 }, c = C_SHROOM, m = Enum.Material.Neon, tint = "keep" },
			{ p = { 0.14, -0.20, -0.34 }, sz = { 0.10, 0.10, 0.16 }, c = C_SHROOM, m = Enum.Material.Neon, tint = "keep" },
		}
	end

	local legFL = session:AddBone("LegFL", Vector3.new(-0.58, 0.27, -0.68), bearLeg())
	local legFR = session:AddBone("LegFR", Vector3.new(0.58, 0.27, -0.68), bearLeg())
	local legBL = session:AddBone("LegBL", Vector3.new(-0.58, 0.27, 0.68), bearLeg())
	local legBR = session:AddBone("LegBR", Vector3.new(0.58, 0.27, 0.68), bearLeg())

	local tail1 = session:AddBone("Tail1", Vector3.new(0, 1.18, 1.02), {
		{ p = { 0, 0.04, 0.14 }, sz = { 0.34, 0.30, 0.28 }, c = C_MOSS, tint = "secondary" },
	})

	if not isStatic then
		session:AttachMotor("RootJoint", session.Root, torso, Vector3.new(0, 1.18, 0))
		session:AttachMotor("NeckJoint", torso, neck, Vector3.new(0, 1.38, -0.90))
		session:AttachMotor("HeadJoint", neck, head, Vector3.new(0, 1.62, -1.20))
		session:AttachMotor("EarLJoint", head, earL, Vector3.new(-0.46, 2.16, -1.14))
		session:AttachMotor("EarRJoint", head, earR, Vector3.new(0.46, 2.16, -1.14))
		session:AttachMotor("LegFLJoint", torso, legFL, Vector3.new(-0.58, 0.74, -0.68))
		session:AttachMotor("LegFRJoint", torso, legFR, Vector3.new(0.58, 0.74, -0.68))
		session:AttachMotor("LegBLJoint", torso, legBL, Vector3.new(-0.58, 0.74, 0.68))
		session:AttachMotor("LegBRJoint", torso, legBR, Vector3.new(0.58, 0.74, 0.68))
		session:AttachMotor("Tail1Joint", torso, tail1, Vector3.new(0, 1.18, 0.94))
		VFXPresets.AttachBodyAura(torso, s, Vector3.new(0, 0.6, 0), "ForestSporeAura", { C_MOSS, C_SHROOM }, 6, 0.25)
	end

	return session
end

return MossbackGrizzly
