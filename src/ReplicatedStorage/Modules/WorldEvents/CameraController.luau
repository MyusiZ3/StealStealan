--!strict
-- CameraController.luau
-- Reusable WorldEventCinematicController supporting EstablishingShot, SkyFocusShot,
-- EventTransformationShot, WorldRevealShot, and PlayerReturnShot with obstruction detection,
-- reduced-motion fallback, trauma shake, and guaranteed gameplay camera/control restoration.

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

export type CameraShotName =
	"EstablishingShot"
	| "SkyFocusShot"
	| "EventTransformationShot"
	| "WorldRevealShot"
	| "PlayerReturnShot"

export type ShotKeyframe = {
	name: CameraShotName,
	startTime: number,
	endTime: number,
	pos: Vector3,
	lookAt: Vector3,
	fov: number,
}

export type CameraSessionConfig = {
	eventId: string,
	skyAnchorPos: Vector3,
	skyLookDir: Vector3,
	anchorPos: Vector3?,
	introDuration: number?,
	focusAt: number?,
	transformAt: number?,
	revealAt: number?,
	reducedMotion: boolean?,
	maxShake: number?,
}

local CameraController = {}

local localPlayer = Players.LocalPlayer
local isActive = false
local activeCamera: Camera? = nil

local savedCamType: Enum.CameraType = Enum.CameraType.Custom
local savedCamSubject: Instance? = nil
local savedFOV = 70
local savedCFrame: CFrame = CFrame.new()
local savedFocus = CFrame.new()
local savedPlayerPos: Vector3? = nil
local disabledControls: any = nil

local activeShots: { ShotKeyframe } = {}
local activeDuration = 5.4
local activeOrigFOV = 70
local activeRayParams: RaycastParams? = nil
local activeReducedMotion = false
local activeMaxShake = 0.85
local shakeTrauma = 0.0

local function getPlayerControls(): any?
	local ps = localPlayer:FindFirstChild("PlayerScripts")
	local pm = if ps then ps:FindFirstChild("PlayerModule") else nil
	if pm and pm:IsA("ModuleScript") then
		local ok, mod = pcall(require, pm)
		if ok and type(mod) == "table" and type(mod.GetControls) == "function" then
			local okCtrl, ctrls = pcall(function()
				return mod:GetControls()
			end)
			if okCtrl then
				return ctrls
			end
		end
	end
	return nil
end

local function findLandmarkFocus(): Vector3?
	local gw = Workspace:FindFirstChild("GameWorld")
	local hub = if gw then gw:FindFirstChild("SanctuaryHub") else nil
	local lm = if hub then hub:FindFirstChild("CentralLandmark") else nil
	if lm and lm:IsA("Model") then
		local pp = lm.PrimaryPart or lm:FindFirstChild("LandmarkPivotCore", true)
		if pp and pp:IsA("BasePart") then
			return pp.Position + Vector3.new(0, 6, 0)
		end
		local ok, cf = pcall(function()
			return lm:GetBoundingBox()
		end)
		if ok and typeof(cf) == "CFrame" then
			return cf.Position + Vector3.new(0, 4, 0)
		end
	end
	return nil
end

local function sanitizeCameraPoint(desiredPos: Vector3, lookAt: Vector3, rayParams: RaycastParams?): Vector3
	if not rayParams then
		return desiredPos
	end
	local dir = desiredPos - lookAt
	local dist = dir.Magnitude
	if dist < 2 then
		return desiredPos
	end
	local res = Workspace:Raycast(lookAt, dir.Unit * dist, rayParams)
	if res then
		local safeDist = math.max(4, res.Distance - 2.5)
		return lookAt + dir.Unit * safeDist
	end
	return desiredPos
end

local function checkPathClear(pos: Vector3, rayParams: RaycastParams?): boolean
	if not rayParams then
		return true
	end
	local skyRes = Workspace:Raycast(pos, Vector3.new(0, 75, 0), rayParams)
	return skyRes == nil
