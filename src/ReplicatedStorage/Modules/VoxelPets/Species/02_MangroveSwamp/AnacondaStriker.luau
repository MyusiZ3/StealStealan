--!strict
-- AnacondaStriker.luau (Mangrove Swamp #20 — Rare)
-- Olive-emerald & gold-banded Jungle Anaconda with crimson eyes, forked tongue,
-- flaring hood plates (EarL/R), and 3-segment sinuous serpent tail.

local VoxelPetsRoot = game:GetService("ReplicatedStorage").Modules.VoxelPets
local RigCore = require(VoxelPetsRoot.RigCore)

type VoxelSpec = RigCore.VoxelSpec

local C_GREEN = Color3.fromRGB(78, 118, 58)
local C_DARK_GREEN = Color3.fromRGB(48, 76, 38)
local C_GOLD = Color3.fromRGB(218, 184, 72)
local C_CRIMSON = Color3.fromRGB(255, 92, 48)
local C_BELLY = Color3.fromRGB(196, 192, 128)
local C_DARK = Color3.fromRGB(20, 22, 18)

local AnacondaStriker = {
	Id = "AnacondaStriker",
	DisplayName = "Jungle Anaconda",
	Archetype = "EasternSerpent" :: RigCore.ArchetypeId,
	DefaultScale = 1.18,
	AccentColor = C_GREEN,
}

function AnacondaStriker.Build(s: number, ctx: RigCore.MutContext, isStatic: boolean, model: Model): RigCore.RigSession
	local session = RigCore.CreateSession(model, s, ctx, isStatic, Vector3.new(0.96, 0.78, 2.30), C_GREEN)

	-- Torso hub Y=0.44; belly relY=-0.35, szY=0.18 -> 0.44 - 0.35 - 0.09 = 0.00
	local torso = session:AddBone("Torso", Vector3.new(0, 0.44, 0), {
		{ p = { 0, 0.02, 0 }, sz = { 0.88, 0.64, 1.84 }, c = C_GREEN, tint = "primary" },
		{ p = { 0, -0.35, 0 }, sz = { 0.72, 0.18, 1.72 }, c = C_BELLY, tint = "secondary" },
		-- Gold & dark jungle bands along back
		{ p = { 0, 0.36, -0.54 }, sz = { 0.74, 0.12, 0.24 }, c = C_GOLD, tint = "secondary" },
		{ p = { 0, 0.36, -0.02 }, sz = { 0.74, 0.12, 0.24 }, c = C_DARK_GREEN, tint = "primary" },
		{ p = { 0, 0.36, 0.50 }, sz = { 0.74, 0.12, 0.24 }, c = C_GOLD, tint = "secondary" },
	})

	local neck = session:AddBone("Neck", Vector3.new(0, 0.68, -0.96), {
		{ p = { 0, 0, 0 }, sz = { 0.68, 0.66, 0.54 }, c = C_GREEN, r = { 14, 0, 0 }, tint = "primary" },
		{ p = { 0, -0.06, -0.24 }, sz = { 0.52, 0.54, 0.16 }, c = C_BELLY, r = { 14, 0, 0 }, tint = "secondary" },
	})

	local head = session:AddBone("Head", Vector3.new(0, 1.04, -1.32), {
		{ p = { 0, 0, 0 }, sz = { 0.82, 0.48, 0.78 }, c = C_GREEN, tint = "primary" },
		{ p = { 0, -0.06, -0.44 }, sz = { 0.62, 0.32, 0.38 }, c = C_DARK_GREEN, tint = "primary" },
		{ p = { 0, 0.26, -0.08 }, sz = { 0.56, 0.10, 0.48 }, c = C_GOLD, tint = "secondary" },
		-- Forked red tongue
		{ p = { 0, -0.14, -0.76 }, sz = { 0.12, 0.06, 0.36 }, c = C_CRIMSON, tint = "keep" },
		-- Fierce glowing crimson eyes
		{ p = { -0.42, 0.08, -0.20 }, sz = { 0.08, 0.14, 0.20 }, c = C_CRIMSON, m = Enum.Material.Neon, tint = "keep" },
		{ p = { 0.42, 0.08, -0.20 }, sz = { 0.08, 0.14, 0.20 }, c = C_CRIMSON, m = Enum.Material.Neon, tint = "keep" },
		{ p = { -0.44, 0.08, -0.22 }, sz = { 0.06, 0.10, 0.06 }, c = C_DARK, tint = "keep" },
		{ p = { 0.44, 0.08, -0.22 }, sz = { 0.06, 0.10, 0.06 }, c = C_DARK, tint = "keep" },
	})

	local function makeHoodPlate(side: number): { VoxelSpec }
		return {
			{ p = { side * 0.16, -0.10, 0.08 }, sz = { 0.32, 0.52, 0.18 }, c = C_GOLD, r = { 10, side * -22, 0 }, tint = "secondary" },
		}
	end

	local earL = session:AddBone("EarL", Vector3.new(-0.36, 0.88, -1.14), makeHoodPlate(-1))
	local earR = session:AddBone("EarR", Vector3.new(0.36, 0.88, -1.14), makeHoodPlate(1))

	local tail1 = session:AddBone("Tail1", Vector3.new(0, 0.42, 0.94), {
		{ p = { 0, 0, 0.38 }, sz = { 0.66, 0.52, 0.86 }, c = C_GREEN, tint = "primary" },
		{ p = { 0, 0.28, 0.38 }, sz = { 0.52, 0.10, 0.24 }, c = C_DARK_GREEN, tint = "primary" },
	})
	local tail2 = session:AddBone("Tail2", Vector3.new(0, 0.40, 1.74), {
		{ p = { 0, 0, 0.36 }, sz = { 0.46, 0.38, 0.80 }, c = C_GREEN, tint = "primary" },
		{ p = { 0, 0.20, 0.36 }, sz = { 0.36, 0.08, 0.22 }, c = C_GOLD, tint = "secondary" },
	})
	local tail3 = session:AddBone("Tail3", Vector3.new(0, 0.38, 2.46), {
		{ p = { 0, 0, 0.34 }, sz = { 0.26, 0.24, 0.72 }, c = C_DARK_GREEN, tint = "primary" },
		{ p = { 0, 0, 0.72 }, sz = { 0.14, 0.14, 0.30 }, c = C_GOLD, tint = "secondary" },
	})

	if not isStatic then
		session:AttachMotor("RootJoint", session.Root, torso, Vector3.new(0, 0.44, 0))
		session:AttachMotor("NeckJoint", torso, neck, Vector3.new(0, 0.54, -0.86))
		session:AttachMotor("HeadJoint", neck, head, Vector3.new(0, 0.92, -1.16))
		session:AttachMotor("EarLJoint", head, earL, Vector3.new(-0.34, 0.88, -1.14))
		session:AttachMotor("EarRJoint", head, earR, Vector3.new(0.34, 0.88, -1.14))
		session:AttachMotor("Tail1Joint", torso, tail1, Vector3.new(0, 0.42, 0.90))
		session:AttachMotor("Tail2Joint", tail1, tail2, Vector3.new(0, 0.40, 1.70))
		session:AttachMotor("Tail3Joint", tail2, tail3, Vector3.new(0, 0.38, 2.42))
	end

	return session
end

return AnacondaStriker
