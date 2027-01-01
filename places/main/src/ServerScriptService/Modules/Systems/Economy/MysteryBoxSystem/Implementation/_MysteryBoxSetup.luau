--!strict

const ReplicatedStorage = game:GetService("ReplicatedStorage")

const BoxPrizes = require("./BoxPrizes")
const BoxRules = require("../SystemPackage/BoxRules")
const FreeBoxRules = require("../SystemPackage/FreeBoxRules")
const HubServerService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/HubSystem/SystemPackage/HubServerService"
)
const LoadoutCatalog = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/LoadoutSystem/SystemPackage/LoadoutCatalog"
)
const LoadoutServerService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/LoadoutSystem/SystemPackage/LoadoutServerService"
)
const MysteryBoxServerService = require("../SystemPackage/MysteryBoxServerService")
const ShopServerService = require("../../WalletSystem/SystemPackage/ShopServerService")
const VehicleCatalog = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/VehicleSystem/SystemPackage/VehicleCatalog"
)
const VehicleServerService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/VehicleSystem/SystemPackage/VehicleServerService"
)
const WalletServerService = require("../../WalletSystem/SystemPackage/WalletServerService")

local Module = {}

local function takeFree(player: Player): boolean
	-- Before the save arrives, nobody knows when the last one was.
	if not WalletServerService:IsLoaded(player) then
		return false
	end
	local now = os.time()
	local openedAt = WalletServerService:GetMark(player, FreeBoxRules.Mark)
	local finishedAt = WalletServerService:GetMark(player, FreeBoxRules.FinishedMark)
	if not FreeBoxRules.hasPlayed(openedAt, finishedAt) then
		WalletServerService:Tell(player, "Finish a game to get a box!")
		return false
	elseif not FreeBoxRules.isReady(openedAt, finishedAt, now) then
		local minutes = math.ceil(FreeBoxRules.getWait(openedAt, now) / 60)
		WalletServerService:Tell(player, `Your next box is ready in {minutes} min!`)
		return false
	end
	WalletServerService:SetMark(player, FreeBoxRules.Mark, now)
	return true
end

function Module:Init()
	MysteryBoxServerService:Configure(BoxPrizes, {
		Owns = function(player, itemId)
			return WalletServerService:Owns(player, itemId)
		end,
		Grant = function(player, itemId)
			WalletServerService:Grant(player, itemId)
		end,
		PayDuplicate = function(player, coins)
			WalletServerService:AddQuietly(player, coins)
		end,
		AddBox = function(player)
			WalletServerService:AddBox(player)
			WalletServerService:Tell(player, "You got a mystery box!")
		end,
		TakeFree = takeFree,
		TakeBox = function(player)
			return WalletServerService:TakeBox(player)
		end,
		Save = function(player)
			WalletServerService:Save(player)
		end,
		OnCutShort = function(player, itemId)
			local item = LoadoutCatalog.find(itemId)
			if item then
				WalletServerService:Tell(player, `Your box had {item.Name}!`)
			end
		end,
		IsCalm = function(player)
			local activity = player:GetAttribute("Activity")
			return activity == "Hub" or activity == "Queued"
		end,
	})
	if BoxRules.ProductId then
		ShopServerService:RegisterProduct(BoxRules.ProductId, function(player, receiptId)
			return WalletServerService:AddPurchaseAsync(player, receiptId, 0, 1)
		end)
	end
	HubServerService:OnLeaving(function(player)
		MysteryBoxServerService:CutShort(player)
	end)
	ReplicatedStorage.Remotes.Equip.OnServerEvent:Connect(function(player: Player, itemId: unknown)
		local vehicle = VehicleCatalog.find(itemId)
		if vehicle then
			if not vehicle.Price or WalletServerService:Owns(player, vehicle.Id) then
				VehicleServerService:Choose(player, vehicle)
			end
			return
		end
		local item = LoadoutCatalog.find(itemId)
		if not item or item.Kind == "Move" then
			return
		end
		if LoadoutCatalog.isFree(item) or WalletServerService:Owns(player, item.Id) then
			if item.Kind == "Pet" then
				WalletServerService:TogglePet(player, item.Id)
			else
				LoadoutServerService:Toggle(player, item)
			end
		end
	end)
end

return Module
