--!strict
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Bay = require(ReplicatedStorage.PetLab.PrimordialTestDrive)
local vehicles = require(ReplicatedStorage.Config.VehicleConfig)
local definition
for _, vehicle in vehicles do
	if vehicle.id == "PrimordialVoidDragon" then definition = vehicle break end
end
assert(definition, "Missing Primordial Void Dragon vehicle definition")

local bay = Bay.Build()
bay:WaitForChild("PrimordialVoidDragon"):Destroy() -- replaced by the animated client shells during Play

-- One replicated physical assembly. Each observer animates its cosmetic shell locally.
local rig = Instance.new("Model")
rig.Name = "PrimordialTestDriveRig"
rig.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
local seat = Instance.new("VehicleSeat")
seat.Name = "DriverSeat"
seat.Size = Vector3.new(2, 0.24, 1.8)
local seatOffset = CFrame.new(0, Bay.SeatHeight, 0.48)
seat.CFrame = Bay.Home * seatOffset
seat.Anchored = true
seat.Transparency = 1
seat.CanCollide = false
seat.CanTouch = false
seat.HeadsUpDisplay = false
seat.Torque = 0
seat.Parent = rig
rig.PrimaryPart = seat
local hull = Instance.new("Part")
hull.Name = "CollisionHull"
hull.Size = Vector3.new(4.9, 0.85, 8.5)
hull.CFrame = Bay.Home * CFrame.new(0, 0.91, -0.2)
hull.Transparency = 1
hull.CustomPhysicalProperties = PhysicalProperties.new(1, 0.35, 0, 1, 1)
hull.Parent = rig
local weld = Instance.new("WeldConstraint")
weld.Part0, weld.Part1, weld.Parent = seat, hull, hull

local att = Instance.new("Attachment", seat)
local spring = Instance.new("VectorForce")
spring.Attachment0 = att
spring.RelativeTo = Enum.ActuatorRelativeTo.World
spring.ApplyAtCenterOfMass = true
spring.Parent = seat
local motor = Instance.new("LinearVelocity")
motor.Attachment0 = att
motor.RelativeTo = Enum.ActuatorRelativeTo.World
motor.VelocityConstraintMode = Enum.VelocityConstraintMode.Plane
motor.PrimaryTangentAxis = Vector3.xAxis
motor.SecondaryTangentAxis = Vector3.zAxis
motor.Parent = seat
local upright = Instance.new("AlignOrientation")
upright.Attachment0 = att
upright.Mode = Enum.OrientationAlignmentMode.OneAttachment
upright.Responsiveness = 18
upright.MaxTorque = 1e7
upright.Parent = seat

local prompt = Instance.new("ProximityPrompt")
prompt.ActionText = "Test Drive"
prompt.ObjectText = definition.name
prompt.MaxActivationDistance = 12
prompt.RequiresLineOfSight = false
prompt.GamepadKeyCode = Enum.KeyCode.ButtonX
prompt.Parent = seat
local input = Instance.new("RemoteEvent")
input.Name = "DriveInput"
input.Parent = rig
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.RespectCanCollide = true
local axles = {Vector3.new(-2.54, 2, -2.55), Vector3.new(2.54, 2, -2.55),
	Vector3.new(-2.58, 2, 2.45), Vector3.new(2.58, 2, 2.45)}
local driver: Player? = nil
local throttle, steer, speed = 0, 0, 0
local boostUntil, nextBoost, lastInput = 0, 0, 0
local heading = Bay.Home.LookVector
local returning = false
local maxSpeed = 16 + definition.baseSpeedBonus * 0.35

prompt.Triggered:Connect(function(player)
	local char = player.Character
	local root = if char then char:FindFirstChild("HumanoidRootPart") else nil
	local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
	if returning or seat.Occupant or not hum or hum.Health <= 0 or hum.SeatPart then return end
	if root and root:IsA("BasePart") and (root.Position - seat.Position).Magnitude <= prompt.MaxActivationDistance + 2 then
		seat:Sit(hum)
	end
end)

