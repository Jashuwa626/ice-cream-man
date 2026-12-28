--!strict

const Players = game:GetService("Players")
const ReplicatedStorage = game:GetService("ReplicatedStorage")
const RunService = game:GetService("RunService")

const HillLayout = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/HillSystem/SystemPackage/HillLayout"
)
const ImpactRules = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/VehicleSystem/SystemPackage/ImpactRules"
)
const RunnerServerService = require("../SystemPackage/RunnerServerService")
const VehicleServerService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/VehicleSystem/SystemPackage/VehicleServerService"
)

type Runner = RunnerServerService.Runner

const HIT_COOLDOWN = 1
const MIN_DAMAGE = 5
const STANDING_HEIGHT = 4.2 -- studs from the root down to the ground, with slope to spare

const ATTACK_COOLDOWN = 1
const HAMMER_RANGE = 22 -- studs from the truck's center
const HAMMER_PUSH = 82
const HAMMER_LIFT = 52
-- Lift and time go together: the truck lands as its one full turn ends.
const FLIP_PUSH = 46
const FLIP_LIFT = 68
const FLIP_SECONDS = 0.92
const FLIP_SAFE_SECONDS = 1.4

-- A little past the grapple, so a zap means standing where the truck can reach.
const RAY_RANGE = 70
-- Wide, because the shooter sees the truck a moment behind where it is.
const RAY_RADIUS = 4
const RAY_CHARGE_SECONDS = 1.2
-- Forgives the trip each message takes to the server.
const RAY_CHARGE_FORGIVENESS = 0.2
const RAY_RELOAD_SECONDS = 9

local Module = {}

local solidParams: RaycastParams? = nil
local solidHill: Instance? = nil

local function getSolidParams(): RaycastParams?
	local hill = workspace:FindFirstChild("Hill")
	if hill and hill ~= solidHill then
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Include
		params.FilterDescendantsInstances = { hill }
		params.RespectCanCollide = true
		solidParams = params
		solidHill = hill
	end
	return solidParams
end

-- Humanoid.FloorMaterial only updates where a character is simulated, so the
-- server looks for the ground itself.
local function isAirborne(runner: Runner): boolean
	local down = Vector3.yAxis * -STANDING_HEIGHT
	return workspace:Raycast(runner.Root.Position, down, getSolidParams()) == nil
end

local function getDrivingPlayer(): Player?
	local truck = workspace:FindFirstChild("Truck")
	local userId = truck and truck:GetAttribute("DriverUserId")
	return if typeof(userId) == "number" then Players:GetPlayerByUserId(userId) else nil
end

-- Hanging on to the truck is safe anywhere but in front of its bumper.
local function isProtected(runner: Runner, impact: ImpactRules.Impact): boolean
	local isInFront = impact.LocalPosition.Z < -impact.TruckSize.Z / 2
		and impact.LocalPosition.Y < impact.TruckSize.Y / 2
	return runner.ProtectedUntil > workspace:GetServerTimeNow() and not isInFront
end

local function strikeRunner(runner: Runner, chassis: Part, topSpeed: number)
	local impact: ImpactRules.Impact = {
		LocalPosition = chassis.CFrame:PointToObjectSpace(runner.Root.Position),
		LocalVelocity = chassis.CFrame:VectorToObjectSpace(chassis.AssemblyLinearVelocity),
		TruckSize = chassis.Size,
		TopSpeed = topSpeed,
		IsAirborne = false,
	}
	if not ImpactRules.isTouching(impact) then
		return
	end
	if isProtected(runner, impact) then
		return
	end
	impact.IsAirborne = isAirborne(runner)
	local damage = ImpactRules.getDamage(impact)
	if damage < MIN_DAMAGE then
		return
	end
	runner.LastHitAt = os.clock()
	local velocity = chassis.AssemblyLinearVelocity
	local away = (runner.Root.Position - chassis.Position) * Vector3.new(1, 0, 1)
	local push = if away.Magnitude > 0.1 then away.Unit else Vector3.zAxis

	if damage >= RunnerServerService:GetHealth(runner) then
		local flat = velocity * Vector3.new(1, 0, 1)
		local direction = if flat.Magnitude > 1 then flat.Unit else push
		RunnerServerService:KnockOut(runner, direction, getDrivingPlayer())
		return
	end
	RunnerServerService:Damage(runner, damage)
	RunnerServerService:Launch(runner, velocity * 0.6 + push * 24 + Vector3.yAxis * 36)
	ReplicatedStorage.Remotes.Effect:FireAllClients("Hit", runner.Root.Position)
end

local function checkImpacts()
	local chassis = VehicleServerService:GetChassis()
	local topSpeed = VehicleServerService:GetTopSpeed()
	if not chassis or not topSpeed or not VehicleServerService:IsLive() then
		return
	end
	for _, runner in RunnerServerService:GetAlive() do
		local isSafe = HillLayout.hasCrossed(runner.Root.Position)
		if os.clock() - runner.LastHitAt >= HIT_COOLDOWN and not isSafe then
			strikeRunner(runner, chassis, topSpeed)
		end
	end
end

