--!strict

local Module = {}

Module.GroupId = 15933965
-- What the mark holds is when the gift was taken, so nobody gets it twice.
Module.Mark = "GroupGift"
Module.Coins = 500
-- The gift has the first of these the player does not have yet.
Module.Pets = { "Scoopy", "Oatie", "Smudge", "Sudsy" }

--[[
	Returns the pet in the gift, or nil for somebody who has them all.
]]
function Module.choosePet(owns: (id: string) -> boolean): string?
	for _, id in Module.Pets do
		if not owns(id) then
			return id
		end
	end
	return nil
end

return Module
