--!strict

const JestGlobals = require("@game/ServerScriptService/Tests/Packages/JestGlobals")
const describe = JestGlobals.describe
const expect = JestGlobals.expect
const it = JestGlobals.it

const NetworkPortalRules = require(
	"@game/ServerScriptService/Modules/Systems/Core/NetworkPortalSystem/SystemPackage/NetworkPortalRules"
)

const LIVE = 100

describe("NetworkPortalRules", function()
	it("never sends a test copy of the game to the live hub", function()
		local live = NetworkPortalRules.getHubPlaceId(LIVE, LIVE)

		expect(NetworkPortalRules.getHubPlaceId(LIVE + 1, LIVE)).never.toBe(live)
		-- A place that isn't published has no universe.
		expect(NetworkPortalRules.getHubPlaceId(0, LIVE)).never.toBe(live)
	end)
end)
