--!strict
-- PinkFlamingo.luau (Mangrove Swamp #15 — Uncommon)
-- Graceful WingedAvian Flamingo with curved S-neck, coral-gold gradient wings, and pink crystal crown.

local VoxelPetsRoot = game:GetService("ReplicatedStorage").Modules.VoxelPets
local RigCore = require(VoxelPetsRoot.RigCore)

type VoxelSpec = RigCore.VoxelSpec

local C_PINK = Color3.fromRGB(255, 126, 178)
local C_CORAL = Color3.fromRGB(255, 186, 208)
local C_GOLD = Color3.fromRGB(255, 214, 98)
local C_DARK = Color3.fromRGB(28, 24, 32)

local PinkFlamingo = {
	Id = "PinkFlamingo",
	DisplayName = "Pink Flamingo",
	Archetype = "WingedAvian" :: RigCore.ArchetypeId,
	DefaultScale = 1.16,
	AccentColor = C_PINK,
}

function PinkFlamingo.Build(s: number, ctx: RigCore.MutContext, isStatic: boolean, model: Model): RigCore.RigSession
	local session = RigCore.CreateSession(model, s, ctx, isStatic, Vector3.new(0.96, 1.18, 1.24), C_PINK)

	local torso = session:AddBone("Torso", Vector3.new(0, 1.32, 0), {
		{ p = { 0, 0, 0 }, sz = { 0.86, 0.68, 1.14 }, c = C_PINK, tint = "primary" },
		{ p = { 0, -0.20, 0 }, sz = { 0.68, 0.24, 0.94 }, c = C_CORAL, tint = "secondary" },
	})

	local neck = session:AddBone("Neck", Vector3.new(0, 1.90, -0.44), {
		{ p = { 0, 0.20, 0 }, sz = { 0.28, 0.86, 0.28 }, c = C_PINK, r = { 14, 0, 0 }, tint = "primary" },
	})

	local head = session:AddBone("Head", Vector3.new(0, 2.48, -0.58), {
		{ p = { 0, 0, 0 }, sz = { 0.48, 0.44, 0.56 }, c = C_PINK, tint = "primary" },
		{ p = { 0, 0.30, 0 }, sz = { 0.20, 0.24, 0.20 }, c = C_GOLD, m = Enum.Material.Neon, tint = "keep" },
		-- Hooked flamingo beak
		{ p = { 0, -0.06, -0.42 }, sz = { 0.22, 0.16, 0.34 }, c = C_CORAL, tint = "secondary" },
		{ p = { 0, -0.18, -0.54 }, sz = { 0.18, 0.20, 0.14 }, c = C_DARK, tint = "keep" },
		{ p = { -0.25, 0.06, -0.16 }, sz = { 0.08, 0.14, 0.14 }, c = C_DARK, tint = "keep" },
		{ p = { 0.25, 0.06, -0.16 }, sz = { 0.08, 0.14, 0.14 }, c = C_DARK, tint = "keep" },
	})

	local wingL = session:AddBone("WingL", Vector3.new(-0.48, 1.44, 0.04), {
		{ p = { -0.32, -0.06, 0.06 }, sz = { 0.68, 0.18, 0.72 }, c = C_CORAL, r = { 0, 0, 14 }, tint = "secondary" },
	})
	local wingTipL = session:AddBone("WingTipL", Vector3.new(-1.08, 1.32, 0.08), {
		{ p = { -0.26, -0.02, 0.08 }, sz = { 0.54, 0.12, 0.52 }, c = C_GOLD, tint = "keep" },
	})
	local wingR = session:AddBone("WingR", Vector3.new(0.48, 1.44, 0.04), {
		{ p = { 0.32, -0.06, 0.06 }, sz = { 0.68, 0.18, 0.72 }, c = C_CORAL, r = { 0, 0, -14 }, tint = "secondary" },
	})
	local wingTipR = session:AddBone("WingTipR", Vector3.new(1.08, 1.32, 0.08), {
		{ p = { 0.26, -0.02, 0.08 }, sz = { 0.54, 0.12, 0.52 }, c = C_GOLD, tint = "keep" },
	})

	local function tallLeg(): { VoxelSpec }
		return {
			{ p = { 0, 0.34, 0 }, sz = { 0.14, 0.88, 0.14 }, c = C_CORAL, tint = "secondary" },
			{ p = { 0, -0.18, -0.06 }, sz = { 0.26, 0.18, 0.32 }, c = C_GOLD, tint = "keep" },
		}
	end
	local legBL = session:AddBone("LegBL", Vector3.new(-0.22, 0.27, 0.04), tallLeg())
	local legBR = session:AddBone("LegBR", Vector3.new(0.22, 0.27, 0.04), tallLeg())

	local tail1 = session:AddBone("Tail1", Vector3.new(0, 1.28, 0.62), {
		{ p = { 0, -0.04, 0.18 }, sz = { 0.42, 0.18, 0.38 }, c = C_CORAL, r = { -18, 0, 0 }, tint = "secondary" },
	})

	if not isStatic then
		session:AttachMotor("RootJoint", session.Root, torso, Vector3.new(0, 1.32, 0))
		session:AttachMotor("NeckJoint", torso, neck, Vector3.new(0, 1.58, -0.42))
		session:AttachMotor("HeadJoint", neck, head, Vector3.new(0, 2.28, -0.52))
		session:AttachMotor("WingLJoint", torso, wingL, Vector3.new(-0.42, 1.44, 0.04))
		session:AttachMotor("WingTipLJoint", wingL, wingTipL, Vector3.new(-1.02, 1.34, 0.08))
		session:AttachMotor("WingRJoint", torso, wingR, Vector3.new(0.42, 1.44, 0.04))
		session:AttachMotor("WingTipRJoint", wingR, wingTipR, Vector3.new(1.02, 1.34, 0.08))
		session:AttachMotor("LegBLJoint", torso, legBL, Vector3.new(-0.22, 0.98, 0.04))
		session:AttachMotor("LegBRJoint", torso, legBR, Vector3.new(0.22, 0.98, 0.04))
		session:AttachMotor("Tail1Joint", torso, tail1, Vector3.new(0, 1.28, 0.56))
	end

	return session
end

return PinkFlamingo
