--!strict

const Players = game:GetService("Players")
const ReplicatedStorage = game:GetService("ReplicatedStorage")

const BoxModelBuilder = require("./BoxModelBuilder")
const BoxRules = require("./BoxRules")
const BoxScene = require("./BoxScene")

export type Hooks = {
	Owns: (player: Player, itemId: string) -> boolean,
	Grant: (player: Player, itemId: string) -> (),
	PayDuplicate: (player: Player, coins: number) -> (),
	AddBox: (player: Player) -> (),
	-- Takes the coins for a box. Returns false, and says why, when it can't.
	PayAsync: (player: Player) -> boolean,
	-- Returns false when the player has no box left.
	TakeBox: (player: Player) -> boolean,
	Save: (player: Player) -> (),
	-- Whether the player is somewhere they can open a box.
	CanOpen: (player: Player) -> boolean,
	-- Tells a player who had to go before the end what they got.
	OnCutShort: (player: Player, itemId: string) -> (),
}
type Opening = { ItemId: string, Root: BasePart }

-- On the player until their first box of the visit, which is a lucky one.
const LUCKY_ATTRIBUTE = "HasLuckyBox"
const OPENING_ATTRIBUTE = "IsOpeningBox"
const FLOOR_REACH = 14
const DIRECTIONS = 8

local Module = {}

local prizes: { BoxRules.Prize } = {}
local hooks: Hooks? = nil
local openings: { [Player]: Opening? } = {}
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
	Sells a player a box for coins. Returns whether they got it.
]]
function Module:BuyAsync(player: Player): boolean
	assert(hooks, "Configure must run before BuyAsync")
	if not hooks.PayAsync(player) then
		return false
	end
	hooks.AddBox(player)
	return true
end

-- Turns the player on the spot until the box has room in front of them.
local function findStance(character: Model, root: BasePart, humanoid: Humanoid): CFrame?
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = { character }
	params.RespectCanCollide = true
	local floor = workspace:Raycast(root.Position, Vector3.yAxis * -FLOOR_REACH, params)
	if not floor then
		return nil
	end
	local overlap = OverlapParams.new()
	overlap.FilterDescendantsInstances = { character }
	overlap.RespectCanCollide = true
	local height = humanoid.HipHeight + root.Size.Y / 2
	local flat = root.CFrame.LookVector * Vector3.new(1, 0, 1)
	local heading = if flat.Magnitude > 0.05 then flat.Unit else -Vector3.zAxis
	local start = CFrame.lookAlong(floor.Position + Vector3.yAxis * height, heading)
	local room = Vector3.one * BoxModelBuilder.Size
	for turn = 0, DIRECTIONS - 1 do
		local stance = start * CFrame.Angles(0, turn / DIRECTIONS * math.pi * 2, 0)
		local box = BoxScene.getFloorSpot(stance, height)
			* CFrame.new(0, BoxModelBuilder.Size / 2 + 0.4, 0)
		if #workspace:GetPartBoundsInBox(box, room, overlap) == 0 then
			return stance
		end
	end
	return start
end

local function finish(player: Player)
	local opening = openings[player]
	if opening then
		openings[player] = nil
		opening.Root.Anchored = false
		player:SetAttribute(OPENING_ATTRIBUTE, nil)
	end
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
	Opens one of the player's boxes on the floor in front of them, for everybody
	to see. The prize is theirs at once, so leaving early loses nothing.
]]
function Module:Open(player: Player)
	local current = hooks
	assert(current, "Configure must run before Open")
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = humanoid and humanoid.RootPart
	if openings[player] or not character or not humanoid or not root then
		return
	end
	if humanoid.Health <= 0 or not current.CanOpen(player) then
		return
	end
	local stance = findStance(character, root, humanoid)
	if not stance or not current.TakeBox(player) then
		return
	end
	local prize, duplicateCoins = getPrize(current, player)
	local opening: Opening = { ItemId = prize.Id, Root = root }
	openings[player] = opening
	player:SetAttribute(OPENING_ATTRIBUTE, true)
	root.Anchored = true
	root.CFrame = stance
	ReplicatedStorage.Remotes.MysteryBox:FireAllClients(
		player,
		prize.Id,
		duplicateCoins,
		stance,
		humanoid.HipHeight + root.Size.Y / 2
	)
	task.delay(BoxScene.Seconds, function()
		if openings[player] == opening then
			finish(player)
		end
	end)
end

--[[
	Lets a player go in the middle of an opening, such as when their game starts.
]]
function Module:CutShort(player: Player)
	local opening = openings[player]
	if opening and hooks then
		finish(player)
		hooks.OnCutShort(player, opening.ItemId)
	end
end

local function onPlayerAdded(player: Player)
	player:SetAttribute(LUCKY_ATTRIBUTE, true)
end

function Module:Init()
	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(function(player: Player)
		openings[player] = nil
	end)
	for _, player in Players:GetPlayers() do
		onPlayerAdded(player)
	end
end

return Module
