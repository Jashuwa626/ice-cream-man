--!strict

const JestGlobals = require("@game/ServerScriptService/Tests/Packages/JestGlobals")
const describe = JestGlobals.describe
const expect = JestGlobals.expect
const it = JestGlobals.it

const InviteRules = require(
	"@game/ServerScriptService/Modules/Systems/Social/InviteSystem/SystemPackage/InviteRules"
)

describe("InviteRules", function()
	it.each({
		{ name = "a first invite", hostId = 7, takenAt = nil :: number?, expected = 7 :: number? },
		{ name = "nobody", hostId = 0, takenAt = nil, expected = nil },
		{ name = "the player themself", hostId = 5, takenAt = nil, expected = nil },
		{ name = "a second invite", hostId = 7, takenAt = 1000, expected = nil },
	})("finds the host behind $name", function(row)
		expect(InviteRules.readHost(5, row.hostId, row.takenAt)).toBe(row.expected)
	end)

	it("pays a host once for each friend, however often one comes back", function()
		local friends = InviteRules.addFriend(nil, 11)
		friends = InviteRules.addFriend(friends, 12)
		friends = InviteRules.addFriend(friends, 11)

		expect(InviteRules.countUnpaid(friends, nil)).toBe(2)
		expect(InviteRules.countUnpaid(friends, 2)).toBe(0)
	end)

	it("stops paying after the most friends that count", function()
		local friends = InviteRules.addFriend(nil, 1)
		for id = 2, InviteRules.MostFriends + 5 do
			friends = InviteRules.addFriend(friends, id)
		end

		expect(InviteRules.countUnpaid(friends, nil)).toBe(InviteRules.MostFriends)
	end)
end)
