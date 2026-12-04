--!strict
-- WalrusTusker.luau (Alpine Peaks #44 — Rare)
-- Massive Iceberg Walrus (AquaticPlesiosaur) with twin long ice tusks and glacier back armor.

local VoxelPetsRoot = game:GetService("ReplicatedStorage").Modules.VoxelPets
local RigCore = require(VoxelPetsRoot.RigCore)

type VoxelSpec = RigCore.VoxelSpec

local C_HIDE = Color3.fromRGB(132, 116, 112)
local C_IVORY = Color3.fromRGB(248, 248, 242)
local C_ICE = Color3.fromRGB(148, 224, 255)
local C_DARK = Color3.fromRGB(22, 24, 32)

local WalrusTusker = {
	Id = "WalrusTusker",
	DisplayName = "Iceberg Walrus",
	Archetype = "AquaticPlesiosaur" :: RigCore.ArchetypeId,
	DefaultScale = 1.20,
	AccentColor = C_ICE,
}

function WalrusTusker.Build(s: number, ctx: RigCore.MutContext, isStatic: boolean, model: Model): RigCore.RigSession
	local session = RigCore.CreateSession(model, s, ctx, isStatic, Vector3.new(1.42, 0.98, 1.92), C_HIDE)

	-- Torso hub Y=0.46; belly relY=-0.38, szY=0.16 -> 0.46 - 0.38 - 0.08 = 0.00
	local torso = session:AddBone("Torso", Vector3.new(0, 0.46, 0), {
		{ p = { 0, 0.02, 0 }, sz = { 1.28, 0.78, 1.56 }, c = C_HIDE, tint = "primary" },
		{ p = { 0, -0.38, 0 }, sz = { 1.08, 0.16, 1.40 }, c = C_HIDE, tint = "primary" },
		-- Glacier crystal back armor
		{ p = { 0, 0.48, -0.14 }, sz = { 0.88, 0.24, 0.96 }, c = C_ICE, m = Enum.Material.Neon, tr = 0.25, tint = "secondary" },
	})

	local neck = session:AddBone("Neck", Vector3.new(0, 0.68, -0.80), {
		{ p = { 0, 0, 0 }, sz = { 0.94, 0.64, 0.44 }, c = C_HIDE, tint = "primary" },
	})

	local head = session:AddBone("Head", Vector3.new(0, 0.84, -1.16), {
		{ p = { 0, 0, 0 }, sz = { 0.88, 0.62, 0.68 }, c = C_HIDE, tint = "primary" },
		{ p = { 0, -0.10, -0.36 }, sz = { 0.64, 0.30, 0.28 }, c = C_IVORY, tint = "secondary" },
		-- Twin long ivory-ice tusks
		{ p = { -0.22, -0.38, -0.44 }, sz = { 0.14, 0.56, 0.14 }, c = C_IVORY, tint = "keep" },
		{ p = { 0.22, -0.38, -0.44 }, sz = { 0.14, 0.56, 0.14 }, c = C_IVORY, tint = "keep" },
		{ p = { -0.45, 0.10, -0.16 }, sz = { 0.08, 0.14, 0.14 }, c = C_DARK, tint = "keep" },
		{ p = { 0.45, 0.10, -0.16 }, sz = { 0.08, 0.14, 0.14 }, c = C_DARK, tint = "keep" },
	})

	local function makeFlipper(side: number): { VoxelSpec }
		return {
			{ p = { side * 0.26, -0.02, 0 }, sz = { 0.56, 0.16, 0.40 }, c = C_HIDE, r = { 0, side * 14, side * -12 }, tint = "primary" },
		}
	end

	local legFL = session:AddBone("LegFL", Vector3.new(-0.62, 0.26, -0.46), makeFlipper(-1))
	local legFR = session:AddBone("LegFR", Vector3.new(0.62, 0.26, -0.46), makeFlipper(1))
	local legBL = session:AddBone("LegBL", Vector3.new(-0.46, 0.24, 0.56), makeFlipper(-1))
	local legBR = session:AddBone("LegBR", Vector3.new(0.46, 0.24, 0.56), makeFlipper(1))

	local tail1 = session:AddBone("Tail1", Vector3.new(0, 0.42, 0.84), {
		{ p = { 0, 0, 0.26 }, sz = { 0.62, 0.26, 0.54 }, c = C_HIDE, tint = "primary" },
	})
	local tail2 = session:AddBone("Tail2", Vector3.new(0, 0.40, 1.36), {
		{ p = { 0, 0, 0.20 }, sz = { 0.82, 0.14, 0.40 }, c = C_ICE, tint = "secondary" },
	})

	if not isStatic then
		session:AttachMotor("RootJoint", session.Root, torso, Vector3.new(0, 0.46, 0))
		session:AttachMotor("NeckJoint", torso, neck, Vector3.new(0, 0.60, -0.72))
		session:AttachMotor("HeadJoint", neck, head, Vector3.new(0, 0.78, -1.04))
		session:AttachMotor("LegFLJoint", torso, legFL, Vector3.new(-0.56, 0.28, -0.46))
		session:AttachMotor("LegFRJoint", torso, legFR, Vector3.new(0.56, 0.28, -0.46))
		session:AttachMotor("LegBLJoint", torso, legBL, Vector3.new(-0.42, 0.26, 0.56))
		session:AttachMotor("LegBRJoint", torso, legBR, Vector3.new(0.42, 0.26, 0.56))
		session:AttachMotor("Tail1Joint", torso, tail1, Vector3.new(0, 0.42, 0.78))
		session:AttachMotor("Tail2Joint", tail1, tail2, Vector3.new(0, 0.40, 1.32))
	end

	return session
end

return WalrusTusker
