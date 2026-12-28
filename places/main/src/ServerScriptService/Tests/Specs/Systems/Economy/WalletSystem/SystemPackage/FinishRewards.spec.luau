--!strict

const JestGlobals = require("@game/ServerScriptService/Tests/Packages/JestGlobals")
const describe = JestGlobals.describe
const expect = JestGlobals.expect
const it = JestGlobals.it

const FinishRewards = require(
	"@game/ServerScriptService/Modules/Systems/Economy/WalletSystem/SystemPackage/FinishRewards"
)

describe("FinishRewards", function()
	it("pays less for every later place, and the least to everybody after the last", function()
		local first, second = FinishRewards.getCoins(1), FinishRewards.getCoins(2)
		local third, fourth = FinishRewards.getCoins(3), FinishRewards.getCoins(4)

		expect(first).toBeGreaterThan(second)
		expect(second).toBeGreaterThan(third)
		expect(third).toBeGreaterThan(fourth)
		expect(FinishRewards.getCoins(9)).toBe(fourth)
		expect(fourth).toBeGreaterThan(0)
	end)
end)
