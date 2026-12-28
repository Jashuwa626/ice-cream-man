--!strict

const JestGlobals = require("@game/ServerScriptService/Tests/Packages/JestGlobals")
const describe = JestGlobals.describe
const expect = JestGlobals.expect
const it = JestGlobals.it

const LoadoutCatalog = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/LoadoutSystem/SystemPackage/LoadoutCatalog"
)

describe("LoadoutCatalog", function()
	it("prices every pet that helps above every pet that is only cute", function()
		local dearestCute = 0
		for _, item in LoadoutCatalog.Items do
			if item.Kind == "Pet" and item.Price and not item.HasPower then
				dearestCute = math.max(dearestCute, item.Price.Robux)
			end
		end

		local tooCheap = {}
		for _, item in LoadoutCatalog.Items do
			if item.HasPower and (not item.Price or item.Price.Robux <= dearestCute) then
				table.insert(tooCheap, item.Id)
			end
		end

		expect(tooCheap).toEqual({})
	end)
end)
