--!strict

local Module = {}

Module.Coins = 50 -- for each of the two, with a mystery box
Module.Offer = "50 OPN Coins and a mystery box for both of you"
-- Friends who count, so nobody collects rewards with a pile of new accounts.
Module.MostFriends = 10
-- When a player took the reward for coming, which happens once.
Module.GuestMark = "InvitedAt"
-- How many friends the host was paid for.
Module.PaidMark = "InvitesPaid"

--[[
	Returns the id of whoever invited a player if it earns a reward: a real
	somebody else, and the first invite this player ever came by.
]]
function Module.readHost(userId: number, hostId: unknown, takenAt: number?): number?
	if typeof(hostId) ~= "number" or hostId <= 0 or hostId == userId or takenAt then
		return nil
	end
	return hostId
end

--[[
	Adds a friend to what is stored for a host. The same friend counts once.
]]
function Module.addFriend(saved: unknown, friendId: number): { [string]: boolean }
	local friends: { [string]: boolean } = if typeof(saved) == "table" then saved :: any else {}
	friends[tostring(friendId)] = true
	return friends
end

--[[
	Returns how many friends a host still gets a reward for.
]]
function Module.countUnpaid(saved: unknown, paid: number?): number
	local count = 0
	if typeof(saved) == "table" then
		for _ in saved :: any do
			count += 1
		end
	end
	return math.max(math.min(count, Module.MostFriends) - (paid or 0), 0)
end

return Module
