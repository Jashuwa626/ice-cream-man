--!strict

const JestGlobals = require("@game/ServerScriptService/Tests/Packages/JestGlobals")
const afterEach = JestGlobals.afterEach
const describe = JestGlobals.describe
const expect = JestGlobals.expect
const it = JestGlobals.it

const HillLayout = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/HillSystem/SystemPackage/HillLayout"
)
const VehicleCatalog = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/VehicleSystem/SystemPackage/VehicleCatalog"
)

const MAPS = {
	"StorybookForest",
	"SunnyPier",
	"SanFrancisco",
	"MountKaboom",
	"StarfallSteps",
	"SundaeSummit",
}

-- Goes through every haven of every map.
local function forEachHaven(visit: (haven: HillLayout.Cubby, name: string) -> ())
	for _, mapId in MAPS do
		HillLayout.usePlan(mapId)
		for _, haven in HillLayout.getCubbies() do
			visit(haven, `{mapId} {haven.Index}`)
		end
	end
end

describe("HillLayout", function()
	afterEach(function()
		HillLayout.usePlan(nil)
	end)

	it("starts the volcano on the left and breaks its zigzag", function()
		HillLayout.usePlan("MountKaboom")
		local cubbies = HillLayout.getCubbies()

		local repeats = 0
		local pairs = 0
		for index = 2, #cubbies do
			if cubbies[index].Distance == cubbies[index - 1].Distance then
				pairs += 1
			elseif cubbies[index].Side == cubbies[index - 1].Side then
				repeats += 1
			end
		end

		expect(cubbies[1].Side).toBe(-1)
		expect(pairs).toBeGreaterThan(0)
		expect(repeats).toBeGreaterThan(0)
	end)

	it("never lets a haven or its trails run into the next one on that side", function()
		local crowded = {}
		local last: { [string]: number? } = {}
		forEachHaven(function(haven, name)
			local key = `{string.match(name, "%a+")} {haven.Side}`
			local from = last[key]
			if from and haven.Distance - HillLayout.CubbyHalfLength < from then
				table.insert(crowded, name)
			end
			local highest = haven.Distance
			for _, trail in HillLayout.getTrails(haven) do
				for _, spot in trail do
					highest = math.max(highest, spot.Z)
				end
			end
			last[key] = highest + HillLayout.TrailWidth / 2
		end)

		expect(crowded).toEqual({})
	end)

	it("shelters a runner between the pillars in the road, and nobody beside them", function()
		HillLayout.usePlan("MountKaboom")
		local distance = HillLayout.VolcanoIsland.Distance

		local isInside = HillLayout.isSheltered(HillLayout.toWorld(0, 3, distance))
		local isBeside = HillLayout.isSheltered(HillLayout.toWorld(14, 3, distance))

		expect(isInside).toBe(true)
		expect(isBeside).toBe(false)
	end)

	it("staggers cubbies so each one faces the gap before the next", function()
		local offenders = {}
		local cubbies = HillLayout.getCubbies()
		for index = 2, #cubbies do
			if cubbies[index].Side == cubbies[index - 1].Side then
				table.insert(offenders, index)
			end
		end

		expect(#cubbies).toBeGreaterThan(1)
		expect(offenders).toEqual({})
	end)

	it("keeps every vehicle too wide for a cubby door", function()
		local offenders = {}
		for _, vehicle in VehicleCatalog.Vehicles do
			if vehicle.Size.X <= HillLayout.DoorWidth then
				table.insert(offenders, vehicle.Id)
			end
		end

		expect(offenders).toEqual({})
	end)

	it("leaves every vehicle room to turn around in the street", function()
		local offenders = {}
		for _, vehicle in VehicleCatalog.Vehicles do
			if vehicle.Stats.TurnRadius * 2 + vehicle.Size.X > HillLayout.getRampWidth() then
				table.insert(offenders, vehicle.Id)
			end
		end

		expect(offenders).toEqual({})
	end)

	it("lets a runner reach the first haven before the fastest truck gets there", function()
		const RUNNER_SPEED = 11
		const HEAD_START = 5
		local start = HillLayout.BasePosition - Vector3.zAxis * HillLayout.SafePadSize.Z / 2
		local topSpeed = 0
		for _, vehicle in VehicleCatalog.Vehicles do
			topSpeed = math.max(topSpeed, vehicle.Stats.DownhillSpeed)
		end

		local tooFar = {}
		for _, mapId in MAPS do
			HillLayout.usePlan(mapId)
			local door = HillLayout.getShopFront(HillLayout.getCubbies()[1]).Position
			local runnerSeconds = (door - start).Magnitude / RUNNER_SPEED
			local truckSeconds = HEAD_START
				+ (HillLayout.VehicleSpawn.Position - door).Magnitude / topSpeed
			if runnerSeconds >= truckSeconds then
				table.insert(tooFar, mapId)
			end
		end

		expect(tooFar).toEqual({})
	end)

	it("knows which haven a runner is standing in", function()
		local wrong = {}
		forEachHaven(function(haven, name)
			local inside = HillLayout.getShopFront(haven) * Vector3.new(0, 3, 8)
			if HillLayout.findHaven(inside) ~= haven.Index then
				table.insert(wrong, name)
			end
		end)

		expect(wrong).toEqual({})
	end)

	it(
		"brings every trail out on its own side, uphill of its haven and short of the top",
		function()
			local offenders = {}
			forEachHaven(function(haven, name)
				for _, trail in HillLayout.getTrails(haven) do
					local mouth = trail[#trail]
					local isOnSide = math.sign(mouth.X) == haven.Side
					local isUphill = mouth.Z > haven.Distance + HillLayout.CubbyHalfLength
					if not isOnSide or not isUphill or mouth.Z > HillLayout.RampLength - 20 then
						table.insert(offenders, name)
					end
				end
			end)

			expect(offenders).toEqual({})
		end
	)

	it("puts a runner back on the road within about five seconds of leaving a haven", function()
		const RUNNER_SPEED = 14
		local slow = {}
		forEachHaven(function(haven, name)
			for _, trail in HillLayout.getTrails(haven) do
				local length = 0
				for index = 2, #trail do
					length += (trail[index] - trail[index - 1]).Magnitude
				end
				if length / RUNNER_SPEED > 5 then
					table.insert(slow, name)
				end
			end
		end)

		expect(slow).toEqual({})
	end)

	it("gives exactly two havens on every map a way out in back", function()
		local counts: { [string]: number } = {}
		for _, mapId in MAPS do
			HillLayout.usePlan(mapId)
			counts[mapId] = 0
			for _, haven in HillLayout.getCubbies() do
				if #HillLayout.getTrails(haven) > 0 then
					counts[mapId] += 1
				end
			end
		end

		expect(counts).toEqual({
			StorybookForest = 2,
			SunnyPier = 2,
			SanFrancisco = 2,
			MountKaboom = 2,
			StarfallSteps = 2,
			SundaeSummit = 2,
		})
	end)

	it("does not count a runner on the trail as inside a haven", function()
		local wrong = {}
		forEachHaven(function(haven, name)
			for _, trail in HillLayout.getTrails(haven) do
				local corner = trail[2]
				if HillLayout.findHaven(HillLayout.toWorld(corner.X, 3, corner.Z)) then
					table.insert(wrong, name)
				end
			end
		end)

		expect(wrong).toEqual({})
	end)

	it("keeps every vehicle too wide for a trail's mouth", function()
		local offenders = {}
		for _, vehicle in VehicleCatalog.Vehicles do
			if vehicle.Size.X <= HillLayout.BackExitWidth + 1 then
				table.insert(offenders, vehicle.Id)
			end
		end

		expect(offenders).toEqual({})
	end)

	it("finds no haven for a runner in the road", function()
		local middleOfRoad = HillLayout.toWorld(0, 3, 60)

		expect(HillLayout.findHaven(middleOfRoad)).toBeNil()
	end)
end)
