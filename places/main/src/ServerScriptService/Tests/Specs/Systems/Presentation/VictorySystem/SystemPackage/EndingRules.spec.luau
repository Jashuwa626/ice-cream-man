--!strict

const JestGlobals = require("@game/ServerScriptService/Tests/Packages/JestGlobals")
const describe = JestGlobals.describe
const expect = JestGlobals.expect
const it = JestGlobals.it

const EndingRules = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/VictorySystem/SystemPackage/EndingRules"
)

describe("EndingRules", function()
	it.each({
		{ Outcome = "GoldenScoop", Side = "Runner", Ending = "Parade" },
		{ Outcome = "GoldenScoop", Side = "Driver", Ending = "TruckFall" },
		{ Outcome = "RunnersDown", Side = "Driver", Ending = "DanceBattle" },
		{ Outcome = "RunnersDown", Side = "Runner", Ending = "RunnersFall" },
		{ Outcome = "TimeUp", Side = "Runner", Ending = "RunnersFall" },
		{ Outcome = "TimeUp", Side = "Nobody", Ending = "DanceBattle" },
	})("shows $Ending to a $Side after $Outcome", function(row: any)
		expect(EndingRules.choose(row.Outcome, row.Side)).toBe(row.Ending)
	end)

	it("skips the scene when the driver left", function()
		expect(EndingRules.choose("DriverLeft", "Runner")).toBeNil()
	end)
end)
