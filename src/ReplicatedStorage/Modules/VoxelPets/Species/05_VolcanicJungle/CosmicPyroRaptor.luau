--!strict
-- CosmicPyroRaptor.luau
-- Reference 1: Volt Crystal Drake — Armored Slate-Navy Thunder Dragon with Blazing Golden Crystal Mane,
-- Glowing Gold Diamond Chest Core, Swept Golden Dorsal/Shoulder Crystal Spikes & Curved Plated Tail.

local VoxelPetsRoot = game:GetService("ReplicatedStorage").Modules.VoxelPets
local RigCore = require(VoxelPetsRoot.RigCore)
local VFXPresets = require(VoxelPetsRoot.VFXPresets)

type VoxelSpec = RigCore.VoxelSpec

local C_SLATE = Color3.fromRGB(82, 96, 118)
local C_NAVY = Color3.fromRGB(36, 52, 84)
local C_COBALT = Color3.fromRGB(48, 108, 192)
local C_BELLY = Color3.fromRGB(186, 196, 212)
local C_DARK_MAW = Color3.fromRGB(32, 22, 34)
local C_TONGUE = Color3.fromRGB(186, 62, 74)
local C_IVORY = Color3.fromRGB(246, 246, 252)
local C_GOLD = Color3.fromRGB(255, 196, 36)
local C_GOLD_HI = Color3.fromRGB(255, 236, 118)
local C_AMBER = Color3.fromRGB(228, 134, 18)
local C_VOLT_CYAN = Color3.fromRGB(108, 228, 255)
local C_EYE_DARK = Color3.fromRGB(18, 20, 28)

local CosmicPyroRaptor = {
	Id = "CosmicPyroRaptor",
	DisplayName = "Volt Crystal Drake",
	Archetype = "QuadrupedBeast" :: RigCore.ArchetypeId,
	VisualStyle = "Voxel" :: "Voxel",
	DefaultScale = 1.38,
	AccentColor = C_GOLD,
}

