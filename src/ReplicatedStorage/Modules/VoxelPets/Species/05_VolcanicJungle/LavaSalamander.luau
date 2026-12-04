--!strict
-- LavaSalamander.luau (Volcanic Jungle #52 — Common)
-- Charcoal-obsidian Lava Salamander with fiery external gills and glowing ember dorsal crest.

local VoxelPetsRoot = game:GetService("ReplicatedStorage").Modules.VoxelPets
local RigCore = require(VoxelPetsRoot.RigCore)

type VoxelSpec = RigCore.VoxelSpec

local C_CHARCOAL = Color3.fromRGB(48, 42, 48)
local C_LAVA = Color3.fromRGB(255, 96, 36)
local C_GOLD = Color3.fromRGB(255, 214, 56)
local C_DARK = Color3.fromRGB(20, 18, 22)

local LavaSalamander = {
	Id = "LavaSalamander",
	DisplayName = "Lava Salamander",
	Archetype = "QuadrupedBeast" :: RigCore.ArchetypeId,
	DefaultScale = 1.04,
	AccentColor = C_LAVA,
}

function LavaSalamander.Build(s: number, ctx: RigCore.MutContext, isStatic: boolean, model: Model): RigCore.RigSession
	local session = RigCore.CreateSession(model, s, ctx, isStatic, Vector3.new(1.08, 0.80, 1.66), C_CHARCOAL)

	local torso = session:AddBone("Torso", Vector3.new(0, 0.58, 0), {
		{ p = { 0, 0, 0 }, sz = { 0.86, 0.46, 1.24 }, c = C_CHARCOAL, tint = "primary" },
		{ p = { 0, 0.28, -0.10 }, sz = { 0.16, 0.20, 0.94 }, c = C_LAVA, m = Enum.Material.Neon, tint = "secondary" },
	})

	local neck = session:AddBone("Neck", Vector3.new(0, 0.64, -0.68), {
		{ p = { 0, 0, 0 }, sz = { 0.58, 0.38, 0.34 }, c = C_CHARCOAL, tint = "primary" },
	})

	local head = session:AddBone("Head", Vector3.new(0, 0.70, -0.98), {
		{ p = { 0, 0, 0 }, sz = { 0.78, 0.44, 0.62 }, c = C_CHARCOAL, tint = "primary" },
		{ p = { 0, -0.06, -0.34 }, sz = { 0.56, 0.26, 0.28 }, c = C_LAVA, tint = "secondary" },
		-- Fiery external axolotl-style gills
		{ p = { -0.48, 0.12, 0.08 }, sz = { 0.26, 0.14, 0.14 }, c = C_LAVA, m = Enum.Material.Neon, r = { 0, 0, 16 }, tint = "secondary" },
		{ p = { 0.48, 0.12, 0.08 }, sz = { 0.26, 0.14, 0.14 }, c = C_LAVA, m = Enum.Material.Neon, r = { 0, 0, -16 }, tint = "secondary" },
		{ p = { -0.46, -0.06, 0.08 }, sz = { 0.22, 0.12, 0.12 }, c = C_GOLD, m = Enum.Material.Neon, r = { 0, 0, -10 }, tint = "keep" },
		{ p = { 0.46, -0.06, 0.08 }, sz = { 0.22, 0.12, 0.12 }, c = C_GOLD, m = Enum.Material.Neon, r = { 0, 0, 10 }, tint = "keep" },
		{ p = { -0.40, 0.08, -0.16 }, sz = { 0.08, 0.14, 0.14 }, c = C_GOLD, m = Enum.Material.Neon, tint = "keep" },
		{ p = { 0.40, 0.08, -0.16 }, sz = { 0.08, 0.14, 0.14 }, c = C_GOLD, m = Enum.Material.Neon, tint = "keep" },
	})

	local function makeLeg(): { VoxelSpec }
		return {
			{ p = { 0, 0.08, 0 }, sz = { 0.24, 0.38, 0.24 }, c = C_CHARCOAL, tint = "primary" },
			{ p = { 0, -0.18, -0.04 }, sz = { 0.30, 0.18, 0.32 }, c = C_LAVA, tint = "secondary" },
		}
	end

	local legFL = session:AddBone("LegFL", Vector3.new(-0.42, 0.27, -0.44), makeLeg())
	local legFR = session:AddBone("LegFR", Vector3.new(0.42, 0.27, -0.44), makeLeg())
	local legBL = session:AddBone("LegBL", Vector3.new(-0.42, 0.27, 0.44), makeLeg())
	local legBR = session:AddBone("LegBR", Vector3.new(0.42, 0.27, 0.44), makeLeg())

	local tail1 = session:AddBone("Tail1", Vector3.new(0, 0.56, 0.66), {
		{ p = { 0, 0.02, 0.28 }, sz = { 0.44, 0.32, 0.64 }, c = C_CHARCOAL, tint = "primary" },
		{ p = { 0, 0.22, 0.28 }, sz = { 0.14, 0.22, 0.54 }, c = C_LAVA, m = Enum.Material.Neon, tint = "secondary" },
	})
	local tail2 = session:AddBone("Tail2", Vector3.new(0, 0.54, 1.28), {
		{ p = { 0, 0.04, 0.24 }, sz = { 0.24, 0.24, 0.54 }, c = C_GOLD, m = Enum.Material.Neon, tint = "keep" },
	})

	if not isStatic then
		session:AttachMotor("RootJoint", session.Root, torso, Vector3.new(0, 0.58, 0))
		session:AttachMotor("NeckJoint", torso, neck, Vector3.new(0, 0.62, -0.60))
		session:AttachMotor("HeadJoint", neck, head, Vector3.new(0, 0.68, -0.84))
		session:AttachMotor("LegFLJoint", torso, legFL, Vector3.new(-0.42, 0.46, -0.44))
		session:AttachMotor("LegFRJoint", torso, legFR, Vector3.new(0.42, 0.46, -0.44))
		session:AttachMotor("LegBLJoint", torso, legBL, Vector3.new(-0.42, 0.46, 0.44))
		session:AttachMotor("LegBRJoint", torso, legBR, Vector3.new(0.42, 0.46, 0.44))
		session:AttachMotor("Tail1Joint", torso, tail1, Vector3.new(0, 0.56, 0.62))
		session:AttachMotor("Tail2Joint", tail1, tail2, Vector3.new(0, 0.54, 1.24))
	end

	return session
end

return LavaSalamander
