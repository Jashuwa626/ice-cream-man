--!strict

const JestGlobals = require("@game/ServerScriptService/Tests/Packages/JestGlobals")
const describe = JestGlobals.describe
const expect = JestGlobals.expect
const it = JestGlobals.it

const rankEntries = require(
	"@game/ServerScriptService/Modules/Systems/Progression/LeaderboardSystem/SystemPackage/rankEntries"
)

describe("rankEntries", function()
	it("ranks each player once, by their best score", function()
		local saved = {
			{ UserId = 1, Name = "Ada", Score = 9 },
			{ UserId = 2, Name = "Bo", Score = 4 },
			{ UserId = 3, Name = "Cy", Score = 2 },
		}
		local live = {
			{ UserId = 2, Name = "Bo", Score = 12 },
			{ UserId = 1, Name = "Ada", Score = 0 },
			{ UserId = 4, Name = "Di", Score = 0 },
		}

		local ranked = rankEntries(saved, live, 2)

		expect(ranked).toEqual({
			{ UserId = 2, Name = "Bo", Score = 12 },
			{ UserId = 1, Name = "Ada", Score = 9 },
		})
	end)
end)
