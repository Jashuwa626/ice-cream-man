--!strict

const JestGlobals = require("@game/ServerScriptService/Tests/Packages/JestGlobals")
const describe = JestGlobals.describe
const expect = JestGlobals.expect
const it = JestGlobals.it

const SkipRules = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/SkipSystem/SystemPackage/SkipRules"
)

describe("SkipRules", function()
	it("ends a scene only once everybody in it has skipped", function()
		expect(SkipRules.isSkipped({ true })).toBe(true)
		expect(SkipRules.isSkipped({ true, false })).toBe(false)
		expect(SkipRules.isSkipped({ true, true })).toBe(true)
	end)

	it("plays a scene out when nobody is left in it", function()
		expect(SkipRules.isSkipped({})).toBe(false)
	end)
end)
