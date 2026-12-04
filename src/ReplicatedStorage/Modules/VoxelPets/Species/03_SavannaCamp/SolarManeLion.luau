--!strict
-- SolarManeLion.luau (Savanna Camp #34 — Legendary)
-- Imperial Solar Mane Lion with layered sun-flame crown mane, solar torch tail, and radiant VFX.

local VoxelPetsRoot = game:GetService("ReplicatedStorage").Modules.VoxelPets
local RigCore = require(VoxelPetsRoot.RigCore)
local VFXPresets = require(VoxelPetsRoot.VFXPresets)

type VoxelSpec = RigCore.VoxelSpec

local C_GOLD = Color3.fromRGB(245, 178, 52)
local C_FLAME = Color3.fromRGB(255, 102, 34)
local C_SUN = Color3.fromRGB(255, 245, 140)
local C_CREAM = Color3.fromRGB(254, 232, 184)
local C_DARK = Color3.fromRGB(32, 18, 12)

local SolarManeLion = {
	Id = "SolarManeLion",
	DisplayName = "Solar Mane Lion",
	Archetype = "QuadrupedFeline" :: RigCore.ArchetypeId,
	DefaultScale = 1.28,
	AccentColor = C_FLAME,
}

function SolarManeLion.Build(s: number, ctx: RigCore.MutContext, isStatic: boolean, model: Model): RigCore.RigSession
	local session = RigCore.CreateSession(model, s, ctx, isStatic, Vector3.new(1.36, 1.32, 1.84), C_GOLD)

	local torso = session:AddBone("Torso", Vector3.new(0, 0.92, 0), {
		{ p = { 0, 0, 0 }, sz = { 1.04, 0.78, 1.52 }, c = C_GOLD, tint = "primary" },
		{ p = { 0, -0.28, 0 }, sz = { 0.84, 0.26, 1.36 }, c = C_CREAM, tint = "secondary" },
		-- Solar chest armor crest
		{ p = { 0, 0.08, -0.74 }, sz = { 0.76, 0.56, 0.20 }, c = C_FLAME, tint = "secondary" },
		{ p = { 0, 0.14, -0.82 }, sz = { 0.38, 0.38, 0.12 }, c = C_SUN, m = Enum.Material.Neon, tint = "keep" },
	})

	local neck = session:AddBone("Neck", Vector3.new(0, 1.14, -0.72), {
		{ p = { 0, 0.04, 0 }, sz = { 1.18, 1.04, 0.56 }, c = C_FLAME, tint = "secondary" },
		{ p = { 0, 0.10, 0.04 }, sz = { 1.32, 0.88, 0.38 }, c = C_SUN, m = Enum.Material.Neon, tr = 0.2, tint = "keep" },
	})

	local head = session:AddBone("Head", Vector3.new(0, 1.26, -1.06), {
		{ p = { 0, 0, 0 }, sz = { 0.86, 0.72, 0.74 }, c = C_GOLD, tint = "primary" },
		{ p = { 0, -0.10, -0.40 }, sz = { 0.54, 0.34, 0.30 }, c = C_CREAM, tint = "secondary" },
		{ p = { 0, -0.02, -0.56 }, sz = { 0.18, 0.12, 0.08 }, c = C_DARK, tint = "keep" },
		-- Sun-flare crown spikes around head
		{ p = { 0, 0.48, 0.06 }, sz = { 0.26, 0.32, 0.22 }, c = C_SUN, m = Enum.Material.Neon, r = { 14, 0, 0 }, tint = "keep" },
		{ p = { -0.44, 0.36, 0.06 }, sz = { 0.26, 0.28, 0.22 }, c = C_FLAME, r = { 0, 0, 28 }, tint = "secondary" },
		{ p = { 0.44, 0.36, 0.06 }, sz = { 0.26, 0.28, 0.22 }, c = C_FLAME, r = { 0, 0, -28 }, tint = "secondary" },
		{ p = { -0.44, 0.08, -0.18 }, sz = { 0.08, 0.16, 0.18 }, c = C_SUN, m = Enum.Material.Neon, tint = "keep" },
		{ p = { 0.44, 0.08, -0.18 }, sz = { 0.08, 0.16, 0.18 }, c = C_SUN, m = Enum.Material.Neon, tint = "keep" },
	})

	local earL = session:AddBone("EarL", Vector3.new(-0.34, 1.62, -0.94), {
		{ p = { 0, 0.08, 0 }, sz = { 0.18, 0.20, 0.14 }, c = C_GOLD, tint = "primary" },
	})
	local earR = session:AddBone("EarR", Vector3.new(0.34, 1.62, -0.94), {
		{ p = { 0, 0.08, 0 }, sz = { 0.18, 0.20, 0.14 }, c = C_GOLD, tint = "primary" },
	})

	local function makeLeg(): { VoxelSpec }
		return {
			{ p = { 0, 0.12, 0 }, sz = { 0.30, 0.54, 0.30 }, c = C_GOLD, tint = "primary" },
			{ p = { 0, -0.18, -0.04 }, sz = { 0.34, 0.18, 0.36 }, c = C_CREAM, tint = "secondary" },
		}
	end

	local legFL = session:AddBone("LegFL", Vector3.new(-0.36, 0.27, -0.52), makeLeg())
	local legFR = session:AddBone("LegFR", Vector3.new(0.36, 0.27, -0.52), makeLeg())
	local legBL = session:AddBone("LegBL", Vector3.new(-0.36, 0.27, 0.52), makeLeg())
	local legBR = session:AddBone("LegBR", Vector3.new(0.36, 0.27, 0.52), makeLeg())

	local tail1 = session:AddBone("Tail1", Vector3.new(0, 0.96, 0.78), {
		{ p = { 0, 0.06, 0.26 }, sz = { 0.18, 0.18, 0.58 }, c = C_GOLD, r = { 16, 0, 0 }, tint = "primary" },
	})
	local tail2 = session:AddBone("Tail2", Vector3.new(0, 1.12, 1.32), {
		{ p = { 0, 0.08, 0.24 }, sz = { 0.16, 0.16, 0.50 }, c = C_FLAME, r = { 22, 0, 0 }, tint = "secondary" },
	})
	local tail3 = session:AddBone("Tail3", Vector3.new(0, 1.30, 1.76), {
		{ p = { 0, 0.12, 0.18 }, sz = { 0.36, 0.36, 0.42 }, c = C_SUN, m = Enum.Material.Neon, tint = "keep" },
	})

	if not isStatic then
		session:AttachMotor("RootJoint", session.Root, torso, Vector3.new(0, 0.92, 0))
		session:AttachMotor("NeckJoint", torso, neck, Vector3.new(0, 1.06, -0.66))
		session:AttachMotor("HeadJoint", neck, head, Vector3.new(0, 1.22, -0.92))
		session:AttachMotor("EarLJoint", head, earL, Vector3.new(-0.34, 1.58, -0.94))
		session:AttachMotor("EarRJoint", head, earR, Vector3.new(0.34, 1.58, -0.94))
		session:AttachMotor("LegFLJoint", torso, legFL, Vector3.new(-0.36, 0.60, -0.52))
		session:AttachMotor("LegFRJoint", torso, legFR, Vector3.new(0.36, 0.60, -0.52))
		session:AttachMotor("LegBLJoint", torso, legBL, Vector3.new(-0.36, 0.60, 0.52))
		session:AttachMotor("LegBRJoint", torso, legBR, Vector3.new(0.36, 0.60, 0.52))
		session:AttachMotor("Tail1Joint", torso, tail1, Vector3.new(0, 0.94, 0.74))
		session:AttachMotor("Tail2Joint", tail1, tail2, Vector3.new(0, 1.10, 1.28))
		session:AttachMotor("Tail3Joint", tail2, tail3, Vector3.new(0, 1.28, 1.72))

		VFXPresets.AttachTailTrail(tail3, s, Vector3.new(0, 0.28, 0.20), Vector3.new(0, -0.04, 0.20), C_SUN, C_FLAME, 0.55, "SolarFlameTrail")
		VFXPresets.AttachBodyAura(torso, s, Vector3.new(0, 0.34, 0), "SolarCrownAura", { C_SUN, C_FLAME, C_GOLD }, 12, 0.36)
	end

	return session
end

return SolarManeLion
