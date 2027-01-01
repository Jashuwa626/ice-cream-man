--!strict

-- Shared by the server, which decides, and the shop, which counts down.

const OpnEconomy =
	require("@game/ServerScriptService/Modules/Systems/Core/OpnSystem/SystemPackage/OpnEconomy")

local Module = {}

-- The marks a wallet keeps, as Unix times: the last free box, and the last game played to
-- its end.
Module.Mark = "FreeBox"
Module.FinishedMark = "FinishedAt"

--[[
	Returns how many seconds are left until the next free box. A player who never
	opened one has none to wait.
]]
function Module.getWait(openedAt: number?, now: number): number
	return if openedAt then math.max(openedAt + OpnEconomy.BoxSeconds - now, 0) else 0
end

--[[
	Whether a player finished a game since their last free box. Only waiting gives none.
]]
function Module.hasPlayed(openedAt: number?, finishedAt: number?): boolean
	return finishedAt ~= nil and finishedAt > (openedAt or 0)
end

function Module.isReady(openedAt: number?, finishedAt: number?, now: number): boolean
	return Module.hasPlayed(openedAt, finishedAt) and Module.getWait(openedAt, now) <= 0
end

return Module
