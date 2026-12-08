--!strict
local Decoder = require(script.Parent.DragonBlender.BlenderDragonBuilder)
local data = script.Parent:WaitForChild("LassoMeshData")

local ready = Instance.new("BindableEvent")
local templates: { [number]: Model } = {}
local requested: { [number]: boolean } = {}
local unavailable = false

local Models = { Ready = ready.Event }

function Models.Clone(tier: number, scale: number): Model?
	local template = templates[tier]
	if template then
		local model = template:Clone()
		model:ScaleTo(scale)
		return model
	end
	local source = data:FindFirstChild("Tier" .. tier)
	if unavailable or requested[tier] or not source or not source:IsA("ModuleScript") then
		return nil
	end
	requested[tier] = true
	task.spawn(function()
		local model = Instance.new("Model")
		model.Name = "LassoVisual_T" .. tier
		local handle = Instance.new("Part")
		handle.Name = "Handle"
		handle.Size = Vector3.one * 0.16
		handle.Transparency = 1
		handle.Anchored = true
		handle.Massless = true
		handle.CanCollide = false
		handle.CanTouch = false
		handle.CanQuery = false
		handle.CastShadow = false
		handle.Parent = model
		model.PrimaryPart = handle
		local collar = Instance.new("Attachment")
		collar.Name = "LassoLineOrigin"
		collar.Position = Vector3.new(0, 0.41, 0)
		collar.Parent = handle
		local ok, err = pcall(function()
			for _, row in ipairs(require(source)) do
				local part = assert(Decoder.BuildMeshPart(row[1], row[2], row[3]))
				part.Name = row[1] .. row[2]
				part:SetAttribute("LassoFlyingLoop", row[1] == "Loop")
				part.Parent = model
			end
		end)
		if not ok then
			model:Destroy()
			if not unavailable then warn("Blender lasso mesh unavailable:", err) end
			unavailable = true
			return
		end
		templates[tier] = model
		ready:Fire(tier)
	end)
	return nil
end

return Models
