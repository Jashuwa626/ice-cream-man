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
	{ name = "a new player", savedId = nil, id = "Sprinkles" },
	{ name = "somebody with a pet they own", savedId = "Boingo", id = "Boingo" },
	{ name = "somebody whose pet is not theirs", savedId = "Toasty", id = "Sprinkles" },
	{
		name = "somebody with a gadget where the pet goes",
		savedId = "FizzZapper",
		id = "Sprinkles",
	},
	{ name = "somebody who wants no pet", savedId = "", id = nil },
}

describe("StartingLoadout", function()
	it.each(CASES)("picks the pet of $name", function(case: any)
		local pet = StartingLoadout.pick("Pet", case.savedId, function(id)
			return id == "Boingo"
		end)

		expect(if pet then pet.Id else nil).toBe(case.id)
	end)
end)
