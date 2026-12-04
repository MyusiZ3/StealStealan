--!strict
-- MudFrog.luau (Mangrove Swamp #12 — Common)
-- Chubby HopperCritter Swamp Frog with glowing throat sac, mangrove leaf crown, and big springy hind legs.

local VoxelPetsRoot = game:GetService("ReplicatedStorage").Modules.VoxelPets
local RigCore = require(VoxelPetsRoot.RigCore)

type VoxelSpec = RigCore.VoxelSpec

local C_GREEN = Color3.fromRGB(98, 146, 68)
local C_BELLY = Color3.fromRGB(196, 222, 118)
local C_LEAF = Color3.fromRGB(64, 186, 86)
local C_EYE = Color3.fromRGB(255, 214, 52)
local C_DARK = Color3.fromRGB(22, 26, 20)

local MudFrog = {
	Id = "MudFrog",
	DisplayName = "Bog Hopper Frog",
	Archetype = "HopperCritter" :: RigCore.ArchetypeId,
	DefaultScale = 1.04,
	AccentColor = C_GREEN,
}

function MudFrog.Build(s: number, ctx: RigCore.MutContext, isStatic: boolean, model: Model): RigCore.RigSession
	local session = RigCore.CreateSession(model, s, ctx, isStatic, Vector3.new(1.28, 0.88, 1.36), C_GREEN)

	local torso = session:AddBone("Torso", Vector3.new(0, 0.80, 0), {
		{ p = { 0, 0, 0 }, sz = { 1.24, 0.72, 1.28 }, c = C_GREEN, tint = "primary" },
		{ p = { 0, -0.22, -0.06 }, sz = { 1.02, 0.34, 1.12 }, c = C_BELLY, tint = "secondary" },
		{ p = { -0.34, 0.34, 0.14 }, sz = { 0.24, 0.12, 0.24 }, c = C_BELLY, tint = "secondary" },
		{ p = { 0.34, 0.34, 0.14 }, sz = { 0.24, 0.12, 0.24 }, c = C_BELLY, tint = "secondary" },
	})

	local neck = session:AddBone("Neck", Vector3.new(0, 0.94, -0.54), {
		{ p = { 0, -0.10, -0.08 }, sz = { 0.88, 0.44, 0.44 }, c = C_BELLY, tint = "secondary" },
	})

	local head = session:AddBone("Head", Vector3.new(0, 1.22, -0.70), {
		{ p = { 0, 0, 0 }, sz = { 1.18, 0.56, 0.82 }, c = C_GREEN, tint = "primary" },
		{ p = { 0, -0.16, -0.10 }, sz = { 1.08, 0.22, 0.68 }, c = C_BELLY, tint = "secondary" },
		-- Bulging frog eyes on top
		{ p = { -0.36, 0.36, -0.14 }, sz = { 0.32, 0.28, 0.32 }, c = C_GREEN, tint = "primary" },
		{ p = { 0.36, 0.36, -0.14 }, sz = { 0.32, 0.28, 0.32 }, c = C_GREEN, tint = "primary" },
		{ p = { -0.36, 0.36, -0.30 }, sz = { 0.20, 0.18, 0.08 }, c = C_EYE, m = Enum.Material.Neon, tint = "keep" },
		{ p = { 0.36, 0.36, -0.30 }, sz = { 0.20, 0.18, 0.08 }, c = C_EYE, m = Enum.Material.Neon, tint = "keep" },
		{ p = { -0.36, 0.36, -0.33 }, sz = { 0.08, 0.12, 0.06 }, c = C_DARK, tint = "keep" },
		{ p = { 0.36, 0.36, -0.33 }, sz = { 0.08, 0.12, 0.06 }, c = C_DARK, tint = "keep" },
		-- Mangrove leaf crown
		{ p = { 0, 0.34, 0.06 }, sz = { 0.44, 0.10, 0.44 }, c = C_LEAF, tint = "keep" },
	})

	local legFL = session:AddBone("LegFL", Vector3.new(-0.54, 0.27, -0.42), {
		{ p = { 0, 0.10, 0 }, sz = { 0.26, 0.42, 0.26 }, c = C_GREEN, tint = "primary" },
		{ p = { 0, -0.18, -0.06 }, sz = { 0.34, 0.18, 0.38 }, c = C_BELLY, tint = "secondary" },
	})
	local legFR = session:AddBone("LegFR", Vector3.new(0.54, 0.27, -0.42), {
		{ p = { 0, 0.10, 0 }, sz = { 0.26, 0.42, 0.26 }, c = C_GREEN, tint = "primary" },
		{ p = { 0, -0.18, -0.06 }, sz = { 0.34, 0.18, 0.38 }, c = C_BELLY, tint = "secondary" },
	})
	local legBL = session:AddBone("LegBL", Vector3.new(-0.62, 0.27, 0.42), {
		{ p = { 0, 0.14, 0.04 }, sz = { 0.34, 0.50, 0.42 }, c = C_GREEN, tint = "primary" },
		{ p = { 0, -0.18, -0.10 }, sz = { 0.42, 0.18, 0.54 }, c = C_BELLY, tint = "secondary" },
	})
	local legBR = session:AddBone("LegBR", Vector3.new(0.62, 0.27, 0.42), {
		{ p = { 0, 0.14, 0.04 }, sz = { 0.34, 0.50, 0.42 }, c = C_GREEN, tint = "primary" },
		{ p = { 0, -0.18, -0.10 }, sz = { 0.42, 0.18, 0.54 }, c = C_BELLY, tint = "secondary" },
	})

	if not isStatic then
		session:AttachMotor("RootJoint", session.Root, torso, Vector3.new(0, 0.80, 0))
		session:AttachMotor("NeckJoint", torso, neck, Vector3.new(0, 0.90, -0.48))
		session:AttachMotor("HeadJoint", neck, head, Vector3.new(0, 1.12, -0.64))
		session:AttachMotor("LegFLJoint", torso, legFL, Vector3.new(-0.54, 0.56, -0.42))
		session:AttachMotor("LegFRJoint", torso, legFR, Vector3.new(0.54, 0.56, -0.42))
		session:AttachMotor("LegBLJoint", torso, legBL, Vector3.new(-0.62, 0.58, 0.42))
		session:AttachMotor("LegBRJoint", torso, legBR, Vector3.new(0.62, 0.58, 0.42))
	end

	return session
end

return MudFrog
