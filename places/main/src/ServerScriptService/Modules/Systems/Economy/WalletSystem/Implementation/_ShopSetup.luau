--!strict

const Players = game:GetService("Players")
const PolicyService = game:GetService("PolicyService")
const ReplicatedStorage = game:GetService("ReplicatedStorage")

const BoxRules = require(
	"@game/ServerScriptService/Modules/Systems/Economy/MysteryBoxSystem/SystemPackage/BoxRules"
)
const FreeBoxRules = require(
	"@game/ServerScriptService/Modules/Systems/Economy/MysteryBoxSystem/SystemPackage/FreeBoxRules"
)
const LoadoutCatalog = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/LoadoutSystem/SystemPackage/LoadoutCatalog"
)
const LoadoutServerService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/LoadoutSystem/SystemPackage/LoadoutServerService"
)
const MysteryBoxServerService = require(
	"@game/ServerScriptService/Modules/Systems/Economy/MysteryBoxSystem/SystemPackage/MysteryBoxServerService"
)
const ShopServerService = require("../SystemPackage/ShopServerService")
const VehicleCatalog = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/VehicleSystem/SystemPackage/VehicleCatalog"
)
const VehicleServerService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/VehicleSystem/SystemPackage/VehicleServerService"
)
const WalletServerService = require("../SystemPackage/WalletServerService")

const POLICY_RETRY_SECONDS = 20

local Module = {}

-- Coins can be bought with Robux, so Roblox counts a box bought with coins as a
-- paid random item, which some countries do not allow. Nobody can buy one until
-- Roblox says they may.
local function checkPolicyAsync(player: Player)
	while player.Parent do
		-- The request throws when Roblox's service is down.
		local hasAnswer, policy = pcall(function()
			return PolicyService:GetPolicyInfoForPlayerAsync(player)
		end)
		if hasAnswer then
			player:SetAttribute("CanBuyBoxes", policy.ArePaidRandomItemsRestricted == false)
			return
		end
		task.wait(POLICY_RETRY_SECONDS)
	end
end

local function buyBox(player: Player)
	if player:GetAttribute("CanBuyBoxes") ~= true then
		WalletServerService:Tell(player, "Win a game to get a box!")
		return
	end
	local result: WalletServerService.BuyResult = WalletServerService:Spend(player, BoxRules.Price)
	if result == "Bought" then
		MysteryBoxServerService:Award(player)
	else
		ShopServerService:Refuse(player, result, BoxRules.Price)
	end
end

local function takeFreeBox(player: Player)
	-- Before the save arrives, nobody knows when the last one was.
	if not WalletServerService:IsLoaded(player) then
		return
	end
	local openedAt = WalletServerService:GetMark(player, FreeBoxRules.Mark)
	if FreeBoxRules.getWait(openedAt, os.time()) > 0 then
		return
	end
	MysteryBoxServerService:Award(player)
	WalletServerService:SetMark(player, FreeBoxRules.Mark, os.time())
	WalletServerService:Save(player)
end

local function onShopAction(player: Player, action: unknown, id: unknown)
	local activity = player:GetAttribute("Activity")
	if activity ~= "Hub" and activity ~= "Queued" then
		return
	end
	if action == "BuyBox" then
		buyBox(player)
	elseif action == "FreeBox" then
		takeFreeBox(player)
	elseif action == "OpenBox" then
		MysteryBoxServerService:Open(player)
	elseif typeof(id) ~= "string" then
		return
	elseif action == "Coins" then
		ShopServerService:BuyWithCoins(player, id)
	elseif action == "Robux" then
		ShopServerService:BuyWithRobux(player, id)
	elseif action == "Pack" then
		ShopServerService:BuyPack(player, id)
	end
end

local function registerItems()
	for _, vehicle in VehicleCatalog.Vehicles do
		ShopServerService:Register({
			Id = vehicle.Id,
			Name = vehicle.Name,
			Price = vehicle.Price,
			Equip = function(player)
				VehicleServerService:Choose(player, vehicle)
			end,
		})
	end
	for _, item in LoadoutCatalog.Items do
		if item.IsBoxOnly then
			continue
		end
		ShopServerService:Register({
			Id = item.Id,
			Name = item.Name,
			Price = item.Price,
			Equip = function(player)
				if item.Kind == "Move" then
					-- A move is always on once it is owned.
					WalletServerService:Tell(player, item.Perk)
				else
					LoadoutServerService:Toggle(player, item)
				end
			end,
		})
	end
end

function Module:Init()
	registerItems()
	ReplicatedStorage.Remotes.Shop.OnServerEvent:Connect(onShopAction)
	Players.PlayerAdded:Connect(checkPolicyAsync)
	for _, player in Players:GetPlayers() do
		task.spawn(checkPolicyAsync, player)
	end
end

return Module
