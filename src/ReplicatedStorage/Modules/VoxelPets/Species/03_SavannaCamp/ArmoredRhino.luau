--!strict
-- ArmoredRhino.luau (Savanna Camp #31 — Rare)
-- Heavy stone-iron Armored Rhino with layered shoulder plates and glowing magma-orange twin horns.

local VoxelPetsRoot = game:GetService("ReplicatedStorage").Modules.VoxelPets
local RigCore = require(VoxelPetsRoot.RigCore)

type VoxelSpec = RigCore.VoxelSpec

local C_STEEL = Color3.fromRGB(118, 124, 136)
local C_PLATE = Color3.fromRGB(228, 224, 212)
local C_ARMOR_DARK = Color3.fromRGB(68, 72, 84)
local C_MAGMA = Color3.fromRGB(255, 124, 48)
local C_DARK = Color3.fromRGB(22, 22, 26)

local ArmoredRhino = {
	Id = "ArmoredRhino",
	DisplayName = "Armored Rhino",
	Archetype = "QuadrupedBeast" :: RigCore.ArchetypeId,
	DefaultScale = 1.20,
	AccentColor = C_MAGMA,
}

function ArmoredRhino.Build(s: number, ctx: RigCore.MutContext, isStatic: boolean, model: Model): RigCore.RigSession
	local session = RigCore.CreateSession(model, s, ctx, isStatic, Vector3.new(1.32, 1.08, 1.84), C_STEEL)

	local torso = session:AddBone("Torso", Vector3.new(0, 0.88, 0), {
		{ p = { 0, 0, 0 }, sz = { 1.18, 0.84, 1.54 }, c = C_STEEL, tint = "primary" },
		-- Layered stone-iron armor plates
		{ p = { 0, 0.24, -0.44 }, sz = { 1.26, 0.48, 0.56 }, c = C_ARMOR_DARK, tint = "secondary" },
		{ p = { 0, 0.22, 0.22 }, sz = { 1.22, 0.44, 0.52 }, c = C_ARMOR_DARK, tint = "secondary" },
		{ p = { 0, 0.48, -0.10 }, sz = { 0.82, 0.14, 0.86 }, c = C_PLATE, tint = "secondary" },
	})

	local neck = session:AddBone("Neck", Vector3.new(0, 0.94, -0.82), {
		{ p = { 0, 0, 0 }, sz = { 0.88, 0.72, 0.44 }, c = C_ARMOR_DARK, tint = "secondary" },
	})

	local head = session:AddBone("Head", Vector3.new(0, 0.98, -1.24), {
		{ p = { 0, 0, 0 }, sz = { 0.86, 0.66, 0.76 }, c = C_STEEL, tint = "primary" },
		{ p = { 0, -0.06, -0.44 }, sz = { 0.68, 0.44, 0.40 }, c = C_ARMOR_DARK, tint = "secondary" },
		-- Glowing magma twin rhino horns
		{ p = { 0, 0.36, -0.52 }, sz = { 0.22, 0.58, 0.24 }, c = C_MAGMA, m = Enum.Material.Neon, r = { 24, 0, 0 }, tint = "keep" },
		{ p = { 0, 0.26, -0.26 }, sz = { 0.16, 0.34, 0.16 }, c = C_PLATE, r = { 16, 0, 0 }, tint = "secondary" },
		{ p = { -0.44, 0.08, -0.16 }, sz = { 0.08, 0.14, 0.16 }, c = C_MAGMA, m = Enum.Material.Neon, tint = "keep" },
		{ p = { 0.44, 0.08, -0.16 }, sz = { 0.08, 0.14, 0.16 }, c = C_MAGMA, m = Enum.Material.Neon, tint = "keep" },
	})

	local earL = session:AddBone("EarL", Vector3.new(-0.38, 1.32, -1.04), {
		{ p = { -0.06, 0.10, 0 }, sz = { 0.14, 0.22, 0.14 }, c = C_STEEL, tint = "primary" },
	})
	local earR = session:AddBone("EarR", Vector3.new(0.38, 1.32, -1.04), {
		{ p = { 0.06, 0.10, 0 }, sz = { 0.14, 0.22, 0.14 }, c = C_STEEL, tint = "primary" },
	})

	local function makeLeg(): { VoxelSpec }
		return {
			{ p = { 0, 0.12, 0 }, sz = { 0.34, 0.52, 0.34 }, c = C_STEEL, tint = "primary" },
			{ p = { 0, -0.18, -0.04 }, sz = { 0.38, 0.18, 0.40 }, c = C_DARK, tint = "keep" },
		}
	end

	local legFL = session:AddBone("LegFL", Vector3.new(-0.40, 0.27, -0.52), makeLeg())
	local legFR = session:AddBone("LegFR", Vector3.new(0.40, 0.27, -0.52), makeLeg())
	local legBL = session:AddBone("LegBL", Vector3.new(-0.40, 0.27, 0.52), makeLeg())
	local legBR = session:AddBone("LegBR", Vector3.new(0.40, 0.27, 0.52), makeLeg())

	local tail1 = session:AddBone("Tail1", Vector3.new(0, 0.94, 0.78), {
		{ p = { 0, -0.10, 0.12 }, sz = { 0.14, 0.32, 0.14 }, c = C_ARMOR_DARK, r = { 18, 0, 0 }, tint = "secondary" },
	})

	if not isStatic then
		session:AttachMotor("RootJoint", session.Root, torso, Vector3.new(0, 0.88, 0))
		session:AttachMotor("NeckJoint", torso, neck, Vector3.new(0, 0.92, -0.74))
		session:AttachMotor("HeadJoint", neck, head, Vector3.new(0, 0.96, -1.04))
		session:AttachMotor("EarLJoint", head, earL, Vector3.new(-0.36, 1.30, -1.04))
		session:AttachMotor("EarRJoint", head, earR, Vector3.new(0.36, 1.30, -1.04))
		session:AttachMotor("LegFLJoint", torso, legFL, Vector3.new(-0.40, 0.56, -0.52))
		session:AttachMotor("LegFRJoint", torso, legFR, Vector3.new(0.40, 0.56, -0.52))
		session:AttachMotor("LegBLJoint", torso, legBL, Vector3.new(-0.40, 0.56, 0.52))
		session:AttachMotor("LegBRJoint", torso, legBR, Vector3.new(0.40, 0.56, 0.52))
		session:AttachMotor("Tail1Joint", torso, tail1, Vector3.new(0, 0.92, 0.74))
	end

	return session
end

return ArmoredRhino
