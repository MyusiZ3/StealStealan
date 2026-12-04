--!strict
-- IceSeal.luau (Alpine Peaks #40 — Uncommon)
-- Adorable Glacier Harp Seal with crystal flippers, glowing ice whiskers, and sleek tail fin.

local VoxelPetsRoot = game:GetService("ReplicatedStorage").Modules.VoxelPets
local RigCore = require(VoxelPetsRoot.RigCore)

type VoxelSpec = RigCore.VoxelSpec

local C_ICE = Color3.fromRGB(218, 236, 248)
local C_BLUE = Color3.fromRGB(122, 178, 218)
local C_GLOW = Color3.fromRGB(148, 238, 255)
local C_DARK = Color3.fromRGB(24, 34, 48)

local IceSeal = {
	Id = "IceSeal",
	DisplayName = "Glacier Harp Seal",
	Archetype = "AquaticPlesiosaur" :: RigCore.ArchetypeId,
	DefaultScale = 1.06,
	AccentColor = C_BLUE,
}

function IceSeal.Build(s: number, ctx: RigCore.MutContext, isStatic: boolean, model: Model): RigCore.RigSession
	local session = RigCore.CreateSession(model, s, ctx, isStatic, Vector3.new(1.12, 0.84, 1.72), C_ICE)

	-- Torso hub Y=0.44; belly relY=-0.36, szY=0.16 -> 0.44 - 0.36 - 0.08 = 0.00
	local torso = session:AddBone("Torso", Vector3.new(0, 0.44, 0), {
		{ p = { 0, 0, 0 }, sz = { 0.94, 0.66, 1.44 }, c = C_ICE, tint = "primary" },
		{ p = { 0, -0.36, 0 }, sz = { 0.78, 0.16, 1.30 }, c = C_BLUE, tint = "secondary" },
	})

	local neck = session:AddBone("Neck", Vector3.new(0, 0.60, -0.74), {
		{ p = { 0, 0, 0 }, sz = { 0.70, 0.52, 0.42 }, c = C_ICE, tint = "primary" },
	})

	local head = session:AddBone("Head", Vector3.new(0, 0.82, -1.04), {
		{ p = { 0, 0, 0 }, sz = { 0.76, 0.56, 0.64 }, c = C_ICE, tint = "primary" },
		{ p = { 0, -0.08, -0.34 }, sz = { 0.46, 0.24, 0.24 }, c = C_BLUE, tint = "secondary" },
		{ p = { 0, -0.02, -0.47 }, sz = { 0.16, 0.10, 0.08 }, c = C_DARK, tint = "keep" },
		-- Glowing ice whiskers
		{ p = { -0.36, -0.08, -0.32 }, sz = { 0.26, 0.06, 0.06 }, c = C_GLOW, m = Enum.Material.Neon, tint = "keep" },
		{ p = { 0.36, -0.08, -0.32 }, sz = { 0.26, 0.06, 0.06 }, c = C_GLOW, m = Enum.Material.Neon, tint = "keep" },
		{ p = { -0.39, 0.08, -0.16 }, sz = { 0.08, 0.16, 0.16 }, c = C_DARK, tint = "keep" },
		{ p = { 0.39, 0.08, -0.16 }, sz = { 0.08, 0.16, 0.16 }, c = C_DARK, tint = "keep" },
	})

	local function makeFlipper(side: number): { VoxelSpec }
		return {
			{ p = { side * 0.24, -0.02, 0 }, sz = { 0.52, 0.14, 0.36 }, c = C_BLUE, r = { 0, side * 14, side * -12 }, tint = "secondary" },
		}
	end

	local legFL = session:AddBone("LegFL", Vector3.new(-0.48, 0.26, -0.42), makeFlipper(-1))
	local legFR = session:AddBone("LegFR", Vector3.new(0.48, 0.26, -0.42), makeFlipper(1))
	local legBL = session:AddBone("LegBL", Vector3.new(-0.36, 0.24, 0.56), makeFlipper(-1))
	local legBR = session:AddBone("LegBR", Vector3.new(0.36, 0.24, 0.56), makeFlipper(1))

	local tail1 = session:AddBone("Tail1", Vector3.new(0, 0.40, 0.78), {
		{ p = { 0, 0, 0.26 }, sz = { 0.54, 0.24, 0.56 }, c = C_ICE, tint = "primary" },
	})
	local tail2 = session:AddBone("Tail2", Vector3.new(0, 0.38, 1.32), {
		{ p = { 0, 0, 0.22 }, sz = { 0.76, 0.14, 0.44 }, c = C_BLUE, tint = "secondary" },
	})

	if not isStatic then
		session:AttachMotor("RootJoint", session.Root, torso, Vector3.new(0, 0.44, 0))
		session:AttachMotor("NeckJoint", torso, neck, Vector3.new(0, 0.54, -0.66))
		session:AttachMotor("HeadJoint", neck, head, Vector3.new(0, 0.76, -0.94))
		session:AttachMotor("LegFLJoint", torso, legFL, Vector3.new(-0.44, 0.28, -0.42))
		session:AttachMotor("LegFRJoint", torso, legFR, Vector3.new(0.44, 0.28, -0.42))
		session:AttachMotor("LegBLJoint", torso, legBL, Vector3.new(-0.34, 0.26, 0.56))
		session:AttachMotor("LegBRJoint", torso, legBR, Vector3.new(0.34, 0.26, 0.56))
		session:AttachMotor("Tail1Joint", torso, tail1, Vector3.new(0, 0.40, 0.74))
		session:AttachMotor("Tail2Joint", tail1, tail2, Vector3.new(0, 0.38, 1.28))
	end

	return session
end

return IceSeal
