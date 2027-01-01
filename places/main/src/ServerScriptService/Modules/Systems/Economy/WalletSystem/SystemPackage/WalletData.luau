--!strict

const OpnPetCatalog =
	require("@game/ServerScriptService/Modules/Systems/Core/OpnSystem/SystemPackage/OpnPetCatalog")
const OpnShare =
	require("@game/ServerScriptService/Modules/Systems/Core/OpnSystem/SystemPackage/OpnShare")

export type Saved = {
	-- Coins from before OPN Coins. Nothing adds to them anymore.
	Coins: number?,
	-- This game's share of the player's OPN Coins and pets, which other games read.
	Opn: OpnShare.Share?,
	Owned: { [string]: boolean? }?,
	Receipts: { string }?,
	-- Numbers that only grow, such as the Unix time something last happened.
	Marks: { [string]: number? }?,
	Boxes: number?, -- mystery boxes nobody opened yet
	-- What was equipped last, by slot. A slot left empty on purpose holds "".
	Loadout: { [string]: string? }?,
	LastChange: string?, -- the id of the last change that was saved
}

-- What quests paid on a UTC day.
export type QuestPay = { Day: number, Coins: number }

-- What happened to a player since the last save, all of it saved together.
export type Change = {
	Id: string,
	Coins: number, -- earned minus spent
	Boxes: number, -- got minus opened
	Owned: { [string]: boolean? },
	Marks: { [string]: number? },
	Loadout: { [string]: string? }?, -- nil while nobody knows what was there
	-- Only its pets and the welcome count, since Coins has the coins.
	Share: OpnShare.Share,
	Quest: QuestPay?, -- already in Coins
}

-- Roblox only sends a receipt again until it is accepted, so old ones can go.
const MOST_RECEIPTS = 60
-- What one coin from before OPN Coins is worth now.
const OLD_COIN_RATE = 0.1

local Module = {}

--[[
	Turns whatever the store holds into data to change and save again.
]]
function Module.read(value: unknown): Saved
	return if typeof(value) == "table" then value :: any else {}
end

--[[
	Returns the share of a save. One from before OPN Coins gets its old coins, its pets
	and the pet that came along last, so this comes out the same until it is saved.
]]
function Module.getShare(data: Saved): OpnShare.Share
	local share = OpnShare.read(data.Opn)
	if not OpnShare.addOldCoins(share, data.Coins or 0, OLD_COIN_RATE) then
		return share
	end
	local owned: { [string]: boolean? } = data.Owned or {}
	for _, pet in OpnPetCatalog.Pets do
		if owned[pet.Id] then
			OpnShare.addPet(share, pet.Id)
		end
	end
	local pet = (data.Loadout or {} :: { [string]: string? }).PetId
	if pet and not share.Pet then
		-- Any pet chosen since in another game goes first.
		OpnShare.choosePet(share, pet, {}, 0)
	end
	return share
end

--[[
	Adds a change to a save. An item that was saved once is never taken away, and a mark
	only grows. Returns false and changes nothing for a change that is in there already,
	because the answer to a save can get lost.
]]
function Module.merge(data: Saved, change: Change): boolean
	if data.LastChange == change.Id then
		return false
	end
	data.LastChange = change.Id
	local share = Module.getShare(data)
	share.Net += change.Coins
	for _, petId in change.Share.Pets do
		OpnShare.addPet(share, petId)
	end
	if (change.Share.PetAt or -1) > (share.PetAt or -1) then
		share.Pet = change.Share.Pet
		share.PetAt = change.Share.PetAt
	end
	share.HasWelcome = share.HasWelcome or change.Share.HasWelcome
	local quest = change.Quest
	if quest then
		OpnShare.countQuest(share, quest.Coins, quest.Day)
	end
	data.Opn = share
	local owned: { [string]: boolean? } = data.Owned or {}
	for id in change.Owned do
		owned[id] = true
	end
	data.Owned = owned
	local marks: { [string]: number? } = data.Marks or {}
	for id, time in change.Marks do
		marks[id] = math.max(marks[id] or 0, time :: number)
	end
	data.Marks = marks
	data.Boxes = math.max((data.Boxes or 0) + change.Boxes, 0)
	data.Loadout = change.Loadout or data.Loadout
	return true
end

--[[
	Adds the coins and boxes of a purchase and remembers its receipt. Returns false and
	changes nothing for a receipt that was paid out before.
]]
function Module.applyReceipt(data: Saved, receiptId: string, coins: number, boxes: number?): boolean
	local receipts = data.Receipts or {}
	if table.find(receipts, receiptId) then
		return false
	end
	table.insert(receipts, receiptId)
	if #receipts > MOST_RECEIPTS then
		table.remove(receipts, 1)
	end
	data.Receipts = receipts
	local share = Module.getShare(data)
	OpnShare.earn(share, coins)
	data.Opn = share
	data.Boxes = (data.Boxes or 0) + (boxes or 0)
	return true
end

return Module
