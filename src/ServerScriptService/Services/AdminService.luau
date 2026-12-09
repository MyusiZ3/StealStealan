--!strict
-- AdminService.luau
-- Zero-Trust Server-Verified Admin RBAC (UserId + Username), Dynamic ServerStorage UI Provisioning,
-- Superadmin-Only Titles (Owner / Admin), Overhead & Chat Tags, Moderation (Kill/Kick/Ban/TP/Freeze),
-- Economy (Give/Set Money, Give/Set Speed, Tuners), World & Pet Spawner, & Admin Abuse Events.

local CollectionService = game:GetService("CollectionService")
local MessagingService = game:GetService("MessagingService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")
local TeleportService = game:GetService("TeleportService")
local TextService = game:GetService("TextService")
local Workspace = game:GetService("Workspace")

local Types = require(ReplicatedStorage.Shared.Types)
local AnimalConfig = require(ReplicatedStorage.Config.AnimalConfig)
local BiomeConfig = require(ReplicatedStorage.Config.BiomeConfig)
local LassoConfig = require(ReplicatedStorage.Config.LassoConfig)
local TrailConfig = require(ReplicatedStorage.Config.TrailConfig)
local VehicleConfig = require(ReplicatedStorage.Config.VehicleConfig)
local MonetizationConfig = require(ReplicatedStorage.Config.MonetizationConfig)
local GameConfig = require(ReplicatedStorage.Config.GameConfig)
local FormatUtil = require(ReplicatedStorage.Modules.FormatUtil)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local AdminConfig = require(script.Parent.AdminConfig)
local DataService = require(script.Parent.DataService)
local BadgeAwardService = require(script.Parent.BadgeAwardService)
local PassManager = require(script.Parent.PassManager)
local PlotService = require(script.Parent.PlotService)
local PromoCodeService = require(script.Parent.PromoCodeService)
local OwnerVfxCatalog = require(script.Parent.OwnerVfxCatalog)

local AdminService = {}

type VerifiedRoleRecord = {
	rank: number,
	title: string,
	isRoot: boolean,
	username: string,
}

local verifiedRoles: { [number]: VerifiedRoleRecord } = {}
local activePlayerCosmetics: { [number]: OwnerVfxCatalog.OwnerCosmeticsConfig } = {}
local activeEvents: { [string]: number } = {}
local activeEventDurations: { [string]: number } = {}
local liveTuners = {
	cashMult = 1.0,
	speedMult = 1.0,
	poacherSpeedMult = 1.0,
	resistanceMult = 1.0,
	rarityLuckMult = 1.0,
	mutationLuckMult = 1.0,
}
local poachersDisabled: boolean = false

type ProfileSnapshotRecord = {
	savedAt: number,
	savedBy: string,
	data: { [string]: any },
}
local profileSnapshots: { [number]: ProfileSnapshotRecord } = {}

local function deepCopyValue(v: any): any
	if type(v) ~= "table" then
		return v
	end
	local out = {}
	for k, val in pairs(v) do
		out[deepCopyValue(k)] = deepCopyValue(val)
	end
	return out
end

local function saveProfileSnapshotInternal(target: Player, savedBy: string): boolean
	local prof = DataService.GetProfile(target)
	if not prof then
		return false
	end
	profileSnapshots[target.UserId] = {
		savedAt = os.time(),
		savedBy = savedBy,
		data = deepCopyValue(prof),
	}
	return true
end

local GLOBAL_ADMIN_TOPIC = "StealStealan_GlobalAdmin_v1"

local rarityWeightOverrides: { [string]: number } = {}
local mutationWeightOverrides: { [string]: number } = {}
local sizeBracketOverrides: { [string]: number } = {}
local semiRngPity = {
	luckyEvery = 10,
	ultraEvery = 25,
}
local DEFAULT_MAX_CRATE_SIZE = 4.80
local DEFAULT_MAX_FUSE_SIZE = 6.00
local maxCrateSize: number = DEFAULT_MAX_CRATE_SIZE
local maxFuseSize: number = DEFAULT_MAX_FUSE_SIZE
local forcedWildMutation: string = "Random"

export type AuditLogEntry = {
	ts: number,
	kind: "Security" | "Admin",
	actor: string,
	detail: string,
}

local MAX_AUDIT_LOGS = 80
local auditLogs: { AuditLogEntry } = {}
local serverLocked = false
local serverLockReason = "Server is locked by Owner for maintenance/recording."
local softShutdownRunning = false
local activeWeather: "Clear" | "BloodMoon" | "Aurora" | "VoidStorm" | "BlackHole" = "Clear"
local activeWeatherEndsAt = 0
local activeWeatherDuration = 0
local activeEventStartTime = 0
local activeEventEndTime = 0
local previousWeather = "None"
local currentEventPhase: "Inactive" | "Anticipation" | "IntroCinematic" | "Active" | "Ending" | "EnvironmentRestoration" = "Inactive"
local eventPhaseSeq = 0
local weatherLifecycleGen = 0

type WeatherBuffConfig = {
	cashMult: number,
	speedMult: number,
	rarityLuckMult: number,
	mutationLuckMult: number,
	sizeMult: number,
}

local DEFAULT_WEATHER_CONFIG: { [string]: WeatherBuffConfig } = {
	BloodMoon = {
		cashMult = 2.0,
		speedMult = 1.0,
		rarityLuckMult = 1.0,
		mutationLuckMult = 3.0,
		sizeMult = 1.0,
	},
	Aurora = {
		cashMult = 1.0,
		speedMult = 1.5,
		rarityLuckMult = 1.0,
		mutationLuckMult = 1.0,
		sizeMult = 1.5,
	},
	VoidStorm = {
		cashMult = 1.0,
		speedMult = 1.0,
		rarityLuckMult = 2.0,
		mutationLuckMult = 1.5,
		sizeMult = 1.0,
	},
	BlackHole = {
		cashMult = 2.0,
		speedMult = 1.0,
		rarityLuckMult = 2.0,
		mutationLuckMult = 3.0,
		sizeMult = 1.0,
	},
}

local function cloneWeatherBuffConfig(src: WeatherBuffConfig): WeatherBuffConfig
	return {
		cashMult = src.cashMult,
		speedMult = src.speedMult,
		rarityLuckMult = src.rarityLuckMult,
		mutationLuckMult = src.mutationLuckMult,
		sizeMult = src.sizeMult,
	}
end

local weatherConfig: { [string]: WeatherBuffConfig } = {
	BloodMoon = cloneWeatherBuffConfig(DEFAULT_WEATHER_CONFIG.BloodMoon),
	Aurora = cloneWeatherBuffConfig(DEFAULT_WEATHER_CONFIG.Aurora),
	VoidStorm = cloneWeatherBuffConfig(DEFAULT_WEATHER_CONFIG.VoidStorm),
	BlackHole = cloneWeatherBuffConfig(DEFAULT_WEATHER_CONFIG.BlackHole),
}

local WEATHER_DEFS: { [string]: { title: string, shortLabel: string, icon: string, desc: string, color: Color3, hex: string } } = {
	Clear = {
		title = "CLEAR SKIES",
		shortLabel = "Clear",
		icon = "☀️",
		desc = "Normal sanctuary skies restored.",
		color = Color3.fromRGB(148, 210, 255),
		hex = "#94D2FF",
	},
	BloodMoon = {
		title = "BLOOD MOON RISING!",
		shortLabel = "BloodMoon",
		icon = "rbxassetid://118382571186181",
		desc = "Crimson twilight over all Biomes!",
		color = Color3.fromRGB(255, 62, 76),
		hex = "#FF3E4C",
	},
	Aurora = {
		title = "AURORA BOREALIS!",
		shortLabel = "Aurora",
		icon = "rbxassetid://106206601904448",
		desc = "Northern lights shimmer across the sky!",
		color = Color3.fromRGB(64, 245, 210),
		hex = "#40F5D2",
	},
	VoidStorm = {
		title = "THUNDERSTORM!",
		shortLabel = "Thunderstorm",
		icon = "rbxassetid://71816228096738",
		desc = "Heavy rain & lightning strikes across all Biomes!",
		color = Color3.fromRGB(168, 92, 255),
		hex = "#A85CFF",
	},
	BlackHole = {
		title = "BLACK HOLE SINGULARITY!",
		shortLabel = "Black Hole",
		icon = "rbxassetid://113077612567998",
		desc = "Gravity warps across all Biomes!",
		color = Color3.fromRGB(190, 96, 255),
		hex = "#BE60FF",
	},
}

local function isWeatherActiveNow(): boolean
	return activeWeather ~= "Clear" and (activeWeatherEndsAt == 0 or os.time() < activeWeatherEndsAt)
end

local function getActiveWeatherBuffConfig(): WeatherBuffConfig?
	if not isWeatherActiveNow() then
		return nil
	end
	return weatherConfig[activeWeather]
end

local function formatMultClean(v: number): string
	if v >= 10000 then
		return FormatUtil.Number(math.round(v))
	end
	if math.abs(v - math.round(v)) < 0.005 then
		return tostring(math.round(v))
	end
	local s = string.format("%.2f", v)
	s = string.gsub(s, "0+$", "")
	s = string.gsub(s, "%.$", "")
	return s
end

local function formatWeatherBuffSummary(wId: string): string
	local cfg = weatherConfig[wId]
	if not cfg then
		return "Normal sanctuary skies restored."
	end
	local parts: { string } = {}
	if cfg.cashMult > 1.001 then table.insert(parts, formatMultClean(cfg.cashMult) .. "x Cash") end
	if cfg.speedMult > 1.001 then table.insert(parts, formatMultClean(cfg.speedMult) .. "x Speed") end
	if cfg.rarityLuckMult > 1.001 then table.insert(parts, formatMultClean(cfg.rarityLuckMult) .. "x Luck") end
	if cfg.mutationLuckMult > 1.001 then table.insert(parts, formatMultClean(cfg.mutationLuckMult) .. "x Mut") end
	if cfg.sizeMult > 1.001 then table.insert(parts, formatMultClean(cfg.sizeMult) .. "x Size") end
	if #parts == 0 then
		return "Visual Atmosphere Only"
	end
	return table.concat(parts, " • ")
end

function AdminService.LogSecurityEvent(kind: "Security" | "Admin", actorName: string, detail: string)
	local entry: AuditLogEntry = {
		ts = os.time(),
		kind = kind,
		actor = string.sub(tostring(actorName or "System"), 1, 32),
		detail = string.sub(tostring(detail or ""), 1, 140),
	}
	table.insert(auditLogs, 1, entry)
	while #auditLogs > MAX_AUDIT_LOGS do
		table.remove(auditLogs)
	end
end

function AdminService.IsServerLockedFor(player: Player): (boolean, string?)
	if not serverLocked then
		return false, nil
	end
	local rec = verifyPlayerRole(player)
	if rec.rank >= 2 then
		return false, nil
	end
	return true, serverLockReason
end

local selfTools: { [number]: {
	godMode: boolean,
	instantPull: boolean,
	instantUnbox: boolean,
	superSpeed: boolean,
	invisible: boolean,
} } = {}

local commandCooldowns: { [string]: number } = {}

local crateRainCallback: (() -> ())? = nil
local worldSpawnerCallback: ((string, Types.AnimalRarity?, string?, Vector3?, Types.AnimalMutation?, number?) -> boolean)? = nil
local killCleanupCallback: ((Player, Vector3) -> ())? = nil
local waveResetCallback: (() -> ())? = nil

function AdminService.RegisterCrateRainCallback(fn: () -> ())
	crateRainCallback = fn
end

function AdminService.RegisterWorldSpawnerCallback(fn: (string, Types.AnimalRarity?, string?, Vector3?, Types.AnimalMutation?, number?) -> boolean)
	worldSpawnerCallback = fn
end

function AdminService.RegisterKillCleanupCallback(fn: (Player, Vector3) -> ())
	killCleanupCallback = fn
end

function AdminService.RegisterWaveResetCallback(fn: () -> ())
	waveResetCallback = fn
end

local function isFiniteNonNeg(n: any, maxLimit: number): number?
	if type(n) ~= "number" or n ~= n or n == math.huge or n == -math.huge then
		return nil
	end
	return math.clamp(n, 0, maxLimit)
end

local function verifyPlayerRole(player: Player): VerifiedRoleRecord
	local uid = player.UserId
	local uname = player.Name
	local lowerName = string.lower(uname)

	-- 1. Place Creator (when User-owned)
	if uid > 0 and game.CreatorType == Enum.CreatorType.User and uid == game.CreatorId then
		return { rank = 3, title = "Owner", isRoot = true, username = uname }
	end

	-- 2. Static Root Owners (Requires BOTH UserId and exact Username match)
	for _, entry in ipairs(AdminConfig.ROOT_OWNERS) do
		if entry.userId == uid and string.lower(entry.username) == lowerName then
			return { rank = 3, title = "Owner", isRoot = true, username = uname }
		end
	end

	-- 3. Static Admins (Requires BOTH UserId and exact Username match)
	for _, entry in ipairs(AdminConfig.STATIC_ADMINS) do
		if entry.userId == uid and string.lower(entry.username) == lowerName then
			return { rank = entry.rank, title = entry.title, isRoot = false, username = uname }
		end
	end

	-- 4. Runtime / DataStore Superadmin Grants (Requires BOTH UserId and exact Username match)
	local grant = DataService.GetAdminRoleGrant(uid, uname)
	if grant then
		return { rank = grant.rank, title = grant.title, isRoot = false, username = uname }
	end

	-- 5. Studio local test convenience (strictly isolated to Studio Creator / Player1, NOT live servers & NOT Player2 -2)
	if RunService:IsStudio() then
		if uid == -1 or uid == game.CreatorId or lowerName == "archenciel32" then
			return { rank = 3, title = "Owner", isRoot = true, username = uname }
		end
	end

	return { rank = 0, title = "", isRoot = false, username = uname }
end

local roleChangedCallbacks: { (Player, number) -> () } = {}

function AdminService.RegisterRoleChangedCallback(fn: (Player, number) -> ())
	table.insert(roleChangedCallbacks, fn)
end

local function refreshRoleCacheForPlayer(player: Player): VerifiedRoleRecord
	local rec = verifyPlayerRole(player)
	verifiedRoles[player.UserId] = rec
	player:SetAttribute("AdminRank", rec.rank)
	player:SetAttribute("AdminTitle", rec.title)
	for _, cb in ipairs(roleChangedCallbacks) do
		task.spawn(cb, player, rec.rank)
	end
	return rec
end

function AdminService.GetVerifiedRank(player: Player): number
	local cached = verifiedRoles[player.UserId]
	if cached and string.lower(cached.username) == string.lower(player.Name) then
		return cached.rank
	end
	return refreshRoleCacheForPlayer(player).rank
end

function AdminService.GetAdminRank(userId: number): number
	local p = Players:GetPlayerByUserId(userId)
	if p then
		return AdminService.GetVerifiedRank(p)
	end
	local cached = verifiedRoles[userId]
	return if cached then cached.rank else 0
end

local function stripAdminUI(player: Player)
	local pgui = player:FindFirstChildOfClass("PlayerGui")
	if pgui then
		local existing = pgui:FindFirstChild("AdminControlPanel")
		if existing then
			existing:Destroy()
		end
	end
end

local function provisionAdminUI(player: Player)
	if AdminService.GetVerifiedRank(player) < 2 then
		stripAdminUI(player)
		return
	end
	local pgui = player:WaitForChild("PlayerGui", 10)
	if not pgui or not player.Parent then
		return
	end
	if pgui:FindFirstChild("AdminControlPanel") then
		return
	end

	local adminUiFolder = script.Parent:FindFirstChild("AdminUI")
	local panelScriptTemplate = if adminUiFolder then adminUiFolder:FindFirstChild("AdminPanel") else nil
	if not panelScriptTemplate or not panelScriptTemplate:IsA("LocalScript") then
		warn("[AdminService] ServerScriptService.Services.AdminUI.AdminPanel LocalScript missing!")
		return
	end

	local screenGui = Instance.new("ScreenGui")
	screenGui.Name = "AdminControlPanel"
	screenGui.ResetOnSpawn = false
	screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	screenGui.DisplayOrder = 20

	local clonedScript = panelScriptTemplate:Clone()
	clonedScript.Parent = screenGui
	screenGui.Parent = pgui
end

local function applyInvisibilityToCharacter(player: Player, isInvisible: boolean)
	local char = player.Character
	if not char or not char.Parent then return end
	for _, d in ipairs(char:GetDescendants()) do
		if d:IsA("BasePart") and d.Name ~= "HumanoidRootPart" then
			if d:GetAttribute("_AdminOrigTrans") == nil then
				d:SetAttribute("_AdminOrigTrans", d.Transparency)
			end
			d.Transparency = if isInvisible then 1 else (tonumber(d:GetAttribute("_AdminOrigTrans")) or 0)
		elseif d:IsA("Decal") or d:IsA("Texture") then
			if d:GetAttribute("_AdminOrigTrans") == nil then
				d:SetAttribute("_AdminOrigTrans", d.Transparency)
			end
			d.Transparency = if isInvisible then 1 else (tonumber(d:GetAttribute("_AdminOrigTrans")) or 0)
		elseif d:IsA("BillboardGui") and d.Name == "AdminRoleTag" then
			d.Enabled = not isInvisible
		elseif d:IsA("ParticleEmitter") and d.Name == "OwnerTitleParticles" then
			d.Enabled = not isInvisible
		end
	end
	OwnerVfxCatalog.SetVisibility(char, not isInvisible)
end

local function resolvePlayerCosmetics(player: Player, isOwner: boolean): OwnerVfxCatalog.OwnerCosmeticsConfig?
	local cached = activePlayerCosmetics[player.UserId]
	if cached then
		return cached
	end
	local prof = DataService.GetProfile(player)
	if not prof then
		-- Profile still loading from DataStore: return fallback without poisoning activePlayerCosmetics cache!
		if isOwner then
			return OwnerVfxCatalog.DefaultConfig()
		end
		return nil
	end
	if type(prof.ownerCosmetics) == "table" then
		local clean = OwnerVfxCatalog.SanitizeConfig(prof.ownerCosmetics)
		activePlayerCosmetics[player.UserId] = clean
		return clean
	end
	if isOwner then
		local def = OwnerVfxCatalog.DefaultConfig()
		activePlayerCosmetics[player.UserId] = def
		return def
	end
	return nil
end

local function createVipShimmerGradient(parent: GuiObject): UIGradient
	local grad = Instance.new("UIGradient")
	grad.Name = "VipGoldShimmer"
	grad.Rotation = 18
	grad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0.0, Color3.fromRGB(255, 206, 48)),
		ColorSequenceKeypoint.new(0.32, Color3.fromRGB(255, 224, 78)),
		ColorSequenceKeypoint.new(0.50, Color3.fromRGB(255, 252, 218)),
		ColorSequenceKeypoint.new(0.68, Color3.fromRGB(255, 174, 24)),
		ColorSequenceKeypoint.new(1.0, Color3.fromRGB(255, 214, 62)),
	})
	grad.Parent = parent
	CollectionService:AddTag(grad, "VipGoldShimmer")
	return grad
end

local function createOwnerImperialGradient(parent: GuiObject): UIGradient
	local grad = Instance.new("UIGradient")
	grad.Name = "OwnerImperialShimmer"
	grad.Rotation = 16
	grad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0.00, Color3.fromRGB(255, 136, 24)),
		ColorSequenceKeypoint.new(0.24, Color3.fromRGB(255, 214, 62)),
		ColorSequenceKeypoint.new(0.46, Color3.fromRGB(255, 255, 232)),
		ColorSequenceKeypoint.new(0.54, Color3.fromRGB(255, 255, 232)),
		ColorSequenceKeypoint.new(0.76, Color3.fromRGB(255, 184, 38)),
		ColorSequenceKeypoint.new(1.00, Color3.fromRGB(255, 92, 54)),
	})
	grad.Parent = parent
	CollectionService:AddTag(grad, "OwnerImperialShimmer")
	return grad
end

local function findDisplayTitleDef(titleId: string?): any?
	if type(titleId) ~= "string" or titleId == "" then
		return nil
	end
	for _, def in ipairs(AdminConfig.DISPLAY_TITLES) do
		if def.id == titleId then
			return def
		end
	end
	return nil
end

