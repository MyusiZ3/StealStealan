--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ContentProvider = game:GetService("ContentProvider")
local SkyAssets = {}

export type MeshLayer = { part: MeshPart, baseColor: Color3, opacity: number }
export type Asset = { model: Model, layers: { MeshLayer } }

local function getLibrary(): Instance?
	local prefabs = ReplicatedStorage:FindFirstChild("Prefabs")
	return if prefabs then prefabs:FindFirstChild("WorldEventSkyAssets") else nil
end

function SkyAssets.Preload()
	local library = getLibrary()
	if not library then return end
	local meshes: { Instance } = {}
	for _, item in library:GetDescendants() do
		if item:IsA("MeshPart") then table.insert(meshes, item) end
	end
	task.defer(function()
		pcall(function() ContentProvider:PreloadAsync(meshes) end)
	end)
end

function SkyAssets.Clone(name: string, parent: Instance, scale: number): Asset?
	local library = getLibrary()
	local template = if library then library:FindFirstChild(name) else nil
	if not template or not template:IsA("Model") then return nil end
	local model = template:Clone()
	local layers: { MeshLayer } = {}
	for _, part in model:GetDescendants() do
		if part:IsA("MeshPart") then
			table.insert(layers, {
				part = part, baseColor = part.Color, opacity = tonumber(part:GetAttribute("Opacity")) or 1,
			})
			part.Transparency = 1
		end
	end
	if #layers == 0 then model:Destroy(); return nil end
	model:ScaleTo(model:GetScale() * scale)
	model.Parent = parent
	return { model = model, layers = layers }
end

function SkyAssets.Fade(asset: Asset, alpha: number)
	for _, layer in asset.layers do
		layer.part.Transparency = 1 - math.clamp(alpha * layer.opacity, 0, 1)
	end
end

return SkyAssets
