--!strict
-- PolarBearJuggernaut.luau (Alpine Peaks #47 — Epic)
-- Massive Polar Juggernaut Bear with glacier shoulder armor, glowing ice claws, and Epic frost aura.

local VoxelPetsRoot = game:GetService("ReplicatedStorage").Modules.VoxelPets
local RigCore = require(VoxelPetsRoot.RigCore)
local VFXPresets = require(VoxelPetsRoot.VFXPresets)

type VoxelSpec = RigCore.VoxelSpec

local C_WHITE = Color3.fromRGB(246, 250, 255)
local C_ICE = Color3.fromRGB(168, 222, 252)
local C_GLOW = Color3.fromRGB(64, 212, 255)
local C_DARK = Color3.fromRGB(20, 28, 40)

local PolarBearJuggernaut = {
	Id = "PolarBearJuggernaut",
	DisplayName = "Polar Juggernaut",
	Archetype = "QuadrupedBeast" :: RigCore.ArchetypeId,
	DefaultScale = 1.26,
	AccentColor = C_GLOW,
}

function PolarBearJuggernaut.Build(s: number, ctx: RigCore.MutContext, isStatic: boolean, model: Model): RigCore.RigSession
	local session = RigCore.CreateSession(model, s, ctx, isStatic, Vector3.new(1.54, 1.24, 1.94), C_WHITE)

	local torso = session:AddBone("Torso", Vector3.new(0, 0.96, 0), {
		{ p = { 0, 0, 0 }, sz = { 1.32, 0.94, 1.62 }, c = C_WHITE, tint = "primary" },
		-- Glacier shoulder armor & back crystal spikes
		{ p = { -0.60, 0.24, -0.44 }, sz = { 0.36, 0.44, 0.62 }, c = C_ICE, tint = "secondary" },
		{ p = { 0.60, 0.24, -0.44 }, sz = { 0.36, 0.44, 0.62 }, c = C_ICE, tint = "secondary" },
		{ p = { 0, 0.54, -0.18 }, sz = { 0.34, 0.32, 0.52 }, c = C_GLOW, m = Enum.Material.Neon, tr = 0.2, tint = "keep" },
	})

	local neck = session:AddBone("Neck", Vector3.new(0, 1.08, -0.84), {
		{ p = { 0, 0, 0 }, sz = { 0.98, 0.78, 0.44 }, c = C_WHITE, tint = "primary" },
	})

	local head = session:AddBone("Head", Vector3.new(0, 1.18, -1.24), {
		{ p = { 0, 0, 0 }, sz = { 0.94, 0.74, 0.76 }, c = C_WHITE, tint = "primary" },
		{ p = { 0, -0.10, -0.40 }, sz = { 0.56, 0.34, 0.32 }, c = C_ICE, tint = "secondary" },
		{ p = { 0, -0.02, -0.57 }, sz = { 0.20, 0.14, 0.08 }, c = C_DARK, tint = "keep" },
		{ p = { -0.48, 0.10, -0.18 }, sz = { 0.08, 0.16, 0.16 }, c = C_GLOW, m = Enum.Material.Neon, tint = "keep" },
		{ p = { 0.48, 0.10, -0.18 }, sz = { 0.08, 0.16, 0.16 }, c = C_GLOW, m = Enum.Material.Neon, tint = "keep" },
	})

	local earL = session:AddBone("EarL", Vector3.new(-0.36, 1.56, -1.14), {
		{ p = { 0, 0.08, 0 }, sz = { 0.20, 0.20, 0.14 }, c = C_WHITE, tint = "primary" },
	})
	local earR = session:AddBone("EarR", Vector3.new(0.36, 1.56, -1.14), {
		{ p = { 0, 0.08, 0 }, sz = { 0.20, 0.20, 0.14 }, c = C_WHITE, tint = "primary" },
	})

	local function makeBearLeg(): { VoxelSpec }
		return {
			{ p = { 0, 0.12, 0 }, sz = { 0.38, 0.56, 0.38 }, c = C_WHITE, tint = "primary" },
			{ p = { 0, -0.18, -0.04 }, sz = { 0.42, 0.18, 0.44 }, c = C_ICE, tint = "secondary" },
			{ p = { -0.12, -0.20, -0.30 }, sz = { 0.08, 0.12, 0.14 }, c = C_GLOW, m = Enum.Material.Neon, tint = "keep" },
			{ p = { 0.12, -0.20, -0.30 }, sz = { 0.08, 0.12, 0.14 }, c = C_GLOW, m = Enum.Material.Neon, tint = "keep" },
		}
	end

	local legFL = session:AddBone("LegFL", Vector3.new(-0.46, 0.27, -0.54), makeBearLeg())
	local legFR = session:AddBone("LegFR", Vector3.new(0.46, 0.27, -0.54), makeBearLeg())
	local legBL = session:AddBone("LegBL", Vector3.new(-0.46, 0.27, 0.54), makeBearLeg())
	local legBR = session:AddBone("LegBR", Vector3.new(0.46, 0.27, 0.54), makeBearLeg())

	local tail1 = session:AddBone("Tail1", Vector3.new(0, 1.00, 0.84), {
		{ p = { 0, 0.04, 0.10 }, sz = { 0.26, 0.24, 0.22 }, c = C_WHITE, tint = "primary" },
	})

	if not isStatic then
		session:AttachMotor("RootJoint", session.Root, torso, Vector3.new(0, 0.96, 0))
		session:AttachMotor("NeckJoint", torso, neck, Vector3.new(0, 1.04, -0.76))
		session:AttachMotor("HeadJoint", neck, head, Vector3.new(0, 1.14, -1.06))
		session:AttachMotor("EarLJoint", head, earL, Vector3.new(-0.36, 1.54, -1.14))
		session:AttachMotor("EarRJoint", head, earR, Vector3.new(0.36, 1.54, -1.14))
		session:AttachMotor("LegFLJoint", torso, legFL, Vector3.new(-0.46, 0.60, -0.54))
		session:AttachMotor("LegFRJoint", torso, legFR, Vector3.new(0.46, 0.60, -0.54))
		session:AttachMotor("LegBLJoint", torso, legBL, Vector3.new(-0.46, 0.60, 0.54))
		session:AttachMotor("LegBRJoint", torso, legBR, Vector3.new(0.46, 0.60, 0.54))
		session:AttachMotor("Tail1Joint", torso, tail1, Vector3.new(0, 0.98, 0.80))

		VFXPresets.AttachBodyAura(torso, s, Vector3.new(0, 0.30, 0), "PolarJuggernautAura", { C_GLOW, C_ICE, C_WHITE }, 9, 0.28)
	end

	return session
end

return PolarBearJuggernaut
