--!strict

const JestGlobals = require("@game/ServerScriptService/Tests/Packages/JestGlobals")
const describe = JestGlobals.describe
const expect = JestGlobals.expect
const it = JestGlobals.it

const CriticalRules = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/ArsenalSystem/SystemPackage/CriticalRules"
)

const SIZE = Vector3.new(8, 6, 16)
const TRUCK_HEALTH = 100
const ROCKET = 34

describe("CriticalRules", function()
	it("counts a shot from behind into the back of a truck, and no other", function()
		-- The truck faces -Z, so its back is at +Z.
		local chassis = CFrame.new(100, 5, 50)
		local function isBack(offset: Vector3, direction: Vector3): boolean
			return CriticalRules.isTruckBack(chassis, SIZE, chassis.Position + offset, direction)
		end

		expect(isBack(Vector3.new(0, 0, 9), -Vector3.zAxis)).toBe(true)
		expect(isBack(Vector3.new(0, 0, -9), Vector3.zAxis)).toBe(false)
		expect(isBack(Vector3.new(5, 0, 7), -Vector3.xAxis)).toBe(false)
		expect(isBack(Vector3.new(5, 0, 0), -Vector3.zAxis)).toBe(false)
	end)

	it("still takes three rockets to wreck a fresh truck", function()
		expect(ROCKET * CriticalRules.Multiplier * 2).toBeLessThan(TRUCK_HEALTH)
	end)
end)
