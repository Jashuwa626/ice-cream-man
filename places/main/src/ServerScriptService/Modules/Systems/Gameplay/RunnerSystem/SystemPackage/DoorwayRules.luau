--!strict

-- Studs from the truck to a doorway somebody is behind.
const BLOCKING_GAP = 10
const LOITERING_GAP = 24
-- How long the truck may stay that close. Driving by takes less than either.
const BLOCKING_SECONDS = 1
const LOITERING_SECONDS = 3.5
const RECOVERY_SECONDS = 5
const WARNING = 0.45

local Module = {}

-- A truck that comes right back is pushed sooner.
Module.PatienceAfterPush = 0.4

--[[
	Returns how used up the patience with a truck at a doorway is, from 0 to 1, after
	some more seconds at a distance from it.
]]
function Module.getPatience(patience: number, gap: number, seconds: number): number
	local rate = if gap < BLOCKING_GAP
		then 1 / BLOCKING_SECONDS
		elseif gap < LOITERING_GAP then 1 / LOITERING_SECONDS
		else -1 / RECOVERY_SECONDS
	return math.clamp(patience + rate * seconds, 0, 1)
end

function Module.isWarned(patience: number, gap: number): boolean
	return patience > WARNING and gap < LOITERING_GAP
end

return Module
