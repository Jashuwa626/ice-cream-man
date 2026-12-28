--!strict

const Players = game:GetService("Players")

const AnnouncerClientService = require("../SystemPackage/AnnouncerClientService")

const WELCOME_LINE = "Welcome to Ice Cream Man!"
-- Lets a player's saved settings arrive, since they may have the voice off.
const PAUSE_SECONDS = 1.5
-- A greeting that comes later than this would sound like a mistake.
const LATEST_SECONDS = 20

local Module = {}

local function greetAsync()
	if not game:IsLoaded() then
		game.Loaded:Wait()
	end
	local player = Players.LocalPlayer
	if not player.Character then
		player.CharacterAdded:Wait()
	end
	task.wait(PAUSE_SECONDS)
	AnnouncerClientService:SayWhenLoadedAsync(WELCOME_LINE, LATEST_SECONDS)
end

function Module:Start()
	AnnouncerClientService:PrepareFirst(WELCOME_LINE)
	task.spawn(greetAsync)
end

return Module
