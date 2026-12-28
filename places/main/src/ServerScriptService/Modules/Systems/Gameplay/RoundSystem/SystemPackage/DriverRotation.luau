--!strict

local Module = {}

--[[
	Picks the next driver at random among the candidates who have driven least,
	so nobody drives twice before everybody has driven once. A higher roll, from
	0 up to 1, picks a later candidate.
]]
function Module.pick<T>(candidates: { T }, timesDriven: { [T]: number? }, roll: number): T?
	local fewest = math.huge
	for _, candidate in candidates do
		fewest = math.min(fewest, timesDriven[candidate] or 0)
	end
	local eligible: { T } = {}
	for _, candidate in candidates do
		if (timesDriven[candidate] or 0) == fewest then
			table.insert(eligible, candidate)
		end
	end
	return eligible[math.floor(roll * #eligible) + 1]
end

return Module
