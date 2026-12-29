--!strict

const JestGlobals = require("@game/ServerScriptService/Tests/Packages/JestGlobals")
const describe = JestGlobals.describe
const expect = JestGlobals.expect
const it = JestGlobals.it

const RocketAim = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/ArsenalSystem/SystemPackage/RocketAim"
)

const TICK = 1 / 60
const SPEED = 150

local function createTarget(position: Vector3): BasePart
	local part = Instance.new("Part")
	part.Position = position
	return part
end

-- How close a straight shot gets to something that drives across in front of it.
local function getMiss(direction: Vector3, targetVelocity: Vector3): number
	local position = Vector3.zero
	local target = Vector3.new(0, 0, -150)
	local nearest = math.huge
	for _ = 1, 180 do
		target += targetVelocity * TICK
		position += direction * SPEED * TICK
		nearest = math.min(nearest, (target - position).Magnitude)
	end
	return nearest
end

describe("RocketAim", function()
	it("helps aim at the target nearest to the middle of the cone", function()
		local near = createTarget(Vector3.new(5, 0, -100))
		local far = createTarget(Vector3.new(15, 0, -100))

		local chosen = RocketAim.choose(Vector3.zero, -Vector3.zAxis, { far, near }, math.rad(14))

		expect(chosen).toBe(near)
	end)

	it("leaves the aim alone when nothing is inside the cone", function()
		local aside = createTarget(Vector3.new(40, 0, -100))
		local behind = createTarget(Vector3.new(0, 0, 100))

		local chosen =
			RocketAim.choose(Vector3.zero, -Vector3.zAxis, { aside, behind }, math.rad(14))

		expect(chosen).toBeNil()
	end)

	it("leads a truck that a shot straight at it would miss", function()
		local velocity = Vector3.new(30, 0, 0)
		local goal = Vector3.new(0, 0, -150)

		local direction = RocketAim.lead(Vector3.zero, goal, velocity, SPEED)

		expect(getMiss(-Vector3.zAxis, velocity)).toBeGreaterThan(12)
		expect(getMiss(direction, velocity)).toBeLessThan(5)
	end)
end)
