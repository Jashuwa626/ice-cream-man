--!strict

const JestGlobals = require("@game/ServerScriptService/Tests/Packages/JestGlobals")
const describe = JestGlobals.describe
const expect = JestGlobals.expect
const it = JestGlobals.it

const QueueRules =
	require("@game/ServerScriptService/Modules/Systems/Gameplay/HubSystem/SystemPackage/QueueRules")

describe("QueueRules", function()
	it("counts down for longer while somebody is still outside the ring", function()
		local withStragglers = QueueRules.getCountdown(1, 3, false)
		local withEverybody = QueueRules.getCountdown(3, 3, false)

		expect(withStragglers).toBe(30)
		expect(withEverybody).toBe(10)
	end)

	it("starts somebody's first game almost at once", function()
		expect(QueueRules.getCountdown(1, 3, true)).toBeLessThanOrEqual(3)
	end)

	it.each({
		{
			name = "early, no bots",
			secondsIn = 10,
			hasBot = false,
			hasPlayed = false,
			canJoin = true,
		},
		{
			name = "late, no bots",
			secondsIn = 60,
			hasBot = false,
			hasPlayed = false,
			canJoin = false,
		},
		{
			name = "late, with a bot",
			secondsIn = 60,
			hasBot = true,
			hasPlayed = false,
			canJoin = true,
		},
		{
			name = "a newcomer, no bots",
			secondsIn = 60,
			hasBot = false,
			hasPlayed = false,
			isNewcomer = true,
			canJoin = true,
		},
		{ name = "after a turn", secondsIn = 10, hasBot = true, hasPlayed = true, canJoin = false },
	})("decides whether a late player gets in: $name", function(case)
		local canJoin = QueueRules.canJoinLate(
			case.secondsIn,
			case.hasBot,
			case.hasPlayed,
			case.isNewcomer == true
		)

		expect(canJoin).toBe(case.canJoin)
	end)
end)
