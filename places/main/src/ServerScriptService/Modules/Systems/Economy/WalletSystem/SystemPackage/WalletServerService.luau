--!strict

--[[
	What each player has: this game's share of their OPN Coins and pets, and the items,
	marks and boxes that belong to this game alone. All of it is in one save, so coins
	never leave without the item they paid for.
]]

const DataStoreService = game:GetService("DataStoreService")
const HttpService = game:GetService("HttpService")
const Players = game:GetService("Players")
const ReplicatedStorage = game:GetService("ReplicatedStorage")
const RunService = game:GetService("RunService")

const OpnPetCatalog =
	require("@game/ServerScriptService/Modules/Systems/Core/OpnSystem/SystemPackage/OpnPetCatalog")
const OpnServerService = require(
	"@game/ServerScriptService/Modules/Systems/Core/OpnSystem/SystemPackage/OpnServerService"
)
const OpnShare =
	require("@game/ServerScriptService/Modules/Systems/Core/OpnSystem/SystemPackage/OpnShare")
const WalletData = require("./WalletData")

type Wallet = {
	Share: OpnShare.Share,
	-- Earned minus spent since the last save.
	Unsaved: number,
	Owned: { [string]: boolean? },
	Marks: { [string]: number? },
	Boxes: number,
	UnsavedBoxes: number, -- got minus opened since the last save
	UnsavedQuest: WalletData.QuestPay?,
	Loadout: { [string]: string? },
	HasUnsavedItems: boolean, -- or marks, pets, or a changed loadout
	-- On its way to the store, or to be sent again after a save failed.
	Change: WalletData.Change?,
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
const STUDIO_COINS = 20000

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
	-- Before the save is in, the balance counts as loading.
	if wallet.IsLoaded then
		OpnServerService:SetOwnShare(player, wallet.Share)
	end
	player:SetAttribute("Boxes", wallet.Boxes)
	for id in wallet.Owned do
		player:SetAttribute("Owns_" .. id, true)
	end
	for id, time in wallet.Marks do
		player:SetAttribute("Mark_" .. id, time)
	end
	player:SetAttribute("IsWalletLoaded", wallet.IsLoaded)
end

local function hasChanges(wallet: Wallet): boolean
	return wallet.Change ~= nil
		or wallet.Unsaved ~= 0
		or wallet.UnsavedBoxes ~= 0
		or wallet.HasUnsavedItems
end

local function applySaved(wallet: Wallet, saved: unknown)
	local data = WalletData.read(saved)
	local share = WalletData.getShare(data)
	-- Coins and pets can come in before the save does.
	share.Net += wallet.Share.Net
	for _, petId in wallet.Share.Pets do
		OpnShare.addPet(share, petId)
	end
	wallet.Share = share
	if not data.Opn and next(data :: any) then
		-- Other games only see what was moved over once it is saved.
		wallet.HasUnsavedItems = true
	end
	wallet.Boxes += data.Boxes or 0
	local owned: { [string]: boolean? } = data.Owned or {}
	for id in owned do
		wallet.Owned[id] = true
	end
	local marks: { [string]: number? } = data.Marks or {}
	for id, time in marks do
		wallet.Marks[id] = time
	end
	wallet.Loadout = data.Loadout or {}
end

local function earn(wallet: Wallet, coins: number)
	OpnShare.earn(wallet.Share, coins)
	wallet.Unsaved += coins
end

local function takeChange(wallet: Wallet): WalletData.Change
	local change: WalletData.Change = {
		Id = HttpService:GenerateGUID(false),
		Coins = wallet.Unsaved,
		Boxes = wallet.UnsavedBoxes,
		Owned = table.clone(wallet.Owned),
		Marks = table.clone(wallet.Marks),
		Loadout = if wallet.IsLoaded then table.clone(wallet.Loadout) else nil,
		Share = table.clone(wallet.Share),
		Quest = wallet.UnsavedQuest,
	}
	change.Share.Pets = table.clone(wallet.Share.Pets)
	wallet.Unsaved = 0
	wallet.UnsavedBoxes = 0
	wallet.UnsavedQuest = nil
	wallet.HasUnsavedItems = false
	return change
end

local function sendChangeAsync(player: Player, change: WalletData.Change): boolean
	-- Writing throws when Roblox's data service is busy or down.
	return (
		pcall(function()
			getStore():UpdateAsync(tostring(player.UserId), function(saved: any)
				local data = WalletData.read(saved)
				return if WalletData.merge(data, change) then data else nil
			end)
		end)
	)
end

-- Saves only what changed on top of what is stored, so a slow load or a second
-- server can never wipe somebody's coins.
local function saveAsync(player: Player, wallet: Wallet)
	if not wallet.CanSave or isSaving[player] then
		return
	end
	-- Loading adds what came in before it, so only somebody who leaves saves without.
	if not wallet.IsLoaded and wallets[player] then
		return
	end
	isSaving[player] = true
	-- A change that failed before goes out again as it was, and then what came after.
	local isRetry = wallet.Change ~= nil
	for _ = 1, if isRetry then 2 else 1 do
		if not hasChanges(wallet) then
			break
		end
		local change = wallet.Change or takeChange(wallet)
		wallet.Change = change
		if not sendChangeAsync(player, change) then
			break
		end
		wallet.Change = nil
	end
	isSaving[player] = nil
end

local function loadAsync(player: Player, wallet: Wallet)
	while player.Parent and not wallet.IsLoaded do
		-- Reading throws when Roblox's data service is busy or down.
		local hasRead, saved = pcall(function()
			return getStore():GetAsync(tostring(player.UserId))
		end)
		if hasRead then
			if RunService:IsStudio() and saved == nil then
				earn(wallet, STUDIO_COINS)
			end
			applySaved(wallet, saved)
			wallet.IsLoaded = true
			publish(player, wallet)
			task.spawn(saveAsync, player, wallet)
			return
		elseif RunService:IsStudio() then
			-- Studio has no access to saved data until its game settings allow it.
			earn(wallet, STUDIO_COINS)
			wallet.CanSave = false
			wallet.IsLoaded = true
			publish(player, wallet)
			return
		end
		task.wait(LOAD_RETRY_SECONDS)
	end
end

-- Nothing else saves after this, so a failed try is worth repeating.
local function saveLastAsync(player: Player, wallet: Wallet)
	for try = 1, LAST_SAVE_TRIES do
		while isSaving[player] do
			task.wait()
		end
		saveAsync(player, wallet)
		if not wallet.CanSave or not hasChanges(wallet) then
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
		Share = OpnShare.new(),
		Unsaved = 0,
		Owned = {},
		Marks = {},
		Boxes = 0,
		UnsavedBoxes = 0,
		Loadout = {},
		HasUnsavedItems = false,
		IsLoaded = not canSave,
		CanSave = canSave,
	}
	if not canSave then
		earn(wallet, STUDIO_COINS)
	end
	wallets[player] = wallet
	-- Pets from every game get the same mark as items of this one.
	player:GetAttributeChangedSignal("OpnPets"):Connect(function()
		local pets = player:GetAttribute("OpnPets")
		for _, petId in string.split(if typeof(pets) == "string" then pets else "", ",") do
			if petId ~= "" then
				player:SetAttribute("Owns_" .. petId, true)
			end
		end
	end)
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
	earn(wallet, amount)
	publish(player, wallet)
	ReplicatedStorage.Remotes.Coins:FireClient(player, amount, reason, coinIndex)
