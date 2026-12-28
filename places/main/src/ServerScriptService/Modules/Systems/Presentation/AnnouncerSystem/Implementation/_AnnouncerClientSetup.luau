--!strict

const Players = game:GetService("Players")
const ReplicatedStorage = game:GetService("ReplicatedStorage")
const RunService = game:GetService("RunService")

const AnnouncerClientService = require("../SystemPackage/AnnouncerClientService")

const LINES: { [number]: string? } = {
	[30] = "Match starting in thirty seconds!",
	[10] = "Ten seconds! Here we go!",
	[5] = "Five",
	[4] = "Four",
	[3] = "Three",
	[2] = "Two",
	[1] = "One",
}
const TOP_LINE = "Somebody made it to the top!"
const FIRST_BEEP = 5

local Module = {}

local lastPhase: unknown = nil
local lastSecond = -1

local function onSecond(second: number)
	local line = LINES[second]
	if line then
		AnnouncerClientService:Say(line)
	end
	if second >= 1 and second <= FIRST_BEEP then
		AnnouncerClientService:Beep()
	end
end

local function update()
	local state = ReplicatedStorage.RoundState
	local phase = state:GetAttribute("Phase")
	if phase ~= lastPhase then
		local hasStarted = lastPhase == "Countdown" and phase == "Intro"
			or lastPhase == "HeadStart" and phase == "Live"
		if hasStarted and Players.LocalPlayer:GetAttribute("Activity") == "Round" then
			AnnouncerClientService:BeepGo()
		end
		lastPhase = phase
		lastSecond = -1
	end
	local endsAt = state:GetAttribute("EndsAt")
	if typeof(endsAt) ~= "number" or phase ~= "Countdown" then
		return
	end
	local second = math.ceil(endsAt - workspace:GetServerTimeNow())
	if second ~= lastSecond then
		lastSecond = second
		onSecond(second)
	end
end

function Module:Start()
	AnnouncerClientService:Prepare({
		LINES[10] :: string,
		LINES[3] :: string,
		LINES[2] :: string,
		LINES[1] :: string,
		LINES[5] :: string,
		LINES[4] :: string,
		LINES[30] :: string,
		TOP_LINE,
	})
	local state = ReplicatedStorage.RoundState
	state:GetAttributeChangedSignal("HuntLeader"):Connect(function()
		local activity = Players.LocalPlayer:GetAttribute("Activity")
		if state:GetAttribute("HuntLeader") and (activity == "Round" or activity == "Watching") then
			AnnouncerClientService:BeepGo()
			AnnouncerClientService:Say(TOP_LINE)
		end
	end)
	RunService.Heartbeat:Connect(update)
end

return Module
