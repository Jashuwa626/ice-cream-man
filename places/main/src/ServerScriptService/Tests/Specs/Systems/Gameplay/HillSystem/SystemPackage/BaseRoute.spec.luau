--!strict

const JestGlobals = require("@game/ServerScriptService/Tests/Packages/JestGlobals")
const describe = JestGlobals.describe
const expect = JestGlobals.expect
const it = JestGlobals.it

const BaseRoute =
	require("@game/ServerScriptService/Modules/Systems/Gameplay/HillSystem/SystemPackage/BaseRoute")

const TRUCK_HALF_WIDTH = 4.5
const MOST_LEGS = 6

describe("BaseRoute", function()
	it("leads a truck around the spawn pad from anywhere in the base", function()
		local goals = {
			Vector3.new(0, 0, -100),
			Vector3.new(-46, 0, 94),
			Vector3.new(46, 0, 10),
			Vector3.new(0, 0, 66),
		}
		local failures = {}
		for x = -48, 48, 16 do
			for _, z in { 8, 20, 50, 80, 96 } do
				local start = Vector3.new(x, 0, z)
				if BaseRoute.crossesPad(start, start + Vector3.xAxis * 0.1, 0) then
					continue
				end
				for index, goal in goals do
					local position = start
					local isBlocked = false
					for _ = 1, MOST_LEGS do
						local waypoint = BaseRoute.getWaypoint(position, goal)
						isBlocked = isBlocked
							or BaseRoute.crossesPad(position, waypoint, TRUCK_HALF_WIDTH)
						position = waypoint
						if not BaseRoute.isInBase(position) then
							break
						end
					end
					local isThere = if BaseRoute.isInBase(goal)
						then (position - goal).Magnitude < 8
						else not BaseRoute.isInBase(position)
					if isBlocked or not isThere then
						table.insert(failures, `{start} to goal {index}`)
					end
				end
			end
		end

		expect(failures).toEqual({})
	end)
end)
