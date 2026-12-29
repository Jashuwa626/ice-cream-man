--!strict

const Players = game:GetService("Players")
const ReplicatedStorage = game:GetService("ReplicatedStorage")
const RunService = game:GetService("RunService")

const HubBuilder = require("./HubBuilder")
const HubLayout = require("./HubLayout")
const HubTypes = require("./HubTypes")

type Activity = HubTypes.Activity

const HUB_WALK_SPEED = 18
const HUB_JUMP_HEIGHT = 9
const CHECK_SECONDS = 0.15
const RESPAWN_SECONDS = 1.5

local Module = {}

local hub: Folder? = nil
local leavingHandlers: { (player: Player) -> () } = {}

local function getRoot(player: Player): BasePart?
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not character or not humanoid or humanoid.Health <= 0 then
		return nil
	end
	return character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function isInHub(player: Player): boolean
	local activity = player:GetAttribute("Activity")
	return activity == "Hub" or activity == "Queued"
end

local function updateQueue()
	for _, player in Players:GetPlayers() do
		if isInHub(player) then
			local root = getRoot(player)
			local isQueued = root ~= nil and HubLayout.isInRing(root.Position)
			player:SetAttribute("Activity", if isQueued then "Queued" else "Hub")
		end
	end
end

local function getPlayersWith(activities: { Activity }): { Player }
	local matches: { Player } = {}
	for _, player in Players:GetPlayers() do
		if table.find(activities, player:GetAttribute("Activity") :: any) then
			table.insert(matches, player)
		end
	end
	return matches
end

local function placeInRing(character: Model)
	local offset = Vector3.new(math.random(-6, 6), 4, math.random(2, 7))
	character:PivotTo(CFrame.lookAlong(HubLayout.Center + offset, -Vector3.zAxis))
end

local function onHubAction(player: Player, action: unknown)
	local activity = player:GetAttribute("Activity")
	if player:GetAttribute("IsOpeningBox") then
		return
	end
	if action == "PlayNext" and (activity == "Watching" or activity == "Round") then
		player:SetAttribute("PlaysNext", not player:GetAttribute("PlaysNext"))
	elseif action == "PlayNext" and activity == "Hub" then
		Module:EnterRing(player)
	elseif action == "GoToHub" and activity == "Watching" then
		Module:SendToHubAsync(player)
	end
end

--[[
	Gives a player a fresh character in the hub, or inside the ring when they
	asked to play the next round.
]]
function Module:SendToHubAsync(player: Player)
	local startsInRing = player:GetAttribute("PlaysNext") == true
	player:SetAttribute("PlaysNext", nil)
	player:SetAttribute("Activity", "Hub")
	-- Loading throws when the player leaves partway through.
	local isLoaded = pcall(function()
		player:LoadCharacterAsync()
	end)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not isLoaded or not character or not humanoid then
		return
	end
	humanoid.WalkSpeed = HUB_WALK_SPEED
	humanoid.UseJumpPower = false
	humanoid.JumpHeight = HUB_JUMP_HEIGHT
	character:SetAttribute("IsSettled", true)
	if startsInRing then
		placeInRing(character)
	end
	humanoid.Died:Once(function()
		task.wait(RESPAWN_SECONDS)
		if player.Parent and isInHub(player) and player.Character == character then
			Module:SendToHubAsync(player)
		end
	end)
end

--[[
	Puts a player who stands in the hub inside the ring, ready for the next game.
]]
function Module:EnterRing(player: Player)
	local character = player.Character
	if character and player:GetAttribute("Activity") == "Hub" then
		placeInRing(character)
	end
end

function Module:SetActivity(player: Player, activity: Activity)
	if isInHub(player) and activity ~= "Hub" and activity ~= "Queued" then
		for _, handler in leavingHandlers do
			handler(player)
		end
	end
	player:SetAttribute("Activity", activity)
end

--[[
	Calls a handler right before a player leaves the hub for a game, while their
	character still stands there.
]]
function Module:OnLeaving(handler: (player: Player) -> ())
	table.insert(leavingHandlers, handler)
end

function Module:GetQueued(): { Player }
	return getPlayersWith({ "Queued" })
end

function Module:GetInHub(): { Player }
	return getPlayersWith({ "Hub", "Queued" })
end

--[[
	Returns the folder that holds the hub, for displays to go in.
]]
function Module:GetFolder(): Folder
	assert(hub, "The hub builds in Init")
	return hub
end

function Module:Init()
	local folder = HubBuilder.build()
	folder.Parent = workspace
	hub = folder
	ReplicatedStorage.Remotes.HubAction.OnServerEvent:Connect(onHubAction)

	local sinceCheck = 0
	RunService.Heartbeat:Connect(function(deltaTime: number)
		sinceCheck += deltaTime
		if sinceCheck >= CHECK_SECONDS then
			sinceCheck = 0
			updateQueue()
		end
	end)
end

function Module:Start()
	local function onPlayerAdded(player: Player)
		-- Shift is the roll, and nobody needs a camera stuck behind them.
		player.DevEnableMouseLock = false
		if player:GetAttribute("Activity") == nil then
			Module:SendToHubAsync(player)
		end
	end
	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end
end

return Module
