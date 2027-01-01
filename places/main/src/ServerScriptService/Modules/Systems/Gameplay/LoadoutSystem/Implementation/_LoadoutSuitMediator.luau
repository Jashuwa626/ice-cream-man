--!strict

const Players = game:GetService("Players")
const ReplicatedStorage = game:GetService("ReplicatedStorage")

const LoadoutCatalog = require("../SystemPackage/LoadoutCatalog")
const RunnerServerService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/RunnerSystem/SystemPackage/RunnerServerService"
)
const SuitBuilder = require("../SystemPackage/SuitBuilder")

type Runner = RunnerServerService.Runner
type Worn = { Character: Model, TakeOff: () -> () }

const BODY_SECONDS = 10 -- how long a new character gets to load its body
const BOUNCE_ALONG = 22
const BOUNCE_ASIDE = 34
const BOUNCE_LIFT = 62
const BOUNCE_SECONDS = 1.1
-- Long enough to land and get up before the truck can hit again.
const SAFE_SECONDS = 2.5

local Module = {}

local wornBy: { [Player]: Worn? } = {}
local lastActivity: { [Player]: unknown } = {}
-- Suits that took a hit and are about to go.
local poppingBy: { [Player]: (() -> ())? } = {}

-- A driver sits in a truck too small for the suit, so only runners keep it on.
local function canWear(player: Player, character: Model): boolean
	local activity = player:GetAttribute("Activity")
	return activity == "Hub" or activity == "Queued" or character:GetAttribute("IsRunner") == true
end

local function finishPop(player: Player)
	local pop = poppingBy[player]
	poppingBy[player] = nil
	if pop then
		pop()
	end
end

local function takeOff(player: Player)
	finishPop(player)
	local worn = wornBy[player]
	wornBy[player] = nil
	if worn then
		worn.TakeOff()
	end
end

local function refresh(player: Player)
	local character = player.Character
	local suit = LoadoutCatalog.find(player:GetAttribute("SuitId"))
	if suit then
		-- Two suits on one body would each hide it, and the last would leave it so.
		finishPop(player)
	end
	local isWanted = suit ~= nil and character ~= nil and canWear(player, character)
	local worn = wornBy[player]
	if not worn and not isWanted then
		return
	end
	if worn and isWanted and worn.Character == character then
		return
	end
	takeOff(player)
	if isWanted and character then
		local undo = SuitBuilder.wear(character)
		if undo then
			wornBy[player] = { Character = character, TakeOff = undo }
			local model = character:FindFirstChild("SumoSuit")
			if model and player:GetAttribute("Activity") == "Hub" then
				model:SetAttribute("PutOnAt", workspace:GetServerTimeNow())
			end
		end
	end
end

-- The suit takes the hit that would have ended a runner's game, then it is gone
-- until its owner puts on another in the hub.
local function rescue(runner: Runner, direction: Vector3): boolean
	local player = runner.Player
	local worn = player and wornBy[player]
	if not player or not worn or worn.Character ~= runner.Character then
		return false
	end
	local root = runner.Root
	wornBy[player] = nil
	player:SetAttribute("SuitId", nil)
	local function pop()
		worn.TakeOff()
		ReplicatedStorage.Remotes.Effect:FireAllClients("SuitPop", root.Position)
	end
	poppingBy[player] = pop
	local model = worn.Character:FindFirstChild("SumoSuit")
	if model then
		model:SetAttribute("IsPopping", true)
	end
	task.delay(SuitBuilder.PopSeconds, function()
		if poppingBy[player] == pop then
			finishPop(player)
		end
	end)
	local position = root.Position
	RunnerServerService:Protect(runner, SAFE_SECONDS)
	runner.LastHitAt = os.clock() + SAFE_SECONDS
	-- Off to the roomier side, since the truck keeps going straight ahead.
	local aside = Vector3.xAxis * (if position.X > 0 then -1 else 1)
	RunnerServerService:Launch(
		runner,
		direction * BOUNCE_ALONG + aside * BOUNCE_ASIDE + Vector3.yAxis * BOUNCE_LIFT,
		BOUNCE_SECONDS
	)
	ReplicatedStorage.Remotes.Effect:FireAllClients("SuitHit", position)
	return true
end

local function onPlayerAdded(player: Player)
	local function onCharacterAdded(character: Model)
		character:WaitForChild("UpperTorso", BODY_SECONDS)
		character:WaitForChild("RightLowerLeg", BODY_SECONDS)
		character:GetAttributeChangedSignal("IsRunner"):Connect(function()
			refresh(player)
		end)
		refresh(player)
	end
	player:GetAttributeChangedSignal("SuitId"):Connect(function()
		refresh(player)
	end)
	player:GetAttributeChangedSignal("Activity"):Connect(function()
		local before = lastActivity[player]
		local activity = player:GetAttribute("Activity")
		lastActivity[player] = activity
		if activity == "Hub" and (before == "Round" or before == "Watching") then
			-- Every game needs the suit put on again.
			player:SetAttribute("SuitId", nil)
		end
		refresh(player)
	end)
	player.CharacterAdded:Connect(onCharacterAdded)
	if player.Character then
		task.spawn(onCharacterAdded, player.Character)
	end
end

function Module:Init()
	RunnerServerService:SetRescue(rescue)
	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(function(player: Player)
		wornBy[player] = nil
		poppingBy[player] = nil
		lastActivity[player] = nil
	end)
	for _, player in Players:GetPlayers() do
		onPlayerAdded(player)
	end
end

return Module
