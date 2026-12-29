--!strict

const DataStoreService = game:GetService("DataStoreService")
const Players = game:GetService("Players")
const ReplicatedStorage = game:GetService("ReplicatedStorage")

const SettingsRules = require("./SettingsRules")

const STORE_NAME = "Settings"

local Module = {}

-- Only what players changed this visit, so a failed load never saves defaults.
local changed: { [Player]: SettingsRules.Settings? } = {}

local function getStore(): DataStore
	return DataStoreService:GetDataStore(STORE_NAME)
end

local function loadAsync(player: Player)
	-- A place that is not published has nowhere to save to.
	if game.GameId == 0 then
		return
	end
	-- Reading throws when Roblox's data service is busy or down.
	local hasRead, saved = pcall(function()
		return getStore():GetAsync(tostring(player.UserId))
	end)
	if hasRead and saved and not changed[player] then
		local settings = SettingsRules.read(saved)
		player:SetAttribute("TruckSong", settings.TruckSong)
		ReplicatedStorage.Remotes.Settings:FireClient(player, settings)
	end
end

local function saveAsync(player: Player)
	local settings = changed[player]
	changed[player] = nil
	if settings and game.GameId ~= 0 then
		-- Writing throws when Roblox's data service is busy or down.
		pcall(function()
			getStore():SetAsync(tostring(player.UserId), settings)
		end)
	end
end

function Module:Init()
	ReplicatedStorage.Remotes.Settings.OnServerEvent:Connect(
		function(player: Player, settings: unknown)
			local read = SettingsRules.read(settings)
			changed[player] = read
			player:SetAttribute("TruckSong", read.TruckSong)
		end
	)
	Players.PlayerRemoving:Connect(saveAsync)
	Players.PlayerAdded:Connect(loadAsync)
	for _, player in Players:GetPlayers() do
		task.spawn(loadAsync, player)
	end
	game:BindToClose(function()
		local waiting = 0
		for player in changed do
			waiting += 1
			task.spawn(function()
				saveAsync(player)
				waiting -= 1
			end)
		end
		while waiting > 0 do
			task.wait()
		end
	end)
end

return Module
