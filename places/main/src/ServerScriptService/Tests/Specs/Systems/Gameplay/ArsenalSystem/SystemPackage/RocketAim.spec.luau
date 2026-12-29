--!strict

const JestGlobals = require("@game/ServerScriptService/Tests/Packages/JestGlobals")
const describe = JestGlobals.describe
const expect = JestGlobals.expect
const it = JestGlobals.it

const RocketAim = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/ArsenalSystem/SystemPackage/RocketAim"
)

const TICK = 1 / 60

local function createTarget(position: Vector3): BasePart
	local part = Instance.new("Part")
	part.Position = position
	return part
end

-- How close a rocket gets to something that drives across in front of it.
local function getMiss(targetVelocity: Vector3, hasLock: boolean): number
	local position = Vector3.zero
	local velocity = Vector3.new(0, 0, -135)
	local target = Vector3.new(0, 0, -150)
	local nearest = math.huge
	for _ = 1, 180 do
		target += targetVelocity * TICK
		if hasLock then
			velocity = RocketAim.steer(velocity, position, target, TICK)
		end
		position += velocity * TICK
		nearest = math.min(nearest, (target - position).Magnitude)
	end
	return nearest
end

describe("RocketAim", function()
	it("locks on to the target nearest to the middle of the view", function()
		local near = createTarget(Vector3.new(5, 0, -100))
		local far = createTarget(Vector3.new(40, 0, -100))

		local chosen = RocketAim.choose(Vector3.zero, -Vector3.zAxis, { far, near }, math.rad(42))

		expect(chosen).toBe(near)
	end)

	it("locks on to nothing outside the angle or behind the player", function()
		local aside = createTarget(Vector3.new(100, 0, -60))
		local behind = createTarget(Vector3.new(0, 0, 100))

		local chosen =
			RocketAim.choose(Vector3.zero, -Vector3.zAxis, { aside, behind }, math.rad(42))

		expect(chosen).toBeNil()
	end)

	it("follows a truck that a straight rocket would miss", function()
		expect(getMiss(Vector3.new(30, 0, 0), false)).toBeGreaterThan(12)
		expect(getMiss(Vector3.new(30, 0, 0), true)).toBeLessThan(5)
	end)
end)
