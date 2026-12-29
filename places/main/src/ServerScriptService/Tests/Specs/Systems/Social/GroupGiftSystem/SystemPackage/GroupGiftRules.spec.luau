--!strict

const JestGlobals = require("@game/ServerScriptService/Tests/Packages/JestGlobals")
const describe = JestGlobals.describe
const expect = JestGlobals.expect
const it = JestGlobals.it

const GroupGiftRules = require(
	"@game/ServerScriptService/Modules/Systems/Social/GroupGiftSystem/SystemPackage/GroupGiftRules"
)
const LoadoutCatalog = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/LoadoutSystem/SystemPackage/LoadoutCatalog"
)

describe("GroupGiftRules", function()
	it("gives a pet the player does not have yet", function()
		local first = GroupGiftRules.Pets[1]

		local pet = GroupGiftRules.choosePet(function(id)
			return id == first
		end)

		expect(pet).toBe(GroupGiftRules.Pets[2])
	end)

	it("only gives pets that exist", function()
		local missing = {}
		for _, id in GroupGiftRules.Pets do
			local item = LoadoutCatalog.find(id)
			if not item or item.Kind ~= "Pet" then
				table.insert(missing, id)
			end
		end

		expect(missing).toEqual({})
	end)
end)
