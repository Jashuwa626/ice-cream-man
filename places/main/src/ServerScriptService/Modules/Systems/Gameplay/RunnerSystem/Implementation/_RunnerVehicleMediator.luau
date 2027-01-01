--!strict

const Players = game:GetService("Players")
const ReplicatedStorage = game:GetService("ReplicatedStorage")
const RunService = game:GetService("RunService")

const HitReportServerService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/ArsenalSystem/SystemPackage/HitReportServerService"
)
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
-- Safe for as long as a survivor tumbles, and this long back on their feet.
const SAFE_ON_FEET_SECONDS = 1
const TUMBLE_SECONDS = 1
const MIN_DAMAGE = 5
-- A bump slows the truck before its speed is read here, so a hit counts the
-- fastest it went over this long.
const SPEED_MEMORY_SECONDS = 0.25
-- How much farther than here the driver may see a touch: what the truck and the
-- runner cover while their messages travel.
const DRIVER_LAG_SECONDS = 0.25
const DRIVER_SLACK = 3
-- A survivor is tossed aside more than along, so the truck passes them.
const THROW_SHARE = 0.4
const THROW_ASIDE = 30
const THROW_LIFT = 26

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

local function getDrivingPlayer(): Player?
	local truck = workspace:FindFirstChild("Truck")
	local userId = truck and truck:GetAttribute("DriverUserId")
	return if typeof(userId) == "number" then Players:GetPlayerByUserId(userId) else nil
end

-- Hanging on to the truck is safe anywhere but in front of its bumper.
local function isProtected(runner: Runner, impact: ImpactRules.Impact): boolean
	if runner.DodgingUntil > workspace:GetServerTimeNow() then
		return true
	end
	local isInFront = impact.LocalPosition.Z < -impact.TruckSize.Z / 2
		and impact.LocalPosition.Y < impact.TruckSize.Y / 2
	return runner.ProtectedUntil > workspace:GetServerTimeNow() and not isInFront
end

local speeds: { { At: number, Velocity: Vector3 } } = {}

local function rememberVelocity(chassis: Part)
	local now = os.clock()
	table.insert(speeds, { At = now, Velocity = chassis.AssemblyLinearVelocity })
	while now - speeds[1].At > SPEED_MEMORY_SECONDS do
		table.remove(speeds, 1)
	end
end

local function getRecentVelocity(chassis: Part): Vector3
	local fastest = chassis.AssemblyLinearVelocity
	for _, entry in speeds do
		if entry.Velocity.Magnitude > fastest.Magnitude then
			fastest = entry.Velocity
		end
	end
	return fastest
end

-- A haven keeps whoever is inside safe from a truck leaning on its walls.
local function isBehindWall(runner: Runner, chassis: Part): boolean
	local from = runner.Root.Position
	local nearest = chassis:GetClosestPointOnSurface(from)
	return workspace:Raycast(from, nearest - from, getSolidParams()) ~= nil
end

-- Once for each roll that a truck would have hit.
local function celebrateDodge(runner: Runner)
	if runner.RollingUntil > workspace:GetServerTimeNow() then
		runner.RollingUntil = 0
		ReplicatedStorage.Remotes.Effect:FireAllClients("Dodge", runner.Root.Position)
	end
end

