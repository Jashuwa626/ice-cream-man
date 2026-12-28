--!strict

const ReplicatedStorage = game:GetService("ReplicatedStorage")

const RunnerServerService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/RunnerSystem/SystemPackage/RunnerServerService"
)
const SkillServerService = require("../SystemPackage/SkillServerService")
const VehicleServerService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/VehicleSystem/SystemPackage/VehicleServerService"
)

type Runner = RunnerServerService.Runner
type Ultimate = {
	Id: string,
	-- Returns the seconds until the next one.
	Use: (runner: Runner, amount: number) -> number,
}
type Victim = { Root: BasePart, Shove: (velocity: Vector3) -> () }

const PUSH_RANGE = 8
const PUSH_WIDTH = 0.5 -- cosine of the widest angle off to the side
const PUSH_SPEED = 20
const PUSH_LIFT = 13
const PUSH_COOLDOWN = 8
const MISS_COOLDOWN = 1
const BURST_COOLDOWN = 14
const XRAY_COOLDOWN = 20
-- Nobody can be shoved over and over, whoever does it.
const SAFE_SECONDS = 4

const FLAT = Vector3.new(1, 0, 1)

local Module = {}

local readyAt: { [Runner]: number? } = setmetatable({}, { __mode = "k" }) :: any
local pushedAt: { [BasePart]: number? } = {}

local function getVictims(pusher: Runner, seconds: number): { Victim }
	local victims: { Victim } = {}
	for _, runner in RunnerServerService:GetAlive() do
		if runner ~= pusher then
			table.insert(victims, {
				Root = runner.Root,
				Shove = function(velocity)
					RunnerServerService:Launch(runner, velocity, seconds)
				end,
			})
		end
	end
	local driver = VehicleServerService:GetDriverPlayer()
	local driverRoot = VehicleServerService:GetWalkingRoot()
	if driver and driverRoot then
		table.insert(victims, {
			Root = driverRoot,
			Shove = function(velocity)
				ReplicatedStorage.Remotes.RunnerLaunch:FireClient(driver, velocity, seconds)
			end,
		})
	end
	return victims
end

local function findVictim(runner: Runner, seconds: number): (Victim?, Vector3)
	local facing = (runner.Root.CFrame.LookVector * FLAT).Unit
	local nearest = PUSH_RANGE
	local found: Victim? = nil
	local direction = facing
	for _, victim in getVictims(runner, seconds) do
		local offset = victim.Root.Position - runner.Root.Position
		local flat = offset * FLAT
		local isSafe = os.clock() - (pushedAt[victim.Root] or -math.huge) < SAFE_SECONDS
		if isSafe or offset.Magnitude > nearest or flat.Magnitude < 0.1 then
			continue
		end
		if flat.Unit:Dot(facing) > PUSH_WIDTH then
			nearest = offset.Magnitude
			found = victim
			direction = flat.Unit
		end
	end
	return found, direction
end

local function push(runner: Runner, seconds: number): number
	local victim, direction = findVictim(runner, seconds)
	RunnerServerService:PlaySwing(runner)
	if not victim then
		return MISS_COOLDOWN
	end
	pushedAt[victim.Root] = os.clock()
	victim.Shove(direction * PUSH_SPEED + Vector3.yAxis * PUSH_LIFT)
	ReplicatedStorage.Remotes.Effect:FireAllClients("Push", victim.Root.Position)
	return PUSH_COOLDOWN
end

const ULTIMATES: { Ultimate } = {
	{ Id = "BigPush", Use = push },
	{
		Id = "SpeedBurst",
		Use = function(runner, seconds)
			RunnerServerService:Boost(runner, seconds)
			ReplicatedStorage.Remotes.Effect:FireAllClients("SpeedBurst", runner.Root.Position)
			return BURST_COOLDOWN
		end,
	},
	{
		Id = "XrayScan",
		Use = function(runner, seconds)
			runner.Character:SetAttribute("XrayUntil", workspace:GetServerTimeNow() + seconds)
			return XRAY_COOLDOWN
		end,
	},
}

local function useUltimate(runner: Runner)
	local now = workspace:GetServerTimeNow()
	if
		now < (readyAt[runner] or 0)
		or runner.Root.Anchored
		or runner.Humanoid.PlatformStand
		or ReplicatedStorage.RoundState:GetAttribute("Phase") ~= "Live"
	then
		return
	end
	for _, ultimate in ULTIMATES do
		local amount = SkillServerService:GetAmount(runner.Player or runner.Character, ultimate.Id)
		if amount > 0 then
			local ready = now + ultimate.Use(runner, amount)
			readyAt[runner] = ready
			runner.Character:SetAttribute("UltimateReadyAt", ready)
			return
		end
	end
end

function Module:Init()
	RunnerServerService:OnAdded(function(runner)
		local owner = runner.Player or runner.Character
		RunnerServerService:SetTraining(runner, {
			Speed = 1 + SkillServerService:GetAmount(owner, "QuickFeet") / 100,
			Jump = 1 + SkillServerService:GetAmount(owner, "HighJump") / 100,
			Stun = 1 - SkillServerService:GetAmount(owner, "QuickRecovery") / 100,
		})
	end)
	RunnerServerService:RegisterAction("Ultimate", useUltimate)
	ReplicatedStorage.RoundState:GetAttributeChangedSignal("Outcome"):Connect(function()
		table.clear(pushedAt)
	end)
end

return Module
