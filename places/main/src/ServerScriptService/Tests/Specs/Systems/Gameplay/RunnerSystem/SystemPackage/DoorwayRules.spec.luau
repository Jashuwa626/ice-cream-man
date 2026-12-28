--!strict

const JestGlobals = require("@game/ServerScriptService/Tests/Packages/JestGlobals")
const describe = JestGlobals.describe
const expect = JestGlobals.expect
const it = JestGlobals.it

const DoorwayRules = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/RunnerSystem/SystemPackage/DoorwayRules"
)

const FRAME = 1 / 60

local function wait(gap: number, seconds: number): number
	local patience = 0
	for _ = 1, math.round(seconds / FRAME) do
		patience = DoorwayRules.getPatience(patience, gap, FRAME)
	end
	return patience
end

describe("DoorwayRules", function()
	it("lets a truck drive by a doorway, and not wait at one", function()
		expect(wait(5, 0.4)).toBeLessThan(1)
		expect(wait(5, 1.5)).toBe(1)
		expect(wait(18, 1.5)).toBeLessThan(1)
		expect(wait(18, 4)).toBe(1)
	end)

	it("forgives a truck that stays away", function()
		expect(DoorwayRules.getPatience(1, 60, 20)).toBe(0)
	end)
end)
