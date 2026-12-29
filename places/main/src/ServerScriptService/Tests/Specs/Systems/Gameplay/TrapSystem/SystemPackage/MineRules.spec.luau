--!strict

const JestGlobals = require("@game/ServerScriptService/Tests/Packages/JestGlobals")
const describe = JestGlobals.describe
const expect = JestGlobals.expect
const it = JestGlobals.it

const MineRules =
	require("@game/ServerScriptService/Modules/Systems/Gameplay/TrapSystem/SystemPackage/MineRules")

describe("MineRules", function()
	it.each({
		{ name = "standing on it", offset = Vector3.new(0, 3, 0), isHit = true },
		{ name = "clipping its edge", offset = Vector3.new(2, 3, 2), isHit = true },
		{ name = "walking past", offset = Vector3.new(4, 3, 0), isHit = false },
		{ name = "flying over it", offset = Vector3.new(0, 9, 0), isHit = false },
	})("tells whether a runner sets a mine off when $name", function(row)
		expect(MineRules.isStepping(row.offset)).toBe(row.isHit)
	end)

	it.each({ { roll = 0 }, { roll = 0.5 }, { roll = 1 } })(
		"spreads three mines around the truck with rolls of $roll",
		function(row)
			local landings = MineRules.getLandings(function()
				return row.roll
			end)

			local tooClose = {}
			for index, landing in landings do
				for other = index + 1, #landings do
					if (landing - landings[other]).Magnitude < MineRules.StepRadius * 4 then
						table.insert(tooClose, `{index} and {other}`)
					end
				end
			end
			expect(#landings).toBe(3)
			expect(tooClose).toEqual({})
		end
	)
end)
