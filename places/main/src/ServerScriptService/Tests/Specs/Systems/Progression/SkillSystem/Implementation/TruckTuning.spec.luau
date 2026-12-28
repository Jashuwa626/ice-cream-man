--!strict

const JestGlobals = require("@game/ServerScriptService/Tests/Packages/JestGlobals")
const describe = JestGlobals.describe
const expect = JestGlobals.expect
const it = JestGlobals.it

const TruckTuning = require(
	"@game/ServerScriptService/Modules/Systems/Progression/SkillSystem/Implementation/TruckTuning"
)
const VehicleCatalog = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/VehicleSystem/SystemPackage/VehicleCatalog"
)

describe("TruckTuning", function()
	it("leaves the shared stats of a truck alone", function()
		local stats = VehicleCatalog.Default.Stats
		local before = table.clone(stats)

		local tuned = TruckTuning.tune(stats, function()
			return 3
		end)

		expect(stats).toEqual(before)
		expect(tuned.Grip).toBeGreaterThan(before.Grip)
		expect(tuned.TurnRadius).toBeLessThan(before.TurnRadius)
		expect(tuned.DownhillSpeed).toBe(before.DownhillSpeed)
	end)
end)
