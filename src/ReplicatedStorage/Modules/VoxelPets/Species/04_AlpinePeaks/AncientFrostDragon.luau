--!strict
-- AncientFrostDragon.luau
-- Primordial Winter Apex: Ancient Frost Dragon — Sinuous Eastern Frost Serpent with Sculpted White-Ice Snout,
-- Roaring Fanged Maw & Icicle Beard, Branching Glacier Antlers, Flowing Cyan Whiskers, Cobalt/Sapphire Scales,
-- Glowing Star-Crystal Flanks, Swept Dorsal Ice Spines, 4 Ice-Clawed Limbs & Radiating Crystal Fan Tail.

local VoxelPetsRoot = game:GetService("ReplicatedStorage").Modules.VoxelPets
local RigCore = require(VoxelPetsRoot.RigCore)
local VFXPresets = require(VoxelPetsRoot.VFXPresets)

type VoxelSpec = RigCore.VoxelSpec

local C_FROST_WHITE = Color3.fromRGB(238, 248, 255)
local C_ICE_PALE = Color3.fromRGB(164, 224, 255)
local C_GLACIER = Color3.fromRGB(68, 202, 255)
local C_NEON_ICE = Color3.fromRGB(124, 244, 255)
local C_COBALT = Color3.fromRGB(36, 110, 232)
local C_ROYAL = Color3.fromRGB(22, 66, 176)
local C_MAW_DARK = Color3.fromRGB(14, 26, 56)

local AncientFrostDragon = {
	Id = "AncientFrostDragon",
	DisplayName = "Ancient Frost Dragon",
	Archetype = "EasternSerpent" :: RigCore.ArchetypeId,
	VisualStyle = "Voxel" :: "Voxel",
	DefaultScale = 1.42,
	AccentColor = C_GLACIER,
}

