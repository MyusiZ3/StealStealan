--!strict
-- AntlerStag.luau (Pine Woods #08 — Rare)
-- Noble Fantasy Voxel Stag with glowing emerald-crystal branched antlers and mossy mane.

local VoxelPetsRoot = game:GetService("ReplicatedStorage").Modules.VoxelPets
local RigCore = require(VoxelPetsRoot.RigCore)
local VFXPresets = require(VoxelPetsRoot.VFXPresets)

type VoxelSpec = RigCore.VoxelSpec

local C_DEER = Color3.fromRGB(158, 102, 58)
local C_CREAM = Color3.fromRGB(238, 224, 192)
local C_BRANCH = Color3.fromRGB(112, 76, 48)
local C_EMERALD = Color3.fromRGB(72, 245, 148)
local C_DARK = Color3.fromRGB(28, 22, 18)

local AntlerStag = {
	Id = "AntlerStag",
	DisplayName = "Antler Stag",
	Archetype = "QuadrupedBeast" :: RigCore.ArchetypeId,
	DefaultScale = 1.24,
	AccentColor = C_EMERALD,
}

function AntlerStag.Build(s: number, ctx: RigCore.MutContext, isStatic: boolean, model: Model): RigCore.RigSession
	local session = RigCore.CreateSession(model, s, ctx, isStatic, Vector3.new(1.16, 1.12, 1.76), C_DEER)

	local torso = session:AddBone("Torso", Vector3.new(0, 1.12, 0), {
		{ p = { 0, 0, 0 }, sz = { 1.08, 0.88, 1.72 }, c = C_DEER, tint = "primary" },
		{ p = { 0, -0.32, 0 }, sz = { 0.84, 0.26, 1.46 }, c = C_CREAM, tint = "secondary" },
		{ p = { 0, 0.12, -0.78 }, sz = { 0.96, 0.78, 0.44 }, c = C_CREAM, tint = "secondary" },
	})

	local neck = session:AddBone("Neck", Vector3.new(0, 1.66, -0.76), {
		{ p = { 0, 0.24, -0.04 }, sz = { 0.58, 0.86, 0.56 }, c = C_DEER, r = { 12, 0, 0 }, tint = "primary" },
		{ p = { 0, 0.12, -0.26 }, sz = { 0.48, 0.64, 0.24 }, c = C_CREAM, r = { 12, 0, 0 }, tint = "secondary" },
	})

	local head = session:AddBone("Head", Vector3.new(0, 2.38, -0.96), {
		{ p = { 0, 0, 0 }, sz = { 0.78, 0.68, 0.84 }, c = C_DEER, tint = "primary" },
		{ p = { 0, -0.10, -0.50 }, sz = { 0.46, 0.34, 0.42 }, c = C_CREAM, tint = "secondary" },
		{ p = { 0, 0.01, -0.70 }, sz = { 0.18, 0.14, 0.10 }, c = C_DARK, tint = "keep" },
		-- Branched emerald-wood antlers
		{ p = { -0.26, 0.54, 0.04 }, sz = { 0.14, 0.54, 0.14 }, c = C_BRANCH, r = { -10, 0, 18 }, tint = "keep" },
		{ p = { 0.26, 0.54, 0.04 }, sz = { 0.14, 0.54, 0.14 }, c = C_BRANCH, r = { -10, 0, -18 }, tint = "keep" },
		{ p = { -0.44, 0.84, 0.06 }, sz = { 0.12, 0.46, 0.12 }, c = C_BRANCH, r = { 12, 0, 26 }, tint = "keep" },
		{ p = { 0.44, 0.84, 0.06 }, sz = { 0.12, 0.46, 0.12 }, c = C_BRANCH, r = { 12, 0, -26 }, tint = "keep" },
		{ p = { -0.24, 0.76, -0.18 }, sz = { 0.10, 0.30, 0.10 }, c = C_EMERALD, m = Enum.Material.Neon, r = { 32, 0, 8 }, tint = "keep" },
		{ p = { 0.24, 0.76, -0.18 }, sz = { 0.10, 0.30, 0.10 }, c = C_EMERALD, m = Enum.Material.Neon, r = { 32, 0, -8 }, tint = "keep" },
		{ p = { -0.52, 1.06, 0.10 }, sz = { 0.14, 0.20, 0.14 }, c = C_EMERALD, m = Enum.Material.Neon, tint = "keep" },
		{ p = { 0.52, 1.06, 0.10 }, sz = { 0.14, 0.20, 0.14 }, c = C_EMERALD, m = Enum.Material.Neon, tint = "keep" },
		-- Eyes
		{ p = { -0.40, 0.06, -0.22 }, sz = { 0.08, 0.18, 0.18 }, c = C_DARK, tint = "keep" },
		{ p = { 0.40, 0.06, -0.22 }, sz = { 0.08, 0.18, 0.18 }, c = C_DARK, tint = "keep" },
	})

	local earL = session:AddBone("EarL", Vector3.new(-0.44, 2.58, -0.74), {
		{ p = { -0.12, 0.08, 0 }, sz = { 0.28, 0.18, 0.14 }, c = C_DEER, r = { 0, 0, 22 }, tint = "primary" },
	})
	local earR = session:AddBone("EarR", Vector3.new(0.44, 2.58, -0.74), {
		{ p = { 0.12, 0.08, 0 }, sz = { 0.28, 0.18, 0.14 }, c = C_DEER, r = { 0, 0, -22 }, tint = "primary" },
	})

	local function stagLeg(): { VoxelSpec }
		return {
			{ p = { 0, 0.18, 0 }, sz = { 0.28, 0.64, 0.28 }, c = C_DEER, tint = "primary" },
			{ p = { 0, -0.18, -0.01 }, sz = { 0.30, 0.18, 0.34 }, c = C_DARK, tint = "keep" },
		}
	end

	local legFL = session:AddBone("LegFL", Vector3.new(-0.38, 0.27, -0.58), stagLeg())
	local legFR = session:AddBone("LegFR", Vector3.new(0.38, 0.27, -0.58), stagLeg())
	local legBL = session:AddBone("LegBL", Vector3.new(-0.40, 0.27, 0.58), stagLeg())
	local legBR = session:AddBone("LegBR", Vector3.new(0.40, 0.27, 0.58), stagLeg())

	local tail1 = session:AddBone("Tail1", Vector3.new(0, 1.18, 0.88), {
		{ p = { 0, 0.10, 0.16 }, sz = { 0.30, 0.34, 0.34 }, c = C_CREAM, r = { 24, 0, 0 }, tint = "secondary" },
	})

	if not isStatic then
		session:AttachMotor("RootJoint", session.Root, torso, Vector3.new(0, 1.12, 0))
		session:AttachMotor("NeckJoint", torso, neck, Vector3.new(0, 1.44, -0.72))
		session:AttachMotor("HeadJoint", neck, head, Vector3.new(0, 2.18, -0.88))
		session:AttachMotor("EarLJoint", head, earL, Vector3.new(-0.38, 2.54, -0.74))
		session:AttachMotor("EarRJoint", head, earR, Vector3.new(0.38, 2.54, -0.74))
		session:AttachMotor("LegFLJoint", torso, legFL, Vector3.new(-0.38, 0.72, -0.58))
		session:AttachMotor("LegFRJoint", torso, legFR, Vector3.new(0.38, 0.72, -0.58))
		session:AttachMotor("LegBLJoint", torso, legBL, Vector3.new(-0.40, 0.72, 0.58))
		session:AttachMotor("LegBRJoint", torso, legBR, Vector3.new(0.40, 0.72, 0.58))
		session:AttachMotor("Tail1Joint", torso, tail1, Vector3.new(0, 1.16, 0.80))
	end

	return session
end

return AntlerStag
