--!strict

export type Saved = {
	Coins: number?,
	Owned: { [string]: boolean? }?,
	Receipts: { string }?,
	-- Numbers that only grow, such as the Unix time something last happened.
	Marks: { [string]: number? }?,
	Boxes: number?, -- mystery boxes nobody opened yet
	-- What was equipped last, by slot. A slot left empty on purpose holds "".
	Loadout: { [string]: string? }?,
}

-- Roblox only sends a receipt again until it is accepted, so old ones can go.
const MOST_RECEIPTS = 60

local Module = {}

--[[
	Turns whatever the store holds into data to change and save again.
]]
function Module.read(value: unknown): Saved
	return if typeof(value) == "table" then value :: any else {}
end

--[[
	Adds what a player earned, spent, and got since the last save. An item that
	was saved once is never taken away, and a mark only grows.
]]
function Module.merge(
	data: Saved,
	coins: number,
	owned: { [string]: boolean? },
	marks: { [string]: number? }?,
	boxes: number?
)
	data.Coins = math.max((data.Coins or 0) + coins, 0)
	local allOwned: { [string]: boolean? } = data.Owned or {}
	for id in owned do
		allOwned[id] = true
	end
	data.Owned = allOwned
	local newMarks: { [string]: number? } = marks or {}
	local allMarks: { [string]: number? } = data.Marks or {}
	for id, time in newMarks do
		allMarks[id] = math.max(allMarks[id] or 0, time :: number)
	end
	data.Marks = allMarks
	data.Boxes = math.max((data.Boxes or 0) + (boxes or 0), 0)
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
	data.Coins = (data.Coins or 0) + coins
	data.Boxes = (data.Boxes or 0) + (boxes or 0)
	return true
end

return Module
