--!strict

const JestGlobals = require("@game/ServerScriptService/Tests/Packages/JestGlobals")
const describe = JestGlobals.describe
const expect = JestGlobals.expect
const it = JestGlobals.it

const VehicleCatalog = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/VehicleSystem/SystemPackage/VehicleCatalog"
)
const VehicleRatings = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/VehicleSystem/SystemPackage/VehicleRatings"
)

describe("VehicleRatings", function()
	it("fills the bar only for the best vehicle at something", function()
		local fastest = VehicleCatalog.Default
		for _, vehicle in VehicleCatalog.Vehicles do
			if vehicle.Stats.DownhillSpeed > fastest.Stats.DownhillSpeed then
				fastest = vehicle
			end
		end

		expect(VehicleRatings.rate(fastest)[2].Share).toBe(1)
		expect(VehicleRatings.rate(VehicleCatalog.Default)[2].Share).toBeLessThan(1)
	end)
end)
