--!strict

const JestGlobals = require("@game/ServerScriptService/Tests/Packages/JestGlobals")
const describe = JestGlobals.describe
const expect = JestGlobals.expect
const it = JestGlobals.it

const TruckOrbit = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/VehicleSystem/SystemPackage/TruckOrbit"
)

const FRAME = 1 / 60

local function wait(orbit: TruckOrbit.TruckOrbit, seconds: number, isMoving: boolean)
	for _ = 1, seconds / FRAME do
		orbit:Update(FRAME, isMoving)
	end
end

describe("TruckOrbit", function()
	it("goes all the way around", function()
		local orbit = TruckOrbit.new()

		for _ = 1, 8 do
			orbit:Turn(math.pi / 4, 0)
		end

		expect(orbit.Yaw).toBeCloseTo(0, 5)
	end)

	it("swings back behind a moving truck a moment after the driver lets go", function()
		local orbit = TruckOrbit.new()
		orbit:Turn(2, 0.4)

		wait(orbit, 1, true)
		expect(orbit.Yaw).toBeCloseTo(2, 5)

		wait(orbit, 4, true)
		expect(math.abs(orbit.Yaw)).toBeLessThan(0.05)
		expect(math.abs(orbit.Pitch)).toBeLessThan(0.05)
	end)

	it("keeps the view where it is while the truck is parked", function()
		local orbit = TruckOrbit.new()
		orbit:Turn(2, 0)

		wait(orbit, 5, false)

		expect(orbit.Yaw).toBeCloseTo(2, 5)
	end)
end)
