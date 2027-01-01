--!strict

--[[
	Returns the OPN Coins a player has in all games together, or nil while they are
	still on the way.
]]
local function getBalance(player: Player): number?
	local coins = player:GetAttribute("OpnCoins")
	local isKnown = player:GetAttribute("OpnState") ~= "Loading"
		and player:GetAttribute("IsWalletLoaded") == true
	return if isKnown and typeof(coins) == "number" then coins else nil
end

return getBalance
