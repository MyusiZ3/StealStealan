--!strict
-- BlenderDragonBuilder.luau
-- Builds the Blender-sculpted Primordial Tier Vehicle ("Primordial Void Dragon", Slot_04_BlenderVoidDragon)
-- with clean pedestal stripping, 180-degree front (-Z) alignment, exact vertex-derived wheel radius,
-- server-side template prebuilding/replication (zero client EditableMesh cost), and full modular VFX & SFX.

local AssetService = game:GetService("AssetService")
local EncodingService = game:GetService("EncodingService")
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")

local SoundConfig = require(ReplicatedStorage.Config.SoundConfig)

local BlenderDragonBuilder = {}

export type BuildOptions = {
	forViewport: boolean?,
	lowVFX: boolean?,
}

local TEMPLATE_NAME = "PrimordialBlenderTemplate"

-- Authorized project VFX texture IDs (reused from PrimordialVehicleBuilder / VFXPresets)
local TEX_CORE_GLOW = "rbxassetid://1360388830"
local TEX_SPARK_STAR = "rbxassetid://14032952906"
local TEX_LIGHTNING_BEAM = "rbxassetid://136218893343214"
local TEX_ENERGY_TRAIL = "rbxassetid://80274190343663"
local TEX_NOS_FLAME_FLIP = "rbxassetid://12782553831"
local TEX_NOS_SMOKE = "rbxassetid://17087884204"

local C_GOLD = Color3.fromRGB(255, 194, 48)
local C_CHASSIS = Color3.fromRGB(38, 20, 58)
local C_VIOLET = Color3.fromRGB(165, 36, 255)
local C_MAGENTA = Color3.fromRGB(255, 68, 240)
local C_CORE_WHITE = Color3.fromRGB(255, 234, 255)

local function resolvePartMaterial(groupName: string, bucketKey: string): (Enum.Material, boolean)
	-- Crisp flat-shaded blocky SmoothPlastic for body/gold/wings/throne/wheel rims,
	-- true Neon emission for all crystals (eyes, Apex diamond, Celestial engine gems,
	-- Astrolabe seals, Living nebula, wing crystals, wheel runes, exhaust throat, & sparks).
	if string.find(groupName, "drifting spark", 1, true) or string.sub(bucketKey, 1, 4) == "Neon" then
		return Enum.Material.Neon, true
	end
	return Enum.Material.SmoothPlastic, false
end

local localCachedTemplate: Model? = nil
local localBuildFailed = false
local isBuildingLocal = false

