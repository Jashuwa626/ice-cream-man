--!strict

const DataStoreService = game:GetService("DataStoreService")
const Players = game:GetService("Players")
const ReplicatedStorage = game:GetService("ReplicatedStorage")
const RunService = game:GetService("RunService")

const WalletData = require("./WalletData")

type Wallet = {
	Coins: number,
	-- Earned minus spent since the last save.
	Unsaved: number,
	Owned: { [string]: boolean? },
	HasUnsavedItems: boolean,
	IsLoaded: boolean,
	CanSave: boolean,
}

export type BuyResult = "Bought" | "TooExpensive" | "NotReady"

const STORE_NAME = "Wallets"
const STUDIO_STORE_NAME = "StudioWallets"
const LAST_SAVE_TRIES = 4
const AUTOSAVE_SECONDS = 90
const LOAD_RETRY_SECONDS = 6
-- Enough to try things right away. Roblox saves nothing for a place that is not
-- published, so in one of those every test starts over with this.
const STUDIO_COINS = 100000

local Module = {}

local wallets: { [Player]: Wallet? } = {}
local isSaving: { [Player]: boolean? } = {}
local leaving: { [Player]: boolean? } = {}

local function getStore(): DataStore
	return DataStoreService:GetDataStore(
		if RunService:IsStudio() then STUDIO_STORE_NAME else STORE_NAME
	)
end

local function publish(player: Player, wallet: Wallet)
	player:SetAttribute("Coins", wallet.Coins)
	for id in wallet.Owned do
		player:SetAttribute("Owns_" .. id, true)
	end
end

local function applySaved(wallet: Wallet, saved: unknown)
	local data = WalletData.read(saved)
	wallet.Coins += data.Coins or 0
	local owned: { [string]: boolean? } = data.Owned or {}
	for id in owned do
		wallet.Owned[id] = true
	end
end

local function loadAsync(player: Player, wallet: Wallet)
	while player.Parent and not wallet.IsLoaded do
		-- Reading throws when Roblox's data service is busy or down.
		local hasRead, saved = pcall(function()
			return getStore():GetAsync(tostring(player.UserId))
		end)
		if hasRead then
			if RunService:IsStudio() and saved == nil then
				wallet.Coins += STUDIO_COINS
				wallet.Unsaved += STUDIO_COINS
			end
			applySaved(wallet, saved)
			wallet.IsLoaded = true
			publish(player, wallet)
			return
		elseif RunService:IsStudio() then
			-- Studio has no access to saved data until its game settings allow it.
			wallet.Coins += STUDIO_COINS
			wallet.CanSave = false
			wallet.IsLoaded = true
			publish(player, wallet)
			return
		end
		task.wait(LOAD_RETRY_SECONDS)
	end
end

-- Saves only what changed on top of what is stored, so a slow load or a second
-- server can never wipe somebody's coins.
local function saveAsync(player: Player, wallet: Wallet)
	if not wallet.CanSave or isSaving[player] then
		return
	end
	if wallet.Unsaved == 0 and not wallet.HasUnsavedItems then
		return
	end
	isSaving[player] = true
	local change = wallet.Unsaved
	local owned = table.clone(wallet.Owned)
	wallet.Unsaved = 0
	wallet.HasUnsavedItems = false
	-- Writing throws when Roblox's data service is busy or down.
	local hasSaved = pcall(function()
		getStore():UpdateAsync(tostring(player.UserId), function(saved: any)
			local data = WalletData.read(saved)
			WalletData.merge(data, change, owned)
			return data
		end)
	end)
	if not hasSaved then
		wallet.Unsaved += change
		wallet.HasUnsavedItems = true
	end
	isSaving[player] = nil
end

-- Nothing else saves after this, so a failed try is worth repeating.
local function saveLastAsync(player: Player, wallet: Wallet)
	for try = 1, LAST_SAVE_TRIES do
		while isSaving[player] do
			task.wait()
		end
		saveAsync(player, wallet)
		if not wallet.CanSave or (wallet.Unsaved == 0 and not wallet.HasUnsavedItems) then
			return
		end
		task.wait(try)
	end
end

local function onPlayerAdded(player: Player)
	if wallets[player] then
		return
	end
	-- A place that is not published has nowhere to save to.
	local canSave = game.GameId ~= 0
	local wallet: Wallet = {
		Coins = if canSave then 0 else STUDIO_COINS,
		Unsaved = 0,
		Owned = {},
		HasUnsavedItems = false,
		IsLoaded = not canSave,
		CanSave = canSave,
	}
	wallets[player] = wallet
	publish(player, wallet)
	if canSave then
		task.spawn(loadAsync, player, wallet)
	end
