--!strict

const JestGlobals = require("@game/ServerScriptService/Tests/Packages/JestGlobals")
const describe = JestGlobals.describe
const expect = JestGlobals.expect
const it = JestGlobals.it

const GuideRules = require(
	"@game/ServerScriptService/Modules/Systems/Progression/GuideSystem/SystemPackage/GuideRules"
)

local function getFacts(changes: { [string]: any }): GuideRules.Facts
	local facts: any = {
		Climb = 100,
		IsTruckAwake = true,
		IsInHaven = false,
		IsOnTrail = false,
		HasWeapon = false,
		HasLauncher = false,
		HasCrossed = false,
	}
	for key, value in changes do
		facts[key] = value
	end
	return facts
end

local function find(id: string): number
	for index, tip in GuideRules.Tips do
		if tip.Id == id then
			return index
		end
	end
	error("No such tip")
end

type StageCase = { name: string, step: number?, hasHistory: boolean, stage: string }
type TipCase = { id: string, changes: { [string]: any } }

const STAGE_CASES: { StageCase } = {
	{ name = "a new player", step = nil, hasHistory = false, stage = "FirstGame" },
	{ name = "somebody from before the guide", step = nil, hasHistory = true, stage = "Done" },
	{ name = "who left mid-game", step = 1, hasHistory = true, stage = "FirstGame" },
	{ name = "after one game", step = 2, hasHistory = true, stage = "Tour" },
	{ name = "after the tour", step = 3, hasHistory = true, stage = "Done" },
}

const TIP_CASES: { TipCase } = {
	{ id = "Climb", changes = { Climb = 60, IsTruckAwake = false } },
	{ id = "Hide", changes = { IsInHaven = true } },
	{ id = "Path", changes = { IsOnTrail = true } },
	{ id = "Weapon", changes = { HasWeapon = true } },
	{ id = "Top", changes = { HasCrossed = true } },
	{ id = "Rocket", changes = { HasLauncher = true } },
}

describe("GuideRules", function()
	it.each(STAGE_CASES)("knows what comes next for $name", function(case: any)
		local stage = GuideRules.getStage(case.step, case.hasHistory)

		expect(stage).toBe(case.stage)
	end)

	it.each(TIP_CASES)("moves on from $id once the runner does it", function(case: any)
		local index = find(case.id)

		expect(GuideRules.advance(index, getFacts(case.changes), 100)).toBe(index + 1)
	end)

	it("keeps a tip until then", function()
		local moved = {}
		for index, tip in GuideRules.Tips do
			local facts = getFacts({ Climb = 0, IsTruckAwake = false })
			if GuideRules.advance(index, facts, 100) ~= index then
				table.insert(moved, tip.Id)
			end
		end

		expect(moved).toEqual({})
	end)

	it("drops a secret the runner already ran past", function()
		local index = find("Path")

		expect(GuideRules.advance(index, getFacts({ Climb = 200 }), 100)).toBe(index + 1)
	end)
end)