local function strikeRunner(runner: Runner, chassis: Part, topSpeed: number, slack: number)
	local recentVelocity = getRecentVelocity(chassis)
	local impact: ImpactRules.Impact = {
		LocalPosition = chassis.CFrame:PointToObjectSpace(runner.Root.Position),
		LocalVelocity = chassis.CFrame:VectorToObjectSpace(recentVelocity),
		TruckSize = chassis.Size,
		TopSpeed = topSpeed,
		IsDriven = not VehicleServerService:IsDisabled() and not VehicleServerService:IsDriverOut(),
	}
	if not ImpactRules.isTouching(impact, slack) or isBehindWall(runner, chassis) then
		return
	end
	local damage = ImpactRules.getDamage(impact) * runner.Training.Harm
	if damage < MIN_DAMAGE then
		return
	end
	if isProtected(runner, impact) then
		celebrateDodge(runner)
		return
	end
	runner.LastHitAt = os.clock()
	local velocity = recentVelocity
	local away = (runner.Root.Position - chassis.Position) * Vector3.new(1, 0, 1)
	local push = if away.Magnitude > 0.1 then away.Unit else Vector3.zAxis

	if damage >= RunnerServerService:GetHealth(runner) then
		local flat = velocity * Vector3.new(1, 0, 1)
		local direction = if flat.Magnitude > 1 then flat.Unit else push
		RunnerServerService:KnockOut(runner, direction, getDrivingPlayer())
		return
	end
	RunnerServerService:Damage(runner, damage)
	-- Off to the side they are on. Dead center goes to the middle of the road.
	local right = chassis.CFrame.RightVector * Vector3.new(1, 0, 1)
	local offset = push:Dot(right)
	local toMiddle = if right.X * chassis.Position.X > 0 then -1 else 1
	local aside = right * (if math.abs(offset) > 0.12 then math.sign(offset) else toMiddle)
	RunnerServerService:Launch(
		runner,
		velocity * THROW_SHARE + aside * THROW_ASIDE + Vector3.yAxis * THROW_LIFT,
		TUMBLE_SECONDS
	)
	RunnerServerService:Shield(
		runner,
		RunnerServerService:GetStunSeconds(runner, TUMBLE_SECONDS) + SAFE_ON_FEET_SECONDS
	)
	runner.Character:SetAttribute("BubbleUntil", runner.DodgingUntil)
	ReplicatedStorage.Remotes.Effect:FireAllClients("Hit", runner.Root.Position)
end

local function canBeStruck(runner: Runner): boolean
	return os.clock() - runner.LastHitAt >= HIT_COOLDOWN
		and not HillLayout.isSafeAtTop(runner.Root.Position)
		and not HillLayout.isSheltered(runner.Root.Position)
end

-- The driver sees a hit a moment before it happens here, and what they see
-- counts as long as it could be true.
local function onDriverTouched(player: Player, character: unknown)
	local chassis = VehicleServerService:GetChassis()
	local topSpeed = VehicleServerService:GetTopSpeed()
	if
		typeof(character) ~= "Instance"
		or not chassis
		or not topSpeed
		or not VehicleServerService:IsLive()
		or VehicleServerService:IsDriverOut()
		or VehicleServerService:GetDriverPlayer() ~= player
	then
		return
	end
	for _, runner in RunnerServerService:GetAlive() do
		if runner.Character == character and canBeStruck(runner) then
			local speed = getRecentVelocity(chassis).Magnitude
			strikeRunner(runner, chassis, topSpeed, DRIVER_SLACK + speed * DRIVER_LAG_SECONDS)
		end
	end
end

local function checkImpacts()
	local chassis = VehicleServerService:GetChassis()
	local topSpeed = VehicleServerService:GetTopSpeed()
	if not chassis or not topSpeed or not VehicleServerService:IsLive() then
		return
	end
	rememberVelocity(chassis)
	for _, runner in RunnerServerService:GetAlive() do
		if canBeStruck(runner) then
			strikeRunner(runner, chassis, topSpeed, 0)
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
		HitReportServerService:Report(runner.Player, chassis.Position, 0, "Normal")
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
		VehicleServerService:Disable()
		ReplicatedStorage.Remotes.Effect:FireAllClients("Stunned", chassis.Position)
		HitReportServerService:Report(runner.Player, chassis.Position, 0, "Normal")
	end
end

function Module:Init()
	RunnerServerService:RegisterAction("Attack", onAttack)
	RunnerServerService:RegisterAction("ChargeRay", onChargeRay)
	RunnerServerService:RegisterAction("FireRay", onFireRay)
	ReplicatedStorage.Remotes.VehicleTouch.OnServerEvent:Connect(onDriverTouched)
	RunService.Heartbeat:Connect(checkImpacts)
end

return Module
