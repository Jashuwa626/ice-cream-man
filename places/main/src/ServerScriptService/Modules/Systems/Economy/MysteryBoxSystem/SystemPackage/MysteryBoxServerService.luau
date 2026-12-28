--!strict

const Players = game:GetService("Players")
const ReplicatedStorage = game:GetService("ReplicatedStorage")

const BoxRules = require("./BoxRules")

export type Hooks = {
	Owns: (player: Player, itemId: string) -> boolean,
	Grant: (player: Player, itemId: string) -> (),
	PayDuplicate: (player: Player, coins: number) -> (),
	-- Whether the player is somewhere they can watch their box open.
	IsWatchable: (player: Player) -> boolean,
}
type Opening = { ItemId: string, DuplicateCoins: number }

const CHECK_SECONDS = 0.5

local Module = {}

local prizes: { BoxRules.Prize } = {}
local hooks: Hooks? = nil
local waiting: { [Player]: { Opening } } = {}
local random = Random.new()

--[[
	Sets what the boxes hold and how a prize is handed over.
]]
function Module:Configure(newPrizes: { BoxRules.Prize }, newHooks: Hooks)
	prizes = newPrizes
	hooks = newHooks
end

--[[
	Gives a player a box. The prize is theirs at once, so leaving early loses
	nothing. They watch it open when they are back in the hub.
]]
function Module:Award(player: Player)
	local current = hooks
	assert(current, "Configure must run before Award")
	local prize = BoxRules.pickPrize(prizes, random)
	local duplicateCoins = 0
	if current.Owns(player, prize.Id) then
		duplicateCoins = BoxRules.getTier(prize.Rarity).DuplicateCoins
		current.PayDuplicate(player, duplicateCoins)
	else
		current.Grant(player, prize.Id)
	end
	local openings = waiting[player] or {}
	table.insert(openings, { ItemId = prize.Id, DuplicateCoins = duplicateCoins })
	waiting[player] = openings
end

function Module:Start()
	Players.PlayerRemoving:Connect(function(player: Player)
		waiting[player] = nil
	end)
	task.spawn(function()
		while true do
			task.wait(CHECK_SECONDS)
			for player, openings in waiting do
				if not hooks or not hooks.IsWatchable(player) then
					continue
				end
				waiting[player] = nil
				for _, opening in openings do
					ReplicatedStorage.Remotes.MysteryBox:FireClient(
						player,
						opening.ItemId,
						opening.DuplicateCoins
					)
				end
			end
		end
	end)
end

return Module
