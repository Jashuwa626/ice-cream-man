--!strict

const JestGlobals = require("@game/ServerScriptService/Tests/Packages/JestGlobals")
const describe = JestGlobals.describe
const expect = JestGlobals.expect
const it = JestGlobals.it

const ImpactRules = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/VehicleSystem/SystemPackage/ImpactRules"
)

const RUNNER_HEALTH = 100
const TOP_SPEED = 50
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
		TopSpeed = TOP_SPEED,
		IsAirborne = isAirborne,
	}
end

const IN_FRONT = Vector3.new(0, 0, -9)
const BESIDE = Vector3.new(5.5, 0, 0)

describe("ImpactRules", function()
	it("takes a runner out in one hit at top speed", function()
		local impact = createImpact(IN_FRONT, Vector3.new(0, 0, -TOP_SPEED), false)

		expect(ImpactRules.getDamage(impact)).toBeGreaterThanOrEqual(RUNNER_HEALTH)
	end)

	it("hurts more the faster it goes, but spares a healthy runner below top speed", function()
		local last = 0
		for _, share in { 0.4, 0.6, 0.8, 0.94 } do
			local velocity = Vector3.new(0, 0, -TOP_SPEED * share)
			local damage = ImpactRules.getDamage(createImpact(IN_FRONT, velocity, false))

			expect(damage).toBeGreaterThan(last)
			expect(damage).toBeLessThan(RUNNER_HEALTH)
			last = damage
		end
	end)

	it("hurts a runner who jumped in time less", function()
		local velocity = Vector3.new(0, 0, -TOP_SPEED * 0.8)

		local onFoot = ImpactRules.getDamage(createImpact(IN_FRONT, velocity, false))
		local inAir = ImpactRules.getDamage(createImpact(IN_FRONT, velocity, true))

		expect(inAir).toBeLessThan(onFoot)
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
