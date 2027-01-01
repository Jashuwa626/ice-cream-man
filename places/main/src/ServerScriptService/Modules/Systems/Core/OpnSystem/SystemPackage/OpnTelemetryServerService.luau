--!strict

--[[
	Tells Roblox's analytics where OPN Coins come from and go, so the prices can be
	checked against what real players earn. Studio sends nothing.
]]

const AnalyticsService = game:GetService("AnalyticsService")
const RunService = game:GetService("RunService")

const OpnServerService = require("./OpnServerService")

-- What the dashboard calls the currency.
const CURRENCY = "OPN Coins"

local Module = {}

local function log(
	player: Player,
	flow: Enum.AnalyticsEconomyFlowType,
	coins: number,
	kind: string,
	item: string?
)
	if RunService:IsStudio() or coins <= 0 or not player.Parent then
		return
	end
	-- Analytics must never get in the way of paying, whatever it throws.
	pcall(function()
		AnalyticsService:LogEconomyEvent(
			player,
			flow,
			CURRENCY,
			coins,
			OpnServerService:GetCoins(player),
			kind,
			item
		)
	end)
end

--[[
	Coins a player got, and what for, such as "Participation" or "Quest". Keep the
	sources few, because the dashboard only tells so many apart.
]]
function Module:Earned(player: Player, coins: number, source: string)
	log(player, Enum.AnalyticsEconomyFlowType.Source, coins, source)
end

--[[
	Coins a player spent on an item.
]]
function Module:Spent(player: Player, coins: number, item: string)
	log(player, Enum.AnalyticsEconomyFlowType.Sink, coins, "Shop", item)
end

--[[
	What a whole round paid, as coins an hour. The economy aims for 1,200 to 1,800.
]]
function Module:RoundEnded(player: Player, coins: number, seconds: number)
	if RunService:IsStudio() or seconds <= 0 or not player.Parent then
		return
	end
	-- Same as above: a lost number is better than a lost round.
	pcall(function()
		AnalyticsService:LogCustomEvent(player, "CoinsPerHour", coins / seconds * 3600)
	end)
end

return Module
