--!strict

const JestGlobals = require("@game/ServerScriptService/Tests/Packages/JestGlobals")
const describe = JestGlobals.describe
const expect = JestGlobals.expect
const it = JestGlobals.it

const DopplerRules = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/VehicleSystem/SystemPackage/DopplerRules"
)

const TRUCK_VELOCITY = Vector3.new(0, 0, 48)

local function getPitchAt(listener: Vector3): number
	return DopplerRules.getPitch(
		DopplerRules.getClosingSpeed(Vector3.zero, TRUCK_VELOCITY, listener, Vector3.zero)
	)
end

describe("DopplerRules", function()
	it("raises the tune ahead of the truck and lowers it behind", function()
		expect(getPitchAt(Vector3.new(0, 0, 50))).toBeCloseTo(1.25, 5)
		expect(getPitchAt(Vector3.new(50, 0, 0))).toBeCloseTo(1, 5)
		expect(getPitchAt(Vector3.new(0, 0, -50))).toBeCloseTo(0.8333, 3)
	end)

	it("stays in range for a launched truck faster than sound", function()
		expect(DopplerRules.getPitch(5000)).toBe(1.4)
		expect(DopplerRules.getPitch(-5000)).toBe(0.75)
	end)
end)
