--!strict
-- SilverbackTitan.luau (Volcanic Jungle #60 — Epic)
-- Massive Obsidian Silverback Titan Gorilla with platinum-silver back, magma fists, and Epic aura.

local VoxelPetsRoot = game:GetService("ReplicatedStorage").Modules.VoxelPets
local RigCore = require(VoxelPetsRoot.RigCore)
local VFXPresets = require(VoxelPetsRoot.VFXPresets)

type VoxelSpec = RigCore.VoxelSpec

local C_OBSIDIAN = Color3.fromRGB(48, 44, 58)
local C_SILVER = Color3.fromRGB(192, 198, 212)
local C_MAGMA = Color3.fromRGB(255, 114, 44)
local C_DARK = Color3.fromRGB(24, 22, 28)

local SilverbackTitan = {
	Id = "SilverbackTitan",
	DisplayName = "Obsidian Silverback Titan",
	Archetype = "QuadrupedBeast" :: RigCore.ArchetypeId,
	DefaultScale = 1.26,
	AccentColor = C_MAGMA,
}

function SilverbackTitan.Build(s: number, ctx: RigCore.MutContext, isStatic: boolean, model: Model): RigCore.RigSession
	local session = RigCore.CreateSession(model, s, ctx, isStatic, Vector3.new(1.58, 1.32, 1.82), C_OBSIDIAN)

	local torso = session:AddBone("Torso", Vector3.new(0, 0.98, 0), {
		{ p = { 0, 0, 0 }, sz = { 1.34, 0.98, 1.48 }, c = C_OBSIDIAN, tint = "primary" },
		-- Platinum-silver back saddle
		{ p = { 0, 0.42, 0.14 }, sz = { 1.12, 0.24, 1.04 }, c = C_SILVER, tint = "secondary" },
		-- Chest magma core
		{ p = { 0, 0.08, -0.74 }, sz = { 0.56, 0.42, 0.14 }, c = C_MAGMA, m = Enum.Material.Neon, tint = "keep" },
	})

	local neck = session:AddBone("Neck", Vector3.new(0, 1.16, -0.72), {
		{ p = { 0, 0, 0 }, sz = { 0.94, 0.64, 0.44 }, c = C_OBSIDIAN, tint = "primary" },
	})

	local head = session:AddBone("Head", Vector3.new(0, 1.36, -1.04), {
		{ p = { 0, 0.04, 0 }, sz = { 0.88, 0.76, 0.74 }, c = C_OBSIDIAN, tint = "primary" },
		{ p = { 0, -0.10, -0.34 }, sz = { 0.64, 0.36, 0.28 }, c = C_SILVER, tint = "secondary" },
		{ p = { 0, 0.44, 0.04 }, sz = { 0.38, 0.18, 0.38 }, c = C_SILVER, tint = "secondary" },
		{ p = { -0.45, 0.10, -0.18 }, sz = { 0.08, 0.14, 0.16 }, c = C_MAGMA, m = Enum.Material.Neon, tint = "keep" },
		{ p = { 0.45, 0.10, -0.18 }, sz = { 0.08, 0.14, 0.16 }, c = C_MAGMA, m = Enum.Material.Neon, tint = "keep" },
	})

	local function makeGorillaArm(): { VoxelSpec }
		return {
			{ p = { 0, 0.14, 0 }, sz = { 0.42, 0.64, 0.42 }, c = C_OBSIDIAN, tint = "primary" },
			{ p = { 0, -0.18, -0.04 }, sz = { 0.46, 0.22, 0.46 }, c = C_MAGMA, m = Enum.Material.Neon, tint = "keep" },
		}
	end
	local function makeHindLeg(): { VoxelSpec }
		return {
			{ p = { 0, 0.10, 0 }, sz = { 0.36, 0.48, 0.36 }, c = C_OBSIDIAN, tint = "primary" },
			{ p = { 0, -0.18, -0.04 }, sz = { 0.38, 0.18, 0.42 }, c = C_DARK, tint = "keep" },
		}
	end

	local legFL = session:AddBone("LegFL", Vector3.new(-0.66, 0.29, -0.48), makeGorillaArm())
	local legFR = session:AddBone("LegFR", Vector3.new(0.66, 0.29, -0.48), makeGorillaArm())
	local legBL = session:AddBone("LegBL", Vector3.new(-0.46, 0.27, 0.52), makeHindLeg())
	local legBR = session:AddBone("LegBR", Vector3.new(0.46, 0.27, 0.52), makeHindLeg())

	if not isStatic then
		session:AttachMotor("RootJoint", session.Root, torso, Vector3.new(0, 0.98, 0))
		session:AttachMotor("NeckJoint", torso, neck, Vector3.new(0, 1.12, -0.64))
		session:AttachMotor("HeadJoint", neck, head, Vector3.new(0, 1.30, -0.92))
		session:AttachMotor("LegFLJoint", torso, legFL, Vector3.new(-0.66, 0.72, -0.48))
		session:AttachMotor("LegFRJoint", torso, legFR, Vector3.new(0.66, 0.72, -0.48))
		session:AttachMotor("LegBLJoint", torso, legBL, Vector3.new(-0.46, 0.60, 0.52))
		session:AttachMotor("LegBRJoint", torso, legBR, Vector3.new(0.46, 0.60, 0.52))

		VFXPresets.AttachBodyAura(torso, s, Vector3.new(0, 0.34, 0), "SilverbackMagmaAura", { C_MAGMA, C_SILVER, C_OBSIDIAN }, 10, 0.30)
	end

	return session
end

return SilverbackTitan
