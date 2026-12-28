--!strict

const GuiService = game:GetService("GuiService")
const Players = game:GetService("Players")
const ReplicatedStorage = game:GetService("ReplicatedStorage")
const RunService = game:GetService("RunService")

const AnnouncerClientService = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/AnnouncerSystem/SystemPackage/AnnouncerClientService"
)
const CountdownClientService = require("../SystemPackage/CountdownClientService")
const SettingsClientService = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/SettingsSystem/SystemPackage/SettingsClientService"
)

const NUMBERS = { "One!", "Two!", "Three!" }
const GO_LINE = "Go! Go! Go!"
const READY_LINE = "Runners, get ready!"
const TRUCK_LINE = "Look out! The truck is awake!"
-- Before the cutscene ends, so it is over by the first number.
const READY_SECONDS = 2.4
const NUMBER_SECONDS = 0.95
const GO_SECONDS = 1.1

local Module = {}

local lastPhase: unknown = nil
local lastSecond = -1
local hasSaidReady = false

local function show(text: string, seconds: number)
	local isPlain = GuiService.ReducedMotionEnabled or SettingsClientService:Get().HasCalmCamera
	task.spawn(function()
		CountdownClientService:ShowAsync(text, seconds, isPlain)
	end)
end

local function onPhaseChanged(phase: unknown)
	if phase == "HeadStart" and lastPhase == "GetReady" then
		show("GO!", GO_SECONDS)
		AnnouncerClientService:BeepGo()
		AnnouncerClientService:Say(GO_LINE)
	elseif phase == "Live" and lastPhase == "HeadStart" then
		AnnouncerClientService:BeepGo()
		AnnouncerClientService:Say(TRUCK_LINE)
	end
end

local function update()
	local state = ReplicatedStorage.RoundState
	local phase = state:GetAttribute("Phase")
	local isPlaying = Players.LocalPlayer:GetAttribute("Activity") == "Round"
	if phase ~= lastPhase then
		if isPlaying then
			onPhaseChanged(phase)
		end
		lastPhase = phase
		lastSecond = -1
		hasSaidReady = false
	end
	local endsAt = state:GetAttribute("EndsAt")
	if not isPlaying or typeof(endsAt) ~= "number" then
		return
	end
	local left = endsAt - workspace:GetServerTimeNow()
	if phase == "Intro" and left <= READY_SECONDS and not hasSaidReady then
		hasSaidReady = true
		AnnouncerClientService:Say(READY_LINE)
	elseif phase == "GetReady" then
		local second = math.ceil(left)
		local line = NUMBERS[second]
		if line and second ~= lastSecond then
			lastSecond = second
			show(tostring(second), NUMBER_SECONDS)
			AnnouncerClientService:Beep()
			AnnouncerClientService:Say(line)
		end
	end
end

function Module:Start()
	AnnouncerClientService:Prepare({
		NUMBERS[3],
		NUMBERS[2],
		NUMBERS[1],
		GO_LINE,
		READY_LINE,
		TRUCK_LINE,
	})
	RunService.Heartbeat:Connect(update)
end

return Module
