--!strict
-- AshScorpion.luau (Volcanic Jungle #50 — Common)
-- Ash-stone Ember Scorpion (ArachnidScorpion) with lava-cracked pincers and glowing magma stinger tail.

local VoxelPetsRoot = game:GetService("ReplicatedStorage").Modules.VoxelPets
local RigCore = require(VoxelPetsRoot.RigCore)

type VoxelSpec = RigCore.VoxelSpec

local C_ASH = Color3.fromRGB(64, 52, 58)
local C_LAVA = Color3.fromRGB(255, 114, 34)
local C_EMBER = Color3.fromRGB(255, 232, 84)

local AshScorpion = {
	Id = "AshScorpion",
	DisplayName = "Ash Ember Scorpion",
	Archetype = "ArachnidScorpion" :: RigCore.ArchetypeId,
	DefaultScale = 1.04,
	AccentColor = C_LAVA,
}

function AshScorpion.Build(s: number, ctx: RigCore.MutContext, isStatic: boolean, model: Model): RigCore.RigSession
	local session = RigCore.CreateSession(model, s, ctx, isStatic, Vector3.new(1.42, 0.88, 1.72), C_ASH)

	local torso = session:AddBone("Torso", Vector3.new(0, 0.66, 0), {
		{ p = { 0, 0.04, 0 }, sz = { 1.18, 0.52, 1.48 }, c = C_ASH, tint = "primary" },
		{ p = { 0, 0.32, -0.10 }, sz = { 0.88, 0.14, 1.12 }, c = C_LAVA, m = Enum.Material.Neon, tint = "secondary" },
	})

	local head = session:AddBone("Head", Vector3.new(0, 0.68, -0.78), {
		{ p = { 0, 0, -0.12 }, sz = { 0.72, 0.38, 0.48 }, c = C_ASH, tint = "primary" },
		{ p = { -0.24, 0.08, -0.34 }, sz = { 0.12, 0.12, 0.14 }, c = C_EMBER, m = Enum.Material.Neon, tint = "keep" },
		{ p = { 0.24, 0.08, -0.34 }, sz = { 0.12, 0.12, 0.14 }, c = C_EMBER, m = Enum.Material.Neon, tint = "keep" },
	})

	local function makePincerArm(side: number): { VoxelSpec }
		return {
			{ p = { side * 0.20, -0.02, -0.24 }, sz = { 0.30, 0.26, 0.58 }, c = C_ASH, r = { 6, side * -18, 0 }, tint = "primary" },
			{ p = { side * 0.32, 0.02, -0.66 }, sz = { 0.42, 0.34, 0.62 }, c = C_LAVA, r = { 4, side * 12, 0 }, tint = "secondary" },
		}
	end
	local function makePincerTip(side: number): { VoxelSpec }
		return {
			{ p = { side * 0.06, 0, -0.24 }, sz = { 0.18, 0.20, 0.48 }, c = C_ASH, r = { 0, side * 22, 0 }, tint = "primary" },
		}
	end
	local function makeLegPair(side: number): { VoxelSpec }
		local out: { VoxelSpec } = {}
		for _, zOff in ipairs({ -0.20, 0.20 }) do
			table.insert(out, { p = { side * 0.26, 0.10, zOff }, sz = { 0.48, 0.18, 0.18 }, c = C_ASH, r = { 0, 0, side * 20 }, tint = "primary" })
			table.insert(out, { p = { side * 0.56, -0.14, zOff }, sz = { 0.18, 0.44, 0.18 }, c = C_ASH, r = { 0, 0, side * -14 }, tint = "primary" })
			table.insert(out, { p = { side * 0.64, -0.40, zOff }, sz = { 0.16, 0.16, 0.16 }, c = C_LAVA, m = Enum.Material.Neon, tint = "secondary" })
		end
		return out
	end

	local wingL = session:AddBone("WingL", Vector3.new(-0.48, 0.66, -0.64), makePincerArm(-1))
	local wingTipL = session:AddBone("WingTipL", Vector3.new(-0.88, 0.68, -1.52), makePincerTip(-1))
	local wingR = session:AddBone("WingR", Vector3.new(0.48, 0.66, -0.64), makePincerArm(1))
	local wingTipR = session:AddBone("WingTipR", Vector3.new(0.88, 0.68, -1.52), makePincerTip(1))

	local legFL = session:AddBone("LegFL", Vector3.new(-0.50, 0.48, -0.30), makeLegPair(-1))
	local legFR = session:AddBone("LegFR", Vector3.new(0.50, 0.48, -0.30), makeLegPair(1))
	local legBL = session:AddBone("LegBL", Vector3.new(-0.50, 0.48, 0.34), makeLegPair(-1))
	local legBR = session:AddBone("LegBR", Vector3.new(0.50, 0.48, 0.34), makeLegPair(1))

	local tail1 = session:AddBone("Tail1", Vector3.new(0, 0.80, 0.68), {
		{ p = { 0, 0.22, 0.20 }, sz = { 0.44, 0.48, 0.46 }, c = C_ASH, r = { 26, 0, 0 }, tint = "primary" },
	})
	local tail2 = session:AddBone("Tail2", Vector3.new(0, 1.44, 0.96), {
		{ p = { 0, 0.28, -0.06 }, sz = { 0.36, 0.58, 0.36 }, c = C_LAVA, r = { -22, 0, 0 }, tint = "secondary" },
	})
	local tail3 = session:AddBone("Tail3", Vector3.new(0, 1.98, 0.72), {
		{ p = { 0, 0.14, -0.30 }, sz = { 0.32, 0.32, 0.56 }, c = C_EMBER, m = Enum.Material.Neon, r = { 16, 0, 0 }, tint = "keep" },
	})

	if not isStatic then
		session:AttachMotor("RootJoint", session.Root, torso, Vector3.new(0, 0.66, 0))
		session:AttachMotor("HeadJoint", torso, head, Vector3.new(0, 0.68, -0.72))
		session:AttachMotor("WingLJoint", torso, wingL, Vector3.new(-0.44, 0.66, -0.60))
		session:AttachMotor("WingTipLJoint", wingL, wingTipL, Vector3.new(-0.84, 0.68, -1.46))
		session:AttachMotor("WingRJoint", torso, wingR, Vector3.new(0.44, 0.66, -0.60))
		session:AttachMotor("WingTipRJoint", wingR, wingTipR, Vector3.new(0.84, 0.68, -1.46))
		session:AttachMotor("LegFLJoint", torso, legFL, Vector3.new(-0.50, 0.58, -0.30))
		session:AttachMotor("LegFRJoint", torso, legFR, Vector3.new(0.50, 0.58, -0.30))
		session:AttachMotor("LegBLJoint", torso, legBL, Vector3.new(-0.50, 0.58, 0.34))
		session:AttachMotor("LegBRJoint", torso, legBR, Vector3.new(0.50, 0.58, 0.34))
		session:AttachMotor("Tail1Joint", torso, tail1, Vector3.new(0, 0.80, 0.64))
		session:AttachMotor("Tail2Joint", tail1, tail2, Vector3.new(0, 1.40, 0.92))
		session:AttachMotor("Tail3Joint", tail2, tail3, Vector3.new(0, 1.94, 0.74))
	end

	return session
end

return AshScorpion
