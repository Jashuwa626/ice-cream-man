--!strict

const ReplicatedStorage = game:GetService("ReplicatedStorage")

-- Shorter than the client's wait, so a late packet never eats a fair roll.
const COOLDOWN_SECONDS = 2.6

local Module = {}

local canRoll: ((player: Player) -> boolean)? = nil
local rolledHandlers: { (player: Player) -> () } = {}
local lastRollAt: { [Player]: number? } = setmetatable({}, { __mode = "k" }) :: any

--[[
	Sets the rule for who may roll. Nobody can before it is set.
]]
function Module:SetRule(rule: (player: Player) -> boolean)
	canRoll = rule
end

--[[
	Calls a handler with each player whose roll counts.
]]
function Module:OnRolled(handler: (player: Player) -> ())
	table.insert(rolledHandlers, handler)
end

function Module:Init()
	-- The roller moves its own character, as with walking. The server only
	-- decides whether everybody else gets to see a roll.
	ReplicatedStorage.Remotes.Roll.OnServerEvent:Connect(function(player: Player)
		local character = player.Character
		local now = os.clock()
		if
			not character
			or not canRoll
			or not canRoll(player)
			or now - (lastRollAt[player] or 0) < COOLDOWN_SECONDS
		then
			return
		end
		lastRollAt[player] = now
		for _, handler in rolledHandlers do
			handler(player)
		end
		ReplicatedStorage.Remotes.Roll:FireAllClients(character)
	end)
end

return Module
