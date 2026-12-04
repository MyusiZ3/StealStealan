--!strict
-- SnowyOwl.luau (Alpine Peaks #41 — Uncommon)
-- Blizzard Snowy Owl (WingedAvian) with ice-silver wings and glowing golden eyes.

local VoxelPetsRoot = game:GetService("ReplicatedStorage").Modules.VoxelPets
local RigCore = require(VoxelPetsRoot.RigCore)

type VoxelSpec = RigCore.VoxelSpec

local C_WHITE = Color3.fromRGB(248, 252, 255)
local C_SILVER = Color3.fromRGB(154, 182, 212)
local C_GOLD = Color3.fromRGB(255, 216, 48)
local C_DARK = Color3.fromRGB(22, 26, 34)

local SnowyOwl = {
	Id = "SnowyOwl",
	DisplayName = "Blizzard Snowy Owl",
	Archetype = "WingedAvian" :: RigCore.ArchetypeId,
	DefaultScale = 1.04,
	AccentColor = C_GOLD,
}

function SnowyOwl.Build(s: number, ctx: RigCore.MutContext, isStatic: boolean, model: Model): RigCore.RigSession
	local session = RigCore.CreateSession(model, s, ctx, isStatic, Vector3.new(1.06, 1.02, 1.08), C_WHITE)

	local torso = session:AddBone("Torso", Vector3.new(0, 0.68, 0), {
		{ p = { 0, 0, 0 }, sz = { 0.80, 0.72, 0.84 }, c = C_WHITE, tint = "primary" },
		{ p = { 0, -0.06, -0.14 }, sz = { 0.66, 0.56, 0.64 }, c = C_SILVER, tint = "secondary" },
	})

	local neck = session:AddBone("Neck", Vector3.new(0, 1.02, -0.10), {
		{ p = { 0, 0, 0 }, sz = { 0.56, 0.24, 0.56 }, c = C_WHITE, tint = "primary" },
	})

	local head = session:AddBone("Head", Vector3.new(0, 1.28, -0.14), {
		{ p = { 0, 0, 0 }, sz = { 0.74, 0.56, 0.66 }, c = C_WHITE, tint = "primary" },
		{ p = { -0.20, 0.08, -0.34 }, sz = { 0.22, 0.22, 0.08 }, c = C_GOLD, m = Enum.Material.Neon, tint = "keep" },
		{ p = { 0.20, 0.08, -0.34 }, sz = { 0.22, 0.22, 0.08 }, c = C_GOLD, m = Enum.Material.Neon, tint = "keep" },
		{ p = { -0.20, 0.08, -0.37 }, sz = { 0.10, 0.12, 0.06 }, c = C_DARK, tint = "keep" },
		{ p = { 0.20, 0.08, -0.37 }, sz = { 0.10, 0.12, 0.06 }, c = C_DARK, tint = "keep" },
		{ p = { 0, -0.06, -0.38 }, sz = { 0.14, 0.16, 0.16 }, c = C_DARK, tint = "keep" },
	})

	local function makeWing(side: number): { VoxelSpec }
		return {
			{ p = { side * 0.16, -0.04, 0.06 }, sz = { 0.20, 0.46, 0.66 }, c = C_WHITE, r = { -8, 0, side * -14 }, tint = "primary" },
			{ p = { side * 0.22, -0.08, 0.14 }, sz = { 0.12, 0.34, 0.48 }, c = C_SILVER, r = { -8, 0, side * -14 }, tint = "secondary" },
		}
	end

	local wingL = session:AddBone("WingL", Vector3.new(-0.44, 0.74, 0), makeWing(-1))
	local wingR = session:AddBone("WingR", Vector3.new(0.44, 0.74, 0), makeWing(1))

	local legFL = session:AddBone("LegFL", Vector3.new(-0.20, 0.20, -0.04), {
		{ p = { 0, 0.06, 0 }, sz = { 0.16, 0.24, 0.16 }, c = C_WHITE, tint = "primary" },
		{ p = { 0, -0.12, -0.06 }, sz = { 0.22, 0.16, 0.28 }, c = C_GOLD, tint = "keep" },
	})
	local legFR = session:AddBone("LegFR", Vector3.new(0.20, 0.20, -0.04), {
		{ p = { 0, 0.06, 0 }, sz = { 0.16, 0.24, 0.16 }, c = C_WHITE, tint = "primary" },
		{ p = { 0, -0.12, -0.06 }, sz = { 0.22, 0.16, 0.28 }, c = C_GOLD, tint = "keep" },
	})

	local tail1 = session:AddBone("Tail1", Vector3.new(0, 0.54, 0.44), {
		{ p = { 0, 0.06, 0.16 }, sz = { 0.44, 0.14, 0.36 }, c = C_SILVER, r = { 22, 0, 0 }, tint = "secondary" },
	})

	if not isStatic then
		session:AttachMotor("RootJoint", session.Root, torso, Vector3.new(0, 0.68, 0))
		session:AttachMotor("NeckJoint", torso, neck, Vector3.new(0, 0.94, -0.08))
		session:AttachMotor("HeadJoint", neck, head, Vector3.new(0, 1.16, -0.12))
		session:AttachMotor("WingLJoint", torso, wingL, Vector3.new(-0.42, 0.76, 0))
		session:AttachMotor("WingRJoint", torso, wingR, Vector3.new(0.42, 0.76, 0))
		session:AttachMotor("LegFLJoint", torso, legFL, Vector3.new(-0.20, 0.36, -0.04))
		session:AttachMotor("LegFRJoint", torso, legFR, Vector3.new(0.20, 0.36, -0.04))
		session:AttachMotor("Tail1Joint", torso, tail1, Vector3.new(0, 0.52, 0.40))
	end

	return session
end

return SnowyOwl
