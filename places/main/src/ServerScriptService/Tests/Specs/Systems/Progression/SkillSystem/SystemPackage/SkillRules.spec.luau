--!strict

const JestGlobals = require("@game/ServerScriptService/Tests/Packages/JestGlobals")
const describe = JestGlobals.describe
const expect = JestGlobals.expect
const it = JestGlobals.it

const SkillCatalog = require(
	"@game/ServerScriptService/Modules/Systems/Progression/SkillSystem/SystemPackage/SkillCatalog"
)
const SkillRules = require(
	"@game/ServerScriptService/Modules/Systems/Progression/SkillSystem/SystemPackage/SkillRules"
)

local driver = SkillCatalog.getTree("Driver") :: SkillCatalog.Tree
local control = SkillCatalog.find("VehicleControl") :: SkillCatalog.Skill
local turning = SkillCatalog.find("Turning") :: SkillCatalog.Skill
local turbo = SkillCatalog.find("Turbo") :: SkillCatalog.Skill
const PLENTY = 100000

describe("SkillRules", function()
	it("gives one skill point for each level", function()
		expect(SkillRules.getUnspent(driver, {}, 99)).toBe(0)
		expect(SkillRules.getUnspent(driver, {}, 100)).toBe(1)
		expect(SkillRules.getUnspent(driver, {}, 215)).toBe(2)
		expect(SkillRules.getUnspent(driver, { VehicleControl = 1 }, 215)).toBe(1)
	end)

	it("stops at the level that fills the whole tree", function()
		expect(SkillRules.getUnspent(driver, {}, PLENTY)).toBe(18)
	end)

	it("takes at most three points in a skill", function()
		expect(SkillRules.check(driver, control, { VehicleControl = 2 }, PLENTY)).toBe("Ready")
		expect(SkillRules.check(driver, control, { VehicleControl = 3 }, PLENTY)).toBe("Full")
	end)

	it("opens the later skills once enough points are in the tree", function()
		expect(SkillRules.check(driver, turning, { VehicleControl = 2 }, PLENTY)).toBe("Locked")
		expect(SkillRules.check(driver, turning, { VehicleControl = 3 }, PLENTY)).toBe("Ready")
		local eight: SkillRules.Points = { VehicleControl = 3, WeightReduction = 3, Turning = 2 }
		expect(SkillRules.check(driver, turbo, eight, PLENTY)).toBe("Locked")
		eight.Turning = 3
		expect(SkillRules.check(driver, turbo, eight, PLENTY)).toBe("Ready")
	end)

	it("moves the ultimate's points to whichever one the player picks", function()
		local points: SkillRules.Points = { VehicleControl = 3, Turbo = 2 }

		local shared = SkillRules.shareUltimate(driver, points, "TripMines")

		expect(shared.TripMines).toBe(2)
		expect(shared.Turbo).toBe(0)
		expect(shared.VehicleControl).toBe(3)
		expect(SkillRules.check(driver, turbo, shared, PLENTY)).toBe("Switch")
	end)

	it("keeps an ultimate from before there was a choice", function()
		expect(SkillRules.shareUltimate(driver, { Turbo = 2 }, nil).Turbo).toBe(2)
	end)

	it("doesn't count points from the other tree", function()
		expect(SkillRules.check(driver, turning, { QuickFeet = 3 }, PLENTY)).toBe("Locked")
	end)

	it("refuses a point the player has not earned", function()
		expect(SkillRules.check(driver, control, { VehicleControl = 1 }, 100)).toBe("NoPoints")
	end)
end)
