--!strict
-- BasaltArmadillo.luau (Volcanic Jungle #56 — Uncommon)
-- Armored Basalt Armadillo with layered rock-plate shell, glowing lava seams, and stone mace tail.

local VoxelPetsRoot = game:GetService("ReplicatedStorage").Modules.VoxelPets
local RigCore = require(VoxelPetsRoot.RigCore)

type VoxelSpec = RigCore.VoxelSpec

local C_BASALT = Color3.fromRGB(82, 74, 84)
local C_DARK = Color3.fromRGB(48, 42, 50)
local C_LAVA = Color3.fromRGB(255, 108, 48)
local C_GOLD = Color3.fromRGB(255, 206, 72)

local BasaltArmadillo = {
	Id = "BasaltArmadillo",
	DisplayName = "Basalt Armadillo",
	Archetype = "QuadrupedBeast" :: RigCore.ArchetypeId,
	DefaultScale = 1.08,
	AccentColor = C_LAVA,
}

function BasaltArmadillo.Build(s: number, ctx: RigCore.MutContext, isStatic: boolean, model: Model): RigCore.RigSession
	local session = RigCore.CreateSession(model, s, ctx, isStatic, Vector3.new(1.18, 0.86, 1.62), C_BASALT)

	local torso = session:AddBone("Torso", Vector3.new(0, 0.68, 0), {
		{ p = { 0, 0.04, 0 }, sz = { 1.08, 0.56, 1.32 }, c = C_BASALT, tint = "primary" },
		-- Layered basalt armor bands with glowing lava gaps
		{ p = { 0, 0.24, -0.34 }, sz = { 1.14, 0.34, 0.34 }, c = C_DARK, tint = "primary" },
		{ p = { 0, 0.28, 0 }, sz = { 1.12, 0.34, 0.30 }, c = C_LAVA, m = Enum.Material.Neon, tint = "secondary" },
		{ p = { 0, 0.24, 0.34 }, sz = { 1.14, 0.34, 0.34 }, c = C_DARK, tint = "primary" },
	})

	local neck = session:AddBone("Neck", Vector3.new(0, 0.68, -0.70), {
		{ p = { 0, 0, 0 }, sz = { 0.66, 0.44, 0.36 }, c = C_DARK, tint = "primary" },
	})

	local head = session:AddBone("Head", Vector3.new(0, 0.72, -1.00), {
		{ p = { 0, 0, 0 }, sz = { 0.68, 0.46, 0.62 }, c = C_BASALT, tint = "primary" },
		{ p = { 0, -0.06, -0.36 }, sz = { 0.44, 0.26, 0.28 }, c = C_DARK, tint = "primary" },
		{ p = { -0.35, 0.08, -0.14 }, sz = { 0.08, 0.14, 0.14 }, c = C_GOLD, m = Enum.Material.Neon, tint = "keep" },
		{ p = { 0.35, 0.08, -0.14 }, sz = { 0.08, 0.14, 0.14 }, c = C_GOLD, m = Enum.Material.Neon, tint = "keep" },
	})

	local earL = session:AddBone("EarL", Vector3.new(-0.30, 0.98, -0.88), {
		{ p = { 0, 0.08, 0 }, sz = { 0.16, 0.20, 0.14 }, c = C_BASALT, tint = "primary" },
	})
	local earR = session:AddBone("EarR", Vector3.new(0.30, 0.98, -0.88), {
		{ p = { 0, 0.08, 0 }, sz = { 0.16, 0.20, 0.14 }, c = C_BASALT, tint = "primary" },
	})

	local function makeLeg(): { VoxelSpec }
		return {
			{ p = { 0, 0.10, 0 }, sz = { 0.28, 0.44, 0.28 }, c = C_BASALT, tint = "primary" },
			{ p = { 0, -0.18, -0.04 }, sz = { 0.32, 0.18, 0.34 }, c = C_LAVA, tint = "secondary" },
		}
	end

	local legFL = session:AddBone("LegFL", Vector3.new(-0.40, 0.27, -0.44), makeLeg())
	local legFR = session:AddBone("LegFR", Vector3.new(0.40, 0.27, -0.44), makeLeg())
	local legBL = session:AddBone("LegBL", Vector3.new(-0.40, 0.27, 0.44), makeLeg())
	local legBR = session:AddBone("LegBR", Vector3.new(0.40, 0.27, 0.44), makeLeg())

	local tail1 = session:AddBone("Tail1", Vector3.new(0, 0.64, 0.68), {
		{ p = { 0, 0, 0.24 }, sz = { 0.24, 0.24, 0.52 }, c = C_DARK, tint = "primary" },
		{ p = { 0, 0.02, 0.54 }, sz = { 0.40, 0.36, 0.36 }, c = C_LAVA, m = Enum.Material.Neon, tint = "secondary" },
	})

	if not isStatic then
		session:AttachMotor("RootJoint", session.Root, torso, Vector3.new(0, 0.68, 0))
		session:AttachMotor("NeckJoint", torso, neck, Vector3.new(0, 0.66, -0.62))
		session:AttachMotor("HeadJoint", neck, head, Vector3.new(0, 0.70, -0.86))
		session:AttachMotor("EarLJoint", head, earL, Vector3.new(-0.30, 0.96, -0.88))
		session:AttachMotor("EarRJoint", head, earR, Vector3.new(0.30, 0.96, -0.88))
		session:AttachMotor("LegFLJoint", torso, legFL, Vector3.new(-0.40, 0.52, -0.44))
		session:AttachMotor("LegFRJoint", torso, legFR, Vector3.new(0.40, 0.52, -0.44))
		session:AttachMotor("LegBLJoint", torso, legBL, Vector3.new(-0.40, 0.52, 0.44))
		session:AttachMotor("LegBRJoint", torso, legBR, Vector3.new(0.40, 0.52, 0.44))
		session:AttachMotor("Tail1Joint", torso, tail1, Vector3.new(0, 0.64, 0.64))
	end

	return session
end

return BasaltArmadillo
