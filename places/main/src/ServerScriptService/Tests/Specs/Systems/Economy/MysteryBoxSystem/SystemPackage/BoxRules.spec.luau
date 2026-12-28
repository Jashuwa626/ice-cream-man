--!strict

const JestGlobals = require("@game/ServerScriptService/Tests/Packages/JestGlobals")
const describe = JestGlobals.describe
const expect = JestGlobals.expect
const it = JestGlobals.it

const BoxRules = require(
	"@game/ServerScriptService/Modules/Systems/Economy/MysteryBoxSystem/SystemPackage/BoxRules"
)

const PRIZES = {
	{ Id = "CommonA", Rarity = "Common" },
	{ Id = "CommonB", Rarity = "Common" },
	{ Id = "Star", Rarity = "Mythic" },
}

describe("BoxRules", function()
	it("shows chances that add up to 100", function()
		local total = 0
		for _, tier in BoxRules.Tiers do
			total += tier.Chance
		end

		expect(total).toBeCloseTo(100, 6)
	end)

	it("makes every tier rarer than the one before it", function()
		local offenders = {}
		for index = 2, #BoxRules.Tiers do
			if BoxRules.Tiers[index].Chance >= BoxRules.Tiers[index - 1].Chance then
				table.insert(offenders, BoxRules.Tiers[index].Name)
			end
		end

		expect(offenders).toEqual({})
	end)

	it.each({
		{ 0, "Common" },
		{ 54.99, "Common" },
		{ 55, "Uncommon" },
		{ 82, "Rare" },
		{ 96, "Legendary" },
		{ 99.59, "Legendary" },
		{ 99.61, "Mythic" },
	} :: { { any } })("turns a roll of %s into %s", function(roll: number, expected: string)
		expect(BoxRules.pickTier(roll).Name).toBe(expected)
	end)

	it("splits a tier's chance evenly between its prizes", function()
		expect(BoxRules.getChance(PRIZES, PRIZES[1])).toBe(27.5)
	end)
end)