local function createAnimatedTitleGradient(parent: GuiObject, colors: { Color3 }, isRainbow: boolean?): UIGradient
	local grad = Instance.new("UIGradient")
	grad.Name = if isRainbow then "TitleRainbowGrad" else "OwnerImperialShimmer"
	grad.Rotation = 16
	if #colors >= 5 then
		grad.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0.00, colors[1]),
			ColorSequenceKeypoint.new(0.24, colors[2]),
			ColorSequenceKeypoint.new(0.50, colors[3]),
			ColorSequenceKeypoint.new(0.76, colors[4]),
			ColorSequenceKeypoint.new(1.00, colors[5]),
		})
	elseif #colors >= 2 then
		grad.Color = ColorSequence.new(colors[1], colors[#colors])
	end
	grad.Parent = parent
	CollectionService:AddTag(grad, if isRainbow then "TitleRainbowGrad" else "OwnerImperialShimmer")
	return grad
end

function AdminService.ApplyCharacterTag(player: Player, character: Model?)
	local char = character or player.Character
	if not char or not char.Parent then return end

	local oldTag = char:FindFirstChild("AdminRoleTag", true)
	if oldTag then oldTag:Destroy() end
	local oldParticles = char:FindFirstChild("OwnerTitleParticles", true)
	if oldParticles then oldParticles:Destroy() end

	local prof = DataService.GetProfile(player)
	local isHidden = (prof ~= nil and (prof :: any).hideTitle == true) or (player:GetAttribute("HideOverheadTitle") == true)
	if isHidden then
		return
	end

	local rec = verifiedRoles[player.UserId] or refreshRoleCacheForPlayer(player)
	local isAdmin = rec.rank >= 2 and rec.title ~= ""
	local isOwner = rec.rank >= 3 or rec.title == "Owner"
	local ownsVip = PassManager.OwnsPass(player, "VIP")

	local customTitleId = if prof and type((prof :: any).customTitle) == "string" then (prof :: any).customTitle else nil
	local activeDef = findDisplayTitleDef(customTitleId)
	if not activeDef then
		if isOwner then
			activeDef = findDisplayTitleDef("Owner")
		elseif isAdmin then
			activeDef = findDisplayTitleDef("Admin")
		end
	end

	if not activeDef and not ownsVip then
		return
	end

	local head = (char:FindFirstChild("Head") or char:WaitForChild("Head", 3) or char:FindFirstChild("HumanoidRootPart")) :: BasePart?
	if not head or not head:IsA("BasePart") then return end

	local bb = Instance.new("BillboardGui")
	bb.Name = "AdminRoleTag"
	bb.MaxDistance = if activeDef and activeDef.useFlipbook then 125 else 95
	bb.AlwaysOnTop = false
	bb.LightInfluence = 0
	bb.Adornee = head
	bb.Parent = head

	if activeDef and activeDef.useFlipbook then
		-- Exclusive Imperial Owner Variations: 16-Frame Animated Flipbook Aura + Floating Crown + Animated Shimmer/Rainbow + 3D Sparks
		local ownerMeta = AdminConfig.TITLES.Owner
		bb.Size = UDim2.fromScale(7.4, 3.45)
		bb.StudsOffset = Vector3.new(0, 3.25, 0)
		bb.ClipsDescendants = false

		local auraImg = Instance.new("ImageLabel")
		auraImg.Name = "OwnerAuraFlipbook"
		auraImg.AnchorPoint = Vector2.new(0.5, 0.5)
		auraImg.Size = UDim2.fromScale(0.96, 0.62)
		auraImg.Position = UDim2.fromScale(0.5, 0.60)
		auraImg.BackgroundTransparency = 1
		auraImg.Image = ownerMeta.auraSpritesheet
		auraImg.ImageColor3 = activeDef.auraTint or Color3.new(1, 1, 1)
		auraImg.ImageRectSize = Vector2.new(256, 256)
		auraImg.ImageRectOffset = Vector2.new(0, 0)
		auraImg.ScaleType = Enum.ScaleType.Stretch
		auraImg.ZIndex = 1
		auraImg.Parent = bb
		auraImg:SetAttribute("FlipCols", 4)
		auraImg:SetAttribute("FlipRows", 4)
		auraImg:SetAttribute("FlipFrames", 16)
		auraImg:SetAttribute("FlipCell", 256)
		auraImg:SetAttribute("FlipFPS", 16)
		CollectionService:AddTag(auraImg, "OwnerFlipbook")

		local crownImg = Instance.new("ImageLabel")
		crownImg.Name = "OwnerCrownFlipbook"
		crownImg.AnchorPoint = Vector2.new(0.5, 0.5)
		crownImg.Size = UDim2.fromScale(0.36, 0.40)
		crownImg.Position = UDim2.fromScale(0.5, 0.22)
		crownImg.BackgroundTransparency = 1
		crownImg.Image = ownerMeta.crownSpritesheet
		crownImg.ImageColor3 = activeDef.crownTint or Color3.new(1, 1, 1)
		crownImg.ImageRectSize = Vector2.new(256, 256)
		crownImg.ImageRectOffset = Vector2.new(0, 0)
		crownImg.ScaleType = Enum.ScaleType.Fit
		crownImg.ZIndex = 6
		crownImg.Parent = bb
		local crownAR = Instance.new("UIAspectRatioConstraint")
		crownAR.AspectRatio = 1
		crownAR.Parent = crownImg
		crownImg:SetAttribute("FlipCols", 4)
		crownImg:SetAttribute("FlipRows", 4)
		crownImg:SetAttribute("FlipFrames", 16)
		crownImg:SetAttribute("FlipCell", 256)
		crownImg:SetAttribute("FlipFPS", 16)
		CollectionService:AddTag(crownImg, "OwnerFlipbook")

		local glowLbl = Instance.new("TextLabel")
		glowLbl.Name = "OwnerTitleGlow"
		glowLbl.AnchorPoint = Vector2.new(0.5, 0.5)
		glowLbl.Size = UDim2.fromScale(0.82, 0.30)
		glowLbl.Position = UDim2.fromScale(0.5, 0.55)
		glowLbl.BackgroundTransparency = 1
		glowLbl.Text = activeDef.displayText
		glowLbl.TextColor3 = activeDef.glowColor
		glowLbl.TextTransparency = 0.45
		glowLbl.Font = Enum.Font.FredokaOne
		glowLbl.TextScaled = true
		glowLbl.ZIndex = 3
		glowLbl.Parent = bb
		local glowSt = Instance.new("UIStroke")
		glowSt.Thickness = 3.2
		glowSt.Color = activeDef.glowColor
		glowSt.Transparency = 0.48
		glowSt.Parent = glowLbl
		CollectionService:AddTag(glowLbl, "OwnerTitlePulse")

		local lbl = Instance.new("TextLabel")
		lbl.Name = "RoleTitleLabel"
		lbl.AnchorPoint = Vector2.new(0.5, 0.5)
		lbl.Size = UDim2.fromScale(0.78, 0.28)
		lbl.Position = UDim2.fromScale(0.5, 0.55)
		lbl.BackgroundTransparency = 1
		lbl.Text = activeDef.displayText
		lbl.TextColor3 = Color3.new(1, 1, 1)
		lbl.Font = Enum.Font.FredokaOne
		lbl.TextScaled = true
		lbl.ZIndex = 5
		lbl.Parent = bb
		local st = Instance.new("UIStroke")
		st.Thickness = 2.4
		st.Color = activeDef.strokeColor
		st.Parent = lbl
		createAnimatedTitleGradient(lbl, activeDef.gradColors, activeDef.isRainbow == true)

		local bar = Instance.new("Frame")
		bar.Name = "OwnerAccentBar"
		bar.AnchorPoint = Vector2.new(0.5, 0.5)
		bar.Size = UDim2.fromScale(0.62, 0.032)
		bar.Position = UDim2.fromScale(0.5, 0.72)
		bar.BackgroundColor3 = Color3.new(1, 1, 1)
		bar.BorderSizePixel = 0
		bar.ZIndex = 5
		bar.Parent = bb
		Instance.new("UICorner", bar).CornerRadius = UDim.new(1, 0)
		local barGrad = createAnimatedTitleGradient(bar, activeDef.gradColors, activeDef.isRainbow == true)
		barGrad.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0.0, 1.0),
			NumberSequenceKeypoint.new(0.18, 0.0),
			NumberSequenceKeypoint.new(0.5, 0.0),
			NumberSequenceKeypoint.new(0.82, 0.0),
			NumberSequenceKeypoint.new(1.0, 1.0),
		})

		local sub = Instance.new("TextLabel")
		sub.Name = "OwnerSubTitleLabel"
		sub.AnchorPoint = Vector2.new(0.5, 0.5)
		sub.Size = UDim2.fromScale(0.82, 0.14)
		sub.Position = UDim2.fromScale(0.5, 0.84)
		sub.BackgroundTransparency = 1
		sub.Text = if ownsVip and activeDef.id == "Owner" then "CREATOR • VIP RANGER" else activeDef.subtitle
		sub.TextColor3 = Color3.fromRGB(255, 248, 228)
		sub.Font = Enum.Font.FredokaOne
		sub.TextScaled = true
		sub.ZIndex = 5
		sub.Parent = bb
		local subSt = Instance.new("UIStroke")
		subSt.Thickness = 1.6
		subSt.Color = activeDef.strokeColor
		subSt.Parent = sub
		createVipShimmerGradient(sub)

		local pCols = activeDef.particleColors
		local pEmit = Instance.new("ParticleEmitter")
		pEmit.Name = "OwnerTitleParticles"
		pEmit.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		pEmit.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0.0, pCols[1]),
			ColorSequenceKeypoint.new(0.5, pCols[2]),
			ColorSequenceKeypoint.new(1.0, pCols[3]),
		})
		pEmit.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0.0, 0.05),
			NumberSequenceKeypoint.new(0.28, 0.24),
			NumberSequenceKeypoint.new(1.0, 0.0),
		})
		pEmit.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0.0, 0.1),
			NumberSequenceKeypoint.new(0.75, 0.25),
			NumberSequenceKeypoint.new(1.0, 1.0),
		})
		pEmit.LightEmission = 1
		pEmit.LightInfluence = 0
		pEmit.Rate = 7
		pEmit.Lifetime = NumberRange.new(0.9, 1.45)
		pEmit.Speed = NumberRange.new(1.2, 2.4)
		pEmit.SpreadAngle = Vector2.new(50, 50)
		pEmit.EmissionDirection = Enum.NormalId.Top
		pEmit.RotSpeed = NumberRange.new(-90, 90)
		pEmit.Parent = head
	elseif activeDef then
		-- Prestige Animated Community/Staff Titles: Admin, Alpha Tester, Streamer (with pulsing LIVE dot), Content Creator
		bb.Size = UDim2.fromScale(6.4, 2.15)
		bb.StudsOffset = Vector3.new(0, 2.85, 0)
		bb.ClipsDescendants = false

		local glowLbl = Instance.new("TextLabel")
		glowLbl.Name = "OwnerTitleGlow"
		glowLbl.AnchorPoint = Vector2.new(0.5, 0.5)
		glowLbl.Size = UDim2.fromScale(0.92, 0.46)
		glowLbl.Position = UDim2.fromScale(0.5, 0.36)
		glowLbl.BackgroundTransparency = 1
		glowLbl.Text = activeDef.displayText
		glowLbl.TextColor3 = activeDef.glowColor
		glowLbl.TextTransparency = 0.46
		glowLbl.Font = Enum.Font.FredokaOne
		glowLbl.TextScaled = true
		glowLbl.ZIndex = 2
		glowLbl.Parent = bb
		local glowSt = Instance.new("UIStroke")
		glowSt.Thickness = 2.8
		glowSt.Color = activeDef.glowColor
		glowSt.Transparency = 0.48
		glowSt.Parent = glowLbl
		CollectionService:AddTag(glowLbl, "OwnerTitlePulse")

		local lbl = Instance.new("TextLabel")
		lbl.Name = "RoleTitleLabel"
		lbl.AnchorPoint = Vector2.new(0.5, 0.5)
		lbl.Size = UDim2.fromScale(0.88, 0.44)
		lbl.Position = UDim2.fromScale(0.5, 0.36)
		lbl.BackgroundTransparency = 1
		lbl.Text = activeDef.displayText
		lbl.TextColor3 = Color3.new(1, 1, 1)
		lbl.Font = Enum.Font.FredokaOne
		lbl.TextScaled = true
		lbl.ZIndex = 5
		lbl.Parent = bb
		local st = Instance.new("UIStroke")
		st.Thickness = 2.4
		st.Color = activeDef.strokeColor
		st.Parent = lbl
		createAnimatedTitleGradient(lbl, activeDef.gradColors, activeDef.isRainbow == true)

		if activeDef.isLive == true then
			local livePill = Instance.new("Frame")
			livePill.Name = "LiveBadge"
			livePill.AnchorPoint = Vector2.new(0.5, 0.5)
			livePill.Position = UDim2.fromScale(0.5, 0.08)
			livePill.Size = UDim2.fromScale(0.28, 0.19)
			livePill.BackgroundColor3 = Color3.fromRGB(235, 32, 48)
			livePill.BorderSizePixel = 0
			livePill.ZIndex = 6
			livePill.Parent = bb
			Instance.new("UICorner", livePill).CornerRadius = UDim.new(1, 0)
			CollectionService:AddTag(livePill, "TitleLiveBlink")
			local liveTxt = Instance.new("TextLabel")
			liveTxt.Size = UDim2.fromScale(1, 1)
			liveTxt.BackgroundTransparency = 1
			liveTxt.Text = "● LIVE"
			liveTxt.TextColor3 = Color3.new(1, 1, 1)
			liveTxt.Font = Enum.Font.GothamBlack
			liveTxt.TextScaled = true
			liveTxt.ZIndex = 7
			liveTxt.Parent = livePill
		end

		local bar = Instance.new("Frame")
		bar.Name = "TitleAccentBar"
		bar.AnchorPoint = Vector2.new(0.5, 0.5)
		bar.Size = UDim2.fromScale(0.64, 0.048)
		bar.Position = UDim2.fromScale(0.5, 0.64)
		bar.BackgroundColor3 = Color3.new(1, 1, 1)
		bar.BorderSizePixel = 0
		bar.ZIndex = 5
		bar.Parent = bb
		Instance.new("UICorner", bar).CornerRadius = UDim.new(1, 0)
		local barGrad = createAnimatedTitleGradient(bar, activeDef.gradColors, activeDef.isRainbow == true)
		barGrad.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0.0, 1.0),
			NumberSequenceKeypoint.new(0.18, 0.0),
			NumberSequenceKeypoint.new(0.5, 0.0),
			NumberSequenceKeypoint.new(0.82, 0.0),
			NumberSequenceKeypoint.new(1.0, 1.0),
		})

		local sub = Instance.new("TextLabel")
		sub.Name = "TitleSubLabel"
		sub.AnchorPoint = Vector2.new(0.5, 0.5)
		sub.Size = UDim2.fromScale(0.84, 0.22)
		sub.Position = UDim2.fromScale(0.5, 0.83)
		sub.BackgroundTransparency = 1
		sub.Text = if ownsVip then (activeDef.subtitle .. " • VIP") else activeDef.subtitle
		sub.TextColor3 = Color3.fromRGB(245, 248, 255)
		sub.Font = Enum.Font.FredokaOne
		sub.TextScaled = true
		sub.ZIndex = 5
		sub.Parent = bb
		local subSt = Instance.new("UIStroke")
		subSt.Thickness = 1.6
		subSt.Color = activeDef.strokeColor
		subSt.Parent = sub
		createVipShimmerGradient(sub)

		local pCols = activeDef.particleColors
		local pEmit = Instance.new("ParticleEmitter")
		pEmit.Name = "OwnerTitleParticles"
		pEmit.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		pEmit.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0.0, pCols[1]),
			ColorSequenceKeypoint.new(0.5, pCols[2]),
			ColorSequenceKeypoint.new(1.0, pCols[3]),
		})
		pEmit.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0.0, 0.04),
			NumberSequenceKeypoint.new(0.3, 0.18),
			NumberSequenceKeypoint.new(1.0, 0.0),
		})
		pEmit.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0.0, 0.15),
			NumberSequenceKeypoint.new(0.75, 0.3),
			NumberSequenceKeypoint.new(1.0, 1.0),
		})
		pEmit.LightEmission = 1
		pEmit.LightInfluence = 0
		pEmit.Rate = 5
		pEmit.Lifetime = NumberRange.new(0.8, 1.3)
		pEmit.Speed = NumberRange.new(1.0, 2.0)
		pEmit.SpreadAngle = Vector2.new(45, 45)
		pEmit.EmissionDirection = Enum.NormalId.Top
		pEmit.RotSpeed = NumberRange.new(-80, 80)
		pEmit.Parent = head
	else
		-- Dedicated Prestige Golden Shimmer Title for VIP Members (world-stud scaled)
		bb.Size = UDim2.fromScale(5.8, 1.45)
		bb.StudsOffset = Vector3.new(0, 2.7, 0)
		bb.ClipsDescendants = false

		local lbl = Instance.new("TextLabel")
		lbl.Name = "RoleTitleLabel"
		lbl.Size = UDim2.fromScale(1, 0.72)
		lbl.Position = UDim2.fromScale(0, 0)
		lbl.BackgroundTransparency = 1
		lbl.Text = "👑 VIP RANGER"
		lbl.TextColor3 = Color3.fromRGB(255, 255, 255)
		lbl.Font = Enum.Font.FredokaOne
		lbl.TextScaled = true
		lbl.Parent = bb

		local st = Instance.new("UIStroke")
		st.Thickness = 2.2
		st.Color = Color3.fromRGB(66, 26, 4)
		st.Parent = lbl

		createVipShimmerGradient(lbl)

		-- Tapered glowing golden accent bar under the VIP title
		local bar = Instance.new("Frame")
		bar.Name = "VipAccentBar"
		bar.AnchorPoint = Vector2.new(0.5, 0)
		bar.Size = UDim2.fromScale(0.72, 0.09)
		bar.Position = UDim2.fromScale(0.5, 0.78)
		bar.BackgroundColor3 = Color3.fromRGB(255, 224, 86)
		bar.BorderSizePixel = 0
		bar.Parent = bb

		local barCorner = Instance.new("UICorner")
		barCorner.CornerRadius = UDim.new(1, 0)
		barCorner.Parent = bar

		local barGrad = Instance.new("UIGradient")
		barGrad.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0.0, 1.0),
			NumberSequenceKeypoint.new(0.22, 0.05),
			NumberSequenceKeypoint.new(0.5, 0.0),
			NumberSequenceKeypoint.new(0.78, 0.05),
			NumberSequenceKeypoint.new(1.0, 1.0),
		})
		barGrad.Parent = bar
	end

	local tools = selfTools[player.UserId]
	local isInv = (tools ~= nil and tools.invisible == true)
	-- Only apply character aura VFX once the player's DataStore profile has loaded so we never flash DefaultConfig over saved cosmetics
	if DataService.GetProfile(player) ~= nil then
		local cosCfg = resolvePlayerCosmetics(player, isOwner)
		if cosCfg then
			OwnerVfxCatalog.ApplyToCharacter(char, cosCfg, isInv)
		else
			OwnerVfxCatalog.ClearFromCharacter(char)
		end
	end
	if isInv then
		applyInvisibilityToCharacter(player, true)
	end
end

function AdminService.IsEventActive(eventId: string): boolean
	local exp = activeEvents[eventId]
	if exp and os.time() < exp then
		return true
	end
	activeEvents[eventId] = nil
	activeEventDurations[eventId] = nil
	return false
end

local function syncEventWorldAttributes()
	Workspace:SetAttribute("InstantUnboxParty", AdminService.IsEventActive("InstantUnboxParty"))
	Workspace:SetAttribute("TitanicZooActive", AdminService.IsEventActive("TitanicZoo"))
	Workspace:SetAttribute("WorldWeather", activeWeather)
	Workspace:SetAttribute("WorldWeatherEndsAt", activeWeatherEndsAt)
	Workspace:SetAttribute("WorldWeatherBuffSummary", if activeWeather ~= "Clear" then formatWeatherBuffSummary(activeWeather) else "")
	Workspace:SetAttribute("ActiveEventId", if activeWeather ~= "Clear" then activeWeather else "None")
	Workspace:SetAttribute("PreviousEventId", previousWeather)
	Workspace:SetAttribute("EventStartTime", activeEventStartTime)
	Workspace:SetAttribute("EventEndTime", activeEventEndTime)
	Workspace:SetAttribute("CurrentEventPhase", currentEventPhase)
	Workspace:SetAttribute("EventPhaseSeq", eventPhaseSeq)
	local okJson, cfgJson = pcall(function()
		return if activeWeather ~= "Clear" and weatherConfig[activeWeather] then HttpService:JSONEncode(weatherConfig[activeWeather]) else "{}"
	end)
	Workspace:SetAttribute("EventConfiguration", if okJson then cfgJson else "{}")
end

function AdminService.SyncWorldEventToClient(targetPlayer: Player?, isLateJoin: boolean?)
	local payload = {
		eventId = if activeWeather ~= "Clear" then activeWeather else "None",
		prevEventId = previousWeather,
		phase = currentEventPhase,
		startTime = activeEventStartTime,
		endsAt = activeEventEndTime,
		buffSummary = if activeWeather ~= "Clear" then formatWeatherBuffSummary(activeWeather) else "",
		config = if activeWeather ~= "Clear" then weatherConfig[activeWeather] else nil,
		phaseSeq = eventPhaseSeq,
		isLateJoin = (isLateJoin == true),
	}
	if targetPlayer then
		Remotes.Get("WorldEventSync"):FireClient(targetPlayer, payload)
	else
		Remotes.Get("WorldEventSync"):FireAllClients(payload)
	end
end

local function advanceWeatherLifecycle(nextWeatherId: string, dur: number)
	weatherLifecycleGen += 1
	local myGen = weatherLifecycleGen
	local srvNow = Workspace:GetServerTimeNow()

	if nextWeatherId ~= "Clear" then
		if activeWeather ~= "Clear" and activeWeather ~= nextWeatherId then
			previousWeather = activeWeather
		end
		activeWeather = nextWeatherId :: any
		activeWeatherDuration = if dur <= 0 then 0 else dur
		activeWeatherEndsAt = if dur <= 0 then 0 else (os.time() + dur)
		activeEventStartTime = srvNow
		activeEventEndTime = if dur <= 0 then 0 else (srvNow + dur)
		currentEventPhase = "Anticipation"
		eventPhaseSeq += 1
		syncEventWorldAttributes()
		AdminService.SyncWorldEventToClient(nil, false)

		task.spawn(function()
			task.wait(0.65)
			if weatherLifecycleGen ~= myGen or activeWeather ~= nextWeatherId then
				return
			end
			currentEventPhase = "IntroCinematic"
			eventPhaseSeq += 1
			syncEventWorldAttributes()
			AdminService.SyncWorldEventToClient(nil, false)

			task.wait(5.85)
			if weatherLifecycleGen ~= myGen or activeWeather ~= nextWeatherId then
				return
			end
			currentEventPhase = "Active"
			eventPhaseSeq += 1
			syncEventWorldAttributes()
			AdminService.SyncWorldEventToClient(nil, false)
		end)
	else
		if activeWeather ~= "Clear" then
			previousWeather = activeWeather
			activeWeather = "Clear"
			activeWeatherDuration = 0
			activeWeatherEndsAt = 0
			activeEventStartTime = 0
			activeEventEndTime = 0
			currentEventPhase = "Ending"
			eventPhaseSeq += 1
			syncEventWorldAttributes()
			AdminService.SyncWorldEventToClient(nil, false)

			task.spawn(function()
				task.wait(1.80)
				if weatherLifecycleGen ~= myGen then
					return
				end
				currentEventPhase = "EnvironmentRestoration"
				eventPhaseSeq += 1
				syncEventWorldAttributes()
				AdminService.SyncWorldEventToClient(nil, false)

				task.wait(1.55)
				if weatherLifecycleGen ~= myGen then
					return
				end
				currentEventPhase = "Inactive"
				previousWeather = "None"
				eventPhaseSeq += 1
				syncEventWorldAttributes()
				AdminService.SyncWorldEventToClient(nil, false)
			end)
		else
			activeWeather = "Clear"
			activeWeatherDuration = 0
			activeWeatherEndsAt = 0
			activeEventStartTime = 0
			activeEventEndTime = 0
			currentEventPhase = "Inactive"
			previousWeather = "None"
			eventPhaseSeq += 1
			syncEventWorldAttributes()
			AdminService.SyncWorldEventToClient(nil, false)
		end
	end
end

local function refreshAllPlayersEconomy()
	for _, p in ipairs(Players:GetPlayers()) do
		PlotService.RefreshPlotBoardVisuals(p)
		DataService.SyncProfile(p)
	end
end

function AdminService.GetCashMultiplier(): number
	local mult = liveTuners.cashMult
	if AdminService.IsEventActive("DoubleCash") then mult *= 2.0 end
	if AdminService.IsEventActive("GoldenFever") then mult *= 25.0 end
	if AdminService.IsEventActive("PoacherStampede") then mult *= 5.0 end
	local wCfg = getActiveWeatherBuffConfig()
	if wCfg and wCfg.cashMult > 1.001 then mult *= wCfg.cashMult end
	return mult
end

function AdminService.GetSpeedMultiplier(): number
	local mult = liveTuners.speedMult
	if AdminService.IsEventActive("DoubleSpeed") then mult *= 2.0 end
	if AdminService.IsEventActive("GoldenFever") then mult *= 25.0 end
	local wCfg = getActiveWeatherBuffConfig()
	if wCfg and wCfg.speedMult > 1.001 then mult *= wCfg.speedMult end
	return mult
end

function AdminService.GetRarityLuckMultiplier(): number
	local mult = liveTuners.rarityLuckMult
	if AdminService.IsEventActive("SuperLuck5x") then mult *= 5.0 end
	if AdminService.IsEventActive("CrateRain") then mult *= 2.0 end
	local wCfg = getActiveWeatherBuffConfig()
	if wCfg and wCfg.rarityLuckMult > 1.001 then mult *= wCfg.rarityLuckMult end
	return mult
end

function AdminService.GetMutationLuckMultiplier(): number
	local eventMult = if AdminService.IsEventActive("MutationParty100x") then 100.0 else 1.0
	local wCfg = getActiveWeatherBuffConfig()
	local weatherMult = if wCfg and wCfg.mutationLuckMult > 1.001 then wCfg.mutationLuckMult else 1.0
	return liveTuners.mutationLuckMult * eventMult * weatherMult
end

function AdminService.GetRarityWeightOverrides(): { [string]: number }?
	return if next(rarityWeightOverrides) ~= nil then rarityWeightOverrides else nil
end

function AdminService.GetMutationWeightOverrides(): { [string]: number }?
	return if next(mutationWeightOverrides) ~= nil then mutationWeightOverrides else nil
end

function AdminService.GetForcedWildMutation(): string?
	return if forcedWildMutation ~= "Random" then forcedWildMutation else nil
end

function AdminService.GetSizeBracketOverrides(): { [string]: number }?
	return if next(sizeBracketOverrides) ~= nil then sizeBracketOverrides else nil
end

function AdminService.GetGiantSizeMultiplier(): number
	local base = 1.0
	if AdminService.IsEventActive("MutationParty100x") then
		base = 12.0
	elseif AdminService.IsEventActive("TitanicZoo") then
		base = 2.5
	end
	local wCfg = getActiveWeatherBuffConfig()
	if wCfg and wCfg.sizeMult > 1.001 then
		base *= wCfg.sizeMult
	end
	return base
end

function AdminService.GetResistanceMultiplier(): number
	if AdminService.IsEventActive("ZeroResistance") then
		return 0.0001
	end
	return liveTuners.resistanceMult
end

function AdminService.GetPoacherSpeedMultiplier(): number
	local mult = liveTuners.poacherSpeedMult
	if AdminService.IsEventActive("PoacherStampede") then mult *= 2.5 end
	return mult
end

function AdminService.ArePoachersDisabled(): boolean
	return poachersDisabled
end

function AdminService.GetMaxCrateSize(): number
	return maxCrateSize
end

function AdminService.GetMaxFuseSize(): number
	return maxFuseSize
end

function AdminService.HasGodMode(player: Player): boolean
	local t = selfTools[player.UserId]
	return t ~= nil and t.godMode and AdminService.GetVerifiedRank(player) >= 2
end

