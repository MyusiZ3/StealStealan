--!strict
-- MangroveCrab.luau (Mangrove Swamp #17 — Uncommon)
-- Coral-red armored King Mangrove Crab with golden shell crown, eye stalks,
-- giant snapping pincers (WingL/R + WingTipL/R), and 8 splayed crab legs.

local VoxelPetsRoot = game:GetService("ReplicatedStorage").Modules.VoxelPets
local RigCore = require(VoxelPetsRoot.RigCore)

type VoxelSpec = RigCore.VoxelSpec

local C_SHELL = Color3.fromRGB(224, 88, 56)
local C_SHELL_DARK = Color3.fromRGB(168, 52, 36)
local C_BELLY = Color3.fromRGB(248, 192, 112)
local C_MOSS = Color3.fromRGB(78, 136, 64)
local C_GOLD = Color3.fromRGB(255, 208, 72)
local C_DARK = Color3.fromRGB(20, 20, 20)

local MangroveCrab = {
	Id = "MangroveCrab",
	DisplayName = "King Mangrove Crab",
	Archetype = "ArachnidScorpion" :: RigCore.ArchetypeId,
	DefaultScale = 1.12,
	AccentColor = C_SHELL,
}

function MangroveCrab.Build(s: number, ctx: RigCore.MutContext, isStatic: boolean, model: Model): RigCore.RigSession
	local session = RigCore.CreateSession(model, s, ctx, isStatic, Vector3.new(1.64, 0.86, 1.48), C_SHELL)

	local torso = session:AddBone("Torso", Vector3.new(0, 0.68, 0), {
		{ p = { 0, 0.04, 0 }, sz = { 1.48, 0.56, 1.24 }, c = C_SHELL, tint = "primary" },
		{ p = { 0, -0.20, 0.02 }, sz = { 1.28, 0.20, 1.06 }, c = C_BELLY, tint = "secondary" },
		{ p = { 0, 0.34, 0.08 }, sz = { 1.16, 0.16, 0.96 }, c = C_SHELL_DARK, tint = "primary" },
		-- Mangrove moss & tiny golden king crown on carapace
		{ p = { -0.28, 0.44, 0.18 }, sz = { 0.46, 0.10, 0.48 }, c = C_MOSS, tint = "keep" },
		{ p = { 0, 0.50, -0.14 }, sz = { 0.44, 0.16, 0.36 }, c = C_GOLD, tint = "keep" },
		{ p = { -0.16, 0.62, -0.14 }, sz = { 0.10, 0.14, 0.10 }, c = C_GOLD, tint = "keep" },
		{ p = { 0.16, 0.62, -0.14 }, sz = { 0.10, 0.14, 0.10 }, c = C_GOLD, tint = "keep" },
	})

	local head = session:AddBone("Head", Vector3.new(0, 0.72, -0.68), {
		{ p = { 0, -0.04, -0.08 }, sz = { 0.86, 0.38, 0.44 }, c = C_SHELL, tint = "primary" },
		{ p = { 0, -0.16, -0.28 }, sz = { 0.52, 0.18, 0.14 }, c = C_BELLY, tint = "secondary" },
		-- Eye stalks
		{ p = { -0.26, 0.24, -0.16 }, sz = { 0.14, 0.24, 0.14 }, c = C_SHELL_DARK, tint = "primary" },
		{ p = { 0.26, 0.24, -0.16 }, sz = { 0.14, 0.24, 0.14 }, c = C_SHELL_DARK, tint = "primary" },
		{ p = { -0.26, 0.38, -0.19 }, sz = { 0.18, 0.16, 0.18 }, c = C_DARK, tint = "keep" },
		{ p = { 0.26, 0.38, -0.19 }, sz = { 0.18, 0.16, 0.18 }, c = C_DARK, tint = "keep" },
	})

	local function makePincerArm(side: number): { VoxelSpec }
		return {
			{ p = { side * 0.22, -0.02, -0.24 }, sz = { 0.34, 0.28, 0.56 }, c = C_SHELL_DARK, r = { 6, side * -18, 0 }, tint = "primary" },
			{ p = { side * 0.34, 0.04, -0.66 }, sz = { 0.48, 0.40, 0.64 }, c = C_SHELL, r = { 4, side * 12, 0 }, tint = "primary" },
			{ p = { side * 0.18, -0.02, -1.08 }, sz = { 0.18, 0.22, 0.44 }, c = C_BELLY, r = { 0, side * 20, 0 }, tint = "secondary" },
		}
	end

	local function makePincerTip(side: number): { VoxelSpec }
		return {
			{ p = { side * 0.06, 0, -0.24 }, sz = { 0.20, 0.24, 0.52 }, c = C_SHELL, r = { 0, side * 22, 0 }, tint = "primary" },
			{ p = { side * 0.04, -0.02, -0.44 }, sz = { 0.14, 0.14, 0.20 }, c = C_BELLY, r = { 0, side * 22, 0 }, tint = "secondary" },
		}
	end

	local function makeCrabLegPair(side: number): { VoxelSpec }
		local out: { VoxelSpec } = {}
		for _, zOff in ipairs({ -0.20, 0.20 }) do
			table.insert(out, { p = { side * 0.28, 0.10, zOff }, sz = { 0.52, 0.18, 0.18 }, c = C_SHELL, r = { 0, 0, side * 20 }, tint = "primary" })
			table.insert(out, { p = { side * 0.60, -0.14, zOff }, sz = { 0.18, 0.44, 0.18 }, c = C_SHELL_DARK, r = { 0, 0, side * -14 }, tint = "primary" })
			table.insert(out, { p = { side * 0.68, -0.40, zOff }, sz = { 0.16, 0.16, 0.16 }, c = C_BELLY, tint = "secondary" })
		end
		return out
	end

	local wingL = session:AddBone("WingL", Vector3.new(-0.56, 0.66, -0.58), makePincerArm(-1))
	local wingTipL = session:AddBone("WingTipL", Vector3.new(-0.98, 0.68, -1.48), makePincerTip(-1))
	local wingR = session:AddBone("WingR", Vector3.new(0.56, 0.66, -0.58), makePincerArm(1))
	local wingTipR = session:AddBone("WingTipR", Vector3.new(0.98, 0.68, -1.48), makePincerTip(1))

	local legFL = session:AddBone("LegFL", Vector3.new(-0.58, 0.48, -0.26), makeCrabLegPair(-1))
	local legFR = session:AddBone("LegFR", Vector3.new(0.58, 0.48, -0.26), makeCrabLegPair(1))
	local legBL = session:AddBone("LegBL", Vector3.new(-0.58, 0.48, 0.34), makeCrabLegPair(-1))
	local legBR = session:AddBone("LegBR", Vector3.new(0.58, 0.48, 0.34), makeCrabLegPair(1))

	if not isStatic then
		session:AttachMotor("RootJoint", session.Root, torso, Vector3.new(0, 0.68, 0))
		session:AttachMotor("HeadJoint", torso, head, Vector3.new(0, 0.70, -0.60))
		session:AttachMotor("WingLJoint", torso, wingL, Vector3.new(-0.52, 0.66, -0.54))
		session:AttachMotor("WingTipLJoint", wingL, wingTipL, Vector3.new(-0.94, 0.68, -1.42))
		session:AttachMotor("WingRJoint", torso, wingR, Vector3.new(0.52, 0.66, -0.54))
		session:AttachMotor("WingTipRJoint", wingR, wingTipR, Vector3.new(0.94, 0.68, -1.42))
		session:AttachMotor("LegFLJoint", torso, legFL, Vector3.new(-0.58, 0.58, -0.26))
		session:AttachMotor("LegFRJoint", torso, legFR, Vector3.new(0.58, 0.58, -0.26))
		session:AttachMotor("LegBLJoint", torso, legBL, Vector3.new(-0.58, 0.58, 0.34))
		session:AttachMotor("LegBRJoint", torso, legBR, Vector3.new(0.58, 0.58, 0.34))
	end

	return session
end

return MangroveCrab
