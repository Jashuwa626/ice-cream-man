--!strict

const JestGlobals = require("@game/ServerScriptService/Tests/Packages/JestGlobals")
const describe = JestGlobals.describe
const expect = JestGlobals.expect
const it = JestGlobals.it

const VehicleGaze = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/VehicleSystem/SystemPackage/VehicleGaze"
)

local function place(id: string, degrees: number, distance: number): VehicleGaze.Candidate
	local direction = CFrame.Angles(0, math.rad(-degrees), 0).LookVector
	return { Id = id, Position = direction * distance }
end

describe("VehicleGaze", function()
	it("picks the vehicle nearest the middle of the view", function()
		local candidates = { place("Left", -9, 20), place("Right", 4, 30) }

		local id = VehicleGaze.choose(CFrame.identity, Vector3.zero, candidates, nil)

		expect(id).toBe("Right")
	end)

	it("keeps the last one until another is clearly closer to the middle", function()
		local candidates = { place("Last", -6, 20), place("Next", 4, 20) }

		local id = VehicleGaze.choose(CFrame.identity, Vector3.zero, candidates, "Last")

		expect(id).toBe("Last")
	end)

	it("ignores vehicles that are far away or off to the side", function()
		local candidates = { place("Far", 0, 80), place("Aside", 40, 15) }

		local id = VehicleGaze.choose(CFrame.identity, Vector3.zero, candidates, nil)

		expect(id).toBeNil()
	end)
end)