function AdminService.HasInstantPull(player: Player): boolean
	local t = selfTools[player.UserId]
	return (t ~= nil and t.instantPull and AdminService.GetVerifiedRank(player) >= 2) or AdminService.IsEventActive("ZeroResistance")
end

function AdminService.HasInstantUnbox(player: Player): boolean
	local t = selfTools[player.UserId]
	return (t ~= nil and t.instantUnbox and AdminService.GetVerifiedRank(player) >= 2) or AdminService.IsEventActive("InstantUnboxParty")
end

local function buildEventsCatalog(): { { id: string, order: number, icon: string, shortLabel: string, title: string, description: string, durationSeconds: number, color: Color3 } }
	local out = {}
	for id, def in pairs(AdminConfig.ADMIN_ABUSE_EVENTS) do
		table.insert(out, {
			id = id,
			order = def.order or 99,
			icon = def.icon or "rbxassetid://131873598241809",
			shortLabel = def.shortLabel or def.title,
			title = def.title,
			description = def.description or "",
			durationSeconds = def.durationSeconds or 120,
			color = def.color,
		})
	end
	table.sort(out, function(a, b)
		if a.order ~= b.order then
			return a.order < b.order
		end
		return a.id < b.id
	end)
	return out
end

function AdminService.BroadcastActiveBuffs(targetPlayer: Player?)
	local unixNow = os.time()
	local serverNow = math.floor(Workspace:GetServerTimeNow())
	local buffs = {}

	for eventId, exp in pairs(activeEvents) do
		local rem = exp - unixNow
		if rem > 0 then
			local def = (AdminConfig.ADMIN_ABUSE_EVENTS :: any)[eventId]
			if def then
				local c: Color3 = def.color or Color3.fromRGB(255, 214, 72)
				table.insert(buffs, {
					id = eventId,
					icon = def.icon or "rbxassetid://131873598241809",
					shortLabel = def.shortLabel or def.title,
					detail = def.description or def.title,
					color = { math.round(c.R * 255), math.round(c.G * 255), math.round(c.B * 255) },
					endsAt = serverNow + rem,
					duration = activeEventDurations[eventId] or def.durationSeconds,
					order = def.order or 50,
				})
			end
		else
			activeEvents[eventId] = nil
			activeEventDurations[eventId] = nil
		end
	end

	if isWeatherActiveNow() then
		local wDef = WEATHER_DEFS[activeWeather]
		if wDef then
			local rem = if activeWeatherEndsAt > 0 then math.max(1, activeWeatherEndsAt - unixNow) else 0
			local c = wDef.color
			local summary = formatWeatherBuffSummary(activeWeather)
			table.insert(buffs, {
				id = "Weather_" .. activeWeather,
				icon = wDef.icon,
				shortLabel = wDef.shortLabel,
				detail = string.format("%s — %s", wDef.title, summary),
				color = { math.round(c.R * 255), math.round(c.G * 255), math.round(c.B * 255) },
				endsAt = if rem > 0 then (serverNow + rem) else nil,
				duration = if rem > 0 then math.max(activeWeatherDuration, rem) else 0,
				order = 15,
			})
		end
	end

	local serverLuckRem = PassManager.GetServerLuckRemainingSeconds()
	if serverLuckRem > 0 then
		table.insert(buffs, {
			id = "ServerLuckBoost10x",
			icon = "rbxassetid://79797501520977",
			shortLabel = "10x Mut Luck",
			detail = "10x Server Mutation Luck Boost!",
			color = { 224, 92, 255 },
			endsAt = serverNow + serverLuckRem,
			duration = 900,
			order = 100,
		})
	end

	local function pushLiveTuner(key: string, val: number, icon: string, label: string, detail: string, rgb: { number }, order: number)
		if math.abs(val - 1.0) > 0.001 then
			table.insert(buffs, {
				id = "Live_" .. key,
				icon = icon,
				shortLabel = label,
				detail = detail,
				color = rgb,
				endsAt = nil,
				duration = 0,
				order = order,
			})
		end
	end

	pushLiveTuner("cashMult", liveTuners.cashMult, "rbxassetid://107554748670077", formatMultClean(liveTuners.cashMult) .. "x Cash", string.format("Live Admin Cash Multiplier (%sx)", formatMultClean(liveTuners.cashMult)), { 45, 212, 191 }, 201)
	pushLiveTuner("speedMult", liveTuners.speedMult, "rbxassetid://128497466170204", formatMultClean(liveTuners.speedMult) .. "x Speed", string.format("Live Admin Speed Multiplier (%sx)", formatMultClean(liveTuners.speedMult)), { 56, 189, 248 }, 202)
	pushLiveTuner("rarityLuckMult", liveTuners.rarityLuckMult, "rbxassetid://79797501520977", formatMultClean(liveTuners.rarityLuckMult) .. "x Crate Luck", string.format("Live Crate Rarity Luck (%sx)", formatMultClean(liveTuners.rarityLuckMult)), { 250, 204, 21 }, 203)
	pushLiveTuner("mutationLuckMult", liveTuners.mutationLuckMult, "rbxassetid://105582749718875", formatMultClean(liveTuners.mutationLuckMult) .. "x Mut Luck", string.format("Live Mutation Luck (%sx)", formatMultClean(liveTuners.mutationLuckMult)), { 192, 132, 252 }, 204)
	pushLiveTuner("resistanceMult", liveTuners.resistanceMult, "rbxassetid://88653368604507", formatMultClean(liveTuners.resistanceMult) .. "x Res", string.format("Live Crate Resistance Multiplier (%sx)", formatMultClean(liveTuners.resistanceMult)), { 94, 234, 212 }, 205)
	pushLiveTuner("poacherSpeedMult", liveTuners.poacherSpeedMult, "rbxassetid://128245499878256", formatMultClean(liveTuners.poacherSpeedMult) .. "x Poacher", string.format("Live Poacher Speed Multiplier (%sx)", formatMultClean(liveTuners.poacherSpeedMult)), { 248, 113, 113 }, 206)

	table.sort(buffs, function(a, b)
		if a.order ~= b.order then
			return a.order < b.order
		end
		return a.id < b.id
	end)

	local payload = {
		serverNow = serverNow,
		buffs = buffs,
	}
	if targetPlayer then
		Remotes.Get("ActiveEventsSync"):FireClient(targetPlayer, payload)
	else
		Remotes.Get("ActiveEventsSync"):FireAllClients(payload)
	end
end

