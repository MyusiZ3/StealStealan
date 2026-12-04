--!strict
-- SwampHydraFrog.luau (Mangrove Swamp #22 — Legendary)
-- Emerald-jade & gold-crowned 3-headed Swamp Hydra Frog with glowing golden throat sac,
-- flanking shoulder hydra heads, and golden swamp-aura VFX.

local VoxelPetsRoot = game:GetService("ReplicatedStorage").Modules.VoxelPets
local RigCore = require(VoxelPetsRoot.RigCore)
local VFXPresets = require(VoxelPetsRoot.VFXPresets)

type VoxelSpec = RigCore.VoxelSpec

local C_JADE = Color3.fromRGB(72, 218, 148)
local C_DEEP_JADE = Color3.fromRGB(36, 134, 88)
local C_GOLD = Color3.fromRGB(255, 214, 72)
local C_EMBER = Color3.fromRGB(255, 120, 40)
local C_DARK = Color3.fromRGB(18, 28, 22)

local SwampHydraFrog = {
	Id = "SwampHydraFrog",
	DisplayName = "Swamp Hydra Frog",
	Archetype = "HopperCritter" :: RigCore.ArchetypeId,
	DefaultScale = 1.28,
	AccentColor = C_JADE,
}

function SwampHydraFrog.Build(s: number, ctx: RigCore.MutContext, isStatic: boolean, model: Model): RigCore.RigSession
	local session = RigCore.CreateSession(model, s, ctx, isStatic, Vector3.new(1.72, 1.18, 1.56), C_JADE)

	local torsoVoxels: { VoxelSpec } = {
		{ p = { 0, 0, 0 }, sz = { 1.44, 0.84, 1.42 }, c = C_JADE, tint = "primary" },
		{ p = { 0, -0.24, -0.06 }, sz = { 1.18, 0.40, 1.24 }, c = C_GOLD, tint = "secondary" },
		{ p = { 0, 0.46, 0.24 }, sz = { 0.42, 0.22, 0.64 }, c = C_DEEP_JADE, tint = "primary" },
	}
	-- Two flanking hydra frog heads on Torso shoulders
	for _, side in ipairs({ -1, 1 }) do
		table.insert(torsoVoxels, { p = { side * 0.68, 0.42, -0.44 }, sz = { 0.66, 0.42, 0.56 }, c = C_JADE, r = { 8, side * -22, 0 }, tint = "primary" })
		table.insert(torsoVoxels, { p = { side * 0.68, 0.26, -0.48 }, sz = { 0.56, 0.14, 0.46 }, c = C_GOLD, r = { 8, side * -22, 0 }, tint = "secondary" })
		table.insert(torsoVoxels, { p = { side * 0.56, 0.68, -0.46 }, sz = { 0.20, 0.20, 0.20 }, c = C_DEEP_JADE, tint = "primary" })
		table.insert(torsoVoxels, { p = { side * 0.82, 0.68, -0.46 }, sz = { 0.20, 0.20, 0.20 }, c = C_DEEP_JADE, tint = "primary" })
		table.insert(torsoVoxels, { p = { side * 0.56, 0.68, -0.58 }, sz = { 0.14, 0.12, 0.08 }, c = C_EMBER, m = Enum.Material.Neon, tint = "keep" })
		table.insert(torsoVoxels, { p = { side * 0.82, 0.68, -0.58 }, sz = { 0.14, 0.12, 0.08 }, c = C_EMBER, m = Enum.Material.Neon, tint = "keep" })
	end

	local torso = session:AddBone("Torso", Vector3.new(0, 0.86, 0), torsoVoxels)

	local neck = session:AddBone("Neck", Vector3.new(0, 1.06, -0.62), {
		{ p = { 0, -0.10, -0.06 }, sz = { 0.86, 0.44, 0.42 }, c = C_GOLD, m = Enum.Material.Neon, tr = 0.15, tint = "secondary" },
	})

	local head = session:AddBone("Head", Vector3.new(0, 1.42, -0.78), {
		{ p = { 0, 0, 0 }, sz = { 1.12, 0.54, 0.78 }, c = C_JADE, tint = "primary" },
		{ p = { 0, -0.16, -0.08 }, sz = { 1.02, 0.20, 0.66 }, c = C_GOLD, tint = "secondary" },
		-- Royal hydra frog crown
		{ p = { 0, 0.34, 0.04 }, sz = { 0.44, 0.18, 0.32 }, c = C_GOLD, tint = "keep" },
		{ p = { 0, 0.48, 0.04 }, sz = { 0.16, 0.16, 0.16 }, c = C_EMBER, m = Enum.Material.Neon, tint = "keep" },
		-- Bulging glowing eyes
		{ p = { -0.36, 0.34, -0.16 }, sz = { 0.30, 0.26, 0.30 }, c = C_DEEP_JADE, tint = "primary" },
		{ p = { 0.36, 0.34, -0.16 }, sz = { 0.30, 0.26, 0.30 }, c = C_DEEP_JADE, tint = "primary" },
		{ p = { -0.36, 0.34, -0.32 }, sz = { 0.20, 0.18, 0.08 }, c = C_EMBER, m = Enum.Material.Neon, tint = "keep" },
		{ p = { 0.36, 0.34, -0.32 }, sz = { 0.20, 0.18, 0.08 }, c = C_EMBER, m = Enum.Material.Neon, tint = "keep" },
		{ p = { -0.36, 0.34, -0.35 }, sz = { 0.08, 0.12, 0.06 }, c = C_DARK, tint = "keep" },
		{ p = { 0.36, 0.34, -0.35 }, sz = { 0.08, 0.12, 0.06 }, c = C_DARK, tint = "keep" },
	})

	local legFL = session:AddBone("LegFL", Vector3.new(-0.62, 0.27, -0.46), {
		{ p = { 0, 0.10, 0 }, sz = { 0.28, 0.44, 0.28 }, c = C_JADE, tint = "primary" },
		{ p = { 0, -0.18, -0.06 }, sz = { 0.36, 0.18, 0.40 }, c = C_GOLD, tint = "secondary" },
	})
	local legFR = session:AddBone("LegFR", Vector3.new(0.62, 0.27, -0.46), {
		{ p = { 0, 0.10, 0 }, sz = { 0.28, 0.44, 0.28 }, c = C_JADE, tint = "primary" },
		{ p = { 0, -0.18, -0.06 }, sz = { 0.36, 0.18, 0.40 }, c = C_GOLD, tint = "secondary" },
	})
	local legBL = session:AddBone("LegBL", Vector3.new(-0.70, 0.27, 0.46), {
		{ p = { 0, 0.16, 0.04 }, sz = { 0.38, 0.54, 0.46 }, c = C_JADE, tint = "primary" },
		{ p = { 0, -0.18, -0.10 }, sz = { 0.46, 0.18, 0.58 }, c = C_GOLD, tint = "secondary" },
	})
	local legBR = session:AddBone("LegBR", Vector3.new(0.70, 0.27, 0.46), {
		{ p = { 0, 0.16, 0.04 }, sz = { 0.38, 0.54, 0.46 }, c = C_JADE, tint = "primary" },
		{ p = { 0, -0.18, -0.10 }, sz = { 0.46, 0.18, 0.58 }, c = C_GOLD, tint = "secondary" },
	})

	if not isStatic then
		session:AttachMotor("RootJoint", session.Root, torso, Vector3.new(0, 0.86, 0))
		session:AttachMotor("NeckJoint", torso, neck, Vector3.new(0, 1.02, -0.56))
		session:AttachMotor("HeadJoint", neck, head, Vector3.new(0, 1.32, -0.72))
		session:AttachMotor("LegFLJoint", torso, legFL, Vector3.new(-0.62, 0.60, -0.46))
		session:AttachMotor("LegFRJoint", torso, legFR, Vector3.new(0.62, 0.60, -0.46))
		session:AttachMotor("LegBLJoint", torso, legBL, Vector3.new(-0.70, 0.62, 0.46))
		session:AttachMotor("LegBRJoint", torso, legBR, Vector3.new(0.70, 0.62, 0.46))

		VFXPresets.AttachBodyAura(torso, s, Vector3.new(0, 0.36, 0), "SwampHydraAura", { C_JADE, C_GOLD, C_EMBER }, 12, 0.34)
	end

	return session
end

return SwampHydraFrog
