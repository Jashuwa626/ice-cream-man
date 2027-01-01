--!strict

--[[
	Finds out who may buy boxes. OPN Coins can be bought with Robux, so Roblox counts a
	box for coins as a paid random item, which some countries don't allow. Until Roblox
	says somebody may, CanBuyBoxes isn't true on them, and nobody sells them one.
]]

const Players = game:GetService("Players")
const PolicyService = game:GetService("PolicyService")

const ATTRIBUTE = "CanBuyBoxes"
const RETRY_SECONDS = 20

local Module = {}

local isWatching = false

local function checkAsync(player: Player)
	while player.Parent do
		-- The request throws when Roblox's service is down.
		local hasAnswer, policy = pcall(function()
			return PolicyService:GetPolicyInfoForPlayerAsync(player)
		end)
		if hasAnswer then
			player:SetAttribute(ATTRIBUTE, policy.ArePaidRandomItemsRestricted == false)
			return
		end
		task.wait(RETRY_SECONDS)
	end
end

--[[
	Starts to ask for everybody who joins. Calling it again does nothing.
]]
function Module:Watch()
	if isWatching then
		return
	end
	isWatching = true
	Players.PlayerAdded:Connect(checkAsync)
	for _, player in Players:GetPlayers() do
		task.spawn(checkAsync, player)
	end
end

function Module:CanBuy(player: Player): boolean
	return player:GetAttribute(ATTRIBUTE) == true
end

return Module
