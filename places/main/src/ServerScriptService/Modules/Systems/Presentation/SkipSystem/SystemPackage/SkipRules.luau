--!strict

local Module = {}

Module.RemoteName = "SkipScene"
-- On a player who has skipped the scene that is on.
Module.SkippedAttribute = "HasSkipped"
-- Long enough that a jump or a stray tap skips nothing.
Module.HoldSeconds = 0.8

--[[
	Whether a scene ends early, by who in it has skipped. One alone never waits for
	anybody, and nobody misses it because of somebody else.
]]
function Module.isSkipped(votes: { boolean }): boolean
	return #votes > 0 and not table.find(votes, false)
end

return Module
