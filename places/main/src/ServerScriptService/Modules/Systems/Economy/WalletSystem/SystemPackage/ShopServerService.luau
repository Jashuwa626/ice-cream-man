--!strict

const MarketplaceService = game:GetService("MarketplaceService")
const Players = game:GetService("Players")

const OpnTelemetryServerService = require(
	"@game/ServerScriptService/Modules/Systems/Core/OpnSystem/SystemPackage/OpnTelemetryServerService"
)
const WalletServerService = require("./WalletServerService")
const WalletTypes = require("./WalletTypes")
const formatNumber = require("@game/ServerScriptService/Modules/Utilities/formatNumber")

export type ShopItem = {
	Id: string,
	Name: string,
	Price: WalletTypes.Price?, -- nil for a free item
	Equip: (player: Player) -> (),
}

-- Gives a player what they paid for. Returns whether it is saved.
export type Grant = (player: Player, receiptId: string) -> boolean

const NOT_OPEN_TEXT = "Robux buying opens when the game does!"

local Module = {}

const DOUBLE_TAP_SECONDS = 0.6

local items: { [string]: ShopItem? } = {}
local itemsByPass: { [number]: ShopItem? } = {}
local grantsByProduct: { [number]: Grant? } = {}
-- Whoever just bought something. A second quick tap would take it off again.
local isBuying: { [Player]: boolean? } = {}

local function grantPassesAsync(player: Player)
	for passId, item in itemsByPass do
		-- The request throws when Roblox's store is down.
		local hasAnswer, isOwner = pcall(function()
			return MarketplaceService:UserOwnsGamePassAsync(player.UserId, passId)
		end)
		if hasAnswer and isOwner then
			WalletServerService:Grant(player, (item :: ShopItem).Id)
		end
	end
end

--[[
	Puts an item in the shop. Register everything in Init.
]]
function Module:Register(item: ShopItem)
	items[item.Id] = item
	if item.Price and item.Price.GamePassId then
		itemsByPass[item.Price.GamePassId] = item
	end
end

--[[
	Adds a product. Granting twice must do no harm, because
	Roblox can send a receipt again.
]]
function Module:RegisterProduct(productId: number, grant: Grant)
	grantsByProduct[productId] = grant
end

--[[
	Tells a player why the shop did not take their coins.
]]
function Module:Refuse(player: Player, result: WalletServerService.BuyResult, price: number)
	if result == "TooExpensive" then
		local missing = price - WalletServerService:GetCoins(player)
		WalletServerService:Refuse(player, `{formatNumber(missing)} more OPN Coins to go!`)
	else
		WalletServerService:Refuse(player, "The shop is waking up. Try again soon!")
	end
end

--[[
	Equips an item the player has, or buys it with coins and equips it.
]]
function Module:BuyWithCoinsAsync(player: Player, id: string)
	local item = items[id]
	if not item or isBuying[player] then
		return
	end
	local price = item.Price
	if not price or WalletServerService:Owns(player, id) then
		item.Equip(player)
		return
	end
	isBuying[player] = true
	local isReady = WalletServerService:PrepareToSpendAsync(player)
	local result: WalletServerService.BuyResult = if isReady
		then WalletServerService:Buy(player, id, price.Coins)
		else "NotReady"
	if result == "Bought" then
		OpnTelemetryServerService:Spent(player, price.Coins, id)
		WalletServerService:Cheer(player)
		WalletServerService:Tell(player, `{item.Name} is yours and equipped!`)
		item.Equip(player)
	else
		Module:Refuse(player, result, price.Coins)
	end
	task.delay(DOUBLE_TAP_SECONDS, function()
		isBuying[player] = nil
	end)
end

function Module:BuyWithRobux(player: Player, id: string)
	local item = items[id]
	local price = item and item.Price
	if not price or WalletServerService:Owns(player, id) then
		return
	elseif price.GamePassId then
		MarketplaceService:PromptGamePassPurchase(player, price.GamePassId)
	else
		WalletServerService:Tell(player, NOT_OPEN_TEXT)
	end
end

function Module:Init()
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(
		function(player: Player, passId: number, wasPurchased: boolean)
			local item = itemsByPass[passId]
			if wasPurchased and item then
				WalletServerService:Grant(player, item.Id)
				WalletServerService:Save(player)
				WalletServerService:Cheer(player)
				item.Equip(player)
			end
		end
	)
	MarketplaceService.ProcessReceipt = function(receipt: { [string]: any })
		local player = Players:GetPlayerByUserId(receipt.PlayerId)
		local grant = grantsByProduct[receipt.ProductId]
		-- Without a grant, Roblox sends the receipt again the next time they play.
		if not player then
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end
		local isSaved = grant ~= nil and grant(player, receipt.PurchaseId)
		if isSaved then
			WalletServerService:Cheer(player)
		end
		return if isSaved
			then Enum.ProductPurchaseDecision.PurchaseGranted
			else Enum.ProductPurchaseDecision.NotProcessedYet
	end
end

function Module:Start()
	Players.PlayerAdded:Connect(grantPassesAsync)
	for _, player in Players:GetPlayers() do
		task.spawn(grantPassesAsync, player)
	end
end

return Module
