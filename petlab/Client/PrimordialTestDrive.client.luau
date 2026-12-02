--!strict
local Players = game:GetService("Players")
local ContextActionService = game:GetService("ContextActionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Builder = require(ReplicatedStorage.Modules.PrimordialVehicleBuilder)
local Controller = require(ReplicatedStorage.Modules.PrimordialVehicleController)
local Bay = require(ReplicatedStorage.PetLab.PrimordialTestDrive)
local rig = workspace:WaitForChild("PrimordialTestDriveRig")
local seat = rig:WaitForChild("DriverSeat") :: VehicleSeat
local remote = rig:WaitForChild("DriveInput") :: RemoteEvent
local player = Players.LocalPlayer
local seatToGround = CFrame.new(0, -Bay.SeatHeight, -0.48)
local quality = UserSettings():GetService("UserGameSettings")
local handle: Controller.VehicleHandle? = nil
local function refreshQuality()
	local level = quality.SavedQualityLevel.Value
	Controller.SetLowVFX(level > 0 and level <= 4 or level == 0 and game:GetService("UserInputService").TouchEnabled)
end
refreshQuality()
quality:GetPropertyChangedSignal("SavedQualityLevel"):Connect(refreshQuality)

local function refreshShell()
	if rig:GetAttribute("Returning") then
		Controller.Unregister(rig, true)
		handle = nil
	elseif not handle then
		local model = Builder.Build(1)
		model.Parent = workspace
		handle = Controller.Register(rig, model, seat.CFrame * seatToGround)
	end
end
rig:GetAttributeChangedSignal("Returning"):Connect(refreshShell)
refreshShell()

local driving = false
local function action(name: string, state: Enum.UserInputState)
	if state == Enum.UserInputState.Begin and driving then
		remote:FireServer(seat.ThrottleFloat, seat.SteerFloat, if name == "PetLabBoost" then "Boost" else "Exit")
	end
	return Enum.ContextActionResult.Sink
end
local function refreshDriver()
	driving = rig:GetAttribute("DriverUserId") == player.UserId
	if driving then
		ContextActionService:BindAction("PetLabBoost", action, true, Enum.KeyCode.LeftShift, Enum.KeyCode.ButtonR1)
		ContextActionService:SetTitle("PetLabBoost", "Boost")
		ContextActionService:SetPosition("PetLabBoost", UDim2.fromScale(0.70, 0.36))
		ContextActionService:BindAction("PetLabExit", action, true, Enum.KeyCode.E, Enum.KeyCode.ButtonB)
		ContextActionService:SetTitle("PetLabExit", "Exit")
		ContextActionService:SetPosition("PetLabExit", UDim2.fromScale(0.48, 0.52))
	else
		ContextActionService:UnbindAction("PetLabBoost")
		ContextActionService:UnbindAction("PetLabExit")
	end
end
rig:GetAttributeChangedSignal("DriverUserId"):Connect(refreshDriver)
refreshDriver()

local sinceInput = 0
RunService.RenderStepped:Connect(function(dt)
	if driving then
		sinceInput += dt
		if sinceInput >= 1 / 20 then
			sinceInput = 0
			remote:FireServer(seat.ThrottleFloat, seat.SteerFloat)
		end
	end
	local camera = workspace.CurrentCamera
	if handle and camera then
		local vel = seat.AssemblyLinearVelocity
		handle.isLocal = driving
		local steer = if driving then seat.CFrame.RightVector * seat.SteerFloat else Vector3.zero
		Controller.StepHandle(handle, dt, seat.CFrame * seatToGround, Vector3.new(vel.X, 0, vel.Z), steer, camera.CFrame.Position)
	end
end)
