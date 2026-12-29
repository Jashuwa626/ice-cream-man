--!strict

const JestGlobals = require("@game/ServerScriptService/Tests/Packages/JestGlobals")
const describe = JestGlobals.describe
const expect = JestGlobals.expect
const it = JestGlobals.it

const BossRules =
	require("@game/ServerScriptService/Modules/Systems/Gameplay/BossSystem/SystemPackage/BossRules")
const BossTypes =
	require("@game/ServerScriptService/Modules/Systems/Gameplay/BossSystem/SystemPackage/BossTypes")

const TICK = 0.05

-- Who an attack hits when they stand still for all of it.
local function isHitWhileStanding(attack: BossTypes.Attack, position: Vector3): boolean
	local time = 0
	while time < 12 do
		if BossRules.isHit(attack, position, time, time + TICK) then
			return true
		end
		time += TICK
	end
	return false
end

describe("BossRules", function()
	it("drops each sprayed treat on its own mark, and nowhere else", function()
		local attack: BossTypes.Attack = {
			Kind = "Spray",
			Cast = "Shake",
			Missile = "Sprinkle",
			StartsAt = 0,
			Spots = { Vector3.new(0, 0, 0), Vector3.new(40, 0, 0) },
		}

		expect(isHitWhileStanding(attack, Vector3.new(0, 0, 0))).toBe(true)
		expect(isHitWhileStanding(attack, Vector3.new(40, 0, 0))).toBe(true)
		expect(isHitWhileStanding(attack, Vector3.new(20, 0, 0))).toBe(false)
	end)

	it("hits the marked lane first, then the one beside it", function()
		local attack: BossTypes.Attack = {
			Kind = "Stripes",
			Cast = "Snap",
			StartsAt = 0,
			Spots = { Vector3.new(0, 0, 0), Vector3.new(40, 0, 0) },
		}
		local first, second = BossRules.getStripeTimes(attack)
		local marked = Vector3.new(0, 0, 0)
		local beside = Vector3.new(20, 0, 0)

		expect(BossRules.isHit(attack, marked, first, first + TICK)).toBe(true)
		expect(BossRules.isHit(attack, beside, first, first + TICK)).toBe(false)
		expect(BossRules.isHit(attack, marked, second, second + TICK)).toBe(false)
		expect(BossRules.isHit(attack, beside, second, second + TICK)).toBe(true)
	end)

	it("gets tougher with each real player, and gives the last one standing a chance", function()
		local alone = BossRules.getHealth(1, 1)
		local team = BossRules.getHealth(4, 1)

		expect(team).toBeGreaterThan(alone * 2)
		expect(BossRules.getPressure(4)).toBeGreaterThan(BossRules.getPressure(1))
		expect(team / BossRules.getDamageShare(4, 1)).toBeCloseTo(alone)
	end)

	it("can be beaten by bots once every player is down", function()
		expect(BossRules.getDamageShare(1, 0)).toBeGreaterThan(1)
		expect(BossRules.getDamageShare(0, 0)).toBe(1)
	end)

	it("cracks the floor the same way on both sides, wherever it aims", function()
		local uneven = {}
		for _, count in { 5, 6 } do
			for aim = -1.5, 1.5, 0.25 do
				local angles = BossRules.getCrackAngles(count, aim)
				for crack = 1, count do
					if math.abs(angles[crack] + angles[count + 1 - crack]) > 0.0001 then
						table.insert(uneven, `{count} cracks aimed {aim}`)
					end
				end
			end
		end

		expect(uneven).toEqual({})
	end)
end)
