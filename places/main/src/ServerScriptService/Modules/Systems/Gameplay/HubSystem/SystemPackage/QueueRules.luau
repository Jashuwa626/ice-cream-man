--!strict

const FULL_COUNTDOWN = 30
const SHORT_COUNTDOWN = 10
const LATE_JOIN_SECONDS = 25

local Module = {}

Module.LateJoinSeconds = LATE_JOIN_SECONDS

--[[
	Returns the longest the ring's countdown may still run. Players outside the
	ring earn the others a longer wait, and with nobody left to wait for it is
	short.
]]
function Module.getCountdown(queued: number, inHub: number): number
	return if queued >= inHub then SHORT_COUNTDOWN else FULL_COUNTDOWN
end

--[[
	Whether somebody who steps into the ring mid-round gets to play right away.
	Early on there is always room. Later they need a bot to take over from, and
	a player who already had a turn waits for the next round.
]]
function Module.canJoinLate(secondsIn: number, hasBot: boolean, hasPlayed: boolean): boolean
	return not hasPlayed and (hasBot or secondsIn <= LATE_JOIN_SECONDS)
end

return Module
