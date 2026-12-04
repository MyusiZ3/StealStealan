--!strict
-- GlacierMammoth.luau (Alpine Peaks #48 — Legendary)
-- Ancient Glacier Woolly Mammoth with massive curved ice tusks, glacier crown, and blizzard aura.

local VoxelPetsRoot = game:GetService("ReplicatedStorage").Modules.VoxelPets
local RigCore = require(VoxelPetsRoot.RigCore)
local VFXPresets = require(VoxelPetsRoot.VFXPresets)

type VoxelSpec = RigCore.VoxelSpec

local C_WOOL = Color3.fromRGB(118, 86, 68)
local C_WOOL_DARK = Color3.fromRGB(78, 56, 44)
local C_ICE = Color3.fromRGB(182, 238, 255)
local C_GLOW = Color3.fromRGB(122, 248, 255)
local C_DARK = Color3.fromRGB(22, 20, 24)

local GlacierMammoth = {
	Id = "GlacierMammoth",
	DisplayName = "Glacier Woolly Mammoth",
	Archetype = "QuadrupedBeast" :: RigCore.ArchetypeId,
	DefaultScale = 1.32,
	AccentColor = C_GLOW,
}

function GlacierMammoth.Build(s: number, ctx: RigCore.MutContext, isStatic: boolean, model: Model): RigCore.RigSession
	local session = RigCore.CreateSession(model, s, ctx, isStatic, Vector3.new(1.68, 1.48, 2.04), C_WOOL)

	local torso = session:AddBone("Torso", Vector3.new(0, 1.00, 0), {
		{ p = { 0, 0, 0 }, sz = { 1.44, 1.04, 1.68 }, c = C_WOOL, tint = "primary" },
		{ p = { 0, -0.34, 0 }, sz = { 1.34, 0.38, 1.56 }, c = C_WOOL_DARK, tint = "secondary" },
		-- Glacier crystal ridge on back
		{ p = { 0, 0.62, -0.22 }, sz = { 0.56, 0.36, 0.88 }, c = C_ICE, m = Enum.Material.Neon, tr = 0.2, tint = "keep" },
	})

	local neck = session:AddBone("Neck", Vector3.new(0, 1.14, -0.88), {
		{ p = { 0, 0, 0 }, sz = { 1.06, 0.84, 0.48 }, c = C_WOOL, tint = "primary" },
	})

	local head = session:AddBone("Head", Vector3.new(0, 1.28, -1.32), {
		{ p = { 0, 0.06, 0 }, sz = { 1.08, 0.94, 0.84 }, c = C_WOOL, tint = "primary" },
		-- Glacier crown crest on top of head
		{ p = { 0, 0.62, -0.06 }, sz = { 0.56, 0.34, 0.48 }, c = C_GLOW, m = Enum.Material.Neon, tr = 0.2, tint = "keep" },
		-- Woolly trunk
		{ p = { 0, -0.08, -0.54 }, sz = { 0.30, 0.46, 0.34 }, c = C_WOOL, r = { 12, 0, 0 }, tint = "primary" },
		{ p = { 0, -0.40, -0.68 }, sz = { 0.26, 0.44, 0.26 }, c = C_WOOL_DARK, r = { -16, 0, 0 }, tint = "secondary" },
		-- Massive curved ice tusks
		{ p = { -0.36, -0.20, -0.54 }, sz = { 0.18, 0.18, 0.72 }, c = C_ICE, m = Enum.Material.Neon, tr = 0.15, r = { -18, 14, 0 }, tint = "keep" },
		{ p = { 0.36, -0.20, -0.54 }, sz = { 0.18, 0.18, 0.72 }, c = C_ICE, m = Enum.Material.Neon, tr = 0.15, r = { -18, -14, 0 }, tint = "keep" },
		{ p = { -0.44, 0.06, -0.96 }, sz = { 0.14, 0.46, 0.16 }, c = C_GLOW, m = Enum.Material.Neon, r = { 28, 0, 0 }, tint = "keep" },
		{ p = { 0.44, 0.06, -0.96 }, sz = { 0.14, 0.46, 0.16 }, c = C_GLOW, m = Enum.Material.Neon, r = { 28, 0, 0 }, tint = "keep" },
		{ p = { -0.55, 0.12, -0.20 }, sz = { 0.08, 0.16, 0.16 }, c = C_GLOW, m = Enum.Material.Neon, tint = "keep" },
		{ p = { 0.55, 0.12, -0.20 }, sz = { 0.08, 0.16, 0.16 }, c = C_GLOW, m = Enum.Material.Neon, tint = "keep" },
	})

	local earL = session:AddBone("EarL", Vector3.new(-0.56, 1.32, -1.16), {
		{ p = { -0.14, 0, 0.04 }, sz = { 0.32, 0.44, 0.14 }, c = C_WOOL_DARK, tint = "secondary" },
	})
	local earR = session:AddBone("EarR", Vector3.new(0.56, 1.32, -1.16), {
		{ p = { 0.14, 0, 0.04 }, sz = { 0.32, 0.44, 0.14 }, c = C_WOOL_DARK, tint = "secondary" },
	})

	local function makeLeg(): { VoxelSpec }
		return {
			{ p = { 0, 0.12, 0 }, sz = { 0.42, 0.60, 0.42 }, c = C_WOOL, tint = "primary" },
			{ p = { 0, -0.18, -0.04 }, sz = { 0.44, 0.18, 0.46 }, c = C_ICE, tint = "secondary" },
		}
	end

	local legFL = session:AddBone("LegFL", Vector3.new(-0.48, 0.27, -0.56), makeLeg())
	local legFR = session:AddBone("LegFR", Vector3.new(0.48, 0.27, -0.56), makeLeg())
	local legBL = session:AddBone("LegBL", Vector3.new(-0.48, 0.27, 0.56), makeLeg())
	local legBR = session:AddBone("LegBR", Vector3.new(0.48, 0.27, 0.56), makeLeg())

	local tail1 = session:AddBone("Tail1", Vector3.new(0, 1.04, 0.88), {
		{ p = { 0, -0.14, 0.12 }, sz = { 0.14, 0.38, 0.14 }, c = C_WOOL_DARK, r = { 18, 0, 0 }, tint = "secondary" },
	})

	if not isStatic then
		session:AttachMotor("RootJoint", session.Root, torso, Vector3.new(0, 1.00, 0))
		session:AttachMotor("NeckJoint", torso, neck, Vector3.new(0, 1.08, -0.80))
		session:AttachMotor("HeadJoint", neck, head, Vector3.new(0, 1.22, -1.12))
		session:AttachMotor("EarLJoint", head, earL, Vector3.new(-0.52, 1.32, -1.16))
		session:AttachMotor("EarRJoint", head, earR, Vector3.new(0.52, 1.32, -1.16))
		session:AttachMotor("LegFLJoint", torso, legFL, Vector3.new(-0.48, 0.62, -0.56))
		session:AttachMotor("LegFRJoint", torso, legFR, Vector3.new(0.48, 0.62, -0.56))
		session:AttachMotor("LegBLJoint", torso, legBL, Vector3.new(-0.48, 0.62, 0.56))
		session:AttachMotor("LegBRJoint", torso, legBR, Vector3.new(0.48, 0.62, 0.56))
		session:AttachMotor("Tail1Joint", torso, tail1, Vector3.new(0, 1.02, 0.84))

		VFXPresets.AttachBodyAura(torso, s, Vector3.new(0, 0.42, 0), "GlacierBlizzardAura", { C_GLOW, C_ICE, Color3.new(1, 1, 1) }, 12, 0.36)
	end

	return session
end

return GlacierMammoth
