--!strict

const BoxRules = require("../SystemPackage/BoxRules")
const LoadoutCatalog = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/LoadoutSystem/SystemPackage/LoadoutCatalog"
)

-- All pets of a rarity cost the same, and what they cost is set for every OPN game. In a
-- box they count as this many coins, so a new price there leaves the chances here alone.
const PET_COINS = 3500

-- Twice the price is half the chance.
local function getWeight(item: LoadoutCatalog.Item): number
	if item.Kind == "Pet" then
		return 1 / PET_COINS
	end
	return if item.Price then 1 / item.Price.Coins else 1
end

local function getPrizes(): { BoxRules.Prize }
	local prizes: { BoxRules.Prize } = {}
	for _, item in LoadoutCatalog.Items do
		local rarity = item.Rarity
		if rarity then
			table.insert(prizes, {
				Id = item.Id,
				Rarity = rarity :: string,
				Weight = getWeight(item),
			})
		end
	end
	return prizes
end

-- Everything with a rarity, in the order the catalog lists it.
return getPrizes()
