--!strict
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local data = ReplicatedStorage.Modules.BlenderShopData
local TAG = "BlenderMerchantShop"
type Frame = { [string]: any }
local animations: { [string]: { Frame } } = {}
local elapsed = 0

RunService.Heartbeat:Connect(function(dt)
	elapsed += dt
	if elapsed < 1 / 30 then return end
	elapsed = 0
	local camera = Workspace.CurrentCamera
	if not camera then return end
	local now = Workspace:GetServerTimeNow()
	local spinNow = os.clock()
	for _, shop in CollectionService:GetTagged(TAG) do
		local origin = shop:GetAttribute("GroundFrame")
		local scale = shop:GetAttribute("ShopScale")
		local kind = shop:GetAttribute("ShopAnimation")
		if typeof(origin) ~= "CFrame" or type(scale) ~= "number" or type(kind) ~= "string"
			or (camera.CFrame.Position - origin.Position).Magnitude > 180 then
			continue
		end
		for _, piece in shop:GetChildren() do
			if not piece:IsA("MeshPart") then continue end
			local wmPivot = piece:GetAttribute("WindmillPivot")
			local wmRest = piece:GetAttribute("WindmillRest")
			if typeof(wmPivot) == "CFrame" and typeof(wmRest) == "CFrame" then
				local ang = (spinNow * 1.35) % (math.pi * 2)
				piece.CFrame = wmPivot * CFrame.Angles(0, 0, -ang) * wmRest
			end
		end
		local clip = animations[kind]
		if not clip then
			local source = data:FindFirstChild(kind)
			if not source or not source:IsA("ModuleScript") then continue end
			clip = require(source).animation
			animations[kind] = clip
		end
		local phase = ((now + (if kind == "Vehicle" then 1.0 else 0)) * 12) % (#clip - 1)
		local i = math.floor(phase) + 1
		local alpha = phase % 1
		local a, b = clip[i], clip[i + 1]
		for _, piece in shop:GetChildren() do
			if not piece:IsA("MeshPart") then continue end
			local bone = piece:GetAttribute("MerchantBone")
			local rest = piece:GetAttribute("MerchantRest")
			if type(bone) ~= "string" or typeof(rest) ~= "CFrame" then continue end
			local key = if bone == "Eyes" then "Head" else bone
			local delta = (a[key] :: CFrame):Lerp(b[key] :: CFrame, alpha)
			piece.CFrame = origin * (delta.Rotation + delta.Position * scale) * rest
			local eyeHeight = piece:GetAttribute("MerchantEyeHeight")
			if type(eyeHeight) == "number" then
				local blink = a.blink + (b.blink - a.blink) * alpha
				piece.Size = Vector3.new(piece.Size.X, eyeHeight * (1 - 0.9 * blink), piece.Size.Z)
			end
		end
	end
end)
