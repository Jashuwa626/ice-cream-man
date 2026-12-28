--!strict

const ReplicatedStorage = game:GetService("ReplicatedStorage")

const BananaServerService = require("../SystemPackage/BananaServerService")
const RunnerServerService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/RunnerSystem/SystemPackage/RunnerServerService"
)
const SkillServerService = require(
	"@game/ServerScriptService/Modules/Systems/Progression/SkillSystem/SystemPackage/SkillServerService"
)
const ThrowArc = require("../SystemPackage/ThrowArc")
const VehicleServerService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/VehicleSystem/SystemPackage/VehicleServerService"
)

type Runner = RunnerServerService.Runner

const BANANAS_EACH = 3
const BOT_TOSS_DISTANCE = 13
const TOSS_COOLDOWN = 0.7
const FARTHEST_TARGET = 5000

local Module = {}

-- The skill's id is from when it gave more bananas, and saves still use it.
local function getReach(runner: Runner): number
	const owner = runner.Player or runner.Character
	return 1 + SkillServerService:GetAmount(owner, "BananaBag") / 100
end

local function throw(runner: Runner, target: Vector3)
	local hill = workspace:FindFirstChild("Hill")
	if
		not hill
		or runner.Bananas <= 0
		or runner.Root.Anchored
		or os.clock() - runner.LastAttackAt < TOSS_COOLDOWN
	then
		return
	end
	local origin = runner.Root.Position + Vector3.yAxis * 2
	local reach = getReach(runner)
	local arc = ThrowArc.trace(origin, target, hill, reach)
	local landing = arc.Landing
	if not landing then
		return
	end
	runner.LastAttackAt = os.clock()
	RunnerServerService:SetBananas(runner, runner.Bananas - 1)
	RunnerServerService:PlaySwing(runner)
	ReplicatedStorage.Remotes.BananaThrow:FireAllClients(origin, target, reach)
	task.delay(arc.Seconds, function()
		-- The round can end while a peel is in the air.
		if hill:IsDescendantOf(workspace) and runner.Character.Parent then
			BananaServerService:Drop(landing)
			ReplicatedStorage.Remotes.Effect:FireAllClients("BananaToss", landing.Position)
		end
	end)
end

local function findRunner(player: Player): Runner?
	for _, runner in RunnerServerService:GetAlive() do
		if runner.Player == player then
			return runner
		end
	end
	return nil
end

function Module:Init()
	BananaServerService:SetTruck(function()
		return if VehicleServerService:IsLive() then VehicleServerService:GetChassis() else nil
	end)
	BananaServerService:OnSlipped(function(position)
		local hasSlipped = VehicleServerService:SpinOut()
		if hasSlipped then
			ReplicatedStorage.Remotes.Effect:FireAllClients("Slip", position)
		end
		return hasSlipped
	end)
	RunnerServerService:OnAdded(function(runner)
		RunnerServerService:SetBananas(runner, BANANAS_EACH)
	end)
	-- Bots pick only a direction.
	RunnerServerService:RegisterAction("Banana", function(runner, direction)
		throw(runner, runner.Root.Position + direction * BOT_TOSS_DISTANCE)
	end)
	ReplicatedStorage.Remotes.BananaThrow.OnServerEvent:Connect(
		function(player: Player, target: unknown)
			-- A NaN target fails this check too.
			if typeof(target) ~= "Vector3" or not (target.Magnitude < FARTHEST_TARGET) then
				return
			end
			local runner = findRunner(player)
			if runner then
				throw(runner, target)
			end
		end
	)
end

return Module
