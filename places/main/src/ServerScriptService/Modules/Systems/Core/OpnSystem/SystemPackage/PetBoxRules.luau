--!strict

--[[
	The mystery box every OPN game shares: which pet is in it, how likely each one is,
	and what opening one does to a player's share. docs/opn-economy.md has the numbers.
]]

const OpnEconomy = require("./OpnEconomy")
const OpnPetCatalog = require("./OpnPetCatalog")
const OpnShare = require("./OpnShare")

type Pet = OpnPetCatalog.Pet
type Share = OpnShare.Share

local Module = {}

Module.Price = OpnEconomy.BoxPrice

local function getTierPets(tierName: string): { Pet }
	local pets: { Pet } = {}
	for _, pet in OpnPetCatalog.Pets do
		if pet.Rarity == tierName then
			table.insert(pets, pet)
		end
	end
	return pets
end

--[[
	Returns how likely a pet is, out of 100. Pets of one rarity share its chance evenly.
]]
function Module.getChance(pet: Pet): number
	return OpnEconomy.getTier(pet.Rarity).Chance / #getTierPets(pet.Rarity)
end

--[[
	Writes a pet's chance out in full, so nobody reads a rounded one before paying.
]]
function Module.getChanceText(pet: Pet): string
	return `{string.format("%.6g", Module.getChance(pet))}%`
end

--[[
	Returns the pet in a box, for two rolls from 0 to 1: one for its rarity, and one for
	which of that rarity's pets it is.
]]
function Module.pick(tierRoll: number, petRoll: number): Pet
	local left = tierRoll * 100
	-- Only rounding in the sum gets past the end, and that must never pay out the best.
	local picked = OpnEconomy.Tiers[1]
	for _, tier in OpnEconomy.Tiers do
		left -= tier.Chance
		if left < 0 then
			picked = tier
			break
		end
	end
	local pets = getTierPets(picked.Name)
	return pets[math.min(math.floor(petRoll * #pets), #pets - 1) + 1]
end

--[[
	Pays for a box and hands over the pet in it, or coins for one the player has from any
	game. A new pet comes along right away, chosen at the Unix time now. Changes nothing
	when the coins don't cover it. Returns the coins paid back too.
]]
function Module.open(
	share: Share,
	pet: Pet,
	price: number,
	others: { Share },
	now: number
): (OpnShare.Result, number)
	local result: OpnShare.Result = OpnShare.spend(share, price, OpnShare.getNet(others))
	if result ~= "Done" then
		return result, 0
	end
	if OpnShare.owns({ share }, pet.Id) or OpnShare.owns(others, pet.Id) then
		local coins = OpnEconomy.getTier(pet.Rarity).DuplicateCoins
		OpnShare.earn(share, coins)
		return "Done", coins
	end
	OpnShare.addPet(share, pet.Id)
	OpnShare.choosePet(share, pet.Id, others, now)
	return "Done", 0
end

return Module
