--!strict

const JestGlobals = require("@game/ServerScriptService/Tests/Packages/JestGlobals")
const describe = JestGlobals.describe
const expect = JestGlobals.expect
const it = JestGlobals.it

const SettingsRules = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/SettingsSystem/SystemPackage/SettingsRules"
)

describe("SettingsRules", function()
	it("keeps good settings and swaps bad ones for safe values", function()
		local settings = SettingsRules.read({
			Music = 0 / 0,
			Sounds = 99,
			IsMusicMuted = "yes",
			HasVoice = false,
			TruckSong = 7,
			Hotbar = string.rep("Banana,", 100),
		})

		expect(settings).toEqual({
			Music = 10,
			Sounds = 10,
			IsMusicMuted = false,
			HasMatchMusic = false,
			HasVoice = false,
			HasCalmCamera = false,
			HasBuzz = true,
			TruckSong = "",
			Hotbar = "",
		})
	end)
end)