seat:GetPropertyChangedSignal("Occupant"):Connect(function()
	local hum = seat.Occupant
	if hum then
		local player = Players:GetPlayerFromCharacter(hum.Parent)
		if not player or returning then hum.Sit = false return end
		driver = player
		rig:SetAttribute("DriverUserId", player.UserId)
		prompt.Enabled = false
		params.FilterDescendantsInstances = {rig, hum.Parent}
		upright.CFrame = seat.CFrame.Rotation
		seat.Anchored = false
		seat:SetNetworkOwner(nil)
	elseif driver then
		driver = nil
		returning = true
		rig:SetAttribute("Returning", true)
		rig:SetAttribute("DriverUserId", nil)
		seat.Anchored = true
		throttle, steer, speed, boostUntil, nextBoost = 0, 0, 0, 0, 0
		motor.PlaneVelocity = Vector2.zero
		spring.Force = Vector3.zero
		task.delay(0.75, function()
			if not rig.Parent then return end
			rig:PivotTo(Bay.Home * seatOffset)
			seat.AssemblyLinearVelocity = Vector3.zero
			seat.AssemblyAngularVelocity = Vector3.zero
			heading = Bay.Home.LookVector
			returning = false
			rig:SetAttribute("Returning", false)
			prompt.Enabled = true
		end)
	end
end)

input.OnServerEvent:Connect(function(player, gas, turn, action)
	if player ~= driver or not seat.Occupant or seat.Occupant.Parent ~= player.Character then return end
	if action == "Exit" then seat.Occupant.Sit = false return end
	if typeof(gas) ~= "number" or typeof(turn) ~= "number" then return end
	if not (math.abs(gas) <= 1 and math.abs(turn) <= 1) then return end
	local now = os.clock()
	throttle, steer, lastInput = gas, turn, now
	if action == "Boost" and now >= nextBoost then
		boostUntil = now + definition.boostDuration
		nextBoost = now + definition.boostCooldown
		rig:SetAttribute("VehicleBoostSeq", (rig:GetAttribute("VehicleBoostSeq") or 0) + 1)
	end
end)

RunService.PreSimulation:Connect(function(dt)
	if not driver then return end
	local now = os.clock()
	if now - lastInput > 0.6 then throttle, steer = 0, 0 end
	local base = seat.CFrame * seatOffset:Inverse()
	if base.Y < Bay.Home.Y - 8 then
		-- Recover the seated character before releasing the weld.
		rig:PivotTo(Bay.Home * seatOffset)
		if seat.Occupant then seat.Occupant.Sit = false end
		return
	end
	local heightSum, normalSum, count = 0, Vector3.zero, 0
	for _, axle in axles do
		local point = base:PointToWorldSpace(axle)
		local hit = workspace:Raycast(point, Vector3.new(0, -4.5, 0), params)
		if hit and hit.Normal.Y > 0.5 then
			heightSum += hit.Position.Y
			normalSum += hit.Normal
			count += 1
		end
	end
	motor.Enabled = count > 0
	if count == 0 then spring.Force = Vector3.zero return end
	local mass = seat.AssemblyMass
	local compression = heightSum / count - base.Y
	local lift = workspace.Gravity + compression * Bay.Spring - seat.AssemblyLinearVelocity.Y * Bay.Damping
	spring.Force = Vector3.yAxis * mass * math.clamp(lift, 0, workspace.Gravity * 3)
	local target = if throttle < 0 then throttle * Bay.ReverseSpeed else throttle * maxSpeed
	if now < boostUntil and throttle >= 0 then target = maxSpeed + definition.boostSpeedBonus end
	local rate = if speed * target < 0 or math.abs(target) < math.abs(speed) then Bay.Braking else Bay.Acceleration
	speed += math.clamp(target - speed, -rate * dt, rate * dt)
	local yaw = -steer * Bay.TurnRate * math.clamp(speed / 12, -1, 1) * dt
	heading = CFrame.Angles(0, yaw, 0):VectorToWorldSpace(heading)
	local up = normalSum.Unit
	local forward = (heading - up * heading:Dot(up)).Unit
	upright.CFrame = CFrame.lookAt(Vector3.zero, forward, up)
	motor.MaxForce = mass * Bay.Braking * 2
	motor.PlaneVelocity = Vector2.new(forward.X, forward.Z) * speed
end)
rig.Parent = workspace
