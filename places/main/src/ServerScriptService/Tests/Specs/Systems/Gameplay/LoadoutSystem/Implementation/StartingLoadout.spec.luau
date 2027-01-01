--!strict

const JestGlobals = require("@game/ServerScriptService/Tests/Packages/JestGlobals")
const describe = JestGlobals.describe
const expect = JestGlobals.expect
const it = JestGlobals.it

const StartingLoadout = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/LoadoutSystem/Implementation/StartingLoadout"
)

type Case = { name: string, savedId: string?, id: string? }

const CASES: { Case } = {
	{ name = "a new player", savedId = nil, id = "FizzZapper" },
	{ name = "somebody with a gadget they own", savedId = "Squeakinator", id = "Squeakinator" },
	{ name = "somebody whose gadget is not theirs", savedId = "PlungerBlaster", id = "FizzZapper" },
	{
		name = "somebody with a weapon where the gadget goes",
		savedId = "ThunderBow",
		id = "FizzZapper",
	},
	{ name = "somebody who wants no gadget", savedId = "", id = nil },
}

describe("StartingLoadout", function()
	it.each(CASES)("picks the gadget of $name", function(case: any)
		local gadget = StartingLoadout.pick("Gadget", case.savedId, function(id)
			return id == "Squeakinator" or id == "ThunderBow"
		end)

		expect(if gadget then gadget.Id else nil).toBe(case.id)
	end)
end)
