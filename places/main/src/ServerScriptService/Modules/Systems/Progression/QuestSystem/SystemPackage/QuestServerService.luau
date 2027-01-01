--!strict

const OpnTelemetryServerService = require(
	"@game/ServerScriptService/Modules/Systems/Core/OpnSystem/SystemPackage/OpnTelemetryServerService"
)
const QuestRules = require("./QuestRules")
const WalletServerService = require(
	"@game/ServerScriptService/Modules/Systems/Economy/WalletSystem/SystemPackage/WalletServerService"
)

local Module = {}

--[[
	Counts something a player did toward today's quests, and pays for each one it
	finishes.
]]
function Module:Count(player: Player, deed: QuestRules.Deed)
	-- Before the save arrives, a finished quest would look new and pay again.
	if not WalletServerService:IsLoaded(player) then
		return
	end
	local day = QuestRules.getDay(os.time())
	for _, quest in QuestRules.getQuests(day) do
		if quest.Deed ~= deed then
			continue
		end
		local name = QuestRules.getMarkName(quest)
		local done = QuestRules.getDone(quest, WalletServerService:GetMark(player, name), day)
		if done >= quest.Goal then
			continue
		end
		done += 1
		WalletServerService:SetMark(player, name, QuestRules.toMark(day, done))
		if done == quest.Goal then
			local paid = WalletServerService:AwardQuest(player, quest.Coins, "Daily quest done!")
			OpnTelemetryServerService:Earned(player, paid, "Quest")
			WalletServerService:Save(player)
		end
	end
end

return Module
