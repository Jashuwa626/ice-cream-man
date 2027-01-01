--!strict

const JestGlobals = require("@game/ServerScriptService/Tests/Packages/JestGlobals")
const describe = JestGlobals.describe
const expect = JestGlobals.expect
const it = JestGlobals.it

const FreeBoxRules = require(
	"@game/ServerScriptService/Modules/Systems/Economy/MysteryBoxSystem/SystemPackage/FreeBoxRules"
)

const OPENED_AT = 1000000

describe("FreeBoxRules", function()
	it("gives a new player a box after their first game", function()
		expect(FreeBoxRules.isReady(nil, nil, OPENED_AT)).toBe(false)
		expect(FreeBoxRules.isReady(nil, OPENED_AT, OPENED_AT)).toBe(true)
	end)

	it("gives nothing for only waiting", function()
		local later = OPENED_AT + 5000

		expect(FreeBoxRules.isReady(OPENED_AT, OPENED_AT - 1, later)).toBe(false)
		expect(FreeBoxRules.isReady(OPENED_AT, OPENED_AT + 1, later)).toBe(true)
	end)

	it("has the next one ready 30 minutes later", function()
		expect(FreeBoxRules.getWait(OPENED_AT, OPENED_AT + 1799)).toBe(1)
		expect(FreeBoxRules.getWait(OPENED_AT, OPENED_AT + 1800)).toBe(0)
	end)
end)
