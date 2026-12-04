--!strict
-- HedgehogScout.luau (Pine Woods #03 — Common)
-- Fantasy Voxel Hedgehog with layered voxel spine armor, scout goggles, and glowing firefly lantern.

local VoxelPetsRoot = game:GetService("ReplicatedStorage").Modules.VoxelPets
local RigCore = require(VoxelPetsRoot.RigCore)
local VFXPresets = require(VoxelPetsRoot.VFXPresets)

type VoxelSpec = RigCore.VoxelSpec

local C_SPINE = Color3.fromRGB(118, 86, 66)
local C_SPINE_TIP = Color3.fromRGB(168, 134, 102)
local C_BELLY = Color3.fromRGB(224, 198, 168)
local C_GOGGLE = Color3.fromRGB(82, 224, 248)
local C_LANTERN = Color3.fromRGB(255, 224, 92)
local C_DARK = Color3.fromRGB(22, 20, 24)

local HedgehogScout = {
	Id = "HedgehogScout",
	DisplayName = "Hedgehog Scout",
	Archetype = "QuadrupedBeast" :: RigCore.ArchetypeId,
	DefaultScale = 1.02,
	AccentColor = C_SPINE,
}

function HedgehogScout.Build(s: number, ctx: RigCore.MutContext, isStatic: boolean, model: Model): RigCore.RigSession
	local session = RigCore.CreateSession(model, s, ctx, isStatic, Vector3.new(1.24, 0.96, 1.46), C_SPINE)

	local torso = session:AddBone("Torso", Vector3.new(0, 0.84, 0), {
		{ p = { 0, -0.06, 0 }, sz = { 1.18, 0.74, 1.36 }, c = C_BELLY, tint = "secondary" },
		-- Layered spine shell
		{ p = { 0, 0.18, 0.08 }, sz = { 1.30, 0.66, 1.34 }, c = C_SPINE, tint = "primary" },
		{ p = { 0, 0.46, 0.14 }, sz = { 1.06, 0.30, 1.14 }, c = C_SPINE_TIP, tint = "primary" },
		{ p = { -0.46, 0.46, -0.14 }, sz = { 0.24, 0.34, 0.24 }, c = C_SPINE, r = { -20, 0, 18 }, tint = "primary" },
		{ p = { 0.46, 0.46, -0.14 }, sz = { 0.24, 0.34, 0.24 }, c = C_SPINE, r = { -20, 0, -18 }, tint = "primary" },
		{ p = { 0, 0.56, 0.44 }, sz = { 0.32, 0.38, 0.32 }, c = C_SPINE_TIP, r = { 28, 0, 0 }, tint = "primary" },
		-- Firefly lantern on right hip
		{ p = { 0.68, 0.12, -0.18 }, sz = { 0.22, 0.28, 0.22 }, c = C_LANTERN, m = Enum.Material.Neon, tint = "keep" },
	})

	local neck = session:AddBone("Neck", Vector3.new(0, 1.02, -0.60), {
		{ p = { 0, 0.08, 0 }, sz = { 0.66, 0.44, 0.44 }, c = C_BELLY, tint = "secondary" },
	})

	local head = session:AddBone("Head", Vector3.new(0, 1.24, -0.84), {
		{ p = { 0, 0, 0 }, sz = { 0.88, 0.68, 0.78 }, c = C_BELLY, tint = "secondary" },
		{ p = { 0, 0.26, 0.12 }, sz = { 0.92, 0.28, 0.58 }, c = C_SPINE, tint = "primary" },
		{ p = { 0, -0.10, -0.46 }, sz = { 0.44, 0.30, 0.34 }, c = C_BELLY, tint = "secondary" },
		{ p = { 0, -0.02, -0.64 }, sz = { 0.16, 0.14, 0.10 }, c = C_DARK, tint = "keep" },
		-- Scout goggles on forehead
		{ p = { -0.22, 0.32, -0.34 }, sz = { 0.24, 0.20, 0.12 }, c = C_GOGGLE, m = Enum.Material.Neon, tint = "keep" },
		{ p = { 0.22, 0.32, -0.34 }, sz = { 0.24, 0.20, 0.12 }, c = C_GOGGLE, m = Enum.Material.Neon, tint = "keep" },
		-- Eyes
		{ p = { -0.45, 0.04, -0.22 }, sz = { 0.08, 0.20, 0.20 }, c = C_DARK, tint = "keep" },
		{ p = { 0.45, 0.04, -0.22 }, sz = { 0.08, 0.20, 0.20 }, c = C_DARK, tint = "keep" },
	})

	local earL = session:AddBone("EarL", Vector3.new(-0.34, 1.56, -0.66), {
		{ p = { 0, 0.08, 0 }, sz = { 0.20, 0.22, 0.14 }, c = C_BELLY, r = { 0, 0, 16 }, tint = "secondary" },
	})
	local earR = session:AddBone("EarR", Vector3.new(0.34, 1.56, -0.66), {
		{ p = { 0, 0.08, 0 }, sz = { 0.20, 0.22, 0.14 }, c = C_BELLY, r = { 0, 0, -16 }, tint = "secondary" },
	})

	local function legVoxels(): { VoxelSpec }
		return {
			{ p = { 0, 0.04, 0 }, sz = { 0.28, 0.36, 0.28 }, c = C_BELLY, tint = "secondary" },
			{ p = { 0, -0.18, -0.02 }, sz = { 0.32, 0.18, 0.34 }, c = C_SPINE, tint = "primary" },
		}
	end

	local legFL = session:AddBone("LegFL", Vector3.new(-0.42, 0.27, -0.44), legVoxels())
	local legFR = session:AddBone("LegFR", Vector3.new(0.42, 0.27, -0.44), legVoxels())
	local legBL = session:AddBone("LegBL", Vector3.new(-0.42, 0.27, 0.44), legVoxels())
	local legBR = session:AddBone("LegBR", Vector3.new(0.42, 0.27, 0.44), legVoxels())

	local tail1 = session:AddBone("Tail1", Vector3.new(0, 0.86, 0.72), {
		{ p = { 0, 0.04, 0.14 }, sz = { 0.28, 0.24, 0.28 }, c = C_SPINE_TIP, tint = "primary" },
	})

	if not isStatic then
		session:AttachMotor("RootJoint", session.Root, torso, Vector3.new(0, 0.84, 0))
		session:AttachMotor("NeckJoint", torso, neck, Vector3.new(0, 0.96, -0.56))
		session:AttachMotor("HeadJoint", neck, head, Vector3.new(0, 1.18, -0.78))
		session:AttachMotor("EarLJoint", head, earL, Vector3.new(-0.34, 1.50, -0.66))
		session:AttachMotor("EarRJoint", head, earR, Vector3.new(0.34, 1.50, -0.66))
		session:AttachMotor("LegFLJoint", torso, legFL, Vector3.new(-0.42, 0.52, -0.44))
		session:AttachMotor("LegFRJoint", torso, legFR, Vector3.new(0.42, 0.52, -0.44))
		session:AttachMotor("LegBLJoint", torso, legBL, Vector3.new(-0.42, 0.52, 0.44))
		session:AttachMotor("LegBRJoint", torso, legBR, Vector3.new(0.42, 0.52, 0.44))
		session:AttachMotor("Tail1Joint", torso, tail1, Vector3.new(0, 0.84, 0.66))
	end

	return session
end

return HedgehogScout
