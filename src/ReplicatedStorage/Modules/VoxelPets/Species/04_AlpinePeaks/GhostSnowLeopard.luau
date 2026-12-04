--!strict
-- GhostSnowLeopard.luau (Alpine Peaks #46 — Epic)
-- Stealth Ghost Snow Leopard with glowing frost-cyan ring markings, plush tail, and Epic frost trail.

local VoxelPetsRoot = game:GetService("ReplicatedStorage").Modules.VoxelPets
local RigCore = require(VoxelPetsRoot.RigCore)
local VFXPresets = require(VoxelPetsRoot.VFXPresets)

type VoxelSpec = RigCore.VoxelSpec

local C_SILVER = Color3.fromRGB(218, 228, 238)
local C_SLATE = Color3.fromRGB(108, 128, 152)
local C_CYAN = Color3.fromRGB(148, 244, 255)
local C_DARK = Color3.fromRGB(20, 28, 40)

local GhostSnowLeopard = {
	Id = "GhostSnowLeopard",
	DisplayName = "Ghost Snow Leopard",
	Archetype = "QuadrupedFeline" :: RigCore.ArchetypeId,
	DefaultScale = 1.18,
	AccentColor = C_CYAN,
}

function GhostSnowLeopard.Build(s: number, ctx: RigCore.MutContext, isStatic: boolean, model: Model): RigCore.RigSession
	local session = RigCore.CreateSession(model, s, ctx, isStatic, Vector3.new(1.04, 1.06, 1.72), C_SILVER)

	local torso = session:AddBone("Torso", Vector3.new(0, 0.86, 0), {
		{ p = { 0, 0, 0 }, sz = { 0.88, 0.64, 1.46 }, c = C_SILVER, tint = "primary" },
		-- Glowing frost-cyan rosette spots
		{ p = { -0.45, 0.08, -0.30 }, sz = { 0.06, 0.18, 0.18 }, c = C_CYAN, m = Enum.Material.Neon, tint = "keep" },
		{ p = { 0.45, 0.08, -0.30 }, sz = { 0.06, 0.18, 0.18 }, c = C_CYAN, m = Enum.Material.Neon, tint = "keep" },
		{ p = { -0.45, -0.04, 0.24 }, sz = { 0.06, 0.18, 0.18 }, c = C_SLATE, tint = "secondary" },
		{ p = { 0.45, -0.04, 0.24 }, sz = { 0.06, 0.18, 0.18 }, c = C_SLATE, tint = "secondary" },
	})

	local neck = session:AddBone("Neck", Vector3.new(0, 1.04, -0.72), {
		{ p = { 0, 0.04, -0.02 }, sz = { 0.60, 0.50, 0.42 }, c = C_SILVER, r = { 14, 0, 0 }, tint = "primary" },
	})

	local head = session:AddBone("Head", Vector3.new(0, 1.24, -1.04), {
		{ p = { 0, 0, 0 }, sz = { 0.74, 0.54, 0.66 }, c = C_SILVER, tint = "primary" },
		{ p = { 0, -0.08, -0.36 }, sz = { 0.46, 0.26, 0.26 }, c = C_SLATE, tint = "secondary" },
		{ p = { 0, -0.02, -0.50 }, sz = { 0.14, 0.10, 0.08 }, c = C_DARK, tint = "keep" },
		{ p = { -0.38, 0.08, -0.14 }, sz = { 0.08, 0.14, 0.16 }, c = C_CYAN, m = Enum.Material.Neon, tint = "keep" },
		{ p = { 0.38, 0.08, -0.14 }, sz = { 0.08, 0.14, 0.16 }, c = C_CYAN, m = Enum.Material.Neon, tint = "keep" },
	})

	local earL = session:AddBone("EarL", Vector3.new(-0.28, 1.52, -0.94), {
		{ p = { 0, 0.08, 0 }, sz = { 0.16, 0.18, 0.14 }, c = C_SLATE, tint = "secondary" },
	})
	local earR = session:AddBone("EarR", Vector3.new(0.28, 1.52, -0.94), {
		{ p = { 0, 0.08, 0 }, sz = { 0.16, 0.18, 0.14 }, c = C_SLATE, tint = "secondary" },
	})

	local function makeLeg(): { VoxelSpec }
		return {
			{ p = { 0, 0.10, 0 }, sz = { 0.26, 0.48, 0.26 }, c = C_SILVER, tint = "primary" },
			{ p = { 0, -0.18, -0.04 }, sz = { 0.30, 0.18, 0.32 }, c = C_SLATE, tint = "secondary" },
		}
	end

	local legFL = session:AddBone("LegFL", Vector3.new(-0.30, 0.27, -0.50), makeLeg())
	local legFR = session:AddBone("LegFR", Vector3.new(0.30, 0.27, -0.50), makeLeg())
	local legBL = session:AddBone("LegBL", Vector3.new(-0.30, 0.27, 0.50), makeLeg())
	local legBR = session:AddBone("LegBR", Vector3.new(0.30, 0.27, 0.50), makeLeg())

	local tail1 = session:AddBone("Tail1", Vector3.new(0, 0.90, 0.76), {
		{ p = { 0, 0.04, 0.30 }, sz = { 0.26, 0.26, 0.66 }, c = C_SILVER, r = { 10, 0, 0 }, tint = "primary" },
	})
	local tail2 = session:AddBone("Tail2", Vector3.new(0, 1.00, 1.38), {
		{ p = { 0, 0.06, 0.26 }, sz = { 0.24, 0.24, 0.56 }, c = C_CYAN, m = Enum.Material.Neon, tr = 0.2, r = { 16, 0, 0 }, tint = "keep" },
	})

	if not isStatic then
		session:AttachMotor("RootJoint", session.Root, torso, Vector3.new(0, 0.86, 0))
		session:AttachMotor("NeckJoint", torso, neck, Vector3.new(0, 0.98, -0.64))
		session:AttachMotor("HeadJoint", neck, head, Vector3.new(0, 1.18, -0.92))
		session:AttachMotor("EarLJoint", head, earL, Vector3.new(-0.28, 1.50, -0.94))
		session:AttachMotor("EarRJoint", head, earR, Vector3.new(0.28, 1.50, -0.94))
		session:AttachMotor("LegFLJoint", torso, legFL, Vector3.new(-0.30, 0.56, -0.50))
		session:AttachMotor("LegFRJoint", torso, legFR, Vector3.new(0.30, 0.56, -0.50))
		session:AttachMotor("LegBLJoint", torso, legBL, Vector3.new(-0.30, 0.56, 0.50))
		session:AttachMotor("LegBRJoint", torso, legBR, Vector3.new(0.30, 0.56, 0.50))
		session:AttachMotor("Tail1Joint", torso, tail1, Vector3.new(0, 0.88, 0.72))
		session:AttachMotor("Tail2Joint", tail1, tail2, Vector3.new(0, 0.98, 1.34))

		VFXPresets.AttachTailTrail(tail2, s, Vector3.new(0, 0.16, 0.46), Vector3.new(0, -0.04, 0.46), C_CYAN, C_SILVER, 0.5, "GhostFrostTrail")
		VFXPresets.AttachBodyAura(torso, s, Vector3.new(0, 0.24, 0), "GhostFrostAura", { C_CYAN, C_SILVER }, 8, 0.26)
	end

	return session
end

return GhostSnowLeopard
