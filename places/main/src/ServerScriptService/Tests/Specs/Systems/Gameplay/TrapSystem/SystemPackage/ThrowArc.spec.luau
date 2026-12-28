--!strict

const JestGlobals = require("@game/ServerScriptService/Tests/Packages/JestGlobals")
const afterEach = JestGlobals.afterEach
const beforeEach = JestGlobals.beforeEach
const describe = JestGlobals.describe
const expect = JestGlobals.expect
const it = JestGlobals.it

const ThrowArc =
	require("@game/ServerScriptService/Modules/Systems/Gameplay/TrapSystem/SystemPackage/ThrowArc")

-- Far from anything else in the place.
const GROUND = Vector3.new(9000, 500, 9000)
const HAND = GROUND + Vector3.yAxis * 5

describe("ThrowArc", function()
	local map: Folder

	beforeEach(function()
		map = Instance.new("Folder")
		local ground = Instance.new("Part")
		ground.Anchored = true
		ground.Size = Vector3.new(100, 2, 100)
		ground.Position = GROUND - Vector3.yAxis
		ground.Parent = map
		map.Parent = workspace
	end)

	afterEach(function()
		map:Destroy()
	end)

	it("lands every throw on the ground, wherever the player aims", function()
		local aims: { [string]: Vector3 } = {
			AtTheRoad = GROUND + Vector3.zAxis * -20,
			AtTheSky = HAND + Vector3.new(0, 300, -400),
			AtTheirFeet = GROUND,
			FarAway = GROUND + Vector3.zAxis * -900,
		}

		local lost = {}
		for name, aim in pairs(aims) do
			local arc = ThrowArc.trace(HAND, aim, map)
			local final = arc.Points[#arc.Points]
			if not arc.Landing or math.abs(final.Y - GROUND.Y) > 0.6 then
				table.insert(lost, name)
			end
		end

		expect(lost).toEqual({})
	end)

	it("stops at the last ground when thrown off the edge of the map", function()
		local hand = HAND + Vector3.xAxis * 40

		local arc = ThrowArc.trace(hand, hand + Vector3.xAxis * 200, map)

		expect(arc.Landing).toBeDefined()
	end)

	it("throws farther with more reach", function()
		local aim = GROUND + Vector3.zAxis * -900

		local usual = ThrowArc.trace(HAND, aim, map)
		local far = ThrowArc.trace(HAND, aim, map, 1.3)

		expect(far.Points[#far.Points].Z).toBeLessThan(usual.Points[#usual.Points].Z)
	end)

	it("keeps the longest throw low enough to stay on screen", function()
		local arc = ThrowArc.trace(HAND, GROUND + Vector3.zAxis * -900, map)

		local highest = 0
		for _, point in arc.Points do
			highest = math.max(highest, point.Y - HAND.Y)
		end

		expect(highest).toBeLessThan(7)
	end)
end)
