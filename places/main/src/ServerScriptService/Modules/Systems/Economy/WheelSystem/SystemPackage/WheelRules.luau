--!strict

-- Shared by the server, which spins, and the panel, which draws the wheel.
-- Spins are only ever earned and never cost coins or Robux. Roblox bans betting of
-- every kind, play money included, so keep it that way.

-- Coins on each slice, clockwise. All slices are equally likely, so the wheel is its
-- own table of odds.
const SLICES = { 1000, 50, 150, 100, 250, 50, 100, 500, 50, 150, 100, 100 }
const WAIT_SECONDS = 10 * 60
const MOST_SAVED = 5

local Module = {}

Module.Slices = SLICES
Module.SpinSeconds = 4.2

-- Marks of a wallet, which only grow.
Module.TimeMark = "WheelAt" -- Unix time of the last spin that waiting gave
Module.EarnedMark = "WheelEarned"
Module.UsedMark = "WheelUsed"

--[[
	Returns the seconds until waiting gives the next spin. A new player has one.
]]
function Module.getWait(lastAt: number?, now: number): number
	return if lastAt then math.max(lastAt + WAIT_SECONDS - now, 0) else 0
end

--[[
	Returns how many spins from finished games are left.
]]
function Module.getSaved(earned: number?, used: number?): number
	return math.max((earned or 0) - (used or 0), 0)
end

--[[
	Whether a finished game adds a spin, or there are plenty waiting.
]]
function Module.canEarn(earned: number?, used: number?): boolean
	return Module.getSaved(earned, used) < MOST_SAVED
end

return Module
