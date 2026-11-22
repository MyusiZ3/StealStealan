--!strict
-- SecretShadowWyrm.luau
-- Reference 2: Volt Halo Fox — Cobalt-Blue Lightning Fox with Jagged Golden Crown Crest,
-- Tall Yellow-Tipped Double Ears, Gold V-Collar, Floating Electric Halo Rings & Bolt Tail.

local VoxelPetsRoot = game:GetService("ReplicatedStorage").Modules.VoxelPets
local RigCore = require(VoxelPetsRoot.RigCore)
local VFXPresets = require(VoxelPetsRoot.VFXPresets)

type VoxelSpec = RigCore.VoxelSpec

local C_COBALT = Color3.fromRGB(22, 74, 198)
local C_ROYAL = Color3.fromRGB(36, 108, 232)
local C_NAVY = Color3.fromRGB(22, 26, 48)
local C_WHITE = Color3.fromRGB(244, 248, 255)
local C_VOLT = Color3.fromRGB(255, 214, 38)
local C_VOLT_HI = Color3.fromRGB(255, 244, 134)
local C_EYE_RED = Color3.fromRGB(226, 48, 42)
local C_NOSE = Color3.fromRGB(16, 18, 28)

local SecretShadowWyrm = {
	Id = "SecretShadowWyrm",
	DisplayName = "Volt Halo Fox",
	Archetype = "QuadrupedFeline" :: RigCore.ArchetypeId,
	VisualStyle = "Voxel" :: "Voxel",
	DefaultScale = 1.32,
	AccentColor = C_VOLT,
}

