--!strict
local Format = {}

local SUFFIX = { { 1e15, "Q" }, { 1e12, "T" }, { 1e9, "B" }, { 1e6, "M" }, { 1e3, "K" } }

local function trim(x: number): string
	local s = string.format("%.1f", math.floor(x * 10) / 10)
	return (string.gsub(s, "%.0$", ""))
end

function Format.short(n: number): string
	if n < 0 then
		return "-" .. Format.short(-n)
	end
	for _, pair in SUFFIX do
		if n >= pair[1] then
			return trim(n / pair[1]) .. pair[2]
		end
	end
	return tostring(math.floor(n))
end

return Format
