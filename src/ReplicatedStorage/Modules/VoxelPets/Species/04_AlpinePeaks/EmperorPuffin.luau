--!strict
-- EmperorPuffin.luau (Alpine Peaks #35 — Common)
-- Chubby WingedAvian Emperor Puffin with ice-gold multicolor beak and snow-crown crest.

local VoxelPetsRoot = game:GetService("ReplicatedStorage").Modules.VoxelPets
local RigCore = require(VoxelPetsRoot.RigCore)

type VoxelSpec = RigCore.VoxelSpec

local C_NAVY = Color3.fromRGB(42, 48, 62)
local C_SNOW = Color3.fromRGB(245, 248, 252)
local C_BEAK = Color3.fromRGB(255, 184, 54)
local C_CORAL = Color3.fromRGB(244, 108, 62)
local C_ICE = Color3.fromRGB(168, 224, 255)
local C_DARK = Color3.fromRGB(18, 22, 30)

local EmperorPuffin = {
	Id = "EmperorPuffin",
	DisplayName = "Emperor Puffin",
	Archetype = "WingedAvian" :: RigCore.ArchetypeId,
	DefaultScale = 1.0,
	AccentColor = C_BEAK,
}

function EmperorPuffin.Build(s: number, ctx: RigCore.MutContext, isStatic: boolean, model: Model): RigCore.RigSession
	local session = RigCore.CreateSession(model, s, ctx, isStatic, Vector3.new(0.88, 0.96, 1.02), C_NAVY)

	local torso = session:AddBone("Torso", Vector3.new(0, 0.66, 0), {
		{ p = { 0, 0, 0 }, sz = { 0.78, 0.72, 0.82 }, c = C_NAVY, tint = "primary" },
		{ p = { 0, -0.06, -0.14 }, sz = { 0.64, 0.56, 0.62 }, c = C_SNOW, tint = "secondary" },
	})

	local neck = session:AddBone("Neck", Vector3.new(0, 0.98, -0.14), {
		{ p = { 0, 0, 0 }, sz = { 0.52, 0.24, 0.52 }, c = C_NAVY, tint = "primary" },
	})

	local head = session:AddBone("Head", Vector3.new(0, 1.24, -0.18), {
		{ p = { 0, 0, 0 }, sz = { 0.66, 0.54, 0.62 }, c = C_NAVY, tint = "primary" },
		{ p = { 0, -0.02, -0.12 }, sz = { 0.70, 0.36, 0.42 }, c = C_SNOW, tint = "secondary" },
		-- Multicolor ice-gold-coral puffin beak
		{ p = { 0, -0.06, -0.44 }, sz = { 0.24, 0.24, 0.28 }, c = C_BEAK, tint = "keep" },
		{ p = { 0, -0.06, -0.60 }, sz = { 0.18, 0.18, 0.18 }, c = C_CORAL, tint = "keep" },
		-- Snow crown crest
		{ p = { 0, 0.32, 0.04 }, sz = { 0.26, 0.14, 0.26 }, c = C_ICE, tint = "keep" },
		{ p = { -0.36, 0.06, -0.16 }, sz = { 0.08, 0.12, 0.12 }, c = C_DARK, tint = "keep" },
		{ p = { 0.36, 0.06, -0.16 }, sz = { 0.08, 0.12, 0.12 }, c = C_DARK, tint = "keep" },
	})

	local function makeWing(side: number): { VoxelSpec }
		return {
			{ p = { side * 0.10, -0.06, 0.04 }, sz = { 0.14, 0.44, 0.52 }, c = C_NAVY, r = { 0, 0, side * -12 }, tint = "primary" },
		}
	end

	local wingL = session:AddBone("WingL", Vector3.new(-0.42, 0.70, 0), makeWing(-1))
	local wingR = session:AddBone("WingR", Vector3.new(0.42, 0.70, 0), makeWing(1))

	local legFL = session:AddBone("LegFL", Vector3.new(-0.20, 0.20, -0.04), {
		{ p = { 0, 0.06, 0 }, sz = { 0.14, 0.24, 0.14 }, c = C_CORAL, tint = "keep" },
		{ p = { 0, -0.12, -0.08 }, sz = { 0.24, 0.16, 0.30 }, c = C_CORAL, tint = "keep" },
	})
	local legFR = session:AddBone("LegFR", Vector3.new(0.20, 0.20, -0.04), {
		{ p = { 0, 0.06, 0 }, sz = { 0.14, 0.24, 0.14 }, c = C_CORAL, tint = "keep" },
		{ p = { 0, -0.12, -0.08 }, sz = { 0.24, 0.16, 0.30 }, c = C_CORAL, tint = "keep" },
	})

	local tail1 = session:AddBone("Tail1", Vector3.new(0, 0.54, 0.44), {
		{ p = { 0, 0.06, 0.14 }, sz = { 0.34, 0.14, 0.30 }, c = C_NAVY, r = { 22, 0, 0 }, tint = "primary" },
	})

	if not isStatic then
		session:AttachMotor("RootJoint", session.Root, torso, Vector3.new(0, 0.66, 0))
		session:AttachMotor("NeckJoint", torso, neck, Vector3.new(0, 0.90, -0.10))
		session:AttachMotor("HeadJoint", neck, head, Vector3.new(0, 1.12, -0.16))
		session:AttachMotor("WingLJoint", torso, wingL, Vector3.new(-0.40, 0.74, 0))
		session:AttachMotor("WingRJoint", torso, wingR, Vector3.new(0.40, 0.74, 0))
		session:AttachMotor("LegFLJoint", torso, legFL, Vector3.new(-0.20, 0.36, -0.04))
		session:AttachMotor("LegFRJoint", torso, legFR, Vector3.new(0.20, 0.36, -0.04))
		session:AttachMotor("Tail1Joint", torso, tail1, Vector3.new(0, 0.52, 0.40))
	end

	return session
end

return EmperorPuffin
