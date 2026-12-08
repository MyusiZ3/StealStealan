--!strict
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local function needsRuntimeBuild(hub: Instance): boolean
	for _, info in { "TrailShop", "VehicleShop" } do
		local shop = hub:FindFirstChild(info)
		if shop and shop:IsA("Model")
			and not shop:FindFirstChild("BlenderModel")
			and not shop:GetAttribute("UsesBlenderShop") then
			return true
		end
	end
	return false
end

local world = Workspace:WaitForChild("GameWorld", 45)
local hub = if world then world:WaitForChild("SanctuaryHub", 45) else nil
if not hub or not needsRuntimeBuild(hub) then return end

local modules = ReplicatedStorage.Modules
local dataFolder = modules.BlenderShopData
local Decoder = require(modules.DragonBlender.BlenderDragonBuilder)
local TAG = "BlenderMerchantShop"
local commonMeshes: { [string]: MeshPart } = {}
type MeshRow = { name: string, bucket: string, rigged: boolean, key: string, chunks: { string } }

local function invisible(parent: Instance, name: string, cf: CFrame, size: Vector3, solid: boolean): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Transparency = 1
	p.Anchored = true
	p.CastShadow = false
	p.CanCollide = solid
	p.CanQuery = solid
	p.CanTouch = false
	p.Parent = parent
	return p
end

local function materialize(row: MeshRow): MeshPart
	local cached = commonMeshes[row.key]
	if cached then return cached:Clone() end
	local chunks = table.create(#row.chunks)
	for i, slug in ipairs(row.chunks) do
		chunks[i] = require(dataFolder:FindFirstChild(slug) :: ModuleScript)
	end
	local mesh = assert(Decoder.BuildMeshPart(row.name, row.bucket, table.concat(chunks)))
	commonMeshes[row.key] = mesh
	return mesh:Clone()
end

local function addLighting(visual: Model, anchor: BasePart, scale: number, kind: string)
	local function point(name: string, pos: Vector3, color: Color3, range: number, strength: number)
		local socket = Instance.new("Attachment")
		socket.Position = pos * scale
		socket.Parent = anchor
		local light = Instance.new("PointLight")
		light.Name = name
		light.Color = color
		light.Range = range * scale
		light.Brightness = strength
		light.Shadows = false
		light.Parent = socket
	end
	for _, side in { -1, 1 } do
		point("Warm shop lantern", Vector3.new(side * 2.83, 2.96, -2.51), Color3.fromRGB(255, 178, 72), 2.5, 0.62)
	end
	if kind == "Vehicle" then
		point("Garage blue wash", Vector3.new(0, 3.25, -1.2), Color3.fromRGB(72, 148, 255), 3.1, 0.42)
	else
		point("Trail display glow", Vector3.new(0, 2.01, -1.21), Color3.fromRGB(179, 112, 255), 2.3, 0.38)
	end
end

local function install(shop: Model, kind: string, scale: number)
	if shop:GetAttribute("UsesBlenderShop") then return end
	local oldBase = shop.PrimaryPart
	local prompt = shop:FindFirstChild(kind .. "ShopPrompt", true)
	if not oldBase or not prompt or not prompt:IsA("ProximityPrompt") then return end
	-- Old shop PrimaryParts are rotated 180 deg relative to the plaza/ShopZone; flip pi so Blender front (-Z) faces players!
	local base = oldBase.CFrame * CFrame.new(0, -oldBase.Size.Y / 2, 0) * CFrame.Angles(0, math.pi, 0)
	local cfg = require(dataFolder:FindFirstChild(kind) :: ModuleScript)
	local visual = Instance.new("Model")
	visual.Name = "BlenderShopVisual"
	local ok, failure = pcall(function()
		local anchor = invisible(visual, "GroundPivot", base, Vector3.one * 0.1, false)
		visual.PrimaryPart = anchor
		for _, row: MeshRow in ipairs(cfg.meshes) do
			local mesh = materialize(row)
			local rest = mesh.CFrame
			mesh.Name = row.name
			mesh.CFrame = base * (rest.Rotation + rest.Position * scale)
			mesh.Size *= scale
			if row.rigged then
				mesh:SetAttribute("MerchantBone", row.name)
				mesh:SetAttribute("MerchantRest", rest.Rotation + rest.Position * scale)
				if row.name == "Eyes" then mesh:SetAttribute("MerchantEyeHeight", mesh.Size.Y) end
			end
			mesh.Parent = visual
		end
		local function proxy(name: string, pos: Vector3, size: Vector3): Part
			return invisible(visual, name, base * CFrame.new(pos * scale), size * scale, false)
		end
		proxy("Terrace", Vector3.new(0, 0.224, 0), Vector3.new(8.87, 0.448, 6.50))
		proxy("Entrance step", Vector3.new(0, 0.14, -3.31), Vector3.new(2.64, 0.28, 0.42))
		proxy("Back wall", Vector3.new(0, 2.30, 2.12), Vector3.new(6.24, 3.75, 0.32))
		for _, side in { -1, 1 } do
			proxy("Side wall", Vector3.new(side * 3.15, 2.29, 0.22), Vector3.new(0.32, 3.70, 4.45))
		end
		if kind == "Trail" then
			proxy("Sales counter", Vector3.new(0, 1.02, -0.97), Vector3.new(4.91, 1.08, 0.83))
		else
			for _, x in { -1.88, 0, 1.88 } do
				proxy("Display podium", Vector3.new(x, 0.72, -1.17), Vector3.new(1.55, 0.51, 1.50))
			end
		end
		addLighting(visual, anchor, scale, kind)
		local interaction = invisible(visual, "PromptAnchor", base * CFrame.new(0, 1.75 * scale, -2.72 * scale), Vector3.one * 0.18, false)
		visual:SetAttribute("ShopAnimation", kind)
		visual:SetAttribute("ShopScale", scale)
		visual:SetAttribute("GroundFrame", base)
		-- Build everything before replacing visible content or reparenting the working prompt.
		for _, old in shop:GetDescendants() do
			if old:IsA("BasePart") and old:GetAttribute("ShopZoneModal") == nil then
				old.Transparency = 1
				old.CanCollide = false
				old.CanQuery = false
				old.CanTouch = false
			elseif old:IsA("Light") or old:IsA("ParticleEmitter") or old:IsA("Beam")
				or old:IsA("SurfaceGui") or old:IsA("BillboardGui") then
				old.Enabled = false
			elseif old:IsA("Decal") then
				old.Transparency = 1
			end
		end
		prompt.Parent = interaction
		shop:SetAttribute("UsesBlenderShop", true)
		visual.Parent = shop
		CollectionService:AddTag(visual, TAG)
	end)
	if not ok then
		visual:Destroy()
		warn(("[BlenderShopVisuals] %s shop: %s"):format(kind, tostring(failure)))
	end
end

for _, info in { { name = "Trail", scale = 1.64 }, { name = "Vehicle", scale = 1.80 } } do
	local shop = hub:FindFirstChild(info.name .. "Shop")
	if shop and shop:IsA("Model") then install(shop, info.name, info.scale) end
end
for _, mesh in pairs(commonMeshes) do mesh:Destroy() end
