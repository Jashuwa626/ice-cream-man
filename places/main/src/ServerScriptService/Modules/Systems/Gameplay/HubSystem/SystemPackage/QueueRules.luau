--!strict

const FULL_COUNTDOWN = 30
const SHORT_COUNTDOWN = 10
const NEWCOMER_COUNTDOWN = 2
const LATE_JOIN_SECONDS = 25
-- Late enough into a match, the next one comes sooner than a real first game would.
const NEWCOMER_JOIN_SECONDS = 120

local Module = {}

Module.LateJoinSeconds = LATE_JOIN_SECONDS

--[[
	Returns the longest the ring's countdown may still run. Players outside the
	ring earn the others a longer wait, and with nobody left to wait for it is
	short. Somebody's very first game starts almost at once.
]]
function Module.getCountdown(queued: number, inHub: number, hasNewcomer: boolean): number
	if hasNewcomer then
		return NEWCOMER_COUNTDOWN
	end
	return if queued >= inHub then SHORT_COUNTDOWN else FULL_COUNTDOWN
end

--[[
	Whether somebody who steps into the ring mid-round gets to play right away.
	Early on there is always room. Later they need a bot to take over from, and
	a player who already had a turn waits for the next round. Newcomers get in
	without a bot for longer, since waiting is no way to meet a game.
]]
function Module.canJoinLate(
	secondsIn: number,
	hasBot: boolean,
	hasPlayed: boolean,
	isNewcomer: boolean
): boolean
	local latest = if isNewcomer then NEWCOMER_JOIN_SECONDS else LATE_JOIN_SECONDS
	return not hasPlayed and (hasBot or secondsIn <= latest)
end

return Module
