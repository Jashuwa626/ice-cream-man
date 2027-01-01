--!strict

const JestGlobals = require("@game/ServerScriptService/Tests/Packages/JestGlobals")
const describe = JestGlobals.describe
const expect = JestGlobals.expect
const it = JestGlobals.it

const WalletData = require(
	"@game/ServerScriptService/Modules/Systems/Economy/WalletSystem/SystemPackage/WalletData"
)

local lastId = 0

local function change(fields: { [string]: any }): WalletData.Change
	lastId += 1
	local new: any = {
		Id = tostring(lastId),
		Coins = 0,
		Boxes = 0,
		Owned = {},
		Marks = {},
		Share = { Net = 0, Pets = {} },
	}
	for key, value in fields do
		new[key] = value
	end
	return new
end

local function getNet(saved: WalletData.Saved): number
	return WalletData.getShare(saved).Net
end

describe("WalletData", function()
	it("keeps a bought item through every later save", function()
		local saved = WalletData.read(nil)
		WalletData.merge(saved, change({ Coins = 8000 }))
		WalletData.merge(saved, change({ Coins = -4500, Owned = { SumoSuit = true } }))

		-- A server that never saw the item saves over it.
		WalletData.merge(saved, change({ Coins = 30, Owned = { DodgeRoll = true } }))

		expect(getNet(saved)).toBe(3530)
		expect(saved.Owned).toEqual({ SumoSuit = true, DodgeRoll = true })
	end)

	it("lets this game's share go below zero, since other games hold coins too", function()
		local saved = WalletData.read(nil)

		WalletData.merge(saved, change({ Coins = -400 }))

		expect(getNet(saved)).toBe(-400)
	end)

	it("adds a change once, however often it is sent again", function()
		local saved = WalletData.read(nil)
		local earned = change({ Coins = 100, Boxes = 1 })

		WalletData.merge(saved, earned)
		WalletData.merge(saved, earned)

		expect(getNet(saved)).toBe(100)
		expect(saved.Boxes).toBe(1)
	end)

	it("keeps the welcome and the day's quest coins for other games to see", function()
		local saved = WalletData.read(nil)
		local welcomed = { Net = 0, Pets = {}, HasWelcome = true }

		WalletData.merge(saved, change({ Share = welcomed, Quest = { Day = 5, Coins = 30 } }))
		WalletData.merge(saved, change({ Coins = 50, Quest = { Day = 5, Coins = 50 } }))

		local share = WalletData.getShare(saved)
		expect(share.HasWelcome).toBe(true)
		expect(share.QuestCoins).toBe(80)
		expect(share.Net).toBe(50)
	end)

	it("moves old coins and pets over once", function()
		local saved = WalletData.read({
			Coins = 12340,
			Owned = { Boingo = true, DodgeRoll = true },
			Loadout = { PetId = "Boingo" },
		})

		WalletData.merge(saved, change({ Coins = 50 }))
		WalletData.merge(saved, change({ Coins = 50 }))

		local share = WalletData.getShare(saved)
		expect(share.Net).toBe(1334)
		expect(share.Pets).toEqual({ "Boingo" })
		expect(share.Pet).toBe("Boingo")
	end)

	it("keeps the pet that was chosen last when an older server saves late", function()
		local saved = WalletData.read(nil)
		local newer = { Net = 0, Pets = { "Disco" }, Pet = "Disco", PetAt = 2000 }
		local older = { Net = 0, Pets = { "Nova" }, Pet = "Nova", PetAt = 1000 }

		WalletData.merge(saved, change({ Share = newer }))
		WalletData.merge(saved, change({ Share = older }))

		local share = WalletData.getShare(saved)
		expect(share.Pet).toBe("Disco")
		expect(#share.Pets).toBe(2)
	end)

	it("never moves a mark back when an older server saves late", function()
		local saved = WalletData.read(nil)
		WalletData.merge(saved, change({ Marks = { FreeBox = 2000 } }))

		WalletData.merge(saved, change({ Marks = { FreeBox = 1000 } }))

		expect(saved.Marks).toEqual({ FreeBox = 2000 })
	end)

	it("adds up boxes that were won and opened on different servers", function()
		local saved = WalletData.read(nil)
		WalletData.merge(saved, change({ Boxes = 3 }))

		WalletData.merge(saved, change({ Boxes = -1 }))

		expect(saved.Boxes).toBe(2)
	end)

	it("pays out a purchase once, however often its receipt comes back", function()
		local saved: WalletData.Saved = { Coins = 500 }

		expect(WalletData.applyReceipt(saved, "receipt", 400, 1)).toBe(true)
		expect(WalletData.applyReceipt(saved, "receipt", 400, 1)).toBe(false)

		expect(getNet(saved)).toBe(450)
		expect(saved.Boxes).toBe(1)
	end)
end)
