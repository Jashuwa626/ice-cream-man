--!strict

--[[
	Sells the mystery box with the network's pets, in a game that has no boxes of its own.
	Each game says with Configure how it changes a player's share and when they have time
	for the whole scene.
]]

const BoxPolicyServerService = require("./BoxPolicyServerService")
const BoxSceneServerService = require("./BoxSceneServerService")
const OpnServerService = require("./OpnServerService")
const OpnShare = require("./OpnShare")
const PetBoxRules = require("./PetBoxRules")

type Share = OpnShare.Share
export type Hooks = {
	-- Changes and saves a player's share in one step, and returns what the change did or
	-- why it couldn't be saved. The change can run more than once.
	ChangeAsync: (player: Player, change: (share: Share) -> OpnShare.Result) -> string,
	-- Whether the player may be held still for a few seconds.
	IsCalm: (player: Player) -> boolean,
}

local Module = {}

local hooks: Hooks? = nil
local busy: { [Player]: boolean? } = {}
local random = Random.new()

--[[
	Buys a box for a player, saves what was in it, and then shows it. Returns "Done" or
	what went wrong.
]]
function Module:OpenAsync(player: Player): string
	local current = hooks
	assert(current, "Configure must run before OpenAsync")
	if not BoxPolicyServerService:CanBuy(player) then
		return "NotAllowed"
	end
	if
		BoxSceneServerService:IsShowing(player) or not OpnServerService:PrepareToSpendAsync(player)
	then
		return "NotReady"
	end
	local others = OpnServerService:GetOthers(player)
	-- Rolled out here, because a save that is tried again must not roll again.
	local pet = PetBoxRules.pick(random:NextNumber(), random:NextNumber())
	local coins = 0
	local now = os.time()
	local result = current.ChangeAsync(player, function(share)
		local opened: OpnShare.Result
		opened, coins = PetBoxRules.open(share, pet, PetBoxRules.Price, others, now)
		return opened
	end)
	if result == "Done" and player.Parent then
		BoxSceneServerService:Show(player, pet.Id, coins, current.IsCalm(player))
	end
	return result
end

local function onOpen(player: Player): string
	if busy[player] then
		return "NotReady"
	end
	busy[player] = true
	-- Whatever goes wrong, the player has to be able to try again.
	local hasRun, result = pcall(function()
		return Module:OpenAsync(player)
	end)
	busy[player] = nil
	if not hasRun then
		warn(`A mystery box failed: {result}`)
		return "NotReady"
	end
	return result
end

--[[
	Starts to sell boxes. Has to be called in an Init.
]]
function Module:Configure(newHooks: Hooks)
	assert(not hooks, "Configure runs once")
	hooks = newHooks
	BoxPolicyServerService:Watch()
	local remote = Instance.new("RemoteFunction")
	remote.Name = "Open"
	remote.OnServerInvoke = onOpen
	remote.Parent = BoxSceneServerService:GetFolder()
end

return Module
