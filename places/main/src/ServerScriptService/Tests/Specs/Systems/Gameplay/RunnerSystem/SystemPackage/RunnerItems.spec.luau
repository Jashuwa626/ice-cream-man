--!strict

const JestGlobals = require("@game/ServerScriptService/Tests/Packages/JestGlobals")
const describe = JestGlobals.describe
const expect = JestGlobals.expect
const it = JestGlobals.it

const RunnerItems = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/RunnerSystem/SystemPackage/RunnerItems"
)

const BOTH: RunnerItems.Counts = { Hammer = 1, Banana = 5 }
const ORDER = RunnerItems.readOrder("")

describe("RunnerItems", function()
	it("keeps the item a player swapped to while it lasts", function()
		expect(RunnerItems.choose(BOTH, { Hammer = 1, Banana = 4 }, "Banana")).toBe("Banana")
	end)

	it("moves on to another item when the chosen one runs out", function()
		expect(RunnerItems.choose(BOTH, { Hammer = 0, Banana = 5 }, "Hammer")).toBe("Banana")
	end)

	it("puts a rocket launcher in the hand as soon as it is picked up", function()
		local now: RunnerItems.Counts = { Hammer = 1, Banana = 5, Launcher = 1 }

		expect(RunnerItems.choose(BOTH, now, "Banana")).toBe("Launcher")
	end)

	it("steps through only the carried items and back around", function()
		expect(RunnerItems.step(ORDER, BOTH, "Hammer", 1)).toBe("Banana")
		expect(RunnerItems.step(ORDER, BOTH, "Banana", 1)).toBe("Hammer")
		expect(RunnerItems.step(ORDER, {}, "Hammer", 1)).toBeNil()
	end)

	it("steps in the order the player put the slots in", function()
		local order = RunnerItems.move(ORDER, "Hammer", "Banana")

		expect(RunnerItems.step(order, { Hammer = 1, Banana = 1, RayGun = 1 }, "Banana", 1)).toBe(
			"Hammer"
		)
	end)

	it("reads a damaged slot order without losing or doubling an item", function()
		local order = RunnerItems.readOrder("Banana,Sword,Banana,,Hammer")

		expect(order[1]).toBe("Banana")
		expect(order[2]).toBe("Hammer")
		expect(#order).toBe(#RunnerItems.Items)
	end)
end)
