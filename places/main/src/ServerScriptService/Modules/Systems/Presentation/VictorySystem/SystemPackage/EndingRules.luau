--!strict

export type Ending =
	"Parade" -- the runners march out of the castle with the prize
	| "TruckFall" -- the truck blows up, and the boss drops out of the sky beside it
	| "DanceBattle" -- the truck against its boss
	| "RunnersFall" -- the boss's last attack

const RUNNER_WINS: { [string]: boolean? } = { GoldenScoop = true, DriverDefeated = true }
const DRIVER_WINS: { [string]: boolean? } = { RunnersDown = true, TimeUp = true }

local Module = {}

-- How long every scene of an outcome lasts, with its fades.
Module.RunnerWinSeconds = 15
Module.DriverWinSeconds = 14.4
-- The driver left, so there is nobody to beat.
Module.PlainSeconds = 4

--[[
	Returns the scene that somebody on a side sees after a match. Whoever only watched
	sees the winners.
]]
function Module.choose(outcome: unknown, side: unknown): Ending?
	if typeof(outcome) ~= "string" then
		return nil
	elseif RUNNER_WINS[outcome] then
		return if side == "Driver" then "TruckFall" else "Parade"
	elseif DRIVER_WINS[outcome] then
		return if side == "Runner" then "RunnersFall" else "DanceBattle"
	end
	return nil
end

function Module.getSeconds(outcome: unknown): number
	if typeof(outcome) ~= "string" then
		return Module.PlainSeconds
	elseif RUNNER_WINS[outcome] then
		return Module.RunnerWinSeconds
	end
	return if DRIVER_WINS[outcome] then Module.DriverWinSeconds else Module.PlainSeconds
end

return Module
