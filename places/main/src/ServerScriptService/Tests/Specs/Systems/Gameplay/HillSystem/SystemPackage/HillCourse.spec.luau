--!strict

const JestGlobals = require("@game/ServerScriptService/Tests/Packages/JestGlobals")
const describe = JestGlobals.describe
const expect = JestGlobals.expect
const it = JestGlobals.it

const HillCourse = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/HillSystem/SystemPackage/HillCourse"
)
const HillLayout = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/HillSystem/SystemPackage/HillLayout"
)
const VehicleCatalog = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/VehicleSystem/SystemPackage/VehicleCatalog"
)

const COURSE = HillCourse.get("SanFrancisco")

describe("HillCourse", function()
	it("keeps flower beds clear of haven doors and trail ends", function()
		local blocked = {}
		for _, cubby in HillLayout.getCubbies() do
			local edge = cubby.Side * HillLayout.RampWidth / 2
			local openings = HillLayout.getTrailMouths(cubby)
			table.insert(openings, cubby.Distance)
			for _, distance in openings do
				if HillCourse.isInBed(COURSE, edge, distance, HillLayout.DoorWidth / 2) then
					table.insert(blocked, distance)
				end
			end
		end

		expect(blocked).toEqual({})
	end)

	it("leaves every vehicle room to pass each flower bed", function()
		local widest = 0
		for _, vehicle in VehicleCatalog.Vehicles do
			widest = math.max(widest, vehicle.Size.X)
		end

		local tooTight = {}
		for _, bed in COURSE.Beds do
			for _, offset in { -widest / 2, 0, widest / 2 } do
				local across = HillCourse.getBend(COURSE, bed.Distance) + offset
				local isOffRoad = math.abs(across) > HillLayout.RoadWidth / 2
				if isOffRoad or HillCourse.isInBed(COURSE, across, bed.Distance, 1) then
					table.insert(tooTight, bed.Distance)
				end
			end
		end

		expect(tooTight).toEqual({})
	end)

	it("steers a driver through each gap in turn", function()
		local position = Vector3.new(0, 0, 160)
		local goal = Vector3.new(0, 0, 380)
		local hits = {}
		for _ = 1, 20 do
			local waypoint = HillCourse.getWaypoint(COURSE, position, goal)
			if HillCourse.isInBed(COURSE, waypoint.X, waypoint.Z, 2) then
				table.insert(hits, waypoint.Z)
			end
			position = waypoint
		end

		expect(hits).toEqual({})
		expect(position).toEqual(goal)
	end)

	it("steers around the haven in the volcano's road and on to the goal", function()
		local course = HillCourse.get("MountKaboom")
		local island = HillLayout.VolcanoIsland
		local hits = {}
		for _, startAcross in { -20, 0, 6, 20 } do
			local position = Vector3.new(startAcross, 0, 120)
			local goal = Vector3.new(-startAcross, 0, 400)
			for _ = 1, 6 do
				local waypoint = HillCourse.getWaypoint(course, position, goal)
				local middle = Vector3.new(0, 0, island.Distance)
				if HillLayout.getDistanceToLine({ position, waypoint }, middle) < island.Reach then
					table.insert(hits, startAcross)
				end
				position = waypoint
				if position == goal then
					break
				end
			end
			if position ~= goal then
				table.insert(hits, startAcross)
			end
		end

		expect(hits).toEqual({})
	end)
end)