function AdminService.SyncAdminState(targetPlayer: Player?)
	local now = os.time()
	local eventsSnapshot: { [string]: number } = {}
	for id, exp in pairs(activeEvents) do
		if exp > now then
			eventsSnapshot[id] = exp - now
		end
	end
	local playerList = {}
	local playerListOwner = {}
	for _, p in ipairs(Players:GetPlayers()) do
		local rec = verifiedRoles[p.UserId] or refreshRoleCacheForPlayer(p)
		local prof = DataService.GetProfile(p)
		local liveIncome = 0
		local maxPetSz = 0
		local petCount = 0
		if prof and type(prof.inventoryAnimals) == "table" then
			local roamingSet: { [string]: boolean } = {}
			if type(prof.roamingAnimalUids) == "table" then
				for _, rUid in ipairs(prof.roamingAnimalUids) do
					roamingSet[rUid] = true
				end
			end
			for uid, a in pairs(prof.inventoryAnimals) do
				petCount += 1
				local sz = tonumber(a.sizeRatio) or 1
				if sz > maxPetSz then
					maxPetSz = sz
				end
				if roamingSet[uid] then
					liveIncome += AnimalConfig.ComputeIncomePerSec(a)
				end
			end
		end
		local snapRec = profileSnapshots[p.UserId]
		table.insert(playerList, {
			userId = p.UserId,
			name = p.Name,
			displayName = p.DisplayName,
			rank = rec.rank,
			title = rec.title,
			isRoot = rec.isRoot,
			treadmillLevel = if prof then math.clamp(math.floor(tonumber(prof.treadmillLevel) or 1), 1, GameConfig.TREADMILL.MAX_LEVEL) else 1,
			penUpgradeLevel = if prof then math.max(1, math.floor(tonumber(prof.penUpgradeLevel) or 1)) else 1,
			penCapacity = if prof then math.max(GameConfig.PEN.STARTING_CAPACITY, math.floor(tonumber(prof.penCapacity) or GameConfig.PEN.STARTING_CAPACITY)) else GameConfig.PEN.STARTING_CAPACITY,
			roamingCount = if prof and type(prof.roamingAnimalUids) == "table" then #prof.roamingAnimalUids else 0,
			coins = if prof then (tonumber(prof.coins) or 0) else 0,
			speedStat = if prof then (tonumber(prof.speedStat) or 0) else 0,
			incomePerSec = liveIncome,
			maxPetSize = maxPetSz,
			petCount = petCount,
			cratesOpened = tonumber(p:GetAttribute("CratesOpened")) or 0,
			hasSnapshot = snapRec ~= nil,
			snapshotSavedAt = if snapRec then snapRec.savedAt else 0,
		})
		table.insert(playerListOwner, {
			userId = p.UserId,
			name = p.Name,
			displayName = p.DisplayName,
			rank = rec.rank,
			title = rec.title,
			isRoot = rec.isRoot,
			passes = PassManager.GetPlayerPassStates(p),
			treadmillLevel = if prof then math.clamp(math.floor(tonumber(prof.treadmillLevel) or 1), 1, GameConfig.TREADMILL.MAX_LEVEL) else 1,
			penUpgradeLevel = if prof then math.max(1, math.floor(tonumber(prof.penUpgradeLevel) or 1)) else 1,
			penCapacity = if prof then math.max(GameConfig.PEN.STARTING_CAPACITY, math.floor(tonumber(prof.penCapacity) or GameConfig.PEN.STARTING_CAPACITY)) else GameConfig.PEN.STARTING_CAPACITY,
			roamingCount = if prof and type(prof.roamingAnimalUids) == "table" then #prof.roamingAnimalUids else 0,
			coins = if prof then (tonumber(prof.coins) or 0) else 0,
			speedStat = if prof then (tonumber(prof.speedStat) or 0) else 0,
			incomePerSec = liveIncome,
			maxPetSize = maxPetSz,
			petCount = petCount,
			cratesOpened = tonumber(p:GetAttribute("CratesOpened")) or 0,
			hasSnapshot = snapRec ~= nil,
			snapshotSavedAt = if snapRec then snapRec.savedAt else 0,
			customTitle = if prof and type((prof :: any).customTitle) == "string" then (prof :: any).customTitle else "",
			hideTitle = if prof then ((prof :: any).hideTitle == true) else false,
			speedLadderTier = if prof then math.clamp(math.floor(tonumber(prof.speedLadderTier) or 0), 0, #MonetizationConfig.SPEED_LADDER) else 0,
			ownedLassos = if prof and type(prof.ownedLassos) == "table" then prof.ownedLassos else {},
			ownedTrails = if prof and type(prof.ownedTrails) == "table" then prof.ownedTrails else {},
			ownedVehicles = if prof and type(prof.ownedVehicles) == "table" then prof.ownedVehicles else {},
			cosmetics = resolvePlayerCosmetics(p, rec.rank >= 3 or rec.title == "Owner") or {
				auraId = "None",
				eyeId = "None",
				colorMode = "Default",
				primaryHex = "#FFD54F",
				secondaryHex = "#FF6B35",
				intensity = 1.0,
			},
		})
	end
	local eventsCatalog = buildEventsCatalog()
	local ownerPromoCodes = PromoCodeService.GetAllCodesForOwner()
	local titleCatalogList = {}
	for _, tDef in ipairs(AdminConfig.DISPLAY_TITLES) do
		table.insert(titleCatalogList, {
			id = tDef.id,
			name = tDef.name,
			category = tDef.category,
			displayText = tDef.displayText,
			glowColor = tDef.glowColor,
		})
	end
	local ownerCosmeticsCatalog = {
		auras = OwnerVfxCatalog.AURA_PRESETS,
		eyes = OwnerVfxCatalog.EYE_PRESETS,
		colorPresets = OwnerVfxCatalog.COLOR_PRESETS,
		displayTitles = titleCatalogList,
	}

	local function sendTo(p: Player)
		local rec = verifiedRoles[p.UserId] or refreshRoleCacheForPlayer(p)
		if rec.rank < 2 then
			Remotes.Get("AdminStateSync"):FireClient(p, {
				rank = 0,
				title = "",
				isRoot = false,
			})
			return
		end
		Remotes.Get("AdminStateSync"):FireClient(p, {
			rank = rec.rank,
			title = rec.title,
			isRoot = rec.isRoot,
			activeEvents = eventsSnapshot,
			eventsCatalog = eventsCatalog,
			liveTuners = liveTuners,
			poachersDisabled = poachersDisabled,
			rarityWeightOverrides = rarityWeightOverrides,
			mutationWeightOverrides = mutationWeightOverrides,
			sizeBracketOverrides = sizeBracketOverrides,
			semiRngPity = semiRngPity,
			maxCrateSize = maxCrateSize,
			maxFuseSize = maxFuseSize,
			defaultMaxCrateSize = DEFAULT_MAX_CRATE_SIZE,
			defaultMaxFuseSize = DEFAULT_MAX_FUSE_SIZE,
			forcedWildMutation = forcedWildMutation,
			selfTools = selfTools[p.UserId] or { godMode = false, instantPull = false, instantUnbox = false, superSpeed = false, invisible = false },
			players = if rec.rank >= 3 then playerListOwner else playerList,
			promoCodes = if rec.rank >= 3 then ownerPromoCodes else nil,
			cosmeticsCatalog = if rec.rank >= 3 then ownerCosmeticsCatalog else nil,
			serverLocked = if rec.rank >= 3 then serverLocked else nil,
			serverLockReason = if rec.rank >= 3 then serverLockReason else nil,
			activeWeather = activeWeather,
			activeWeatherRemaining = if activeWeather ~= "Clear" and activeWeatherEndsAt > now then (activeWeatherEndsAt - now) else 0,
			weatherConfig = if rec.rank >= 3 then weatherConfig else nil,
			defaultWeatherConfig = if rec.rank >= 3 then DEFAULT_WEATHER_CONFIG else nil,
			auditLogs = if rec.rank >= 3 then auditLogs else nil,
		})
	end

	if targetPlayer then
		sendTo(targetPlayer)
	else
		for _, p in ipairs(Players:GetPlayers()) do
			if AdminService.GetVerifiedRank(p) >= 2 then
				sendTo(p)
			end
		end
	end
end

local function findTargetPlayer(payload: any): Player?
	if type(payload.targetUserId) == "number" then
		return Players:GetPlayerByUserId(payload.targetUserId)
	end
	return nil
end

local function canModerateTarget(caller: Player, callerRank: number, target: Player): (boolean, string?)
	local targetRec = verifiedRoles[target.UserId] or refreshRoleCacheForPlayer(target)
	if target == caller then
		return false, "Cannot target yourself with this moderation action."
	end
	if targetRec.isRoot then
		return false, "Root Owner is protected against moderation."
	end
	if targetRec.rank >= callerRank then
		return false, "Cannot moderate an equal or higher rank."
	end
	return true, nil
end

local function filterBroadcastMessage(player: Player, rawText: string): string?
	local clean = string.sub(rawText, 1, 140)
	local ok, filtered = pcall(function()
		local res = TextService:FilterStringAsync(clean, player.UserId, Enum.TextFilterContext.PublicChat)
		return res:GetNonChatStringForBroadcastAsync()
	end)
	if ok and type(filtered) == "string" and #filtered > 0 then
		return filtered
	end
	warn(string.format("[AdminSecurity] TextService filter failed for broadcast by %s (%d): %s", player.Name, player.UserId, tostring(filtered)))
	return nil
end

local function getZoneTeleportCFrame(zoneId: string): CFrame
	if zoneId == "SafeZone" then
		return CFrame.new(0, 5, 110)
	end
	for _, b in ipairs(BiomeConfig) do
		if b.id == zoneId then
			return CFrame.new(0, 8, (b.zStart + b.zEnd) * 0.5)
		end
	end
	return CFrame.new(0, 5, 110)
end

local function resolveCrateSpecies(biomeId: string, rarity: string, requestedSpeciesId: string?, useSelectedSpecies: boolean): AnimalConfig.AnimalSpec
	if useSelectedSpecies and requestedSpeciesId and requestedSpeciesId ~= "" then
		local explicit = AnimalConfig.GetById(requestedSpeciesId)
		if explicit then
			return explicit
		end
	end
	local exact: { AnimalConfig.AnimalSpec } = {}
	local sameRarity: { AnimalConfig.AnimalSpec } = {}
	for _, s in ipairs(AnimalConfig.ALL) do
		if s.rarity == rarity then
			table.insert(sameRarity, s)
			if s.biomeId == biomeId then
				table.insert(exact, s)
			end
		end
	end
	if #exact > 0 then
		return AnimalConfig.RollSpeciesForRarity(rarity :: any, biomeId)
	elseif #sameRarity > 0 then
		return AnimalConfig.RollSpeciesForRarity(rarity :: any, nil)
	end
	return AnimalConfig.RollSpeciesForBiome(biomeId, 1.0, nil)
end

local function sanitizeMutation(rawMut: string?): Types.AnimalMutation
	local s = tostring(rawMut or "None")
	for _, m in ipairs(GameConfig.MUTATION_ORDER) do
		if m == s then
			return m :: Types.AnimalMutation
		end
	end
	return "None"
end

function AdminService.OnPlayerJoined(player: Player)
	local rec = refreshRoleCacheForPlayer(player)
	task.defer(function()
		if player.Parent then
			AdminService.SyncWorldEventToClient(player, true)
		end
	end)
	if rec.rank >= 2 then
		provisionAdminUI(player)
		task.delay(1.2, function()
			if not player.Parent then return end
			AdminService.ApplyCharacterTag(player, nil)
			AdminService.SyncAdminState(player)
			AdminService.SyncAdminState(nil)
			AdminService.BroadcastActiveBuffs(player)
			local titleMeta = (AdminConfig.TITLES :: any)[rec.title] or AdminConfig.TITLES.Admin
			Remotes.Get("NotifyClient"):FireAllClients(
				string.format("%s %s joined the server!", titleMeta.badgeText, player.DisplayName),
				titleMeta.color
			)
		end)
		task.delay(3.0, function()
			if player.Parent then
				AdminService.SyncAdminState(player)
			end
		end)
	else
		stripAdminUI(player)
		task.delay(1.2, function()
			if player.Parent then
				AdminService.ApplyCharacterTag(player, nil)
				AdminService.SyncAdminState(nil)
				AdminService.BroadcastActiveBuffs(player)
				if PassManager.OwnsPass(player, "VIP") then
					Remotes.Get("NotifyClient"):FireAllClients(
						string.format("[VIP] %s joined the server", player.DisplayName),
						Color3.fromRGB(255, 214, 62)
					)
				end
			end
		end)
	end
end

local function executeBatchWorldSpawn(payload: any, originAdmin: Player?): number
	if not worldSpawnerCallback then
		return 0
	end
	local qty = math.clamp(math.floor(tonumber(payload.quantity) or 1), 1, 50)
	local rarList: { { rarity: string, w: number } } = {}
	local totalW = 0
	if type(payload.rarities) == "table" then
		for _, item in ipairs(payload.rarities) do
			if type(item) == "table" then
				local r = tostring(item.rarity or "")
				local pct = math.max(0, tonumber(item.pct) or 0)
				if GameConfig.RARITY_TIER_INDEX[r] and pct > 0 then
					totalW += pct
					table.insert(rarList, { rarity = r, w = pct })
				end
			end
		end
	end
	if #rarList == 0 then
		local fallbackRar = tostring(payload.rarity or "Legendary")
		if not GameConfig.RARITY_TIER_INDEX[fallbackRar] then
			fallbackRar = "Legendary"
		end
		table.insert(rarList, { rarity = fallbackRar, w = 100 })
		totalW = 100
	end

	local mutName = tostring(payload.mutation or "None")
	local mutChance = math.clamp(tonumber(payload.mutationChancePct) or 0, 0, 100)
	local rawMinR = tonumber(payload.minWeightRatio) or 0.85
	local rawMaxR = tonumber(payload.maxWeightRatio) or 1.35
	local minR = if rawMinR == rawMinR and rawMinR < math.huge then math.max(0.40, rawMinR) else 0.85
	local maxR = if rawMaxR == rawMaxR and rawMaxR < math.huge then math.max(minR, rawMaxR) else minR
	local area = tostring(payload.area or "Default")
	local forcedSpeciesArg: string? = nil
	if payload.useSelectedSpecies == true and type(payload.speciesId) == "string" and payload.speciesId ~= "" then
		local spSpec = AnimalConfig.GetById(payload.speciesId)
		if spSpec then
			forcedSpeciesArg = spSpec.id
		end
	end

	-- Pre-map rarities -> matching biomes for "Default" area
	local biomesByRarity: { [string]: { string } } = {}
	for _, s in ipairs(AnimalConfig.ALL) do
		biomesByRarity[s.rarity] = biomesByRarity[s.rarity] or {}
		if not table.find(biomesByRarity[s.rarity], s.biomeId) then
			table.insert(biomesByRarity[s.rarity], s.biomeId)
		end
	end

	local spawnedCount = 0
	for i = 1, qty do
		local roll = math.random() * totalW
		local acc = 0
		local chosenRarity = rarList[1].rarity
		for _, entry in ipairs(rarList) do
			acc += entry.w
			if roll <= acc then
				chosenRarity = entry.rarity
				break
			end
		end

		local chosenMut: Types.AnimalMutation = "None"
		if mutName ~= "None" and math.random() * 100 <= mutChance then
			if mutName == "Random" then
				chosenMut = AnimalConfig.RollMutation(12.0, AdminService.GetMutationWeightOverrides(), nil)
			else
				chosenMut = sanitizeMutation(mutName)
			end
		end

		local szRatio = math.floor((minR + math.random() * (maxR - minR)) * 100 + 0.5) / 100

		local nearPos: Vector3? = nil
		local biomeId = "PineWoods"
		if area == "NearAdmin" and originAdmin and originAdmin.Character then
			local hrp = originAdmin.Character:FindFirstChild("HumanoidRootPart")
			if hrp and hrp:IsA("BasePart") then
				local spreadAngle = (i / math.max(1, qty)) * math.pi * 2
				local rad = if qty > 1 then (4 + (i % 4) * 2.5) else 0
				local desired = hrp.Position + hrp.CFrame.LookVector * 10 + Vector3.new(math.cos(spreadAngle) * rad, 0, math.sin(spreadAngle) * rad)
				local safeZ = math.max(desired.Z, GameConfig.WORLD.SAFE_ZONE_Z_MAX + 16)
				nearPos = Vector3.new(math.clamp(desired.X, -70, 70), desired.Y, safeZ)
				for _, b in ipairs(BiomeConfig) do
					if safeZ >= b.zStart and safeZ <= b.zEnd then
						biomeId = b.id
						break
					end
				end
			end
		elseif area ~= "Default" and area ~= "" and area ~= "NearAdmin" then
			biomeId = area
		else
			local pool = biomesByRarity[chosenRarity]
			if pool and #pool > 0 then
				biomeId = pool[math.random(1, #pool)]
			else
				local reqTier = GameConfig.GetRarityTier(chosenRarity)
				for _, b in ipairs(BiomeConfig) do
					if GameConfig.GetRarityTier(b.maxRarity) >= reqTier then
						biomeId = b.id
						break
					end
				end
			end
		end

		local finalRarity = chosenRarity
		local finalSpeciesArg = forcedSpeciesArg
		if finalSpeciesArg then
			local forcedSpec = AnimalConfig.GetById(finalSpeciesArg)
			if forcedSpec then
				finalRarity = forcedSpec.rarity
				if area == "Default" or area == "" then
					biomeId = forcedSpec.biomeId
				end
			end
		elseif area == "Default" or area == "" or area == "NearAdmin" then
			-- Roll uniformly across ALL species of chosenRarity (avoids biasing Primordial 50% toward AlpinePeaks' 1 species)
			local rolledSpec = AnimalConfig.RollSpeciesForRarity(finalRarity :: Types.AnimalRarity, nil)
			finalSpeciesArg = rolledSpec.id
			if area == "Default" or area == "" then
				biomeId = rolledSpec.biomeId
			end
		end
		if worldSpawnerCallback(biomeId, finalRarity :: Types.AnimalRarity, finalSpeciesArg, nearPos, chosenMut, szRatio) then
			spawnedCount += 1
		end
	end
	return spawnedCount
end

local function applyGlobalAdminAction(action: string, payload: any, adminPlayer: Player?, rank: number, isRemoteRelay: boolean): (boolean, boolean)
	-- All global/server-wide events, spawners, multipliers, rates, & megaphone broadcasts are Owner-only (Rank 3)
	if not isRemoteRelay and rank < 3 then
		if adminPlayer then
			Remotes.Get("NotifyClient"):FireClient(adminPlayer, "Owner (Rank 3) access required for global/event actions!", Color3.fromRGB(255, 96, 96))
		end
		return true, false
	end
	if action == "BatchSpawnWorldCrates" then
		if not worldSpawnerCallback then
			if adminPlayer then
				Remotes.Get("NotifyClient"):FireClient(adminPlayer, "World spawner not initialized!", Color3.fromRGB(255, 96, 96))
			end
			return true, false
		end
		-- On remote servers, fallback NearAdmin to Default biome since adminPlayer is not on that server
		local cleanPayload = payload
		if isRemoteRelay and tostring(payload.area or "") == "NearAdmin" then
			cleanPayload = table.clone(payload)
			cleanPayload.area = "Default"
		end
		local cnt = executeBatchWorldSpawn(cleanPayload, adminPlayer)
		if adminPlayer then
			local scopeTag = if tostring(payload.scope or "") == "AllServers" then "All Servers" else "This Server"
			Remotes.Get("NotifyClient"):FireClient(adminPlayer, string.format("Spawned %d custom crate(s) [%s]!", cnt, scopeTag), Color3.fromRGB(84, 245, 148))
		end
		return true, true
	elseif action == "SetLiveMultiplier" then
		local key = tostring(payload.key or "")
		local rawNum = tonumber(payload.value)
		local val = if rawNum then isFiniteNonNeg(rawNum, 10000) else nil
		if val and (liveTuners :: any)[key] ~= nil then
			if (key == "rarityLuckMult" or key == "mutationLuckMult") and not isRemoteRelay and rank < 3 then
				if adminPlayer then
					Remotes.Get("NotifyClient"):FireClient(adminPlayer, "Owner rank required for Luck multipliers!", Color3.fromRGB(255, 96, 96))
				end
				return true, false
			end
			val = math.max(0.05, val)
			;(liveTuners :: any)[key] = val
			refreshAllPlayersEconomy()
			AdminService.BroadcastActiveBuffs(nil)
			if adminPlayer then
				Remotes.Get("NotifyClient"):FireClient(adminPlayer, string.format("Live %s set to %.2fx", key, val), Color3.fromRGB(0, 245, 212))
			end
			return true, true
		end
		return true, false
	elseif action == "ResetMultipliers" then
		liveTuners.cashMult = 1.0
		liveTuners.speedMult = 1.0
		liveTuners.poacherSpeedMult = 1.0
		liveTuners.resistanceMult = 1.0
		if isRemoteRelay or rank >= 3 then
			liveTuners.rarityLuckMult = 1.0
			liveTuners.mutationLuckMult = 1.0
		end
		refreshAllPlayersEconomy()
		AdminService.BroadcastActiveBuffs(nil)
		if adminPlayer then
			Remotes.Get("NotifyClient"):FireClient(adminPlayer, "All live multipliers reset to 1.0x!", Color3.fromRGB(84, 245, 148))
		end
		return true, true
	elseif action == "SetRarityLuck" or action == "SetMutationLuck" or action == "SetRarityWeight" or action == "SetMutationWeight" or action == "SetSizeBracketWeight" or action == "SetPityThresholds" or action == "SetMaxPetSizes" or action == "ResetMaxPetSizes" or action == "SetForcedMutation" or action == "ResetSpawnRates" or action == "TriggerWaveReset" then
		if not isRemoteRelay and rank < 3 then
			if adminPlayer then
				Remotes.Get("NotifyClient"):FireClient(adminPlayer, "Owner (Superadmin) rank required to modify spawn rates!", Color3.fromRGB(255, 96, 96))
			end
			return true, false
		end
		if action == "SetRarityLuck" or action == "SetMutationLuck" then
			local val = isFiniteNonNeg(tonumber(payload.value) or 1.0, 10000)
			if val then
				val = math.max(0.05, val)
				if action == "SetRarityLuck" then
					liveTuners.rarityLuckMult = val
				else
					liveTuners.mutationLuckMult = val
				end
				AdminService.BroadcastActiveBuffs(nil)
				if adminPlayer then
					Remotes.Get("NotifyClient"):FireClient(adminPlayer, string.format("[Owner] %s = %.2fx", action, val), Color3.fromRGB(255, 214, 72))
				end
			end
		elseif action == "SetRarityWeight" then
			local rar = tostring(payload.rarity or "")
			if GameConfig.RARITY_TIER_INDEX[rar] then
				local rawW = tonumber(payload.weight)
				if not rawW or rawW < 0 then
					rarityWeightOverrides[rar] = nil
					if adminPlayer then
						Remotes.Get("NotifyClient"):FireClient(adminPlayer, "[Owner] Reset crate weight for " .. rar, Color3.fromRGB(168, 224, 255))
					end
				else
					local cleanW = isFiniteNonNeg(rawW, 1000000) or 0
					rarityWeightOverrides[rar] = cleanW
					if adminPlayer then
						Remotes.Get("NotifyClient"):FireClient(adminPlayer, string.format("[Owner] %s Crate Weight -> %.3f", rar, cleanW), Color3.fromRGB(255, 214, 72))
					end
				end
			end
		elseif action == "SetMutationWeight" then
			local mut = tostring(payload.mutation or "")
			if (GameConfig.MUTATIONS :: any)[mut] then
				local rawW = tonumber(payload.weight)
				if not rawW or rawW < 0 then
					mutationWeightOverrides[mut] = nil
					if adminPlayer then
						Remotes.Get("NotifyClient"):FireClient(adminPlayer, "[Owner] Reset mutation weight for " .. mut, Color3.fromRGB(168, 224, 255))
					end
				else
					local cleanW = isFiniteNonNeg(rawW, 1000000) or 0
					mutationWeightOverrides[mut] = cleanW
					if adminPlayer then
						Remotes.Get("NotifyClient"):FireClient(adminPlayer, string.format("[Owner] %s Mutation Weight -> %.3f", mut, cleanW), Color3.fromRGB(192, 132, 252))
					end
				end
			end
		elseif action == "SetSizeBracketWeight" then
			local br = tostring(payload.bracket or "")
			local validBracket = false
			for _, sb in ipairs(GameConfig.SIZE_BRACKETS) do
				if sb.name == br then
					validBracket = true
					break
				end
			end
			if validBracket then
				local rawW = tonumber(payload.weight)
				if not rawW or rawW < 0 then
					sizeBracketOverrides[br] = nil
					if adminPlayer then
						Remotes.Get("NotifyClient"):FireClient(adminPlayer, "[Owner] Reset size bracket weight for " .. br, Color3.fromRGB(168, 224, 255))
					end
				else
					local cleanW = isFiniteNonNeg(rawW, 1000000) or 0
					sizeBracketOverrides[br] = cleanW
					if adminPlayer then
						Remotes.Get("NotifyClient"):FireClient(adminPlayer, string.format("[Owner] %s Size Weight -> %.2f", br, cleanW), Color3.fromRGB(88, 224, 255))
					end
				end
			end
		elseif action == "SetPityThresholds" then
			semiRngPity.luckyEvery = math.clamp(math.floor(tonumber(payload.luckyEvery) or 10), 2, 100)
			semiRngPity.ultraEvery = math.clamp(math.floor(tonumber(payload.ultraEvery) or 25), 5, 250)
			Workspace:SetAttribute("LuckyCageEvery", semiRngPity.luckyEvery)
			Workspace:SetAttribute("UltraCageEvery", semiRngPity.ultraEvery)
			if adminPlayer then
				Remotes.Get("NotifyClient"):FireClient(adminPlayer, string.format("[Owner] Pity updated: Lucky=%d, Ultra=%d", semiRngPity.luckyEvery, semiRngPity.ultraEvery), Color3.fromRGB(255, 214, 72))
			end
		elseif action == "SetMaxPetSizes" then
			local rawCrate = tonumber(payload.maxCrateSize)
			local rawFuse = tonumber(payload.maxFuseSize)
			if rawCrate and rawCrate == rawCrate and rawCrate < math.huge then
				maxCrateSize = math.floor(math.clamp(rawCrate, 0.85, 50.0) * 100 + 0.5) / 100
			end
			if rawFuse and rawFuse == rawFuse and rawFuse < math.huge then
				maxFuseSize = math.floor(math.clamp(rawFuse, 1.0, 50.0) * 100 + 0.5) / 100
			end
			Workspace:SetAttribute("ServerMaxCrateSize", maxCrateSize)
			Workspace:SetAttribute("ServerMaxFuseSize", maxFuseSize)
			AdminService.LogSecurityEvent("Admin", if adminPlayer then adminPlayer.Name else tostring(payload.adminName or "Owner"), string.format("SetMaxPetSizes: Crate=%.2fx, Fuse=%.2fx", maxCrateSize, maxFuseSize))
			if adminPlayer then
				Remotes.Get("NotifyClient"):FireClient(adminPlayer, string.format("📏 Max Pet Sizes updated: Crate=%.2fx • Fuse=%.2fx", maxCrateSize, maxFuseSize), Color3.fromRGB(84, 245, 148))
			end
		elseif action == "ResetMaxPetSizes" then
			maxCrateSize = DEFAULT_MAX_CRATE_SIZE
			maxFuseSize = DEFAULT_MAX_FUSE_SIZE
			Workspace:SetAttribute("ServerMaxCrateSize", maxCrateSize)
			Workspace:SetAttribute("ServerMaxFuseSize", maxFuseSize)
			AdminService.LogSecurityEvent("Admin", if adminPlayer then adminPlayer.Name else tostring(payload.adminName or "Owner"), string.format("ResetMaxPetSizes -> Default (Crate=%.2fx, Fuse=%.2fx)", maxCrateSize, maxFuseSize))
			if adminPlayer then
				Remotes.Get("NotifyClient"):FireClient(adminPlayer, string.format("🔄 Reset Max Pet Sizes to Default (Crate=%.2fx • Fuse=%.2fx)!", maxCrateSize, maxFuseSize), Color3.fromRGB(168, 224, 255))
			end
		elseif action == "SetForcedMutation" then
			local mut = tostring(payload.mutation or "Random")
			if mut == "Random" or (GameConfig.MUTATIONS :: any)[mut] then
				forcedWildMutation = mut
				if adminPlayer then
					Remotes.Get("NotifyClient"):FireClient(adminPlayer, "[Owner] Forced Wild Mutation: " .. mut, Color3.fromRGB(224, 92, 255))
				end
			end
		elseif action == "ResetSpawnRates" then
			liveTuners.rarityLuckMult = 1.0
			liveTuners.mutationLuckMult = 1.0
			table.clear(rarityWeightOverrides)
			table.clear(mutationWeightOverrides)
			table.clear(sizeBracketOverrides)
			maxCrateSize = DEFAULT_MAX_CRATE_SIZE
			maxFuseSize = DEFAULT_MAX_FUSE_SIZE
			Workspace:SetAttribute("ServerMaxCrateSize", maxCrateSize)
			Workspace:SetAttribute("ServerMaxFuseSize", maxFuseSize)
			semiRngPity.luckyEvery = 10
			semiRngPity.ultraEvery = 25
			Workspace:SetAttribute("LuckyCageEvery", 10)
			Workspace:SetAttribute("UltraCageEvery", 25)
			forcedWildMutation = "Random"
			AdminService.BroadcastActiveBuffs(nil)
			if adminPlayer then
				Remotes.Get("NotifyClient"):FireClient(adminPlayer, "[Owner] All crate, mutation & size RNG rates reset to default!", Color3.fromRGB(84, 245, 148))
			end
		elseif action == "TriggerWaveReset" then
			if waveResetCallback then
				task.spawn(waveResetCallback)
				if adminPlayer then
					Remotes.Get("NotifyClient"):FireClient(adminPlayer, "[Owner] Respawned all biome crates using current rates!", Color3.fromRGB(84, 245, 148))
				end
			end
		end
		return true, true
	elseif action == "TriggerEvent" then
		local eventId = tostring(payload.eventId or "")
		local def = (AdminConfig.ADMIN_ABUSE_EVENTS :: any)[eventId]
		if def then
			local rawDur = tonumber(payload.durationSeconds)
			local customDur = math.clamp(math.floor(rawDur or def.durationSeconds), 5, 86400)
			local unixNow = os.time()
			if payload.mode == "extend" and activeEvents[eventId] and activeEvents[eventId] > unixNow then
				activeEvents[eventId] += customDur
			else
				activeEvents[eventId] = unixNow + customDur
			end
			activeEventDurations[eventId] = customDur
			local totalRem = math.max(1, activeEvents[eventId] - unixNow)
			syncEventWorldAttributes()
			refreshAllPlayersEconomy()
			AdminService.BroadcastActiveBuffs(nil)

			local bannerDurText = if totalRem >= 60 then string.format("%dm %ds", math.floor(totalRem / 60), totalRem % 60) else (tostring(totalRem) .. "s")
			Remotes.Get("GlobalEventBanner"):FireAllClients(string.format("%s (%s) - %s", def.title, bannerDurText, def.description), def.color, 9)
			if eventId == "CrateRain" and crateRainCallback then
				task.spawn(crateRainCallback)
			elseif eventId == "TitanicZoo" then
				PlotService.BroadcastAllPlotsSync()
			end
			return true, true
		end
		return true, false
	elseif action == "StopEvent" then
		local eventId = tostring(payload.eventId or "")
		local def = (AdminConfig.ADMIN_ABUSE_EVENTS :: any)[eventId]
		if activeEvents[eventId] ~= nil then
			activeEvents[eventId] = nil
			activeEventDurations[eventId] = nil
			syncEventWorldAttributes()
			refreshAllPlayersEconomy()
			AdminService.BroadcastActiveBuffs(nil)
			if adminPlayer then
				Remotes.Get("NotifyClient"):FireClient(adminPlayer, "Stopped event: " .. (if def then def.shortLabel else eventId), Color3.fromRGB(255, 196, 62))
			end
			return true, true
		end
		return true, false
	elseif action == "StopAllEvents" then
		table.clear(activeEvents)
		table.clear(activeEventDurations)
		liveTuners.cashMult = 1.0
		liveTuners.speedMult = 1.0
		liveTuners.poacherSpeedMult = 1.0
		liveTuners.resistanceMult = 1.0
		syncEventWorldAttributes()
		refreshAllPlayersEconomy()
		AdminService.BroadcastActiveBuffs(nil)
		Remotes.Get("GlobalEventBanner"):FireAllClients("Admin ended active server events.", Color3.fromRGB(180, 190, 210), 4)
		return true, true
	elseif action == "Broadcast" then
		local filteredMsg: string
		local bannerSender: string
		if adminPlayer then
			local rec = verifiedRoles[adminPlayer.UserId] or refreshRoleCacheForPlayer(adminPlayer)
			local tag = if rec.title == "Owner" then "[OWNER " else "[ADMIN "
			local filtered = filterBroadcastMessage(adminPlayer, tostring(payload.message or "Hello Rangers!"))
			if not filtered then
				Remotes.Get("NotifyClient"):FireClient(adminPlayer, "Broadcast diblokir: Roblox Text Filter sedang tidak tersedia. Coba lagi sebentar.", Color3.fromRGB(255, 96, 96))
				return true, false
			end
			filteredMsg = filtered
			bannerSender = tag .. adminPlayer.DisplayName .. "]: "
			payload.filteredBanner = bannerSender .. filteredMsg
		else
			bannerSender = ""
			local relayed = payload.filteredBanner
			if typeof(relayed) ~= "string" or #relayed == 0 then
				return true, false
			end
			filteredMsg = string.sub(relayed, 1, 200)
		end
		local dur = math.clamp(math.floor(tonumber(payload.duration) or 8), 3, 30)
		local col = Color3.fromRGB(255, 214, 62)
		if type(payload.colorRgb) == "table" and #payload.colorRgb >= 3 then
			col = Color3.fromRGB(
				math.clamp(math.floor(tonumber(payload.colorRgb[1]) or 255), 0, 255),
				math.clamp(math.floor(tonumber(payload.colorRgb[2]) or 214), 0, 255),
				math.clamp(math.floor(tonumber(payload.colorRgb[3]) or 62), 0, 255)
			)
		end
		local fullText = bannerSender .. filteredMsg
		Remotes.Get("GlobalEventBanner"):FireAllClients(fullText, col, dur)
		local hex = string.format("#%02X%02X%02X", math.round(col.R * 255), math.round(col.G * 255), math.round(col.B * 255))
		Remotes.Get("ServerChatAnnounce"):FireAllClients({
			text = fullText,
			colorHex = hex,
			kind = "Megaphone",
		})
		return true, true
	elseif action == "RemotePassRevokeSync" then
		if rank < 3 then
			return false, false
		end
		local tUid = tonumber(payload.targetUserId)
		local passKey = tostring(payload.passKey or "ALL")
		local revoke = payload.revoke == true
		if tUid and tUid > 0 then
			local targetOnline = Players:GetPlayerByUserId(math.floor(tUid))
			if targetOnline then
				if revoke then
					if passKey == "ALL" then
						PassManager.OwnerRemoveAllPasses(targetOnline)
						Remotes.Get("NotifyClient"):FireClient(targetOnline, "Owner removed all active Game Passes from your account.", Color3.fromRGB(255, 112, 92))
					else
						local ok, info = PassManager.OwnerRemovePass(targetOnline, passKey)
						if ok then
							Remotes.Get("NotifyClient"):FireClient(targetOnline, string.format("Owner removed Game Pass: %s from your account.", info), Color3.fromRGB(255, 112, 92))
						end
					end
				else
					if passKey == "ALL" then
						PassManager.OwnerRestoreAllPasses(targetOnline)
						Remotes.Get("NotifyClient"):FireClient(targetOnline, "Owner restored your revoked Game Passes.", Color3.fromRGB(84, 245, 148))
					else
						local ok, info = PassManager.OwnerRestorePass(targetOnline, passKey)
						if ok then
							Remotes.Get("NotifyClient"):FireClient(targetOnline, string.format("Owner restored Game Pass: %s.", info), Color3.fromRGB(84, 245, 148))
						end
					end
				end
			end
		end
		return true, false
	elseif action == "SetWeatherEvent" then
		if rank < 3 then
			return false, false
		end
		local wId = tostring(payload.weatherId or "Clear")
		if wId == "Thunder" then
			wId = "VoidStorm"
		end
		local def = WEATHER_DEFS[wId]
		if not def then
			return false, false
		end
		local dur = math.floor(isFiniteNonNeg(tonumber(payload.durationSeconds) or 180, 3600) or 180)
		advanceWeatherLifecycle(wId, dur)
		refreshAllPlayersEconomy()
		AdminService.BroadcastActiveBuffs(nil)
		local actor = if originAdmin then originAdmin.DisplayName else tostring(payload.adminName or "Owner")
		local summary = formatWeatherBuffSummary(wId)
		AdminService.LogSecurityEvent("Admin", actor, string.format("Weather -> %s (%ds) [%s]", wId, dur, summary))
		if wId ~= "Clear" then
			Remotes.Get("ServerChatAnnounce"):FireAllClients({
				text = string.format("[WEATHER] %s started %s: %s", actor, def.title, summary),
				colorHex = def.hex,
				kind = "Weather",
			})
		end
		return true, true
	elseif action == "SetWeatherConfig" then
		if rank < 3 then
			return false, false
		end
		local actor = if originAdmin then originAdmin.DisplayName else tostring(payload.adminName or "Owner")
		if payload.resetAll == true then
			for k, defCfg in pairs(DEFAULT_WEATHER_CONFIG) do
				weatherConfig[k] = cloneWeatherBuffConfig(defCfg)
			end
			syncEventWorldAttributes()
			refreshAllPlayersEconomy()
			AdminService.BroadcastActiveBuffs(nil)
			AdminService.LogSecurityEvent("Admin", actor, "Reset all Weather configs to defaults")
			if originAdmin then
				Remotes.Get("NotifyClient"):FireClient(originAdmin, "All Weather Buffs reset to defaults.", Color3.fromRGB(84, 245, 148))
			end
			return true, true
		end
		local wId = tostring(payload.weatherId or "")
		local targetCfg = weatherConfig[wId]
		local defaultCfg = DEFAULT_WEATHER_CONFIG[wId]
		if not targetCfg or not defaultCfg then
			return false, false
		end
		if payload.reset == true then
			weatherConfig[wId] = cloneWeatherBuffConfig(defaultCfg)
		elseif type(payload.config) == "table" then
			local inCfg = payload.config :: { [string]: any }
			local function sanitizeMult(raw: any, fallback: number): number
				local n = isFiniteNonNeg(tonumber(raw) or fallback, 10000)
				if not n or n < 1.0 then
					return 1.0
				end
				return math.round(n * 100) / 100
			end
			targetCfg.cashMult = sanitizeMult(inCfg.cashMult, targetCfg.cashMult)
			targetCfg.speedMult = sanitizeMult(inCfg.speedMult, targetCfg.speedMult)
			targetCfg.rarityLuckMult = sanitizeMult(inCfg.rarityLuckMult, targetCfg.rarityLuckMult)
			targetCfg.mutationLuckMult = sanitizeMult(inCfg.mutationLuckMult, targetCfg.mutationLuckMult)
			targetCfg.sizeMult = sanitizeMult(inCfg.sizeMult, targetCfg.sizeMult)
		else
			return false, false
		end
		local summary = formatWeatherBuffSummary(wId)
		syncEventWorldAttributes()
		if activeWeather == wId or payload.applyNow == true then
			refreshAllPlayersEconomy()
			AdminService.BroadcastActiveBuffs(nil)
		end
		AdminService.LogSecurityEvent("Admin", actor, string.format("WeatherConfig %s -> %s", wId, summary))
		if originAdmin then
			Remotes.Get("NotifyClient"):FireClient(originAdmin, string.format("%s active buffs: %s", wId, summary), WEATHER_DEFS[wId].color)
		end
		return true, true
	elseif action == "GlobalGiveaway" then
		if rank < 3 then
			return false, false
		end
		local rType = tostring(payload.rewardType or "")
		local parsedAmt = FormatUtil.ParseCompactNumber(tostring(payload.amount or "")) or tonumber(payload.amount) or 1
		local rawAmt = isFiniteNonNeg(parsedAmt, if rType == "Cash" then 1e63 else 1e30) or 1
		local note = string.sub(tostring(payload.note or ""), 1, 80)
		local actor = if originAdmin then originAdmin.DisplayName else tostring(payload.adminName or "Owner")
		local validTypes: { [string]: boolean } = {
			Cash = true,
			Speed = true,
			LuckyCage = true,
			UltraLuckyCage = true,
			MythicCage = true,
			PrimordialCage = true,
			CashPotion15m = true,
			SpeedPotion15m = true,
			RainbowPotion15m = true,
		}
		if not validTypes[rType] then
			return false, false
		end

		local rewardLabel = rType
		local grantedCount = 0
		local nowUnix = os.time()
		for _, p in ipairs(Players:GetPlayers()) do
			local prof = DataService.GetProfile(p)
			if prof then
				if rType == "Cash" then
					local amt = math.max(1, math.floor(rawAmt))
					prof.coins = math.min(1e63, prof.coins + amt)
					rewardLabel = "$" .. FormatUtil.Number(amt) .. " Cash"
				elseif rType == "Speed" then
					local amt = math.max(1, math.floor(rawAmt))
					prof.speedStat += amt
					rewardLabel = "+" .. FormatUtil.Number(amt) .. " Speed"
				elseif rType == "CashPotion15m" or rType == "SpeedPotion15m" or rType == "RainbowPotion15m" then
					local bKey = if rType == "CashPotion15m" then "Cash2x" elseif rType == "SpeedPotion15m" then "Speed2x" else "RainbowMut"
					local dur = 900 * math.clamp(math.floor(rawAmt), 1, 8)
					PassManager.GrantPersonalBoost(p, bKey, dur)
					rewardLabel = string.format("%s (%dm)", rType, math.floor(dur / 60))
				else
					local cnt = math.clamp(math.floor(rawAmt), 1, 5)
					local targetRarity: Types.AnimalRarity = if rType == "PrimordialCage"
						then "Primordial"
						elseif rType == "MythicCage" then "Mythic"
						elseif rType == "UltraLuckyCage" then "Cosmic"
						else "Legendary"
					for _ = 1, cnt do
						local sp = AnimalConfig.RollSpeciesForRarity(targetRarity, nil)
						PlotService.AddCrateToInventory(p, sp.biomeId, sp.rarity, sp.id, GameConfig.ComputeCrateScale(sp.rarity), {
							originSource = "Admin",
							bypassCap = true,
						})
					end
					rewardLabel = string.format("%dx %s", cnt, rType)
				end
				PlotService.RefreshPlotBoardVisuals(p)
				DataService.SyncProfile(p, true)
				grantedCount += 1
			end
		end
		AdminService.LogSecurityEvent("Admin", actor, string.format("Giveaway %s -> %d players", rewardLabel, grantedCount))
		local bannerMsg = string.format("OWNER GIVEAWAY: %s gifted everyone %s%s", actor, rewardLabel, if note ~= "" then (" (" .. note .. ")") else "")
		Remotes.Get("GlobalEventBanner"):FireAllClients(bannerMsg, Color3.fromRGB(255, 214, 72), 9)
		Remotes.Get("ServerChatAnnounce"):FireAllClients({
			text = bannerMsg,
			colorHex = "#FFD648",
			kind = "Giveaway",
		})
		return true, true
	elseif action == "SetPoachersDisabled" then
		if rank < 3 then
			return false, false
		end
		local nextState = if payload.disabled ~= nil then (payload.disabled == true) else (not poachersDisabled)
		poachersDisabled = nextState
		Workspace:SetAttribute("PoachersDisabled", poachersDisabled)
		local actor = if originAdmin then originAdmin.DisplayName else tostring(payload.adminName or "Owner")
		AdminService.LogSecurityEvent("Admin", actor, if poachersDisabled then "Froze / Disabled all Poachers" else "Re-enabled all Poachers")
		if originAdmin then
			Remotes.Get("NotifyClient"):FireClient(
				originAdmin,
				if poachersDisabled then "❄️ All Poachers FROZEN / DISABLED!" else "🚨 All Poachers RE-ENABLED!",
				if poachersDisabled then Color3.fromRGB(56, 189, 248) else Color3.fromRGB(248, 113, 113)
			)
		end
		return true, true
	elseif action == "TriggerSoftShutdown" then
		if rank < 3 or softShutdownRunning then
			return false, false
		end
		if game.PrivateServerId ~= "" and game.PrivateServerOwnerId == 0 then
			return false, false
		end
		softShutdownRunning = true
		local actor = if originAdmin then originAdmin.DisplayName else tostring(payload.adminName or "Owner")
		local msgText = string.sub(tostring(payload.reason or "Game Update! Migrating everyone to a fresh server..."), 1, 100)
		AdminService.LogSecurityEvent("Admin", actor, "Triggered Soft-Shutdown: " .. msgText)
		serverLocked = true
		serverLockReason = "Server updating — please rejoin fresh server!"
		Remotes.Get("GlobalEventBanner"):FireAllClients("SERVER RESTARTING (10s): " .. msgText, Color3.fromRGB(255, 168, 48), 10)
		Remotes.Get("ServerChatAnnounce"):FireAllClients({
			text = "[UPDATE] " .. msgText .. " Teleporting in 10 seconds (data auto-saved)!",
			colorHex = "#FFA830",
			kind = "System",
		})
		task.spawn(function()
			for sec = 9, 1, -1 do
				task.wait(1)
				if sec <= 5 then
					Remotes.Get("GlobalEventBanner"):FireAllClients(string.format("Migrating server in %ds, saving data...", sec), Color3.fromRGB(255, 118, 56), 2)
				end
			end
			task.wait(1)
			local targets = Players:GetPlayers()
			if RunService:IsStudio() then
				for _, p in ipairs(targets) do
					DataService.SaveProfile(p, false)
					Remotes.Get("NotifyClient"):FireClient(p, "[Studio] Soft-Shutdown simulated (all profiles saved, Teleport skipped in Studio).", Color3.fromRGB(84, 245, 148))
				end
				serverLocked = false
				softShutdownRunning = false
				AdminService.SyncAdminState(nil)
				return
			end
			-- Save AND release DataStore sessionLock for every player BEFORE teleporting (prevents 75s lock collision & 6s throttle!)
			local remaining = #targets
			for _, p in ipairs(targets) do
				task.spawn(function()
					DataService.FlushAndReleaseForTeleport(p)
					remaining -= 1
				end)
			end
			local waitStart = os.clock()
			while remaining > 0 and (os.clock() - waitStart) < 8 do
				task.wait(0.1)
			end
			local liveTargets: { Player } = {}
			for _, p in ipairs(targets) do
				if p.Parent then
					table.insert(liveTargets, p)
				end
			end
			if #liveTargets > 0 then
				local opts = Instance.new("TeleportOptions")
				opts.ShouldReserveServer = true
				opts:SetTeleportData({
					softShutdownStaging = true,
					reason = msgText,
					ts = os.time(),
				})
				local okTp, errTp = pcall(function()
					TeleportService:TeleportAsync(game.PlaceId, liveTargets, opts)
				end)
				if not okTp then
					warn("[AdminService] SoftShutdown Reserved TeleportAsync failed:", errTp)
					local okFallback = pcall(function()
						TeleportService:TeleportAsync(game.PlaceId, liveTargets)
					end)
					if not okFallback then
						for _, p in ipairs(liveTargets) do
							p:Kick("Server updated! Please rejoin.")
						end
					end
				end
			end
			softShutdownRunning = false
		end)
		return true, true
	end
	return false, false
end

function AdminService.Init()
	PlotService.RegisterLiveGetters({
		getCashMultiplier = AdminService.GetCashMultiplier,
		getMutationLuckMultiplier = AdminService.GetMutationLuckMultiplier,
		getGiantSizeMultiplier = AdminService.GetGiantSizeMultiplier,
		isInstantUnbox = AdminService.HasInstantUnbox,
		getMutationWeightOverrides = AdminService.GetMutationWeightOverrides,
		getForcedWildMutation = AdminService.GetForcedWildMutation,
		getSizeBracketOverrides = AdminService.GetSizeBracketOverrides,
		getMaxCrateSize = AdminService.GetMaxCrateSize,
	})
	syncEventWorldAttributes()
	Workspace:SetAttribute("LuckyCageEvery", semiRngPity.luckyEvery)
	Workspace:SetAttribute("UltraCageEvery", semiRngPity.ultraEvery)
	Workspace:SetAttribute("ServerMaxCrateSize", maxCrateSize)
	Workspace:SetAttribute("ServerMaxFuseSize", maxFuseSize)

	task.spawn(function()
		pcall(function()
			MessagingService:SubscribeAsync(GLOBAL_ADMIN_TOPIC, function(msg)
				local data = msg and msg.Data
				if type(data) ~= "table" or (game.JobId ~= "" and data.originJobId == game.JobId) then
					return
				end
				if typeof(data.action) == "string" and type(data.payload) == "table" then
					applyGlobalAdminAction(data.action, data.payload, nil, 3, true)
					AdminService.SyncAdminState(nil)
				end
			end)
		end)
	end)

	-- Strict default-deny allowlist for Admin (Rank 2): Moderation, Navigation, Inspection, & Patrol Self-Tools ONLY.
	-- Every economy, spawner, item-grant, event, multiplier, RNG, promo code, & GamePass command requires Owner (Rank 3).
	local ADMIN_RANK2_ALLOWED_ACTIONS: { [string]: boolean } = {
		Kill = true,
		Kick = true,
		Ban = true,
		Unban = true,
		TeleportTo = true,
		Bring = true,
		TeleportToPlot = true,
		TeleportToZone = true,
		HealUnstun = true,
		Freeze = true,
		Unfreeze = true,
		InspectInventory = true,
		DeletePlayerItem = true,
		ToggleSelfTool = true,
		ToggleHideTitle = true,
	}
	local ADMIN_RANK2_ALLOWED_SELF_TOOLS: { [string]: boolean } = {
		godMode = true,
		superSpeed = true,
		invisible = true,
	}

	Remotes.Get("AdminCommand").OnServerEvent:Connect(function(adminPlayer, action, payload)
		if typeof(action) ~= "string" then return end

		-- Re-verify dual UserId + Username identity on EVERY server remote invocation!
		local rank = AdminService.GetVerifiedRank(adminPlayer)
		if rank < 2 then
			warn(string.format("[AdminSecurity] Blocked unauthorized AdminCommand '%s' from %s (%d)", action, adminPlayer.Name, adminPlayer.UserId))
			AdminService.LogSecurityEvent("Security", adminPlayer.Name, "Blocked unauthorized AdminCommand: " .. action)
			stripAdminUI(adminPlayer)
			return
		end
		if action == "RequestSync" then
			AdminService.SyncAdminState(adminPlayer)
			return
		end
		if rank < 3 and not ADMIN_RANK2_ALLOWED_ACTIONS[action] then
			warn(string.format("[AdminSecurity] Blocked Owner-only AdminCommand '%s' from Rank %d Admin %s (%d)", action, rank, adminPlayer.Name, adminPlayer.UserId))
			AdminService.LogSecurityEvent("Security", adminPlayer.Name, "Blocked Rank-2 attempt on Owner cmd: " .. action)
			Remotes.Get("NotifyClient"):FireClient(adminPlayer, "Owner (Superadmin) access required! Admin role is limited to Moderation & Inspection.", Color3.fromRGB(255, 96, 96))
			return
		end

		payload = if type(payload) == "table" then payload else {}
		local subKey = tostring(payload.eventId or payload.tool or payload.key or "")
		local cdKey = string.format("%d:%s:%s", adminPlayer.UserId, action, subKey)
		local nowClk = os.clock()
		local lastClk = commandCooldowns[cdKey] or 0
		if nowClk - lastClk < 0.06 then
			return
		end
		commandCooldowns[cdKey] = nowClk

		-- MODERATION & TELEPORT (Rank 2+)
		if action == "Kill" then
			local target = findTargetPlayer(payload) or adminPlayer
			if target ~= adminPlayer then
				local allowed, err = canModerateTarget(adminPlayer, rank, target)
				if not allowed then
					Remotes.Get("NotifyClient"):FireClient(adminPlayer, tostring(err), Color3.fromRGB(255, 96, 96))
					return
				end
			end
			local char = target.Character
			local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
			local root = if char then char:FindFirstChild("HumanoidRootPart") else nil
			if killCleanupCallback then
				local dropPos = if root and root:IsA("BasePart") then root.Position else Vector3.new(0, 2, 160)
				killCleanupCallback(target, dropPos)
			end
			if hum then
				hum.Health = 0
			elseif char then
				char:BreakJoints()
			end
			AdminService.LogSecurityEvent("Admin", adminPlayer.Name, "Killed " .. target.Name)
			Remotes.Get("NotifyClient"):FireClient(adminPlayer, "Killed " .. target.Name, Color3.fromRGB(255, 96, 96))

		elseif action == "Kick" then
			local target = findTargetPlayer(payload)
			if not target then
				Remotes.Get("NotifyClient"):FireClient(adminPlayer, "Target player not found!", Color3.fromRGB(255, 96, 96))
				return
			end
			local allowed, err = canModerateTarget(adminPlayer, rank, target)
			if not allowed then
				Remotes.Get("NotifyClient"):FireClient(adminPlayer, tostring(err), Color3.fromRGB(255, 96, 96))
				return
			end
			AdminService.LogSecurityEvent("Admin", adminPlayer.Name, "Kicked " .. target.Name)
			target:Kick(string.sub(tostring(payload.reason or "Kicked by Server Admin"), 1, 120))

		elseif action == "Ban" then
			local targetId = tonumber(payload.targetUserId)
			if not targetId then
				Remotes.Get("NotifyClient"):FireClient(adminPlayer, "Provide a valid UserId to ban!", Color3.fromRGB(255, 96, 96))
				return
			end
			targetId = math.floor(targetId)
			local targetOnline = Players:GetPlayerByUserId(targetId)
			if targetOnline then
				local allowed, err = canModerateTarget(adminPlayer, rank, targetOnline)
				if not allowed then
					Remotes.Get("NotifyClient"):FireClient(adminPlayer, tostring(err), Color3.fromRGB(255, 96, 96))
					return
				end
			else
				for _, entry in ipairs(AdminConfig.ROOT_OWNERS) do
					if entry.userId == targetId then
						Remotes.Get("NotifyClient"):FireClient(adminPlayer, "Cannot ban Root Owner.", Color3.fromRGB(255, 96, 96))
						return
					end
				end
				for _, entry in ipairs(AdminConfig.STATIC_ADMINS) do
					if entry.userId == targetId and entry.rank >= rank then
						Remotes.Get("NotifyClient"):FireClient(adminPlayer, "Cannot ban an equal or higher rank admin.", Color3.fromRGB(255, 96, 96))
						return
					end
				end
				if targetId == adminPlayer.UserId or (game.CreatorType == Enum.CreatorType.User and targetId == game.CreatorId) then
					Remotes.Get("NotifyClient"):FireClient(adminPlayer, "Cannot ban self or Game Creator.", Color3.fromRGB(255, 96, 96))
					return
				end
				local offlineGrant = DataService.GetAdminRoleGrantByUserId(targetId)
				if offlineGrant and offlineGrant.rank >= rank then
					Remotes.Get("NotifyClient"):FireClient(adminPlayer, "Cannot ban an equal or higher rank admin/owner.", Color3.fromRGB(255, 96, 96))
					return
				end
			end
			local dur = math.floor(isFiniteNonNeg(tonumber(payload.durationSeconds) or 0, 315360000) or 0)
			local reason = string.sub(tostring(payload.reason or "Banned by Admin"), 1, 140)
			DataService.BanUser(targetId, dur, reason, adminPlayer.Name)
			AdminService.LogSecurityEvent("Admin", adminPlayer.Name, string.format("Banned %d (%s): %s", targetId, if dur > 0 then FormatUtil.Time(dur) else "PERM", reason))
			Remotes.Get("NotifyClient"):FireClient(adminPlayer, string.format("Banned UserId %d (%s)", targetId, if dur > 0 then FormatUtil.Time(dur) else "PERMANENT"), Color3.fromRGB(255, 96, 96))

		elseif action == "Unban" then
			local targetId = tonumber(payload.targetUserId)
			if targetId and targetId == targetId then
				DataService.UnbanUser(math.floor(targetId))
				Remotes.Get("NotifyClient"):FireClient(adminPlayer, "Unbanned UserId " .. tostring(math.floor(targetId)), Color3.fromRGB(84, 245, 148))
			else
				Remotes.Get("NotifyClient"):FireClient(adminPlayer, "Enter a valid numeric UserId to unban!", Color3.fromRGB(255, 196, 62))
			end

		elseif action == "TeleportTo" or action == "Bring" then
			local target = findTargetPlayer(payload)
			local aChar = adminPlayer.Character
			local tChar = if target then target.Character else nil
			local aRoot = if aChar then aChar:FindFirstChild("HumanoidRootPart") else nil
			local tRoot = if tChar then tChar:FindFirstChild("HumanoidRootPart") else nil
			if target and aRoot and tRoot and aRoot:IsA("BasePart") and tRoot:IsA("BasePart") then
				if action == "TeleportTo" then
					local destCF = tRoot.CFrame + Vector3.new(0, 4, 4)
					task.spawn(function()
						pcall(function()
							adminPlayer:RequestStreamAroundAsync(destCF.Position, 2.5)
						end)
						if aRoot.Parent then
							aRoot.AssemblyLinearVelocity = Vector3.zero
							aRoot.CFrame = destCF
						end
					end)
					Remotes.Get("NotifyClient"):FireClient(adminPlayer, "Teleported to " .. target.Name, Color3.fromRGB(58, 188, 255))
				else
					if target ~= adminPlayer then
						local allowed, err = canModerateTarget(adminPlayer, rank, target)
						if not allowed then
							Remotes.Get("NotifyClient"):FireClient(adminPlayer, tostring(err), Color3.fromRGB(255, 96, 96))
							return
						end
					end
					local destCF = aRoot.CFrame + Vector3.new(0, 4, 4)
					task.spawn(function()
						pcall(function()
							target:RequestStreamAroundAsync(destCF.Position, 2.5)
						end)
						if tRoot.Parent then
							tRoot.AssemblyLinearVelocity = Vector3.zero
							tRoot.CFrame = destCF
						end
					end)
					Remotes.Get("NotifyClient"):FireClient(adminPlayer, "Brought " .. target.Name .. " to you", Color3.fromRGB(58, 188, 255))
				end
			else
				Remotes.Get("NotifyClient"):FireClient(adminPlayer, "Character not spawned for teleport!", Color3.fromRGB(255, 196, 62))
			end

		elseif action == "TeleportToPlot" then
			local target = findTargetPlayer(payload) or adminPlayer
			if target ~= adminPlayer then
				local allowed, err = canModerateTarget(adminPlayer, rank, target)
				if not allowed then
					Remotes.Get("NotifyClient"):FireClient(adminPlayer, tostring(err), Color3.fromRGB(255, 96, 96))
					return
				end
			end
			PlotService.TeleportPlayerToPlot(target)
			Remotes.Get("NotifyClient"):FireClient(adminPlayer, "Teleported " .. target.Name .. " -> Sanctuary Plot!", Color3.fromRGB(84, 245, 148))

		elseif action == "TeleportToZone" then
			local target = findTargetPlayer(payload) or adminPlayer
			if target ~= adminPlayer then
				local allowed, err = canModerateTarget(adminPlayer, rank, target)
				if not allowed then
					Remotes.Get("NotifyClient"):FireClient(adminPlayer, tostring(err), Color3.fromRGB(255, 96, 96))
					return
				end
			end
			local zoneId = tostring(payload.zoneId or "SafeZone")
			local char = target.Character
			local root = if char then char:FindFirstChild("HumanoidRootPart") else nil
			if root and root:IsA("BasePart") then
				local destCF = getZoneTeleportCFrame(zoneId)
				task.spawn(function()
					pcall(function()
						target:RequestStreamAroundAsync(destCF.Position, 2.5)
					end)
					if root.Parent then
						root.AssemblyLinearVelocity = Vector3.zero
						root.CFrame = destCF
					end
				end)
				Remotes.Get("NotifyClient"):FireClient(adminPlayer, string.format("Teleported %s -> %s", target.Name, zoneId), Color3.fromRGB(58, 188, 255))
			end

		elseif action == "HealUnstun" then
			local target = findTargetPlayer(payload) or adminPlayer
			target:SetAttribute("FrozenByAdmin", false)
			target:SetAttribute("StunnedUntil", 0)
			local char = target.Character
			if char then
				local hum = char:FindFirstChildOfClass("Humanoid")
				local root = char:FindFirstChild("HumanoidRootPart")
				if root and root:IsA("BasePart") then
					root.AssemblyLinearVelocity = Vector3.zero
				end
				if hum then
					hum.PlatformStand = false
					hum.Health = hum.MaxHealth
					hum.WalkSpeed = GameConfig.SPEED.BASE_WALK_SPEED
				end
			end
			Remotes.Get("NotifyClient"):FireClient(adminPlayer, "Healed & Unstunned " .. target.Name, Color3.fromRGB(84, 245, 148))

		elseif action == "Freeze" or action == "Unfreeze" then
			local target = findTargetPlayer(payload) or adminPlayer
			if action == "Freeze" and target ~= adminPlayer then
				local allowed, err = canModerateTarget(adminPlayer, rank, target)
				if not allowed then
					Remotes.Get("NotifyClient"):FireClient(adminPlayer, tostring(err), Color3.fromRGB(255, 96, 96))
					return
				end
			end
			target:SetAttribute("FrozenByAdmin", action == "Freeze")
			if target.Character then
				local hum = target.Character:FindFirstChildOfClass("Humanoid")
				if hum then
					hum.WalkSpeed = if action == "Freeze" then 0 else GameConfig.SPEED.BASE_WALK_SPEED
				end
			end
			Remotes.Get("NotifyClient"):FireClient(
				adminPlayer,
				(if action == "Freeze" then "Froze " else "Unfroze ") .. target.Name,
				if action == "Freeze" then Color3.fromRGB(56, 189, 248) else Color3.fromRGB(84, 245, 148)
			)

		-- SUPERADMIN ONLY: OWNER VFX COSMETICS / AURAS & CUSTOM COLORS (Rank 3 Exclusively)
		elseif action == "SetOwnerCosmetics" then
			if rank < 3 then
				Remotes.Get("NotifyClient"):FireClient(adminPlayer, "Owner (Superadmin) access required!", Color3.fromRGB(255, 96, 96))
				return
			end
			local target = findTargetPlayer(payload) or adminPlayer
			local tRec = verifiedRoles[target.UserId] or refreshRoleCacheForPlayer(target)
			local cur = resolvePlayerCosmetics(target, tRec.rank >= 3 or tRec.title == "Owner") or {
				auraId = "None",
				eyeId = "None",
				colorMode = "Default",
				primaryHex = "#FFD54F",
				secondaryHex = "#FF6B35",
				intensity = 1.0,
			}
			local merged: any = {
				auraId = if payload.disableAll == true then "None" elseif payload.auraId ~= nil then payload.auraId else cur.auraId,
				eyeId = if payload.disableAll == true then "None" elseif payload.eyeId ~= nil then payload.eyeId else cur.eyeId,
				colorMode = if payload.colorMode ~= nil then payload.colorMode else cur.colorMode,
				primaryHex = if payload.primaryHex ~= nil then payload.primaryHex else cur.primaryHex,
				secondaryHex = if payload.secondaryHex ~= nil then payload.secondaryHex else cur.secondaryHex,
				intensity = if payload.intensity ~= nil then payload.intensity else cur.intensity,
			}
			local clean = OwnerVfxCatalog.SanitizeConfig(merged)
			activePlayerCosmetics[target.UserId] = clean
			local prof = DataService.GetProfile(target)
			if prof then
				prof.ownerCosmetics = clean
				task.spawn(DataService.SaveProfile, target, false)
			end
			if target.Character and target.Character.Parent then
				local tTools = selfTools[target.UserId]
				local isInv = (tTools ~= nil and tTools.invisible == true)
				OwnerVfxCatalog.ApplyToCharacter(target.Character, clean, isInv)
			end
			if payload.disableAll == true then
				Remotes.Get("NotifyClient"):FireClient(adminPlayer, "Disabled all VFX Cosmetics for " .. target.Name, Color3.fromRGB(180, 190, 210))
			else
				Remotes.Get("NotifyClient"):FireClient(
					adminPlayer,
					string.format("Updated VFX [%s | Eyes: %s | Color: %s] -> %s", clean.auraId, clean.eyeId, clean.colorMode, target.Name),
					Color3.fromRGB(255, 214, 72)
				)
			end

		-- SUPERADMIN ONLY: LIVE PROMO CODE CREATOR (Admin Feature #1 — Rank 3 Exclusively)
		elseif action == "CreatePromoCode" or action == "TogglePromoCode" or action == "DeletePromoCode" then
			if rank < 3 then
				Remotes.Get("NotifyClient"):FireClient(adminPlayer, "Owner (Superadmin) access required to manage Promo Codes!", Color3.fromRGB(255, 96, 96))
				return
			end
			if action == "CreatePromoCode" then
				local durHours = tonumber(payload.durationHours) or 0
				if type(payload.durationMinutes) == "number" and payload.durationMinutes > 0 then
					durHours = payload.durationMinutes / 60
				end
				local customMeta = if type(payload.customMeta) == "table" then payload.customMeta else nil
				local customDesc = if type(payload.customDescription) == "string" then payload.customDescription else nil
				local ok, msg = PromoCodeService.CreateLiveCode(
					tostring(payload.code or ""),
					tostring(payload.rewardType or "Cash"),
					tonumber(payload.amount) or 1,
					durHours,
					if type(payload.passKey) == "string" then payload.passKey else nil,
					adminPlayer.Name,
					tonumber(payload.maxUses) or 0,
					customMeta,
					customDesc
				)
				Remotes.Get("NotifyClient"):FireClient(adminPlayer, msg, if ok then Color3.fromRGB(84, 245, 148) else Color3.fromRGB(255, 96, 96))
			elseif action == "TogglePromoCode" then
				local ok, msg = PromoCodeService.ToggleLiveCode(tostring(payload.code or ""))
				Remotes.Get("NotifyClient"):FireClient(adminPlayer, msg, if ok then Color3.fromRGB(255, 214, 72) else Color3.fromRGB(255, 96, 96))
			else
				local ok, msg = PromoCodeService.DeleteLiveCode(tostring(payload.code or ""))
				Remotes.Get("NotifyClient"):FireClient(adminPlayer, msg, if ok then Color3.fromRGB(255, 168, 82) else Color3.fromRGB(255, 96, 96))
			end

		-- SUPERADMIN ONLY: SPEED LADDER (2x-32x), RESET TREADMILL & PER-GEAR MANAGER (Admin Feature #3 — Rank 3 Exclusively)
		elseif action == "SetSpeedLadderTier" or action == "ResetTreadmill" or action == "SetPlayerGear" then
			if rank < 3 then
				Remotes.Get("NotifyClient"):FireClient(adminPlayer, "Owner (Superadmin) access required!", Color3.fromRGB(255, 96, 96))
				return
			end
			local requestedUid = tonumber(payload.targetUserId)
			local target = findTargetPlayer(payload)
			if not target then
				if requestedUid and requestedUid > 0 then
					Remotes.Get("NotifyClient"):FireClient(adminPlayer, "Target player must be online in this server!", Color3.fromRGB(255, 196, 62))
					return
				end
				target = adminPlayer
			end
			local prof = DataService.GetProfile(target)
			if not prof then
				Remotes.Get("NotifyClient"):FireClient(adminPlayer, "Target profile not loaded yet!", Color3.fromRGB(255, 96, 96))
				return
			end
			local function clearLegacySpeedPasses(p: Player, profileObj: any)
				for _, legacyKey in ipairs({ "DoubleSpeed", "QuadSpeed", "HyperSpeed" }) do
					if type(profileObj.giftedPasses) == "table" then
						profileObj.giftedPasses[legacyKey] = nil
					end
					if PassManager.OwnsPass(p, legacyKey) then
						if type(profileObj.revokedPasses) ~= "table" then
							profileObj.revokedPasses = {}
						end
						profileObj.revokedPasses[legacyKey] = true
						p:SetAttribute("OwnsPass_" .. legacyKey, false)
					end
				end
			end

			if action == "SetSpeedLadderTier" then
				local tier = math.clamp(math.floor(tonumber(payload.tier) or 0), 0, #MonetizationConfig.SPEED_LADDER)
				prof.speedLadderTier = tier
				if tier == 0 then
					clearLegacySpeedPasses(target, prof)
				end
				target:SetAttribute("SpeedLadderTier", tier)
				DataService.SyncProfile(target, true)
				PlotService.RefreshPlotBoardVisuals(target)
				task.spawn(DataService.SaveProfile, target, false)
				local mult = MonetizationConfig.GetSpeedLadderMultiplier(tier)
				Remotes.Get("NotifyClient"):FireClient(adminPlayer, string.format("Set %s Speed Ladder to Tier %d (%dx)", target.Name, tier, mult), Color3.fromRGB(84, 245, 255))
				if target ~= adminPlayer then
					Remotes.Get("NotifyClient"):FireClient(target, string.format("Owner set your Treadmill Speed Multiplier to %dx!", mult), Color3.fromRGB(84, 245, 255))
				end
			elseif action == "ResetTreadmill" then
				if target:GetAttribute("OnTreadmill") == true then
					target:SetAttribute("OnTreadmill", false)
					Remotes.Get("TreadmillState"):FireClient(target, false, nil)
				end
				prof.treadmillLevel = 1
				prof.speedLadderTier = 0
				clearLegacySpeedPasses(target, prof)
				target:SetAttribute("TreadmillLevel", 1)
				target:SetAttribute("SpeedLadderTier", 0)
				DataService.SyncProfile(target, true)
				PlotService.RefreshPlotBoardVisuals(target)
				task.spawn(DataService.SaveProfile, target, false)
				Remotes.Get("NotifyClient"):FireClient(adminPlayer, string.format("Reset %s Treadmill -> Lv.1 & 1x Multiplier!", target.Name), Color3.fromRGB(84, 245, 148))
				if target ~= adminPlayer then
					Remotes.Get("NotifyClient"):FireClient(target, "Owner reset your Treadmill to Lv.1 (1x)!", Color3.fromRGB(255, 196, 62))
				end
			else
				local gearType = tostring(payload.gearType or "")
				local gearId = tostring(payload.gearId or "")
				local grant = payload.owned == true
				local starterId = if gearType == "Lasso" then "RopeLasso" elseif gearType == "Trail" then "BreezeTrail" elseif gearType == "Vehicle" then "StarterATV" else ""
				local validId = false
				local displayName = gearId
				if gearType == "Lasso" then
					for _, l in ipairs(LassoConfig) do if l.id == gearId then validId = true; displayName = l.name; break end end
				elseif gearType == "Trail" then
					for _, t in ipairs(TrailConfig) do if t.id == gearId then validId = true; displayName = t.name; break end end
				elseif gearType == "Vehicle" then
					for _, v in ipairs(VehicleConfig) do if v.id == gearId then validId = true; displayName = v.name; break end end
				end
				if not validId then
					Remotes.Get("NotifyClient"):FireClient(adminPlayer, "Unknown gear item: " .. gearId, Color3.fromRGB(255, 96, 96))
					return
				end
				if not grant and gearId == starterId then
					Remotes.Get("NotifyClient"):FireClient(adminPlayer, "Cannot remove starter gear (" .. displayName .. ")!", Color3.fromRGB(255, 196, 62))
					return
				end
				if gearType == "Lasso" then
					prof.ownedLassos[gearId] = if grant then true else nil
					if grant then
						prof.equippedLasso = gearId
					elseif prof.equippedLasso == gearId then
						prof.equippedLasso = starterId
					end
				elseif gearType == "Trail" then
					prof.ownedTrails[gearId] = if grant then true else nil
					if grant then
						prof.equippedTrail = gearId
						target:SetAttribute("EquippedTrail", gearId)
					elseif prof.equippedTrail == gearId then
						prof.equippedTrail = starterId
						target:SetAttribute("EquippedTrail", starterId)
					end
				elseif gearType == "Vehicle" then
					prof.ownedVehicles[gearId] = if grant then true else nil
					if grant then
						prof.equippedVehicle = gearId
					elseif prof.equippedVehicle == gearId then
						prof.equippedVehicle = starterId
					end
				end
				PlotService.RefreshPlotBoardVisuals(target)
				DataService.SyncProfile(target, true)
				task.spawn(DataService.SaveProfile, target, false)
				Remotes.Get("NotifyClient"):FireClient(
					adminPlayer,
					string.format("%s [%s] %s %s %s!", if grant then "🎁 Gifted" else "🗑️ Removed", gearType, displayName, if grant then "->" else "from", target.Name),
					if grant then Color3.fromRGB(84, 245, 148) else Color3.fromRGB(255, 142, 92)
				)
			end

		-- ADMIN / OWNER: PLAYER INVENTORY INSPECTOR, SURGICAL EDIT/DUPLICATE & DELETE (Admin Feature #4)
		elseif action == "InspectInventory" or action == "DeletePlayerItem" or action == "EditPlayerPet" or action == "DuplicatePlayerPet" then
			local requestedUid = tonumber(payload.targetUserId)
			local target = findTargetPlayer(payload)
			if not target then
				if requestedUid and requestedUid > 0 then
					Remotes.Get("NotifyClient"):FireClient(adminPlayer, "Target player must be online to inspect inventory!", Color3.fromRGB(255, 196, 62))
					return
				end
				target = adminPlayer
			end
			local prof = DataService.GetProfile(target)
			if not prof then
				Remotes.Get("NotifyClient"):FireClient(adminPlayer, "Target profile not loaded!", Color3.fromRGB(255, 96, 96))
				return
			end

			if action == "DeletePlayerItem" then
				if target ~= adminPlayer then
					local allowed, err = canModerateTarget(adminPlayer, rank, target)
					if not allowed then
						Remotes.Get("NotifyClient"):FireClient(adminPlayer, tostring(err), Color3.fromRGB(255, 96, 96))
						return
					end
				end
				local itemKind = tostring(payload.itemKind or "")
				local itemUid = tostring(payload.uid or "")
				if itemUid == "" then
					return
				end
				if not DataService.AcquireTransactionLock(target.UserId, { itemUid }) then
					Remotes.Get("NotifyClient"):FireClient(adminPlayer, "Item is busy in a transaction — try again!", Color3.fromRGB(255, 196, 62))
					return
				end
				local removedLabel: string? = nil
				if itemKind == "Pet" and prof.inventoryAnimals[itemUid] then
					local a = prof.inventoryAnimals[itemUid]
					local sp = AnimalConfig.GetById(a.speciesId)
					removedLabel = string.format("[%s] %s", a.mutation, if sp then sp.name else a.speciesId)
					prof.inventoryAnimals[itemUid] = nil
					for idx = #prof.roamingAnimalUids, 1, -1 do
						if prof.roamingAnimalUids[idx] == itemUid then
							table.remove(prof.roamingAnimalUids, idx)
						end
					end
					DataService.ForceDismountIfMatches(target, itemUid)
					DataService.MarkUidConsumed(prof, itemUid)
				elseif itemKind == "Crate" then
					local cr = (if type(prof.crateInventory) == "table" then prof.crateInventory[itemUid] else nil) or prof.pendingCrates[itemUid]
					if cr then
						removedLabel = string.format("[%s] %s Crate", cr.rarity, cr.biomeId)
						if type(prof.crateInventory) == "table" then
							prof.crateInventory[itemUid] = nil
						end
						prof.pendingCrates[itemUid] = nil
						DataService.MarkUidConsumed(prof, itemUid)
					end
				end
				DataService.ReleaseTransactionLock(target.UserId, { itemUid })
				if removedLabel then
					PlotService.RefreshPlotBoardVisuals(target)
					PlotService.BroadcastAllPlotsSync()
					DataService.SyncProfile(target, true)
					task.spawn(DataService.SaveProfile, target, false)
					Remotes.Get("NotifyClient"):FireClient(adminPlayer, string.format("🗑️ Deleted %s (%s) from %s!", removedLabel, string.sub(itemUid, 1, 8), target.Name), Color3.fromRGB(255, 142, 92))
				else
					Remotes.Get("NotifyClient"):FireClient(adminPlayer, "Item UID no longer exists on target!", Color3.fromRGB(255, 196, 62))
				end
			elseif action == "EditPlayerPet" then
				local itemUid = tostring(payload.uid or "")
				local pet = if itemUid ~= "" then prof.inventoryAnimals[itemUid] else nil
				if not pet then
					Remotes.Get("NotifyClient"):FireClient(adminPlayer, "Pet UID no longer exists on target!", Color3.fromRGB(255, 196, 62))
				else
					local sp = AnimalConfig.GetById(pet.speciesId)
					local changedParts = {}
					if payload.sizeRatio ~= nil then
						local rawSz = tonumber(payload.sizeRatio)
						if rawSz and rawSz == rawSz and rawSz < math.huge then
							local clampedSz = math.clamp(rawSz, 0.4, 50.0)
							pet.sizeRatio = math.floor(clampedSz * 100 + 0.5) / 100
							local baseW = if sp then sp.baseWeightKg else 10
							pet.weightKg = math.floor(baseW * math.pow(pet.sizeRatio, 2.2) * 10 + 0.5) / 10
							table.insert(changedParts, string.format("Size=%.2fx", pet.sizeRatio))
						end
					end
					if type(payload.mutation) == "string" and payload.mutation ~= "" then
						local reqMut = payload.mutation
						if (GameConfig.MUTATIONS :: any)[reqMut] ~= nil then
							pet.mutation = reqMut :: Types.AnimalMutation
							table.insert(changedParts, "Mut=" .. reqMut)
						end
					end
					if payload.toggleEquip == true then
						local foundIdx: number? = nil
						for idx, rUid in ipairs(prof.roamingAnimalUids) do
							if rUid == itemUid then
								foundIdx = idx
								break
							end
						end
						if foundIdx then
							table.remove(prof.roamingAnimalUids, foundIdx)
							table.insert(changedParts, "Unequipped")
						else
							local cap = math.max(GameConfig.PEN.STARTING_CAPACITY, math.floor(tonumber(prof.penCapacity) or GameConfig.PEN.STARTING_CAPACITY))
							if #prof.roamingAnimalUids >= cap then
								Remotes.Get("NotifyClient"):FireClient(adminPlayer, string.format("Target pen is full (%d/%d)! Unequip another pet first.", #prof.roamingAnimalUids, cap), Color3.fromRGB(255, 196, 62))
							else
								table.insert(prof.roamingAnimalUids, itemUid)
								table.insert(changedParts, "Equipped")
							end
						end
					end
					if #changedParts > 0 then
						PlotService.RefreshPlotBoardVisuals(target)
						PlotService.BroadcastAllPlotsSync()
						DataService.SyncProfile(target, true)
						task.spawn(DataService.SaveProfile, target, false)
						local summary = table.concat(changedParts, ", ")
						AdminService.LogSecurityEvent("Admin", adminPlayer.Name, string.format("EditPlayerPet %s (%s) on %s: %s", if sp then sp.name else pet.speciesId, string.sub(itemUid, 1, 6), target.Name, summary))
						Remotes.Get("NotifyClient"):FireClient(adminPlayer, string.format("✏️ Updated %s on %s (%s)!", if sp then sp.name else pet.speciesId, target.Name, summary), Color3.fromRGB(84, 245, 148))
					end
				end
			elseif action == "DuplicatePlayerPet" then
				local itemUid = tostring(payload.uid or "")
				local pet = if itemUid ~= "" then prof.inventoryAnimals[itemUid] else nil
				if not pet then
					Remotes.Get("NotifyClient"):FireClient(adminPlayer, "Pet UID no longer exists on target!", Color3.fromRGB(255, 196, 62))
				else
					local sp = AnimalConfig.GetById(pet.speciesId)
					local cloned = PlotService.GrantAnimalToPlayer(target, pet.speciesId, pet.sizeRatio, pet.mutation, {
						originSource = "Admin",
					})
					if cloned then
						AdminService.LogSecurityEvent("Admin", adminPlayer.Name, string.format("Duplicated [%s] %s (%.2fx) on %s", pet.mutation, if sp then sp.name else pet.speciesId, pet.sizeRatio, target.Name))
						Remotes.Get("NotifyClient"):FireClient(adminPlayer, string.format("📋 Duplicated [%s] %s (%.2fx) on %s!", pet.mutation, if sp then sp.name else pet.speciesId, pet.sizeRatio, target.Name), Color3.fromRGB(168, 85, 247))
					end
				end
			end

			-- Always send fresh Inspector snapshot after Inspect or Delete
			local roamingSet: { [string]: boolean } = {}
			for _, rUid in ipairs(prof.roamingAnimalUids) do
				roamingSet[rUid] = true
			end
			local petsSnap = {}
			for uid, a in pairs(prof.inventoryAnimals) do
				local sp = AnimalConfig.GetById(a.speciesId)
				table.insert(petsSnap, {
					uid = uid,
					speciesName = if sp then sp.name else a.speciesId,
					rarity = if sp then sp.rarity else "Common",
					mutation = a.mutation,
					sizeRatio = a.sizeRatio,
					income = AnimalConfig.ComputeIncomePerSec(a),
					isRoaming = roamingSet[uid] == true,
					locked = a.locked == true,
				})
			end
			table.sort(petsSnap, function(a, b)
				return a.income > b.income
			end)
			if #petsSnap > 120 then
				for i = #petsSnap, 121, -1 do
					table.remove(petsSnap, i)
				end
			end
			local cratesSnap = {}
			if type(prof.crateInventory) == "table" then
				for uid, cr in pairs(prof.crateInventory) do
					local spId = tostring(cr.speciesId or "")
					local sp = if spId ~= "" then AnimalConfig.GetById(spId) else nil
					table.insert(cratesSnap, {
						uid = uid,
						rarity = cr.rarity,
						biomeId = cr.biomeId,
						speciesName = if sp then sp.name else spId,
						location = "Backpack",
					})
				end
			end
			for uid, cr in pairs(prof.pendingCrates) do
				local spId = tostring(cr.speciesId or "")
				local sp = if spId ~= "" then AnimalConfig.GetById(spId) else nil
				table.insert(cratesSnap, {
					uid = uid,
					rarity = cr.rarity,
					biomeId = cr.biomeId,
					speciesName = if sp then sp.name else spId,
					location = "Pen",
				})
			end
			table.sort(cratesSnap, function(a, b)
				return GameConfig.GetRarityTier(a.rarity) > GameConfig.GetRarityTier(b.rarity)
			end)
			Remotes.Get("AdminInspectSync"):FireClient(adminPlayer, {
				targetUserId = target.UserId,
				targetName = target.Name,
				coins = prof.coins,
				speedStat = prof.speedStat,
				rebirths = prof.rebirths,
				totalPets = (function() local c = 0; for _ in pairs(prof.inventoryAnimals) do c += 1 end; return c end)(),
				pets = petsSnap,
				crates = cratesSnap,
			})

		-- SUPERADMIN ONLY: GAME PASS GIFT, REMOVE, RESTORE & OFFLINE/CROSS-SERVER REVOKE (Rank 3 / Owner Exclusively)
		elseif
			action == "GiftGamePass"
			or action == "RemoveGamePass"
			or action == "RestoreGamePass"
			or action == "GiftAllGamePasses"
			or action == "RemoveAllGamePasses"
			or action == "RestoreAllGamePasses"
			or action == "RemoveGamePassGlobal"
			or action == "RestoreGamePassGlobal"
		then
			if rank < 3 then
				Remotes.Get("NotifyClient"):FireClient(adminPlayer, "Owner (Superadmin) access required to manage Game Passes!", Color3.fromRGB(255, 96, 96))
				return
			end

			if action == "RemoveGamePassGlobal" or action == "RestoreGamePassGlobal" then
				local revoke = (action == "RemoveGamePassGlobal")
				local rawInput = string.gsub(tostring(payload.targetQuery or ""), "^%s*(.-)%s*$", "%1")
				local passKey = tostring(payload.passKey or "ALL")
				if rawInput == "" then
					Remotes.Get("NotifyClient"):FireClient(adminPlayer, "Masukkan Username atau UserId player target!", Color3.fromRGB(255, 196, 62))
					return
				end

				-- Validate passKey against core pass keys
				local coreKeys = PassManager.GetCorePassKeys()
				local targetKeys: { string } = {}
				if passKey == "ALL" then
					targetKeys = coreKeys
				else
					local validKey = false
					for _, k in ipairs(coreKeys) do
						if k == passKey then
							validKey = true
							break
						end
					end
					if not validKey then
						Remotes.Get("NotifyClient"):FireClient(adminPlayer, "Game Pass tidak valid: " .. passKey, Color3.fromRGB(255, 96, 96))
						return
					end
					targetKeys = { passKey }
				end

				task.spawn(function()
					local resolvedUid: number? = nil
					local resolvedName = rawInput

					-- 1. Check online players in this server first (instant match by UserId or Username/DisplayName)
					local asNum = tonumber(rawInput)
					if asNum and asNum > 0 then
						resolvedUid = math.floor(asNum)
						local pHit = Players:GetPlayerByUserId(resolvedUid)
						if pHit then
							resolvedName = pHit.Name
						end
					else
						local lower = string.lower(rawInput)
						for _, p in ipairs(Players:GetPlayers()) do
							if string.lower(p.Name) == lower or string.lower(p.DisplayName) == lower then
								resolvedUid = p.UserId
								resolvedName = p.Name
								break
							end
						end
					end

					-- 2. Resolve offline username -> UserId via Players API
					if not resolvedUid then
						local okId, fetchedId = pcall(Players.GetUserIdFromNameAsync, Players, rawInput)
						if okId and type(fetchedId) == "number" and fetchedId > 0 then
							resolvedUid = math.floor(fetchedId)
						end
					end
					if resolvedUid and resolvedName == rawInput and tonumber(rawInput) ~= nil then
						local okNm, fetchedName = pcall(Players.GetNameFromUserIdAsync, Players, resolvedUid)
						if okNm and type(fetchedName) == "string" and fetchedName ~= "" then
							resolvedName = fetchedName
						end
					end

					if not resolvedUid or resolvedUid <= 0 then
						if adminPlayer.Parent then
							Remotes.Get("NotifyClient"):FireClient(adminPlayer, "Player tidak ditemukan: " .. rawInput, Color3.fromRGB(255, 96, 96))
						end
						return
					end

					local labelPass = if passKey == "ALL" then "ALL 8 Passes" else passKey
					local localTarget = Players:GetPlayerByUserId(resolvedUid)
					if localTarget then
						-- Player is online in THIS server -> update immediately via PassManager
						if revoke then
							if passKey == "ALL" then
								local ok, count = PassManager.OwnerRemoveAllPasses(localTarget)
								if ok and adminPlayer.Parent then
									Remotes.Get("NotifyClient"):FireClient(adminPlayer, string.format("Removed ALL passes (%d active) from %s", count, localTarget.Name), Color3.fromRGB(255, 142, 92))
								end
								if localTarget ~= adminPlayer then
									Remotes.Get("NotifyClient"):FireClient(localTarget, "Owner removed all active Game Passes from your account.", Color3.fromRGB(255, 112, 92))
								end
							else
								local ok, info = PassManager.OwnerRemovePass(localTarget, passKey)
								if ok and adminPlayer.Parent then
									Remotes.Get("NotifyClient"):FireClient(adminPlayer, string.format("Removed [%s] from %s", info, localTarget.Name), Color3.fromRGB(255, 142, 92))
								end
								if ok and localTarget ~= adminPlayer then
									Remotes.Get("NotifyClient"):FireClient(localTarget, string.format("Owner removed Game Pass: %s from your account.", info), Color3.fromRGB(255, 112, 92))
								end
							end
						else
							if passKey == "ALL" then
								local ok, count = PassManager.OwnerRestoreAllPasses(localTarget)
								if ok and adminPlayer.Parent then
									Remotes.Get("NotifyClient"):FireClient(adminPlayer, string.format("Restored %d revoked pass(es) for %s", count, localTarget.Name), Color3.fromRGB(84, 245, 148))
								end
							else
								local ok, info = PassManager.OwnerRestorePass(localTarget, passKey)
								if ok and adminPlayer.Parent then
									Remotes.Get("NotifyClient"):FireClient(adminPlayer, string.format("Restored [%s] for %s", info, localTarget.Name), Color3.fromRGB(84, 245, 148))
								end
							end
						end
						AdminService.SyncAdminState(nil)
						return
					end

					-- Player is offline or in another server -> update DataStore + publish MessagingService sync!
					local okDs, dsMsg = DataService.UpdateOfflinePassRevocation(resolvedUid, targetKeys, revoke)
					pcall(function()
						MessagingService:PublishAsync(GLOBAL_ADMIN_TOPIC, {
							originJobId = game.JobId,
							action = "RemotePassRevokeSync",
							payload = {
								targetUserId = resolvedUid,
								passKey = passKey,
								revoke = revoke,
							},
						})
					end)
					if adminPlayer.Parent then
						if okDs then
							local verb = if revoke then "Removed" else "Restored"
							Remotes.Get("NotifyClient"):FireClient(
								adminPlayer,
								string.format("%s [%s] for %s (ID %d), synced all servers", verb, labelPass, resolvedName, resolvedUid),
								if revoke then Color3.fromRGB(255, 142, 92) else Color3.fromRGB(84, 245, 148)
							)
						else
							Remotes.Get("NotifyClient"):FireClient(adminPlayer, "Gagal update DataStore offline: " .. tostring(dsMsg), Color3.fromRGB(255, 96, 96))
						end
					end
				end)
				return
			end

			local requestedUid = tonumber(payload.targetUserId)
			local target = findTargetPlayer(payload)
			if not target then
				if requestedUid and requestedUid > 0 then
					Remotes.Get("NotifyClient"):FireClient(adminPlayer, "Target player must be online in this server! (Gunakan kotak Offline/UserId di tab Remove Pass untuk player offline)", Color3.fromRGB(255, 196, 62))
					return
				end
				target = adminPlayer
			end

			if action == "GiftGamePass" then
				local passKey = tostring(payload.passKey or "")
				local ok, info = PassManager.OwnerGiftPass(target, passKey)
				if ok then
					Remotes.Get("NotifyClient"):FireClient(adminPlayer, string.format("Gifted [%s] to %s", info, target.Name), Color3.fromRGB(84, 245, 148))
					if target ~= adminPlayer then
						Remotes.Get("NotifyClient"):FireClient(target, string.format("Owner gifted you Game Pass: %s!", info), Color3.fromRGB(255, 214, 62))
					end
				else
					Remotes.Get("NotifyClient"):FireClient(adminPlayer, tostring(info), Color3.fromRGB(255, 96, 96))
				end
			elseif action == "RemoveGamePass" then
				local passKey = tostring(payload.passKey or "")
				local ok, info = PassManager.OwnerRemovePass(target, passKey)
				if ok then
					Remotes.Get("NotifyClient"):FireClient(adminPlayer, string.format("Removed [%s] from %s", info, target.Name), Color3.fromRGB(255, 142, 92))
					if target ~= adminPlayer then
						Remotes.Get("NotifyClient"):FireClient(target, string.format("Owner removed Game Pass: %s from your account.", info), Color3.fromRGB(255, 112, 92))
					end
				else
					Remotes.Get("NotifyClient"):FireClient(adminPlayer, tostring(info), Color3.fromRGB(255, 96, 96))
				end
			elseif action == "RestoreGamePass" then
				local passKey = tostring(payload.passKey or "")
				local ok, info = PassManager.OwnerRestorePass(target, passKey)
				if ok then
					Remotes.Get("NotifyClient"):FireClient(adminPlayer, string.format("Restored [%s] for %s", info, target.Name), Color3.fromRGB(84, 245, 148))
					if target ~= adminPlayer then
						Remotes.Get("NotifyClient"):FireClient(target, string.format("Owner restored Game Pass: %s.", info), Color3.fromRGB(84, 245, 148))
					end
				else
					Remotes.Get("NotifyClient"):FireClient(adminPlayer, tostring(info), Color3.fromRGB(255, 96, 96))
				end
			elseif action == "GiftAllGamePasses" then
				local ok, count = PassManager.OwnerGiftAllPasses(target)
				if ok then
					Remotes.Get("NotifyClient"):FireClient(adminPlayer, string.format("Gifted all %d Game Passes to %s", count, target.Name), Color3.fromRGB(84, 245, 148))
					if target ~= adminPlayer then
						Remotes.Get("NotifyClient"):FireClient(target, string.format("Owner gifted you all %d Game Passes!", count), Color3.fromRGB(255, 214, 62))
					end
				end
			elseif action == "RemoveAllGamePasses" then
				local ok, count = PassManager.OwnerRemoveAllPasses(target)
				if ok then
					Remotes.Get("NotifyClient"):FireClient(adminPlayer, string.format("Removed %d active Game Pass(es) from %s", count, target.Name), Color3.fromRGB(255, 142, 92))
					if target ~= adminPlayer then
						Remotes.Get("NotifyClient"):FireClient(target, "Owner removed all active Game Passes from your account.", Color3.fromRGB(255, 112, 92))
					end
				end
			elseif action == "RestoreAllGamePasses" then
				local ok, count = PassManager.OwnerRestoreAllPasses(target)
				if ok then
					Remotes.Get("NotifyClient"):FireClient(adminPlayer, string.format("Restored %d revoked Game Pass(es) for %s", count, target.Name), Color3.fromRGB(84, 245, 148))
					if target ~= adminPlayer and count > 0 then
						Remotes.Get("NotifyClient"):FireClient(target, "Owner restored your revoked Game Passes.", Color3.fromRGB(84, 245, 148))
					end
				end
			end

		-- OWNER / ADMIN: COSMETIC OVERHEAD TITLES (Owner Variants, Admin, Alpha Tester, Streamer, Content Creator) & UNDERCOVER HIDE
		elseif action == "SetCustomTitle" or action == "RemoveCustomTitle" or action == "ToggleHideTitle" then
			local target = if rank >= 3 then (findTargetPlayer(payload) or adminPlayer) else adminPlayer
			local prof = DataService.GetProfile(target)
			if not prof then
				Remotes.Get("NotifyClient"):FireClient(adminPlayer, "Target profile not loaded!", Color3.fromRGB(255, 96, 96))
				return
			end
			if action == "SetCustomTitle" then
				if rank < 3 then return end
				local titleId = tostring(payload.titleId or "")
				local def = findDisplayTitleDef(titleId)
				if not def then
					Remotes.Get("NotifyClient"):FireClient(adminPlayer, "Invalid title ID: " .. titleId, Color3.fromRGB(255, 96, 96))
					return
				end
				;(prof :: any).customTitle = def.id
				;(prof :: any).hideTitle = false
				target:SetAttribute("HideOverheadTitle", false)
				AdminService.ApplyCharacterTag(target, nil)
				DataService.SyncProfile(target, true)
				task.spawn(DataService.SaveProfile, target, false)
				AdminService.LogSecurityEvent("Admin", adminPlayer.Name, string.format("SetCustomTitle '%s' -> %s", def.name, target.Name))
				Remotes.Get("NotifyClient"):FireClient(adminPlayer, string.format("👑 Equipped title [%s] on %s!", def.name, target.Name), Color3.fromRGB(84, 245, 148))
				if target ~= adminPlayer then
					Remotes.Get("NotifyClient"):FireClient(target, string.format("👑 Owner granted you the [%s] overhead title!", def.name), Color3.fromRGB(255, 214, 72))
				end
			elseif action == "RemoveCustomTitle" then
				if rank < 3 then return end
				;(prof :: any).customTitle = nil
				AdminService.ApplyCharacterTag(target, nil)
				DataService.SyncProfile(target, true)
				task.spawn(DataService.SaveProfile, target, false)
				AdminService.LogSecurityEvent("Admin", adminPlayer.Name, "Removed custom title from " .. target.Name)
				Remotes.Get("NotifyClient"):FireClient(adminPlayer, "🗑️ Removed custom title from " .. target.Name .. "!", Color3.fromRGB(255, 196, 62))
				if target ~= adminPlayer then
					Remotes.Get("NotifyClient"):FireClient(target, "Your custom overhead title was removed by Owner.", Color3.fromRGB(255, 142, 92))
				end
			elseif action == "ToggleHideTitle" then
				local nextHide = if payload.hide ~= nil then (payload.hide == true) else not ((prof :: any).hideTitle == true)
				;(prof :: any).hideTitle = nextHide
				target:SetAttribute("HideOverheadTitle", nextHide)
				AdminService.ApplyCharacterTag(target, nil)
				DataService.SyncProfile(target, true)
				task.spawn(DataService.SaveProfile, target, false)
				AdminService.LogSecurityEvent("Admin", adminPlayer.Name, string.format("Title visibility on %s: %s", target.Name, if nextHide then "HIDDEN (Undercover)" else "VISIBLE"))
				Remotes.Get("NotifyClient"):FireClient(
					adminPlayer,
					if nextHide then ("🕵️ Title HIDDEN (Undercover mode ON) for " .. target.Name) else ("👁️ Title VISIBLE again for " .. target.Name),
					if nextHide then Color3.fromRGB(56, 189, 248) else Color3.fromRGB(84, 245, 148)
				)
			end

		-- SUPERADMIN ONLY: TITLE ASSIGNMENT & DATA WIPE (Rank 3)
		elseif action == "GrantTitle" or action == "RevokeTitle" or action == "ResetPlayerData" then
			if rank < 3 then
				Remotes.Get("NotifyClient"):FireClient(adminPlayer, "Superadmin (Owner) only!", Color3.fromRGB(255, 96, 96))
				return
			end
			if action == "GrantTitle" then
				local reqTitle = tostring(payload.title or "Admin")
				if reqTitle ~= "Admin" and reqTitle ~= "Owner" then
					return
				end
				local newRank = if reqTitle == "Owner" then 3 else 2
				local targetOnline = findTargetPlayer(payload)
				local tUid = if targetOnline then targetOnline.UserId else tonumber(payload.targetUserId)
				local tName = if targetOnline then targetOnline.Name else tostring(payload.targetUsername or "")
				if not tUid or tName == "" then
					Remotes.Get("NotifyClient"):FireClient(adminPlayer, "Provide valid online Player or UserId + Username!", Color3.fromRGB(255, 196, 62))
					return
				end
				DataService.SetAdminRoleGrant(math.floor(tUid), tName, reqTitle :: any, newRank, adminPlayer.Name)
				if targetOnline then
					refreshRoleCacheForPlayer(targetOnline)
					provisionAdminUI(targetOnline)
					AdminService.ApplyCharacterTag(targetOnline, nil)
					local titleMeta = (AdminConfig.TITLES :: any)[reqTitle]
					Remotes.Get("NotifyClient"):FireAllClients(
						string.format("%s %s was promoted to [%s] by %s!", titleMeta.badgeText, targetOnline.DisplayName, reqTitle, adminPlayer.DisplayName),
						titleMeta.color
					)
				else
					Remotes.Get("NotifyClient"):FireClient(adminPlayer, string.format("Granted %s Title to %s (%d)", reqTitle, tName, math.floor(tUid)), Color3.fromRGB(255, 214, 62))
				end
			elseif action == "RevokeTitle" then
				local tUid = tonumber(payload.targetUserId)
				if not tUid then return end
				tUid = math.floor(tUid)
				for _, entry in ipairs(AdminConfig.ROOT_OWNERS) do
					if entry.userId == tUid then
						Remotes.Get("NotifyClient"):FireClient(adminPlayer, "Cannot revoke Root Owner title.", Color3.fromRGB(255, 96, 96))
						return
					end
				end
				if tUid == game.CreatorId or tUid == adminPlayer.UserId then
					Remotes.Get("NotifyClient"):FireClient(adminPlayer, "Cannot revoke primary Owner title.", Color3.fromRGB(255, 96, 96))
					return
				end
				DataService.RemoveAdminRoleGrant(tUid)
				local targetOnline = Players:GetPlayerByUserId(tUid)
				if targetOnline then
					stripAdminUI(targetOnline)
					refreshRoleCacheForPlayer(targetOnline)
					AdminService.ApplyCharacterTag(targetOnline, nil)
					AdminService.SyncAdminState(targetOnline)
					Remotes.Get("NotifyClient"):FireClient(targetOnline, "Your Admin Title has been removed by Owner.", Color3.fromRGB(255, 96, 96))
				end
				Remotes.Get("NotifyClient"):FireClient(adminPlayer, "Revoked Admin Title for UserId " .. tostring(tUid), Color3.fromRGB(255, 196, 62))
			elseif action == "ResetPlayerData" then
				local target = findTargetPlayer(payload)
				if not target then return end
				local tRec = verifiedRoles[target.UserId]
				if tRec and tRec.isRoot and target ~= adminPlayer then
					Remotes.Get("NotifyClient"):FireClient(adminPlayer, "Cannot reset Root Owner data.", Color3.fromRGB(255, 96, 96))
					return
				end
				-- Auto-save a recovery snapshot right before wiping so accidental resets can be undone!
				saveProfileSnapshotInternal(target, adminPlayer.Name .. " (Auto before Reset)")
				if target:GetAttribute("OnTreadmill") == true then
					target:SetAttribute("OnTreadmill", false)
					Remotes.Get("TreadmillState"):FireClient(target, false, nil)
				end
				target:SetAttribute("IsRidingVehicle", false)
				DataService.ResetProfileData(target)
				PlotService.RefreshPlotBoardVisuals(target)
				PlotService.BroadcastAllPlotsSync()
				AdminService.LogSecurityEvent("Admin", adminPlayer.Name, "ResetPlayerData for " .. target.Name .. " (auto-snapshot saved)")
				Remotes.Get("NotifyClient"):FireClient(adminPlayer, "Reset profile data for " .. target.Name .. " (auto-snapshot saved for Restore)", Color3.fromRGB(255, 196, 62))
			end

		-- OWNER: PROFILE SNAPSHOT BACKUP / RESTORE, TARGETED BOOSTS, PITY FILL & FORCE UNEQUIP (Rank 3)
		elseif action == "SaveProfileSnapshot" then
			local target = findTargetPlayer(payload) or adminPlayer
			if saveProfileSnapshotInternal(target, adminPlayer.Name) then
				AdminService.LogSecurityEvent("Admin", adminPlayer.Name, "Saved profile snapshot for " .. target.Name)
				Remotes.Get("NotifyClient"):FireClient(adminPlayer, "💾 Saved backup snapshot for " .. target.Name .. "!", Color3.fromRGB(56, 189, 248))
			else
				Remotes.Get("NotifyClient"):FireClient(adminPlayer, "Target profile not loaded!", Color3.fromRGB(255, 96, 96))
			end
		elseif action == "RestoreProfileSnapshot" then
			local target = findTargetPlayer(payload) or adminPlayer
			local snap = profileSnapshots[target.UserId]
			local prof = DataService.GetProfile(target)
			if not snap or not prof then
				Remotes.Get("NotifyClient"):FireClient(adminPlayer, "No saved snapshot found for " .. target.Name .. "!", Color3.fromRGB(255, 196, 62))
				return
			end
			local restored = deepCopyValue(snap.data)
			for k in pairs(prof :: any) do
				(prof :: any)[k] = nil
			end
			for k, v in pairs(restored) do
				(prof :: any)[k] = v
			end
			PlotService.RefreshPlotBoardVisuals(target)
			PlotService.BroadcastAllPlotsSync()
			DataService.SyncProfile(target, true)
			task.spawn(DataService.SaveProfile, target, false)
			AdminService.LogSecurityEvent("Admin", adminPlayer.Name, "Restored profile snapshot for " .. target.Name)
			Remotes.Get("NotifyClient"):FireClient(adminPlayer, "♻️ Restored backup snapshot for " .. target.Name .. "!", Color3.fromRGB(84, 245, 148))
			if target ~= adminPlayer then
				Remotes.Get("NotifyClient"):FireClient(target, "An Owner restored your profile from a backup snapshot.", Color3.fromRGB(56, 189, 248))
			end
		elseif action == "ForceUnequipAllPets" then
			local target = findTargetPlayer(payload) or adminPlayer
			local prof = DataService.GetProfile(target)
			if not prof then return end
			local cleared = #prof.roamingAnimalUids
			table.clear(prof.roamingAnimalUids)
			PlotService.RefreshPlotBoardVisuals(target)
			PlotService.BroadcastAllPlotsSync()
			DataService.SyncProfile(target, true)
			task.spawn(DataService.SaveProfile, target, false)
			AdminService.LogSecurityEvent("Admin", adminPlayer.Name, string.format("ForceUnequipAllPets (%d) on %s", cleared, target.Name))
			Remotes.Get("NotifyClient"):FireClient(adminPlayer, string.format("📤 Unequipped all %d pen pets on %s!", cleared, target.Name), Color3.fromRGB(255, 196, 62))
		elseif action == "GivePlayerBoost" then
			local target = findTargetPlayer(payload) or adminPlayer
			local bKey = tostring(payload.boostKey or "Cash2x")
			if bKey ~= "Cash2x" and bKey ~= "Speed2x" and bKey ~= "RainbowMut" then
				Remotes.Get("NotifyClient"):FireClient(adminPlayer, "Invalid boost key: " .. bKey, Color3.fromRGB(255, 96, 96))
				return
			end
			local mins = math.clamp(math.floor(tonumber(payload.durationMinutes) or 30), 1, 480)
			PassManager.GrantPersonalBoost(target, bKey, mins * 60)
			DataService.SyncProfile(target, true)
			AdminService.LogSecurityEvent("Admin", adminPlayer.Name, string.format("GivePlayerBoost %s (%dm) -> %s", bKey, mins, target.Name))
			Remotes.Get("NotifyClient"):FireClient(adminPlayer, string.format("🧪 Granted %s (+%dm) to %s!", bKey, mins, target.Name), Color3.fromRGB(84, 245, 148))
			if target ~= adminPlayer then
				Remotes.Get("NotifyClient"):FireClient(target, string.format("Owner granted you %s Potion for %d min!", bKey, mins), Color3.fromRGB(84, 245, 148))
			end
		elseif action == "SetPlayerPity" then
			local target = findTargetPlayer(payload) or adminPlayer
			local mode = tostring(payload.mode or "Lucky")
			local luckyEvery = math.max(2, tonumber(semiRngPity.luckyEvery) or 10)
			local ultraEvery = math.max(5, tonumber(semiRngPity.ultraEvery) or 25)
			if mode == "Ultra" then
				target:SetAttribute("CratesOpened", ultraEvery - 1)
				Remotes.Get("NotifyClient"):FireClient(adminPlayer, string.format("🌟 Filled Ultra Lucky Pity (%d/%d) for %s!", ultraEvery - 1, ultraEvery, target.Name), Color3.fromRGB(168, 85, 247))
			elseif mode == "GrantLuckyCrate" then
				local sp = AnimalConfig.RollSpeciesForRarity("Legendary", nil)
				PlotService.AddCrateToInventory(target, sp.biomeId, sp.rarity, sp.id, GameConfig.ComputeCrateScale(sp.rarity), { originSource = "Admin", bypassCap = true })
				DataService.SyncProfile(target, true)
				Remotes.Get("NotifyClient"):FireClient(adminPlayer, "🍀 Granted 1x Lucky Crate to " .. target.Name .. "!", Color3.fromRGB(84, 245, 148))
			elseif mode == "GrantUltraCrate" then
				local sp = AnimalConfig.RollSpeciesForRarity("Cosmic", nil)
				PlotService.AddCrateToInventory(target, sp.biomeId, sp.rarity, sp.id, GameConfig.ComputeCrateScale(sp.rarity), { originSource = "Admin", bypassCap = true })
				DataService.SyncProfile(target, true)
				Remotes.Get("NotifyClient"):FireClient(adminPlayer, "🌟 Granted 1x Ultra Lucky Crate to " .. target.Name .. "!", Color3.fromRGB(168, 85, 247))
			else
				target:SetAttribute("CratesOpened", luckyEvery - 1)
				Remotes.Get("NotifyClient"):FireClient(adminPlayer, string.format("🍀 Filled Lucky Pity (%d/%d) for %s!", luckyEvery - 1, luckyEvery, target.Name), Color3.fromRGB(84, 245, 148))
			end
			AdminService.LogSecurityEvent("Admin", adminPlayer.Name, string.format("SetPlayerPity (%s) -> %s", mode, target.Name))

		-- ECONOMY, SPEED & VALUES (Rank 2+)
		elseif action == "GiveCoins" or action == "SetCoins" then
			local target = findTargetPlayer(payload) or adminPlayer
			local prof = DataService.GetProfile(target)
			local rawStr = tostring(payload.amount or "")
			local parsed = FormatUtil.ParsePureInteger(rawStr) or FormatUtil.ParseCompactNumber(rawStr)
			local amt = isFiniteNonNeg(parsed, 1e63)
			if prof and amt then
				prof.coins = if action == "SetCoins" then amt else math.min(1e63, prof.coins + amt)
				DataService.SyncProfile(target)
				PlotService.RefreshPlotBoardVisuals(target)
				task.spawn(DataService.SaveProfile, target, false)
				Remotes.Get("NotifyClient"):FireClient(
					adminPlayer,
					string.format("%s Coins ($%s) -> %s", if action == "SetCoins" then "Set" else "Gave", FormatUtil.Number(amt), target.Name),
					Color3.fromRGB(84, 245, 148)
				)
			elseif not amt then
				Remotes.Get("NotifyClient"):FireClient(adminPlayer, "Nominal Cash tidak valid! Contoh: 100.000 atau 50Dd.", Color3.fromRGB(255, 96, 96))
			end

		elseif action == "GiveSpeed" or action == "SetSpeed" then
			local target = findTargetPlayer(payload) or adminPlayer
			local prof = DataService.GetProfile(target)
			local rawStr = tostring(payload.amount or "")
			local parsed = FormatUtil.ParsePureInteger(rawStr) or FormatUtil.ParseCompactNumber(rawStr)
			local amt = isFiniteNonNeg(parsed, 1e30)
			if prof and amt then
				prof.speedStat = if action == "SetSpeed" then math.floor(amt) else math.min(1e30, prof.speedStat + math.floor(amt))
				DataService.SyncProfile(target)
				PlotService.RefreshPlotBoardVisuals(target)
				Remotes.Get("NotifyClient"):FireClient(
					adminPlayer,
					string.format("%s Speed (%s) -> %s", if action == "SetSpeed" then "Set" else "Added", FormatUtil.Number(amt), target.Name),
					Color3.fromRGB(58, 188, 255)
				)
			elseif not amt then
				Remotes.Get("NotifyClient"):FireClient(adminPlayer, "Nominal Speed tidak valid! Masukkan angka murni.", Color3.fromRGB(255, 96, 96))
			end

		elseif action == "GiveRebirth" or action == "SetRebirth" then
			local target = findTargetPlayer(payload) or adminPlayer
			local prof = DataService.GetProfile(target)
			local parsedReb = FormatUtil.ParsePureInteger(tostring(payload.amount or "1"))
			local val = isFiniteNonNeg(parsedReb or tonumber(payload.amount) or 1, 10000)
			if prof and val then
				if action == "SetRebirth" then
					prof.rebirths = math.floor(val)
				else
					prof.rebirths = math.min(10000, prof.rebirths + math.max(1, math.floor(val)))
				end
				PlotService.RefreshPlotBoardVisuals(target)
				DataService.SyncProfile(target)
				Remotes.Get("NotifyClient"):FireClient(adminPlayer, string.format("%s Rebirths -> #%d!", target.Name, prof.rebirths), Color3.fromRGB(255, 132, 224))
			end

		elseif action == "SetTreadmillLevel" then
			local target = findTargetPlayer(payload) or adminPlayer
			local prof = DataService.GetProfile(target)
			local lvl = math.clamp(math.floor(tonumber(payload.level) or 1), 1, GameConfig.TREADMILL.MAX_LEVEL)
			if prof then
				if target:GetAttribute("OnTreadmill") == true then
					target:SetAttribute("OnTreadmill", false)
					Remotes.Get("TreadmillState"):FireClient(target, false, nil)
				end
				prof.treadmillLevel = lvl
				target:SetAttribute("TreadmillLevel", lvl)
				DataService.SyncProfile(target)
				PlotService.RefreshPlotBoardVisuals(target)
				task.spawn(DataService.SaveProfile, target, false)
				Remotes.Get("NotifyClient"):FireClient(adminPlayer, string.format("%s Treadmill -> Lv.%d!", target.Name, lvl), Color3.fromRGB(58, 188, 255))
			end

		elseif action == "SetCageLevel" then
			local target = findTargetPlayer(payload) or adminPlayer
			local prof = DataService.GetProfile(target)
			if prof then
				local maxAllowedCap = math.max(25, PlotService.GetMaxPenCapacity(target, prof))
				local maxAllowedLv = math.max(13, maxAllowedCap - GameConfig.PEN.STARTING_CAPACITY + 1)
				local lvl = math.clamp(math.floor(tonumber(payload.level) or 1), 1, maxAllowedLv)
				local cap = GameConfig.PEN.STARTING_CAPACITY + lvl - 1
				prof.penUpgradeLevel = lvl
				prof.penCapacity = cap
				local unequipped = PlotService.EnforcePenCapacityLimit(target, prof)
				PlotService.RefreshPlotBoardVisuals(target)
				PlotService.BroadcastAllPlotsSync()
				DataService.SyncProfile(target, true)
				task.spawn(DataService.SaveProfile, target, false)
				local trimMsg = if unequipped > 0
					then string.format(" (Auto-unequipped %d lowest-cash pet%s!)", unequipped, if unequipped > 1 then "s" else "")
					else ""
				Remotes.Get("NotifyClient"):FireClient(
					adminPlayer,
					string.format("%s Cage -> Lv.%d (%d Slots)%s", target.Name, lvl, cap, trimMsg),
					Color3.fromRGB(192, 132, 252)
				)
				if target ~= adminPlayer and unequipped > 0 then
					Remotes.Get("NotifyClient"):FireClient(
						target,
						string.format("Cage resized to Lv.%d (%d Slots) — %d lowest-cash pets returned to Backpack.", lvl, cap, unequipped),
						Color3.fromRGB(255, 198, 72)
					)
				end
			end

		elseif action == "SetPenCapacity" then
			local target = findTargetPlayer(payload) or adminPlayer
			local prof = DataService.GetProfile(target)
			local cap = math.clamp(math.floor(tonumber(payload.capacity) or 20), 8, 25)
			if prof then
				prof.penCapacity = cap
				prof.penUpgradeLevel = math.max(1, cap - GameConfig.PEN.STARTING_CAPACITY + 1)
				local unequipped = PlotService.EnforcePenCapacityLimit(target, prof)
				PlotService.RefreshPlotBoardVisuals(target)
				PlotService.BroadcastAllPlotsSync()
				DataService.SyncProfile(target, true)
				task.spawn(DataService.SaveProfile, target, false)
				local trimMsg = if unequipped > 0
					then string.format(" (Auto-unequipped %d lowest-cash pet%s!)", unequipped, if unequipped > 1 then "s" else "")
					else ""
				Remotes.Get("NotifyClient"):FireClient(
					adminPlayer,
					string.format("%s Pen Capacity -> %d (Lv.%d)%s", target.Name, cap, prof.penUpgradeLevel, trimMsg),
					Color3.fromRGB(192, 132, 252)
				)
				if target ~= adminPlayer and unequipped > 0 then
					Remotes.Get("NotifyClient"):FireClient(
						target,
						string.format("Cage capacity set to %d Slots — %d lowest-cash pets returned to Backpack.", cap, unequipped),
						Color3.fromRGB(255, 198, 72)
					)
				end
			end

		elseif action == "UnlockAll" then
			local target = findTargetPlayer(payload) or adminPlayer
			local prof = DataService.GetProfile(target)
			if prof then
				for _, l in ipairs(LassoConfig) do prof.ownedLassos[l.id] = true end
				prof.equippedLasso = LassoConfig[#LassoConfig].id
				for _, t in ipairs(TrailConfig) do prof.ownedTrails[t.id] = true end
				prof.equippedTrail = TrailConfig[#TrailConfig].id
				for _, v in ipairs(VehicleConfig) do prof.ownedVehicles[v.id] = true end
				prof.equippedVehicle = VehicleConfig[#VehicleConfig].id
				for _, s in ipairs(AnimalConfig.ALL) do
					PlotService.RegisterAnimalDiscovery(prof, s.id, 2.5, "Celestial")
				end
				DataService.SyncProfile(target)
				PlotService.RefreshPlotBoardVisuals(target)
				Remotes.Get("NotifyClient"):FireClient(adminPlayer, "Unlocked all Lassos, Trails, Vehicles & Index for " .. target.Name, Color3.fromRGB(255, 214, 72))
			end

		elseif action == "SpawnAnimal" or action == "GivePet" then
			local target = findTargetPlayer(payload) or adminPlayer
			local spec = AnimalConfig.GetById(tostring(payload.speciesId or "MythicWhiteTiger")) or AnimalConfig.ALL[1]
			local validMut = sanitizeMutation(payload.mutation or "Rainbow")
			local rawSz = tonumber(payload.sizeRatio) or 2.5
			local sizeRatio = if rawSz == rawSz and rawSz < math.huge then math.max(0.4, rawSz) else 2.5
			local animal = PlotService.GrantAnimalToPlayer(target, spec.id, sizeRatio, validMut, {
				originSource = "Admin",
			})
			if animal then
				Remotes.Get("NotifyClient"):FireClient(adminPlayer, string.format("Gave [%s] %s (%.1fx) to %s!", validMut, spec.name, sizeRatio, target.Name), Color3.fromRGB(224, 92, 255))
				if target ~= adminPlayer then
					Remotes.Get("NotifyClient"):FireClient(target, string.format("Admin gave you [%s] %s (%.1fx)!", validMut, spec.name, sizeRatio), Color3.fromRGB(224, 92, 255))
				end
			end

		elseif action == "GiveCrate" then
			local target = findTargetPlayer(payload) or adminPlayer
			local biomeId = tostring(payload.biomeId or "PineWoods")
			local rarity = tostring(payload.rarity or "Legendary") :: Types.AnimalRarity
			local useSpec = payload.useSelectedSpecies == true
			local spec = resolveCrateSpecies(biomeId, rarity, tostring(payload.speciesId or ""), useSpec)
			local customMut = sanitizeMutation(payload.mutation)
			local rawSz = tonumber(payload.sizeRatio)
			local sizeRatio = if type(rawSz) == "number" and rawSz == rawSz and rawSz < math.huge and rawSz > 0 then math.max(0.4, rawSz) else nil
			local crateUid = PlotService.AddCrateToInventory(target, spec.biomeId, spec.rarity, spec.id, nil, {
				customMutation = if customMut ~= "None" then customMut else nil,
				customSizeRatio = sizeRatio,
				originSource = "Admin",
			})
			if crateUid then
				Remotes.Get("NotifyClient"):FireClient(adminPlayer, string.format("Gave [%s] %s Crate (%s) to %s's Inventory!", rarity, biomeId, spec.name, target.Name), Color3.fromRGB(84, 245, 148))
				if target ~= adminPlayer then
					Remotes.Get("NotifyClient"):FireClient(target, string.format("Admin gave you a [%s] %s Crate!", rarity, biomeId), Color3.fromRGB(84, 245, 148))
				end
			end

		elseif action == "GivePenCrate" then
			local target = findTargetPlayer(payload) or adminPlayer
			local biomeId = tostring(payload.biomeId or "PineWoods")
			local rarity = tostring(payload.rarity or "Legendary") :: Types.AnimalRarity
			local useSpec = payload.useSelectedSpecies == true
			local spec = resolveCrateSpecies(biomeId, rarity, tostring(payload.speciesId or ""), useSpec)
			local okAdd = PlotService.AddPendingCrate(target, biomeId, rarity, spec.id)
			if okAdd then
				if payload.instantReady == true then
					local prof = DataService.GetProfile(target)
					if prof then
						local nowUnix = os.time()
						for _, cr in pairs(prof.pendingCrates) do
							if cr.speciesId == spec.id and cr.rarity == rarity then
								cr.unlockAt = nowUnix
							end
						end
						PlotService.BroadcastAllPlotsSync()
						DataService.SyncProfile(target)
					end
				end
				Remotes.Get("NotifyClient"):FireClient(adminPlayer, string.format("Placed Ready [%s] %s Crate (%s) in %s's Pen!", rarity, biomeId, spec.name, target.Name), Color3.fromRGB(84, 245, 148))
			end

		elseif action == "InstantReadyCrates" then
			local target = findTargetPlayer(payload) or adminPlayer
			local prof = DataService.GetProfile(target)
			if prof then
				local nowUnix = os.time()
				local count = 0
				for _, cr in pairs(prof.pendingCrates) do
					if cr.unlockAt > nowUnix then
						cr.unlockAt = nowUnix
						count += 1
					end
				end
				PlotService.RefreshPlotBoardVisuals(target)
				PlotService.BroadcastAllPlotsSync()
				DataService.SyncProfile(target)
				Remotes.Get("NotifyClient"):FireClient(adminPlayer, string.format("Instant-Readied %d Pen crate(s) for %s!", count, target.Name), Color3.fromRGB(250, 204, 21))
			end

		elseif action == "GivePlayerItems" then
			local target = findTargetPlayer(payload) or adminPlayer
			local giveMode = tostring(payload.giveMode or "CrateInv")
			local qty = math.clamp(math.floor(tonumber(payload.quantity) or 1), 1, 25)
			local rarity = tostring(payload.rarity or "Legendary") :: Types.AnimalRarity
			local biomeId = tostring(payload.biomeId or "PineWoods")
			local useSpec = payload.useSelectedSpecies == true
			local customMut = sanitizeMutation(payload.mutation)
			local rawMinR = tonumber(payload.minWeightRatio) or tonumber(payload.sizeRatio) or 1.0
			local rawMaxR = tonumber(payload.maxWeightRatio) or rawMinR
			local minR = if rawMinR == rawMinR and rawMinR < math.huge then math.max(0.45, rawMinR) else 1.0
			local maxR = if rawMaxR == rawMaxR and rawMaxR < math.huge then math.max(minR, rawMaxR) else minR

			local granted = 0
			for _ = 1, qty do
				local szRatio = math.floor((minR + math.random() * (maxR - minR)) * 100 + 0.5) / 100
				local spec = resolveCrateSpecies(biomeId, rarity, tostring(payload.speciesId or ""), useSpec)
				if giveMode == "DirectPet" then
					local animal = PlotService.GrantAnimalToPlayer(target, spec.id, szRatio, customMut, {
						originSource = "Admin",
					})
					if animal then granted += 1 end
				elseif giveMode == "PenCrate" then
					local uid = PlotService.AddCrateToInventory(target, spec.biomeId, spec.rarity, spec.id, GameConfig.ComputeCrateScale(spec.rarity, szRatio), {
						customMutation = if customMut ~= "None" then customMut else nil,
						customSizeRatio = szRatio,
						originSource = "Admin",
					})
					if uid then
						if PlotService.PlaceCrateInPen(target, uid, math.random(-18, 18), math.random(-10, 10)) then
							granted += 1
							if payload.instantReady ~= false then
								local prof = DataService.GetProfile(target)
								if prof and prof.pendingCrates[uid] then
									prof.pendingCrates[uid].unlockAt = os.time()
								end
							end
						else
							granted += 1
						end
					end
				else
					local uid = PlotService.AddCrateToInventory(target, spec.biomeId, spec.rarity, spec.id, GameConfig.ComputeCrateScale(spec.rarity, szRatio), {
						customMutation = if customMut ~= "None" then customMut else nil,
						customSizeRatio = szRatio,
						originSource = "Admin",
					})
					if uid then granted += 1 end
				end
			end
			PlotService.RefreshPlotBoardVisuals(target)
			PlotService.BroadcastAllPlotsSync()
			DataService.SyncProfile(target)
			Remotes.Get("NotifyClient"):FireClient(adminPlayer, string.format("Gave %dx [%s / %s] (%s) to %s!", granted, rarity, customMut, giveMode, target.Name), Color3.fromRGB(84, 245, 148))
			if target ~= adminPlayer then
				Remotes.Get("NotifyClient"):FireClient(target, string.format("Admin gave you %dx [%s] item(s)!", granted, rarity), Color3.fromRGB(84, 245, 148))
			end

		elseif action == "SpawnWorldCrate" then
			if not worldSpawnerCallback then
				Remotes.Get("NotifyClient"):FireClient(adminPlayer, "World spawner not initialized!", Color3.fromRGB(255, 96, 96))
				return
			end
			local biomeId = tostring(payload.biomeId or "PineWoods")
			local rarity = tostring(payload.rarity or "Legendary") :: Types.AnimalRarity
			local speciesArg: string? = nil
			if payload.useSelectedSpecies == true then
				local spec = AnimalConfig.GetById(tostring(payload.speciesId or ""))
				if spec then
					speciesArg = spec.id
				end
			end
			local nearPos: Vector3? = nil
			local spawnNote = biomeId
			if payload.nearAdmin == true and adminPlayer.Character then
				local hrp = adminPlayer.Character:FindFirstChild("HumanoidRootPart")
				if hrp and hrp:IsA("BasePart") then
					local desired = hrp.Position + hrp.CFrame.LookVector * 9
					if desired.Z <= GameConfig.WORLD.SAFE_ZONE_Z_MAX + 12 then
						nearPos = Vector3.new(math.clamp(desired.X, -58, 58), desired.Y, GameConfig.WORLD.SAFE_ZONE_Z_MAX + 16)
						spawnNote = "Safe Zone Gate (Z=" .. tostring(math.round(nearPos.Z)) .. ")"
					else
						nearPos = desired
						spawnNote = "Near You (Z=" .. tostring(math.round(desired.Z)) .. ")"
					end
				end
			end
			local okSpawn = worldSpawnerCallback(biomeId, rarity, speciesArg, nearPos, nil, nil)
			if okSpawn then
				Remotes.Get("NotifyClient"):FireClient(adminPlayer, string.format("Spawned %s crate -> %s!", rarity, spawnNote), Color3.fromRGB(84, 245, 148))
			else
				Remotes.Get("NotifyClient"):FireClient(adminPlayer, "World crate spawn failed!", Color3.fromRGB(255, 96, 96))
			end

		elseif action == "SetServerLock" then
			local nextLock = payload.locked == true
			local customReason = string.gsub(tostring(payload.reason or ""), "^%s*(.-)%s*$", "%1")
			serverLocked = nextLock
			if customReason ~= "" then
				serverLockReason = string.sub(customReason, 1, 120)
			end
			AdminService.LogSecurityEvent("Admin", adminPlayer.Name, string.format("ServerLock -> %s", if serverLocked then "LOCKED" else "UNLOCKED"))
			Remotes.Get("NotifyClient"):FireClient(
				adminPlayer,
				if serverLocked then ("🔒 Server LOCKED for non-admins!") else ("🔓 Server UNLOCKED!"),
				if serverLocked then Color3.fromRGB(255, 168, 48) else Color3.fromRGB(84, 245, 148)
			)

		elseif action == "InspectOfflineProfile" then
			local targetId = tonumber(payload.targetUserId)
			if not targetId or targetId <= 0 then
				Remotes.Get("NotifyClient"):FireClient(adminPlayer, "Provide a valid positive UserId!", Color3.fromRGB(255, 96, 96))
				return
			end
			targetId = math.floor(targetId)
			task.spawn(function()
				local data, statusOrErr = DataService.InspectOfflineProfile(targetId)
				if not data then
					Remotes.Get("NotifyClient"):FireClient(adminPlayer, tostring(statusOrErr or "Lookup failed"), Color3.fromRGB(255, 96, 96))
					return
				end
				local isBanned, banReason = DataService.CheckBan(targetId)
				local roleGrant = DataService.GetAdminRoleGrantByUserId(targetId)
				local petsCount, cratesCount = 0, 0
				local petsSnap = {}
				if type(data.inventoryAnimals) == "table" then
					for uid, a in pairs(data.inventoryAnimals) do
						petsCount += 1
						if #petsSnap < 25 and type(a) == "table" then
							local sp = AnimalConfig.GetById(tostring(a.speciesId or ""))
							local inc = if sp then AnimalConfig.ComputeIncomePerSec({
								uid = uid,
								speciesId = sp.id,
								sizeRatio = tonumber(a.sizeRatio) or 1,
								weightKg = tonumber(a.weightKg) or sp.baseWeightKg,
								mutation = tostring(a.mutation or "None") :: any,
								locked = a.locked == true,
								acquiredAt = 0,
							}) else 0
							table.insert(petsSnap, {
								uid = uid,
								speciesName = if sp then sp.name else tostring(a.speciesId or "Pet"),
								rarity = if sp then sp.rarity else "Common",
								mutation = tostring(a.mutation or "None"),
								sizeRatio = tonumber(a.sizeRatio) or 1,
								income = inc,
								isRoaming = false,
								locked = a.locked == true,
							})
						end
					end
				end
				if type(data.crateInventory) == "table" then
					for _ in pairs(data.crateInventory) do cratesCount += 1 end
				end
				if type(data.pendingCrates) == "table" then
					for _ in pairs(data.pendingCrates) do cratesCount += 1 end
				end
				local resolvedName = "UserId " .. tostring(targetId)
				pcall(function()
					resolvedName = Players:GetNameFromUserIdAsync(targetId)
				end)
				Remotes.Get("AdminInspectSync"):FireClient(adminPlayer, {
					isOffline = (statusOrErr == "OFFLINE"),
					targetUserId = targetId,
					targetName = resolvedName .. (if statusOrErr == "OFFLINE" then " [OFFLINE]" else " [ONLINE]"),
					coins = tonumber(data.coins) or 0,
					speedStat = tonumber(data.speedStat) or 0,
					rebirths = tonumber(data.rebirths) or 0,
					totalPets = petsCount,
					totalCrates = cratesCount,
					isBanned = isBanned,
					banReason = banReason or "",
					roleTitle = if roleGrant then roleGrant.title else "Player",
					pets = petsSnap,
					crates = {},
				})
				AdminService.LogSecurityEvent("Admin", adminPlayer.Name, string.format("Inspected %s (%d)", statusOrErr or "OFFLINE", targetId))
			end)

		elseif action == "WipeOfflineProfile" then
			local targetId = tonumber(payload.targetUserId)
			if not targetId or targetId <= 0 then
				Remotes.Get("NotifyClient"):FireClient(adminPlayer, "Provide a valid positive UserId!", Color3.fromRGB(255, 96, 96))
				return
			end
			targetId = math.floor(targetId)
			if targetId == adminPlayer.UserId or (game.CreatorType == Enum.CreatorType.User and targetId == game.CreatorId) then
				Remotes.Get("NotifyClient"):FireClient(adminPlayer, "Cannot wipe self or Game Creator!", Color3.fromRGB(255, 96, 96))
				return
			end
			for _, entry in ipairs(AdminConfig.ROOT_OWNERS) do
				if entry.userId == targetId then
					Remotes.Get("NotifyClient"):FireClient(adminPlayer, "Cannot wipe Root Owner!", Color3.fromRGB(255, 96, 96))
					return
				end
			end
			local alsoBan = payload.alsoBan == true
			task.spawn(function()
				local targetOnline = Players:GetPlayerByUserId(targetId)
				local okWipe, msgWipe = false, ""
				if targetOnline then
					DataService.ResetProfileData(targetOnline)
					PlotService.RefreshPlotBoardVisuals(targetOnline)
					PlotService.BroadcastAllPlotsSync()
					okWipe, msgWipe = true, "Online player profile wiped!"
				else
					okWipe, msgWipe = DataService.WipeOfflineProfile(targetId)
				end
				if alsoBan then
					DataService.BanUser(targetId, 0, "Account wiped & permanently banned by Owner", adminPlayer.Name)
				end
				if okWipe then
					AdminService.LogSecurityEvent("Admin", adminPlayer.Name, string.format("Wiped profile %d%s", targetId, if alsoBan then " (+PERM BAN)" else ""))
				end
				Remotes.Get("NotifyClient"):FireClient(
					adminPlayer,
					string.format("Wipe %d: %s%s", targetId, msgWipe, if alsoBan then " + Banned!" else ""),
					if okWipe then Color3.fromRGB(84, 245, 148) else Color3.fromRGB(255, 96, 96)
				)
				AdminService.SyncAdminState(adminPlayer)
			end)

		elseif action == "ToggleSelfTool" then
			local key = tostring(payload.tool or "")
			if rank < 3 and not ADMIN_RANK2_ALLOWED_SELF_TOOLS[key] then
				Remotes.Get("NotifyClient"):FireClient(adminPlayer, "Owner (Superadmin) access required for tool: " .. key, Color3.fromRGB(255, 96, 96))
				return
			end
			selfTools[adminPlayer.UserId] = selfTools[adminPlayer.UserId] or { godMode = false, instantPull = false, instantUnbox = false, superSpeed = false, invisible = false }
			local st = selfTools[adminPlayer.UserId]
			if (st :: any)[key] ~= nil then
				local newState = not ((st :: any)[key] == true)
				;(st :: any)[key] = newState
				adminPlayer:SetAttribute("AdminGodMode", st.godMode)
				adminPlayer:SetAttribute("AdminSuperSpeed", st.superSpeed)
				adminPlayer:SetAttribute("AdminInstantUnbox", st.instantUnbox)
				adminPlayer:SetAttribute("AdminInvisible", st.invisible)
				if key == "superSpeed" and adminPlayer.Character then
					local hum = adminPlayer.Character:FindFirstChildOfClass("Humanoid")
					if hum then
						hum.WalkSpeed = if newState then 140 else GameConfig.SPEED.BASE_WALK_SPEED
					end
					if not newState then
						DataService.SyncProfile(adminPlayer, true)
					end
				elseif key == "invisible" then
					applyInvisibilityToCharacter(adminPlayer, newState)
				end
				Remotes.Get("NotifyClient"):FireClient(
					adminPlayer,
					string.format("%s: %s", key, if newState then "ENABLED" else "DISABLED"),
					if newState then Color3.fromRGB(84, 245, 148) else Color3.fromRGB(148, 163, 184)
				)
			end
		else
			local handled, relayAll = applyGlobalAdminAction(action, payload, adminPlayer, rank, false)
			if rank >= 3 and handled and relayAll and tostring(payload.scope or "") == "AllServers" then
				task.spawn(function()
					pcall(function()
						MessagingService:PublishAsync(GLOBAL_ADMIN_TOPIC, {
							originJobId = game.JobId,
							action = action,
							payload = payload,
							adminName = adminPlayer.DisplayName,
						})
					end)
				end)
			end
		end

		AdminService.SyncAdminState(nil)
	end)

	PromoCodeService.SetOnCodesChangedHook(function()
		AdminService.SyncAdminState(nil)
	end)

	local lastTagStateByUid: { [number]: string } = {}
	DataService.RegisterProfileSyncHook(function(player: Player, prof: Types.PlayerProfileSchema)
		local tagKey = tostring((prof :: any).customTitle or "") .. "|" .. tostring((prof :: any).hideTitle == true)
		if lastTagStateByUid[player.UserId] ~= tagKey then
			lastTagStateByUid[player.UserId] = tagKey
			player:SetAttribute("HideOverheadTitle", (prof :: any).hideTitle == true)
			if player.Character and player.Character.Parent then
				AdminService.ApplyCharacterTag(player, player.Character)
			end
		end
		if type(prof.ownerCosmetics) == "table" then
			local clean = OwnerVfxCatalog.SanitizeConfig(prof.ownerCosmetics)
			local prev = activePlayerCosmetics[player.UserId]
			local changed = (prev == nil)
				or prev.auraId ~= clean.auraId
				or prev.eyeId ~= clean.eyeId
				or prev.colorMode ~= clean.colorMode
				or prev.primaryHex ~= clean.primaryHex
				or prev.secondaryHex ~= clean.secondaryHex
				or prev.intensity ~= clean.intensity
			activePlayerCosmetics[player.UserId] = clean
			if changed and player.Character and player.Character.Parent then
				local tools = selfTools[player.UserId]
				local isInv = (tools ~= nil and tools.invisible == true)
				OwnerVfxCatalog.ApplyToCharacter(player.Character, clean, isInv)
			end
		end
	end)

	Players.PlayerRemoving:Connect(function(player)
		selfTools[player.UserId] = nil
		verifiedRoles[player.UserId] = nil
		activePlayerCosmetics[player.UserId] = nil
		lastTagStateByUid[player.UserId] = nil
		local prefix = tostring(player.UserId) .. ":"
		for k in pairs(commandCooldowns) do
			if string.sub(k, 1, #prefix) == prefix then
				commandCooldowns[k] = nil
			end
		end
		task.defer(function()
			AdminService.SyncAdminState(nil)
		end)
	end)

	-- 1-second server ticker: expires finished Admin Abuse events, refreshes economy/attributes, and syncs live buff timers
	task.spawn(function()
		local lastServerLuckActive = PassManager.GetServerLuckRemainingSeconds() > 0
		local syncTick = 0
		while true do
			task.wait(1)
			local unixNow = os.time()
			local anyExpired = false
			local hasActiveTimed = false
			for eventId, exp in pairs(activeEvents) do
				if unixNow >= exp then
					activeEvents[eventId] = nil
					activeEventDurations[eventId] = nil
					anyExpired = true
				else
					hasActiveTimed = true
				end
			end

			if activeWeather ~= "Clear" and activeWeatherEndsAt > 0 and unixNow >= activeWeatherEndsAt then
				local finishedWeather = activeWeather
				advanceWeatherLifecycle("Clear", 0)
				BadgeAwardService.OnWeatherCompleted(finishedWeather)
				anyExpired = true
			elseif activeWeather ~= "Clear" and activeWeatherEndsAt > unixNow then
				hasActiveTimed = true
			end

			local serverLuckNow = PassManager.GetServerLuckRemainingSeconds() > 0
			local serverLuckChanged = (serverLuckNow ~= lastServerLuckActive)
			lastServerLuckActive = serverLuckNow
			if serverLuckNow then
				hasActiveTimed = true
			end

			syncTick += 1
			if anyExpired then
				syncEventWorldAttributes()
				refreshAllPlayersEconomy()
				AdminService.BroadcastActiveBuffs(nil)
				AdminService.SyncAdminState(nil)
			elseif serverLuckChanged or (hasActiveTimed and syncTick % 5 == 0) then
				AdminService.BroadcastActiveBuffs(nil)
				AdminService.SyncAdminState(nil)
			end
		end
	end)
end

return AdminService