end

--[[
	Gives a player coins without a popup, for when something else shows them.
]]
function Module:AddQuietly(player: Player, amount: number)
	local wallet = wallets[player]
	if wallet then
		earn(wallet, amount)
		publish(player, wallet)
	end
end

--[[
	Pays for a daily quest, as far as the day's quest coins reach in all OPN games
	together. Returns how many it paid.
]]
function Module:AwardQuest(player: Player, coins: number, reason: string): number
	local wallet = wallets[player]
	if not wallet then
		return 0
	end
	local day = OpnShare.getDay(os.time())
	local others = OpnServerService:GetOthers(player)
	local paid = OpnShare.earnQuest(wallet.Share, others, coins, day)
	wallet.Unsaved += paid
	local before = wallet.UnsavedQuest
	local unsaved = if before and before.Day == day then before.Coins else 0
	wallet.UnsavedQuest = { Day = day, Coins = unsaved + paid }
	publish(player, wallet)
	ReplicatedStorage.Remotes.Coins:FireClient(
		player,
		paid,
		if paid > 0 then reason else "Quest done! You have all of today's quest coins."
	)
	return paid
end

--[[
	Pays the coins for the first game somebody finishes in any OPN game. Does nothing from
	then on, or while nobody knows yet whether they had them.
]]
function Module:AwardWelcome(player: Player): number
	local wallet = wallets[player]
	if not wallet or not wallet.IsLoaded or OpnServerService:GetState(player) == "Loading" then
		return 0
	end
	local paid = OpnShare.earnWelcome(wallet.Share, OpnServerService:GetOthers(player))
	if paid > 0 then
		wallet.Unsaved += paid
		publish(player, wallet)
		ReplicatedStorage.Remotes.Coins:FireClient(player, paid, "Welcome to OPN!")
	end
	return paid
