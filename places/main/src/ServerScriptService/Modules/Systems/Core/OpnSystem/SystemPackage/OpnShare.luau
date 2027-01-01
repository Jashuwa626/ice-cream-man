--!strict

--[[
	One game's share of what a player has in the network. The balance is the sum
	of all shares, so a share can be below zero: coins earned in one game are spent
	in another.
]]

const OpnPetCatalog = require("./OpnPetCatalog")

export type Share = {
	-- Earned minus spent in this game, over all time.
	Net: number,
	-- Pets this game gave the player, by id. Never shrinks.
	Pets: { string },
	-- The pet last chosen in this game, or "" for none.
	Pet: string?,
	PetAt: number?, -- Unix time of that choice
	-- Whether coins from before OPN Coins were moved over.
	HasOldCoins: boolean?,
}
export type Result = "Done" | "TooExpensive" | "AlreadyOwned" | "NotOwned"

local Module = {}

local function readNumber(value: unknown): number?
	-- value == value leaves out NaN.
	if typeof(value) == "number" and value == value and math.abs(value) ~= math.huge then
		return value
	end
	return nil
end

function Module.new(): Share
	return { Net = 0, Pets = {} }
end

--[[
	Turns whatever a save holds into a share. What makes no sense is left out.
]]
function Module.read(value: unknown): Share
	local share = Module.new()
	if typeof(value) ~= "table" then
		return share
	end
	local saved = value :: any
	share.Net = math.round(readNumber(saved.Net) or 0)
	if typeof(saved.Pets) == "table" then
		for _, id in saved.Pets do
			if OpnPetCatalog.find(id) and not table.find(share.Pets, id) then
				table.insert(share.Pets, id)
			end
		end
	end
	if saved.Pet == "" or OpnPetCatalog.find(saved.Pet) then
		share.Pet = saved.Pet
		share.PetAt = readNumber(saved.PetAt)
	end
	share.HasOldCoins = if saved.HasOldCoins == true then true else nil
	return share
end

--[[
	Finds the share inside another game's save.
]]
function Module.readFrom(save: unknown, path: { string }): Share
	local value: any = save
	for _, field in path do
		value = if typeof(value) == "table" then value[field] else nil
	end
	return Module.read(value)
end

function Module.getNet(shares: { Share }): number
	local net = 0
	for _, share in shares do
		net += share.Net
	end
	return net
end

--[[
	Whether any share holds a pet. The free one is everybody's.
]]
function Module.owns(shares: { Share }, petId: string): boolean
	if petId == OpnPetCatalog.FreePet then
		return true
	end
	for _, share in shares do
		if table.find(share.Pets, petId) then
			return true
		end
	end
	return false
end

--[[
	Returns every pet the shares hold together, in the catalog's order.
]]
function Module.getPets(shares: { Share }): { string }
	local pets = {}
	for _, pet in OpnPetCatalog.Pets do
		if Module.owns(shares, pet.Id) then
			table.insert(pets, pet.Id)
		end
	end
	return pets
end

--[[
	Returns the pet that was chosen last in any game, or "" for none.
]]
function Module.getChosenPet(shares: { Share }): string
	local chosen = OpnPetCatalog.FreePet
	local latest = -1
	for _, share in shares do
		local pet = share.Pet
		local chosenAt = share.PetAt or 0
		if pet and chosenAt > latest and (pet == "" or Module.owns(shares, pet)) then
			chosen = pet
			latest = chosenAt
		end
	end
	return chosen
end

function Module.earn(share: Share, coins: number)
	share.Net += math.round(coins)
end

--[[
	Takes coins from a share when the whole balance covers them. othersNet is what
	the other games' shares add up to.
]]
function Module.spend(share: Share, price: number, othersNet: number): Result
	if share.Net + othersNet < price then
		return "TooExpensive"
	end
	share.Net -= price
	return "Done"
end

function Module.addPet(share: Share, petId: string)
	if not table.find(share.Pets, petId) then
		table.insert(share.Pets, petId)
	end
end

--[[
	Buys a pet in one step, so the coins and the pet are always saved together. Buying
	the same one again costs nothing.
]]
function Module.buyPet(share: Share, petId: string, price: number, others: { Share }): Result
	if Module.owns({ share }, petId) or Module.owns(others, petId) then
		return "AlreadyOwned"
	end
	local result: Result = Module.spend(share, price, Module.getNet(others))
	if result == "Done" then
		Module.addPet(share, petId)
	end
	return result
end

--[[
	Chooses the pet that comes along everywhere, or "" for none.
]]
function Module.choosePet(share: Share, petId: string, others: { Share }, now: number): Result
	if petId ~= "" and not Module.owns({ share }, petId) and not Module.owns(others, petId) then
		return "NotOwned"
	end
	share.Pet = petId
	share.PetAt = now
	return "Done"
end

--[[
	Moves the coins a player had before OPN Coins over, once. Returns whether it did.
]]
function Module.addOldCoins(share: Share, coins: number, rate: number): boolean
	if share.HasOldCoins then
		return false
	end
	share.HasOldCoins = true
	share.Net += math.floor(math.max(coins, 0) * rate)
	return true
end

return Module
