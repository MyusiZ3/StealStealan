--!strict
-- MarshDuck.luau (Mangrove Swamp #13 — Common)
-- WingedAvian Mallard Duck with glossy emerald head, water-feather crest, and golden bill.

local VoxelPetsRoot = game:GetService("ReplicatedStorage").Modules.VoxelPets
local RigCore = require(VoxelPetsRoot.RigCore)

type VoxelSpec = RigCore.VoxelSpec

local C_EMERALD = Color3.fromRGB(48, 156, 92)
local C_BODY = Color3.fromRGB(148, 118, 92)
local C_WHITE = Color3.fromRGB(242, 244, 248)
local C_BILL = Color3.fromRGB(238, 178, 58)
local C_DARK = Color3.fromRGB(20, 22, 28)

local MarshDuck = {
	Id = "MarshDuck",
	DisplayName = "Marsh Mallard",
	Archetype = "WingedAvian" :: RigCore.ArchetypeId,
	DefaultScale = 1.02,
	AccentColor = C_EMERALD,
}

function MarshDuck.Build(s: number, ctx: RigCore.MutContext, isStatic: boolean, model: Model): RigCore.RigSession
	local session = RigCore.CreateSession(model, s, ctx, isStatic, Vector3.new(1.06, 0.94, 1.38), C_EMERALD)

	local torso = session:AddBone("Torso", Vector3.new(0, 0.92, 0), {
		{ p = { 0, 0, 0 }, sz = { 0.94, 0.74, 1.26 }, c = C_BODY, tint = "primary" },
		{ p = { 0, 0.08, -0.56 }, sz = { 0.84, 0.62, 0.28 }, c = C_WHITE, tint = "secondary" },
	})

	local neck = session:AddBone("Neck", Vector3.new(0, 1.34, -0.44), {
		{ p = { 0, 0.12, 0 }, sz = { 0.44, 0.46, 0.44 }, c = C_EMERALD, tint = "keep" },
	})

	local head = session:AddBone("Head", Vector3.new(0, 1.74, -0.48), {
		{ p = { 0, 0, 0 }, sz = { 0.64, 0.56, 0.66 }, c = C_EMERALD, tint = "keep" },
		-- Crest
		{ p = { 0, 0.34, 0.14 }, sz = { 0.20, 0.22, 0.34 }, c = C_EMERALD, r = { 24, 0, 0 }, tint = "keep" },
		-- Wide duck bill
		{ p = { 0, -0.10, -0.52 }, sz = { 0.42, 0.18, 0.44 }, c = C_BILL, tint = "keep" },
		-- Eyes
		{ p = { -0.33, 0.08, -0.16 }, sz = { 0.08, 0.16, 0.16 }, c = C_DARK, tint = "keep" },
		{ p = { 0.33, 0.08, -0.16 }, sz = { 0.08, 0.16, 0.16 }, c = C_DARK, tint = "keep" },
	})

	local wingL = session:AddBone("WingL", Vector3.new(-0.52, 1.04, 0.04), {
		{ p = { -0.26, -0.06, 0.06 }, sz = { 0.56, 0.18, 0.72 }, c = C_BODY, r = { 0, 0, 14 }, tint = "primary" },
	})
	local wingTipL = session:AddBone("WingTipL", Vector3.new(-0.98, 0.92, 0.10), {
		{ p = { -0.22, -0.02, 0.08 }, sz = { 0.46, 0.12, 0.52 }, c = C_WHITE, tint = "secondary" },
	})
	local wingR = session:AddBone("WingR", Vector3.new(0.52, 1.04, 0.04), {
		{ p = { 0.26, -0.06, 0.06 }, sz = { 0.56, 0.18, 0.72 }, c = C_BODY, r = { 0, 0, -14 }, tint = "primary" },
	})
	local wingTipR = session:AddBone("WingTipR", Vector3.new(0.98, 0.92, 0.10), {
		{ p = { 0.22, -0.02, 0.08 }, sz = { 0.46, 0.12, 0.52 }, c = C_WHITE, tint = "secondary" },
	})

	local function webbedLeg(): { VoxelSpec }
		return {
			{ p = { 0, 0.08, 0 }, sz = { 0.16, 0.38, 0.16 }, c = C_BILL, tint = "keep" },
			{ p = { 0, -0.18, -0.08 }, sz = { 0.32, 0.18, 0.38 }, c = C_BILL, tint = "keep" },
		}
	end
	local legBL = session:AddBone("LegBL", Vector3.new(-0.24, 0.27, 0.06), webbedLeg())
	local legBR = session:AddBone("LegBR", Vector3.new(0.24, 0.27, 0.06), webbedLeg())

	local tail1 = session:AddBone("Tail1", Vector3.new(0, 1.00, 0.68), {
		{ p = { 0, 0.08, 0.18 }, sz = { 0.44, 0.22, 0.40 }, c = C_BODY, r = { 26, 0, 0 }, tint = "primary" },
	})

	if not isStatic then
		session:AttachMotor("RootJoint", session.Root, torso, Vector3.new(0, 0.92, 0))
		session:AttachMotor("NeckJoint", torso, neck, Vector3.new(0, 1.24, -0.40))
		session:AttachMotor("HeadJoint", neck, head, Vector3.new(0, 1.54, -0.46))
		session:AttachMotor("WingLJoint", torso, wingL, Vector3.new(-0.46, 1.04, 0.04))
		session:AttachMotor("WingTipLJoint", wingL, wingTipL, Vector3.new(-0.92, 0.94, 0.10))
		session:AttachMotor("WingRJoint", torso, wingR, Vector3.new(0.46, 1.04, 0.04))
		session:AttachMotor("WingTipRJoint", wingR, wingTipR, Vector3.new(0.92, 0.94, 0.10))
		session:AttachMotor("LegBLJoint", torso, legBL, Vector3.new(-0.24, 0.56, 0.06))
		session:AttachMotor("LegBRJoint", torso, legBR, Vector3.new(0.24, 0.56, 0.06))
		session:AttachMotor("Tail1Joint", torso, tail1, Vector3.new(0, 0.98, 0.60))
	end

	return session
end

return MarshDuck
