local AssetService = game:GetService("AssetService")
local EncodingService = game:GetService("EncodingService")
local HttpService = game:GetService("HttpService")

local Exhibit = { Name = "BiomeEnemyLineup" }
local SCALE = 3.6
local TIER_SCALES = { 1, 1.08, 1.17, 1.26, 1.36 }
local ACCENTS = {
	Color3.fromRGB(110, 190, 84),
	Color3.fromRGB(59, 198, 163),
	Color3.fromRGB(239, 156, 72),
	Color3.fromRGB(105, 193, 255),
	Color3.fromRGB(201, 104, 255),
}

local function buildMesh(payload, material, origin)
	local data = EncodingService:Base64Decode(buffer.fromstring(payload))
	local count = buffer.readu32(data, 0)
	local edit = assert(AssetService:CreateEditableMesh(), "EditableMesh unavailable")
	local ok, mesh = pcall(function()
		local points = table.create(count)
		local low, high = Vector3.one * math.huge, -Vector3.one * math.huge
		for index = 1, count do
			local offset = 4 + 6 * (index - 1)
			local position = Vector3.new(buffer.readi16(data, offset), buffer.readi16(data, offset + 2), buffer.readi16(data, offset + 4)) * (SCALE / 1000)
			points[index] = position
			low, high = low:Min(position), high:Max(position)
		end
		local center = (low + high) / 2
		for index, point in ipairs(points) do
			points[index] = edit:AddVertex(point - center)
		end
		local colors = {}
		for offset = 4 + 6 * count, buffer.len(data) - 9, 9 do
			local a = points[buffer.readu16(data, offset) + 1]
			local b = points[buffer.readu16(data, offset + 2) + 1]
			local c = points[buffer.readu16(data, offset + 4) + 1]
			local face = edit:AddTriangle(a, c, b)
			local r, g, bColor = buffer.readu8(data, offset + 6), buffer.readu8(data, offset + 7), buffer.readu8(data, offset + 8)
			local key = r * 65536 + g * 256 + bColor
			local color = colors[key]
			if color == nil then
				color = edit:AddColor(Color3.fromRGB(r, g, bColor), 1)
				colors[key] = color
			end
			edit:SetFaceColors(face, { color, color, color })
		end
		local status, content = AssetService:CreateDataModelContentAsync(Content.fromObject(edit))
		assert(status == Enum.CreateContentResult.Success, tostring(status))
		local part = AssetService:CreateMeshPartAsync(content, { CollisionFidelity = Enum.CollisionFidelity.Box })
		part.Name = material
		part.Material = Enum.Material[material]
		part.Color = Color3.new(1, 1, 1)
		part.CanCollide = false
		part.CanTouch = false
		part.Anchored = true
		part.DoubleSided = true
		part.CFrame = origin * CFrame.new(center)
		return part
	end)
	edit:Destroy()
	assert(ok, mesh)
	return mesh
end

local function stand(name, position, size, color, material, parent)
	local part = Instance.new("Part")
	part.Name = name
	part.Position = position
	part.Size = size
	part.Color = color
	part.Material = material
	part.Anchored = true
	part.Parent = parent
	return part
end

function Exhibit.Build()
	local display = Instance.new("Model")
	display.Name = Exhibit.Name
	local ok, err = pcall(function()
		local leftEdge = -134
		for tier, accent in ipairs(ACCENTS) do
			local module = script.Parent.BiomeEnemyGeometry["Tier" .. tier]
			local entries = HttpService:JSONDecode(require(module))
			local pair = Instance.new("Model")
			pair.Name = entries[1].biome
			pair.Parent = display
			local scale = TIER_SCALES[tier]
			local width = 14.6 * scale
			local x = leftEdge + width / 2
			leftEdge += width + 1.8
			stand("Plinth", Vector3.new(x, .14, 64), Vector3.new(width, .28, 8.8), Color3.fromRGB(26, 29, 40), Enum.Material.Slate, pair)
			stand("Biome Trim", Vector3.new(x, .27, 68.32), Vector3.new(width - .2, .12, .10), accent, Enum.Material.Neon, pair)
			local header = stand("Label Mount", Vector3.new(x, 11.5, 64), Vector3.one, accent, Enum.Material.SmoothPlastic, pair)
			header.Transparency = 1
			header.CanCollide = false
			header.CanQuery = false
			header.CanTouch = false
			local billboard = Instance.new("BillboardGui")
			billboard.Name = "Biome Label"
			billboard.Size = UDim2.fromOffset(240, 60)
			billboard.MaxDistance = 116
			billboard.Parent = header
			local label = Instance.new("TextLabel")
			label.BackgroundTransparency = 1
			label.Size = UDim2.fromScale(1, 1)
			label.Font = Enum.Font.GothamBold
			label.Text = entries[1].biome:gsub("(%l)(%u)", "%1 %2") .. "\n" .. entries[1].name
			label.TextColor3 = accent
			label.TextStrokeTransparency = .30
			label.TextSize = 16
			label.Parent = billboard
			local highestPoint = 0
			for _, entry in ipairs(entries) do
				local isBoss = entry.role == "Boss"
				local origin = CFrame.new(x + (if isBoss then -2.6 else 3.5) * scale, .29, 64)
				local character = Instance.new("Model")
				character.Name = entry.name
				character:SetAttribute("Role", entry.role)
				character:SetAttribute("BiomeId", entry.biome)
				character.Parent = pair
				for material, payload in pairs(entry.groups) do
					buildMesh(payload, material, origin).Parent = character
				end
				character.WorldPivot = origin
				character:ScaleTo(scale)
				local box, size = character:GetBoundingBox()
				highestPoint = math.max(highestPoint, box.Position.Y + size.Y / 2)
			end
			header.Position = Vector3.new(x, highestPoint + 1.15, 64)
		end
	end)
	if not ok then
		display:Destroy()
		error(err)
	end
	return display
end

return Exhibit
