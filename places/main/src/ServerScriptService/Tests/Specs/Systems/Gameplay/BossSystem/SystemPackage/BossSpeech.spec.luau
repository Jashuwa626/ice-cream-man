--!strict
const JestGlobals = require("@game/ServerScriptService/Tests/Packages/JestGlobals")
const describe = JestGlobals.describe
const expect = JestGlobals.expect
const it = JestGlobals.it

const BossSpeech = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/BossSystem/SystemPackage/BossSpeech"
)
const BossTypes =
	require("@game/ServerScriptService/Modules/Systems/Gameplay/BossSystem/SystemPackage/BossTypes")

const VOICE: BossTypes.Voice = {
	Speaker = { Tone = "Blip", Pitch = 400, Range = 0, Speed = 30 },
	Laugh = "Laugh",
	Yell = "Yell",
	Opening = "Opening",
	Taunts = { "Taunt 1", "Taunt 2" },
	Attacks = { Cones = { "Cones" }, Slam = { "Slam" }, Beam = { "Beam" } },
	Hurts = { "Hurt 1", "Hurt 2", "Hurt 3" },
	Defeat = "Defeat",
	Downs = { "Down" },
	Win = "Win",
}

local function say(
	getLine: (BossSpeech.Fight) -> BossSpeech.Line?,
	now: number,
	healthShare: number,
	stage: BossTypes.Stage?
): string?
	local line = getLine({
		Stage = stage or "Fighting" :: BossTypes.Stage,
		StageAt = 0,
		Now = now,
		HealthShare = healthShare,
	})
	return line and line.Text
end

describe("BossSpeech", function()
	it("opens the fight, taunts later, and has a last word", function()
		local getLine = BossSpeech.new(VOICE)

		expect(say(getLine, 1, 1)).toBe("Opening")
		expect(say(getLine, 6, 1)).toBe("Taunt 1")
		expect(say(getLine, 13.5, 1)).toBe("Taunt 2")
		expect(say(getLine, 14, 0, "Falling")).toBe("Yell")
	end)

	it("complains once as its health passes each mark", function()
		local getLine = BossSpeech.new(VOICE)

		expect(say(getLine, 1, 0.7)).toBe("Hurt 1")
		expect(say(getLine, 6, 0.7)).toBe("Taunt 1")
		expect(say(getLine, 7, 0.2)).toBe("Hurt 3")
	end)

	it("gloats over a runner that goes down, unless it is hurt itself", function()
		local getLine = BossSpeech.new(VOICE)
		local fight: BossSpeech.Fight = {
			Stage = "Fighting",
			StageAt = 0,
			Now = 9,
			HealthShare = 1,
			DownAt = 8.5,
		}

		local gloat = getLine(fight)
		fight.HealthShare = 0.7
		local complaint = getLine(fight)

		expect(gloat and gloat.Text).toBe("Down")
		expect(complaint and complaint.Text).toBe("Hurt 1")
	end)

	it("says nothing during its entrance", function()
		expect(say(BossSpeech.new(VOICE), 1, 1, "Entrance")).toBe(nil)
	end)
end)
