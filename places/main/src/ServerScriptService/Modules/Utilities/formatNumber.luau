--!strict

--[[
	Writes a whole number with a comma between thousands.
]]
local function formatNumber(value: number): string
	local digits = string.format("%d", value)
	local grouped = string.gsub(string.reverse(digits), "(%d%d%d)", "%1,")
	return (string.gsub(string.reverse(grouped), "^,", ""))
end

return formatNumber
