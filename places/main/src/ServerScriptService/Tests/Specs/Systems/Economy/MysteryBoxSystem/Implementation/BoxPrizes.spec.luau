--!strict

const JestGlobals = require("@game/ServerScriptService/Tests/Packages/JestGlobals")
const describe = JestGlobals.describe
const expect = JestGlobals.expect
const it = JestGlobals.it

const BoxPrizes = require(
	"@game/ServerScriptService/Modules/Systems/Economy/MysteryBoxSystem/Implementation/BoxPrizes"
)
const BoxRules = require(
	"@game/ServerScriptService/Modules/Systems/Economy/MysteryBoxSystem/SystemPackage/BoxRules"
)
const LoadoutCatalog = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/LoadoutSystem/SystemPackage/LoadoutCatalog"
)

describe("BoxPrizes", function()
	it("has a prize in every tier", function()
		local empty = {}
		for _, tier in BoxRules.Tiers do
			local hasPrize = false
			for _, prize in BoxPrizes do
				hasPrize = hasPrize or prize.Rarity == tier.Name
			end
			if not hasPrize then
				table.insert(empty, tier.Name)
			end
		end

		expect(empty).toEqual({})
	end)

	it("can give out every item that only boxes hold", function()
		local missing = {}
		for _, item in LoadoutCatalog.Items do
			if item.IsBoxOnly and not item.Rarity then
				table.insert(missing, item.Id)
			end
		end

		expect(missing).toEqual({})
	end)
end)