local function makePivotPart(parent: Instance, name: string, pos: Vector3, size: Vector3?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size or Vector3.new(0.32, 0.32, 0.32)
	p.CFrame = CFrame.new(pos)
	p.Color = C_CHASSIS
	p.Material = Enum.Material.SmoothPlastic
	p.Transparency = 1
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	p.CastShadow = false
	p:SetAttribute("BaseTransparency", 1)
	p.Parent = parent
	return p
end

local function makeAtt(parent: Instance, name: string, pos: Vector3): Attachment
	local a = Instance.new("Attachment")
	a.Name = name
	a.Position = pos
	a.Parent = parent
	return a
end

-- Decodes one base64 binary mesh payload into a crisp flat-shaded blocky MeshPart flipped 180 deg around Y (-Z = Front).
-- Returns the MeshPart and its optional max radial distance in the YZ spin plane around wheelPivot.
local function buildMeshPart(
	groupName: string,
	bucketKey: string,
	payload: string,
	wheelPivot: Vector3?
): (MeshPart?, number)
	local buf = EncodingService:Base64Decode(buffer.fromstring(payload))
	local vertCount = buffer.readu32(buf, 0)
	if vertCount == 0 then
		return nil, 0
	end

	-- Decode vertices with proper 180 deg Y-rotation: (x, y, z) -> (-x, y, -z) (det = +1, preserves CCW winding)
	local vx = table.create(vertCount, 0)
	local vy = table.create(vertCount, 0)
	local vz = table.create(vertCount, 0)
	local loX, loY, loZ = math.huge, math.huge, math.huge
	local hiX, hiY, hiZ = -math.huge, -math.huge, -math.huge
	local maxWheelR = 0

	for i = 0, vertCount - 1 do
		local at = 4 + 6 * i
		local x = -buffer.readi16(buf, at) / 1000
		local y = buffer.readi16(buf, at + 2) / 1000
		local z = -buffer.readi16(buf, at + 4) / 1000
		vx[i + 1] = x
		vy[i + 1] = y
		vz[i + 1] = z
		if x < loX then loX = x end
		if y < loY then loY = y end
		if z < loZ then loZ = z end
		if x > hiX then hiX = x end
		if y > hiY then hiY = y end
		if z > hiZ then hiZ = z end
		if wheelPivot then
			local dy = y - wheelPivot.Y
			local dz = z - wheelPivot.Z
			local r = math.sqrt(dy * dy + dz * dz)
			if r > maxWheelR then
				maxWheelR = r
			end
		end
	end

	local triStart = 4 + 6 * vertCount
	local bufLen = buffer.len(buf)
	if bufLen < triStart + 9 then
		return nil, 0
	end

	local center = Vector3.new((loX + hiX) * 0.5, (loY + hiY) * 0.5, (loZ + hiZ) * 0.5)
	local edit = AssetService:CreateEditableMesh()
	if not edit then
		error("AssetService:CreateEditableMesh() returned nil")
	end

	local vidMap = table.create(vertCount, 0)
	for i = 1, vertCount do
		vidMap[i] = edit:AddVertex(Vector3.new(vx[i] - center.X, vy[i] - center.Y, vz[i] - center.Z))
	end

	local colors: { [number]: number } = {}
	local normals: { [string]: number } = {}
	for at = triStart, bufLen - 9, 9 do
		local i0 = buffer.readu16(buf, at) + 1
		local i1 = buffer.readu16(buf, at + 2) + 1
		local i2 = buffer.readu16(buf, at + 4) + 1
		local face = edit:AddTriangle(vidMap[i0], vidMap[i1], vidMap[i2])

		-- Exact per-triangle flat normal keeps every 90-deg blocky voxel edge razor-sharp
		local ax, ay, az = vx[i1] - vx[i0], vy[i1] - vy[i0], vz[i1] - vz[i0]
		local bx, by, bz = vx[i2] - vx[i0], vy[i2] - vy[i0], vz[i2] - vz[i0]
		local fn = Vector3.new(ay * bz - az * by, az * bx - ax * bz, ax * by - ay * bx)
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

		local r = buffer.readu8(buf, at + 6)
		local g = buffer.readu8(buf, at + 7)
		local b = buffer.readu8(buf, at + 8)
		local key = r * 65536 + g * 256 + b
		local colId = colors[key]
		if not colId then
			colId = edit:AddColor(Color3.fromRGB(r, g, b), 1)
			colors[key] = colId
		end
		edit:SetFaceColors(face, { colId, colId, colId })
	end

	local res, content = AssetService:CreateDataModelContentAsync(Content.fromObject(edit))
	if res ~= Enum.CreateContentResult.Success then
		edit:Destroy()
		error("CreateDataModelContentAsync failed: " .. tostring(res))
	end

	local meshPart = AssetService:CreateMeshPartAsync(content, {
		CollisionFidelity = Enum.CollisionFidelity.Box,
	})
	edit:Destroy()

	local matEnum, isNeon = resolvePartMaterial(groupName, bucketKey)
	meshPart.Name = bucketKey
	meshPart.Color = Color3.new(1, 1, 1)
	meshPart.Material = matEnum
	meshPart.Reflectance = 0
	meshPart.Anchored = true
	meshPart.DoubleSided = true
	meshPart.CanCollide = false
	meshPart.CanQuery = false
	meshPart.CanTouch = false
	meshPart.Massless = true
	meshPart.CastShadow = not isNeon
	meshPart.CFrame = CFrame.new(center)
	meshPart:SetAttribute("BaseTransparency", 0)

	return meshPart, maxWheelR
end

local function buildRawTemplate(source: ModuleScript?): Model
	local geomModule = source or script.Parent:WaitForChild("DragonBlenderGeometry")
	local rawJson = require(geomModule) :: string
	local data = HttpService:JSONDecode(rawJson) :: { [string]: { p: { number }, b: { [string]: string } } }

	local root = Instance.new("Model")
	root.Name = TEMPLATE_NAME
	root.ModelStreamingMode = Enum.ModelStreamingMode.Atomic

	local mChassis = Instance.new("Model")
	mChassis.Name = "Chassis"
	mChassis.Parent = root

	local mBody = Instance.new("Model")
	mBody.Name = "Body"
	mBody.Parent = root

	local mRearWings = Instance.new("Model")
	mRearWings.Name = "RearWings"
	mRearWings.Parent = mBody

	local mWheels = Instance.new("Model")
	mWheels.Name = "Wheels"
	mWheels.Parent = root

	local mAnimations = Instance.new("Model")
	mAnimations.Name = "Animations"
	mAnimations.Parent = root

	local mFloating = Instance.new("Model")
	mFloating.Name = "FloatingCrystals"
	mFloating.Parent = mAnimations

	local mBoostRibbons = Instance.new("Model")
	mBoostRibbons.Name = "BoostRibbons"
	mBoostRibbons.Parent = mAnimations

	local mWheelCores = Instance.new("Model")
	mWheelCores.Name = "WheelCores"
	mWheelCores.Parent = mAnimations

	local mEngineCores = Instance.new("Model")
	mEngineCores.Name = "EngineCores"
	mEngineCores.Parent = mAnimations

	local mSuspension = Instance.new("Model")
	mSuspension.Name = "Suspension"
	mSuspension.Parent = mAnimations

	local mEngineCoils = Instance.new("Model")
	mEngineCoils.Name = "EngineCoils"
	mEngineCoils.Parent = mAnimations

	-- Invisible primary root part at chassis center (Y = 1.32), with PivotOffset to ground Y = 0
	local rootPart = makePivotPart(mChassis, "RootPart", Vector3.new(0, 1.32, 0), Vector3.new(3.8, 1.4, 9.0))
	mChassis.PrimaryPart = rootPart
	root.PrimaryPart = rootPart

	local maxWheelRadius = 0
	local exactMinWheelY = math.huge
	local boostIdx = 0

	-- Pre-build all EditableMesh -> MeshPart assets concurrently (6-worker pool) so all 7 Blender vehicles
	-- finish server startup prebuilding ~5-6x faster and never stall client inventory/shop thumbnails.
	type MeshJob = {
		jobKey: string,
		groupName: string,
		bucketKey: string,
		payload: string,
		wheelPivot: Vector3?,
	}
	local meshJobs: { MeshJob } = {}
	for groupName, group in pairs(data) do
		local rawP = group.p
		local piv = Vector3.new(-rawP[1], rawP[2], -rawP[3])
		local wheelPiv: Vector3? = if string.find(groupName, "Runic wheel", 1, true) then piv else nil
		for bucketKey, payload in pairs(group.b) do
			table.insert(meshJobs, {
				jobKey = groupName .. "\0" .. bucketKey,
				groupName = groupName,
				bucketKey = bucketKey,
				payload = payload,
				wheelPivot = wheelPiv,
			})
		end
	end

	local prebuiltParts: { [string]: MeshPart } = {}
	local prebuiltRadii: { [string]: number } = {}
	local totalJobs = #meshJobs
	if totalJobs > 0 then
		local nextJobIdx = 1
		local remaining = totalJobs
		local firstErr: any = nil
		local caller = coroutine.running()
		local yielded = false
		local workerCount = math.min(6, totalJobs)

		for _ = 1, workerCount do
			task.spawn(function()
				while true do
					local idx = nextJobIdx
					if idx > totalJobs then
						break
					end
					nextJobIdx = idx + 1
					local job = meshJobs[idx]
					if firstErr == nil and ReplicatedStorage:GetAttribute("ServerShuttingDown") ~= true then
						local ok, part, rad = pcall(buildMeshPart, job.groupName, job.bucketKey, job.payload, job.wheelPivot)
						if ok then
							if part then
								prebuiltParts[job.jobKey] = part
								prebuiltRadii[job.jobKey] = rad or 0
							end
						elseif firstErr == nil then
							firstErr = part
						end
					elseif firstErr == nil and ReplicatedStorage:GetAttribute("ServerShuttingDown") == true then
						firstErr = "ServerShuttingDown"
					end
					remaining -= 1
					if remaining == 0 and yielded then
						task.spawn(caller)
					end
				end
			end)
		end

		if remaining > 0 then
			yielded = true
			coroutine.yield()
		end
		if firstErr ~= nil then
			for _, p in pairs(prebuiltParts) do
				p:Destroy()
			end
			error(firstErr)
		end
	end

	local function takePrebuiltMesh(groupName: string, bucketKey: string): (MeshPart?, number)
		local k = groupName .. "\0" .. bucketKey
		local p = prebuiltParts[k]
		local r = prebuiltRadii[k] or 0
		prebuiltParts[k] = nil
		return p, r
	end

	for groupName, group in pairs(data) do
		local rawP = group.p
		local piv = Vector3.new(-rawP[1], rawP[2], -rawP[3])

		if string.find(groupName, "Runic wheel", 1, true) then
			local isFront = piv.Z < 0
			local isCenterWheel = math.abs(piv.X) < 0.25
			local isLeft = piv.X < 0
			local wheelName = if isCenterWheel
				then (if isFront then "FrontWheel" else "RearWheel")
				else ((if isFront then "Front" else "Rear") .. (if isLeft then "Left" else "Right"))
			local wMod = Instance.new("Model")
			wMod.Name = wheelName
			wMod:SetAttribute("IsFrontWheel", isFront)
			wMod:SetAttribute("WheelSide", if isCenterWheel then 0 elseif isLeft then -1 else 1)
			wMod.Parent = mWheels

			local wPivot = makePivotPart(wMod, "WheelHub", piv, Vector3.new(0.4, 0.4, 0.4))
			wMod.PrimaryPart = wPivot

			local thisWheelR = 0
			for bucketKey, _ in pairs(group.b) do
				local part, r = takePrebuiltMesh(groupName, bucketKey)
				if part then
					part.Name = wheelName .. "_" .. bucketKey
					if string.sub(bucketKey, 1, 4) == "Neon" then
						part:SetAttribute("MeshWheelCore", true)
					end
					part.Parent = wMod
					if r > thisWheelR then
						thisWheelR = r
					end
				end
			end
			if thisWheelR > maxWheelRadius then
				maxWheelRadius = thisWheelR
			end
			local bottomY = piv.Y - thisWheelR
			if bottomY < exactMinWheelY then
				exactMinWheelY = bottomY
			end
		elseif string.find(groupName, "BogieWheel", 1, true) then
			local bName = string.gsub(groupName, "%s+", "")
			local isLeft = piv.X < 0
			local bMod = Instance.new("Model")
			bMod.Name = bName
			bMod:SetAttribute("IsFrontWheel", false)
			bMod:SetAttribute("IsBogieWheel", true)
			bMod:SetAttribute("WheelSpinMult", 1.65)
			bMod:SetAttribute("WheelSide", if isLeft then -1 else 1)
			bMod.Parent = mWheels

			local bPivot = makePivotPart(bMod, "WheelHub", piv, Vector3.new(0.4, 0.4, 0.4))
			bMod.PrimaryPart = bPivot

			for bucketKey, _ in pairs(group.b) do
				local part = takePrebuiltMesh(groupName, bucketKey)
				if part then
					part.Name = bName .. "_" .. bucketKey
					if string.sub(bucketKey, 1, 4) == "Neon" then
						part:SetAttribute("MeshWheelCore", true)
					end
					part.Parent = bMod
				end
			end
		elseif string.find(groupName, "WheelCore", 1, true) then
			local isFront = piv.Z < 0
			local isLeft = piv.X < 0
			local coreName = (if isFront then "Front" else "Rear") .. (if isLeft then "Left" else "Right")
			local cMod = Instance.new("Model")
			cMod.Name = coreName
			cMod:SetAttribute("IsFrontWheel", isFront)
			cMod:SetAttribute("WheelSide", if isLeft then -1 else 1)
			cMod.Parent = mWheelCores

			local cPivot = makePivotPart(cMod, "CoreHub", piv, Vector3.new(0.32, 0.32, 0.32))
			cMod.PrimaryPart = cPivot

			for bucketKey, _ in pairs(group.b) do
				local part = takePrebuiltMesh(groupName, bucketKey)
				if part then
					part.Name = coreName .. "_Core_" .. bucketKey
					if string.sub(bucketKey, 1, 4) == "Neon" then
						part:SetAttribute("MeshWheelCore", true)
					end
					part.Parent = cMod
				end
			end
		elseif string.find(groupName, "EngineCore", 1, true) then
			local isLeft = piv.X < 0
			local eName = if isLeft then "LeftEngineCore" else "RightEngineCore"
			local eMod = Instance.new("Model")
			eMod.Name = eName
			eMod:SetAttribute("EngineSide", if isLeft then -1 else 1)
			eMod.Parent = mEngineCores

			local ePivot = makePivotPart(eMod, "EngineHub", piv, Vector3.new(0.32, 0.32, 0.32))
			eMod.PrimaryPart = ePivot

			for bucketKey, _ in pairs(group.b) do
				local part = takePrebuiltMesh(groupName, bucketKey)
				if part then
					part.Name = eName .. "_" .. bucketKey
					if string.sub(bucketKey, 1, 4) == "Neon" then
						part:SetAttribute("MeshPulse", true)
					end
					part.Parent = eMod
				end
			end
		elseif string.find(groupName, "EngineCoil", 1, true) then
			local coilIdx = tonumber(string.match(groupName, "%d+")) or 1
			local cMod = Instance.new("Model")
			cMod.Name = "EngineCoil_" .. tostring(coilIdx)
			cMod:SetAttribute("CoilIndex", coilIdx)
			cMod.Parent = mEngineCoils

			local cPiv = makePivotPart(cMod, "CoilPivot", piv, Vector3.new(0.28, 0.28, 0.28))
			cMod.PrimaryPart = cPiv

			for bucketKey, _ in pairs(group.b) do
				local part = takePrebuiltMesh(groupName, bucketKey)
				if part then
					part.Name = cMod.Name .. "_" .. bucketKey
					if string.sub(bucketKey, 1, 4) == "Neon" then
						part:SetAttribute("CoilNeon", true)
						part:SetAttribute("CoilIndex", coilIdx)
					end
					part.Parent = cMod
				end
			end
		elseif groupName == "EngineRotor" then
			local rMod = Instance.new("Model")
			rMod.Name = "EngineRotor"
			rMod.Parent = mAnimations

			local rPiv = makePivotPart(rMod, "RotorPivot", piv, Vector3.new(0.28, 0.28, 0.28))
			rMod.PrimaryPart = rPiv

			for bucketKey, _ in pairs(group.b) do
				local part = takePrebuiltMesh(groupName, bucketKey)
				if part then
					part.Name = "EngineRotor_" .. bucketKey
					if string.sub(bucketKey, 1, 4) == "Neon" then
						part:SetAttribute("MeshPulse", true)
					end
					part.Parent = rMod
				end
			end
		elseif groupName == "RearSpoiler" then
			local spMod = Instance.new("Model")
			spMod.Name = "RearSpoiler"
			spMod.Parent = mAnimations

			local spPiv = makePivotPart(spMod, "SpoilerPivot", piv, Vector3.new(0.32, 0.32, 0.32))
			spMod.PrimaryPart = spPiv

			for bucketKey, _ in pairs(group.b) do
				local part = takePrebuiltMesh(groupName, bucketKey)
				if part then
					part.Name = "RearSpoiler_" .. bucketKey
					if string.sub(bucketKey, 1, 4) == "Neon" then
						part:SetAttribute("MeshPulse", true)
					end
					part.Parent = spMod
				end
			end
		elseif groupName == "LEDVisor" then
			local vMod = Instance.new("Model")
			vMod.Name = "LEDVisor"
			vMod.Parent = mAnimations

			local vPiv = makePivotPart(vMod, "VisorPivot", piv, Vector3.new(0.28, 0.28, 0.28))
			vMod.PrimaryPart = vPiv

			for bucketKey, _ in pairs(group.b) do
				local part = takePrebuiltMesh(groupName, bucketKey)
				if part then
					part.Name = "LEDVisor_" .. bucketKey
					if string.sub(bucketKey, 1, 4) == "Neon" then
						part:SetAttribute("VisorNeon", true)
					end
					part.Parent = vMod
				end
			end
		elseif groupName == "BrakeLights" then
			local bMod = Instance.new("Model")
			bMod.Name = "BrakeLights"
			bMod.Parent = mAnimations

			local bPiv = makePivotPart(bMod, "BrakePivot", piv, Vector3.new(0.24, 0.24, 0.24))
			bMod.PrimaryPart = bPiv

			for bucketKey, _ in pairs(group.b) do
				local part = takePrebuiltMesh(groupName, bucketKey)
				if part then
					part.Name = "BrakeLights_" .. bucketKey
					part:SetAttribute("BrakeLightPart", true)
					part.Parent = bMod
				end
			end
		elseif groupName == "ReverseLights" then
			local revMod = Instance.new("Model")
			revMod.Name = "ReverseLights"
			revMod.Parent = mAnimations

			local revPiv = makePivotPart(revMod, "ReversePivot", piv, Vector3.new(0.24, 0.24, 0.24))
			revMod.PrimaryPart = revPiv

			for bucketKey, _ in pairs(group.b) do
				local part = takePrebuiltMesh(groupName, bucketKey)
				if part then
					part.Name = "ReverseLights_" .. bucketKey
					part:SetAttribute("ReverseLightPart", true)
					part.Parent = revMod
				end
			end
		elseif string.find(groupName, "Suspension", 1, true) then
			local isFront = piv.Z < 0
			local isCenterSusp = math.abs(piv.X) < 0.25
			local isLeft = piv.X < 0
			local sName = if isCenterSusp
				then (if isFront then "FrontSuspension" else "RearSuspension")
				else ((if isFront then "Front" else "Rear") .. (if isLeft then "Left" else "Right"))
			local sMod = Instance.new("Model")
			sMod.Name = sName
			sMod:SetAttribute("IsFrontWheel", isFront)
			sMod:SetAttribute("WheelSide", if isCenterSusp then 0 elseif isLeft then -1 else 1)
			sMod.Parent = mSuspension

			local sPivot = makePivotPart(sMod, "ShockPivot", piv, Vector3.new(0.32, 0.32, 0.32))
			sMod.PrimaryPart = sPivot

			for bucketKey, _ in pairs(group.b) do
				local part = takePrebuiltMesh(groupName, bucketKey)
				if part then
					part.Name = sName .. "_Shock_" .. bucketKey
					if string.sub(bucketKey, 1, 4) == "Neon" then
						part:SetAttribute("MeshPulse", true)
					end
					part.Parent = sMod
				end
			end
		elseif string.find(groupName, "Wing", 1, true) then
			local isLeft = piv.X < 0
			local sideSign = if isLeft then -1 else 1
			local wName = if isLeft then "LeftWing" else "RightWing"
			local wingMod = Instance.new("Model")
			wingMod.Name = wName
			wingMod:SetAttribute("WingSide", sideSign)
			wingMod.Parent = mRearWings

			local wingPiv = makePivotPart(wingMod, "WingPivot", piv)
			wingMod.PrimaryPart = wingPiv

			for bucketKey, _ in pairs(group.b) do
				local part = takePrebuiltMesh(groupName, bucketKey)
				if part then
					part.Name = wName .. "_" .. bucketKey
					if string.sub(bucketKey, 1, 4) == "Neon" then
						part:SetAttribute("MeshPulse", true)
					end
					part.Parent = wingMod
				end
			end
		elseif string.find(groupName, "Golden astrolabe", 1, true) then
			local mHalo = Instance.new("Model")
			mHalo.Name = "Halo"
			mHalo.Parent = mAnimations

			local hPiv = makePivotPart(mHalo, "HaloPivot", Vector3.new(0, piv.Y, piv.Z))
			mHalo.PrimaryPart = hPiv

			for bucketKey, _ in pairs(group.b) do
				local part = takePrebuiltMesh(groupName, bucketKey)
				if part then
					part.Name = "Halo_" .. bucketKey
					if string.sub(bucketKey, 1, 4) == "Neon" then
						part:SetAttribute("MeshPulse", true)
					end
					part.Parent = mHalo
				end
			end
		elseif string.find(groupName, "Living nebula", 1, true) then
			local mVortex = Instance.new("Model")
			mVortex.Name = "Vortex"
			mVortex.Parent = mAnimations

			-- Center X=0 so Living Nebula rotates cleanly concentric inside the Golden Astrolabe
			local vPiv = makePivotPart(mVortex, "VortexPivot", Vector3.new(0, if source then piv.Y else 4.26, piv.Z))
			mVortex.PrimaryPart = vPiv

			for bucketKey, _ in pairs(group.b) do
				local part = takePrebuiltMesh(groupName, bucketKey)
				if part then
					part.Name = "Vortex_" .. bucketKey
					part:SetAttribute("MeshPulse", true)
					part.Parent = mVortex
				end
			end
		elseif groupName == "GroundSigil" then
			local circle = Instance.new("Model")
			circle.Name = "GroundSigil"
			circle.PrimaryPart = makePivotPart(circle, "CirclePivot", piv)
			circle.Parent = mAnimations
			for key, _ in pairs(group.b) do
				local part = takePrebuiltMesh(groupName, key)
				if part then part.Parent = circle end
			end
		elseif string.find(groupName, "Apex", 1, true) then
			local fSub = Instance.new("Model")
			fSub.Name = "FloatCrystal_Crown"
			fSub:SetAttribute("FloatIndex", 1)
			fSub.Parent = mFloating

			local fPiv = makePivotPart(fSub, "FloatPivot", Vector3.new(0, piv.Y, piv.Z))
			fSub.PrimaryPart = fPiv

			for bucketKey, _ in pairs(group.b) do
				local part = takePrebuiltMesh(groupName, bucketKey)
				if part then
					part.Name = "Crown_" .. bucketKey
					part:SetAttribute("MeshPulse", true)
					part.Parent = fSub
				end
			end
		elseif string.find(groupName, "drifting spark", 1, true) then
			boostIdx += 1
			local bSub = Instance.new("Model")
			bSub.Name = "BoostRibbon_" .. tostring(boostIdx)
			bSub:SetAttribute("RibbonIndex", boostIdx)
			bSub.Parent = mBoostRibbons

			local bPiv = makePivotPart(bSub, "RibbonPivot", piv)
			bSub.PrimaryPart = bPiv

			for bucketKey, _ in pairs(group.b) do
				local part = takePrebuiltMesh(groupName, bucketKey)
				if part then
					part.Name = "Ribbon_" .. bucketKey
					part.CastShadow = false
					part.Transparency = 1
					part:SetAttribute("BaseTransparency", 0)
					part.Parent = bSub
				end
			end
		else
			-- Static chassis assemblies: Obsidian coachwork, Open throne, Celestial engine, Single slot nozzle
			local cleanTag = string.gsub(groupName, "[^A-Za-z0-9]+", "_")
			for bucketKey, _ in pairs(group.b) do
				local part = takePrebuiltMesh(groupName, bucketKey)
				if part then
					part.Name = cleanTag .. "_" .. bucketKey
					if string.sub(bucketKey, 1, 4) == "Neon" then
						part:SetAttribute("MeshPulse", true)
					end
					part.Parent = mChassis
				end
			end
		end
	end

	if maxWheelRadius <= 0 then
		maxWheelRadius = 1.365
	end
	if exactMinWheelY == math.huge then
		exactMinWheelY = 0
	end

	-- Align ground pivot strictly at exactMinWheelY so tires sit 0.00 studs flush on Y=0
	rootPart.PivotOffset = CFrame.new(0, exactMinWheelY - rootPart.Position.Y, 0)
	root:SetAttribute("VehicleStyle", "PrimordialVoidDragon")
	root:SetAttribute("VehicleRarity", "Primordial")
	root:SetAttribute("IsBlenderMesh", true)
	root:SetAttribute("BaseWheelRadius", maxWheelRadius)
	root:SetAttribute("ExactMinWheelY", exactMinWheelY)
	root:SetAttribute("SeatHeightOffset", 1.72)
	root:SetAttribute("SeatOffsetZ", 0.05)
	root:SetAttribute("SeatHipBonusR15", 0.28)
	root:SetAttribute("SeatHipR6", 0.78)
	root:SetAttribute("WingHingeMode", "BlenderZ")

	return root
end

-- Server-side live-session startup prebuild: builds fresh session-scoped DataModelContent once and replicates to all clients via ReplicatedStorage.Prefabs.
-- Note: CreateDataModelContentAsync produces session-scoped Opaque content that does NOT persist from Edit mode into Play mode,
-- so we always destroy any stale template and rebuild fresh on the live Server!
function BlenderDragonBuilder.PrebuildServerTemplate(): Model?
	if not (RunService:IsRunning() and RunService:IsServer()) then
		return nil
	end
	local prefabs = ReplicatedStorage:FindFirstChild("Prefabs")
	if not prefabs then
		prefabs = Instance.new("Folder")
		prefabs.Name = "Prefabs"
		prefabs.Parent = ReplicatedStorage
	end

	local existing = prefabs:FindFirstChild(TEMPLATE_NAME)
	if existing then
		if existing:IsA("Model") and existing:GetAttribute("BuiltInLiveSession") == true then
			ReplicatedStorage:SetAttribute("PrimordialBlenderReady", true)
			return existing
		end
		existing:Destroy()
	end

	local ok, result = pcall(buildRawTemplate)
	if ok and typeof(result) == "Instance" and result:IsA("Model") then
		result:SetAttribute("BuiltInLiveSession", true)
		result.Parent = prefabs
		localCachedTemplate = result
		ReplicatedStorage:SetAttribute("PrimordialBlenderReady", true)
		return result
	else
		warn("[BlenderDragonBuilder] PrebuildServerTemplate failed, falling back to voxel model:", result)
		ReplicatedStorage:SetAttribute("PrimordialBlenderReady", false)
		return nil
	end
end

local function findLiveReplicatedTemplate(): Model?
	local prefabs = ReplicatedStorage:FindFirstChild("Prefabs")
	local replicated = if prefabs then prefabs:FindFirstChild(TEMPLATE_NAME) else nil
	if replicated and replicated:IsA("Model") and replicated:GetAttribute("BuiltInLiveSession") == true then
		return replicated
	end
	return nil
end

local function getOrBuildTemplate(): Model?
	-- 1. Fast path: live-session server-replicated master template in ReplicatedStorage.Prefabs (< 3ms clone!)
	local liveTpl = findLiveReplicatedTemplate()
	if liveTpl then
		return liveTpl
	end

	-- 2. On live client, wait cleanly while the server finishes its startup prebuild
	if RunService:IsRunning() and RunService:IsClient() then
		local readyAttr = ReplicatedStorage:GetAttribute("PrimordialBlenderReady")
		if readyAttr == nil then
			local deadline = os.clock() + 6.0
			while os.clock() < deadline do
				local r = findLiveReplicatedTemplate()
				if r then
					return r
				end
				if ReplicatedStorage:GetAttribute("PrimordialBlenderReady") ~= nil then
					break
				end
				task.wait(0.05)
			end
			local r2 = findLiveReplicatedTemplate()
			if r2 then
				return r2
			end
		end
		if ReplicatedStorage:GetAttribute("PrimordialBlenderReady") == false then
			return nil
		end
	end

	-- 3. Local cached fallback (Edit mode audits, or client local build if Prefabs not prebuilt)
	if localCachedTemplate then
		return localCachedTemplate
	end
	if localBuildFailed then
		return nil
	end
	while isBuildingLocal do
		task.wait(0.03)
		if localCachedTemplate then
			return localCachedTemplate
		end
		if localBuildFailed then
			return nil
		end
	end

	isBuildingLocal = true
	local ok, result = pcall(buildRawTemplate)
	isBuildingLocal = false
	if ok and typeof(result) == "Instance" and result:IsA("Model") then
		localCachedTemplate = result
		return result
	else
		localBuildFailed = true
		warn("[BlenderDragonBuilder] Local build failed, falling back to voxel model:", result)
		return nil
	end
end

local function attachRuntimeVFXAndSounds(root: Model, sc: number, lowVFX: boolean)
	local rootPart = root.PrimaryPart
	if not rootPart then
		return
	end

	local fAttachments = Instance.new("Folder")
	fAttachments.Name = "Attachments"
	fAttachments.Parent = root

	local fVFX = Instance.new("Folder")
	fVFX.Name = "VFX"
	fVFX.Parent = root

	local fSounds = Instance.new("Folder")
	fSounds.Name = "Sounds"
	fSounds.Parent = root

	local mChassis = root:FindFirstChild("Chassis") or root
	local seatAtt = makeAtt(rootPart, "SeatAnchor", Vector3.new(0, 0.45 * sc, 0.05 * sc))
	local mouthAtt = makeAtt(rootPart, "DragonMouthAttachment", Vector3.new(0, -0.17 * sc, -6.72 * sc))
	local groundAtt = makeAtt(rootPart, "IdleAuraAttachment", Vector3.new(0, -1.26 * sc, 0))
	groundAtt:SetAttribute("VFXGroup", "IdleAura")

	-- Rising cosmic star motes from the sculpted 3D ground sigil
	local idleMotes = Instance.new("ParticleEmitter")
	idleMotes.Name = "IdleCosmicMotes"
	idleMotes.Texture = TEX_SPARK_STAR
	idleMotes.EmissionDirection = Enum.NormalId.Top
	idleMotes.Shape = Enum.ParticleEmitterShape.Cylinder
	idleMotes.ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward
	idleMotes.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
	idleMotes.Rate = if lowVFX then 4 else 11
	idleMotes.Lifetime = NumberRange.new(0.9, 1.6)
	idleMotes.Speed = NumberRange.new(1.4, 3.2)
	idleMotes.SpreadAngle = Vector2.new(28, 28)
	idleMotes.Drag = 1.2
	idleMotes.LightEmission = 0.92
	idleMotes.LightInfluence = 0
	idleMotes.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, C_CORE_WHITE),
		ColorSequenceKeypoint.new(0.4, C_MAGENTA),
		ColorSequenceKeypoint.new(1, C_VIOLET),
	})
	idleMotes.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.16 * sc),
		NumberSequenceKeypoint.new(0.5, 0.32 * sc),
		NumberSequenceKeypoint.new(1, 0),
	})
	idleMotes.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.18, 0.12),
		NumberSequenceKeypoint.new(0.8, 0.55),
		NumberSequenceKeypoint.new(1, 1),
	})
	idleMotes.Parent = groundAtt

	-- Halo orbiting cosmic sparks & cosmic PointLight
	local mAnim = root:FindFirstChild("Animations")
	local mHalo = if mAnim then mAnim:FindFirstChild("Halo") else nil
	local haloPivot = if mHalo and mHalo:IsA("Model") then mHalo.PrimaryPart else nil
	local mVortex = if mAnim then mAnim:FindFirstChild("Vortex") else nil
	local vortexPivot = if mVortex and mVortex:IsA("Model") then mVortex.PrimaryPart else nil

	local haloOrbit: ParticleEmitter? = nil
	if haloPivot then
		makeAtt(haloPivot, "HaloArcL", Vector3.new(-2.20 * sc, -0.35 * sc, 0))
		makeAtt(haloPivot, "HaloArcR", Vector3.new(2.20 * sc, -0.35 * sc, 0))

		local ho = Instance.new("ParticleEmitter")
		ho.Name = "HaloOrbitParticles"
		ho.Texture = TEX_SPARK_STAR
		ho.LockedToPart = true
		ho.Rate = if lowVFX then 3 else 10
		ho.Lifetime = NumberRange.new(0.8, 1.4)
		ho.Speed = NumberRange.new(0.9, 2.4)
		ho.SpreadAngle = Vector2.new(180, 180)
		ho.Drag = 2.5
		ho.LightEmission = 0.95
		ho.LightInfluence = 0
		ho.Color = ColorSequence.new(C_GOLD, C_MAGENTA)
		ho.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.14 * sc),
			NumberSequenceKeypoint.new(0.5, 0.28 * sc),
			NumberSequenceKeypoint.new(1, 0),
		})
		ho.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.2, 0.1),
			NumberSequenceKeypoint.new(1, 1),
		})
		ho.Parent = haloPivot
		haloOrbit = ho
	end

	-- Dragon Mouth cosmic energy wisps
	local mouthVfx = Instance.new("ParticleEmitter")
	mouthVfx.Name = "DragonMouthEnergy"
	mouthVfx.Texture = TEX_CORE_GLOW
	mouthVfx.EmissionDirection = Enum.NormalId.Front
	mouthVfx.Rate = if lowVFX then 2 else 7
	mouthVfx.Lifetime = NumberRange.new(0.35, 0.65)
	mouthVfx.Speed = NumberRange.new(1.5, 3.6)
	mouthVfx.SpreadAngle = Vector2.new(26, 20)
	mouthVfx.Drag = 3.0
	mouthVfx.LightEmission = 0.92
	mouthVfx.LightInfluence = 0
	mouthVfx.Color = ColorSequence.new(C_MAGENTA, C_VIOLET)
	mouthVfx.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.22 * sc),
		NumberSequenceKeypoint.new(0.5, 0.42 * sc),
		NumberSequenceKeypoint.new(1, 0),
	})
	mouthVfx.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.2, 0.28),
		NumberSequenceKeypoint.new(1, 1),
	})
	mouthVfx.Parent = mouthAtt

	-- SpeedTrails helper
	local function makeRearTrail(
		tName: string,
		a0: Attachment,
		a1: Attachment,
		lifetime: number
	): Trail
		local tr = Instance.new("Trail")
		tr.Name = tName
		tr.Attachment0 = a0
		tr.Attachment1 = a1
		tr.Texture = TEX_ENERGY_TRAIL
		tr.TextureMode = Enum.TextureMode.Stretch
		tr.FaceCamera = true
		tr.Lifetime = lifetime
		tr.MinLength = 0.06
		tr.LightInfluence = 0
		tr.LightEmission = 0.95
		tr.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, C_CORE_WHITE),
			ColorSequenceKeypoint.new(0.45, C_MAGENTA),
			ColorSequenceKeypoint.new(1, C_VIOLET),
		})
		tr.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.14),
			NumberSequenceKeypoint.new(0.55, 0.48),
			NumberSequenceKeypoint.new(1, 1),
		})
		tr.WidthScale = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1.0),
			NumberSequenceKeypoint.new(0.5, 0.65),
			NumberSequenceKeypoint.new(1, 0.0),
		})
		tr.Enabled = false
		tr.Parent = fVFX
		return tr
	end

	-- Rear Wheel Trails attached cleanly behind RearLeft/RearRight wheels (X = +-2.83, Z = +4.85)
	local rwLA0 = makeAtt(rootPart, "RearWheelTrailL0", Vector3.new(-2.83 * sc, -0.95 * sc, 4.85 * sc))
	local rwLA1 = makeAtt(rootPart, "RearWheelTrailL1", Vector3.new(-2.83 * sc, -0.15 * sc, 4.85 * sc))
	local rwRA0 = makeAtt(rootPart, "RearWheelTrailR0", Vector3.new(2.83 * sc, -0.95 * sc, 4.85 * sc))
	local rwRA1 = makeAtt(rootPart, "RearWheelTrailR1", Vector3.new(2.83 * sc, -0.15 * sc, 4.85 * sc))
	makeRearTrail("WheelTrailL", rwLA0, rwLA1, 0.52)
	makeRearTrail("WheelTrailR", rwRA0, rwRA1, 0.52)

	-- Wingtip Trails + High-Speed Lightning Arcs between Halo (Astrolabe) and articulated RearWings
	local mBody = root:FindFirstChild("Body")
	local mRearWings = if mBody then mBody:FindFirstChild("RearWings") else nil
	local leftWing = if mRearWings then mRearWings:FindFirstChild("LeftWing") else nil
	local rightWing = if mRearWings then mRearWings:FindFirstChild("RightWing") else nil
	local lwPiv = if leftWing and leftWing:IsA("Model") then leftWing.PrimaryPart else nil
	local rwPiv = if rightWing and rightWing:IsA("Model") then rightWing.PrimaryPart else nil

	if lwPiv and rwPiv then
		local l0 = makeAtt(lwPiv, "WingTipTrailA0", Vector3.new(-2.45 * sc, 1.35 * sc, 2.10 * sc))
		local l1 = makeAtt(lwPiv, "WingTipTrailA1", Vector3.new(-2.30 * sc, 0.55 * sc, 2.10 * sc))
		local r0 = makeAtt(rwPiv, "WingTipTrailA0", Vector3.new(2.45 * sc, 1.35 * sc, 2.10 * sc))
		local r1 = makeAtt(rwPiv, "WingTipTrailA1", Vector3.new(2.30 * sc, 0.55 * sc, 2.10 * sc))
		makeRearTrail("WingTrailL", l0, l1, 0.62)
		makeRearTrail("WingTrailR", r0, r1, 0.62)

		if haloPivot then
			local hArcL = haloPivot:FindFirstChild("HaloArcL")
			local hArcR = haloPivot:FindFirstChild("HaloArcR")
			local wArcL = makeAtt(lwPiv, "WingArcAttachment", Vector3.new(-2.20 * sc, 1.00 * sc, 1.85 * sc))
			local wArcR = makeAtt(rwPiv, "WingArcAttachment", Vector3.new(2.20 * sc, 1.00 * sc, 1.85 * sc))

			local function makeArcBeam(bName: string, a0: Attachment, a1: Attachment)
				local bm = Instance.new("Beam")
				bm.Name = bName
				bm.Attachment0 = a0
				bm.Attachment1 = a1
				bm.Texture = TEX_LIGHTNING_BEAM
				bm.TextureMode = Enum.TextureMode.Stretch
				bm.TextureSpeed = 4.2
				bm.Width0 = 0.55 * sc
				bm.Width1 = 0.38 * sc
				bm.CurveSize0 = 0.45 * sc
				bm.CurveSize1 = -0.35 * sc
				bm.FaceCamera = true
				bm.LightEmission = 1
				bm.LightInfluence = 0
				bm.Color = ColorSequence.new({
					ColorSequenceKeypoint.new(0, C_CORE_WHITE),
					ColorSequenceKeypoint.new(0.5, C_MAGENTA),
					ColorSequenceKeypoint.new(1, C_VIOLET),
				})
				bm.Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 0.15),
					NumberSequenceKeypoint.new(0.5, 0.08),
					NumberSequenceKeypoint.new(1, 0.35),
				})
				bm.Enabled = false
				bm.Parent = fVFX
			end
			if hArcL and hArcL:IsA("Attachment") then
				makeArcBeam("RearArcL", hArcL, wArcL)
			end
			if hArcR and hArcR:IsA("Attachment") then
				makeArcBeam("RearArcR", hArcR, wArcR)
			end
		end
	end

	-- Fierce Glowing Dragon Eyes (mounted inside Chassis so PrimordialVehicleController moves them rigidly with BulkMoveTo)
	for _, s in ipairs({ -1, 1 }) do
		local tag = if s < 0 then "L" else "R"
		local eyeNode = makePivotPart(
			mChassis,
			"EyeGlow_" .. tag,
			Vector3.new(s * 0.944 * sc, 2.307 * sc, -5.96 * sc),
			Vector3.new(0.18 * sc, 0.14 * sc, 0.14 * sc)
		)
		eyeNode.CFrame = rootPart.CFrame * CFrame.new(s * 0.944 * sc, (2.307 - 1.32) * sc, -5.96 * sc)

		local eyeLight = Instance.new("PointLight")
		eyeLight.Name = "DragonEyeLight"
		eyeLight.Color = C_MAGENTA
		eyeLight.Range = 7.5 * sc
		eyeLight.Brightness = if lowVFX then 0 else 3.2
		eyeLight.Shadows = false
		eyeLight.Parent = eyeNode

		local glareGui = Instance.new("BillboardGui")
		glareGui.Name = "EyeGlare"
		glareGui.Size = UDim2.fromScale(1.42 * sc, 0.70 * sc)
		glareGui.AlwaysOnTop = false
		glareGui.MaxDistance = 120
		glareGui.LightInfluence = 0
		glareGui.Brightness = 2.4
		glareGui.Parent = eyeNode

		local glareImg = Instance.new("ImageLabel")
		glareImg.Size = UDim2.fromScale(1, 1)
		glareImg.BackgroundTransparency = 1
		glareImg.Image = TEX_CORE_GLOW
		glareImg.ImageColor3 = C_MAGENTA
		glareImg.ImageTransparency = 0.20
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

		local eyeEmbers = Instance.new("ParticleEmitter")
		eyeEmbers.Name = "EyeEmberVFX"
		eyeEmbers.Texture = TEX_SPARK_STAR
		eyeEmbers.EmissionDirection = Enum.NormalId.Back
		eyeEmbers.Rate = if lowVFX then 0 else 8
		eyeEmbers.Lifetime = NumberRange.new(0.24, 0.44)
		eyeEmbers.Speed = NumberRange.new(1.2 * sc, 2.8 * sc)
		eyeEmbers.SpreadAngle = Vector2.new(24, 18)
		eyeEmbers.Acceleration = Vector3.new(0, 2.0 * sc, 0)
		eyeEmbers.LightEmission = 1
		eyeEmbers.LightInfluence = 0
		eyeEmbers.Brightness = 2.0
		eyeEmbers.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, C_CORE_WHITE),
			ColorSequenceKeypoint.new(0.4, C_MAGENTA),
			ColorSequenceKeypoint.new(1, C_VIOLET),
		})
		eyeEmbers.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.22 * sc),
			NumberSequenceKeypoint.new(0.6, 0.12 * sc),
			NumberSequenceKeypoint.new(1, 0),
		})
		eyeEmbers.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.05),
			NumberSequenceKeypoint.new(1, 1),
		})
		eyeEmbers.Enabled = not lowVFX
		eyeEmbers.Parent = eyeNode
	end

	-- Single Wide Rear Exhaust Rig tucked seamlessly inside the single wide nozzle slot (Z = +5.75)
	-- Mounted inside Chassis so PrimordialVehicleController moves it rigidly with the car!
	local boostRig = makePivotPart(
		mChassis,
		"BoostExhaustVFX",
		Vector3.new(0, 1.60 * sc, 5.75 * sc),
		Vector3.new(2.75 * sc, 0.68 * sc, 0.35 * sc)
	)
	boostRig.CFrame = rootPart.CFrame * CFrame.new(0, (1.60 - 1.32) * sc, 5.75 * sc)

	local driveSparks = Instance.new("ParticleEmitter")
	driveSparks.Name = "DriveGroundParticles"
	driveSparks.Texture = TEX_SPARK_STAR
	driveSparks.EmissionDirection = Enum.NormalId.Back
	driveSparks.Rate = 18
	driveSparks.Lifetime = NumberRange.new(0.32, 0.58)
	driveSparks.Speed = NumberRange.new(5, 11)
	driveSparks.SpreadAngle = Vector2.new(30, 16)
	driveSparks.Drag = 2.0
	driveSparks.LightEmission = 0.92
	driveSparks.LightInfluence = 0
	driveSparks.Color = ColorSequence.new(C_MAGENTA, C_VIOLET)
	driveSparks.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.24 * sc),
		NumberSequenceKeypoint.new(1, 0),
	})
	driveSparks.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.1),
		NumberSequenceKeypoint.new(1, 1),
	})
	driveSparks.Enabled = false
	driveSparks.Parent = boostRig

	local speedStreaks = Instance.new("ParticleEmitter")
	speedStreaks.Name = "HighSpeedStreaks"
	speedStreaks.Texture = TEX_CORE_GLOW
	speedStreaks.Orientation = Enum.ParticleOrientation.VelocityParallel
	speedStreaks.Squash = NumberSequence.new(1.15)
	speedStreaks.EmissionDirection = Enum.NormalId.Back
	speedStreaks.Rate = 28
	speedStreaks.Lifetime = NumberRange.new(0.24, 0.44)
	speedStreaks.Speed = NumberRange.new(15, 28)
	speedStreaks.SpreadAngle = Vector2.new(16, 10)
	speedStreaks.LightEmission = 1
	speedStreaks.LightInfluence = 0
	speedStreaks.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, C_CORE_WHITE),
		ColorSequenceKeypoint.new(0.45, C_MAGENTA),
		ColorSequenceKeypoint.new(1, C_VIOLET),
	})
	speedStreaks.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.40 * sc),
		NumberSequenceKeypoint.new(1, 0),
	})
	speedStreaks.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.08),
		NumberSequenceKeypoint.new(1, 1),
	})
	speedStreaks.Enabled = false
	speedStreaks.Parent = boostRig

	local flowAtt = makeAtt(rootPart, "ChassisFlowAttachment", Vector3.new(0, 0.45 * sc, -2.20 * sc))
	local chassisFlow = Instance.new("ParticleEmitter")
	chassisFlow.Name = "ChassisFlowEnergy"
	chassisFlow.Texture = TEX_SPARK_STAR
	chassisFlow.EmissionDirection = Enum.NormalId.Back
	chassisFlow.Rate = 12
	chassisFlow.Lifetime = NumberRange.new(0.35, 0.55)
	chassisFlow.Speed = NumberRange.new(8, 14)
	chassisFlow.SpreadAngle = Vector2.new(18, 12)
	chassisFlow.LightEmission = 0.90
	chassisFlow.LightInfluence = 0
	chassisFlow.Color = ColorSequence.new(C_VIOLET, C_MAGENTA)
	chassisFlow.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.18 * sc),
		NumberSequenceKeypoint.new(1, 0),
	})
	chassisFlow.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.25),
		NumberSequenceKeypoint.new(1, 1),
	})
	chassisFlow.Enabled = false
	chassisFlow.Parent = flowAtt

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
		ColorSequenceKeypoint.new(0.35, C_MAGENTA),
		ColorSequenceKeypoint.new(1, C_VIOLET),
	})
	boostBurst.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1.05 * sc),
		NumberSequenceKeypoint.new(0.5, 0.65 * sc),
		NumberSequenceKeypoint.new(1, 0),
	})
	boostBurst.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.05),
		NumberSequenceKeypoint.new(1, 1),
	})
	boostBurst.Parent = boostRig

	-- 10E2. Single Wide NOS Afterburner Flame Jet + Wide Smoke Plume (Flamethrower-01, tucked inside nozzle, active strictly during NOS Boost!)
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
	flame.Rate = if lowVFX then 22 else 55
	flame:SetAttribute("BoostRate", 55)
	flame.Lifetime = NumberRange.new(0.50, 0.65)
	flame.Speed = NumberRange.new(10 * sc, 14 * sc)
	flame.SpreadAngle = Vector2.new(8, 6)
	flame.LightEmission = 0.92
	flame.LightInfluence = 0
	flame.Brightness = 1.25
	flame.ZOffset = 1.0
	flame.Color = ColorSequence.new(Color3.new(1, 1, 1))
	flame.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1.05 * sc),
		NumberSequenceKeypoint.new(0.35, 2.75 * sc),
		NumberSequenceKeypoint.new(1, 3.85 * sc),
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
	flame.Enabled = false
	flame.Parent = boostRig

	local smoke = Instance.new("ParticleEmitter")
	smoke.Name = "NOSBoostSmoke"
	smoke.Texture = TEX_NOS_SMOKE
	smoke.EmissionDirection = Enum.NormalId.Back
	smoke.Orientation = Enum.ParticleOrientation.FacingCamera
	smoke.Rotation = NumberRange.new(-360, 360)
	smoke.LockedToPart = false
	smoke.Rate = if lowVFX then 12 else 34
	smoke:SetAttribute("BoostRate", 34)
	smoke.Lifetime = NumberRange.new(0.55, 0.82)
	smoke.Speed = NumberRange.new(16 * sc, 22 * sc)
	smoke.SpreadAngle = Vector2.new(12, 10)
	smoke.Drag = 1.4
	smoke.LightEmission = 0
	smoke.LightInfluence = 0
	smoke.ZOffset = 0
	smoke.Color = ColorSequence.new(Color3.fromRGB(122, 122, 122))
	smoke.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1.75 * sc),
		NumberSequenceKeypoint.new(1, 2.65 * sc),
	})
	smoke.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.65),
		NumberSequenceKeypoint.new(0.12, 0.14),
		NumberSequenceKeypoint.new(0.55, 0.20),
		NumberSequenceKeypoint.new(1, 1),
	})
	smoke.Enabled = false
	smoke.Parent = boostRig

	local boostLight = Instance.new("PointLight")
	boostLight.Name = "BoostExhaustLight"
	boostLight.Color = Color3.fromRGB(255, 145, 72)
	boostLight.Range = 15 * sc
	boostLight.Brightness = 0
	boostLight.Shadows = false
	boostLight.Parent = boostRig

	-- Crystal Core Dynamic Emission Light (casts violet glow from Apex diamond / Astrolabe / Engine crystals)
	if vortexPivot then
		local haloLight = Instance.new("PointLight")
		haloLight.Name = "HaloCosmicLight"
		haloLight.Color = Color3.fromRGB(190, 68, 255)
		haloLight.Range = 15 * sc
		haloLight.Brightness = if lowVFX then 0 else 2.2
		haloLight.Shadows = false
		haloLight.Parent = vortexPivot
	end

	-- Configurable Sound Instances (always routed to SFXGroup so Settings Volume & Mute apply reliably)
	local sfxGroup = SoundService:FindFirstChild(SoundConfig.GROUPS.SFX)
	if not (sfxGroup and sfxGroup:IsA("SoundGroup")) then
		local sg = Instance.new("SoundGroup")
		sg.Name = SoundConfig.GROUPS.SFX
		sg.Volume = 0.75
		sg.Parent = SoundService
		sfxGroup = sg
	end
	local sndCfg = SoundConfig.VEHICLE_PRIMORDIAL

	local function makeSound(sName: string, assetId: string, looped: boolean, vol: number, speed: number, rollOffMax: number): Sound
		local s = Instance.new("Sound")
		s.Name = sName
		s.SoundId = assetId
		s.Looped = looped
		s.Volume = vol
		s.PlaybackSpeed = speed
		s.RollOffMode = Enum.RollOffMode.InverseTapered
		s.RollOffMinDistance = 14
		s.RollOffMaxDistance = rollOffMax
		if sfxGroup and sfxGroup:IsA("SoundGroup") then
			s.SoundGroup = sfxGroup
		end
		s.Parent = rootPart
		return s
	end

	local idleSnd = makeSound("EngineIdle", sndCfg.EngineIdle, true, 0.0, 0.78, 75)
	local idleEq = Instance.new("EqualizerSoundEffect")
	idleEq.LowGain = 3
	idleEq.MidGain = -2
	idleEq.HighGain = -8
	idleEq.Parent = idleSnd

	local driveSnd = makeSound("EngineDrive", sndCfg.EngineDrive, true, 0.0, 0.72, 95)
	local driveEq = Instance.new("EqualizerSoundEffect")
	driveEq.LowGain = 4
	driveEq.MidGain = 2
	driveEq.HighGain = -4
	driveEq.Parent = driveSnd

	local energyHum = makeSound("EnergyHum", sndCfg.EnergyHum, true, 0.0, 0.85, 80)
	local energyEq = Instance.new("EqualizerSoundEffect")
	energyEq.LowGain = -6
	energyEq.MidGain = 0
	energyEq.HighGain = -6
	energyEq.Parent = energyHum

	local boostBurnSnd = makeSound("BoostBurn", sndCfg.BoostBurn, true, 0.0, 1.12, 120)
	local boostBurnEq = Instance.new("EqualizerSoundEffect")
	boostBurnEq.LowGain = 4
	boostBurnEq.MidGain = 1
	boostBurnEq.HighGain = -5
	boostBurnEq.Parent = boostBurnSnd

	makeSound("Brake", sndCfg.Brake, false, 0.34, 1.35, 65)
	makeSound("Boost", sndCfg.Boost, false, 0.72, 1.12, 110)
	makeSound("Summon", sndCfg.Summon, false, 0.58, 1.05, 90)
	makeSound("Despawn", sndCfg.Despawn, false, 0.48, 0.85, 90)

	local function addFolderLink(folder: Instance, linkName: string, target: Instance?)
		if not target then
			return
		end
		local ov = Instance.new("ObjectValue")
		ov.Name = linkName
		ov.Value = target
		ov.Parent = folder
	end
	addFolderLink(fVFX, "IdleAura", groundAtt)
	addFolderLink(fVFX, "HaloOrbit", haloOrbit)
	addFolderLink(fVFX, "DragonMouth", mouthVfx)
	addFolderLink(fVFX, "BoostEffect", boostBurst)
	addFolderLink(fVFX, "SpawnEffect", groundAtt)
	addFolderLink(fSounds, "EngineIdle", idleSnd)
	addFolderLink(fSounds, "EngineDrive", driveSnd)
	addFolderLink(fSounds, "EnergyHum", energyHum)
	addFolderLink(fSounds, "BoostBurn", boostBurnSnd)
	addFolderLink(fAttachments, "SeatAnchor", seatAtt)
	addFolderLink(fAttachments, "DragonMouth", mouthAtt)
