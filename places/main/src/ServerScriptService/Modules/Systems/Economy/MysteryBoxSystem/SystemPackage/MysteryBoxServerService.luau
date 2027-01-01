--!strict

const Players = game:GetService("Players")

const BoxRules = require("./BoxRules")
const BoxSceneServerService = require(
	"@game/ServerScriptService/Modules/Systems/Core/OpnSystem/SystemPackage/BoxSceneServerService"
)

export type Hooks = {
	Owns: (player: Player, itemId: string) -> boolean,
	Grant: (player: Player, itemId: string) -> (),
	PayDuplicate: (player: Player, coins: number) -> (),
	AddBox: (player: Player) -> (),
	-- Uses up a player's free box. Returns false, and says why, when none is ready.
	TakeFree: (player: Player) -> boolean,
	-- Returns false when the player has no box left.
	TakeBox: (player: Player) -> boolean,
	Save: (player: Player) -> (),
	-- Whether the player has time for the whole scene. Otherwise it plays in a corner of
	-- their own screen.
	IsCalm: (player: Player) -> boolean,
	-- Tells a player who had to go before the end what they got.
	OnCutShort: (player: Player, itemId: string) -> (),
}

-- On the player until their first box of the visit, which is a lucky one.
const LUCKY_ATTRIBUTE = "HasLuckyBox"

local Module = {}

local prizes: { BoxRules.Prize } = {}
local hooks: Hooks? = nil
-- What came out of the last box.
local opened: { [Player]: string? } = {}
local random = Random.new()

--[[
	Sets what the boxes hold and how a prize is handed over.
]]
function Module:Configure(newPrizes: { BoxRules.Prize }, newHooks: Hooks)
	prizes = newPrizes
	hooks = newHooks
end

--[[
	Gives a player a box to open whenever they like.
]]
function Module:Award(player: Player)
	assert(hooks, "Configure must run before Award")
	hooks.AddBox(player)
end

--[[
	Gives a player the free box for their games, if it is ready. Returns whether it was.
]]
function Module:TakeFree(player: Player): boolean
	assert(hooks, "Configure must run before TakeFree")
	if not hooks.TakeFree(player) then
		return false
	end
	hooks.AddBox(player)
	return true
end

local function getPrize(current: Hooks, player: Player): (BoxRules.Prize, number)
	local isLucky = player:GetAttribute(LUCKY_ATTRIBUTE) == true
	player:SetAttribute(LUCKY_ATTRIBUTE, nil)
	local prize = BoxRules.pickPrize(prizes, random, isLucky)
	local duplicateCoins = 0
	if current.Owns(player, prize.Id) then
		duplicateCoins = BoxRules.getTier(prize.Rarity).DuplicateCoins
		current.PayDuplicate(player, duplicateCoins)
	else
		current.Grant(player, prize.Id)
	end
	current.Save(player)
	return prize, duplicateCoins
end

--[[
	Opens one of the player's boxes, wherever they are. The prize is theirs at once, so
	leaving early loses nothing.
]]
function Module:Open(player: Player)
	local current = hooks
	assert(current, "Configure must run before Open")
	if BoxSceneServerService:IsShowing(player) or not current.TakeBox(player) then
		return
	end
	local prize, duplicateCoins = getPrize(current, player)
	opened[player] = prize.Id
	BoxSceneServerService:Show(player, prize.Id, duplicateCoins, current.IsCalm(player))
end

--[[
	Whether a player is in the middle of opening a box.
]]
function Module:IsOpening(player: Player): boolean
	return BoxSceneServerService:IsShowing(player)
end

--[[
	Lets a player go in the middle of an opening, such as when their game starts.
]]
function Module:CutShort(player: Player)
	local itemId = opened[player]
	if itemId and hooks and BoxSceneServerService:IsShowing(player) then
		BoxSceneServerService:End(player)
		hooks.OnCutShort(player, itemId)
	end
end

local function onPlayerAdded(player: Player)
	player:SetAttribute(LUCKY_ATTRIBUTE, true)
end

function Module:Init()
	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(function(player: Player)
		opened[player] = nil
	end)
	for _, player in Players:GetPlayers() do
		onPlayerAdded(player)
	end
end

return Module
