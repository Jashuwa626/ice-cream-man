--!strict

--[[
	The pets every OPN game shares, in the order lists show them. Pets are only for
	looks and company, so nothing here may ever help in a game.
]]

const OpnEconomy = require("./OpnEconomy")

export type Pet = {
	Id: string, -- in saved data, so it has to stay
	Name: string,
	Line: string,
	Rarity: OpnEconomy.Rarity,
}

const PETS: { Pet } = {
	{ Id = "Sprinkles", Name = "Sprinkles", Line = "A cupcake with feet", Rarity = "Common" },
	{ Id = "Oatie", Name = "Oatie", Line = "An oatmeal raisin cookie", Rarity = "Common" },
	{ Id = "Smudge", Name = "Smudge", Line = "An eraser, never sorry", Rarity = "Common" },
	{ Id = "Stubby", Name = "Stubby", Line = "A pencil with a point", Rarity = "Common" },
	{ Id = "Sudsy", Name = "Sudsy", Line = "A car wash sponge", Rarity = "Common" },
	{ Id = "Gulp", Name = "Gulp", Line = "A gym water bottle", Rarity = "Common" },
	{ Id = "Scoopy", Name = "Scoopy", Line = "The happiest cone", Rarity = "Uncommon" },
	{ Id = "Dumbelle", Name = "Dumbelle", Line = "One more rep", Rarity = "Uncommon" },
	{ Id = "Treads", Name = "Treads", Line = "A tire with bounce", Rarity = "Uncommon" },
	{ Id = "Globey", Name = "Globey", Line = "A classroom globe", Rarity = "Uncommon" },
	{ Id = "Kettle", Name = "Kettle", Line = "Lifts itself", Rarity = "Rare" },
	{ Id = "Sparky", Name = "Sparky", Line = "Always on", Rarity = "Rare" },
	{ Id = "TickTock", Name = "Tick-Tock", Line = "Never off the beat", Rarity = "Rare" },
	{ Id = "Champ", Name = "Champ", Line = "Won once", Rarity = "Legendary" },
	{ Id = "Disco", Name = "Disco", Line = "Born for this", Rarity = "Legendary" },
	{ Id = "Nova", Name = "Nova", Line = "Dessert from space", Rarity = "Legendary" },
	{ Id = "Boingo", Name = "Boingo", Line = "A frog on a spring", Rarity = "Mythic" },
	{ Id = "Zoomer", Name = "Zoomer", Line = "A snail with a rocket", Rarity = "Mythic" },
	{ Id = "BooBubble", Name = "Boo Bubble", Line = "A shy ghost", Rarity = "Transcendent" },
	{ Id = "Toasty", Name = "Toasty", Line = "A tiny dragon", Rarity = "Transcendent" },
}

local Module = {}

Module.Pets = PETS
-- Everybody's from the start.
Module.FreePet = "Sprinkles"

function Module.find(id: unknown): Pet?
	for _, pet in PETS do
		if pet.Id == id then
			return pet
		end
	end
	return nil
end

--[[
	Returns what a pet costs without a box, or nil for one that only comes out of
	boxes and for the free one.
]]
function Module.getPrice(pet: Pet): number?
	return if pet.Id == Module.FreePet then nil else OpnEconomy.getTier(pet.Rarity).PetPrice
end

return Module
