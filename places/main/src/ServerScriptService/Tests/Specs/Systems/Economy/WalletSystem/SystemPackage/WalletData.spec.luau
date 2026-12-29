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

	it("never moves a mark back when an older server saves late", function()
		local saved = WalletData.read(nil)
		WalletData.merge(saved, 0, {}, { FreeBox = 2000 } :: { [string]: number? })

		WalletData.merge(saved, 0, {}, { FreeBox = 1000 } :: { [string]: number? })

		expect(saved.Marks).toEqual({ FreeBox = 2000 })
	end)

	it("adds up boxes that were won and opened on different servers", function()
		local saved = WalletData.read(nil)
		WalletData.merge(saved, 0, {}, nil, 3)

		WalletData.merge(saved, 0, {}, nil, -1)

		expect(saved.Boxes).toBe(2)
	end)

	it("pays out a purchase once, however often its receipt comes back", function()
		local saved: WalletData.Saved = { Coins = 500 }

		expect(WalletData.applyReceipt(saved, "receipt", 4000, 1)).toBe(true)
		expect(WalletData.applyReceipt(saved, "receipt", 4000, 1)).toBe(false)

		expect(saved.Coins).toBe(4500)
		expect(saved.Boxes).toBe(1)
	end)
end)
