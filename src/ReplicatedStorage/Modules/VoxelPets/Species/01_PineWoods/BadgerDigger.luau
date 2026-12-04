--!strict
-- BadgerDigger.luau (Pine Woods #04 — Common)
-- Stocky Fantasy Voxel Badger with bold black-white face stripes, bark shoulder guards, and crystal claws.

local VoxelPetsRoot = game:GetService("ReplicatedStorage").Modules.VoxelPets
local RigCore = require(VoxelPetsRoot.RigCore)
local VFXPresets = require(VoxelPetsRoot.VFXPresets)

type VoxelSpec = RigCore.VoxelSpec

local C_SLATE = Color3.fromRGB(78, 82, 92)
local C_WHITE = Color3.fromRGB(242, 244, 248)
local C_DARK = Color3.fromRGB(26, 28, 34)
local C_BARK = Color3.fromRGB(132, 86, 48)
local C_CLAW = Color3.fromRGB(98, 228, 255)

local BadgerDigger = {
	Id = "BadgerDigger",
	DisplayName = "Badger Digger",
	Archetype = "QuadrupedBeast" :: RigCore.ArchetypeId,
	DefaultScale = 1.12,
	AccentColor = C_SLATE,
}

function BadgerDigger.Build(s: number, ctx: RigCore.MutContext, isStatic: boolean, model: Model): RigCore.RigSession
	local session = RigCore.CreateSession(model, s, ctx, isStatic, Vector3.new(1.32, 0.98, 1.66), C_SLATE)

	local torso = session:AddBone("Torso", Vector3.new(0, 0.90, 0), {
		{ p = { 0, 0, 0 }, sz = { 1.28, 0.86, 1.62 }, c = C_SLATE, tint = "primary" },
		{ p = { 0, 0.36, 0 }, sz = { 0.56, 0.18, 1.54 }, c = C_WHITE, tint = "secondary" },
		{ p = { 0, -0.32, 0 }, sz = { 1.04, 0.24, 1.44 }, c = C_DARK, tint = "keep" },
		-- Wooden shoulder pauldrons
		{ p = { -0.66, 0.14, -0.52 }, sz = { 0.20, 0.44, 0.52 }, c = C_BARK, r = { 0, 0, -10 }, tint = "keep" },
		{ p = { 0.66, 0.14, -0.52 }, sz = { 0.20, 0.44, 0.52 }, c = C_BARK, r = { 0, 0, 10 }, tint = "keep" },
	})

	local neck = session:AddBone("Neck", Vector3.new(0, 1.16, -0.78), {
		{ p = { 0, 0.10, 0 }, sz = { 0.78, 0.56, 0.52 }, c = C_SLATE, tint = "primary" },
	})

	local head = session:AddBone("Head", Vector3.new(0, 1.44, -1.04), {
		{ p = { 0, 0, 0 }, sz = { 0.96, 0.72, 0.86 }, c = C_WHITE, tint = "secondary" },
		-- Bold badger face stripes
		{ p = { -0.28, 0.12, -0.04 }, sz = { 0.26, 0.54, 0.88 }, c = C_DARK, tint = "keep" },
		{ p = { 0.28, 0.12, -0.04 }, sz = { 0.26, 0.54, 0.88 }, c = C_DARK, tint = "keep" },
		{ p = { 0, -0.10, -0.52 }, sz = { 0.48, 0.32, 0.34 }, c = C_WHITE, tint = "secondary" },
		{ p = { 0, -0.02, -0.70 }, sz = { 0.18, 0.14, 0.10 }, c = C_DARK, tint = "keep" },
		{ p = { -0.49, 0.06, -0.22 }, sz = { 0.08, 0.18, 0.18 }, c = C_CLAW, m = Enum.Material.Neon, tint = "keep" },
		{ p = { 0.49, 0.06, -0.22 }, sz = { 0.08, 0.18, 0.18 }, c = C_CLAW, m = Enum.Material.Neon, tint = "keep" },
	})

	local earL = session:AddBone("EarL", Vector3.new(-0.36, 1.82, -0.84), {
		{ p = { 0, 0.08, 0 }, sz = { 0.22, 0.20, 0.16 }, c = C_DARK, tint = "keep" },
	})
	local earR = session:AddBone("EarR", Vector3.new(0.36, 1.82, -0.84), {
		{ p = { 0, 0.08, 0 }, sz = { 0.22, 0.20, 0.16 }, c = C_DARK, tint = "keep" },
	})

	local function frontLegVoxels(): { VoxelSpec }
		return {
			{ p = { 0, 0.08, 0 }, sz = { 0.38, 0.44, 0.38 }, c = C_DARK, tint = "keep" },
			{ p = { 0, -0.18, -0.04 }, sz = { 0.42, 0.18, 0.44 }, c = C_SLATE, tint = "primary" },
			{ p = { -0.10, -0.20, -0.28 }, sz = { 0.08, 0.10, 0.16 }, c = C_CLAW, m = Enum.Material.Neon, tint = "keep" },
			{ p = { 0.10, -0.20, -0.28 }, sz = { 0.08, 0.10, 0.16 }, c = C_CLAW, m = Enum.Material.Neon, tint = "keep" },
		}
	end
	local function backLegVoxels(): { VoxelSpec }
		return {
			{ p = { 0, 0.08, 0 }, sz = { 0.36, 0.44, 0.36 }, c = C_DARK, tint = "keep" },
			{ p = { 0, -0.18, -0.04 }, sz = { 0.38, 0.18, 0.40 }, c = C_SLATE, tint = "primary" },
		}
	end

	local legFL = session:AddBone("LegFL", Vector3.new(-0.46, 0.27, -0.54), frontLegVoxels())
	local legFR = session:AddBone("LegFR", Vector3.new(0.46, 0.27, -0.54), frontLegVoxels())
	local legBL = session:AddBone("LegBL", Vector3.new(-0.46, 0.27, 0.54), backLegVoxels())
	local legBR = session:AddBone("LegBR", Vector3.new(0.46, 0.27, 0.54), backLegVoxels())

	local tail1 = session:AddBone("Tail1", Vector3.new(0, 0.90, 0.86), {
		{ p = { 0, 0.04, 0.20 }, sz = { 0.36, 0.30, 0.44 }, c = C_SLATE, r = { 12, 0, 0 }, tint = "primary" },
	})

	if not isStatic then
		session:AttachMotor("RootJoint", session.Root, torso, Vector3.new(0, 0.90, 0))
		session:AttachMotor("NeckJoint", torso, neck, Vector3.new(0, 1.12, -0.72))
		session:AttachMotor("HeadJoint", neck, head, Vector3.new(0, 1.38, -0.96))
		session:AttachMotor("EarLJoint", head, earL, Vector3.new(-0.36, 1.76, -0.84))
		session:AttachMotor("EarRJoint", head, earR, Vector3.new(0.36, 1.76, -0.84))
		session:AttachMotor("LegFLJoint", torso, legFL, Vector3.new(-0.46, 0.58, -0.54))
		session:AttachMotor("LegFRJoint", torso, legFR, Vector3.new(0.46, 0.58, -0.54))
		session:AttachMotor("LegBLJoint", torso, legBL, Vector3.new(-0.46, 0.58, 0.54))
		session:AttachMotor("LegBRJoint", torso, legBR, Vector3.new(0.46, 0.58, 0.54))
		session:AttachMotor("Tail1Joint", torso, tail1, Vector3.new(0, 0.90, 0.78))
	end

	return session
end

return BadgerDigger
