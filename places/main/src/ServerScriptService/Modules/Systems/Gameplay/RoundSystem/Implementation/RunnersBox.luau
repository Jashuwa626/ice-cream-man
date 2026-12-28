--!strict

const ReplicatedStorage = game:GetService("ReplicatedStorage")

const HillLayout = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/HillSystem/SystemPackage/HillLayout"
)
const HillServerService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/HillSystem/SystemPackage/HillServerService"
)
const RunnerServerService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/RunnerSystem/SystemPackage/RunnerServerService"
)

type Runner = RunnerServerService.Runner

-- The truck sleeps for the first part of this and needs about 5 seconds to come
-- down, so nobody is thrown out right in front of it.
const STAY_SECONDS = 9
const PUSH_SECONDS = 1.2 -- between two pushes
const MOST_PUSHES = 2
const PUSH = Vector3.new(0, 30, -46)
const PUSH_STUN_SECONDS = 0.4
const SAFE_SECONDS = 1.5
const FRONT_GAP = 6

local Module = {}

local closesAt = 0
local isOpen = false
local pushCount = 0
local lastPushAt = 0

local function getInside(): { Runner }
	local inside: { Runner } = {}
	for _, runner in RunnerServerService:GetAlive() do
		if HillLayout.isInBox(runner.Root.Position) then
			table.insert(inside, runner)
		end
	end
	return inside
end

-- Hands out a row of spots, in the box while it is open and in front of it after.
function Module.getSpot(index: number): CFrame
	local column = (index - 1) % 5 * 7 - 14
	local row = if isOpen
		then (index - 1) // 5 * -5 + 4
		else -HillLayout.SafePadSize.Z / 2 - FRONT_GAP
	return CFrame.lookAlong(HillLayout.BasePosition + Vector3.new(column, 4, row), -Vector3.zAxis)
end

-- Holds everybody inside until the match starts.
function Module.lock()
	isOpen = true
	ReplicatedStorage.RoundState:SetAttribute("BoxClosesAt", nil)
	HillServerService:SetBoxClosed(true)
end

function Module.isOpen(): boolean
	return isOpen
end

function Module.open()
	closesAt = os.clock() + STAY_SECONDS
	pushCount = 0
	lastPushAt = 0
	ReplicatedStorage.RoundState:SetAttribute(
		"BoxClosesAt",
		workspace:GetServerTimeNow() + STAY_SECONDS
	)
	HillServerService:SetBoxClosed(false)
end

--[[
	Throws out whoever stays too long, and shuts the box for the rest of the match
	once it is empty.
]]
function Module.update()
	if not isOpen then
		return
	end
	local inside = getInside()
	if #inside == 0 then
		isOpen = false
		ReplicatedStorage.RoundState:SetAttribute("BoxClosesAt", nil)
		HillServerService:SetBoxClosed(true)
		return
	end
	local now = os.clock()
	if now < closesAt or now - lastPushAt < PUSH_SECONDS then
		return
	end
	lastPushAt = now
	pushCount += 1
	for index, runner in inside do
		RunnerServerService:Shield(runner, SAFE_SECONDS)
		if pushCount <= MOST_PUSHES then
			ReplicatedStorage.Remotes.Effect:FireAllClients("BoxPush", runner.Root.Position)
			RunnerServerService:Launch(runner, PUSH, PUSH_STUN_SECONDS)
		else
			local front = HillLayout.SafePadSize.Z / 2 + FRONT_GAP
			runner.Character:PivotTo(
				CFrame.lookAlong(
					HillLayout.BasePosition + Vector3.new((index - 1) % 5 * 7 - 14, 4, -front),
					-Vector3.zAxis
				)
			)
		end
	end
end

return Module
