--!strict

const ReplicatedStorage = game:GetService("ReplicatedStorage")
const RunService = game:GetService("RunService")

const HillLayout = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/HillSystem/SystemPackage/HillLayout"
)
const RunnerServerService = require("../SystemPackage/RunnerServerService")
const SkillServerService = require(
	"@game/ServerScriptService/Modules/Systems/Progression/SkillSystem/SystemPackage/SkillServerService"
)

type Runner = RunnerServerService.Runner

const HEAL_AMOUNT = 100
-- Camping pays, but slowly enough to be a poor use of the clock.
const REST_SECONDS = 30
const CHECK_SECONDS = 0.15

local Module = {}

-- When each haven can heal each runner again, in workspace server time.
local readyAt: { [Runner]: { [number]: number? }? } = {}

local function check(runner: Runner)
	local haven = HillLayout.findHaven(runner.Root.Position)
	if not haven or not RunnerServerService:IsHurt(runner) then
		runner.Character:SetAttribute("NextHealAt", nil)
		return
	end
	local times: { [number]: number? } = readyAt[runner] or {}
	readyAt[runner] = times
	local now = workspace:GetServerTimeNow()
	local ready = times[haven] or 0
	if now < ready then
		runner.Character:SetAttribute("NextHealAt", ready)
		return
	end
	local sooner = SkillServerService:GetAmount(runner.Player or runner.Character, "SecondWind")
	times[haven] = now + REST_SECONDS - sooner
	RunnerServerService:Heal(runner, HEAL_AMOUNT)
	ReplicatedStorage.Remotes.Effect:FireAllClients("Heal", runner.Root.Position)
end

function Module:Init()
	RunnerServerService:OnAdded(function(runner)
		readyAt[runner] = {}
	end)
	local sinceCheck = 0
	RunService.Heartbeat:Connect(function(deltaTime: number)
		sinceCheck += deltaTime
		if sinceCheck < CHECK_SECONDS then
			return
		end
		sinceCheck = 0
		for runner in readyAt do
			if runner.IsAlive then
				check(runner)
			else
				readyAt[runner] = nil
			end
		end
	end)
end

return Module
