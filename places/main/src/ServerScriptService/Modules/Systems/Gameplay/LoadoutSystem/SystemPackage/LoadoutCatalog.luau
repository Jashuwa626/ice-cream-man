--!strict

const OpnEconomy =
	require("@game/ServerScriptService/Modules/Systems/Core/OpnSystem/SystemPackage/OpnEconomy")
const OpnPetCatalog =
	require("@game/ServerScriptService/Modules/Systems/Core/OpnSystem/SystemPackage/OpnPetCatalog")
const WalletTypes = require(
	"@game/ServerScriptService/Modules/Systems/Economy/WalletSystem/SystemPackage/WalletTypes"
)

export type Rarity = OpnEconomy.Rarity

export type Item = {
	Id: string,
	Kind: "Pet" | "Gadget" | "Move" | "Suit" | "Weapon" | "Truck",
	Name: string,
	Perk: string,
	Color: Color3,
	Price: WalletTypes.Price?, -- nil for a free item, or one only boxes hold
	Rarity: Rarity?, -- nil for an item no mystery box holds
	IsBoxOnly: boolean?,
}

-- What the tags of pets that coins buy show in Robux.
const PET_ROBUX: { [string]: number? } = {
	Champ = 299,
	Disco = 349,
	Nova = 399,
	Boingo = 599,
	Zoomer = 699,
	BooBubble = 899,
	Toasty = 1499,
}

-- Perks stay small on purpose. A buyer should feel them, and nobody else
-- should lose to them.
-- Whatever helps in a game is Mythic, so a mystery box hardly ever stands in for
-- buying it.
const ITEMS: { Item } = {
	{
		Id = "FizzZapper",
		Kind = "Gadget",
		Name = "Fizz Zapper",
		Perk = "Free! Zap the truck 2 times",
		Color = Color3.fromRGB(90, 224, 200),
	},
	{
		Id = "PlungerBlaster",
		Kind = "Gadget",
		Name = "Plunger Blaster",
		Perk = "3 grapples every game",
		Color = Color3.fromRGB(240, 84, 84),
		Price = { Coins = 2500, Robux = 349 },
		Rarity = "Mythic",
	},
	{
		Id = "Squeakinator",
		Kind = "Gadget",
		Name = "The Squeakinator",
		Perk = "Flip the truck! 2 hits a game",
		Color = Color3.fromRGB(255, 110, 170),
		Price = { Coins = 3000, Robux = 399 },
		Rarity = "Mythic",
	},
	{
		Id = "DodgeRoll",
		Kind = "Move",
		Name = "Dodge Roll",
		Perk = "Tumble out of the way! (Shift)",
		Color = Color3.fromRGB(120, 200, 240),
		Price = { Coins = 1500, Robux = 249 },
		Rarity = "Mythic",
	},
	{
		Id = "SumoSuit",
		Kind = "Suit",
		Name = "Sumo Suit",
		Perk = "Bounces off 1 knockout! Put it on before each game",
		Color = Color3.fromRGB(242, 196, 158),
		Price = { Coins = 6000, Robux = 799 },
		Rarity = "Mythic",
	},
	-- Weapons are worth saving up for, so no box holds one. Their ids are the ones in
	-- WeaponCatalog.
	{
		Id = "ThunderBow",
		Kind = "Weapon",
		Name = "Thunder Bow",
		Perk = "Hold to draw. Full power sticks, then booms!",
		Color = Color3.fromRGB(44, 120, 255),
		Price = { Coins = 11000, Robux = 1399 },
	},
	{
		Id = "ReaperChains",
		Kind = "Weapon",
		Name = "Reaper Chains",
		Perk = "Chained blades that fly out and spin back",
		Color = Color3.fromRGB(120, 255, 130),
		Price = { Coins = 13000, Robux = 1599 },
	},
	{
		Id = "EmberFrost",
		Kind = "Weapon",
		Name = "Ember & Frost",
		Perk = "Twin katanas that throw slashes of fire and ice",
		Color = Color3.fromRGB(255, 62, 40),
		Price = { Coins = 15000, Robux = 1799 },
	},
}

local Module = {}

-- Pets come first, in the order every OPN game lists them.
local function addPets(items: { Item }): { Item }
	local all: { Item } = {}
	for _, pet in OpnPetCatalog.Pets do
		local isFree = pet.Id == OpnPetCatalog.FreePet
		local coins = OpnPetCatalog.getPrice(pet)
		local item: Item = {
			Id = pet.Id,
			Kind = "Pet",
			Name = pet.Name,
			Perk = pet.Line,
			Color = OpnEconomy.getTier(pet.Rarity).Color,
			Price = if coins then { Coins = coins, Robux = PET_ROBUX[pet.Id] or 0 } else nil,
			-- No box holds what everybody has.
			Rarity = if isFree then nil else pet.Rarity,
			IsBoxOnly = not isFree and not coins,
		}
		table.insert(all, item)
	end
	return table.move(items, 1, #items, #all + 1, all)
end

Module.Items = addPets(ITEMS)

--[[
	Whether everybody has an item from the start.
]]
function Module.isFree(item: Item): boolean
	return item.Price == nil and not item.IsBoxOnly
end

function Module.find(id: unknown): Item?
	for _, item in Module.Items do
		if item.Id == id then
			return item
		end
	end
	return nil
end

return Module
