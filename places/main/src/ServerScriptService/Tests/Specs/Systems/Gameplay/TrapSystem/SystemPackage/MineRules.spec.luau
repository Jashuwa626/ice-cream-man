--!strict

const JestGlobals = require("@game/ServerScriptService/Tests/Packages/JestGlobals")
const describe = JestGlobals.describe
const expect = JestGlobals.expect
const it = JestGlobals.it

const MineRules =
	require("@game/ServerScriptService/Modules/Systems/Gameplay/TrapSystem/SystemPackage/MineRules")

describe("MineRules", function()
	it("trips a runner who walks into the wire, and not one short of it", function()
		expect(MineRules.isTripping(Vector3.new(6, 3, 0.5))).toBe(true)
		expect(MineRules.isTripping(Vector3.new(6, 3, 4))).toBe(false)
	end)
end)
