--!strict

export type ItemName = "Launcher" | "Hammer" | "RayGun" | "Grapple" | "Banana"

export type Item = {
	Name: ItemName,
	Title: string,
	Attribute: string, -- on the character: how many are left, or whether it is held
}

-- In the order of their slots, which is also the order one takes over from
-- another that ran out.
const ITEMS: { Item } = {
	{ Name = "Launcher", Title = "Rocket", Attribute = "HasLauncher" },
	{ Name = "Hammer", Title = "Hammer", Attribute = "HammerCharges" },
	{ Name = "RayGun", Title = "Ray gun", Attribute = "RayShots" },
	{ Name = "Grapple", Title = "Grapple", Attribute = "GrappleShots" },
	{ Name = "Banana", Title = "Banana", Attribute = "Bananas" },
}

export type Counts = { [string]: number? }

local Module = {}

Module.Items = ITEMS

function Module.isItem(name: unknown): boolean
	for _, item in ITEMS do
		if item.Name == name then
			return true
		end
	end
	return false
end

--[[
	Returns how many of each item a runner carries, by item name.
]]
function Module.getCounts(character: Instance): Counts
	local counts: Counts = {}
	for _, item in ITEMS do
		local value = character:GetAttribute(item.Attribute)
		counts[item.Name] = if typeof(value) == "number"
			then value
			elseif value == true then 1
			else 0
	end
	return counts
end

--[[
	Returns the item to hold now. A new item goes straight into the hand, a chosen
	one stays there, and when it runs out the first one left takes its place.
]]
function Module.choose(before: Counts, now: Counts, chosen: ItemName?): ItemName?
	for _, item in ITEMS do
		if (now[item.Name] or 0) > 0 and (before[item.Name] or 0) == 0 then
			return item.Name
		end
	end
	if chosen and (now[chosen] or 0) > 0 then
		return chosen
	end
	for _, item in ITEMS do
		if (now[item.Name] or 0) > 0 then
			return item.Name
		end
	end
	return nil
end

--[[
	Returns the next carried item in a direction, past the end and around.
]]
function Module.step(counts: Counts, chosen: ItemName?, direction: number): ItemName?
	local carried: { ItemName } = {}
	local index = 0
	for _, item in ITEMS do
		if (counts[item.Name] or 0) > 0 then
			table.insert(carried, item.Name)
			if item.Name == chosen then
				index = #carried
			end
		end
	end
	if #carried == 0 then
		return nil
	end
	return carried[(index - 1 + direction) % #carried + 1]
end

return Module
