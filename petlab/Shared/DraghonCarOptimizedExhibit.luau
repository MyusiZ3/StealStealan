local AssetService = game:GetService("AssetService")
local EncodingService = game:GetService("EncodingService")
local HttpService = game:GetService("HttpService")

local Exhibit = {}
Exhibit.Name = "Slot_05_DraghonCarOptimized"
Exhibit.Origin = CFrame.new(86, 0.8, 84) * CFrame.Angles(0, math.rad(150), 0)

local TEX_CORE_GLOW = "rbxassetid://1360388830"
local TEX_SPARK_STAR = "rbxassetid://14032952906"
local TEX_NOS_FLAME_FLIP = "rbxassetid://12782553831"
local TEX_NOS_SMOKE = "rbxassetid://17087884204"

local C_CORE_WHITE = Color3.fromRGB(255, 232, 255)
local C_EYE_MAGENTA = Color3.fromRGB(255, 68, 240)
local C_VIOLET = Color3.fromRGB(165, 36, 255)

local function resolveMaterial(groupName: string, bucketKey: string): Enum.Material
	-- Keep blocky armor/gold/throne/wing plates crisp flat-shaded SmoothPlastic,
	-- while giving true Neon emission to all crystals (Apex diamond, Celestial engine gems,
	-- Astrolabe amethyst seals, Living nebula, Wing crystals, Wheel runes, Dragon eyes, nozzle core, & sparks).
	if string.find(groupName, "drifting spark", 1, true) or string.sub(bucketKey, 1, 4) == "Neon" then
		return Enum.Material.Neon
	end
	return Enum.Material.SmoothPlastic
end

