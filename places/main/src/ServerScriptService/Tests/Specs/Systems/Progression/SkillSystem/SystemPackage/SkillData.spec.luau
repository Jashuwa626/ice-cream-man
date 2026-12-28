--!strict

const JestGlobals = require("@game/ServerScriptService/Tests/Packages/JestGlobals")
const describe = JestGlobals.describe
const expect = JestGlobals.expect
const it = JestGlobals.it

const SkillData = require(
	"@game/ServerScriptService/Modules/Systems/Progression/SkillSystem/SystemPackage/SkillData"
)

describe("SkillData", function()
	it("adds new EXP and never loses a spent point", function()
		local saved = SkillData.read({ Exp = { Runner = 200 }, Points = { QuickFeet = 2 } })

		-- A server that loaded before the last point was spent saves over it.
		SkillData.merge(saved, { Runner = 50, Driver = 80 }, { QuickFeet = 1, Turbo = 1 })

		expect(saved.Exp).toEqual({ Runner = 250, Driver = 80 })
		expect(saved.Points).toEqual({ QuickFeet = 2, Turbo = 1 })
	end)
end)
