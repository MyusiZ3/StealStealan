--!strict
-- MoltenCerberus.luau (Volcanic Jungle #61 — Epic)
-- Three-headed Molten Cerberus guardian hound with lava neck mane, glowing yellow eyes, and Epic aura.

local VoxelPetsRoot = game:GetService("ReplicatedStorage").Modules.VoxelPets
local RigCore = require(VoxelPetsRoot.RigCore)
local VFXPresets = require(VoxelPetsRoot.VFXPresets)

type VoxelSpec = RigCore.VoxelSpec

local C_CRIMSON = Color3.fromRGB(142, 42, 44)
local C_LAVA = Color3.fromRGB(255, 178, 48)
local C_YELLOW = Color3.fromRGB(255, 245, 110)
local C_DARK = Color3.fromRGB(28, 16, 18)

local MoltenCerberus = {
	Id = "MoltenCerberus",
	DisplayName = "Molten Cerberus",
	Archetype = "QuadrupedFeline" :: RigCore.ArchetypeId,
	DefaultScale = 1.24,
	AccentColor = C_LAVA,
}

function MoltenCerberus.Build(s: number, ctx: RigCore.MutContext, isStatic: boolean, model: Model): RigCore.RigSession
	local session = RigCore.CreateSession(model, s, ctx, isStatic, Vector3.new(1.56, 1.24, 1.84), C_CRIMSON)

	local torsoVoxels: { VoxelSpec } = {
		{ p = { 0, 0, 0 }, sz = { 1.04, 0.78, 1.52 }, c = C_CRIMSON, tint = "primary" },
		{ p = { 0, 0.42, -0.20 }, sz = { 0.32, 0.22, 0.88 }, c = C_LAVA, m = Enum.Material.Neon, tint = "secondary" },
	}
	-- Two flanking Cerberus heads on shoulder sockets
	for _, side in ipairs({ -1, 1 }) do
		table.insert(torsoVoxels, { p = { side * 0.56, 0.38, -0.78 }, sz = { 0.54, 0.44, 0.54 }, c = C_CRIMSON, r = { 8, side * -18, 0 }, tint = "primary" })
		table.insert(torsoVoxels, { p = { side * 0.64, 0.32, -1.06 }, sz = { 0.36, 0.24, 0.28 }, c = C_DARK, r = { 8, side * -18, 0 }, tint = "keep" })
		table.insert(torsoVoxels, { p = { side * 0.46, 0.64, -0.74 }, sz = { 0.14, 0.22, 0.12 }, c = C_LAVA, tint = "secondary" })
		table.insert(torsoVoxels, { p = { side * 0.72, 0.64, -0.74 }, sz = { 0.14, 0.22, 0.12 }, c = C_LAVA, tint = "secondary" })
		table.insert(torsoVoxels, { p = { side * 0.56, 0.44, -1.06 }, sz = { 0.14, 0.12, 0.08 }, c = C_YELLOW, m = Enum.Material.Neon, tint = "keep" })
	end

	local torso = session:AddBone("Torso", Vector3.new(0, 0.90, 0), torsoVoxels)

	local neck = session:AddBone("Neck", Vector3.new(0, 1.12, -0.74), {
		{ p = { 0, 0.06, -0.02 }, sz = { 0.86, 0.66, 0.48 }, c = C_LAVA, m = Enum.Material.Neon, r = { 14, 0, 0 }, tint = "secondary" },
	})

	local head = session:AddBone("Head", Vector3.new(0, 1.38, -1.08), {
		{ p = { 0, 0, 0 }, sz = { 0.74, 0.56, 0.68 }, c = C_CRIMSON, tint = "primary" },
		{ p = { 0, -0.08, -0.38 }, sz = { 0.46, 0.28, 0.30 }, c = C_DARK, tint = "keep" },
		{ p = { -0.38, 0.08, -0.16 }, sz = { 0.08, 0.14, 0.16 }, c = C_YELLOW, m = Enum.Material.Neon, tint = "keep" },
		{ p = { 0.38, 0.08, -0.16 }, sz = { 0.08, 0.14, 0.16 }, c = C_YELLOW, m = Enum.Material.Neon, tint = "keep" },
	})

	local earL = session:AddBone("EarL", Vector3.new(-0.28, 1.66, -0.96), {
		{ p = { 0, 0.12, 0 }, sz = { 0.16, 0.26, 0.14 }, c = C_LAVA, tint = "secondary" },
	})
	local earR = session:AddBone("EarR", Vector3.new(0.28, 1.66, -0.96), {
		{ p = { 0, 0.12, 0 }, sz = { 0.16, 0.26, 0.14 }, c = C_LAVA, tint = "secondary" },
	})

	local function makeLeg(): { VoxelSpec }
		return {
			{ p = { 0, 0.12, 0 }, sz = { 0.28, 0.52, 0.28 }, c = C_CRIMSON, tint = "primary" },
			{ p = { 0, -0.18, -0.04 }, sz = { 0.32, 0.18, 0.34 }, c = C_LAVA, tint = "secondary" },
		}
	end

	local legFL = session:AddBone("LegFL", Vector3.new(-0.36, 0.27, -0.52), makeLeg())
	local legFR = session:AddBone("LegFR", Vector3.new(0.36, 0.27, -0.52), makeLeg())
	local legBL = session:AddBone("LegBL", Vector3.new(-0.36, 0.27, 0.52), makeLeg())
	local legBR = session:AddBone("LegBR", Vector3.new(0.36, 0.27, 0.52), makeLeg())

	local tail1 = session:AddBone("Tail1", Vector3.new(0, 0.96, 0.78), {
		{ p = { 0, 0.08, 0.26 }, sz = { 0.20, 0.20, 0.58 }, c = C_LAVA, m = Enum.Material.Neon, r = { 22, 0, 0 }, tint = "secondary" },
	})

	if not isStatic then
		session:AttachMotor("RootJoint", session.Root, torso, Vector3.new(0, 0.90, 0))
		session:AttachMotor("NeckJoint", torso, neck, Vector3.new(0, 1.04, -0.66))
		session:AttachMotor("HeadJoint", neck, head, Vector3.new(0, 1.28, -0.94))
		session:AttachMotor("EarLJoint", head, earL, Vector3.new(-0.28, 1.62, -0.96))
		session:AttachMotor("EarRJoint", head, earR, Vector3.new(0.28, 1.62, -0.96))
		session:AttachMotor("LegFLJoint", torso, legFL, Vector3.new(-0.36, 0.58, -0.52))
		session:AttachMotor("LegFRJoint", torso, legFR, Vector3.new(0.36, 0.58, -0.52))
		session:AttachMotor("LegBLJoint", torso, legBL, Vector3.new(-0.36, 0.58, 0.52))
		session:AttachMotor("LegBRJoint", torso, legBR, Vector3.new(0.36, 0.58, 0.52))
		session:AttachMotor("Tail1Joint", torso, tail1, Vector3.new(0, 0.94, 0.74))

		VFXPresets.AttachBodyAura(torso, s, Vector3.new(0, 0.30, 0), "CerberusMagmaAura", { C_LAVA, C_YELLOW, C_CRIMSON }, 10, 0.30)
	end

	return session
end

return MoltenCerberus
