--!strict

-- Shared by the server, which decides, and the shop, which counts down.
const WAIT_SECONDS = 30 * 60

local Module = {}

-- The mark a wallet keeps for the last free box, as Unix time.
Module.Mark = "FreeBox"

--[[
	Returns how many seconds are left until the next free box. A player who never
	opened one has none to wait.
]]
function Module.getWait(openedAt: number?, now: number): number
	return if openedAt then math.max(openedAt + WAIT_SECONDS - now, 0) else 0
end

return Module
