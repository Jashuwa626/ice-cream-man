--!strict

const JestGlobals = require("@game/ServerScriptService/Tests/Packages/JestGlobals")
const describe = JestGlobals.describe
const expect = JestGlobals.expect
const it = JestGlobals.it

const WalletData = require(
	"@game/ServerScriptService/Modules/Systems/Economy/WalletSystem/SystemPackage/WalletData"
)

describe("WalletData", function()
	it("keeps a bought item through every later save", function()
		local saved = WalletData.read(nil)
		WalletData.merge(saved, 80000, {})
		WalletData.merge(saved, -45000, { Boingo = true })

		-- A server that never saw the item saves over it.
		WalletData.merge(saved, 300, { DodgeRoll = true })

		expect(saved.Coins).toBe(35300)
		expect(saved.Owned).toEqual({ Boingo = true, DodgeRoll = true })
	end)

	it("pays out a purchase once, however often its receipt comes back", function()
		local saved: WalletData.Saved = { Coins = 500 }

		expect(WalletData.applyReceipt(saved, "receipt", 4000)).toBe(true)
		expect(WalletData.applyReceipt(saved, "receipt", 4000)).toBe(false)

		expect(saved.Coins).toBe(4500)
	end)
end)
