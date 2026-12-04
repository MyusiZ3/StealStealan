--!strict
-- MagmaGecko.luau (Volcanic Jungle #49 — Common)
-- Orange-obsidian Magma Gecko with glowing ember dorsal spots and curled magma tail.

local VoxelPetsRoot = game:GetService("ReplicatedStorage").Modules.VoxelPets
local RigCore = require(VoxelPetsRoot.RigCore)

type VoxelSpec = RigCore.VoxelSpec

local C_MAGMA = Color3.fromRGB(238, 88, 38)
local C_OBSIDIAN = Color3.fromRGB(54, 42, 46)
local C_EMBER = Color3.fromRGB(255, 222, 68)
local C_DARK = Color3.fromRGB(22, 18, 20)

local MagmaGecko = {
	Id = "MagmaGecko",
	DisplayName = "Magma Gecko",
	Archetype = "QuadrupedBeast" :: RigCore.ArchetypeId,
	DefaultScale = 1.0,
	AccentColor = C_MAGMA,
}

function MagmaGecko.Build(s: number, ctx: RigCore.MutContext, isStatic: boolean, model: Model): RigCore.RigSession
	local session = RigCore.CreateSession(model, s, ctx, isStatic, Vector3.new(1.04, 0.78, 1.56), C_MAGMA)

	local torso = session:AddBone("Torso", Vector3.new(0, 0.56, 0), {
		{ p = { 0, 0, 0 }, sz = { 0.84, 0.44, 1.18 }, c = C_OBSIDIAN, tint = "secondary" },
		{ p = { 0, 0.24, -0.32 }, sz = { 0.44, 0.10, 0.24 }, c = C_MAGMA, m = Enum.Material.Neon, tint = "primary" },
		{ p = { 0, 0.24, 0.04 }, sz = { 0.44, 0.10, 0.24 }, c = C_EMBER, m = Enum.Material.Neon, tint = "keep" },
		{ p = { 0, 0.24, 0.38 }, sz = { 0.44, 0.10, 0.24 }, c = C_MAGMA, m = Enum.Material.Neon, tint = "primary" },
	})

	local neck = session:AddBone("Neck", Vector3.new(0, 0.62, -0.66), {
		{ p = { 0, 0, 0 }, sz = { 0.56, 0.36, 0.34 }, c = C_OBSIDIAN, tint = "secondary" },
	})

	local head = session:AddBone("Head", Vector3.new(0, 0.68, -0.96), {
		{ p = { 0, 0, 0 }, sz = { 0.76, 0.44, 0.62 }, c = C_MAGMA, tint = "primary" },
		{ p = { 0, -0.06, -0.34 }, sz = { 0.54, 0.26, 0.26 }, c = C_OBSIDIAN, tint = "secondary" },
		{ p = { -0.39, 0.10, -0.14 }, sz = { 0.08, 0.16, 0.16 }, c = C_EMBER, m = Enum.Material.Neon, tint = "keep" },
		{ p = { 0.39, 0.10, -0.14 }, sz = { 0.08, 0.16, 0.16 }, c = C_EMBER, m = Enum.Material.Neon, tint = "keep" },
		{ p = { -0.41, 0.10, -0.14 }, sz = { 0.06, 0.10, 0.06 }, c = C_DARK, tint = "keep" },
		{ p = { 0.41, 0.10, -0.14 }, sz = { 0.06, 0.10, 0.06 }, c = C_DARK, tint = "keep" },
	})

	local function makeLeg(): { VoxelSpec }
		return {
			{ p = { 0, 0.08, 0 }, sz = { 0.24, 0.38, 0.24 }, c = C_OBSIDIAN, tint = "secondary" },
			{ p = { 0, -0.18, -0.04 }, sz = { 0.30, 0.18, 0.32 }, c = C_MAGMA, tint = "primary" },
		}
	end

	local legFL = session:AddBone("LegFL", Vector3.new(-0.42, 0.27, -0.42), makeLeg())
	local legFR = session:AddBone("LegFR", Vector3.new(0.42, 0.27, -0.42), makeLeg())
	local legBL = session:AddBone("LegBL", Vector3.new(-0.42, 0.27, 0.42), makeLeg())
	local legBR = session:AddBone("LegBR", Vector3.new(0.42, 0.27, 0.42), makeLeg())

	local tail1 = session:AddBone("Tail1", Vector3.new(0, 0.56, 0.62), {
		{ p = { 0, 0.08, 0.26 }, sz = { 0.40, 0.28, 0.58 }, c = C_MAGMA, r = { 18, 0, 0 }, tint = "primary" },
	})
	local tail2 = session:AddBone("Tail2", Vector3.new(0, 0.72, 1.14), {
		{ p = { 0, 0.16, 0.16 }, sz = { 0.28, 0.28, 0.40 }, c = C_EMBER, m = Enum.Material.Neon, r = { 42, 0, 0 }, tint = "keep" },
	})

	if not isStatic then
		session:AttachMotor("RootJoint", session.Root, torso, Vector3.new(0, 0.56, 0))
		session:AttachMotor("NeckJoint", torso, neck, Vector3.new(0, 0.60, -0.58))
		session:AttachMotor("HeadJoint", neck, head, Vector3.new(0, 0.66, -0.82))
		session:AttachMotor("LegFLJoint", torso, legFL, Vector3.new(-0.42, 0.46, -0.42))
		session:AttachMotor("LegFRJoint", torso, legFR, Vector3.new(0.42, 0.46, -0.42))
		session:AttachMotor("LegBLJoint", torso, legBL, Vector3.new(-0.42, 0.46, 0.42))
		session:AttachMotor("LegBRJoint", torso, legBR, Vector3.new(0.42, 0.46, 0.42))
		session:AttachMotor("Tail1Joint", torso, tail1, Vector3.new(0, 0.56, 0.58))
		session:AttachMotor("Tail2Joint", tail1, tail2, Vector3.new(0, 0.70, 1.10))
	end

	return session
end

return MagmaGecko
