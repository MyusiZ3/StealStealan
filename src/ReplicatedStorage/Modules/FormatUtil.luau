--!strict
-- FormatUtil.luau
-- Compact number formatting (K .. Dc .. Vg) and parser for Admin inputs

local FormatUtil = {}

local SUFFIXES = { "", "K", "M", "B", "T", "Qa", "Qi", "Sx", "Sp", "Oc", "No", "Dc", "Ud", "Dd", "Td", "Qad", "Qid", "Sxd", "Spd", "Ocd", "Nod", "Vg" }

local SUFFIX_MAP: { [string]: number } = {}
for i, suf in ipairs(SUFFIXES) do
	if suf ~= "" then
		SUFFIX_MAP[string.lower(suf)] = 10 ^ ((i - 1) * 3)
	end
end

function FormatUtil.Number(value: number): string
	if value ~= value then
		return "0"
	end
	if value == math.huge then
		return "INF"
	end
	local neg = value < 0
	local absVal = math.abs(value)
	if absVal < 1000 then
		return (if neg then "-" else "") .. tostring(math.floor(absVal + 0.5))
	end
	local tier = math.floor(math.log10(absVal) / 3)
	tier = math.clamp(tier, 1, #SUFFIXES - 1)
	local scaled = absVal / (10 ^ (tier * 3))
	if scaled >= 999.95 and tier < #SUFFIXES - 1 then
		tier += 1
		scaled = absVal / (10 ^ (tier * 3))
	end
	local str: string
	if scaled >= 100 then
		str = string.format("%.0f%s", scaled, SUFFIXES[tier + 1])
	elseif scaled >= 10 then
		str = string.format("%.1f%s", scaled, SUFFIXES[tier + 1])
	else
		str = string.format("%.2f%s", scaled, SUFFIXES[tier + 1])
	end
	return if neg then "-" .. str else str
end

function FormatUtil.Multiplier(value: number): string
	if value ~= value then
		return "1"
	end
	local absVal = math.abs(value)
	if absVal >= 1000 then
		return FormatUtil.Number(value)
	end
	local roundedInt = math.floor(value + 0.5)
	if math.abs(value - roundedInt) < 0.005 then
		return tostring(roundedInt)
	end
	local twoDec = string.format("%.2f", value)
	twoDec = string.gsub(twoDec, "%.?0+$", "")
	return twoDec
end

function FormatUtil.WithThousandDots(raw: string | number): string
	local digits: string
	if type(raw) == "number" then
		if raw ~= raw or raw == math.huge or raw == -math.huge then
			return "0"
		end
		digits = string.format("%.0f", math.max(0, math.floor(raw + 0.5)))
	else
		digits = string.gsub(tostring(raw), "%D+", "")
	end
	if digits == "" then
		return ""
	end
	digits = string.gsub(digits, "^0+(%d)", "%1")
	local rev = string.reverse(digits)
	local grouped = string.gsub(rev, "(%d%d%d)", "%1.")
	grouped = string.gsub(grouped, "%.$", "")
	return string.reverse(grouped)
end

function FormatUtil.Weight(kg: number): string
	if type(kg) ~= "number" or kg ~= kg then
		return "0.0"
	end
	if kg == math.huge then
		return "INF"
	end
	local absKg = math.max(0, kg)
	if absKg >= 1000 then
		return FormatUtil.WithThousandDots(math.floor(absKg + 0.5))
	end
	return string.format("%.1f", absKg)
end

function FormatUtil.ParsePureInteger(raw: string): number?
	local cleaned = string.gsub(tostring(raw or ""), "[%s%.,_]+", "")
	if cleaned == "" or string.match(cleaned, "^%d+$") == nil then
		return nil
	end
	return tonumber(cleaned)
end

function FormatUtil.ParseCompactNumber(raw: string): number?
	local trimmed = string.gsub(tostring(raw or ""), "%s+", "")
	if trimmed == "" then
		return nil
	end
	-- Support Indonesian/EU thousand-dot integers like "100.000" or "250.000.000.000"
	if string.match(trimmed, "^[%d%.]+$") ~= nil then
		local noDots, dotCount = string.gsub(trimmed, "%.", "")
		if dotCount >= 2 or string.match(trimmed, "^%d%d?%d?%.%d%d%d$") ~= nil then
			return tonumber(noDots)
		end
	end
	local direct = tonumber(trimmed)
	if direct then
		return direct
	end
	local numPart, suffixPart = string.match(trimmed, "^([%d%.]+)([A-Za-z]+)$")
	if not numPart or not suffixPart then
		return nil
	end
	local base = tonumber(numPart)
	local mult = SUFFIX_MAP[string.lower(suffixPart)]
	if base and mult then
		return base * mult
	end
	return nil
end

function FormatUtil.Time(seconds: number): string
	local s = math.max(0, math.floor(seconds))
	local hrs = math.floor(s / 3600)
	local mins = math.floor((s % 3600) / 60)
	local rem = s % 60
	if hrs > 0 then
		return string.format("%dh %02dm", hrs, mins)
	elseif mins > 0 then
		return string.format("%dm %02ds", mins, rem)
	end
	return string.format("%ds", rem)
end

return FormatUtil
