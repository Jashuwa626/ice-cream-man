--!strict

const ReplicatedStorage = game:GetService("ReplicatedStorage")

const HillLayout = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/HillSystem/SystemPackage/HillLayout"
)
const CannonRules = require("../SystemPackage/CannonRules")
const HitReportServerService = require("../SystemPackage/HitReportServerService")
const RocketServerService = require("../SystemPackage/RocketServerService")
const RunnerServerService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/RunnerSystem/SystemPackage/RunnerServerService"
)
const VehicleServerService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/VehicleSystem/SystemPackage/VehicleServerService"
)

-- Under full health, so one scoop alone never ends a fresh runner's game.
const DAMAGE = 70
const PUSH = 34
const LIFT = 40

local Module = {}

local function splat(landing: Vector3, byPlayer: Player)
	ReplicatedStorage.Remotes.Effect:FireAllClients("Explosion", landing)
	for _, runner in RunnerServerService:GetAlive() do
		local position = runner.Root.Position
		local offset = position - landing
		local isSafe = HillLayout.findHaven(position) ~= nil or HillLayout.isSafeAtTop(position)
		if isSafe or offset.Magnitude > CannonRules.Radius then
			continue
		end
		local flat = offset * Vector3.new(1, 0, 1)
		local away = if flat.Magnitude > 0.1 then flat.Unit else Vector3.zAxis
		if RunnerServerService:GetHealth(runner) <= DAMAGE then
			RunnerServerService:KnockOut(runner, away, byPlayer)
			HitReportServerService:Report(byPlayer, position, DAMAGE, "Final")
		else
			RunnerServerService:Damage(runner, DAMAGE)
			HitReportServerService:Report(byPlayer, position, DAMAGE, "Normal")
			RunnerServerService:Launch(runner, away * PUSH + Vector3.yAxis * LIFT)
		end
	end
end

local function onCannonFired(player: Player)
	local chassis = VehicleServerService:GetChassis()
	if not chassis then
		return
	end
	local ground = CannonRules.findLanding(chassis.CFrame, function(origin, offset)
		return RocketServerService:Raycast(origin, offset)
	end)
	-- Aimed off the map, the shot stays loaded.
	if not ground or not VehicleServerService:UseCannonShot(player) then
		return
	end
	local origin = CannonRules.getMuzzle(chassis.CFrame)
	ReplicatedStorage.Remotes.Effect:FireAllClients("CannonFired", origin)
	ReplicatedStorage.Remotes.Cannon:FireAllClients(
		origin,
		ground.Position,
		ground.Normal,
		CannonRules.FlightSeconds,
		CannonRules.Rise,
		CannonRules.Radius
	)
	task.delay(CannonRules.FlightSeconds, splat, ground.Position, player)
	local truck = chassis.Parent
	local readyAt = truck and truck:GetAttribute("CannonReadyAt")
	if typeof(readyAt) == "number" then
		task.delay(readyAt - workspace:GetServerTimeNow(), function()
			if chassis:IsDescendantOf(workspace) then
				ReplicatedStorage.Remotes.Effect:FireAllClients("CannonLoaded", chassis.Position)
			end
		end)
	end
end

function Module:Init()
	ReplicatedStorage.Remotes.CannonFire.OnServerEvent:Connect(onCannonFired)
end

return Module
