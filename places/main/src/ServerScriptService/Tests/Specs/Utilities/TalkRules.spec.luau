--!strict
const JestGlobals = require("@game/ServerScriptService/Tests/Packages/JestGlobals")
const describe = JestGlobals.describe
const expect = JestGlobals.expect
const it = JestGlobals.it

const TalkRules = require("@game/ServerScriptService/Modules/Utilities/TalkRules")

describe("TalkRules", function()
	it("beeps on every second letter of a word", function()
		const beats = TalkRules.getBeats("hello", 10, 0)

		expect(#beats).toBe(3)
		expect(beats[2].Time).toBeCloseTo(0.2)
	end)

	it("waits after a sentence", function()
		const plain = TalkRules.getBeats("go go", 10, 0)
		const stopped = TalkRules.getBeats("go. go", 10, 0)

		expect(stopped[2].Time).toBeGreaterThan(plain[2].Time)
	end)

	it("goes up at the end of a question", function()
		const asked = TalkRules.getBeats("were you there?", 10, 0)
		const told = TalkRules.getBeats("were you there.", 10, 0)

		expect(asked[#asked].Pitch).toBeGreaterThan(told[#told].Pitch)
		expect(asked[1].Pitch).toBe(told[1].Pitch)
	end)

	it("is higher and louder when shouted", function()
		const shouted = TalkRules.getBeats("COME", 10, 0)[1]
		const said = TalkRules.getBeats("come", 10, 0)[1]

		expect(shouted.Pitch).toBeGreaterThan(said.Pitch)
		expect(shouted.Volume).toBeGreaterThan(said.Volume)
	end)

	it("says nothing for a line without letters", function()
		expect(TalkRules.getBeats("... ?!", 10, 0)).toEqual({})
		expect(TalkRules.getSeconds("...", 10)).toBe(0)
	end)
end)