end

function BlenderDragonBuilder.Build(scaleFactor: number?, opts: BuildOptions?): Model?
	local template = getOrBuildTemplate()
	if not template then
		return nil
	end

	local sc = scaleFactor or 1.0
	local forViewport = (opts ~= nil and opts.forViewport == true) or (sc < 0.6)
	local lowVFX = (opts ~= nil and opts.lowVFX == true)

	local model = template:Clone()
	model.Name = "PrimordialVoidDragon"

	-- Keep Shop / Backpack / Hotbar thumbnails & miniature right-hand holds crisp (no 14-stud ground sigil or rear ribbons)
	if forViewport then
		local mAnim = model:FindFirstChild("Animations")
		if mAnim then
			local sigil = mAnim:FindFirstChild("GroundSigil")
			if sigil then
				sigil:Destroy()
			end
			local ribbons = mAnim:FindFirstChild("BoostRibbons")
			if ribbons then
				ribbons:Destroy()
			end
		end
	end

	if math.abs(sc - 1.0) > 0.001 then
		model:ScaleTo(sc)
	end

	local baseWheelR = tonumber(model:GetAttribute("BaseWheelRadius")) or 1.34
	local baseMinY = tonumber(model:GetAttribute("ExactMinWheelY")) or -0.02
	model:SetAttribute("VehicleScale", sc)
	model:SetAttribute("WheelRadius", baseWheelR * sc)
	model:SetAttribute("ExactMinWheelY", baseMinY * sc)
	model:SetAttribute("SeatHeightOffset", 1.72 * sc)

	local cfgFolder = Instance.new("Folder")
	cfgFolder.Name = "VehicleConfig"
	cfgFolder:SetAttribute("Id", "PrimordialVoidDragon")
	cfgFolder:SetAttribute("Rarity", "Primordial")
	cfgFolder:SetAttribute("WheelRadius", baseWheelR * sc)
	cfgFolder:SetAttribute("HighSpeedThreshold", 58)
	cfgFolder:SetAttribute("MaxSteerDeg", 28)
	cfgFolder.Parent = model

	if not forViewport then
		attachRuntimeVFXAndSounds(model, sc, lowVFX)
	end

	-- Re-ensure clean ground pivot after optional ScaleTo
	local rp = model.PrimaryPart
	if rp then
		rp.PivotOffset = CFrame.new(0, (baseMinY * sc) - rp.Position.Y, 0)
	end

	return model
end

BlenderDragonBuilder.BuildSeraphTemplate = buildRawTemplate
BlenderDragonBuilder.BuildFromGeometry = buildRawTemplate
BlenderDragonBuilder.BuildMeshPart = buildMeshPart

return BlenderDragonBuilder
