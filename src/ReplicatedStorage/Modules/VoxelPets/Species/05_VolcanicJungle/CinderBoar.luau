--!strict
-- CinderBoar.luau (Volcanic Jungle #53 — Uncommon)
-- Obsidian-armored Cinder Tusk Boar with glowing magma tusks and blazing spark dorsal mane.

local VoxelPetsRoot = game:GetService("ReplicatedStorage").Modules.VoxelPets
local RigCore = require(VoxelPetsRoot.RigCore)

type VoxelSpec = RigCore.VoxelSpec

local C_OBSIDIAN = Color3.fromRGB(68, 52, 56)
local C_EMBER = Color3.fromRGB(255, 118, 42)
local C_FLAME = Color3.fromRGB(255, 84, 34)
local C_DARK = Color3.fromRGB(24, 18, 20)

local CinderBoar = {
	Id = "CinderBoar",
	DisplayName = "Cinder Tusk Boar",
	Archetype = "QuadrupedBeast" :: RigCore.ArchetypeId,
	DefaultScale = 1.10,
	AccentColor = C_EMBER,
}

function CinderBoar.Build(s: number, ctx: RigCore.MutContext, isStatic: boolean, model: Model): RigCore.RigSession
	local session = RigCore.CreateSession(model, s, ctx, isStatic, Vector3.new(1.16, 0.96, 1.62), C_OBSIDIAN)

	local torso = session:AddBone("Torso", Vector3.new(0, 0.84, 0), {
		{ p = { 0, 0, 0 }, sz = { 1.08, 0.78, 1.38 }, c = C_OBSIDIAN, tint = "primary" },
		{ p = { 0, 0.46, -0.26 }, sz = { 0.22, 0.26, 0.42 }, c = C_EMBER, m = Enum.Material.Neon, r = { 14, 0, 0 }, tint = "secondary" },
		{ p = { 0, 0.44, 0.22 }, sz = { 0.18, 0.22, 0.38 }, c = C_FLAME, m = Enum.Material.Neon, r = { 14, 0, 0 }, tint = "keep" },
	})

	local neck = session:AddBone("Neck", Vector3.new(0, 0.92, -0.70), {
		{ p = { 0, 0, 0 }, sz = { 0.78, 0.62, 0.44 }, c = C_OBSIDIAN, tint = "primary" },
	})

	local head = session:AddBone("Head", Vector3.new(0, 0.96, -1.08), {
		{ p = { 0, 0.04, 0 }, sz = { 0.90, 0.64, 0.72 }, c = C_OBSIDIAN, tint = "primary" },
		{ p = { 0, -0.06, -0.44 }, sz = { 0.64, 0.36, 0.32 }, c = C_DARK, tint = "keep" },
		-- Glowing magma tusks
		{ p = { -0.34, -0.02, -0.44 }, sz = { 0.14, 0.38, 0.14 }, c = C_EMBER, m = Enum.Material.Neon, r = { 18, 0, -24 }, tint = "secondary" },
		{ p = { 0.34, -0.02, -0.44 }, sz = { 0.14, 0.38, 0.14 }, c = C_EMBER, m = Enum.Material.Neon, r = { 18, 0, 24 }, tint = "secondary" },
		{ p = { -0.46, 0.12, -0.16 }, sz = { 0.08, 0.14, 0.14 }, c = C_FLAME, m = Enum.Material.Neon, tint = "keep" },
		{ p = { 0.46, 0.12, -0.16 }, sz = { 0.08, 0.14, 0.14 }, c = C_FLAME, m = Enum.Material.Neon, tint = "keep" },
	})

	local earL = session:AddBone("EarL", Vector3.new(-0.46, 1.24, -0.92), {
		{ p = { -0.08, 0.12, 0 }, sz = { 0.16, 0.24, 0.14 }, c = C_OBSIDIAN, r = { 0, 0, 22 }, tint = "primary" },
	})
	local earR = session:AddBone("EarR", Vector3.new(0.46, 1.24, -0.92), {
		{ p = { 0.08, 0.12, 0 }, sz = { 0.16, 0.24, 0.14 }, c = C_OBSIDIAN, r = { 0, 0, -22 }, tint = "primary" },
	})

	local function makeLeg(): { VoxelSpec }
		return {
			{ p = { 0, 0.10, 0 }, sz = { 0.28, 0.48, 0.28 }, c = C_OBSIDIAN, tint = "primary" },
			{ p = { 0, -0.18, -0.04 }, sz = { 0.30, 0.18, 0.34 }, c = C_EMBER, tint = "secondary" },
		}
	end

	local legFL = session:AddBone("LegFL", Vector3.new(-0.36, 0.27, -0.48), makeLeg())
	local legFR = session:AddBone("LegFR", Vector3.new(0.36, 0.27, -0.48), makeLeg())
	local legBL = session:AddBone("LegBL", Vector3.new(-0.36, 0.27, 0.48), makeLeg())
	local legBR = session:AddBone("LegBR", Vector3.new(0.36, 0.27, 0.48), makeLeg())

	local tail1 = session:AddBone("Tail1", Vector3.new(0, 0.94, 0.72), {
		{ p = { 0, 0.14, 0.14 }, sz = { 0.12, 0.32, 0.12 }, c = C_OBSIDIAN, r = { 28, 0, 0 }, tint = "primary" },
		{ p = { 0, 0.30, 0.22 }, sz = { 0.18, 0.18, 0.18 }, c = C_FLAME, m = Enum.Material.Neon, tint = "keep" },
	})

	if not isStatic then
		session:AttachMotor("RootJoint", session.Root, torso, Vector3.new(0, 0.84, 0))
		session:AttachMotor("NeckJoint", torso, neck, Vector3.new(0, 0.88, -0.62))
		session:AttachMotor("HeadJoint", neck, head, Vector3.new(0, 0.94, -0.90))
		session:AttachMotor("EarLJoint", head, earL, Vector3.new(-0.42, 1.22, -0.92))
		session:AttachMotor("EarRJoint", head, earR, Vector3.new(0.42, 1.22, -0.92))
		session:AttachMotor("LegFLJoint", torso, legFL, Vector3.new(-0.36, 0.56, -0.48))
		session:AttachMotor("LegFRJoint", torso, legFR, Vector3.new(0.36, 0.56, -0.48))
		session:AttachMotor("LegBLJoint", torso, legBL, Vector3.new(-0.36, 0.56, 0.48))
		session:AttachMotor("LegBRJoint", torso, legBR, Vector3.new(0.36, 0.56, 0.48))
		session:AttachMotor("Tail1Joint", torso, tail1, Vector3.new(0, 0.92, 0.68))
	end

	return session
end

return CinderBoar
