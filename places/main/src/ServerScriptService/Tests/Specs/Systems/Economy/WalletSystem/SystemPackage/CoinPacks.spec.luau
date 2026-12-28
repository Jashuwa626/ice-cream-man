--!strict

const JestGlobals = require("@game/ServerScriptService/Tests/Packages/JestGlobals")
const describe = JestGlobals.describe
const expect = JestGlobals.expect
const it = JestGlobals.it

const CoinPacks = require(
	"@game/ServerScriptService/Modules/Systems/Economy/WalletSystem/SystemPackage/CoinPacks"
)
const LoadoutCatalog = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/LoadoutSystem/SystemPackage/LoadoutCatalog"
)
const VehicleCatalog = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/VehicleSystem/SystemPackage/VehicleCatalog"
)

describe("CoinPacks", function()
	it("gives more coins for each Robux in every bigger pack", function()
		local worse = {}
		for index = 2, #CoinPacks.Packs do
			local pack, smaller = CoinPacks.Packs[index], CoinPacks.Packs[index - 1]
			if pack.Coins / pack.Robux <= smaller.Coins / smaller.Robux then
				table.insert(worse, pack.Id)
			end
		end

		expect(worse).toEqual({})
	end)

	it("never beats buying an item with Robux", function()
		local best = 0
		for _, pack in CoinPacks.Packs do
			best = math.max(best, pack.Coins / pack.Robux)
		end

		local beaten = {}
		for _, list in { VehicleCatalog.Vehicles, LoadoutCatalog.Items } :: { any } do
			for _, item in list do
				if item.Price and item.Price.Coins / item.Price.Robux <= best then
					table.insert(beaten, item.Id)
				end
			end
		end

		expect(beaten).toEqual({})
	end)
end)