end

function CameraController.ResolveAnchorContext(): { anchorPos: Vector3, landmarkPos: Vector3?, lookDir: Vector3, useLandmark: boolean }
	local char = localPlayer.Character
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	local cam = Workspace.CurrentCamera
	local playerPos = if hrp then hrp.Position elseif cam then cam.CFrame.Position else Vector3.new(0, 8, -6)

	local lmPos = findLandmarkFocus()
	-- Always orient toward +Z (North wilderness skyline where Sanctuary Gate & World Event Sky Props sit)
	-- so sky visuals and camera shots match regardless of where the player/treadmill faces.
	if lmPos and (playerPos - lmPos).Magnitude <= 220 then
		return {
			anchorPos = lmPos,
			landmarkPos = lmPos,
			lookDir = Vector3.new(0, 0, 1),
			useLandmark = true,
		}
	end

	return {
		anchorPos = Vector3.new(playerPos.X, math.max(playerPos.Y + 6, 10), playerPos.Z),
		landmarkPos = nil,
		lookDir = Vector3.new(0, 0, 1),
		useLandmark = false,
	}
end

function CameraController.IsActive(): boolean
	return isActive
end

function CameraController.AddShake(amount: number)
	if not isActive or activeReducedMotion then
		return
	end
	shakeTrauma = math.min(activeMaxShake, shakeTrauma + amount)
end

