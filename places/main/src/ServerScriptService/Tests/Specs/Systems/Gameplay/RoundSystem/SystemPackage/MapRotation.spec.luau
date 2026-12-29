--!strict

const JestGlobals = require("@game/ServerScriptService/Tests/Packages/JestGlobals")
const describe = JestGlobals.describe
const expect = JestGlobals.expect
const it = JestGlobals.it

const MapRotation = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/RoundSystem/SystemPackage/MapRotation"
)

describe("MapRotation", function()
	it("takes beginners through the maps in order, at the newest one's pace", function()
		expect(MapRotation.getBeginnerMap({ 0 }, 6)).toBe(1)
		expect(MapRotation.getBeginnerMap({ 5 }, 6)).toBe(6)
		expect(MapRotation.getBeginnerMap({ 4, 2 }, 6)).toBe(3)
	end)

	it("has no set map once anybody there is no beginner", function()
		expect(MapRotation.getBeginnerMap({ 0, false }, 6)).toBeNil()
		expect(MapRotation.getBeginnerMap({ 6 }, 6)).toBeNil()
		expect(MapRotation.getBeginnerMap({}, 6)).toBeNil()
	end)

	it("picks a map that was shown least, but never the last one again", function()
		local picks = {}
		for _, roll in { 0, 0.5, 0.99 } do
			table.insert(picks, MapRotation.pick(4, 1, { [2] = 1 }, roll))
		end

		expect(picks).toEqual({ 3, 4, 4 })
	end)

	it("shows the same map again when there is only one", function()
		expect(MapRotation.pick(1, 1, {}, 0)).toBe(1)
	end)
end)