end

--[[
	Shows a player a short line beside their coins.
]]
function Module:Tell(player: Player, text: string)
	ReplicatedStorage.Remotes.Coins:FireClient(player, 0, text)
end

--[[
	Tells a player why they didn't get what they asked for, and shakes the button.
]]
function Module:Refuse(player: Player, text: string)
	ReplicatedStorage.Remotes.Purchase:FireClient(player, false)
	Module:Tell(player, text)
end

--[[
	Returns the player's whole balance, which only means something once they can spend.
]]
function Module:GetCoins(player: Player): number
	return OpnServerService:GetCoins(player)
end

function Module:Owns(player: Player, id: string): boolean
	if OpnPetCatalog.find(id) then
		return OpnServerService:OwnsPet(player, id)
	end
	local wallet = wallets[player]
	return wallet ~= nil and wallet.Owned[id] == true
end

--[[
	Gives a player an item for good. A pet goes to all their OPN games.
]]
function Module:Grant(player: Player, id: string)
	local wallet = wallets[player]
	if not wallet then
		return
	end
	if OpnPetCatalog.find(id) then
		if table.find(wallet.Share.Pets, id) then
			return
		end
		OpnShare.addPet(wallet.Share, id)
	elseif wallet.Owned[id] then
		return
	else
		wallet.Owned[id] = true
	end
	wallet.HasUnsavedItems = true
	publish(player, wallet)
end

--[[
	Takes a pet along in every OPN game, or leaves it at home when it is along already.
	Does nothing for a pet the player doesn't have.
]]
function Module:TogglePet(player: Player, petId: string)
	local wallet = wallets[player]
	if not wallet or not wallet.IsLoaded then
		return
	end
	local newPet = if player:GetAttribute("PetId") == petId then "" else petId
	local others = OpnServerService:GetOthers(player)
	if OpnShare.choosePet(wallet.Share, newPet, others, os.time()) == "Done" then
		wallet.HasUnsavedItems = true
		publish(player, wallet)
	end
end

--[[
	Whether the player's save has arrived, so what they have is known.
]]
function Module:IsLoaded(player: Player): boolean
	local wallet = wallets[player]
	return wallet ~= nil and wallet.IsLoaded
end

