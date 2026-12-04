--!strict
-- PoisonDartToad.luau (Mangrove Swamp #16 — Uncommon)
-- Bioluminescent Blue-Gold HopperCritter Toad with glowing poison crystal spines along its back.

local VoxelPetsRoot = game:GetService("ReplicatedStorage").Modules.VoxelPets
local RigCore = require(VoxelPetsRoot.RigCore)

type VoxelSpec = RigCore.VoxelSpec

local C_BLUE = Color3.fromRGB(48, 162, 248)
local C_GOLD = Color3.fromRGB(255, 222, 54)
local C_CRIMSON = Color3.fromRGB(255, 76, 98)
local C_DARK = Color3.fromRGB(18, 22, 34)

local PoisonDartToad = {
	Id = "PoisonDartToad",
	DisplayName = "Neon Dart Toad",
	Archetype = "HopperCritter" :: RigCore.ArchetypeId,
	DefaultScale = 1.06,
	AccentColor = C_BLUE,
}

function PoisonDartToad.Build(s: number, ctx: RigCore.MutContext, isStatic: boolean, model: Model): RigCore.RigSession
	local session = RigCore.CreateSession(model, s, ctx, isStatic, Vector3.new(1.26, 0.88, 1.32), C_BLUE)

	local torso = session:AddBone("Torso", Vector3.new(0, 0.78, 0), {
		{ p = { 0, 0, 0 }, sz = { 1.20, 0.68, 1.22 }, c = C_BLUE, tint = "primary" },
		{ p = { 0, -0.22, -0.04 }, sz = { 0.96, 0.28, 1.04 }, c = C_DARK, tint = "keep" },
		-- Neon bioluminescent poison crystals
		{ p = { -0.30, 0.42, 0.08 }, sz = { 0.18, 0.28, 0.18 }, c = C_GOLD, m = Enum.Material.Neon, r = { 0, 0, 14 }, tint = "secondary" },
		{ p = { 0.30, 0.42, 0.08 }, sz = { 0.18, 0.28, 0.18 }, c = C_GOLD, m = Enum.Material.Neon, r = { 0, 0, -14 }, tint = "secondary" },
		{ p = { 0, 0.46, 0.32 }, sz = { 0.22, 0.34, 0.22 }, c = C_GOLD, m = Enum.Material.Neon, r = { 18, 0, 0 }, tint = "secondary" },
	})

	local neck = session:AddBone("Neck", Vector3.new(0, 0.90, -0.52), {
		{ p = { 0, -0.08, -0.06 }, sz = { 0.82, 0.38, 0.40 }, c = C_GOLD, tint = "secondary" },
	})

	local head = session:AddBone("Head", Vector3.new(0, 1.16, -0.68), {
		{ p = { 0, 0, 0 }, sz = { 1.12, 0.52, 0.78 }, c = C_BLUE, tint = "primary" },
		{ p = { 0, 0.28, -0.10 }, sz = { 0.56, 0.10, 0.44 }, c = C_GOLD, m = Enum.Material.Neon, tint = "secondary" },
		{ p = { -0.34, 0.34, -0.14 }, sz = { 0.30, 0.26, 0.30 }, c = C_BLUE, tint = "primary" },
		{ p = { 0.34, 0.34, -0.14 }, sz = { 0.30, 0.26, 0.30 }, c = C_BLUE, tint = "primary" },
		{ p = { -0.34, 0.34, -0.29 }, sz = { 0.18, 0.18, 0.08 }, c = C_CRIMSON, m = Enum.Material.Neon, tint = "keep" },
		{ p = { 0.34, 0.34, -0.29 }, sz = { 0.18, 0.18, 0.08 }, c = C_CRIMSON, m = Enum.Material.Neon, tint = "keep" },
	})

	local legFL = session:AddBone("LegFL", Vector3.new(-0.52, 0.27, -0.40), {
		{ p = { 0, 0.10, 0 }, sz = { 0.24, 0.40, 0.24 }, c = C_BLUE, tint = "primary" },
		{ p = { 0, -0.18, -0.06 }, sz = { 0.30, 0.18, 0.36 }, c = C_GOLD, tint = "secondary" },
	})
	local legFR = session:AddBone("LegFR", Vector3.new(0.52, 0.27, -0.40), {
		{ p = { 0, 0.10, 0 }, sz = { 0.24, 0.40, 0.24 }, c = C_BLUE, tint = "primary" },
		{ p = { 0, -0.18, -0.06 }, sz = { 0.30, 0.18, 0.36 }, c = C_GOLD, tint = "secondary" },
	})
	local legBL = session:AddBone("LegBL", Vector3.new(-0.58, 0.27, 0.40), {
		{ p = { 0, 0.14, 0.04 }, sz = { 0.32, 0.48, 0.38 }, c = C_BLUE, tint = "primary" },
		{ p = { 0, -0.18, -0.10 }, sz = { 0.40, 0.18, 0.50 }, c = C_GOLD, tint = "secondary" },
	})
	local legBR = session:AddBone("LegBR", Vector3.new(0.58, 0.27, 0.40), {
		{ p = { 0, 0.14, 0.04 }, sz = { 0.32, 0.48, 0.38 }, c = C_BLUE, tint = "primary" },
		{ p = { 0, -0.18, -0.10 }, sz = { 0.40, 0.18, 0.50 }, c = C_GOLD, tint = "secondary" },
	})

	if not isStatic then
		session:AttachMotor("RootJoint", session.Root, torso, Vector3.new(0, 0.78, 0))
		session:AttachMotor("NeckJoint", torso, neck, Vector3.new(0, 0.88, -0.46))
		session:AttachMotor("HeadJoint", neck, head, Vector3.new(0, 1.08, -0.62))
		session:AttachMotor("LegFLJoint", torso, legFL, Vector3.new(-0.52, 0.54, -0.40))
		session:AttachMotor("LegFRJoint", torso, legFR, Vector3.new(0.52, 0.54, -0.40))
		session:AttachMotor("LegBLJoint", torso, legBL, Vector3.new(-0.58, 0.56, 0.40))
		session:AttachMotor("LegBRJoint", torso, legBR, Vector3.new(0.58, 0.56, 0.40))
	end

	return session
end

return PoisonDartToad
