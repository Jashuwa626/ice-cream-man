--!strict

const JestGlobals = require("@game/ServerScriptService/Tests/Packages/JestGlobals")
const describe = JestGlobals.describe
const expect = JestGlobals.expect
const it = JestGlobals.it

const QuestRules = require(
	"@game/ServerScriptService/Modules/Systems/Progression/QuestSystem/SystemPackage/QuestRules"
)

const DAY = 20800

describe("QuestRules", function()
	it("offers three quests a day and never repeats one the next day", function()
		local offenders: { string } = {}
		for day = DAY, DAY + 59 do
			local today = QuestRules.getQuests(day)
			local tomorrow = QuestRules.getQuests(day + 1)
			if #today ~= 3 then
				table.insert(offenders, tostring(day))
			end
			for _, quest in today do
				if table.find(tomorrow, quest) then
					table.insert(offenders, `{day} {quest.Id}`)
				end
			end
		end

		expect(offenders).toEqual({})
	end)

	it("saves every quest under a name of its own", function()
		local seen: { [string]: boolean? } = {}
		local offenders: { string } = {}
		for _, list in QuestRules.Lists do
			for _, quest in list do
				if seen[quest.Id] then
					table.insert(offenders, quest.Id)
				end
				seen[quest.Id] = true
			end
		end

		expect(offenders).toEqual({})
	end)

	it("keeps today's progress and starts over the next day", function()
		local quest = QuestRules.Lists[3][4]
		local mark = QuestRules.toMark(DAY, 7)

		expect(QuestRules.getDone(quest, mark, DAY)).toBe(7)
		expect(QuestRules.getDone(quest, mark, DAY + 1)).toBe(0)
		expect(QuestRules.getDone(quest, nil, DAY)).toBe(0)
	end)

	it("changes quests at midnight UTC", function()
		local midnight = DAY * 86400

		expect(QuestRules.getDay(midnight - 1)).toBe(DAY - 1)
		expect(QuestRules.getDay(midnight)).toBe(DAY)
		expect(QuestRules.getSecondsLeft(midnight - 60)).toBe(60)
	end)
end)
