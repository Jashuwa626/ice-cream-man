--!strict

const BoxRules = require("../SystemPackage/BoxRules")
const LoadoutCatalog = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/LoadoutSystem/SystemPackage/LoadoutCatalog"
)

local function getPrizes(): { BoxRules.Prize }
	local prizes: { BoxRules.Prize } = {}
	for _, item in LoadoutCatalog.Items do
		local rarity = item.Rarity
		if rarity then
			table.insert(prizes, { Id = item.Id, Rarity = rarity :: string })
		end
	end
	return prizes
end

-- Everything with a rarity, in the order the catalog lists it.
return getPrizes()