function Exhibit.Build()
	local data = HttpService:JSONDecode(require(script.Parent.DraghonCarOptimizedGeometry))
	local model = Instance.new("Model")
	model.Name = Exhibit.Name
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic

	local origin = Exhibit.Origin
	for name, group in pairs(data) do
		local assembly = Instance.new("Model")
		assembly.Name = name
		for bucketKey, payload in pairs(group.b) do
			local buf = EncodingService:Base64Decode(buffer.fromstring(payload))
			local n = buffer.readu32(buf, 0)
			local edit = assert(AssetService:CreateEditableMesh())
			local ids = {}
			local rawPos = {}
			local colors = {}
			local normals = {}
			local lo, hi = Vector3.one * math.huge, -Vector3.one * math.huge
			for i = 0, n - 1 do
				local at = 4 + 6 * i
				local v = Vector3.new(
					buffer.readi16(buf, at),
					buffer.readi16(buf, at + 2),
					buffer.readi16(buf, at + 4)
				) / 1000
				lo = lo:Min(v)
				hi = hi:Max(v)
				rawPos[i] = v
				ids[i] = edit:AddVertex(v)
			end
			local center = (lo + hi) / 2
			for i = 0, n - 1 do
				edit:SetPosition(ids[i], rawPos[i] - center)
			end
			for at = 4 + 6 * n, buffer.len(buf) - 9, 9 do
				local i0 = buffer.readu16(buf, at)
				local i1 = buffer.readu16(buf, at + 2)
				local i2 = buffer.readu16(buf, at + 4)
				local face = edit:AddTriangle(ids[i0], ids[i1], ids[i2])

				-- Force razor-sharp flat face normals per triangle so 90-deg blocky voxel edges never smooth-shade
				local p0, p1, p2 = rawPos[i0], rawPos[i1], rawPos[i2]
				local fn = (p1 - p0):Cross(p2 - p0)
				if fn.Magnitude > 1e-6 then
					fn = fn.Unit
					local nKey = string.format("%d,%d,%d", math.round(fn.X * 100), math.round(fn.Y * 100), math.round(fn.Z * 100))
					local nid = normals[nKey]
					if not nid then
						nid = edit:AddNormal(fn)
						normals[nKey] = nid
					end
					edit:SetFaceNormals(face, { nid, nid, nid })
				end

				local r, g, b = buffer.readu8(buf, at + 6), buffer.readu8(buf, at + 7), buffer.readu8(buf, at + 8)
				local key = r * 65536 + g * 256 + b
				colors[key] = colors[key] or edit:AddColor(Color3.fromRGB(r, g, b), 1)
				local cid = colors[key]
				edit:SetFaceColors(face, { cid, cid, cid })
			end
			local result, content = AssetService:CreateDataModelContentAsync(Content.fromObject(edit))
			assert(result == Enum.CreateContentResult.Success, tostring(result))
			local part = AssetService:CreateMeshPartAsync(content, { CollisionFidelity = Enum.CollisionFidelity.Box })
			edit:Destroy()
			part.Name = bucketKey
			part.Color = Color3.new(1, 1, 1)
			part.Material = resolveMaterial(name, bucketKey)
			part.Reflectance = 0
			part.Anchored = true
			part.DoubleSided = true
			part.CanCollide = false
			part.CanTouch = false
			part.CFrame = origin * CFrame.new(center)
			part.Parent = assembly
		end
		assembly.WorldPivot = origin * CFrame.new(table.unpack(group.p))
		assembly.Parent = model
	end

	-- Fierce Glowing Dragon Eyes (PointLight + predator eye glare + rising eye ember wisps)
	local eyeFolder = Instance.new("Folder")
	eyeFolder.Name = "DragonEyesGlow"
	eyeFolder.Parent = model

	local eyeOffsets = {
		{ tag = "L", pos = Vector3.new(-0.944, 2.307, 5.96) },
		{ tag = "R", pos = Vector3.new(0.944, 2.307, 5.96) },
	}
	for _, info in ipairs(eyeOffsets) do
		local eyeNode = Instance.new("Part")
		eyeNode.Name = "EyeGlow_" .. info.tag
		eyeNode.Size = Vector3.new(0.18, 0.14, 0.14)
		eyeNode.Transparency = 1
		eyeNode.Anchored = true
		eyeNode.CanCollide = false
		eyeNode.CanTouch = false
		-- Rotate 180 deg so NormalId.Back points backward along -Z (streaming wisps off the eyes)
		eyeNode.CFrame = origin * CFrame.new(info.pos) * CFrame.Angles(0, math.pi, 0)
		eyeNode.Parent = eyeFolder

		local eyeLight = Instance.new("PointLight")
		eyeLight.Name = "DragonEyeLight"
		eyeLight.Color = C_EYE_MAGENTA
		eyeLight.Brightness = 3.6
		eyeLight.Range = 7.5
		eyeLight.Shadows = false
		eyeLight.Parent = eyeNode

		local glareGui = Instance.new("BillboardGui")
		glareGui.Name = "EyeGlare"
		glareGui.Size = UDim2.fromScale(1.45, 0.72)
		glareGui.AlwaysOnTop = false
		glareGui.MaxDistance = 120
		glareGui.LightInfluence = 0
		glareGui.Brightness = 2.4
		glareGui.Parent = eyeNode

		local glareImg = Instance.new("ImageLabel")
		glareImg.Size = UDim2.fromScale(1, 1)
		glareImg.BackgroundTransparency = 1
		glareImg.Image = TEX_CORE_GLOW
		glareImg.ImageColor3 = C_EYE_MAGENTA
		glareImg.ImageTransparency = 0.18
		glareImg.Parent = glareGui

		local coreImg = Instance.new("ImageLabel")
		coreImg.Size = UDim2.fromScale(0.55, 0.42)
		coreImg.AnchorPoint = Vector2.new(0.5, 0.5)
		coreImg.Position = UDim2.fromScale(0.5, 0.5)
		coreImg.BackgroundTransparency = 1
		coreImg.Image = TEX_CORE_GLOW
		coreImg.ImageColor3 = C_CORE_WHITE
		coreImg.ImageTransparency = 0.12
		coreImg.Parent = glareGui

		local eyeAtt = Instance.new("Attachment")
		eyeAtt.Name = "EyeEmberAttachment"
		eyeAtt.Parent = eyeNode

		local eyeWisps = Instance.new("ParticleEmitter")
		eyeWisps.Name = "EyeEmberVFX"
		eyeWisps.Texture = TEX_SPARK_STAR
		eyeWisps.EmissionDirection = Enum.NormalId.Back
		eyeWisps.Rate = 8
		eyeWisps.Lifetime = NumberRange.new(0.24, 0.44)
		eyeWisps.Speed = NumberRange.new(1.2, 2.8)
		eyeWisps.SpreadAngle = Vector2.new(26, 20)
		eyeWisps.Acceleration = Vector3.new(0, 2.2, 0)
		eyeWisps.LightEmission = 1
		eyeWisps.LightInfluence = 0
		eyeWisps.Brightness = 2.0
		eyeWisps.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, C_CORE_WHITE),
			ColorSequenceKeypoint.new(0.4, C_EYE_MAGENTA),
			ColorSequenceKeypoint.new(1, C_VIOLET),
		})
		eyeWisps.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.22),
			NumberSequenceKeypoint.new(0.6, 0.12),
			NumberSequenceKeypoint.new(1, 0),
		})
		eyeWisps.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.05),
			NumberSequenceKeypoint.new(1, 1),
		})
		eyeWisps.Enabled = true
		eyeWisps.Parent = eyeAtt
	end

	-- Crystal Core Emission Light (casts violet glow from Apex diamond / Astrolabe / Engine crystals onto nearby blocky surfaces)
	local crystalLightNode = Instance.new("Part")
	crystalLightNode.Name = "CrystalCoreGlow"
	crystalLightNode.Size = Vector3.new(0.2, 0.2, 0.2)
	crystalLightNode.Transparency = 1
	crystalLightNode.Anchored = true
	crystalLightNode.CanCollide = false
	crystalLightNode.CanTouch = false
	crystalLightNode.CFrame = origin * CFrame.new(0, 4.35, -4.05)
	crystalLightNode.Parent = model

	local crystalLight = Instance.new("PointLight")
	crystalLight.Name = "CrystalEmissionLight"
	crystalLight.Color = Color3.fromRGB(185, 65, 255)
	crystalLight.Brightness = 2.4
	crystalLight.Range = 13
	crystalLight.Shadows = false
	crystalLight.Parent = crystalLightNode

	-- Rear Boost Exhaust VFX: 1 wide unified jet tucked inside the single wide slot nozzle (no split/gap!)
	local boostRig = Instance.new("Part")
	boostRig.Name = "BoostExhaustVFX"
	boostRig.Size = Vector3.new(2.75, 0.68, 0.35)
	boostRig.Transparency = 1
	boostRig.Anchored = true
	boostRig.CanCollide = false
	boostRig.CanTouch = false
	-- Tucked inside nozzle mouth (nozzle Z=[-6.57..-5.24], emitter at Z=-5.75) so flame emerges seamlessly from inside.
	-- Oriented 180 deg around Y so NormalId.Back emits cleanly out the rear nozzle (-Z in car space).
	boostRig.CFrame = origin * CFrame.new(0, 1.60, -5.75) * CFrame.Angles(0, math.pi, 0)
	boostRig.Parent = model

	local boostLight = Instance.new("PointLight")
	boostLight.Name = "BoostExhaustLight"
	boostLight.Color = Color3.fromRGB(255, 145, 72)
	boostLight.Brightness = 3.4
	boostLight.Range = 15
	boostLight.Shadows = false
	boostLight.Parent = boostRig

	local streaks = Instance.new("ParticleEmitter")
	streaks.Name = "HighSpeedStreaks"
	streaks.Texture = TEX_CORE_GLOW
	streaks.Orientation = Enum.ParticleOrientation.VelocityParallel
	streaks.Squash = NumberSequence.new(1.15)
	streaks.EmissionDirection = Enum.NormalId.Back
	streaks.Rate = 28
	streaks.Lifetime = NumberRange.new(0.24, 0.44)
	streaks.Speed = NumberRange.new(15, 28)
	streaks.SpreadAngle = Vector2.new(16, 10)
	streaks.LightEmission = 1
	streaks.LightInfluence = 0
	streaks.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, C_CORE_WHITE),
		ColorSequenceKeypoint.new(0.45, C_EYE_MAGENTA),
		ColorSequenceKeypoint.new(1, C_VIOLET),
	})
	streaks.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.42),
		NumberSequenceKeypoint.new(1, 0),
	})
	streaks.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.08),
		NumberSequenceKeypoint.new(1, 1),
	})
	streaks.Enabled = true
	streaks.Parent = boostRig

	local boostBurst = Instance.new("ParticleEmitter")
	boostBurst.Name = "BoostEnergyBurst"
	boostBurst.Texture = TEX_CORE_GLOW
	boostBurst.EmissionDirection = Enum.NormalId.Back
	boostBurst.Rate = 0
	boostBurst.Lifetime = NumberRange.new(0.32, 0.62)
	boostBurst.Speed = NumberRange.new(16, 34)
	boostBurst.SpreadAngle = Vector2.new(45, 35)
	boostBurst.Drag = 2.8
	boostBurst.LightEmission = 1
	boostBurst.LightInfluence = 0
	boostBurst.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, C_CORE_WHITE),
		ColorSequenceKeypoint.new(0.35, C_EYE_MAGENTA),
		ColorSequenceKeypoint.new(1, C_VIOLET),
	})
	boostBurst.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1.05),
		NumberSequenceKeypoint.new(0.5, 0.65),
		NumberSequenceKeypoint.new(1, 0),
	})
	boostBurst.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.05),
		NumberSequenceKeypoint.new(1, 1),
	})
	boostBurst.Parent = boostRig

	-- Single wide NOS Afterburner Flame Jet spanning the full single-slot nozzle width
	local flame = Instance.new("ParticleEmitter")
	flame.Name = "NOSBoostFlame"
	flame.Texture = TEX_NOS_FLAME_FLIP
	flame.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4
	flame.FlipbookMode = Enum.ParticleFlipbookMode.OneShot
	flame.FlipbookFramerate = NumberRange.new(1, 1)
	flame.EmissionDirection = Enum.NormalId.Back
	flame.Orientation = Enum.ParticleOrientation.VelocityParallel
	flame.Rotation = NumberRange.new(-90, -90)
	flame.LockedToPart = true
	flame.Rate = 55
	flame.Lifetime = NumberRange.new(0.50, 0.65)
	flame.Speed = NumberRange.new(10, 14)
	flame.SpreadAngle = Vector2.new(8, 6)
	flame.LightEmission = 0.92
	flame.LightInfluence = 0
	flame.Brightness = 1.25
	flame.ZOffset = 1.0
	flame.Color = ColorSequence.new(Color3.new(1, 1, 1))
	flame.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1.05),
		NumberSequenceKeypoint.new(0.35, 2.75),
		NumberSequenceKeypoint.new(1, 3.85),
	})
	flame.Squash = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.35),
		NumberSequenceKeypoint.new(1, 2.35),
	})
	flame.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.78, 0),
		NumberSequenceKeypoint.new(1, 1),
	})
	flame.Enabled = true
	flame.Parent = boostRig

	-- Single wide turbulent exhaust smoke plume matching the nozzle slot
	local smoke = Instance.new("ParticleEmitter")
	smoke.Name = "NOSBoostSmoke"
	smoke.Texture = TEX_NOS_SMOKE
	smoke.EmissionDirection = Enum.NormalId.Back
	smoke.Orientation = Enum.ParticleOrientation.FacingCamera
	smoke.Rotation = NumberRange.new(-360, 360)
	smoke.LockedToPart = false
	smoke.Rate = 34
	smoke.Lifetime = NumberRange.new(0.55, 0.82)
	smoke.Speed = NumberRange.new(16, 22)
	smoke.SpreadAngle = Vector2.new(12, 10)
	smoke.Drag = 1.4
	smoke.LightEmission = 0
	smoke.LightInfluence = 0
	smoke.ZOffset = 0
	smoke.Color = ColorSequence.new(Color3.fromRGB(122, 122, 122))
	smoke.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1.75),
		NumberSequenceKeypoint.new(1, 2.65),
	})
	smoke.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.65),
		NumberSequenceKeypoint.new(0.12, 0.14),
		NumberSequenceKeypoint.new(0.55, 0.20),
		NumberSequenceKeypoint.new(1, 1),
	})
	smoke.Enabled = true
	smoke.Parent = boostRig

	-- Add clear floating showroom placard above the slot
	local signPart = Instance.new("Part")
	signPart.Name = "SlotSign"
	signPart.Size = Vector3.new(0.2, 0.2, 0.2)
	signPart.Transparency = 1
	signPart.Anchored = true
	signPart.CanCollide = false
	signPart.CanTouch = false
	signPart.CFrame = origin * CFrame.new(0, 9.4, 0)
	signPart.Parent = model

	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(260, 46)
	bb.AlwaysOnTop = false
	bb.MaxDistance = 120
	bb.Parent = signPart

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.BackgroundColor3 = Color3.fromRGB(18, 12, 34)
	lbl.BackgroundTransparency = 0.2
	lbl.Text = "SLOT 05 • Draghon_Car_Optimized (GLB)"
	lbl.TextColor3 = Color3.fromRGB(255, 206, 92)
	lbl.Font = Enum.Font.GothamBold
	lbl.TextScaled = true
	lbl.Parent = bb
	Instance.new("UICorner", lbl).CornerRadius = UDim.new(0, 8)
	local st = Instance.new("UIStroke", lbl)
	st.Color = Color3.fromRGB(178, 72, 255)
	st.Thickness = 2

	return model
end

return Exhibit
