--!strict

-- In coins, by the order runners reach the top. The last one is for everybody
-- after it too.
const COINS = { 500, 350, 200, 100 }
const ORDINALS = { "1st", "2nd", "3rd" }

local Module = {}

function Module.getCoins(place: number): number
	return COINS[math.min(place, #COINS)]
end

function Module.getText(place: number): string
	return `You finished {ORDINALS[place] or place .. "th"}!`
end

return Module
