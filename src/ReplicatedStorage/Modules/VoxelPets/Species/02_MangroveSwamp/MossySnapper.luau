--!strict
-- MossySnapper.luau (Mangrove Swamp #18 — Rare)
-- Armored Mossy Snapper Turtle with spiked mossy shell, glowing amber eye ridges,
-- hooked snapping beak, and sturdy clawed swamp legs.

local VoxelPetsRoot = game:GetService("ReplicatedStorage").Modules.VoxelPets
local RigCore = require(VoxelPetsRoot.RigCore)

type VoxelSpec = RigCore.VoxelSpec

local C_MOSS_GREEN = Color3.fromRGB(84, 142, 74)
local C_SHELL_DARK = Color3.fromRGB(62, 92, 54)
local C_BONE = Color3.fromRGB(168, 154, 98)
local C_AMBER = Color3.fromRGB(255, 192, 54)
local C_SKIN = Color3.fromRGB(72, 108, 66)
local C_DARK = Color3.fromRGB(24, 24, 20)

local MossySnapper = {
	Id = "MossySnapper",
	DisplayName = "Mossy Snapper Turtle",
	Archetype = "QuadrupedBeast" :: RigCore.ArchetypeId,
	DefaultScale = 1.15,
	AccentColor = C_MOSS_GREEN,
}

function MossySnapper.Build(s: number, ctx: RigCore.MutContext, isStatic: boolean, model: Model): RigCore.RigSession
	local session = RigCore.CreateSession(model, s, ctx, isStatic, Vector3.new(1.48, 0.92, 1.72), C_MOSS_GREEN)

	local torso = session:AddBone("Torso", Vector3.new(0, 0.72, 0), {
		-- Armored shell dome
		{ p = { 0, 0.12, 0 }, sz = { 1.44, 0.62, 1.54 }, c = C_SHELL_DARK, tint = "primary" },
		{ p = { 0, 0.44, 0.02 }, sz = { 1.14, 0.24, 1.24 }, c = C_MOSS_GREEN, tint = "primary" },
		-- Bone plastron belly
		{ p = { 0, -0.22, -0.02 }, sz = { 1.18, 0.22, 1.32 }, c = C_BONE, tint = "secondary" },
		-- Shell ridge spikes
		{ p = { 0, 0.62, -0.26 }, sz = { 0.22, 0.22, 0.24 }, c = C_BONE, r = { 14, 0, 0 }, tint = "secondary" },
		{ p = { 0, 0.64, 0.10 }, sz = { 0.24, 0.24, 0.26 }, c = C_BONE, r = { 12, 0, 0 }, tint = "secondary" },
		{ p = { 0, 0.58, 0.44 }, sz = { 0.20, 0.20, 0.22 }, c = C_BONE, r = { 18, 0, 0 }, tint = "secondary" },
		{ p = { -0.44, 0.46, 0.08 }, sz = { 0.22, 0.20, 0.42 }, c = C_MOSS_GREEN, tint = "keep" },
		{ p = { 0.44, 0.46, 0.08 }, sz = { 0.22, 0.20, 0.42 }, c = C_MOSS_GREEN, tint = "keep" },
	})

	local neck = session:AddBone("Neck", Vector3.new(0, 0.72, -0.82), {
		{ p = { 0, 0, -0.04 }, sz = { 0.54, 0.44, 0.46 }, c = C_SKIN, tint = "primary" },
		{ p = { 0, -0.14, -0.06 }, sz = { 0.42, 0.18, 0.36 }, c = C_BONE, tint = "secondary" },
	})

	local head = session:AddBone("Head", Vector3.new(0, 0.78, -1.18), {
		{ p = { 0, 0.04, 0 }, sz = { 0.68, 0.48, 0.64 }, c = C_SKIN, tint = "primary" },
		-- Hooked snapping beak
		{ p = { 0, -0.04, -0.38 }, sz = { 0.48, 0.26, 0.32 }, c = C_BONE, tint = "secondary" },
		{ p = { 0, -0.18, -0.46 }, sz = { 0.38, 0.12, 0.14 }, c = C_BONE, tint = "secondary" },
		-- Glowing amber eye ridges
		{ p = { -0.26, 0.24, -0.14 }, sz = { 0.20, 0.12, 0.26 }, c = C_SHELL_DARK, tint = "primary" },
		{ p = { 0.26, 0.24, -0.14 }, sz = { 0.20, 0.12, 0.26 }, c = C_SHELL_DARK, tint = "primary" },
		{ p = { -0.35, 0.10, -0.16 }, sz = { 0.08, 0.14, 0.16 }, c = C_AMBER, m = Enum.Material.Neon, tint = "keep" },
		{ p = { 0.35, 0.10, -0.16 }, sz = { 0.08, 0.14, 0.16 }, c = C_AMBER, m = Enum.Material.Neon, tint = "keep" },
		{ p = { -0.37, 0.10, -0.18 }, sz = { 0.06, 0.08, 0.06 }, c = C_DARK, tint = "keep" },
		{ p = { 0.37, 0.10, -0.18 }, sz = { 0.06, 0.08, 0.06 }, c = C_DARK, tint = "keep" },
	})

	local function makeTurtleLeg(): { VoxelSpec }
		return {
			{ p = { 0, 0.10, 0 }, sz = { 0.34, 0.48, 0.34 }, c = C_SKIN, tint = "primary" },
			{ p = { 0, -0.18, -0.06 }, sz = { 0.38, 0.18, 0.42 }, c = C_BONE, tint = "secondary" },
			{ p = { -0.10, -0.20, -0.28 }, sz = { 0.08, 0.10, 0.12 }, c = C_BONE, tint = "keep" },
			{ p = { 0.10, -0.20, -0.28 }, sz = { 0.08, 0.10, 0.12 }, c = C_BONE, tint = "keep" },
		}
	end

	local legFL = session:AddBone("LegFL", Vector3.new(-0.56, 0.27, -0.52), makeTurtleLeg())
	local legFR = session:AddBone("LegFR", Vector3.new(0.56, 0.27, -0.52), makeTurtleLeg())
	local legBL = session:AddBone("LegBL", Vector3.new(-0.56, 0.27, 0.52), makeTurtleLeg())
	local legBR = session:AddBone("LegBR", Vector3.new(0.56, 0.27, 0.52), makeTurtleLeg())

	local tail1 = session:AddBone("Tail1", Vector3.new(0, 0.58, 0.84), {
		{ p = { 0, 0, 0.22 }, sz = { 0.30, 0.26, 0.52 }, c = C_SKIN, r = { -10, 0, 0 }, tint = "primary" },
		{ p = { 0, 0.16, 0.24 }, sz = { 0.12, 0.16, 0.22 }, c = C_BONE, r = { 16, 0, 0 }, tint = "secondary" },
	})

	if not isStatic then
		session:AttachMotor("RootJoint", session.Root, torso, Vector3.new(0, 0.72, 0))
		session:AttachMotor("NeckJoint", torso, neck, Vector3.new(0, 0.70, -0.74))
		session:AttachMotor("HeadJoint", neck, head, Vector3.new(0, 0.76, -1.02))
		session:AttachMotor("LegFLJoint", torso, legFL, Vector3.new(-0.56, 0.54, -0.52))
		session:AttachMotor("LegFRJoint", torso, legFR, Vector3.new(0.56, 0.54, -0.52))
		session:AttachMotor("LegBLJoint", torso, legBL, Vector3.new(-0.56, 0.54, 0.52))
		session:AttachMotor("LegBRJoint", torso, legBR, Vector3.new(0.56, 0.54, 0.52))
		session:AttachMotor("Tail1Joint", torso, tail1, Vector3.new(0, 0.58, 0.78))
	end

	return session
end

return MossySnapper
