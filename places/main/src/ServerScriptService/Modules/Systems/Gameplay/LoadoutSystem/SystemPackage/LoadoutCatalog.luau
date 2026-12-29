--!strict

const WalletTypes = require(
	"@game/ServerScriptService/Modules/Systems/Economy/WalletSystem/SystemPackage/WalletTypes"
)

export type Rarity = "Common" | "Uncommon" | "Rare" | "Legendary" | "Mythic" | "Transcendent"

export type Item = {
	Id: string,
	Kind: "Pet" | "Gadget" | "Move" | "Suit" | "Weapon" | "Truck",
	Name: string,
	Perk: string,
	Color: Color3,
	Price: WalletTypes.Price?, -- nil for a free item, or one only boxes hold
	Rarity: Rarity?, -- nil for an item no mystery box holds
	IsBoxOnly: boolean?,
	HasPower: boolean?, -- a pet that helps in a game, not only a cute one
	SpeedShare: number?,
	StunShare: number?, -- how long a fall takes
}

-- Pets that help cost more than every pet that is only cute.
-- Perks stay small on purpose. A buyer should feel them, and nobody else
-- should lose to them.
-- Whatever helps in a game is Mythic, the two dearest of those are Transcendent, and
-- whatever else has a price is Legendary,
-- so a mystery box hardly ever stands in for buying them.
const ITEMS: { Item } = {
	{
		Id = "Sprinkles",
		Kind = "Pet",
		Name = "Sprinkles",
		Perk = "Free! Just very cute",
		Color = Color3.fromRGB(255, 150, 190),
	},
	{
		Id = "Boingo",
		Kind = "Pet",
		Name = "Boingo",
		Perk = "Get back up twice as fast after a hit",
		Color = Color3.fromRGB(110, 214, 90),
		Price = { Coins = 45000, Robux = 599 },
		Rarity = "Mythic",
		HasPower = true,
		StunShare = 0.5,
	},
	{
		Id = "Zoomer",
		Kind = "Pet",
		Name = "Zoomer",
		Perk = "Run a bit faster",
		Color = Color3.fromRGB(255, 170, 60),
		Price = { Coins = 55000, Robux = 699 },
		Rarity = "Mythic",
		HasPower = true,
		SpeedShare = 1.06,
	},
	{
		Id = "BooBubble",
		Kind = "Pet",
		Name = "Boo Bubble",
		Perk = "Turn invisible for 5 seconds. A close truck sees you!",
		Color = Color3.fromRGB(90, 170, 255),
		Price = { Coins = 70000, Robux = 899 },
		Rarity = "Transcendent",
		HasPower = true,
	},
	{
		Id = "Toasty",
		Kind = "Pet",
		Name = "Toasty the Dragon",
		Perk = "Run a bit faster and get up sooner",
		Color = Color3.fromRGB(170, 100, 236),
		Price = { Coins = 120000, Robux = 1499 },
		Rarity = "Transcendent",
		HasPower = true,
		SpeedShare = 1.03,
		StunShare = 0.7,
	},
	{
		Id = "Oatie",
		Kind = "Pet",
		Name = "Oatie",
		Perk = "An oatmeal raisin cookie",
		Color = Color3.fromRGB(206, 148, 88),
		Rarity = "Common",
		IsBoxOnly = true,
	},
	{
		Id = "Smudge",
		Kind = "Pet",
		Name = "Smudge",
		Perk = "An eraser that never says sorry",
		Color = Color3.fromRGB(255, 140, 184),
		Rarity = "Common",
		IsBoxOnly = true,
	},
	{
		Id = "Stubby",
		Kind = "Pet",
		Name = "Stubby",
		Perk = "A pencil with a point to make",
		Color = Color3.fromRGB(250, 200, 70),
		Rarity = "Common",
		IsBoxOnly = true,
	},
	{
		Id = "Sudsy",
		Kind = "Pet",
		Name = "Sudsy",
		Perk = "A car wash sponge",
		Color = Color3.fromRGB(246, 206, 92),
		Rarity = "Common",
		IsBoxOnly = true,
	},
	{
		Id = "Gulp",
		Kind = "Pet",
		Name = "Gulp",
		Perk = "A gym water bottle",
		Color = Color3.fromRGB(110, 190, 240),
		Rarity = "Common",
		IsBoxOnly = true,
	},
	{
		Id = "Scoopy",
		Kind = "Pet",
		Name = "Scoopy",
		Perk = "The happiest ice cream cone",
		Color = Color3.fromRGB(150, 226, 196),
		Rarity = "Uncommon",
		IsBoxOnly = true,
	},
	{
		Id = "Dumbelle",
		Kind = "Pet",
		Name = "Dumbelle",
		Perk = "A dumbbell with a sweatband",
		Color = Color3.fromRGB(255, 140, 184),
		Rarity = "Uncommon",
		IsBoxOnly = true,
	},
	{
		Id = "Treads",
		Kind = "Pet",
		Name = "Treads",
		Perk = "A car tire with bounce",
		Color = Color3.fromRGB(90, 88, 104),
		Rarity = "Uncommon",
		IsBoxOnly = true,
	},
	{
		Id = "Globey",
		Kind = "Pet",
		Name = "Globey",
		Perk = "A classroom globe",
		Color = Color3.fromRGB(92, 164, 232),
		Rarity = "Uncommon",
		IsBoxOnly = true,
	},
	{
		Id = "Kettle",
		Kind = "Pet",
		Name = "Kettle",
		Perk = "A kettlebell. Lifts itself",
		Color = Color3.fromRGB(150, 110, 240),
		Rarity = "Rare",
		IsBoxOnly = true,
	},
	{
		Id = "Sparky",
		Kind = "Pet",
		Name = "Sparky",
		Perk = "A spark plug, always on",
		Color = Color3.fromRGB(255, 226, 110),
		Rarity = "Rare",
		IsBoxOnly = true,
	},
	{
		Id = "TickTock",
		Kind = "Pet",
		Name = "Tick-Tock",
		Perk = "Always early for recess",
		Color = Color3.fromRGB(226, 82, 76),
		Rarity = "Rare",
		IsBoxOnly = true,
	},
	{
		Id = "Champ",
		Kind = "Pet",
		Name = "Champ",
		Perk = "A golden trophy",
		Color = Color3.fromRGB(255, 190, 60),
		Rarity = "Legendary",
		Price = { Coins = 20000, Robux = 299 },
	},
	{
		Id = "Disco",
		Kind = "Pet",
		Name = "Disco",
		Perk = "A disco ball in star shades",
		Color = Color3.fromRGB(255, 104, 170),
		Rarity = "Legendary",
		Price = { Coins = 25000, Robux = 349 },
	},
	{
		Id = "Nova",
		Kind = "Pet",
		Name = "Nova",
		Perk = "Ice cream from outer space",
		Color = Color3.fromRGB(90, 236, 255),
		Rarity = "Legendary",
		Price = { Coins = 35000, Robux = 499 },
	},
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
		Price = { Coins = 25000, Robux = 349 },
		Rarity = "Mythic",
	},
	{
		Id = "Squeakinator",
		Kind = "Gadget",
		Name = "The Squeakinator",
		Perk = "Flip the truck! 2 hits a game",
		Color = Color3.fromRGB(255, 110, 170),
		Price = { Coins = 30000, Robux = 399 },
		Rarity = "Mythic",
	},
	{
		Id = "DodgeRoll",
		Kind = "Move",
		Name = "Dodge Roll",
		Perk = "Tumble out of the way! (Shift)",
		Color = Color3.fromRGB(120, 200, 240),
		Price = { Coins = 15000, Robux = 249 },
		Rarity = "Mythic",
	},
	{
		Id = "SumoSuit",
		Kind = "Suit",
		Name = "Sumo Suit",
		Perk = "Bounces off 1 knockout! Put it on before each game",
		Color = Color3.fromRGB(242, 196, 158),
		Price = { Coins = 60000, Robux = 799 },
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
		Price = { Coins = 110000, Robux = 1399 },
	},
	{
		Id = "ReaperChains",
		Kind = "Weapon",
		Name = "Reaper Chains",
		Perk = "Chained blades that fly out and spin back",
		Color = Color3.fromRGB(120, 255, 130),
		Price = { Coins = 130000, Robux = 1599 },
	},
	{
		Id = "EmberFrost",
		Kind = "Weapon",
		Name = "Ember & Frost",
		Perk = "Twin katanas that throw slashes of fire and ice",
		Color = Color3.fromRGB(255, 62, 40),
		Price = { Coins = 150000, Robux = 1799 },
	},
}

local Module = {}

Module.Items = ITEMS

--[[
	Whether everybody has an item from the start.
]]
function Module.isFree(item: Item): boolean
	return item.Price == nil and not item.IsBoxOnly
end

function Module.find(id: unknown): Item?
	for _, item in ITEMS do
		if item.Id == id then
			return item
		end
	end
	return nil
end

return Module
