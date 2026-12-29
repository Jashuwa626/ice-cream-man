--!strict

const JestGlobals = require("@game/ServerScriptService/Tests/Packages/JestGlobals")
const afterEach = JestGlobals.afterEach
const beforeEach = JestGlobals.beforeEach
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
	it("counts winding maps and longer maps as harder than a straight road", function()
		local straight = HillCourse.getChallenge(HillCourse.get("SunnyPier"), 540)
		local winding = HillCourse.getChallenge(HillCourse.get("StarfallSteps"), 540)
		local long = HillCourse.getChallenge(HillCourse.get("SunnyPier"), 900)

		expect(winding).toBeGreaterThan(straight)
		expect(long).toBeGreaterThan(straight)
	end)

	it("keeps flower beds clear of haven doors and trail ends", function()
		local blocked = {}
		for _, cubby in HillLayout.getCubbies() do
			local edge = cubby.Side * HillLayout.getRampWidth() / 2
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
				local isOffRoad = math.abs(across) > HillLayout.getRoadWidth() / 2
				if isOffRoad or HillCourse.isInBed(COURSE, across, bed.Distance, 1) then
					table.insert(tooTight, bed.Distance)
				end
			end
		end

		expect(tooTight).toEqual({})
	end)

	it("steers a driver through each gap in turn", function()
		local position = Vector3.new(0, 0, HillCourse.CurvesFrom - 10)
		local goal = Vector3.new(0, 0, HillCourse.CurvesTo + 10)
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
			local position = Vector3.new(startAcross, 0, island.Distance - 130)
			local goal = Vector3.new(-startAcross, 0, island.Distance + 130)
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

	describe("in the terraced town", function()
		const TOWN = HillCourse.get("StarfallSteps")
		const TRUCK_HALF_WIDTH = 4.1

		beforeEach(function()
			HillLayout.usePlan("StarfallSteps")
		end)
		afterEach(function()
			HillLayout.usePlan(nil)
		end)

		-- Walks there in short steps, asking the way at each one, and returns every
		-- spot that is not free.
		local function travel(
			traveler: "Runner" | "Truck",
			from: Vector3,
			goal: Vector3,
			isBlocked: (Vector3) -> boolean
		): { string }
			local hits = {}
			local position = from
			for _ = 1, 2000 do
				local waypoint = HillCourse.getWayThroughTerraces(TOWN, position, goal, traveler)
				local offset = waypoint - position
				if offset.Magnitude < 1 then
					if waypoint == goal then
						return hits
					end
					position = waypoint
					continue
				end
				position += offset.Unit * 0.5
				if isBlocked(position) then
					table.insert(hits, `{position}`)
				end
			end
			table.insert(hits, `never got from {from} to {goal}`)
			return hits
		end

		it("leads a truck past every row of houses, both ways", function()
			local hits = {}
			for _, across in { -30, 0, 30 } do
				for _, trip in { { 500, 20 }, { 20, 500 }, { 500, 198 }, { 130, 400 } } do
					local from = Vector3.new(across, 0, trip[1])
					local goal = Vector3.new(-across, 0, trip[2])
					local found = travel("Truck", from, goal, function(spot)
						return HillCourse.isInTerrace(TOWN, spot.X, spot.Z, TRUCK_HALF_WIDTH)
					end)
					table.move(found, 1, #found, #hits + 1, hits)
				end
			end

			expect(hits).toEqual({})
		end)

		it("winds the road past every row without a turn too tight for any truck", function()
			local problems = {}
			local function at(distance: number): Vector2
				return Vector2.new(HillCourse.getRoadAcross(TOWN, distance), distance)
			end
			for distance = 1, HillLayout.RampLength - 1 do
				local before = at(distance) - at(distance - 1)
				local after = at(distance + 1) - at(distance)
				-- At full speed a truck needs about this much room to come around.
				if math.abs(before:Angle(after, true)) > 1 / 25 then
					table.insert(problems, `tight at {distance}`)
				end
				if HillCourse.isInTerrace(TOWN, at(distance).X, distance, 6) then
					table.insert(problems, `blocked at {distance}`)
				end
			end

			expect(problems).toEqual({})
		end)

		it("leads a runner from each haven to the next without walking into a wall", function()
			local hits = {}
			local function isInWall(spot: Vector3): boolean
				if not HillCourse.isInTerrace(TOWN, spot.X, spot.Z, 0) then
					return false
				end
				for _, terrace in TOWN.Terraces do
					for _, opening in HillCourse.getOpenings(terrace) do
						local isLevel = math.abs(spot.Z - terrace.Distance)
							<= HillCourse.TerraceDepth / 2
						if
							isLevel
							and math.abs(spot.X - opening.Across) < opening.Width / 2 - 1
						then
							return false
						end
					end
				end
				return true
			end
			local cubbies = HillLayout.getCubbies()
			for index = 2, #cubbies do
				local edge = HillLayout.getRampWidth() / 2 - 4
				local from =
					Vector3.new(cubbies[index - 1].Side * edge, 0, cubbies[index - 1].Distance)
				local goal = Vector3.new(cubbies[index].Side * edge, 0, cubbies[index].Distance)
				local found = travel("Runner", from, goal, isInWall)
				table.move(found, 1, #found, #hits + 1, hits)
			end

			expect(hits).toEqual({})
		end)

		it("keeps doors, and trail ends clear of the houses", function()
			local blocked = {}
			local function check(name: string, across: number, distance: number, clearance: number)
				if HillCourse.isInTerrace(TOWN, across, distance, clearance) then
					table.insert(blocked, name)
				end
			end
			for _, cubby in HillLayout.getCubbies() do
				local edge = cubby.Side * (HillLayout.getRampWidth() / 2 - 3)
				check(`door {cubby.Index}`, edge, cubby.Distance, HillLayout.CubbyHalfLength)
				for _, mouth in HillLayout.getTrailMouths(cubby) do
					check(`trail {cubby.Index}`, edge, mouth, HillLayout.BackExitWidth / 2)
				end
			end

			expect(blocked).toEqual({})
		end)
	end)
end)