--[[
	Whether the player did or got anything in a game before, which only means
	something once the save has loaded.
]]
function Module:HasHistory(player: Player): boolean
	local wallet = wallets[player]
	return wallet ~= nil
		and (next(wallet.Marks) ~= nil or next(wallet.Owned) ~= nil or #wallet.Share.Pets > 0)
end

--[[
	Returns a number kept for a player that only ever grows, such as the Unix time
	something last happened.
]]
function Module:GetMark(player: Player, id: string): number?
	local wallet = wallets[player]
	return if wallet then wallet.Marks[id] else nil
end

--[[
	Raises a mark. It goes out with the next save.
]]
function Module:SetMark(player: Player, id: string, value: number)
	local wallet = wallets[player]
	if wallet then
		wallet.Marks[id] = value
		wallet.HasUnsavedItems = true
		publish(player, wallet)
	end
end

--[[
	Returns what was in a slot when the player last played: an item's id, "" for a
	slot they left empty, or nil for one they never touched.
]]
function Module:GetSavedSlot(player: Player, slot: string): string?
	local wallet = wallets[player]
	return if wallet then wallet.Loadout[slot] else nil
end

--[[
	Remembers what is in a slot. It goes out with the next save.
]]
function Module:SetSavedSlot(player: Player, slot: string, id: string)
	local wallet = wallets[player]
	if wallet and wallet.IsLoaded and wallet.Loadout[slot] ~= id then
		wallet.Loadout[slot] = id
		wallet.HasUnsavedItems = true
	end
end

--[[
	Saves now instead of waiting for the next round of saves.
]]
function Module:Save(player: Player)
	local wallet = wallets[player]
	if wallet then
		task.spawn(saveAsync, player, wallet)
	end
end

--[[
	Saves now and returns whether everything is safe, for a purchase that has to
	be stored before Roblox takes the payment.
]]
function Module:SaveAsync(player: Player): boolean
	local wallet = wallets[player]
	if not wallet then
		return false
	end
	while isSaving[player] do
		task.wait()
	end
	saveAsync(player, wallet)
	return not wallet.CanSave or not hasChanges(wallet)
end

--[[
	Puts a mystery box with the player's others, to open whenever they like.
]]
function Module:AddBox(player: Player)
	local wallet = wallets[player]
	if wallet then
		wallet.Boxes += 1
		wallet.UnsavedBoxes += 1
		publish(player, wallet)
		Module:Save(player)
	end
end

--[[
	Takes one of the player's boxes. Returns false when there is none, or while
	nobody knows yet.
]]
function Module:TakeBox(player: Player): boolean
	local wallet = wallets[player]
	if not wallet or not wallet.IsLoaded or wallet.Boxes < 1 then
		return false
	end
	wallet.Boxes -= 1
	wallet.UnsavedBoxes -= 1
	publish(player, wallet)
	return true
end

--[[
	Makes sure the balance is known and recent. Ask right before Spend or Buy, and look
	at everything else again after it, since this can take a moment.
]]
function Module:PrepareToSpendAsync(player: Player): boolean
	return Module:IsLoaded(player) and OpnServerService:PrepareToSpendAsync(player)
end

--[[
	Takes coins for something that is not an item to keep.
]]
function Module:Spend(player: Player, price: number): BuyResult
	local wallet = wallets[player]
	-- Until the saves are read, nobody knows what the player has.
	if not wallet or not wallet.IsLoaded or OpnServerService:GetState(player) == "Loading" then
		return "NotReady"
	end
	local others = OpnShare.getNet(OpnServerService:GetOthers(player))
	if OpnShare.spend(wallet.Share, price, others) ~= "Done" then
		return "TooExpensive"
	end
	wallet.Unsaved -= price
	publish(player, wallet)
	return "Bought"
end

--[[
	Plays the purchase sound for a player. Only for a purchase that went through.
]]
function Module:Cheer(player: Player)
	ReplicatedStorage.Remotes.Purchase:FireClient(player, true)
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
	Pays out coins and boxes bought with Robux and saves them before it returns. Returns
	whether they are saved, also for a receipt that was paid out before.
]]
function Module:AddPurchaseAsync(
	player: Player,
	receiptId: string,
	coins: number,
	boxes: number?
): boolean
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
				isNew = WalletData.applyReceipt(data, receiptId, coins, boxes)
				return data
			end)
		end)
		if not hasSaved then
			return false
		end
	end
	if isNew then
		-- Already saved above, so it does not count as unsaved.
		OpnShare.earn(wallet.Share, coins)
		wallet.Boxes += boxes or 0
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