-- From the front or back the truck somersaults over the runner and lands on its
-- wheels. From the side it is knocked off the road.
local function smackTruck(runner: Runner, chassis: Part)
	local localPosition = chassis.CFrame:PointToObjectSpace(runner.Root.Position)
	local away = (chassis.Position - runner.Root.Position) * Vector3.new(1, 0, 1)
	local direction = if away.Magnitude > 0.1 then away.Unit else Vector3.xAxis
	RunnerServerService:Protect(runner, FLIP_SAFE_SECONDS)
	runner.LastHitAt = os.clock() + FLIP_SAFE_SECONDS

	local isAtSide = math.abs(localPosition.X) > chassis.Size.X / 2
		and math.abs(localPosition.Z) < chassis.Size.Z / 2
	if isAtSide then
		-- The blow leans toward the nearer edge, which is what sends the truck
		-- over the hedge.
		if HillLayout.isOnRamp(chassis.Position) then
			local side = if chassis.Position.X >= 0 then 1 else -1
			direction = (direction + Vector3.xAxis * side * 1.2).Unit
		end
		VehicleServerService:Launch(direction * HAMMER_PUSH + Vector3.yAxis * HAMMER_LIFT)
		return
	end
	local over = -direction
	local turn = if math.random() < 0.5 then 1 else -1
	VehicleServerService:Flip(
		over * FLIP_PUSH + Vector3.yAxis * FLIP_LIFT,
		over:Cross(Vector3.yAxis) * -turn,
		FLIP_SECONDS
	)
end

local function swingHammer(runner: Runner)
	RunnerServerService:PlaySwing(runner)
	local chassis = VehicleServerService:GetChassis()
	local isHit = chassis ~= nil
		and VehicleServerService:IsLive()
		and (chassis.Position - runner.Root.Position).Magnitude <= HAMMER_RANGE
	ReplicatedStorage.Remotes.Effect:FireAllClients("HammerSwing", runner.Root.Position)
	-- A miss keeps its charge, since good timing is the whole trick.
	if chassis and isHit then
		smackTruck(runner, chassis)
		ReplicatedStorage.Remotes.Effect:FireAllClients(
			"HammerHit",
			runner.Root.Position:Lerp(chassis.Position, 0.5)
		)
		RunnerServerService:SetHammerCharges(runner, runner.HammerCharges - 1)
	end
end

-- Returns whether a beam reaches the truck, and draws it either way.
local function shootBeam(
	effect: string,
	runner: Runner,
	direction: Vector3,
	range: number,
	radius: number
): boolean
	local origin = runner.Root.Position + Vector3.yAxis * 2
	local wall = workspace:Raycast(origin, direction * range, getSolidParams())
	local target = if wall then wall.Position else origin + direction * range
	local chassis = VehicleServerService:GetChassis()
	local isHit = false
	if chassis then
		local reach = (target - origin).Magnitude + 4
		local along = math.clamp((chassis.Position - origin):Dot(direction), 0, reach)
		local nearest = origin + direction * along
		local surfacePoint = chassis:GetClosestPointOnSurface(nearest)
		if along > 0 and (surfacePoint - nearest).Magnitude <= radius then
			isHit = true
			target = chassis.Position
		end
	end
	ReplicatedStorage.Remotes.Effect:FireAllClients(effect, origin, target)
	return isHit
end

local function onAttack(runner: Runner)
	if os.clock() - runner.LastAttackAt < ATTACK_COOLDOWN then
		return
	end
	if runner.HammerCharges > 0 then
		runner.LastAttackAt = os.clock()
		swingHammer(runner)
	end
end

local function onChargeRay(runner: Runner)
	if
		runner.RayShots > 0
		and runner.RayReadyAt <= workspace:GetServerTimeNow()
		and not runner.ChargingSince
	then
		RunnerServerService:SetCharging(runner, true)
	end
end

local function onFireRay(runner: Runner, direction: Vector3)
	local chargingSince = runner.ChargingSince
	if not chargingSince then
		return
	end
	RunnerServerService:SetCharging(runner, false)
	local now = workspace:GetServerTimeNow()
	-- Letting go early cancels the shot and keeps it ready.
	if now - chargingSince < RAY_CHARGE_SECONDS - RAY_CHARGE_FORGIVENESS then
		return
	end
	RunnerServerService:SetRayReadyAt(runner, now + RAY_RELOAD_SECONDS)
	RunnerServerService:SetRayShots(runner, runner.RayShots - 1)
	if not shootBeam("Ray", runner, direction, RAY_RANGE, RAY_RADIUS) then
		return
	end
	local chassis = VehicleServerService:GetChassis()
	if chassis then
		local isStunned = VehicleServerService:Disable()
		ReplicatedStorage.Remotes.Effect:FireAllClients(
			if isStunned then "Stunned" else "Blocked",
			chassis.Position
		)
	end
end

function Module:Init()
	RunnerServerService:RegisterAction("Attack", onAttack)
	RunnerServerService:RegisterAction("ChargeRay", onChargeRay)
	RunnerServerService:RegisterAction("FireRay", onFireRay)
	RunService.Heartbeat:Connect(checkImpacts)
end

return Module
