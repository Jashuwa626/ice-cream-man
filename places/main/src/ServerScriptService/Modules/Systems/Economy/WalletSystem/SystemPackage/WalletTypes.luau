--!strict

export type Price = {
	Coins: number,
	Robux: number?, -- what the pass costs, so keep the two the same
	GamePassId: number?, -- nil until the pass exists on Roblox
}

local Module = {}

--[[
	Returns what an item costs in Robux, or nil while no pass sells it.
]]
function Module.getRobux(price: Price?): number?
	return if price and price.GamePassId then price.Robux else nil
end

return Module