function AncientFrostDragon.Build(s: number, ctx: RigCore.MutContext, isStatic: boolean, model: Model): RigCore.RigSession
	local session = RigCore.CreateSession(model, s, ctx, isStatic, Vector3.new(1.20, 1.06, 2.56), C_COBALT)

	-- 1. SINUOUS ARMORED FROST TORSO (Hub Y = 0.96)
	local torsoVoxels: { VoxelSpec } = {
		{ p = { 0, 0.08, 0.00 }, sz = { 0.92, 0.72, 2.30 }, c = C_COBALT, tint = "primary" },
		{ p = { 0, 0.30, -0.06 }, sz = { 0.72, 0.34, 2.12 }, c = C_ROYAL, tint = "primary" },
		-- Layered snow-white segmented belly plates (staggered slightly for voxel step)
		{ p = { 0, -0.32, -0.58 }, sz = { 0.76, 0.24, 0.96 }, c = C_FROST_WHITE, tint = "secondary" },
		{ p = { 0, -0.30, 0.46 }, sz = { 0.72, 0.22, 1.12 }, c = C_ICE_PALE, tint = "secondary" },
	}
	-- Swept-back glacier-crystal dorsal spines along spine
	for i = 0, 4 do
		local zOff = -0.84 + i * 0.44
		local isTall = (i % 2 == 0)
		table.insert(torsoVoxels, {
			p = { 0, 0.64, zOff },
			sz = { 0.20, if isTall then 0.56 else 0.44, 0.28 },
			c = if isTall then C_GLACIER else C_ICE_PALE,
			r = { -36, 0, 0 },
			tint = "secondary",
		})
		table.insert(torsoVoxels, {
			p = { 0, 0.80, zOff + 0.14 },
			sz = { 0.12, 0.26, 0.16 },
			c = C_NEON_ICE,
			m = Enum.Material.Neon,
			r = { -40, 0, 0 },
			tint = "keep",
		})
	end
	-- Glowing cyan frost-star gems dotted along cobalt flanks (cleanly protruding outside X=±0.46)
	for _, side in ipairs({ -1, 1 }) do
		for _, zGem in ipairs({ -0.68, 0.04, 0.74 }) do
			table.insert(torsoVoxels, {
				p = { side * 0.49, 0.08, zGem },
				sz = { 0.08, 0.18, 0.18 },
				c = C_NEON_ICE,
				m = Enum.Material.Neon,
				r = { 45, 0, 0 },
				tint = "keep",
			})
		end
		-- Floating miniature diamond frost shards orbiting flanks
		table.insert(torsoVoxels, {
			p = { side * 1.04, 0.28, -0.22 },
			sz = { 0.16, 0.24, 0.16 },
			c = C_NEON_ICE,
			m = Enum.Material.Neon,
			r = { 24, 30, 45 },
			allowFloat = true,
			tint = "keep",
		})
	end

	-- 2. ARCHED SCALED NECK WITH FROST-WHITE THROAT & ICE MANE
	local neckVoxels: { VoxelSpec } = {
		{ p = { 0, 0.16, 0.00 }, sz = { 0.74, 0.76, 0.78 }, c = C_COBALT, tint = "primary" },
		{ p = { 0, 0.56, -0.14 }, sz = { 0.46, 0.34, 0.46 }, c = C_ROYAL, tint = "primary" },
		{ p = { 0, 0.08, -0.34 }, sz = { 0.58, 0.66, 0.22 }, c = C_FROST_WHITE, tint = "secondary" },
		{ p = { 0, 0.34, 0.42 }, sz = { 0.22, 0.56, 0.28 }, c = C_GLACIER, r = { -32, 0, 0 }, tint = "secondary" },
		{ p = { 0, 0.60, 0.50 }, sz = { 0.14, 0.36, 0.18 }, c = C_NEON_ICE, m = Enum.Material.Neon, r = { -38, 0, 0 }, tint = "keep" },
	}

	-- 3. SCULPTED ANCIENT FROST DRAGON HEAD (Front/Side/Back Turnaround Match)
	local headVoxels: { VoxelSpec } = {
		-- Main snow-white cranium & raised sculpted brow bridge
		{ p = { 0, 0.14, 0.00 }, sz = { 0.86, 0.64, 0.90 }, c = C_FROST_WHITE, tint = "primary" },
		{ p = { 0, 0.40, 0.02 }, sz = { 0.62, 0.22, 0.76 }, c = C_ICE_PALE, tint = "secondary" },
		-- Elongated blocky frost dragon snout + upturned nose tip
		{ p = { 0, 0.08, -0.66 }, sz = { 0.56, 0.34, 0.64 }, c = C_FROST_WHITE, tint = "primary" },
		{ p = { 0, 0.18, -0.96 }, sz = { 0.38, 0.20, 0.22 }, c = C_ICE_PALE, tint = "secondary" },
		-- Roaring open dark-blue maw cavity
		{ p = { 0, -0.12, -0.58 }, sz = { 0.42, 0.22, 0.54 }, c = C_MAW_DARK, tint = "keep" },
		-- Articulated-look lower white jaw + signature icicle chin beard
		{ p = { 0, -0.28, -0.54 }, sz = { 0.48, 0.16, 0.66 }, c = C_FROST_WHITE, r = { 14, 0, 0 }, tint = "primary" },
		{ p = { 0, -0.46, -0.78 }, sz = { 0.16, 0.32, 0.16 }, c = C_ICE_PALE, r = { 18, 0, 0 }, tint = "secondary" },
		{ p = { 0, -0.58, -0.74 }, sz = { 0.10, 0.22, 0.10 }, c = C_NEON_ICE, m = Enum.Material.Neon, r = { 10, 0, 0 }, tint = "keep" },
		-- Central crown ice-crest
		{ p = { 0, 0.56, 0.28 }, sz = { 0.20, 0.48, 0.32 }, c = C_GLACIER, r = { -34, 0, 0 }, tint = "secondary" },
	}
	for _, side in ipairs({ -1, 1 }) do
		-- Glowing neon-cyan slit eyes recessed under icy white brow ridge
		table.insert(headVoxels, { p = { side * 0.44, 0.16, -0.32 }, sz = { 0.09, 0.14, 0.24 }, c = C_NEON_ICE, m = Enum.Material.Neon, tint = "keep" })
		table.insert(headVoxels, { p = { side * 0.42, 0.30, -0.30 }, sz = { 0.14, 0.12, 0.38 }, c = C_FROST_WHITE, r = { 12, 0, side * -12 }, tint = "primary" })
		-- Sharp white voxel fangs (staggered inside mouth without coplanar planes)
		table.insert(headVoxels, { p = { side * 0.20, -0.07, -0.84 }, sz = { 0.07, 0.13, 0.08 }, c = C_FROST_WHITE, tint = "keep" })
		table.insert(headVoxels, { p = { side * 0.17, -0.20, -0.76 }, sz = { 0.06, 0.11, 0.07 }, c = C_FROST_WHITE, tint = "keep" })
		-- Tall branching glacier-crystal antlers (V-spread matching Front & Side View!)
		table.insert(headVoxels, { p = { side * 0.28, 0.62, 0.16 }, sz = { 0.16, 0.68, 0.18 }, c = C_FROST_WHITE, r = { -30, 0, side * -18 }, tint = "primary" })
		table.insert(headVoxels, { p = { side * 0.48, 1.06, 0.48 }, sz = { 0.14, 0.68, 0.16 }, c = C_GLACIER, m = Enum.Material.Neon, r = { -38, 0, side * -24 }, tint = "keep" })
		table.insert(headVoxels, { p = { side * 0.46, 0.80, 0.12 }, sz = { 0.11, 0.38, 0.12 }, c = C_NEON_ICE, m = Enum.Material.Neon, r = { -10, 0, side * -34 }, tint = "keep" })
		-- Iconic long curved cyan dragon whiskers streaming outward & back from snout
		table.insert(headVoxels, { p = { side * 0.56, -0.06, -0.62 }, sz = { 0.62, 0.07, 0.07 }, c = C_GLACIER, m = Enum.Material.Neon, r = { 0, side * 32, side * -12 }, tint = "keep" })
		table.insert(headVoxels, { p = { side * 0.88, -0.24, -0.24 }, sz = { 0.07, 0.07, 0.72 }, c = C_NEON_ICE, m = Enum.Material.Neon, r = { -16, side * 22, 0 }, tint = "keep" })
	end

	-- 4. RADIATING FROST CHEEK-MANE CRYSTAL SPIKES (EarL / EarR so they flare dynamically!)
	local function makeFrostMane(side: number): { VoxelSpec }
		return {
			{ p = { side * 0.18, 0.18, 0.20 }, sz = { 0.20, 0.36, 0.66 }, c = C_ICE_PALE, r = { 18, side * -22, side * -24 }, tint = "secondary" },
			{ p = { side * 0.30, 0.32, 0.52 }, sz = { 0.16, 0.26, 0.56 }, c = C_GLACIER, m = Enum.Material.Neon, r = { 26, side * -26, side * -28 }, tint = "keep" },
			{ p = { side * 0.22, -0.08, 0.28 }, sz = { 0.16, 0.24, 0.54 }, c = C_COBALT, r = { 4, side * -28, side * -36 }, tint = "primary" },
		}
	end

	-- 5. FOUR SHORT ICE-CLAWED DRAGON LIMBS (Hub Y = 0.42 -> sole bottom = 0.42 - 0.34 - 0.08 = 0.00)
	local function makeFrostClaw(): { VoxelSpec }
		return {
			{ p = { 0, 0.14, 0.00 }, sz = { 0.34, 0.46, 0.34 }, c = C_COBALT, tint = "primary" },
			{ p = { 0, -0.14, -0.01 }, sz = { 0.28, 0.30, 0.26 }, c = C_ICE_PALE, tint = "secondary" },
			{ p = { 0, -0.34, -0.06 }, sz = { 0.36, 0.16, 0.38 }, c = C_FROST_WHITE, tint = "secondary" },
			{ p = { -0.12, -0.35, -0.30 }, sz = { 0.08, 0.12, 0.18 }, c = C_NEON_ICE, m = Enum.Material.Neon, tint = "keep" },
			{ p = { 0.00, -0.35, -0.32 }, sz = { 0.08, 0.12, 0.20 }, c = C_NEON_ICE, m = Enum.Material.Neon, tint = "keep" },
			{ p = { 0.12, -0.35, -0.30 }, sz = { 0.08, 0.12, 0.18 }, c = C_NEON_ICE, m = Enum.Material.Neon, tint = "keep" },
		}
	end

	-- 6. SINUOUS 3-SEGMENT FROST TAIL + RADIATING ICE-CRYSTAL FAN (Side & Back View Match!)
	local tail1Voxels: { VoxelSpec } = {
		{ p = { 0, 0.02, 0.42 }, sz = { 0.74, 0.60, 1.00 }, c = C_COBALT, tint = "primary" },
		{ p = { 0, -0.24, 0.42 }, sz = { 0.56, 0.18, 0.92 }, c = C_ICE_PALE, tint = "secondary" },
		{ p = { 0, 0.48, 0.44 }, sz = { 0.18, 0.52, 0.28 }, c = C_GLACIER, r = { -34, 0, 0 }, tint = "secondary" },
		{ p = { 0, 0.64, 0.58 }, sz = { 0.12, 0.28, 0.16 }, c = C_NEON_ICE, m = Enum.Material.Neon, r = { -38, 0, 0 }, tint = "keep" },
	}
	local tail2Voxels: { VoxelSpec } = {
		{ p = { 0, 0.04, 0.42 }, sz = { 0.54, 0.46, 0.96 }, c = C_ROYAL, tint = "primary" },
		{ p = { 0, -0.18, 0.42 }, sz = { 0.40, 0.14, 0.88 }, c = C_FROST_WHITE, tint = "secondary" },
		{ p = { 0, 0.44, 0.44 }, sz = { 0.16, 0.56, 0.26 }, c = C_GLACIER, m = Enum.Material.Neon, r = { -32, 0, 0 }, tint = "keep" },
		-- Floating miniature frost shard near tail sweep
		{ p = { 0.72, 0.34, 0.52 }, sz = { 0.14, 0.22, 0.14 }, c = C_NEON_ICE, m = Enum.Material.Neon, r = { 30, 18, 45 }, allowFloat = true, tint = "keep" },
	}
	local tail3Voxels: { VoxelSpec } = {
		{ p = { 0, 0.04, 0.32 }, sz = { 0.36, 0.32, 0.78 }, c = C_COBALT, tint = "primary" },
		-- Signature wide radiating ice-crystal fan tail (5 crystalline blades matching Side & Back Views!)
		{ p = { 0, 0.18, 0.92 }, sz = { 0.20, 0.36, 0.96 }, c = C_NEON_ICE, m = Enum.Material.Neon, r = { 16, 0, 0 }, tint = "keep" },
		{ p = { 0, 0.48, 0.78 }, sz = { 0.18, 0.30, 0.86 }, c = C_GLACIER, m = Enum.Material.Neon, r = { 42, 0, 0 }, tint = "keep" },
		{ p = { 0, -0.16, 0.82 }, sz = { 0.18, 0.26, 0.76 }, c = C_ICE_PALE, r = { -18, 0, 0 }, tint = "secondary" },
		{ p = { -0.34, 0.10, 0.86 }, sz = { 0.16, 0.26, 0.84 }, c = C_GLACIER, r = { 12, -26, 0 }, tint = "secondary" },
		{ p = { 0.34, 0.10, 0.86 }, sz = { 0.16, 0.26, 0.84 }, c = C_GLACIER, r = { 12, 26, 0 }, tint = "secondary" },
		{ p = { -0.54, -0.02, 0.74 }, sz = { 0.14, 0.20, 0.64 }, c = C_ICE_PALE, r = { 4, -44, 0 }, tint = "secondary" },
		{ p = { 0.54, -0.02, 0.74 }, sz = { 0.14, 0.20, 0.64 }, c = C_ICE_PALE, r = { 4, 44, 0 }, tint = "secondary" },
	}

	local torso = session:AddBone("Torso", Vector3.new(0, 0.96, 0), torsoVoxels)
	local neck = session:AddBone("Neck", Vector3.new(0, 1.32, -1.16), neckVoxels)
	local head = session:AddBone("Head", Vector3.new(0, 1.84, -1.66), headVoxels)
	local earL = session:AddBone("EarL", Vector3.new(-0.42, 1.98, -1.32), makeFrostMane(-1))
	local earR = session:AddBone("EarR", Vector3.new(0.42, 1.98, -1.32), makeFrostMane(1))

	local legFL = session:AddBone("LegFL", Vector3.new(-0.54, 0.42, -0.78), makeFrostClaw())
	local legFR = session:AddBone("LegFR", Vector3.new(0.54, 0.42, -0.78), makeFrostClaw())
	local legBL = session:AddBone("LegBL", Vector3.new(-0.54, 0.42, 0.76), makeFrostClaw())
	local legBR = session:AddBone("LegBR", Vector3.new(0.54, 0.42, 0.76), makeFrostClaw())

	local tail1 = session:AddBone("Tail1", Vector3.new(0, 0.94, 1.12), tail1Voxels)
	local tail2 = session:AddBone("Tail2", Vector3.new(0, 0.96, 2.00), tail2Voxels)
	local tail3 = session:AddBone("Tail3", Vector3.new(0, 1.00, 2.86), tail3Voxels)

	if not isStatic then
		session:AttachMotor("RootJoint", session.Root, torso, Vector3.new(0, 0.96, 0))
		session:AttachMotor("NeckJoint", torso, neck, Vector3.new(0, 1.18, -1.04))
		session:AttachMotor("HeadJoint", neck, head, Vector3.new(0, 1.70, -1.48))
		session:AttachMotor("EarLJoint", head, earL, Vector3.new(-0.38, 1.96, -1.34))
		session:AttachMotor("EarRJoint", head, earR, Vector3.new(0.38, 1.96, -1.34))
		session:AttachMotor("LegFLJoint", torso, legFL, Vector3.new(-0.54, 0.72, -0.78))
		session:AttachMotor("LegFRJoint", torso, legFR, Vector3.new(0.54, 0.72, -0.78))
		session:AttachMotor("LegBLJoint", torso, legBL, Vector3.new(-0.54, 0.72, 0.76))
		session:AttachMotor("LegBRJoint", torso, legBR, Vector3.new(0.54, 0.72, 0.76))
		session:AttachMotor("Tail1Joint", torso, tail1, Vector3.new(0, 0.94, 1.08))
		session:AttachMotor("Tail2Joint", tail1, tail2, Vector3.new(0, 0.96, 1.96))
		session:AttachMotor("Tail3Joint", tail2, tail3, Vector3.new(0, 1.00, 2.82))

		VFXPresets.AttachTailTrail(tail3, s, Vector3.new(0, 0.56, 1.16), Vector3.new(0, -0.18, 1.10), C_NEON_ICE, C_COBALT, 0.68, "AncientFrostTailTrail")
		VFXPresets.AttachBodyAura(torso, s, Vector3.new(0, 0.34, 0), "AncientFrostCrystalVFX", { C_NEON_ICE, C_GLACIER, C_FROST_WHITE }, 12, 0.36)
	end

	return session
end

return AncientFrostDragon