function CameraController.Begin(cfg: CameraSessionConfig): boolean
	if isActive then
		CameraController.End()
	end
	local cam = Workspace.CurrentCamera
	if not cam or cam.CameraType == Enum.CameraType.Scriptable or cam.CameraType == Enum.CameraType.Fixed then
		return false
	end

	isActive = true
	activeCamera = cam
	activeReducedMotion = (cfg.reducedMotion == true)
	activeMaxShake = math.max(0, cfg.maxShake or 0.85)
	shakeTrauma = 0

	savedCamType = cam.CameraType
	savedCamSubject = cam.CameraSubject
	savedFOV = cam.FieldOfView
	savedCFrame = cam.CFrame
	savedFocus = cam.Focus
	activeOrigFOV = savedFOV

	local excludeList: { Instance } = {}
	if localPlayer.Character then
		table.insert(excludeList, localPlayer.Character)
	end
	local vfxFolder = Workspace:FindFirstChild("ClientWorldEventVFX")
	if vfxFolder then
		table.insert(excludeList, vfxFolder)
	end
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Exclude
	rp.RespectCanCollide = true
	rp.FilterDescendantsInstances = excludeList
	activeRayParams = rp

	-- Temporarily disable player movement controls during full non-busy cinematic (never teleports character)
	local ctrls = getPlayerControls()
	if ctrls then
		pcall(function()
			ctrls:Disable()
		end)
		disabledControls = ctrls
	end

	local ctx = CameraController.ResolveAnchorContext()
	local skyCenter = cfg.skyAnchorPos
	local lookDir = cfg.skyLookDir
	local rightDir = lookDir:Cross(Vector3.new(0, 1, 0))
	if rightDir.Magnitude < 0.05 then
		rightDir = Vector3.new(1, 0, 0)
	else
		rightDir = rightDir.Unit
	end

	local char = localPlayer.Character
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
	savedPlayerPos = if hrp and hrp:IsA("BasePart") then hrp.Position else nil

	local origin = cfg.anchorPos or ctx.anchorPos
	local subject = if ctx.useLandmark and ctx.landmarkPos then ctx.landmarkPos else origin
	-- Elevate safely above treadmill roofs, plot fences, and trees so cinematic never gets trapped behind props
	local baseElevY = if ctx.useLandmark then 22 else 28
	local estPos = subject - lookDir * 44 + rightDir * 15 + Vector3.new(0, baseElevY, 0)
	local estLook = subject + lookDir * 36 + Vector3.new(0, 12, 0)
	if not checkPathClear(estPos, rp) then
		estPos = Vector3.new(estPos.X, math.max(estPos.Y + 24, 48), estPos.Z)
	end
	estPos = sanitizeCameraPoint(estPos, estLook, rp)

	local widePos = subject - lookDir * 60 - rightDir * 19 + Vector3.new(0, baseElevY + 8, 0)
	local wideLook = subject:Lerp(skyCenter, 0.48)
	local focusPos: Vector3
	local focusLook: Vector3
	local transformPos: Vector3
	local focusFOV: number
	local transformFOV: number
	local wideFOV: number
	if cfg.eventId == "BloodMoon" then
		focusPos = origin + lookDir * 12 + rightDir * 6 + Vector3.new(0, 22, 0)
		focusLook = skyCenter - Vector3.new(0, 7, 0)
		transformPos = origin + lookDir * 55 + rightDir * 4 + Vector3.new(0, 41, 0)
		focusFOV, transformFOV, wideFOV = 56, 42, 73
	elseif cfg.eventId == "Aurora" then
		focusPos = origin - lookDir * 13 + rightDir * 31 + Vector3.new(0, 28, 0)
		focusLook = skyCenter - rightDir * 17
		transformPos = origin + lookDir * 15 - rightDir * 31 + Vector3.new(0, 41, 0)
		focusFOV, transformFOV, wideFOV = 67, 68, 76
	elseif cfg.eventId == "BlackHole" then
		focusPos = origin + lookDir * 8 - rightDir * 12 + Vector3.new(0, 24, 0)
		focusLook = skyCenter - Vector3.new(0, 4, 0)
		transformPos = origin + lookDir * 52 + rightDir * 6 + Vector3.new(0, 42, 0)
		focusFOV, transformFOV, wideFOV = 58, 44, 75
	else
		focusPos = origin - lookDir * 4 - rightDir * 17 + Vector3.new(0, 23, 0)
		focusLook = skyCenter + Vector3.new(0, 28, 0)
		transformPos = origin + lookDir * 7 + rightDir * 14 + Vector3.new(0, 36, 0)
		focusFOV, transformFOV, wideFOV = 63, 66, 73
	end

	local function openSkyOrFallback(point: Vector3): Vector3
		return if checkPathClear(point, rp) then point else estPos
	end
	activeDuration = cfg.introDuration or 5.4
	local focusAt = activeDuration * (cfg.focusAt or 0.22) * 0.75
	local transformAt = activeDuration * (cfg.transformAt or 0.36) - 0.34
	local revealAt = activeDuration * (cfg.revealAt or 0.66) - 0.12
	local returnAt = activeDuration - 0.72
	activeShots = {
		{ name = "EstablishingShot", startTime = 0, endTime = focusAt, pos = estPos, lookAt = estLook, fov = savedFOV },
		{ name = "SkyFocusShot", startTime = focusAt, endTime = transformAt, pos = openSkyOrFallback(focusPos), lookAt = focusLook, fov = focusFOV },
		{ name = "EventTransformationShot", startTime = transformAt, endTime = revealAt, pos = openSkyOrFallback(transformPos), lookAt = skyCenter, fov = transformFOV },
		{ name = "WorldRevealShot", startTime = revealAt, endTime = returnAt, pos = openSkyOrFallback(widePos), lookAt = wideLook, fov = wideFOV },
		{ name = "PlayerReturnShot", startTime = returnAt, endTime = activeDuration, pos = savedCFrame.Position,
			lookAt = savedCFrame.Position + savedCFrame.LookVector * 30, fov = savedFOV },
	}

	cam.CameraType = Enum.CameraType.Scriptable
	return true
end

local function easeInOutCubic(t: number): number
	if t < 0.5 then
		return 4 * t * t * t
	end
	return 1 - math.pow(-2 * t + 2, 3) * 0.5
end

