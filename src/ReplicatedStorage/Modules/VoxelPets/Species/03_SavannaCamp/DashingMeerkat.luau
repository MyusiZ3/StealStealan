--!strict
-- DashingMeerkat.luau (Savanna Camp #23 — Common)
-- Alert Savanna Meerkat with desert explorer goggles, crimson-gold scarf, and upright striped tail.

local VoxelPetsRoot = game:GetService("ReplicatedStorage").Modules.VoxelPets
local RigCore = require(VoxelPetsRoot.RigCore)

type VoxelSpec = RigCore.VoxelSpec

local C_SAND = Color3.fromRGB(218, 178, 118)
local C_BROWN = Color3.fromRGB(98, 70, 44)
local C_SCARF = Color3.fromRGB(214, 62, 48)
local C_GOLD = Color3.fromRGB(255, 206, 68)
local C_LENS = Color3.fromRGB(72, 214, 245)
local C_DARK = Color3.fromRGB(20, 20, 20)

local DashingMeerkat = {
	Id = "DashingMeerkat",
	DisplayName = "Dashing Meerkat",
	Archetype = "QuadrupedFeline" :: RigCore.ArchetypeId,
	DefaultScale = 1.0,
	AccentColor = C_SAND,
}

function DashingMeerkat.Build(s: number, ctx: RigCore.MutContext, isStatic: boolean, model: Model): RigCore.RigSession
	local session = RigCore.CreateSession(model, s, ctx, isStatic, Vector3.new(0.84, 1.04, 1.38), C_SAND)

	local torso = session:AddBone("Torso", Vector3.new(0, 0.78, 0), {
		{ p = { 0, 0, 0 }, sz = { 0.72, 0.56, 1.18 }, c = C_SAND, tint = "primary" },
		{ p = { 0, -0.20, 0 }, sz = { 0.56, 0.18, 1.04 }, c = C_BROWN, tint = "secondary" },
		-- Explorer dorsal stripes
		{ p = { 0, 0.30, -0.22 }, sz = { 0.54, 0.08, 0.16 }, c = C_BROWN, tint = "secondary" },
		{ p = { 0, 0.30, 0.18 }, sz = { 0.54, 0.08, 0.16 }, c = C_BROWN, tint = "secondary" },
	})

	local neck = session:AddBone("Neck", Vector3.new(0, 0.96, -0.58), {
		{ p = { 0, 0.04, -0.02 }, sz = { 0.48, 0.44, 0.38 }, c = C_SAND, tint = "primary" },
		-- Crimson-gold explorer scarf
		{ p = { 0, -0.04, -0.02 }, sz = { 0.62, 0.18, 0.48 }, c = C_SCARF, tint = "keep" },
		{ p = { 0.22, -0.10, 0.24 }, sz = { 0.16, 0.10, 0.38 }, c = C_GOLD, r = { -16, 12, 0 }, tint = "keep" },
	})

	local head = session:AddBone("Head", Vector3.new(0, 1.30, -0.68), {
		{ p = { 0, 0, 0 }, sz = { 0.68, 0.54, 0.64 }, c = C_SAND, tint = "primary" },
		{ p = { 0, -0.08, -0.36 }, sz = { 0.36, 0.26, 0.24 }, c = C_BROWN, tint = "secondary" },
		{ p = { 0, -0.04, -0.49 }, sz = { 0.14, 0.10, 0.08 }, c = C_DARK, tint = "keep" },
		-- Desert goggles on brow
		{ p = { 0, 0.16, -0.30 }, sz = { 0.72, 0.18, 0.14 }, c = C_BROWN, tint = "keep" },
		{ p = { -0.18, 0.16, -0.36 }, sz = { 0.22, 0.14, 0.08 }, c = C_LENS, m = Enum.Material.Neon, tint = "keep" },
		{ p = { 0.18, 0.16, -0.36 }, sz = { 0.22, 0.14, 0.08 }, c = C_LENS, m = Enum.Material.Neon, tint = "keep" },
	})

	local earL = session:AddBone("EarL", Vector3.new(-0.32, 1.48, -0.58), {
		{ p = { -0.04, 0.04, 0 }, sz = { 0.14, 0.18, 0.14 }, c = C_BROWN, tint = "secondary" },
	})
	local earR = session:AddBone("EarR", Vector3.new(0.32, 1.48, -0.58), {
		{ p = { 0.04, 0.04, 0 }, sz = { 0.14, 0.18, 0.14 }, c = C_BROWN, tint = "secondary" },
	})

	local function makeLeg(): { VoxelSpec }
		return {
			{ p = { 0, 0.10, 0 }, sz = { 0.22, 0.44, 0.22 }, c = C_SAND, tint = "primary" },
			{ p = { 0, -0.18, -0.04 }, sz = { 0.26, 0.18, 0.28 }, c = C_BROWN, tint = "secondary" },
		}
	end

	local legFL = session:AddBone("LegFL", Vector3.new(-0.24, 0.27, -0.40), makeLeg())
	local legFR = session:AddBone("LegFR", Vector3.new(0.24, 0.27, -0.40), makeLeg())
	local legBL = session:AddBone("LegBL", Vector3.new(-0.24, 0.27, 0.40), makeLeg())
	local legBR = session:AddBone("LegBR", Vector3.new(0.24, 0.27, 0.40), makeLeg())

	local tail1 = session:AddBone("Tail1", Vector3.new(0, 0.84, 0.60), {
		{ p = { 0, 0.12, 0.22 }, sz = { 0.18, 0.18, 0.54 }, c = C_SAND, r = { 34, 0, 0 }, tint = "primary" },
	})
	local tail2 = session:AddBone("Tail2", Vector3.new(0, 1.10, 1.02), {
		{ p = { 0, 0.16, 0.12 }, sz = { 0.16, 0.36, 0.16 }, c = C_BROWN, r = { 12, 0, 0 }, tint = "secondary" },
	})

	if not isStatic then
		session:AttachMotor("RootJoint", session.Root, torso, Vector3.new(0, 0.78, 0))
		session:AttachMotor("NeckJoint", torso, neck, Vector3.new(0, 0.90, -0.52))
		session:AttachMotor("HeadJoint", neck, head, Vector3.new(0, 1.18, -0.64))
		session:AttachMotor("EarLJoint", head, earL, Vector3.new(-0.28, 1.44, -0.58))
		session:AttachMotor("EarRJoint", head, earR, Vector3.new(0.28, 1.44, -0.58))
		session:AttachMotor("LegFLJoint", torso, legFL, Vector3.new(-0.24, 0.54, -0.40))
		session:AttachMotor("LegFRJoint", torso, legFR, Vector3.new(0.24, 0.54, -0.40))
		session:AttachMotor("LegBLJoint", torso, legBL, Vector3.new(-0.24, 0.54, 0.40))
		session:AttachMotor("LegBRJoint", torso, legBR, Vector3.new(0.24, 0.54, 0.40))
		session:AttachMotor("Tail1Joint", torso, tail1, Vector3.new(0, 0.82, 0.56))
		session:AttachMotor("Tail2Joint", tail1, tail2, Vector3.new(0, 1.08, 1.00))
	end

	return session
end

return DashingMeerkat
