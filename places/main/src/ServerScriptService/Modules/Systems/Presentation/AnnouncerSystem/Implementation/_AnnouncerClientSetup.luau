--!strict

const Players = game:GetService("Players")
const ReplicatedStorage = game:GetService("ReplicatedStorage")
const RunService = game:GetService("RunService")

const AnnouncerClientService = require("../SystemPackage/AnnouncerClientService")

-- The last seconds only boop: the numbers are spoken right before a match.
const LINES: { [number]: string? } = {
	[30] = "Match starting in thirty seconds!",
	[10] = "Ten seconds! Here we go!",
}
const TOP_LINE = "The runners broke into the castle!"
-- Why everybody is here, said as the intro flies up to the castle.
const RUNNER_MISSION = "Break into the castle, and steal the Golden Scoop!"
const DRIVER_MISSION = "Guard the castle! Nobody takes the Golden Scoop!"
const MISSION_DELAY = 4.6
const FIRST_BEEP = 5

local Module = {}

local lastPhase: unknown = nil
local lastSecond = -1

local function sayMission()
	if ReplicatedStorage.RoundState:GetAttribute("Phase") == "Intro" then
		local isDriver = Players.LocalPlayer:GetAttribute("Side") == "Driver"
		AnnouncerClientService:Say(if isDriver then DRIVER_MISSION else RUNNER_MISSION)
	end
end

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
		if hasStarted and Players.LocalPlayer:GetAttribute("Activity") == "Round" then
			AnnouncerClientService:BeepGo()
			task.delay(MISSION_DELAY, sayMission)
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
		LINES[30] :: string,
		TOP_LINE,
		RUNNER_MISSION,
		DRIVER_MISSION,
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
