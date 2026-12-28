--!strict

const JestGlobals = require("@game/ServerScriptService/Tests/Packages/JestGlobals")
const describe = JestGlobals.describe
const expect = JestGlobals.expect
const it = JestGlobals.it

const DriverRotation = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/RoundSystem/SystemPackage/DriverRotation"
)

describe("DriverRotation", function()
	it("passes over somebody who drove while others have not", function()
		local picks = {}
		for _, roll in { 0, 0.5, 0.99 } do
			table.insert(picks, DriverRotation.pick({ "Ana", "Ben", "Cy" }, { Ana = 1 }, roll))
		end

		expect(picks).toEqual({ "Ben", "Cy", "Cy" })
	end)

	it("lets anybody drive again once everybody has", function()
		local pick = DriverRotation.pick({ "Ana", "Ben" }, { Ana = 1, Ben = 1 }, 0)

		expect(pick).toBe("Ana")
	end)

	it("picks nobody when nobody is there", function()
		expect(DriverRotation.pick({}, {}, 0)).toBeNil()
	end)
end)
