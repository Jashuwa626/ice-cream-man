--!strict

const JestGlobals = require("@game/ServerScriptService/Tests/Packages/JestGlobals")
const describe = JestGlobals.describe
const expect = JestGlobals.expect
const it = JestGlobals.it

const CoinScatter = require(
	"@game/ServerScriptService/Modules/Systems/Economy/WalletSystem/Implementation/CoinScatter"
)
const HillCourse = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/HillSystem/SystemPackage/HillCourse"
)
const HillLayout = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/HillSystem/SystemPackage/HillLayout"
)

local function isOnRoad(spot: Vector3): boolean
	local across = math.abs(HillLayout.toHill(spot).X)
	return across <= HillLayout.getRoadWidth() / 2 and HillLayout.isOnRamp(spot)
end

local function isOnTrail(spot: Vector3): boolean
	local hill = HillLayout.toHill(spot)
	local flat = Vector3.new(hill.X, 0, hill.Z)
	for _, cubby in HillLayout.getCubbies() do
		for _, trail in HillLayout.getTrails(cubby) do
			if HillLayout.getDistanceToLine(trail, flat) < HillLayout.TrailWidth / 2 then
				return true
			end
		end
	end
	return false
end

describe("CoinScatter", function()
	it("puts coins on both the road and the trails, and nowhere else", function()
		local counts = { Road = 0, Trail = 0, Stray = 0 }
		for _, spot in CoinScatter.getSpots(Random.new(4), HillCourse.get("SanFrancisco")) do
			if isOnRoad(spot) then
				counts.Road += 1
			elseif isOnTrail(spot) then
				counts.Trail += 1
			else
				counts.Stray += 1
			end
		end

		expect(counts.Road).toBeGreaterThan(0)
		expect(counts.Trail).toBeGreaterThan(0)
		expect(counts.Stray).toBe(0)
	end)

	it("spreads the coins out", function()
		local spots = CoinScatter.getSpots(Random.new(4), HillCourse.get("SanFrancisco"))

		local crowded = {}
		for index, spot in spots do
			for other = index + 1, #spots do
				if (spots[other] - spot).Magnitude < 8 then
					table.insert(crowded, `{index} and {other}`)
				end
			end
		end

		expect(crowded).toEqual({})
	end)

	it("hides the sack on a trail, away from the coins", function()
		local wrong = {}
		for seed = 1, 20 do
			local random = Random.new(seed)
			local spots = CoinScatter.getSpots(random, HillCourse.get("SanFrancisco"))
			local sack = CoinScatter.getSackSpot(random, spots)
			if not sack or not isOnTrail(sack) then
				table.insert(wrong, `{seed} is off the trails`)
				continue
			end
			for index, spot in spots do
				if (spot - sack).Magnitude < 8 then
					table.insert(wrong, `{seed} is on coin {index}`)
				end
			end
		end

		expect(wrong).toEqual({})
	end)
end)
