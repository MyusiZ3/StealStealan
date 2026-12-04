--!strict
-- Visual-only mesh clusters for the existing Motor6D guard skeleton.
local AssetService = game:GetService("AssetService")
local EncodingService = game:GetService("EncodingService")
local HttpService = game:GetService("HttpService")
local Geometry = script.Parent.PetWardenVisualGeometry

local Visuals = {}
local templates: { [string]: Model | boolean } = {}
local pending: { [string]: BindableEvent } = {}

local function buildPart(name: string, payload: string, output: Model)
	local hub, material = name:match("^(%a+)%.(%a+)$")
	assert(hub and material, "Invalid guard mesh cluster")
	local data = EncodingService:Base64Decode(buffer.fromstring(payload))
	local count = buffer.readu32(data, 0)
	local vertices = table.create(count)
	local low, high = Vector3.one * math.huge, -Vector3.one * math.huge
	for i = 1, count do
		local offset = 4 + 6 * (i - 1)
		local point = Vector3.new(buffer.readi16(data, offset), buffer.readi16(data, offset + 2), buffer.readi16(data, offset + 4)) / 1000
		vertices[i] = point
		low, high = low:Min(point), high:Max(point)
	end

	local center = (low + high) / 2
	local edit = assert(AssetService:CreateEditableMesh(), "EditableMesh unavailable")
	local ok, result = pcall(function()
		local ids = table.create(count)
		for i, vertex in ipairs(vertices) do
			ids[i] = edit:AddVertex(vertex - center)
		end
		local colors: { [number]: number } = {}
		for offset = 4 + 6 * count, buffer.len(data) - 9, 9 do
			local face = edit:AddTriangle(
				ids[buffer.readu16(data, offset) + 1],
				ids[buffer.readu16(data, offset + 2) + 1],
				ids[buffer.readu16(data, offset + 4) + 1]
			)
			local r, g, b = buffer.readu8(data, offset + 6), buffer.readu8(data, offset + 7), buffer.readu8(data, offset + 8)
			local key = r * 65536 + g * 256 + b
			local color = colors[key] or edit:AddColor(Color3.fromRGB(r, g, b), 1)
			colors[key] = color
			edit:SetFaceColors(face, { color, color, color })
		end
		local status, content = AssetService:CreateDataModelContentAsync(Content.fromObject(edit))
		assert(status == Enum.CreateContentResult.Success, tostring(status))
		return AssetService:CreateMeshPartAsync(content, { CollisionFidelity = Enum.CollisionFidelity.Box })
	end)
	edit:Destroy()
	assert(ok, result)
	local part = result :: MeshPart
	part.Name = name
	part:SetAttribute("BoneCluster", hub)
	part.Material = if material == "Neon" then Enum.Material.Neon else Enum.Material.SmoothPlastic
	part.Color = Color3.new(1, 1, 1)
	part.CFrame = CFrame.new(center)
	part.Anchored = true
	part.Massless = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Parent = output
end

function Visuals.Clone(tier: number, isBoss: boolean, scale: number): Model?
	local role = if isBoss then "Boss" else "Minion"
	local key = tostring(tier) .. role
	local inflight = pending[key]
	if inflight then
		inflight.Event:Wait()
	end
	if templates[key] == nil then
		local signal = Instance.new("BindableEvent")
		pending[key] = signal
		local template = Instance.new("Model")
		template.Name = "PetWardenVisual"
		local ok, err = pcall(function()
			local source = Geometry:FindFirstChild("Tier" .. tier)
			assert(source and source:IsA("ModuleScript"), "Missing guard geometry")
			local data = HttpService:JSONDecode(require(source))
			for name, payload in pairs(data[role]) do
				buildPart(name, payload, template)
			end
			assert(#template:GetChildren() > 0, "Empty guard geometry")
			template.WorldPivot = CFrame.new()
		end)
		if ok then
			templates[key] = template
		else
			template:Destroy()
			templates[key] = false
			warn(("[PetWardenVisuals] Using original guard for %s: %s"):format(key, tostring(err)))
		end
		pending[key] = nil
		signal:Fire()
		signal:Destroy()
	end
	local template = templates[key]
	if typeof(template) == "Instance" and template:IsA("Model") then
		local clone = template:Clone()
		clone:ScaleTo(scale)
		return clone
	end
	return nil
end

return Visuals
