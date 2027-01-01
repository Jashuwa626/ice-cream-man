--!strict

const ItemLevelRules = require("./ItemLevelRules")
const WalletServerService = require(
	"@game/ServerScriptService/Modules/Systems/Economy/WalletSystem/SystemPackage/WalletServerService"
)

local Module = {}

function Module:GetLevel(player: Player, itemId: string): number
	local _, levelMark = ItemLevelRules.getMarkNames(itemId)
	return ItemLevelRules.getLevel(WalletServerService:GetMark(player, levelMark))
end

--[[
	Counts a finished game toward an item's next level.
]]
function Module:CountGame(player: Player, itemId: string)
	if not WalletServerService:IsLoaded(player) then
		return
	end
	local gamesMark = ItemLevelRules.getMarkNames(itemId)
	local games = WalletServerService:GetMark(player, gamesMark) or 0
	WalletServerService:SetMark(player, gamesMark, games + 1)
end

--[[
	Raises an item one level, if it has the games and its owner has the coins.
	Ownership is the caller's to check.
]]
function Module:LevelUpAsync(player: Player, itemId: string): boolean
	if not WalletServerService:PrepareToSpendAsync(player) then
		return false
	end
	local gamesMark, levelMark = ItemLevelRules.getMarkNames(itemId)
	local level = Module:GetLevel(player, itemId)
	local step = ItemLevelRules.getNextStep(level)
	if not step or (WalletServerService:GetMark(player, gamesMark) or 0) < step.Games then
		return false
	end
	if WalletServerService:Spend(player, step.Coins) ~= "Bought" then
		WalletServerService:Refuse(player, "You need more OPN Coins!")
		return false
	end
	WalletServerService:SetMark(player, levelMark, level)
	WalletServerService:Save(player)
	WalletServerService:Cheer(player)
	return true
end

return Module
