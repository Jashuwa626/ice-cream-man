--!strict

const JestGlobals = require("@game/ServerScriptService/Tests/Packages/JestGlobals")
const describe = JestGlobals.describe
const expect = JestGlobals.expect
const it = JestGlobals.it

const ItemLevelRules = require(
	"@game/ServerScriptService/Modules/Systems/Progression/ItemLevelSystem/SystemPackage/ItemLevelRules"
)

describe("ItemLevelRules", function()
	it("asks for games as well as coins on every level, so none can only be bought", function()
		local problems = {}
		local games = 0
		for level = 1, ItemLevelRules.HighestLevel - 1 do
			local step = ItemLevelRules.getNextStep(level)
			if not step or step.Games <= games or step.Coins <= 0 then
				table.insert(problems, level)
			end
			games = if step then step.Games else games
		end

		expect(problems).toEqual({})
		expect(ItemLevelRules.getNextStep(ItemLevelRules.HighestLevel)).toBeNil()
	end)

	it("adds a gadget use at the highest level only", function()
		expect(ItemLevelRules.getExtraUses(ItemLevelRules.HighestLevel - 1)).toBe(0)
		expect(ItemLevelRules.getExtraUses(ItemLevelRules.HighestLevel)).toBe(1)
	end)
end)
