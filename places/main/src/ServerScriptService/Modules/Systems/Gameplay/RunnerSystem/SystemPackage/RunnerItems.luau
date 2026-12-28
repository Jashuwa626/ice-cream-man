--!strict

export type ItemName = "Launcher" | "Hammer" | "RayGun" | "Grapple" | "Banana"

export type Item = {
	Name: ItemName,
	Title: string,
	Attribute: string, -- on the character: how many are left, or whether it is held
	GadgetId: string?, -- the gadget that hands it out, nil for one only found in a game
}

-- In the order of their slots until a player moves them, which is also the order one takes over from
-- another that ran out.
const ITEMS: { Item } = {
	{ Name = "Launcher", Title = "Rocket", Attribute = "HasLauncher" },
	{ Name = "Hammer", Title = "Hammer", Attribute = "HammerCharges", GadgetId = "Squeakinator" },
	{ Name = "RayGun", Title = "Ray gun", Attribute = "RayShots", GadgetId = "FizzZapper" },
	{
		Name = "Grapple",
		Title = "Grapple",
		Attribute = "GrappleShots",
		GadgetId = "PlungerBlaster",
	},
	{ Name = "Banana", Title = "Banana", Attribute = "Bananas" },
}

export type Counts = { [string]: number? }

local Module = {}

Module.Items = ITEMS

function Module.find(name: unknown): Item?
	for _, item in ITEMS do
		if item.Name == name then
			return item
		end
	end
	return nil
end

--[[
	Reads a saved slot order, such as "Banana,Hammer". Unknown names drop out, and
	items it leaves out follow in their usual order.
]]
function Module.readOrder(text: string): { ItemName }
	local order: { ItemName } = {}
	for _, name in string.split(text, ",") do
		local item = Module.find(name)
		if item and not table.find(order, item.Name) then
			table.insert(order, item.Name)
		end
	end
	for _, item in ITEMS do
		if not table.find(order, item.Name) then
			table.insert(order, item.Name)
		end
	end
	return order
end

--[[
	Returns an order with one item moved to the place of another.
]]
function Module.move(order: { ItemName }, item: ItemName, target: ItemName): { ItemName }
	local moved = table.clone(order)
	local from = table.find(moved, item)
	local to = table.find(moved, target)
	if from and to then
		table.remove(moved, from)
		table.insert(moved, to, item)
	end
	return moved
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
function Module.step(
	order: { ItemName },
	counts: Counts,
	chosen: ItemName?,
	direction: number
): ItemName?
	local carried: { ItemName } = {}
	local index = 0
	for _, name in order do
		if (counts[name] or 0) > 0 then
			table.insert(carried, name)
			if name == chosen then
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
