--!strict
local HttpService = game:GetService("HttpService")
local RunService = game:GetService("RunService")
local MeshUtil = require(script.Parent.CustomTreadmillMeshUtil)
local designs = HttpService:JSONDecode(require(script.Parent.WildTreadmillGeometry))

local Visuals = {}
local templates: { [number]: Model | boolean } = {}
local pending: { [number]: BindableEvent } = {}
local mounting: { [Model]: boolean } = setmetatable({}, { __mode = "k" })

local function getTemplate(level: number): Model?
	local loading = pending[level]
	if loading then
		loading.Event:Wait()
	end
	if templates[level] == nil then
		local signal = Instance.new("BindableEvent")
		pending[level] = signal
		local template = Instance.new("Model")
		template.Name = "WildTreadmillSkin"
		local ok, err = pcall(function()
			for name, packed in pairs(designs[level].groups) do
				local material = if name == "Neon" then Enum.Material.Neon else Enum.Material.SmoothPlastic
				local part, center = MeshUtil.BuildMeshPart(packed, material, true, {})
				assert(part, "EditableMesh unavailable")
				part.Name = name
				part.CFrame = CFrame.new(center)
				part.CastShadow = material ~= Enum.Material.Neon
				part.Parent = template
			end
			assert(#template:GetChildren() == 2)
			template.WorldPivot = CFrame.new()
		end)
		if ok then
			templates[level] = template
		else
			template:Destroy()
			templates[level] = false
			warn(("[WildTreadmillVisuals] Lv.%d retained its fallback: %s"):format(level, tostring(err)))
		end
		pending[level] = nil
		signal:Fire()
		signal:Destroy()
	end
	local template = templates[level]
	return if typeof(template) == "Instance" and template:IsA("Model") then template else nil
end

local function setFallbackHidden(model: Model, hidden: boolean)
	local segments = model:FindFirstChild("BeltSegments")
	for _, child in ipairs(model:GetChildren()) do
		if child ~= segments and child.Name ~= "WildTreadmillSkin" then
			for _, part in ipairs(child:GetDescendants()) do
				if part:IsA("BasePart") then
					if hidden then
						if part:GetAttribute("OrigFallbackTransp") == nil then
							part:SetAttribute("OrigFallbackTransp", part.Transparency)
							part:SetAttribute("OrigFallbackShadow", part.CastShadow)
						end
						part.Transparency = 1
						part.CastShadow = false
					else
						local origT = part:GetAttribute("OrigFallbackTransp")
						if type(origT) == "number" then
							part.Transparency = origT
						end
						local origS = part:GetAttribute("OrigFallbackShadow")
						if type(origS) == "boolean" then
							part.CastShadow = origS
						end
					end
				elseif part:IsA("ParticleEmitter") then
					if hidden then
						if part:GetAttribute("OrigFallbackEmit") == nil then
							part:SetAttribute("OrigFallbackEmit", part.Enabled)
						end
						part.Enabled = false
					else
						local origE = part:GetAttribute("OrigFallbackEmit")
						if type(origE) == "boolean" then
							part.Enabled = origE
						end
					end
				end
			end
		end
	end
end

local function mountSkin(model: Model, design: any, template: Model)
	local belt = model:FindFirstChild("RunningBelt")
	local segments = model:FindFirstChild("BeltSegments")
	if not belt or not segments or model:FindFirstChild(template.Name) then
		return
	end
	local skin = template:Clone()
	local sc = model:GetScale()
	if math.abs(sc - 1) > 0.001 then
		skin:ScaleTo(sc)
	end
	skin:PivotTo(model:GetPivot())
	setFallbackHidden(model, true)
	local color = Color3.fromRGB(table.unpack(design.belt))
	for _, part in ipairs(segments:GetDescendants()) do
		if part:IsA("BasePart") and part.Name ~= "BeltSlat" then
			part.Color = color
		end
	end
	skin.Parent = model
	model:SetAttribute("WildTreadmillDesign", design.name)
end

function Visuals.PrewarmAll()
	if RunService:IsRunning() and RunService:IsClient() then
		return
	end
	for lv = 1, 9 do
		if designs[lv] and templates[lv] == nil then
			getTemplate(lv)
		end
	end
end

function Visuals.Apply(model: Model, level: number)
	local design = designs[level]
	if not design
		or templates[level] == false
		or mounting[model]
		or model:FindFirstChild("WildTreadmillSkin")
		or (RunService:IsRunning() and RunService:IsClient())
	then
		return
	end

	local cached = templates[level]
	if typeof(cached) == "Instance" and cached:IsA("Model") then
		mountSkin(model, design, cached)
		return
	end

	-- Hide procedural fallback synchronously BEFORE parented to Workspace so old model never flashes!
	setFallbackHidden(model, true)
	mounting[model] = true
	task.defer(function()
		local template = getTemplate(level)
		mounting[model] = nil
		-- A plot can switch levels or unload while an EditableMesh is being baked.
		if not model.Parent and not model:FindFirstChild("RunningBelt") then
			return
		end
		if not template then
			setFallbackHidden(model, false)
			return
		end
		mountSkin(model, design, template)
	end)
end

return Visuals
