--!strict

const JestGlobals = require("@game/ServerScriptService/Tests/Packages/JestGlobals")
const describe = JestGlobals.describe
const expect = JestGlobals.expect
const it = JestGlobals.it

const LoadoutCatalog = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/LoadoutSystem/SystemPackage/LoadoutCatalog"
)

describe("LoadoutCatalog", function()
	it("has a Robux price for every pet that coins buy", function()
		local missing = {}
		for _, item in LoadoutCatalog.Items do
			if item.Kind == "Pet" and item.Price and item.Price.Robux <= 0 then
				table.insert(missing, item.Id)
			end
		end

		expect(missing).toEqual({})
	end)
end)
