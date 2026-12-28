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
		{ 59.99, "Common" },
		{ 60, "Uncommon" },
		{ 88, "Rare" },
		{ 98.5, "Legendary" },
		{ 99.69, "Legendary" },
		{ 99.71, "Mythic" },
		{ 99.98, "Transcendent" },
	} :: { { any } })("turns a roll of %s into %s", function(roll: number, expected: string)
		expect(BoxRules.pickTier(roll).Name).toBe(expected)
	end)

	it("splits a tier's chance evenly between its prizes", function()
		expect(BoxRules.getChance(PRIZES, PRIZES[1])).toBe(30)
	end)

	it("makes a prize of half the weight half as likely", function()
		local prizes = {
			{ Id = "Cheap", Rarity = "Mythic", Weight = 2 },
			{ Id = "Costly", Rarity = "Mythic", Weight = 1 },
		}

		expect(BoxRules.getChance(prizes, prizes[1])).toBeCloseTo(0.18, 6)
		expect(BoxRules.getChance(prizes, prizes[2])).toBeCloseTo(0.09, 6)
	end)

	it("makes a lucky box slightly better in every tier above the first", function()
		local total = 0
		local offenders = {}
		for index, tier in BoxRules.Tiers do
			local chance = BoxRules.getTierChance(tier, true)
			total += chance
			if index > 1 and chance <= tier.Chance then
				table.insert(offenders, tier.Name)
			end
		end

		expect(total).toBeCloseTo(100, 6)
		expect(offenders).toEqual({})
	end)
end)
