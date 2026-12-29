--!strict

const Players = game:GetService("Players")
const ReplicatedStorage = game:GetService("ReplicatedStorage")

const GroupGiftRules = require("../SystemPackage/GroupGiftRules")
const LoadoutCatalog = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/LoadoutSystem/SystemPackage/LoadoutCatalog"
)
const WalletServerService = require(
	"@game/ServerScriptService/Modules/Systems/Economy/WalletSystem/SystemPackage/WalletServerService"
)

local Module = {}

local isChecking: { [Player]: boolean? } = {}

local function canTake(player: Player): boolean
	return player.Parent ~= nil
		and WalletServerService:IsLoaded(player)
		and not WalletServerService:GetMark(player, GroupGiftRules.Mark)
end

local function give(player: Player)
	WalletServerService:SetMark(player, GroupGiftRules.Mark, os.time())
	WalletServerService:Award(player, GroupGiftRules.Coins, "Thanks for joining!")
	local petId = GroupGiftRules.choosePet(function(id)
		return WalletServerService:Owns(player, id)
	end)
	local pet = petId and LoadoutCatalog.find(petId)
	if pet then
		WalletServerService:Grant(player, pet.Id)
	end
	-- This saves too, so it comes last.
	WalletServerService:AddBox(player)
	WalletServerService:Tell(
		player,
		if pet then `You got {pet.Name} and a mystery box!` else "You got a mystery box!"
	)
end

local function onClaimed(player: Player)
	if isChecking[player] or not canTake(player) then
		return
	end
	isChecking[player] = true
	-- Throws when Roblox's group service is down. Asked only now, because the
	-- server remembers the first answer for as long as the player stays.
	local hasAnswer, isMember = pcall(function()
		return player:IsInGroupAsync(GroupGiftRules.GroupId)
	end)
	isChecking[player] = nil
	if not canTake(player) then
		return
	end
	if hasAnswer and isMember then
		give(player)
	else
		WalletServerService:Tell(player, "Rejoin and talk to Swirly for your gift!")
	end
end

function Module:Init()
	ReplicatedStorage.Remotes.GroupGift.OnServerEvent:Connect(onClaimed)
	Players.PlayerRemoving:Connect(function(player)
		isChecking[player] = nil
	end)
end

return Module
