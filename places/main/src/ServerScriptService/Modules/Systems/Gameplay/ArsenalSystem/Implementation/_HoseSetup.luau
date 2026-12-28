--!strict

const ReplicatedStorage = game:GetService("ReplicatedStorage")
const RunService = game:GetService("RunService")

const HillLayout = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/HillSystem/SystemPackage/HillLayout"
)
const HoseRules = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/VehicleSystem/SystemPackage/HoseRules"
)
const RocketServerService = require("../SystemPackage/RocketServerService")
const RunnerServerService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/RunnerSystem/SystemPackage/RunnerServerService"
)
const VehicleServerService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/VehicleSystem/SystemPackage/VehicleServerService"
)

-- The driver's client repeats its aim while the button is held. Silence for
-- this long means it let go.
const HOLD_SECONDS = 0.35
const TOPPLE_SECONDS = 3
-- Time to get up and away before the hose can topple the same runner again.
const DRY_SECONDS = 4
const PUSH = 20
const LIFT = 22

type Aim = { Player: Player, Yaw: number, At: number }

local Module = {}

local aim: Aim? = nil
local safeUntil: { [Model]: number? } = {}

local function soak(chassis: BasePart, yaw: number)
	local nozzle = HoseRules.getPoint(chassis.CFrame, yaw, 0)
	for _, runner in RunnerServerService:GetAlive() do
		local position = runner.Root.Position
		if
			os.clock() < (safeUntil[runner.Character] or 0)
			or not HoseRules.isInSpray(chassis.CFrame, yaw, position)
			or HillLayout.findHaven(position)
			or HillLayout.isSafeAtTop(position)
			or RocketServerService:Raycast(nozzle, position - nozzle)
		then
			continue
		end
		safeUntil[runner.Character] = os.clock() + TOPPLE_SECONDS + DRY_SECONDS
		local flat = (position - nozzle) * Vector3.new(1, 0, 1)
		local away = if flat.Magnitude > 0.1 then flat.Unit else Vector3.zAxis
		RunnerServerService:Launch(runner, away * PUSH + Vector3.yAxis * LIFT, TOPPLE_SECONDS)
		ReplicatedStorage.Remotes.Effect:FireAllClients("Soaked", position)
	end
end

local function update(deltaTime: number)
	local current = aim
	if not current then
		return
	end
	local chassis = VehicleServerService:GetChassis()
	local isHeld = os.clock() - current.At < HOLD_SECONDS
	if chassis and isHeld and VehicleServerService:UseWater(current.Player, deltaTime) then
		VehicleServerService:SetHose(true, current.Yaw)
		soak(chassis, current.Yaw)
	else
		aim = nil
		VehicleServerService:SetHose(false, current.Yaw)
	end
end

local function onSpray(player: Player, value: unknown)
	local yaw = HoseRules.readYaw(value)
	if yaw and VehicleServerService:HasWater(player) then
		aim = { Player = player, Yaw = yaw, At = os.clock() }
	end
end

function Module:Init()
	ReplicatedStorage.Remotes.HoseSpray.OnServerEvent:Connect(onSpray)
	RunService.Heartbeat:Connect(update)
	workspace.ChildRemoved:Connect(function(child: Instance)
		if child:IsA("Model") then
			safeUntil[child] = nil
		end
	end)
end

return Module
