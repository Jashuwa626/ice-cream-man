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
	it("gives a new player a box at once", function()
		expect(FreeBoxRules.getWait(nil, OPENED_AT)).toBe(0)
	end)

	it("has the next one ready 30 minutes later", function()
		expect(FreeBoxRules.getWait(OPENED_AT, OPENED_AT + 1799)).toBe(1)
		expect(FreeBoxRules.getWait(OPENED_AT, OPENED_AT + 1800)).toBe(0)
	end)
end)
