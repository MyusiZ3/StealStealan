--!strict
-- SylvanSpiritWolf.luau (Pine Woods #10 — Legendary)
-- Zone 1 Boss Pet: Ethereal Sylvan Spirit Wolf with glowing mint-cyan flame mane, forehead rune, and spirit tail.

local VoxelPetsRoot = game:GetService("ReplicatedStorage").Modules.VoxelPets
local RigCore = require(VoxelPetsRoot.RigCore)
local VFXPresets = require(VoxelPetsRoot.VFXPresets)

type VoxelSpec = RigCore.VoxelSpec

local C_MINT = Color3.fromRGB(92, 238, 168)
local C_WHITE = Color3.fromRGB(234, 255, 248)
local C_CYAN = Color3.fromRGB(0, 255, 212)
local C_TEAL = Color3.fromRGB(36, 154, 126)

local SylvanSpiritWolf = {
	Id = "SylvanSpiritWolf",
	DisplayName = "Sylvan Spirit Wolf",
	Archetype = "QuadrupedFeline" :: RigCore.ArchetypeId,
	DefaultScale = 1.42,
	AccentColor = C_CYAN,
}

function SylvanSpiritWolf.Build(s: number, ctx: RigCore.MutContext, isStatic: boolean, model: Model): RigCore.RigSession
	local session = RigCore.CreateSession(model, s, ctx, isStatic, Vector3.new(1.36, 1.14, 1.94), C_MINT)

	local torso = session:AddBone("Torso", Vector3.new(0, 1.14, 0), {
		{ p = { 0, 0, 0 }, sz = { 1.24, 0.96, 1.88 }, c = C_WHITE, tint = "primary" },
		{ p = { 0, 0.42, 0 }, sz = { 0.88, 0.24, 1.66 }, c = C_MINT, tint = "secondary" },
		{ p = { 0, 0.14, -0.82 }, sz = { 1.38, 0.96, 0.66 }, c = C_MINT, tint = "secondary" },
		-- Spirit flame dorsal crest
		{ p = { 0, 0.66, -0.52 }, sz = { 0.22, 0.42, 0.42 }, c = C_CYAN, m = Enum.Material.Neon, r = { -22, 0, 0 }, tint = "keep" },
		{ p = { 0, 0.60, 0.02 }, sz = { 0.18, 0.34, 0.38 }, c = C_CYAN, m = Enum.Material.Neon, r = { -22, 0, 0 }, tint = "keep" },
		{ p = { 0, 0.56, 0.52 }, sz = { 0.16, 0.28, 0.34 }, c = C_CYAN, m = Enum.Material.Neon, r = { -22, 0, 0 }, tint = "keep" },
		-- Flank spirit stripes
		{ p = { -0.63, 0.08, 0.18 }, sz = { 0.08, 0.18, 0.62 }, c = C_CYAN, m = Enum.Material.Neon, tint = "keep" },
		{ p = { 0.63, 0.08, 0.18 }, sz = { 0.08, 0.18, 0.62 }, c = C_CYAN, m = Enum.Material.Neon, tint = "keep" },
	})

	local neck = session:AddBone("Neck", Vector3.new(0, 1.62, -0.86), {
		{ p = { 0, 0.18, 0 }, sz = { 0.74, 0.68, 0.68 }, c = C_MINT, tint = "secondary" },
		{ p = { 0, 0.14, -0.26 }, sz = { 0.62, 0.58, 0.24 }, c = C_WHITE, tint = "primary" },
	})

	local head = session:AddBone("Head", Vector3.new(0, 2.26, -1.12), {
		{ p = { 0, 0.04, 0 }, sz = { 1.04, 0.84, 0.96 }, c = C_WHITE, tint = "primary" },
		{ p = { -0.54, -0.14, -0.06 }, sz = { 0.22, 0.34, 0.48 }, c = C_MINT, tint = "secondary" },
		{ p = { 0.54, -0.14, -0.06 }, sz = { 0.22, 0.34, 0.48 }, c = C_MINT, tint = "secondary" },
		{ p = { 0, -0.14, -0.58 }, sz = { 0.50, 0.32, 0.46 }, c = C_WHITE, tint = "primary" },
		{ p = { 0, -0.02, -0.80 }, sz = { 0.18, 0.14, 0.12 }, c = C_TEAL, tint = "keep" },
		-- Forehead glowing spirit rune
		{ p = { 0, 0.26, -0.49 }, sz = { 0.16, 0.26, 0.08 }, c = C_CYAN, m = Enum.Material.Neon, tint = "keep" },
		-- Eyes
		{ p = { -0.53, 0.10, -0.26 }, sz = { 0.08, 0.22, 0.24 }, c = C_CYAN, m = Enum.Material.Neon, tint = "keep" },
		{ p = { 0.53, 0.10, -0.26 }, sz = { 0.08, 0.22, 0.24 }, c = C_CYAN, m = Enum.Material.Neon, tint = "keep" },
	})

	local earL = session:AddBone("EarL", Vector3.new(-0.36, 2.74, -0.96), {
		{ p = { 0, 0.20, 0 }, sz = { 0.26, 0.48, 0.22 }, c = C_WHITE, r = { -8, 0, 12 }, tint = "primary" },
		{ p = { 0, 0.42, 0 }, sz = { 0.14, 0.20, 0.14 }, c = C_CYAN, m = Enum.Material.Neon, r = { -8, 0, 12 }, tint = "keep" },
	})
	local earR = session:AddBone("EarR", Vector3.new(0.36, 2.74, -0.96), {
		{ p = { 0, 0.20, 0 }, sz = { 0.26, 0.48, 0.22 }, c = C_WHITE, r = { -8, 0, -12 }, tint = "primary" },
		{ p = { 0, 0.42, 0 }, sz = { 0.14, 0.20, 0.14 }, c = C_CYAN, m = Enum.Material.Neon, r = { -8, 0, -12 }, tint = "keep" },
	})

	local function wolfLeg(): { VoxelSpec }
		return {
			{ p = { 0, 0.14, 0 }, sz = { 0.34, 0.58, 0.34 }, c = C_WHITE, tint = "primary" },
			{ p = { 0, -0.18, -0.02 }, sz = { 0.38, 0.18, 0.44 }, c = C_MINT, tint = "secondary" },
			{ p = { 0, -0.16, -0.24 }, sz = { 0.24, 0.12, 0.10 }, c = C_CYAN, m = Enum.Material.Neon, tint = "keep" },
		}
	end

	local legFL = session:AddBone("LegFL", Vector3.new(-0.46, 0.27, -0.66), wolfLeg())
	local legFR = session:AddBone("LegFR", Vector3.new(0.46, 0.27, -0.66), wolfLeg())
	local legBL = session:AddBone("LegBL", Vector3.new(-0.48, 0.27, 0.66), wolfLeg())
	local legBR = session:AddBone("LegBR", Vector3.new(0.48, 0.27, 0.66), wolfLeg())

	-- Ethereal spirit tail
	local tail1 = session:AddBone("Tail1", Vector3.new(0, 1.18, 0.98), {
		{ p = { 0, 0.12, 0.30 }, sz = { 0.44, 0.44, 0.68 }, c = C_MINT, r = { 20, 0, 0 }, tint = "secondary" },
	})
	local tail2 = session:AddBone("Tail2", Vector3.new(0, 1.40, 1.56), {
		{ p = { 0, 0.14, 0.28 }, sz = { 0.54, 0.54, 0.68 }, c = C_WHITE, r = { 28, 0, 0 }, tint = "primary" },
		{ p = { 0, 0.26, 0.58 }, sz = { 0.36, 0.36, 0.42 }, c = C_CYAN, m = Enum.Material.Neon, r = { 28, 0, 0 }, tint = "keep" },
	})

	if not isStatic then
		session:AttachMotor("RootJoint", session.Root, torso, Vector3.new(0, 1.14, 0))
		session:AttachMotor("NeckJoint", torso, neck, Vector3.new(0, 1.50, -0.78))
		session:AttachMotor("HeadJoint", neck, head, Vector3.new(0, 2.04, -1.04))
		session:AttachMotor("EarLJoint", head, earL, Vector3.new(-0.36, 2.64, -0.96))
		session:AttachMotor("EarRJoint", head, earR, Vector3.new(0.36, 2.64, -0.96))
		session:AttachMotor("LegFLJoint", torso, legFL, Vector3.new(-0.46, 0.72, -0.66))
		session:AttachMotor("LegFRJoint", torso, legFR, Vector3.new(0.46, 0.72, -0.66))
		session:AttachMotor("LegBLJoint", torso, legBL, Vector3.new(-0.48, 0.72, 0.66))
		session:AttachMotor("LegBRJoint", torso, legBR, Vector3.new(0.48, 0.72, 0.66))
		session:AttachMotor("Tail1Joint", torso, tail1, Vector3.new(0, 1.16, 0.90))
		session:AttachMotor("Tail2Joint", tail1, tail2, Vector3.new(0, 1.38, 1.48))
		VFXPresets.AttachBodyAura(torso, s, Vector3.new(0, 0.3, 0), "SylvanSpiritAura", { C_CYAN, C_MINT, C_WHITE }, 10, 0.32)
		VFXPresets.AttachTailTrail(tail2, s, Vector3.new(0, 0.25, 0.45), Vector3.new(0, -0.1, 0.45), C_CYAN, C_MINT, 0.45, "SylvanTailTrail")
	end

	return session
end

return SylvanSpiritWolf