function SecretShadowWyrm.Build(s: number, ctx: RigCore.MutContext, isStatic: boolean, model: Model): RigCore.RigSession
	local session = RigCore.CreateSession(model, s, ctx, isStatic, Vector3.new(1.26, 1.06, 1.88), C_COBALT)

	-- 1. SLEEK ATHLETIC TORSO WITH GOLD V-SHOULDER ARMOR & LIGHTNING MARKINGS
	local torsoVoxels: { VoxelSpec } = {
		{ p = { 0, 0.00, 0.00 }, sz = { 1.08, 0.88, 1.78 }, c = C_COBALT, tint = "primary" },
		{ p = { 0, 0.08, -0.52 }, sz = { 1.14, 0.84, 0.72 }, c = C_ROYAL, tint = "primary" },
		{ p = { 0, -0.36, -0.18 }, sz = { 0.84, 0.22, 1.32 }, c = C_WHITE, tint = "secondary" },
		-- Dark navy armored collar rim
		{ p = { 0, 0.34, -0.64 }, sz = { 1.20, 0.26, 0.56 }, c = C_NAVY, tint = "primary" },
	}
	for _, side in ipairs({ -1, 1 }) do
		-- Swept golden shoulder blades
		table.insert(torsoVoxels, {
			p = { side * 0.56, 0.38, -0.58 },
			sz = { 0.24, 0.24, 0.74 },
			c = C_VOLT,
			r = { 18, side * 14, side * -18 },
			tint = "secondary",
		})
		-- Yellow lightning bolt stripes on flanks (protruding cleanly to avoid Z-fighting)
		table.insert(torsoVoxels, {
			p = { side * 0.58, 0.04, -0.54 },
			sz = { 0.08, 0.28, 0.14 },
			c = C_VOLT_HI,
			m = Enum.Material.Neon,
			r = { 24, 0, 0 },
			tint = "keep",
		})
		table.insert(torsoVoxels, {
			p = { side * 0.56, 0.06, 0.44 },
			sz = { 0.08, 0.28, 0.14 },
			c = C_VOLT_HI,
			m = Enum.Material.Neon,
			r = { -24, 0, 0 },
			tint = "keep",
		})
	end

	-- 2. GOLDEN V-CHEST CREST (BowRibbon bone)
	local chestCrestVoxels: { VoxelSpec } = {
		{ p = { 0, 0.02, 0.02 }, sz = { 0.52, 0.36, 0.20 }, c = C_NAVY, tint = "primary" },
		{ p = { 0, -0.02, -0.06 }, sz = { 0.32, 0.32, 0.16 }, c = C_VOLT, r = { 0, 0, 45 }, tint = "secondary" },
		{ p = { 0, -0.02, -0.12 }, sz = { 0.16, 0.16, 0.12 }, c = C_VOLT_HI, m = Enum.Material.Neon, r = { 0, 0, 45 }, tint = "keep" },
	}

	-- 3. NECK
	local neckVoxels: { VoxelSpec } = {
		{ p = { 0, 0.10, -0.04 }, sz = { 0.66, 0.58, 0.66 }, c = C_COBALT, tint = "primary" },
		{ p = { 0, 0.40, -0.08 }, sz = { 0.46, 0.32, 0.46 }, c = C_COBALT, tint = "primary" },
		{ p = { 0, 0.04, -0.34 }, sz = { 0.50, 0.42, 0.18 }, c = C_WHITE, tint = "secondary" },
	}

	-- 4. SLEEK FOX HEAD + BLAZING GOLDEN LIGHTNING FOREHEAD CREST
	local headVoxels: { VoxelSpec } = {
		{ p = { 0, 0.06, -0.02 }, sz = { 1.02, 0.84, 0.96 }, c = C_COBALT, tint = "primary" },
		-- Pointed fox muzzle (cobalt top, white lower jaw)
		{ p = { 0, -0.06, -0.62 }, sz = { 0.52, 0.24, 0.42 }, c = C_ROYAL, tint = "primary" },
		{ p = { 0, -0.22, -0.58 }, sz = { 0.48, 0.18, 0.38 }, c = C_WHITE, tint = "secondary" },
		{ p = { 0, -0.04, -0.84 }, sz = { 0.16, 0.12, 0.12 }, c = C_NOSE, tint = "keep" },
		-- Jagged golden lightning crown mane shooting upward from forehead
		{ p = { 0, 0.44, -0.34 }, sz = { 0.24, 0.52, 0.18 }, c = C_VOLT_HI, m = Enum.Material.Neon, r = { -16, 0, 0 }, tint = "keep" },
		{ p = { 0, 0.66, -0.06 }, sz = { 0.26, 0.72, 0.26 }, c = C_VOLT, m = Enum.Material.Neon, r = { -28, 0, 0 }, tint = "keep" },
		{ p = { 0, 0.58, 0.24 }, sz = { 0.22, 0.56, 0.24 }, c = C_VOLT_HI, m = Enum.Material.Neon, r = { -42, 0, 0 }, tint = "keep" },
	}
	for _, side in ipairs({ -1, 1 }) do
		-- Fluffy white cheek fur spikes
		table.insert(headVoxels, { p = { side * 0.54, -0.18, -0.22 }, sz = { 0.36, 0.24, 0.38 }, c = C_WHITE, r = { 0, side * -18, side * 12 }, tint = "secondary" })
		table.insert(headVoxels, { p = { side * 0.62, -0.24, 0.04 }, sz = { 0.32, 0.18, 0.28 }, c = C_WHITE, r = { 0, side * -28, side * 16 }, tint = "secondary" })
		-- Expressive red-and-gold fox eyes
		table.insert(headVoxels, { p = { side * 0.34, 0.08, -0.50 }, sz = { 0.24, 0.22, 0.08 }, c = C_EYE_RED, tint = "keep" })
		table.insert(headVoxels, { p = { side * 0.32, 0.06, -0.53 }, sz = { 0.14, 0.14, 0.06 }, c = C_VOLT_HI, m = Enum.Material.Neon, tint = "keep" })
		table.insert(headVoxels, { p = { side * 0.37, 0.13, -0.55 }, sz = { 0.06, 0.06, 0.05 }, c = C_WHITE, tint = "keep" })
	end

	-- 5. TALL DOUBLE-BLADED LIGHTNING EARS (EarL / EarR)
	local function makeVoltEar(side: number): { VoxelSpec }
		return {
			-- Tall main cobalt ear blade + glowing yellow tip
			{ p = { side * 0.04, 0.34, 0.02 }, sz = { 0.36, 0.72, 0.24 }, c = C_COBALT, r = { -12, 0, side * -18 }, tint = "primary" },
			{ p = { side * 0.16, 0.74, 0.08 }, sz = { 0.24, 0.44, 0.18 }, c = C_VOLT_HI, m = Enum.Material.Neon, r = { -14, 0, side * -22 }, tint = "keep" },
			-- Inner navy ear trim + secondary lower cheek blade
			{ p = { side * 0.04, 0.32, -0.09 }, sz = { 0.20, 0.48, 0.08 }, c = C_NAVY, r = { -12, 0, side * -18 }, tint = "keep" },
			{ p = { side * 0.30, 0.16, 0.12 }, sz = { 0.22, 0.48, 0.18 }, c = C_ROYAL, r = { -18, 0, side * -48 }, tint = "primary" },
		}
	end

	-- 6. AGILE LEGS WITH WHITE CLAWED PAWS & FLOATING FORE-WRIST ELECTRIC HALOS
	-- Hub Y = 0.42 -> sole bottom = 0.42 - 0.33 - 0.09 = 0.00
	local function makeFoxLeg(side: number, isHind: boolean): { VoxelSpec }
		local voxels: { VoxelSpec } = {
			{ p = { 0, 0.14, 0.00 }, sz = { if isHind then 0.42 else 0.38, 0.52, if isHind then 0.48 else 0.40 }, c = C_COBALT, tint = "primary" },
			{ p = { 0, -0.18, -0.02 }, sz = { 0.32, 0.34, 0.34 }, c = C_NAVY, tint = "primary" },
			{ p = { 0, -0.33, -0.06 }, sz = { 0.40, 0.18, 0.44 }, c = C_WHITE, tint = "secondary" },
			{ p = { 0, -0.34, -0.30 }, sz = { 0.28, 0.12, 0.12 }, c = C_WHITE, tint = "keep" },
		}
		if not isHind then
			-- Floating glowing golden electric halo ring around fore-wrists (Reference 2 signature!)
			table.insert(voxels, {
				p = { 0, -0.16, -0.02 },
				sz = { 0.62, 0.08, 0.62 },
				c = C_VOLT_HI,
				m = Enum.Material.Neon,
				tr = 0.18,
				r = { 10, 0, side * -12 },
				allowFloat = true,
				tint = "keep",
			})
		end
		return voxels
	end

	-- 7. STRIPED TAIL WITH FLOATING GOLDEN HALO & JAGGED LIGHTNING BOLT BLADE
	local tail1Voxels: { VoxelSpec } = {
		{ p = { 0, 0.10, 0.28 }, sz = { 0.44, 0.44, 0.68 }, c = C_COBALT, r = { 22, 0, 0 }, tint = "primary" },
		{ p = { 0, 0.18, 0.46 }, sz = { 0.46, 0.46, 0.16 }, c = C_WHITE, r = { 22, 0, 0 }, tint = "secondary" },
	}
	local tail2Voxels: { VoxelSpec } = {
		{ p = { 0, 0.20, 0.28 }, sz = { 0.38, 0.38, 0.66 }, c = C_ROYAL, r = { 34, 0, 0 }, tint = "primary" },
		-- Floating golden electric ring encircling mid-tail
		{ p = { 0, 0.22, 0.26 }, sz = { 0.84, 0.10, 0.84 }, c = C_VOLT_HI, m = Enum.Material.Neon, tr = 0.18, r = { -42, 0, 10 }, allowFloat = true, tint = "keep" },
	}
	local tail3Voxels: { VoxelSpec } = {
		-- Iconic jagged golden lightning bolt tip
		{ p = { 0, 0.22, 0.26 }, sz = { 0.22, 0.56, 0.64 }, c = C_VOLT, m = Enum.Material.Neon, r = { 28, 0, 0 }, tint = "keep" },
		{ p = { 0, 0.42, 0.72 }, sz = { 0.18, 0.46, 0.68 }, c = C_VOLT_HI, m = Enum.Material.Neon, r = { 46, 0, 0 }, tint = "keep" },
		{ p = { 0, 0.12, 0.58 }, sz = { 0.20, 0.28, 0.36 }, c = C_VOLT, m = Enum.Material.Neon, r = { 12, 0, 0 }, tint = "keep" },
	}

	local torso = session:AddBone("Torso", Vector3.new(0, 1.10, 0), torsoVoxels)
	local bow = session:AddBone("BowRibbon", Vector3.new(0, 1.04, -1.00), chestCrestVoxels)
	local neck = session:AddBone("Neck", Vector3.new(0, 1.54, -0.68), neckVoxels)
	local head = session:AddBone("Head", Vector3.new(0, 2.12, -0.88), headVoxels)
	local earL = session:AddBone("EarL", Vector3.new(-0.36, 2.58, -0.80), makeVoltEar(-1))
	local earR = session:AddBone("EarR", Vector3.new(0.36, 2.58, -0.80), makeVoltEar(1))

	local legFL = session:AddBone("LegFL", Vector3.new(-0.44, 0.42, -0.62), makeFoxLeg(-1, false))
	local legFR = session:AddBone("LegFR", Vector3.new(0.44, 0.42, -0.62), makeFoxLeg(1, false))
	local legBL = session:AddBone("LegBL", Vector3.new(-0.46, 0.42, 0.62), makeFoxLeg(-1, true))
	local legBR = session:AddBone("LegBR", Vector3.new(0.46, 0.42, 0.62), makeFoxLeg(1, true))

	local tail1 = session:AddBone("Tail1", Vector3.new(0, 1.12, 0.86), tail1Voxels)
	local tail2 = session:AddBone("Tail2", Vector3.new(0, 1.34, 1.44), tail2Voxels)
	local tail3 = session:AddBone("Tail3", Vector3.new(0, 1.66, 1.94), tail3Voxels)

	if not isStatic then
		session:AttachMotor("RootJoint", session.Root, torso, Vector3.new(0, 1.10, 0))
		session:AttachMotor("BowJoint", torso, bow, Vector3.new(0, 1.10, -0.92))
		session:AttachMotor("NeckJoint", torso, neck, Vector3.new(0, 1.42, -0.64))
		session:AttachMotor("HeadJoint", neck, head, Vector3.new(0, 1.96, -0.82))
		session:AttachMotor("EarLJoint", head, earL, Vector3.new(-0.34, 2.50, -0.80))
		session:AttachMotor("EarRJoint", head, earR, Vector3.new(0.34, 2.50, -0.80))
		session:AttachMotor("LegFLJoint", torso, legFL, Vector3.new(-0.44, 0.82, -0.62))
		session:AttachMotor("LegFRJoint", torso, legFR, Vector3.new(0.44, 0.82, -0.62))
		session:AttachMotor("LegBLJoint", torso, legBL, Vector3.new(-0.46, 0.84, 0.62))
		session:AttachMotor("LegBRJoint", torso, legBR, Vector3.new(0.46, 0.84, 0.62))
		session:AttachMotor("Tail1Joint", torso, tail1, Vector3.new(0, 1.12, 0.82))
		session:AttachMotor("Tail2Joint", tail1, tail2, Vector3.new(0, 1.32, 1.40))
		session:AttachMotor("Tail3Joint", tail2, tail3, Vector3.new(0, 1.62, 1.90))

		VFXPresets.AttachTailTrail(tail3, s, Vector3.new(0, 0.62, 0.96), Vector3.new(0, 0.24, 0.64), C_VOLT_HI, C_ROYAL, 0.52, "VoltHaloTailTrail")
		VFXPresets.AttachBodyAura(torso, s, Vector3.new(0, 0.34, 0), "VoltHaloSparkVFX", { C_VOLT_HI, C_VOLT, C_ROYAL }, 10, 0.30)
	end

	return session
end

return SecretShadowWyrm
