--!strict
-- MagmaWyvern.luau (Volcanic Jungle #58 — Rare)
-- Pocket Magma Wyvern (WingedDrake) with ember-membrane wings, twin horns, and fire-spear tail.

local VoxelPetsRoot = game:GetService("ReplicatedStorage").Modules.VoxelPets
local RigCore = require(VoxelPetsRoot.RigCore)

type VoxelSpec = RigCore.VoxelSpec

local C_CRIMSON = Color3.fromRGB(196, 52, 38)
local C_GOLD = Color3.fromRGB(255, 206, 62)
local C_WHITE_HOT = Color3.fromRGB(255, 255, 180)
local C_DARK = Color3.fromRGB(36, 18, 18)

local MagmaWyvern = {
	Id = "MagmaWyvern",
	DisplayName = "Pocket Magma Wyvern",
	Archetype = "WingedDrake" :: RigCore.ArchetypeId,
	DefaultScale = 1.12,
	AccentColor = C_GOLD,
}

function MagmaWyvern.Build(s: number, ctx: RigCore.MutContext, isStatic: boolean, model: Model): RigCore.RigSession
	local session = RigCore.CreateSession(model, s, ctx, isStatic, Vector3.new(1.88, 1.24, 1.88), C_CRIMSON)

	local torso = session:AddBone("Torso", Vector3.new(0, 0.92, 0), {
		{ p = { 0, 0, 0 }, sz = { 0.92, 0.68, 1.38 }, c = C_CRIMSON, tint = "primary" },
		{ p = { 0, -0.24, 0 }, sz = { 0.74, 0.22, 1.22 }, c = C_GOLD, tint = "secondary" },
	})

	local neck = session:AddBone("Neck", Vector3.new(0, 1.22, -0.66), {
		{ p = { 0, 0.08, -0.02 }, sz = { 0.52, 0.60, 0.44 }, c = C_CRIMSON, r = { 16, 0, 0 }, tint = "primary" },
	})

	local head = session:AddBone("Head", Vector3.new(0, 1.56, -0.90), {
		{ p = { 0, 0, 0 }, sz = { 0.66, 0.50, 0.64 }, c = C_CRIMSON, tint = "primary" },
		{ p = { 0, -0.06, -0.38 }, sz = { 0.46, 0.28, 0.34 }, c = C_DARK, tint = "keep" },
		-- Twin wyvern horns
		{ p = { -0.22, 0.34, 0.16 }, sz = { 0.12, 0.36, 0.14 }, c = C_GOLD, r = { -32, 0, 10 }, tint = "secondary" },
		{ p = { 0.22, 0.34, 0.16 }, sz = { 0.12, 0.36, 0.14 }, c = C_GOLD, r = { -32, 0, -10 }, tint = "secondary" },
		{ p = { -0.34, 0.08, -0.14 }, sz = { 0.08, 0.14, 0.16 }, c = C_WHITE_HOT, m = Enum.Material.Neon, tint = "keep" },
		{ p = { 0.34, 0.08, -0.14 }, sz = { 0.08, 0.14, 0.16 }, c = C_WHITE_HOT, m = Enum.Material.Neon, tint = "keep" },
	})

	local function makeWingInner(side: number): { VoxelSpec }
		return {
			{ p = { side * 0.44, 0.10, 0.06 }, sz = { 0.92, 0.14, 0.56 }, c = C_CRIMSON, r = { 0, 0, side * 12 }, tint = "primary" },
			{ p = { side * 0.44, 0.04, 0.16 }, sz = { 0.84, 0.08, 0.44 }, c = C_GOLD, m = Enum.Material.Neon, tr = 0.2, r = { 0, 0, side * 12 }, tint = "secondary" },
		}
	end
	local function makeWingTip(side: number): { VoxelSpec }
		return {
			{ p = { side * 0.38, 0.08, 0.12 }, sz = { 0.78, 0.10, 0.46 }, c = C_GOLD, m = Enum.Material.Neon, tr = 0.2, r = { 0, side * -12, side * 18 }, tint = "secondary" },
		}
	end

	local wingL = session:AddBone("WingL", Vector3.new(-0.48, 1.08, -0.10), makeWingInner(-1))
	local wingTipL = session:AddBone("WingTipL", Vector3.new(-1.32, 1.24, -0.02), makeWingTip(-1))
	local wingR = session:AddBone("WingR", Vector3.new(0.48, 1.08, -0.10), makeWingInner(1))
	local wingTipR = session:AddBone("WingTipR", Vector3.new(1.32, 1.24, -0.02), makeWingTip(1))

	local function makeLeg(): { VoxelSpec }
		return {
			{ p = { 0, 0.10, 0 }, sz = { 0.26, 0.48, 0.26 }, c = C_CRIMSON, tint = "primary" },
			{ p = { 0, -0.18, -0.04 }, sz = { 0.30, 0.18, 0.32 }, c = C_GOLD, tint = "secondary" },
		}
	end

	local legFL = session:AddBone("LegFL", Vector3.new(-0.34, 0.27, -0.44), makeLeg())
	local legFR = session:AddBone("LegFR", Vector3.new(0.34, 0.27, -0.44), makeLeg())
	local legBL = session:AddBone("LegBL", Vector3.new(-0.34, 0.27, 0.44), makeLeg())
	local legBR = session:AddBone("LegBR", Vector3.new(0.34, 0.27, 0.44), makeLeg())

	local tail1 = session:AddBone("Tail1", Vector3.new(0, 0.90, 0.72), {
		{ p = { 0, 0, 0.28 }, sz = { 0.36, 0.30, 0.62 }, c = C_CRIMSON, tint = "primary" },
	})
	local tail2 = session:AddBone("Tail2", Vector3.new(0, 0.90, 1.30), {
		{ p = { 0, 0.04, 0.26 }, sz = { 0.22, 0.22, 0.56 }, c = C_CRIMSON, tint = "primary" },
	})
	local tail3 = session:AddBone("Tail3", Vector3.new(0, 0.94, 1.82), {
		{ p = { 0, 0, 0.18 }, sz = { 0.44, 0.12, 0.44 }, c = C_WHITE_HOT, m = Enum.Material.Neon, tint = "keep" },
	})

	if not isStatic then
		session:AttachMotor("RootJoint", session.Root, torso, Vector3.new(0, 0.92, 0))
		session:AttachMotor("NeckJoint", torso, neck, Vector3.new(0, 1.08, -0.60))
		session:AttachMotor("HeadJoint", neck, head, Vector3.new(0, 1.44, -0.80))
		session:AttachMotor("WingLJoint", torso, wingL, Vector3.new(-0.44, 1.08, -0.10))
		session:AttachMotor("WingTipLJoint", wingL, wingTipL, Vector3.new(-1.28, 1.22, -0.02))
		session:AttachMotor("WingRJoint", torso, wingR, Vector3.new(0.44, 1.08, -0.10))
		session:AttachMotor("WingTipRJoint", wingR, wingTipR, Vector3.new(1.28, 1.22, -0.02))
		session:AttachMotor("LegFLJoint", torso, legFL, Vector3.new(-0.34, 0.56, -0.44))
		session:AttachMotor("LegFRJoint", torso, legFR, Vector3.new(0.34, 0.56, -0.44))
		session:AttachMotor("LegBLJoint", torso, legBL, Vector3.new(-0.34, 0.56, 0.44))
		session:AttachMotor("LegBRJoint", torso, legBR, Vector3.new(0.34, 0.56, 0.44))
		session:AttachMotor("Tail1Joint", torso, tail1, Vector3.new(0, 0.90, 0.68))
		session:AttachMotor("Tail2Joint", tail1, tail2, Vector3.new(0, 0.90, 1.26))
		session:AttachMotor("Tail3Joint", tail2, tail3, Vector3.new(0, 0.94, 1.78))
	end

	return session
end

return MagmaWyvern
