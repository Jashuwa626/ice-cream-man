--!strict

const DataStoreService = game:GetService("DataStoreService")
const HttpService = game:GetService("HttpService")
const Players = game:GetService("Players")
const ReplicatedStorage = game:GetService("ReplicatedStorage")
const RunService = game:GetService("RunService")
const UserService = game:GetService("UserService")

const LeaderboardTypes = require("./LeaderboardTypes")
const rankEntries = require("./rankEntries")

type Entry = LeaderboardTypes.Entry
type Stat = LeaderboardTypes.Stat
type Score = {
	Saved: number,
	Unsaved: number,
	IsLoaded: boolean,
}
type Scores = { [string]: Score }

const SAVE_SECONDS = 90
const REFRESH_SECONDS = 90
const RETRY_SECONDS = 8

local Module = {}

local scores: { [Player]: Scores? } = {}
local savedTop: { [string]: { Entry } } = {}
local pendingSaves = 0

local function getStore(stat: string): OrderedDataStore
	return DataStoreService:GetOrderedDataStore("Leaderboard_" .. stat)
end

local function publish(stat: string)
	local live: { Entry } = {}
	for player, playerScores in scores do
		local score = (playerScores :: Scores)[stat]
		local total = score.Saved + score.Unsaved
		player:SetAttribute(stat, total)
		table.insert(live, { UserId = player.UserId, Name = player.DisplayName, Score = total })
	end
	local ranked = rankEntries(savedTop[stat] or {}, live, LeaderboardTypes.Size)
	ReplicatedStorage.Leaderboards:SetAttribute(stat, HttpService:JSONEncode(ranked))
end

local function loadAsync(player: Player, stat: string, score: Score)
	while player.Parent and not score.IsLoaded do
		-- Reading throws when Roblox's data service is busy or down.
		local hasRead, saved = pcall(function(): any
			return getStore(stat):GetAsync(tostring(player.UserId))
		end)
		if hasRead then
			score.Saved += if typeof(saved) == "number" then saved else 0
			score.IsLoaded = true
			publish(stat)
			return
		end
		task.wait(RETRY_SECONDS)
	end
end

-- Adds only what is new, so a slow load or a second server can't undo a win.
local function saveAsync(player: Player, stat: string, score: Score)
	local change = score.Unsaved
	if RunService:IsStudio() or change == 0 then
		return
	end
	score.Unsaved = 0
	score.Saved += change
	pendingSaves += 1
	-- Writing throws when Roblox's data service is busy or down.
	local hasSaved = pcall(function()
		getStore(stat):IncrementAsync(tostring(player.UserId), change)
	end)
	pendingSaves -= 1
	if not hasSaved then
		score.Unsaved += change
		score.Saved -= change
	end
end

local function saveAll(player: Player, playerScores: Scores)
	for stat, score in playerScores do
		task.spawn(saveAsync, player, stat, score)
	end
end

local function getNamesAsync(userIds: { number }): { [number]: string? }
	local names: { [number]: string? } = {}
	if #userIds == 0 then
		return names
	end
	-- The lookup throws when Roblox's user service is down.
	local hasInfo, infos = pcall(function()
		return UserService:GetUserInfosByUserIdsAsync(userIds)
	end)
	if hasInfo then
		for _, info in infos do
			names[info.Id] = info.DisplayName
		end
	end
	return names
end

local function refreshAsync(stat: string)
	-- Reading throws when Roblox's data service is busy or down, and the last
	-- board stays up until the next try.
	local hasRead, page = pcall(function()
		return getStore(stat):GetSortedAsync(false, LeaderboardTypes.Size):GetCurrentPage()
	end)
	if not hasRead then
		return
	end
	local userIds: { number } = {}
	for _, row in page do
		table.insert(userIds, tonumber(row.key) or 0)
	end
	local names = getNamesAsync(userIds)
	local top: { Entry } = {}
	for index, row in page do
		local userId = userIds[index]
		table.insert(top, {
			UserId = userId,
			Name = names[userId] or "Player",
			Score = row.value :: number,
		})
	end
	savedTop[stat] = top
	publish(stat)
end

local function onPlayerAdded(player: Player)
	if scores[player] then
		return
	end
	local isStudio = RunService:IsStudio()
	local playerScores: Scores = {}
	for _, stat in LeaderboardTypes.Stats do
		playerScores[stat] = { Saved = 0, Unsaved = 0, IsLoaded = isStudio }
	end
	scores[player] = playerScores
	for stat, score in playerScores do
		publish(stat)
		if not isStudio then
			task.spawn(loadAsync, player, stat, score)
		end
	end
end

local function onPlayerRemoving(player: Player)
	local playerScores = scores[player]
	scores[player] = nil
	if playerScores then
		saveAll(player, playerScores)
	end
end

--[[
	Adds one to a player's score and to the board everyone sees.
]]
function Module:AddOne(player: Player, stat: Stat)
	local playerScores = scores[player]
	if playerScores then
		playerScores[stat].Unsaved += 1
		publish(stat)
	end
end

function Module:Init()
	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(onPlayerRemoving)
	for _, player in Players:GetPlayers() do
		onPlayerAdded(player)
	end
	-- Studio saves nothing, so its boards show this session only.
	if RunService:IsStudio() then
		return
	end
	task.spawn(function()
		while true do
			for _, stat in LeaderboardTypes.Stats do
				refreshAsync(stat)
			end
			task.wait(REFRESH_SECONDS)
		end
	end)
	task.spawn(function()
		while true do
			task.wait(SAVE_SECONDS)
			for player, playerScores in scores do
				saveAll(player, playerScores :: Scores)
			end
		end
	end)
	game:BindToClose(function()
		for player, playerScores in scores do
			saveAll(player, playerScores :: Scores)
		end
		while pendingSaves > 0 do
			task.wait()
		end
	end)
end

return Module
