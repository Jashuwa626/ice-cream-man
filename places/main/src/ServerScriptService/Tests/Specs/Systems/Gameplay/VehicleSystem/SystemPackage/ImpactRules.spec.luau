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

local function createImpact(position: Vector3, velocity: Vector3): ImpactRules.Impact
	return {
		LocalPosition = position,
		LocalVelocity = velocity,
		TruckSize = TRUCK_SIZE,
		TopSpeed = TOP_SPEED,
		IsDriven = true,
	}
end

const IN_FRONT = Vector3.new(0, 0, -9)
const BESIDE = Vector3.new(5.5, 0, 0)

describe("ImpactRules", function()
	it("takes a runner out in one hit at top speed", function()
		local impact = createImpact(IN_FRONT, Vector3.new(0, 0, -TOP_SPEED))

		expect(ImpactRules.getDamage(impact)).toBeGreaterThanOrEqual(RUNNER_HEALTH)
	end)

	it("hurts more the faster it goes, but spares a healthy runner below top speed", function()
		local last = 0
		for _, share in { 0.4, 0.6, 0.8, 0.94 } do
			local velocity = Vector3.new(0, 0, -TOP_SPEED * share)
			local damage = ImpactRules.getDamage(createImpact(IN_FRONT, velocity))

			expect(damage).toBeGreaterThan(last)
			expect(damage).toBeLessThan(RUNNER_HEALTH)
			last = damage
		end
	end)

	it("hurts without a knockout when it slides past, backs away, or only leans", function()
		local touches = {
			createImpact(BESIDE, Vector3.new(0, 0, -80)),
			createImpact(IN_FRONT, Vector3.new(0, 0, 30)),
			createImpact(IN_FRONT, Vector3.zero),
		}
		for _, impact in touches do
			local damage = ImpactRules.getDamage(impact)

			expect(damage).toBeGreaterThan(RUNNER_HEALTH / 5)
			expect(damage).toBeLessThan(RUNNER_HEALTH / 2)
		end
	end)

	it("does nothing while the engine is off and the truck stands still", function()
		local impact = createImpact(IN_FRONT, Vector3.zero)
		impact.IsDriven = false

		expect(ImpactRules.getDamage(impact)).toBe(0)
	end)

	it("reaches a runner standing on the roof, and misses one well above it", function()
		local velocity = Vector3.new(0, 0, -80)
		local onRoof = createImpact(Vector3.new(0, TRUCK_SIZE.Y / 2 + 3, 0), velocity)
		local above = createImpact(Vector3.new(0, TRUCK_SIZE.Y / 2 + 9, 0), velocity)

		expect(ImpactRules.isTouching(onRoof)).toBe(true)
		expect(ImpactRules.isTouching(above)).toBe(false)
	end)
end)
