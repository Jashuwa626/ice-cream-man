--!strict

--[[
	Opens the mystery boxes players win, and sells the pets in them for coins, in a game
	that has no boxes of its own. Each game says with Configure how it changes a player's
	share and when they have time for the whole scene.
]]

const BoxSceneServerService = require("./BoxSceneServerService")
const OpnPetCatalog = require("./OpnPetCatalog")
const OpnServerService = require("./OpnServerService")
const OpnShare = require("./OpnShare")
const OpnTelemetryServerService = require("./OpnTelemetryServerService")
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
	Opens a box a player has, saves what was in it, and then shows it. Returns "Done" or
	what went wrong.
]]
function Module:OpenAsync(player: Player): string
	local current = hooks
	assert(current, "Configure must run before OpenAsync")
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
		opened, coins = PetBoxRules.open(share, pet, others, now)
		return opened
	end)
	if result == "Done" and player.Parent then
		BoxSceneServerService:Show(player, pet.Id, coins, current.IsCalm(player))
		OpnTelemetryServerService:Earned(player, coins, "Box")
	end
	return result
end

--[[
	Sells a player a pet for coins. Returns "Done" or what went wrong.
]]
function Module:BuyPetAsync(player: Player, petId: unknown): string
	local current = hooks
	assert(current, "Configure must run before BuyPetAsync")
	local pet = OpnPetCatalog.find(petId)
	local price = if pet then OpnPetCatalog.getPrice(pet) else nil
	if not pet or not price then
		return "NotForSale"
	end
	if not OpnServerService:PrepareToSpendAsync(player) then
		return "NotReady"
	end
	local others = OpnServerService:GetOthers(player)
	local result = current.ChangeAsync(player, function(share)
		return OpnShare.buyPet(share, pet.Id, price, others)
	end)
	if result == "Done" then
		OpnTelemetryServerService:Spent(player, price, pet.Id)
	end
	return result
end

local function runOnceAsync(player: Player, run: () -> string): string
	if busy[player] then
		return "NotReady"
	end
	busy[player] = true
	-- Whatever goes wrong, the player has to be able to try again.
	local hasRun, result = pcall(run)
	busy[player] = nil
	if not hasRun then
		warn(`A box or pet request failed: {result}`)
		return "NotReady"
	end
	return result
end

local function createRemote(name: string, run: (player: Player, argument: unknown) -> string)
	local remote = Instance.new("RemoteFunction")
	remote.Name = name
	remote.OnServerInvoke = function(player: Player, argument: unknown): string
		return runOnceAsync(player, function()
			return run(player, argument)
		end)
	end
	remote.Parent = BoxSceneServerService:GetFolder()
end

--[[
	Starts to take requests. Has to be called in an Init.
]]
function Module:Configure(newHooks: Hooks)
	assert(not hooks, "Configure runs once")
	hooks = newHooks
	createRemote("Open", function(player)
		return Module:OpenAsync(player)
	end)
	createRemote("BuyPet", function(player, petId)
		return Module:BuyPetAsync(player, petId)
	end)
end

return Module
