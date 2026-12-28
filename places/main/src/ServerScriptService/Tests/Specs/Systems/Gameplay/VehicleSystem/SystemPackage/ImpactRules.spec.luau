--!strict

const JestGlobals = require("@game/ServerScriptService/Tests/Packages/JestGlobals")
const describe = JestGlobals.describe
const expect = JestGlobals.expect
const it = JestGlobals.it

const ImpactRules = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/VehicleSystem/SystemPackage/ImpactRules"
)

const RUNNER_HEALTH = 100
const TRUCK_SIZE = Vector3.new(9, 6.5, 16)

local function createImpact(
	position: Vector3,
	velocity: Vector3,
	isAirborne: boolean
): ImpactRules.Impact
	return {
		LocalPosition = position,
		LocalVelocity = velocity,
		TruckSize = TRUCK_SIZE,
		IsAirborne = isAirborne,
	}
end

const IN_FRONT = Vector3.new(0, 0, -9)
const BESIDE = Vector3.new(5.5, 0, 0)

describe("ImpactRules", function()
	it("takes a standing runner out in a fast head-on hit", function()
		local impact = createImpact(IN_FRONT, Vector3.new(0, 0, -60), false)

		expect(ImpactRules.getDamage(impact)).toBeGreaterThanOrEqual(RUNNER_HEALTH)
	end)

	it("lets a runner who jumped in time survive the fastest hit", function()
		local impact = createImpact(IN_FRONT, Vector3.new(0, 0, -100), true)

		expect(ImpactRules.getDamage(impact)).toBeLessThan(RUNNER_HEALTH)
	end)

	it("only grazes a runner the truck slides past", function()
		local impact = createImpact(BESIDE, Vector3.new(0, 0, -80), false)

		local damage = ImpactRules.getDamage(impact)

		expect(damage).toBeGreaterThan(0)
		expect(damage).toBeLessThan(RUNNER_HEALTH / 4)
	end)

	it("does nothing when the truck drives away from the runner", function()
		local impact = createImpact(IN_FRONT, Vector3.new(0, 0, 30), false)

		expect(ImpactRules.getDamage(impact)).toBe(0)
	end)

	it("misses a runner who is above the roof", function()
		local impact = createImpact(Vector3.new(0, 6, 0), Vector3.new(0, 0, -80), true)

		expect(ImpactRules.isTouching(impact)).toBe(false)
	end)
end)
