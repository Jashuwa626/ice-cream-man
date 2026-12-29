--!strict

const DriverRotation = require("./DriverRotation")

local Module = {}

--[[
	Returns the place in the list of the map beginners play next, or nil when
	somebody there is no beginner. The steps are how many beginner games each
	player has behind them, false for everybody else. A group goes at the pace of
	its newest player.
]]
function Module.getBeginnerMap(steps: { number | false }, mapCount: number): number?
	local newest = math.huge
	for _, step in steps do
		if typeof(step) ~= "number" or step >= mapCount then
			return nil
		end
		newest = math.min(newest, step)
	end
	return if newest < math.huge then newest + 1 else nil
end

--[[
	Picks a random map among the ones shown least, and never the last one again.
	The roll is from 0 up to 1.
]]
function Module.pick(
	mapCount: number,
	last: number?,
	timesShown: { [number]: number? },
	roll: number
): number
	local candidates: { number } = {}
	for index = 1, mapCount do
		if index ~= last then
			table.insert(candidates, index)
		end
	end
	return DriverRotation.pick(candidates, timesShown, roll) or 1
end

return Module
