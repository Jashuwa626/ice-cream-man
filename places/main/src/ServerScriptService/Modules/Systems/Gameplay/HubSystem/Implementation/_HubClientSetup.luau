--!strict

const Players = game:GetService("Players")
const ReplicatedStorage = game:GetService("ReplicatedStorage")
const RunService = game:GetService("RunService")

const HubClientService = require("../SystemPackage/HubClientService")

local Module = {}

local function countQueued(): number
	local count = 0
	for _, player in Players:GetPlayers() do
		if player:GetAttribute("Activity") == "Queued" then
			count += 1
		end
	end
	return count
end

local function getSecondsLeft(): number
	local endsAt = ReplicatedStorage.RoundState:GetAttribute("EndsAt")
	if typeof(endsAt) ~= "number" then
		return 0
	end
	return math.max(math.ceil(endsAt - workspace:GetServerTimeNow()), 0)
end

local function update()
	local state = ReplicatedStorage.RoundState
	local phase = state:GetAttribute("Phase")
	local seconds = getSecondsLeft()
	local mapName = state:GetAttribute("MapName") or ""

	if phase == "Countdown" then
		if countQueued() <= 1 then
			HubClientService:SetRing("Alone", `Need more players! {seconds}`, `Next up: {mapName}`)
		else
			HubClientService:SetRing("Ready", `Starting in {seconds}`, `Next up: {mapName}`)
		end
	elseif phase == "Intro" or phase == "GetReady" then
		HubClientService:SetRing("Ready", "Starting now!", "Stay in the ring to join")
	elseif phase == "HeadStart" or phase == "Live" then
		if state:GetAttribute("CanJoinLate") then
			HubClientService:SetRing("Ready", "Jump in now!", `Playing: {mapName}`)
		else
			HubClientService:SetRing(
				"Idle",
				string.format("Next game in %d:%02d", seconds // 60, seconds % 60),
				"Wait here to be first in"
			)
		end
	elseif phase == "Results" then
		HubClientService:SetRing("Idle", "Next game soon!", "Step in to play")
	else
		HubClientService:SetRing("Idle", "Step in to play!", `Next up: {mapName}`)
	end
end

function Module:Start()
	RunService.Heartbeat:Connect(update)
end

return Module
