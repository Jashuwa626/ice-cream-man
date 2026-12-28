--!strict

const JestGlobals = require("@game/ServerScriptService/Tests/Packages/JestGlobals")
const describe = JestGlobals.describe
const expect = JestGlobals.expect
const it = JestGlobals.it

const WheelRules = require(
	"@game/ServerScriptService/Modules/Systems/Economy/WheelSystem/SystemPackage/WheelRules"
)

describe("WheelRules", function()
	it("gives a new player a spin at once, and the next one after ten minutes", function()
		expect(WheelRules.getWait(nil, 5000)).toBe(0)
		expect(WheelRules.getWait(5000, 5000)).toBe(600)
		expect(WheelRules.getWait(5000, 5600)).toBe(0)
	end)

	it("stops adding spins while five are waiting", function()
		expect(WheelRules.canEarn(6, 2)).toBe(true)
		expect(WheelRules.canEarn(7, 2)).toBe(false)
	end)
end)