function CameraController.Update(elapsed: number, dt: number): CameraShotName
	if not isActive then
		return "PlayerReturnShot"
	end
	local cam = Workspace.CurrentCamera
	if not cam or cam ~= activeCamera or cam.CameraType ~= Enum.CameraType.Scriptable then
		CameraController.End()
		return "PlayerReturnShot"
	end

	-- Keep player return shot anchored to player's live camera/character position safely
	local char = localPlayer.Character
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	if hrp and savedPlayerPos and #activeShots >= 5 then
		local ret = activeShots[#activeShots]
		local drift = hrp.Position - savedPlayerPos
		ret.pos = savedCFrame.Position + drift
		ret.lookAt = ret.pos + savedCFrame.LookVector * 30
	end

	local prevShot = activeShots[1]
	local curShot = activeShots[1]
	for i, s in ipairs(activeShots) do
		if elapsed >= s.startTime then
			curShot = s
			prevShot = if i > 1 then activeShots[i - 1] else s
		end
	end

	local segLen = math.max(0.05, curShot.endTime - curShot.startTime)
	local rawAlpha = math.clamp((elapsed - curShot.startTime) / segLen, 0, 1)
	local alpha = easeInOutCubic(rawAlpha)

	local fromPos = if curShot == prevShot then savedCFrame.Position else prevShot.pos
	local fromLook = if curShot == prevShot then (savedCFrame.Position + savedCFrame.LookVector * 30) else prevShot.lookAt
	local fromFov = if curShot == prevShot then activeOrigFOV else prevShot.fov

	local pos = fromPos:Lerp(curShot.pos, alpha)
	local look = fromLook:Lerp(curShot.lookAt, alpha)
	local fov = fromFov + (curShot.fov - fromFov) * alpha
	-- Only prevent camera from clipping inside solid rock along look-at line (never trap sweep behind plot fences/trees)
	if activeRayParams and curShot.name ~= "PlayerReturnShot" then
		pos = sanitizeCameraPoint(pos, look, activeRayParams)
	end

	if (look - pos).Magnitude < 0.25 then
		look = pos + Vector3.new(0, 0, -10)
	end
	local cf = CFrame.lookAt(pos, look)

	if shakeTrauma > 0.005 and not activeReducedMotion then
		shakeTrauma = math.max(0, shakeTrauma - dt * 2.8)
		local mag = shakeTrauma * shakeTrauma
		cf = cf * CFrame.new(
			(math.random() - 0.5) * mag * 1.4,
			(math.random() - 0.5) * mag * 1.4,
			0
		) * CFrame.Angles(
			(math.random() - 0.5) * mag * 0.025,
			(math.random() - 0.5) * mag * 0.025,
			0
		)
	else
		shakeTrauma = 0
	end

	cam.CFrame = cf
	cam.Focus = CFrame.new(look)
	cam.FieldOfView = fov
	return curShot.name
end

function CameraController.End()
	if not isActive then
		return
	end
	isActive = false
	shakeTrauma = 0
	local cam = activeCamera
	activeCamera = nil

	if disabledControls then
		local ctrls = disabledControls
		disabledControls = nil
		pcall(function()
			ctrls:Enable()
		end)
	end

	if cam and Workspace.CurrentCamera == cam and cam.CameraType == Enum.CameraType.Scriptable then
		local returnShot = activeShots[#activeShots]
		cam.CFrame = if returnShot then savedCFrame + (returnShot.pos - savedCFrame.Position) else savedCFrame
		cam.Focus = savedFocus + (cam.CFrame.Position - savedCFrame.Position)
		cam.FieldOfView = savedFOV
		local char = localPlayer.Character
		local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
		if savedCamSubject and savedCamSubject.Parent then
			cam.CameraSubject = savedCamSubject
		elseif hum then
			cam.CameraSubject = hum
		end
		cam.CameraType = savedCamType
	end
end

function CameraController.GetDuration(): number
	return activeDuration
end

return CameraController
