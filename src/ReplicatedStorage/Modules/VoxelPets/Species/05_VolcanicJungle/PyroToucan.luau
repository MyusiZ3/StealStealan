--!strict
-- PyroToucan.luau (Volcanic Jungle #55 — Uncommon)
-- Tropical Volcanic Pyro Flame Toucan (WingedAvian) with oversized lava-gold gradient beak.

local VoxelPetsRoot = game:GetService("ReplicatedStorage").Modules.VoxelPets
local RigCore = require(VoxelPetsRoot.RigCore)

type VoxelSpec = RigCore.VoxelSpec

local C_BLACK = Color3.fromRGB(44, 42, 52)
local C_FLAME = Color3.fromRGB(255, 146, 44)
local C_GOLD = Color3.fromRGB(255, 224, 62)
local C_RED = Color3.fromRGB(224, 58, 38)
local C_DARK = Color3.fromRGB(18, 18, 22)

local PyroToucan = {
	Id = "PyroToucan",
	DisplayName = "Pyro Flame Toucan",
	Archetype = "WingedAvian" :: RigCore.ArchetypeId,
	DefaultScale = 1.04,
	AccentColor = C_FLAME,
}

function PyroToucan.Build(s: number, ctx: RigCore.MutContext, isStatic: boolean, model: Model): RigCore.RigSession
	local session = RigCore.CreateSession(model, s, ctx, isStatic, Vector3.new(0.96, 0.98, 1.24), C_BLACK)

	local torso = session:AddBone("Torso", Vector3.new(0, 0.66, 0), {
		{ p = { 0, 0, 0 }, sz = { 0.74, 0.64, 0.88 }, c = C_BLACK, tint = "primary" },
		{ p = { 0, -0.06, -0.14 }, sz = { 0.58, 0.48, 0.66 }, c = C_GOLD, tint = "keep" },
	})

	local neck = session:AddBone("Neck", Vector3.new(0, 0.94, -0.22), {
		{ p = { 0, 0, 0 }, sz = { 0.48, 0.24, 0.44 }, c = C_FLAME, tint = "secondary" },
	})

	local head = session:AddBone("Head", Vector3.new(0, 1.18, -0.28), {
		{ p = { 0, 0, 0 }, sz = { 0.58, 0.48, 0.54 }, c = C_BLACK, tint = "primary" },
		-- Oversized lava-gold gradient toucan beak
		{ p = { 0, -0.02, -0.44 }, sz = { 0.28, 0.34, 0.42 }, c = C_GOLD, tint = "keep" },
		{ p = { 0, -0.04, -0.72 }, sz = { 0.24, 0.28, 0.28 }, c = C_FLAME, m = Enum.Material.Neon, tint = "secondary" },
		{ p = { 0, -0.06, -0.90 }, sz = { 0.18, 0.20, 0.14 }, c = C_RED, tint = "keep" },
		{ p = { -0.30, 0.08, -0.14 }, sz = { 0.08, 0.14, 0.14 }, c = C_GOLD, m = Enum.Material.Neon, tint = "keep" },
		{ p = { 0.30, 0.08, -0.14 }, sz = { 0.08, 0.14, 0.14 }, c = C_GOLD, m = Enum.Material.Neon, tint = "keep" },
	})

	local function makeWing(side: number): { VoxelSpec }
		return {
			{ p = { side * 0.12, -0.04, 0.06 }, sz = { 0.16, 0.42, 0.62 }, c = C_BLACK, r = { -8, 0, side * -12 }, tint = "primary" },
			{ p = { side * 0.16, -0.08, 0.16 }, sz = { 0.10, 0.30, 0.42 }, c = C_FLAME, r = { -8, 0, side * -12 }, tint = "secondary" },
		}
	end

	local wingL = session:AddBone("WingL", Vector3.new(-0.40, 0.70, -0.02), makeWing(-1))
	local wingR = session:AddBone("WingR", Vector3.new(0.40, 0.70, -0.02), makeWing(1))

	local legFL = session:AddBone("LegFL", Vector3.new(-0.18, 0.20, -0.02), {
		{ p = { 0, 0.06, 0 }, sz = { 0.14, 0.24, 0.14 }, c = C_DARK, tint = "keep" },
		{ p = { 0, -0.12, -0.06 }, sz = { 0.20, 0.16, 0.26 }, c = C_FLAME, tint = "secondary" },
	})
	local legFR = session:AddBone("LegFR", Vector3.new(0.18, 0.20, -0.02), {
		{ p = { 0, 0.06, 0 }, sz = { 0.14, 0.24, 0.14 }, c = C_DARK, tint = "keep" },
		{ p = { 0, -0.12, -0.06 }, sz = { 0.20, 0.16, 0.26 }, c = C_FLAME, tint = "secondary" },
	})

	local tail1 = session:AddBone("Tail1", Vector3.new(0, 0.64, 0.46), {
		{ p = { 0, 0.08, 0.22 }, sz = { 0.34, 0.12, 0.48 }, c = C_FLAME, m = Enum.Material.Neon, r = { 20, 0, 0 }, tint = "secondary" },
	})

	if not isStatic then
		session:AttachMotor("RootJoint", session.Root, torso, Vector3.new(0, 0.66, 0))
		session:AttachMotor("NeckJoint", torso, neck, Vector3.new(0, 0.88, -0.18))
		session:AttachMotor("HeadJoint", neck, head, Vector3.new(0, 1.08, -0.24))
		session:AttachMotor("WingLJoint", torso, wingL, Vector3.new(-0.38, 0.72, -0.02))
		session:AttachMotor("WingRJoint", torso, wingR, Vector3.new(0.38, 0.72, -0.02))
		session:AttachMotor("LegFLJoint", torso, legFL, Vector3.new(-0.18, 0.36, -0.02))
		session:AttachMotor("LegFRJoint", torso, legFR, Vector3.new(0.18, 0.36, -0.02))
		session:AttachMotor("Tail1Joint", torso, tail1, Vector3.new(0, 0.62, 0.42))
	end

	return session
end

return PyroToucan