end

local function onPlayerRemoving(player: Player)
	local wallet = wallets[player]
	wallets[player] = nil
	if not wallet then
		return
	end
	leaving[player] = true
	saveLastAsync(player, wallet)
	leaving[player] = nil
end

--[[
	Gives a player coins and shows them why. A coin index hides that coin on
	their screen.
]]
function Module:Award(player: Player, amount: number, reason: string, coinIndex: number?)
	local wallet = wallets[player]
	if not wallet then
		return
	end
	wallet.Coins += amount
	wallet.Unsaved += amount
	publish(player, wallet)
	ReplicatedStorage.Remotes.Coins:FireClient(player, amount, reason, coinIndex)
end

--[[
	Gives a player coins without a popup, for when something else shows them.
]]
function Module:AddQuietly(player: Player, amount: number)
	local wallet = wallets[player]
	if wallet then
		wallet.Coins += amount
		wallet.Unsaved += amount
		publish(player, wallet)
	end
end

--[[
	Shows a player a short line beside their coins.
]]
function Module:Tell(player: Player, text: string)
	ReplicatedStorage.Remotes.Coins:FireClient(player, 0, text)
end

function Module:GetCoins(player: Player): number
	local wallet = wallets[player]
	return if wallet then wallet.Coins else 0
end

function Module:Owns(player: Player, id: string): boolean
	local wallet = wallets[player]
	return wallet ~= nil and wallet.Owned[id] == true
end

--[[
	Gives a player an item for good.
]]
function Module:Grant(player: Player, id: string)
	local wallet = wallets[player]
	if wallet and not wallet.Owned[id] then
		wallet.Owned[id] = true
		wallet.HasUnsavedItems = true
		publish(player, wallet)
	end
end

--[[
	Takes coins for something that is not an item to keep.
]]
function Module:Spend(player: Player, price: number): BuyResult
	local wallet = wallets[player]
	-- Until the save loads, nobody knows what the player has.
	if not wallet or not wallet.IsLoaded then
		return "NotReady"
	end
	if wallet.Coins < price then
		return "TooExpensive"
	end
	wallet.Coins -= price
	wallet.Unsaved -= price
	publish(player, wallet)
	return "Bought"
end

--[[
	Buys an item for good. An item the player has already costs nothing again.
]]
function Module:Buy(player: Player, id: string, price: number): BuyResult
	if Module:Owns(player, id) then
		return "Bought"
	end
	local result: BuyResult = Module:Spend(player, price)
	local wallet = wallets[player]
	if result == "Bought" and wallet then
		Module:Grant(player, id)
		task.spawn(saveAsync, player, wallet)
	end
	return result
end

--[[
	Pays out coins bought with Robux and saves them before it returns. Returns
	whether they are saved, also for a receipt that was paid out before.
]]
function Module:AddPurchaseAsync(player: Player, receiptId: string, coins: number): boolean
	local wallet = wallets[player]
	while wallet and player.Parent and not wallet.IsLoaded do
		task.wait(1)
	end
	if not wallet or not wallet.IsLoaded then
		return false
	end
	local isNew = true
	if wallet.CanSave then
		-- Writing throws when Roblox's data service is busy or down.
		local hasSaved = pcall(function()
			getStore():UpdateAsync(tostring(player.UserId), function(saved: any)
				local data = WalletData.read(saved)
				isNew = WalletData.applyReceipt(data, receiptId, coins)
				return data
			end)
		end)
		if not hasSaved then
			return false
		end
	end
	if isNew then
		-- Already saved above, so it does not count as unsaved.
		wallet.Coins += coins
		publish(player, wallet)
		ReplicatedStorage.Remotes.Coins:FireClient(player, coins, "Thank you!")
	end
	return true
end

function Module:Init()
	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(onPlayerRemoving)
	for _, player in Players:GetPlayers() do
		onPlayerAdded(player)
	end
	task.spawn(function()
		while true do
			task.wait(AUTOSAVE_SECONDS)
			for player, wallet in wallets do
				task.spawn(saveAsync, player, wallet :: Wallet)
			end
		end
	end)
	game:BindToClose(function()
		local waiting = 0
		for player, wallet in wallets do
			waiting += 1
			task.spawn(function()
				saveLastAsync(player, wallet :: Wallet)
				waiting -= 1
			end)
		end
		while waiting > 0 or next(isSaving) or next(leaving) do
			task.wait()
		end
	end)
end

return Module
