--!strict

--[[
	Each player's OPN Coins and pets: this game's share, which the game hands over
	with SetOwnShare, plus the shares of the other games.

	It shows them as attributes on the player: OpnState, OpnCoins, OpnPets with the
	owned ids between commas, PetId, OpnBoxes, and OpnQuestCoinsLeft for today.
]]

const Players = game:GetService("Players")

const OpnGames = require("./OpnGames")
const OpnReader = require("./OpnReader")
const OpnShare = require("./OpnShare")

type Share = OpnShare.Share
-- Off when this server can't reach the other games at all, as in Studio or before the
-- key is there. Then the balance is only this game's own coins, and they can be spent.
export type State = "Loading" | "Ready" | "Off"
-- Returns whether it could read, and another game's save.
export type Reader = (
	entry: OpnGames.Game,
	environment: OpnGames.Environment,
	userId: number
) -> (boolean, unknown)
type Purse = {
	Own: Share?,
	Others: { Share }?, -- nil until all of them were read once
	ReadAt: number,
	IsReading: boolean,
}

const RETRY_SECONDS = 6
-- The game somebody just left can still be saving when they arrive, so the first
-- look is followed by two more.
const ARRIVAL_CHECKS = { 8, 20 }
const CHECK_SECONDS = 120
-- Older numbers than this are read again before coins are spent.
const FRESH_SECONDS = 5

local Module = {}

local purses: { [Player]: Purse? } = {}
local reader: Reader? = nil
local ownGame: OpnGames.Game? = nil
local environment: OpnGames.Environment? = nil

local function getPurse(player: Player): Purse
	local purse = purses[player]
	if purse then
		return purse
	end
	local created: Purse = { Own = nil, Others = nil, ReadAt = 0, IsReading = false }
	purses[player] = created
	return created
end

local function getState(purse: Purse): State
	if not reader then
		return "Off"
	end
	return if purse.Own and purse.Others then "Ready" else "Loading"
end

local function getShares(purse: Purse): { Share }
	local shares = table.clone(purse.Others or {})
	if purse.Own then
		table.insert(shares, purse.Own)
	end
	return shares
end

local function show(player: Player, purse: Purse)
	local shares = getShares(purse)
	-- Nothing is shown before this game's own save is in, or a pet would change
	-- right after joining.
	if purse.Own then
		player:SetAttribute("OpnCoins", math.max(OpnShare.getNet(shares), 0))
		player:SetAttribute("OpnPets", table.concat(OpnShare.getPets(shares), ","))
		local petId = OpnShare.getChosenPet(shares)
		player:SetAttribute("PetId", if petId == "" then nil else petId)
		player:SetAttribute("OpnBoxes", OpnShare.getBoxes(shares))
		local today = OpnShare.getDay(os.time())
		player:SetAttribute("OpnQuestCoinsLeft", OpnShare.getQuestCoinsLeft(shares, today))
	end
	player:SetAttribute("OpnState", getState(purse))
end

--[[
	Sets how other games' saves are read and for which game and environment. Without
	a reader there are only this game's own coins.
]]
function Module:SetReader(
	newReader: Reader?,
	entry: OpnGames.Game?,
	newEnvironment: OpnGames.Environment?
)
	reader = newReader
	ownGame = entry
	environment = newEnvironment
end

--[[
	Takes over this game's share of a player, after every change to it. Until the
	first time, the balance counts as loading.
]]
function Module:SetOwnShare(player: Player, share: Share)
	local purse = getPurse(player)
	purse.Own = share
	show(player, purse)
end

function Module:GetState(player: Player): State
	return getState(getPurse(player))
end

--[[
	Returns the whole balance. It only means something once the state isn't Loading.
]]
function Module:GetCoins(player: Player): number
	return math.max(OpnShare.getNet(getShares(getPurse(player))), 0)
end

--[[
	Returns the other games' shares, for OpnShare's buying and choosing.
]]
function Module:GetOthers(player: Player): { Share }
	return getPurse(player).Others or {}
end

function Module:OwnsPet(player: Player, petId: string): boolean
	return OpnShare.owns(getShares(getPurse(player)), petId)
end

--[[
	Reads what the other games say now. Returns whether all of them answered. When one
	doesn't, the numbers from before stay.
]]
function Module:RefreshAsync(player: Player): boolean
	local purse = getPurse(player)
	local read, own, where = reader, ownGame, environment
	if not read or not own or not where then
		return false
	end
	while purse.IsReading do
		task.wait()
	end
	purse.IsReading = true
	local games = OpnGames.getOthers(own)
	local startedAt = os.clock()
	local shares: { Share } = {}
	local waiting = #games
	for _, entry in games do
		task.spawn(function()
			local hasRead, save = read(entry, where :: OpnGames.Environment, player.UserId)
			if hasRead then
				table.insert(shares, OpnShare.readFrom(save, entry.Path))
			end
			waiting -= 1
		end)
	end
	while waiting > 0 do
		task.wait()
	end
	purse.IsReading = false
	if #shares < #games then
		return false
	end
	purse.Others = shares
	purse.ReadAt = startedAt
	show(player, purse)
	return true
end

--[[
	Makes sure the balance is known and recent before coins are spent. Buying waits
	when this returns false. In a game that can't reach the others, its own save is
	all there is to know.
]]
function Module:PrepareToSpendAsync(player: Player): boolean
	local purse = getPurse(player)
	if not purse.Own then
		return false
	end
	if not reader then
		return true
	end
	if purse.Others and os.clock() - purse.ReadAt < FRESH_SECONDS then
		return true
	end
	return Module:RefreshAsync(player)
end

local function watchAsync(player: Player)
	while player.Parent and not Module:RefreshAsync(player) do
		task.wait(RETRY_SECONDS)
	end
	for _, seconds in ARRIVAL_CHECKS do
		task.wait(seconds)
		if not player.Parent then
			return
		end
		Module:RefreshAsync(player)
	end
	while player.Parent do
		task.wait(CHECK_SECONDS)
		if player.Parent then
			Module:RefreshAsync(player)
		end
	end
end

local function onPlayerAdded(player: Player)
	show(player, getPurse(player))
	if reader then
		task.spawn(watchAsync, player)
	end
end

function Module:Init()
	local entry, where = OpnGames.find(game.GameId)
	if entry and where then
		if OpnReader.loadKey() then
			Module:SetReader(OpnReader.readAsync, entry, where :: OpnGames.Environment)
		else
			warn(
				"No OPN_READ_KEY here, so only this game's own coins count. See tools/opn/README.md."
			)
		end
	end
end

function Module:Start()
	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		onPlayerAdded(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		-- A read that is still on its way may ask for the purse once more.
		task.wait(RETRY_SECONDS)
		purses[player] = nil
	end)
end

return Module