function CosmicPyroRaptor.Build(s: number, ctx: RigCore.MutContext, isStatic: boolean, model: Model): RigCore.RigSession
	local session = RigCore.CreateSession(model, s, ctx, isStatic, Vector3.new(1.66, 1.38, 2.26), C_SLATE)

	-- 1. ARMORED DRACONIC TORSO (Hub Y = 1.18)
	local torsoVoxels: { VoxelSpec } = {
		{ p = { 0, 0.04, 0.00 }, sz = { 1.46, 1.06, 2.02 }, c = C_SLATE, tint = "primary" },
		{ p = { 0, 0.34, -0.34 }, sz = { 1.56, 0.62, 1.12 }, c = C_NAVY, tint = "primary" },
		-- Layered pale armored belly scutes (staggered Z/Y for crisp voxel step)
		{ p = { 0, -0.44, -0.44 }, sz = { 1.04, 0.24, 0.72 }, c = C_BELLY, tint = "secondary" },
		{ p = { 0, -0.46, 0.24 }, sz = { 0.96, 0.22, 0.78 }, c = C_BELLY, tint = "secondary" },
		{ p = { 0, -0.08, -1.04 }, sz = { 1.12, 0.78, 0.28 }, c = C_BELLY, tint = "secondary" },
		-- Electric blue energy veins along armored flanks
		{ p = { -0.76, -0.04, 0.18 }, sz = { 0.08, 0.12, 1.12 }, c = C_VOLT_CYAN, m = Enum.Material.Neon, tint = "keep" },
		{ p = { 0.76, -0.04, 0.18 }, sz = { 0.08, 0.12, 1.12 }, c = C_VOLT_CYAN, m = Enum.Material.Neon, tint = "keep" },
	}
	-- Swept Slate Pauldrons & Massive Golden Crystal Shoulder/Back Fans
	for _, side in ipairs({ -1, 1 }) do
		table.insert(torsoVoxels, {
			p = { side * 0.78, 0.36, -0.58 },
			sz = { 0.34, 0.46, 0.78 },
			c = C_SLATE,
			r = { 6, side * 10, side * -14 },
			tint = "primary",
		})
		-- Inner amber-gold crystal blades erupting upward & outward from shoulders
		table.insert(torsoVoxels, {
			p = { side * 0.94, 0.78, -0.46 },
			sz = { 0.22, 0.96, 0.32 },
			c = C_GOLD,
			m = Enum.Material.Neon,
			r = { -16, 0, side * -34 },
			tint = "keep",
		})
		table.insert(torsoVoxels, {
			p = { side * 1.12, 0.56, -0.18 },
			sz = { 0.18, 0.82, 0.28 },
			c = C_GOLD_HI,
			m = Enum.Material.Neon,
			r = { -22, 0, side * -52 },
			tint = "keep",
		})
		table.insert(torsoVoxels, {
			p = { side * 0.78, 0.82, 0.06 },
			sz = { 0.18, 0.72, 0.26 },
			c = C_AMBER,
			r = { -26, 0, side * -28 },
			tint = "secondary",
		})
	end
	-- Dorsal golden crystal spine ridge
	for i = 0, 2 do
		table.insert(torsoVoxels, {
			p = { 0, 0.74 - i * 0.05, -0.26 + i * 0.46 },
			sz = { 0.20, 0.62 - i * 0.08, 0.28 },
			c = if i == 1 then C_GOLD_HI else C_GOLD,
			m = Enum.Material.Neon,
			r = { -28, 0, 0 },
			tint = "keep",
		})
	end

	-- 2. CHEST CRYSTAL CORE & ARMORED COLLAR (BowRibbon bone so it pulses with breathing)
	local chestCoreVoxels: { VoxelSpec } = {
		{ p = { 0, 0.02, 0.04 }, sz = { 0.76, 0.54, 0.24 }, c = C_NAVY, tint = "primary" },
		{ p = { -0.42, 0.12, 0.02 }, sz = { 0.42, 0.28, 0.22 }, c = C_SLATE, r = { 0, 14, 24 }, tint = "primary" },
		{ p = { 0.42, 0.12, 0.02 }, sz = { 0.42, 0.28, 0.22 }, c = C_SLATE, r = { 0, -14, -24 }, tint = "primary" },
		{ p = { 0, 0.02, -0.10 }, sz = { 0.38, 0.42, 0.22 }, c = C_AMBER, r = { 0, 0, 45 }, tint = "secondary" },
		{ p = { 0, 0.02, -0.18 }, sz = { 0.24, 0.28, 0.18 }, c = C_GOLD_HI, m = Enum.Material.Neon, r = { 0, 0, 45 }, tint = "keep" },
	}

	-- 3. THICK MUSCULAR NECK
	local neckVoxels: { VoxelSpec } = {
		{ p = { 0, 0.16, 0.00 }, sz = { 0.88, 0.74, 0.86 }, c = C_SLATE, tint = "primary" },
		{ p = { 0, 0.54, -0.12 }, sz = { 0.58, 0.40, 0.56 }, c = C_SLATE, tint = "primary" },
		{ p = { 0, 0.12, -0.42 }, sz = { 0.64, 0.68, 0.20 }, c = C_BELLY, tint = "secondary" },
		{ p = { 0, 0.24, 0.44 }, sz = { 0.34, 0.54, 0.24 }, c = C_COBALT, tint = "primary" },
	}

	-- 4. ROARING DRAGON HEAD + GOLDEN CRYSTAL CROWN MANE
	local headVoxels: { VoxelSpec } = {
		-- Main cranium & armored snout
		{ p = { 0, 0.14, 0.00 }, sz = { 0.96, 0.74, 0.96 }, c = C_SLATE, tint = "primary" },
		{ p = { 0, 0.12, -0.68 }, sz = { 0.64, 0.40, 0.62 }, c = C_SLATE, tint = "primary" },
		{ p = { 0, 0.08, -1.04 }, sz = { 0.44, 0.26, 0.24 }, c = C_NAVY, tint = "primary" },
		-- Open roaring maw interior + tongue + pale lower jaw
		{ p = { 0, -0.10, -0.58 }, sz = { 0.48, 0.24, 0.56 }, c = C_DARK_MAW, tint = "keep" },
		{ p = { 0, -0.18, -0.66 }, sz = { 0.30, 0.10, 0.36 }, c = C_TONGUE, tint = "keep" },
		{ p = { 0, -0.28, -0.54 }, sz = { 0.54, 0.18, 0.66 }, c = C_BELLY, r = { 12, 0, 0 }, tint = "secondary" },
		-- Forehead golden diamond crest
		{ p = { 0, 0.52, -0.34 }, sz = { 0.24, 0.32, 0.24 }, c = C_GOLD_HI, m = Enum.Material.Neon, r = { -18, 0, 45 }, tint = "keep" },
		-- Central towering golden crystal crown fan behind skull
		{ p = { 0, 0.84, 0.18 }, sz = { 0.26, 1.06, 0.34 }, c = C_GOLD, m = Enum.Material.Neon, r = { -26, 0, 0 }, tint = "keep" },
		{ p = { 0, 0.74, 0.46 }, sz = { 0.22, 0.86, 0.30 }, c = C_GOLD_HI, m = Enum.Material.Neon, r = { -42, 0, 0 }, tint = "keep" },
	}
	for _, side in ipairs({ -1, 1 }) do
		-- Fierce golden-yellow eyes + dark brow outline
		table.insert(headVoxels, { p = { side * 0.47, 0.24, -0.36 }, sz = { 0.10, 0.18, 0.32 }, c = C_EYE_DARK, tint = "keep" })
		table.insert(headVoxels, { p = { side * 0.50, 0.22, -0.38 }, sz = { 0.08, 0.12, 0.24 }, c = C_GOLD_HI, m = Enum.Material.Neon, tint = "keep" })
		-- Upper & lower ivory fangs
		table.insert(headVoxels, { p = { side * 0.23, -0.07, -0.82 }, sz = { 0.08, 0.14, 0.09 }, c = C_IVORY, tint = "keep" })
		table.insert(headVoxels, { p = { side * 0.18, -0.18, -0.78 }, sz = { 0.07, 0.12, 0.08 }, c = C_IVORY, tint = "keep" })
		-- Radiating golden mane crystal spikes
		table.insert(headVoxels, { p = { side * 0.36, 0.78, 0.16 }, sz = { 0.22, 0.96, 0.28 }, c = C_GOLD, m = Enum.Material.Neon, r = { -24, 0, side * -22 }, tint = "keep" })
		table.insert(headVoxels, { p = { side * 0.66, 0.58, 0.24 }, sz = { 0.20, 0.86, 0.26 }, c = C_AMBER, r = { -20, 0, side * -44 }, tint = "secondary" })
	end

	-- 5. CHEEK / HEAD ARMOR FINS (EarL / EarR so they flare on Idle & Roar!)
	local function makeHeadFin(side: number): { VoxelSpec }
		return {
			{ p = { side * 0.18, 0.14, 0.12 }, sz = { 0.18, 0.42, 0.56 }, c = C_COBALT, r = { 16, side * -18, side * -28 }, tint = "primary" },
			{ p = { side * 0.26, -0.10, 0.16 }, sz = { 0.16, 0.30, 0.48 }, c = C_SLATE, r = { 6, side * -24, side * -42 }, tint = "primary" },
			{ p = { side * 0.30, 0.32, 0.24 }, sz = { 0.14, 0.48, 0.22 }, c = C_GOLD_HI, m = Enum.Material.Neon, r = { -16, 0, side * -48 }, tint = "keep" },
		}
	end

	-- 6. MUSCULAR CLAWED LEGS (Hub Y = 0.44 -> sole Y = 0.44 - 0.35 - 0.09 = 0.00)
	local function makeDrakeLeg(side: number, isHind: boolean): { VoxelSpec }
		local voxels: { VoxelSpec } = {
			{ p = { 0, 0.22, 0.02 }, sz = { if isHind then 0.52 else 0.46, 0.52, if isHind then 0.60 else 0.48 }, c = C_NAVY, tint = "primary" },
			{ p = { 0, -0.12, -0.02 }, sz = { 0.40, 0.42, 0.42 }, c = C_COBALT, tint = "primary" },
			{ p = { 0, -0.35, -0.06 }, sz = { 0.46, 0.18, 0.52 }, c = C_NAVY, tint = "primary" },
			-- Three crisp ivory claws
			{ p = { -0.14, -0.36, -0.36 }, sz = { 0.10, 0.14, 0.22 }, c = C_IVORY, tint = "keep" },
			{ p = { 0.00, -0.36, -0.38 }, sz = { 0.10, 0.14, 0.24 }, c = C_IVORY, tint = "keep" },
			{ p = { 0.14, -0.36, -0.36 }, sz = { 0.10, 0.14, 0.22 }, c = C_IVORY, tint = "keep" },
		}
		-- Golden lightning crystal wrist/calf tuft
		table.insert(voxels, {
			p = { side * 0.24, -0.06, 0.06 },
			sz = { 0.16, 0.42, 0.22 },
			c = C_GOLD,
			m = Enum.Material.Neon,
			r = { -18, 0, side * -28 },
			tint = "keep",
		})
		return voxels
	end

	-- 7. THICK CURVED ARMORED TAIL WITH GOLDEN LIGHTNING TUFTS
	local tail1Voxels: { VoxelSpec } = {
		{ p = { 0, 0.04, 0.40 }, sz = { 0.88, 0.72, 0.94 }, c = C_SLATE, tint = "primary" },
		{ p = { 0, -0.26, 0.40 }, sz = { 0.64, 0.20, 0.86 }, c = C_BELLY, tint = "secondary" },
		{ p = { 0, 0.48, 0.42 }, sz = { 0.18, 0.46, 0.26 }, c = C_GOLD, m = Enum.Material.Neon, r = { -24, 0, 0 }, tint = "keep" },
	}
	local tail2Voxels: { VoxelSpec } = {
		{ p = { 0, 0.18, 0.36 }, sz = { 0.64, 0.56, 0.92 }, c = C_NAVY, r = { 24, 0, 0 }, tint = "primary" },
		{ p = { 0, 0.54, 0.48 }, sz = { 0.20, 0.54, 0.28 }, c = C_GOLD_HI, m = Enum.Material.Neon, r = { -10, 0, 0 }, tint = "keep" },
	}
	local tail3Voxels: { VoxelSpec } = {
		{ p = { 0, 0.38, 0.24 }, sz = { 0.42, 0.40, 0.88 }, c = C_SLATE, r = { 48, 0, 0 }, tint = "primary" },
		{ p = { 0, 0.82, 0.52 }, sz = { 0.24, 0.24, 0.62 }, c = C_NAVY, r = { 62, 0, 0 }, tint = "primary" },
		-- Golden lightning crystal tail plume
		{ p = { -0.20, 0.62, 0.36 }, sz = { 0.16, 0.52, 0.24 }, c = C_GOLD, m = Enum.Material.Neon, r = { 34, 0, 26 }, tint = "keep" },
		{ p = { 0.20, 0.62, 0.36 }, sz = { 0.16, 0.52, 0.24 }, c = C_GOLD, m = Enum.Material.Neon, r = { 34, 0, -26 }, tint = "keep" },
	}

	local torso = session:AddBone("Torso", Vector3.new(0, 1.18, 0), torsoVoxels)
	local bow = session:AddBone("BowRibbon", Vector3.new(0, 1.16, -1.16), chestCoreVoxels)
	local neck = session:AddBone("Neck", Vector3.new(0, 1.66, -0.84), neckVoxels)
	local head = session:AddBone("Head", Vector3.new(0, 2.34, -1.14), headVoxels)
	local earL = session:AddBone("EarL", Vector3.new(-0.48, 2.48, -0.86), makeHeadFin(-1))
	local earR = session:AddBone("EarR", Vector3.new(0.48, 2.48, -0.86), makeHeadFin(1))

	local legFL = session:AddBone("LegFL", Vector3.new(-0.62, 0.44, -0.68), makeDrakeLeg(-1, false))
	local legFR = session:AddBone("LegFR", Vector3.new(0.62, 0.44, -0.68), makeDrakeLeg(1, false))
	local legBL = session:AddBone("LegBL", Vector3.new(-0.64, 0.44, 0.68), makeDrakeLeg(-1, true))
	local legBR = session:AddBone("LegBR", Vector3.new(0.64, 0.44, 0.68), makeDrakeLeg(1, true))

	local tail1 = session:AddBone("Tail1", Vector3.new(0, 1.14, 0.98), tail1Voxels)
	local tail2 = session:AddBone("Tail2", Vector3.new(0, 1.24, 1.76), tail2Voxels)
	local tail3 = session:AddBone("Tail3", Vector3.new(0, 1.54, 2.46), tail3Voxels)

	if not isStatic then
		session:AttachMotor("RootJoint", session.Root, torso, Vector3.new(0, 1.18, 0))
		session:AttachMotor("BowJoint", torso, bow, Vector3.new(0, 1.16, -1.04))
		session:AttachMotor("NeckJoint", torso, neck, Vector3.new(0, 1.54, -0.78))
		session:AttachMotor("HeadJoint", neck, head, Vector3.new(0, 2.16, -1.02))
		session:AttachMotor("EarLJoint", head, earL, Vector3.new(-0.46, 2.44, -0.88))
		session:AttachMotor("EarRJoint", head, earR, Vector3.new(0.46, 2.44, -0.88))
		session:AttachMotor("LegFLJoint", torso, legFL, Vector3.new(-0.62, 0.86, -0.68))
		session:AttachMotor("LegFRJoint", torso, legFR, Vector3.new(0.62, 0.86, -0.68))
		session:AttachMotor("LegBLJoint", torso, legBL, Vector3.new(-0.64, 0.88, 0.68))
		session:AttachMotor("LegBRJoint", torso, legBR, Vector3.new(0.64, 0.88, 0.68))
		session:AttachMotor("Tail1Joint", torso, tail1, Vector3.new(0, 1.14, 0.94))
		session:AttachMotor("Tail2Joint", tail1, tail2, Vector3.new(0, 1.22, 1.72))
		session:AttachMotor("Tail3Joint", tail2, tail3, Vector3.new(0, 1.50, 2.42))

		VFXPresets.AttachTailTrail(tail3, s, Vector3.new(0, 0.94, 0.66), Vector3.new(0, 0.56, 0.42), C_GOLD_HI, C_VOLT_CYAN, 0.55, "VoltCrystalTailTrail")
		VFXPresets.AttachBodyAura(torso, s, Vector3.new(0, 0.36, 0), "VoltCrystalSparkVFX", { C_GOLD_HI, C_VOLT_CYAN, C_GOLD }, 11, 0.34)
	end

	return session
end

return CosmicPyroRaptor
