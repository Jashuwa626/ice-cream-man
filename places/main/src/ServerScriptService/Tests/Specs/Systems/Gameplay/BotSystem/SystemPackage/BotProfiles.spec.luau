--!strict

const JestGlobals = require("@game/ServerScriptService/Tests/Packages/JestGlobals")
const describe = JestGlobals.describe
const expect = JestGlobals.expect
const it = JestGlobals.it

const BotProfiles = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/BotSystem/SystemPackage/BotProfiles"
)

describe("BotProfiles", function()
	it("gives a team of three one bot of each skill", function()
		local deck: { BotProfiles.SkillName } = {}
		local taken: { [string]: boolean? } = {}
		local random = Random.new(1)

		local skills: { string } = {}
		for _ = 1, 3 do
			table.insert(skills, BotProfiles.create(deck, taken, random).Skill)
		end

		table.sort(skills)
		expect(skills).toEqual({ "Pro", "Regular", "Rookie" })
	end)

	it("makes at most one of four bots a straggler", function()
		local deck: { BotProfiles.Role } = {}
		local random = Random.new(3)

		local stragglers = 0
		for _ = 1, 4 do
			if BotProfiles.drawRole(deck, random) == "Straggler" then
				stragglers += 1
			end
		end

		expect(stragglers).toBe(1)
	end)

	it("never gives two bots the same name", function()
		local deck: { BotProfiles.SkillName } = {}
		local taken: { [string]: boolean? } = {}
		local random = Random.new(2)

		local seen: { [string]: boolean? } = {}
		local repeats: { string } = {}
		for _ = 1, 300 do
			local name = BotProfiles.create(deck, taken, random).Name
			if seen[name] then
				table.insert(repeats, name)
			end
			seen[name] = true
		end

		expect(repeats).toEqual({})
	end)
end)
