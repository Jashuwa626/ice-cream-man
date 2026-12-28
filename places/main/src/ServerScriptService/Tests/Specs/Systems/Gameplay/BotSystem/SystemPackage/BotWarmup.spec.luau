--!strict

const JestGlobals = require("@game/ServerScriptService/Tests/Packages/JestGlobals")
const describe = JestGlobals.describe
const expect = JestGlobals.expect
const it = JestGlobals.it

const BotWarmup =
	require("@game/ServerScriptService/Modules/Systems/Gameplay/BotSystem/SystemPackage/BotWarmup")

describe("BotWarmup", function()
	it("never has two waiting bots start the same thing with somebody", function()
		local random = Random.new(5)
		local repeats = {}
		for _ = 1, 50 do
			local deck: { BotWarmup.Activity } = {}
			local taken: { [BotWarmup.Activity]: boolean? } = {}
			for _ = 1, 4 do
				local favorite: BotWarmup.Activity = BotWarmup.drawFavorite(deck, random)
				local activity: BotWarmup.Activity =
					BotWarmup.pickActivity(favorite, taken, true, random)
				if taken[activity] and activity ~= "LookAround" then
					table.insert(repeats, activity)
				end
				taken[activity] = true
			end
		end

		expect(repeats).toEqual({})
	end)

	it("gives every bot in a match its own favorite", function()
		local deck: { BotWarmup.Activity } = {}
		local seen: { [BotWarmup.Activity]: boolean? } = {}
		local count = 0
		for _ = 1, 4 do
			local favorite: BotWarmup.Activity = BotWarmup.drawFavorite(deck, Random.new(9))
			if not seen[favorite] then
				count += 1
			end
			seen[favorite] = true
		end

		expect(count).toBe(4)
	end)

	it("never greets or dances with nobody around", function()
		local random = Random.new(3)
		local wrong = {}
		for _ = 1, 60 do
			local activity: BotWarmup.Activity = BotWarmup.pickActivity("Dance", {}, false, random)
			if activity ~= "Stroll" and activity ~= "LookAround" then
				table.insert(wrong, activity)
			end
		end

		expect(wrong).toEqual({})
	end)
end)
