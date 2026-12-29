--!strict

const JestGlobals = require("@game/ServerScriptService/Tests/Packages/JestGlobals")
const describe = JestGlobals.describe
const expect = JestGlobals.expect
const it = JestGlobals.it

const HoseRules = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/VehicleSystem/SystemPackage/HoseRules"
)

const FLAT = CFrame.new(0, 4, 0)
const QUARTER = math.rad(45)

describe("HoseRules", function()
	it.each({
		{ name = "straight ahead", yaw = 0, spot = Vector3.new(0, 3, -30), isWet = true },
		{ name = "behind the truck", yaw = 0, spot = Vector3.new(0, 3, 20), isWet = false },
		{ name = "past the end of the jet", yaw = 0, spot = Vector3.new(0, 3, -70), isWet = false },
		{ name = "well to the side", yaw = 0, spot = Vector3.new(-20, 3, -20), isWet = false },
		{
			name = "to the left with the gun turned left",
			yaw = QUARTER,
			spot = Vector3.new(-20, 3, -18),
			isWet = true,
		},
		{ name = "on a ledge far above", yaw = 0, spot = Vector3.new(0, 40, -30), isWet = false },
	})("tells whether water reaches a runner $name", function(row)
		expect(HoseRules.isInSpray(FLAT, row.yaw, row.spot)).toBe(row.isWet)
	end)

	it("follows the slope the truck stands on", function()
		local slope = CFrame.Angles(math.rad(14), 0, 0)

		local spot = slope * Vector3.new(0, 0, -40)

		expect(HoseRules.isInSpray(slope, 0, spot)).toBe(true)
	end)

	it("lets the gun point straight back and refuses an aim that is no angle", function()
		local yaw = HoseRules.readYaw(math.pi)

		assert(yaw, "An angle was refused")
		expect(HoseRules.isInSpray(FLAT, yaw, Vector3.new(0, 3, 30))).toBe(true)
		expect(HoseRules.readYaw(math.huge)).toBeNil()
		expect(HoseRules.readYaw(0 / 0)).toBeNil()
		expect(HoseRules.readYaw("left")).toBeNil()
	end)

	it("aims back at a spot the water reaches", function()
		local spot = Vector3.new(-14, 3, -28)

		local yaw = HoseRules.getYawTo(FLAT, spot)

		expect(HoseRules.isInSpray(FLAT, yaw, spot)).toBe(true)
	end)
end)
