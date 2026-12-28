--!strict

export type Pack = {
	Id: string,
	Coins: number,
	Robux: number, -- what the shop shows, so keep it the same as the product's price
	ProductId: number?, -- nil until the product exists on Roblox
}

-- Sized like Roblox's own Robux packs. Bigger ones are a better deal, but never
-- better than buying an item with Robux straight away.
const PACKS: { Pack } = {
	{ Id = "Coins1", Coins = 4000, Robux = 80 },
	{ Id = "Coins2", Coins = 21000, Robux = 400 },
	{ Id = "Coins3", Coins = 44000, Robux = 800 },
	{ Id = "Coins4", Coins = 96000, Robux = 1700 },
	{ Id = "Coins5", Coins = 260000, Robux = 4500 },
}

local Module = {}

Module.Packs = PACKS

function Module.find(id: unknown): Pack?
	for _, pack in PACKS do
		if pack.Id == id then
			return pack
		end
	end
	return nil
end

function Module.findByProduct(productId: number): Pack?
	for _, pack in PACKS do
		if pack.ProductId == productId then
			return pack
		end
	end
	return nil
end

--[[
	Returns how many percent more coins a pack gives than the smallest pack does
	for the same Robux.
]]
function Module.getBonus(pack: Pack): number
	local base = PACKS[1].Coins / PACKS[1].Robux
	return math.round((pack.Coins / pack.Robux / base - 1) * 100)
end

return Module
