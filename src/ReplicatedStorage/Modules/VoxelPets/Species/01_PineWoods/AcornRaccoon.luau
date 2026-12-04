--!strict
-- AcornRaccoon.luau (Pine Woods #05 — Uncommon)
-- Fantasy Voxel Raccoon with bandit mask, ringed bushy tail, and forest leaf cloak.

local VoxelPetsRoot = game:GetService("ReplicatedStorage").Modules.VoxelPets
local RigCore = require(VoxelPetsRoot.RigCore)
local VFXPresets = require(VoxelPetsRoot.VFXPresets)

type VoxelSpec = RigCore.VoxelSpec

local C_GRAY = Color3.fromRGB(122, 126, 134)
local C_LIGHT = Color3.fromRGB(216, 220, 228)
local C_MASK = Color3.fromRGB(40, 42, 50)
local C_CLOAK = Color3.fromRGB(64, 168, 86)
local C_GOLD = Color3.fromRGB(255, 220, 92)

local AcornRaccoon = {
	Id = "AcornRaccoon",
	DisplayName = "Acorn Raccoon",
	Archetype = "QuadrupedFeline" :: RigCore.ArchetypeId,
	DefaultScale = 1.08,
	AccentColor = C_CLOAK,
}

function AcornRaccoon.Build(s: number, ctx: RigCore.MutContext, isStatic: boolean, model: Model): RigCore.RigSession
	local session = RigCore.CreateSession(model, s, ctx, isStatic, Vector3.new(1.18, 0.96, 1.56), C_GRAY)

	local torso = session:AddBone("Torso", Vector3.new(0, 0.92, 0), {
		{ p = { 0, 0, 0 }, sz = { 1.14, 0.86, 1.52 }, c = C_GRAY, tint = "primary" },
		{ p = { 0, -0.26, 0 }, sz = { 0.88, 0.28, 1.28 }, c = C_LIGHT, tint = "secondary" },
		-- Forest leaf cloak over back
		{ p = { 0, 0.34, -0.06 }, sz = { 1.22, 0.22, 1.24 }, c = C_CLOAK, tint = "keep" },
	})

	local neck = session:AddBone("Neck", Vector3.new(0, 1.28, -0.68), {
		{ p = { 0, 0.12, 0 }, sz = { 0.64, 0.48, 0.56 }, c = C_GRAY, tint = "primary" },
	})

	local head = session:AddBone("Head", Vector3.new(0, 1.82, -0.90), {
		{ p = { 0, 0.02, 0 }, sz = { 0.96, 0.74, 0.84 }, c = C_GRAY, tint = "primary" },
		{ p = { -0.40, -0.12, -0.16 }, sz = { 0.24, 0.30, 0.40 }, c = C_LIGHT, tint = "secondary" },
		{ p = { 0.40, -0.12, -0.16 }, sz = { 0.24, 0.30, 0.40 }, c = C_LIGHT, tint = "secondary" },
		-- Bandit mask across eyes
		{ p = { 0, 0.06, -0.40 }, sz = { 0.98, 0.28, 0.18 }, c = C_MASK, tint = "keep" },
		{ p = { 0, -0.12, -0.50 }, sz = { 0.42, 0.28, 0.32 }, c = C_LIGHT, tint = "secondary" },
		{ p = { 0, -0.04, -0.68 }, sz = { 0.16, 0.12, 0.10 }, c = C_MASK, tint = "keep" },
		{ p = { -0.26, 0.07, -0.48 }, sz = { 0.16, 0.16, 0.08 }, c = C_GOLD, m = Enum.Material.Neon, tint = "keep" },
		{ p = { 0.26, 0.07, -0.48 }, sz = { 0.16, 0.16, 0.08 }, c = C_GOLD, m = Enum.Material.Neon, tint = "keep" },
	})

	local earL = session:AddBone("EarL", Vector3.new(-0.32, 2.22, -0.78), {
		{ p = { 0, 0.10, 0 }, sz = { 0.24, 0.26, 0.18 }, c = C_GRAY, tint = "primary" },
		{ p = { 0, 0.10, -0.06 }, sz = { 0.14, 0.16, 0.10 }, c = C_LIGHT, tint = "secondary" },
	})
	local earR = session:AddBone("EarR", Vector3.new(0.32, 2.22, -0.78), {
		{ p = { 0, 0.10, 0 }, sz = { 0.24, 0.26, 0.18 }, c = C_GRAY, tint = "primary" },
		{ p = { 0, 0.10, -0.06 }, sz = { 0.14, 0.16, 0.10 }, c = C_LIGHT, tint = "secondary" },
	})

	local function legVoxels(): { VoxelSpec }
		return {
			{ p = { 0, 0.10, 0 }, sz = { 0.30, 0.46, 0.30 }, c = C_GRAY, tint = "primary" },
			{ p = { 0, -0.18, -0.02 }, sz = { 0.34, 0.18, 0.38 }, c = C_MASK, tint = "keep" },
		}
	end

	local legFL = session:AddBone("LegFL", Vector3.new(-0.40, 0.27, -0.50), legVoxels())
	local legFR = session:AddBone("LegFR", Vector3.new(0.40, 0.27, -0.50), legVoxels())
	local legBL = session:AddBone("LegBL", Vector3.new(-0.42, 0.27, 0.50), legVoxels())
	local legBR = session:AddBone("LegBR", Vector3.new(0.42, 0.27, 0.50), legVoxels())

	-- Ringed bushy tail
	local tail1 = session:AddBone("Tail1", Vector3.new(0, 0.96, 0.78), {
		{ p = { 0, 0.08, 0.20 }, sz = { 0.42, 0.42, 0.40 }, c = C_GRAY, r = { 16, 0, 0 }, tint = "primary" },
		{ p = { 0, 0.18, 0.46 }, sz = { 0.46, 0.46, 0.22 }, c = C_MASK, r = { 16, 0, 0 }, tint = "keep" },
	})
	local tail2 = session:AddBone("Tail2", Vector3.new(0, 1.14, 1.28), {
		{ p = { 0, 0.08, 0.18 }, sz = { 0.46, 0.46, 0.34 }, c = C_GRAY, r = { 22, 0, 0 }, tint = "primary" },
		{ p = { 0, 0.18, 0.42 }, sz = { 0.40, 0.40, 0.26 }, c = C_MASK, r = { 22, 0, 0 }, tint = "keep" },
	})

	if not isStatic then
		session:AttachMotor("RootJoint", session.Root, torso, Vector3.new(0, 0.92, 0))
		session:AttachMotor("NeckJoint", torso, neck, Vector3.new(0, 1.18, -0.64))
		session:AttachMotor("HeadJoint", neck, head, Vector3.new(0, 1.66, -0.82))
		session:AttachMotor("EarLJoint", head, earL, Vector3.new(-0.32, 2.14, -0.78))
		session:AttachMotor("EarRJoint", head, earR, Vector3.new(0.32, 2.14, -0.78))
		session:AttachMotor("LegFLJoint", torso, legFL, Vector3.new(-0.40, 0.60, -0.50))
		session:AttachMotor("LegFRJoint", torso, legFR, Vector3.new(0.40, 0.60, -0.50))
		session:AttachMotor("LegBLJoint", torso, legBL, Vector3.new(-0.42, 0.60, 0.50))
		session:AttachMotor("LegBRJoint", torso, legBR, Vector3.new(0.42, 0.60, 0.50))
		session:AttachMotor("Tail1Joint", torso, tail1, Vector3.new(0, 0.94, 0.72))
		session:AttachMotor("Tail2Joint", tail1, tail2, Vector3.new(0, 1.12, 1.22))
	end

	return session
end

return AcornRaccoon
