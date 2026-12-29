--!strict

const JestGlobals = require("@game/ServerScriptService/Tests/Packages/JestGlobals")
const describe = JestGlobals.describe
const expect = JestGlobals.expect
const it = JestGlobals.it

const BotWardrobe = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/BotSystem/SystemPackage/BotWardrobe"
)

describe("BotWardrobe", function()
	it("repeats no hair, shirt, or accessory within two games of four", function()
		local closet: BotWardrobe.Closet = {}
		local random = Random.new(4)

		local seen: { [any]: boolean? } = {}
		local repeats: { any } = {}
		for _ = 1, 8 do
			local outfit = BotWardrobe.dress(closet, random)
			local worn = { outfit.Hair, outfit.Shirt }
			for _, extra in
				{ outfit.Hat or 0, outfit.Face or 0, outfit.Neck or 0, outfit.Back or 0 }
			do
				if extra ~= 0 then
					table.insert(worn, extra)
				end
			end
			for _, item in worn do
				if seen[item] then
					table.insert(repeats, item)
				end
				seen[item] = true
			end
		end

		expect(repeats).toEqual({})
	end)
end)
