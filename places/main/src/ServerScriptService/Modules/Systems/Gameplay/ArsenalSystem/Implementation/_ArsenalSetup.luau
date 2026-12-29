--!strict

const ReplicatedStorage = game:GetService("ReplicatedStorage")

const PickupServerService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/PickupSystem/SystemPackage/PickupServerService"
)
const RocketAim = require("../SystemPackage/RocketAim")
const RocketServerService = require("../SystemPackage/RocketServerService")
const RunnerServerService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/RunnerSystem/SystemPackage/RunnerServerService"
)
const ToyBuilder = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/RunnerSystem/SystemPackage/ToyBuilder"
)
const VehicleServerService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/VehicleSystem/SystemPackage/VehicleServerService"
)

type Runner = RunnerServerService.Runner

const POWER_SECONDS = 25

const RELOAD_SECONDS = 2.4
const ROCKET_SPEED = 135
const GOLDEN_ROCKET_SPEED = 220
const BLAST_RADIUS = 9
const GOLDEN_BLAST_RADIUS = 14
-- Golden rockets fly faster and blast wider, but hit no harder, so a truck always
-- takes three rockets, or a fourth when it had time to mend.
const DAMAGE = 34

-- A player who aims this close to a target locks on to it. Their screen does the same.
const LOCK_ANGLE = math.rad(5)

local Module = {}

-- Bots miss as much as they are meant to, so only a player's rockets follow a target.
local function findTarget(runner: Runner, origin: Vector3, direction: Vector3): BasePart?
	if not runner.Player then
		return nil
	end
	local target = RocketAim.choose(origin, direction, RocketAim.getTargets(), LOCK_ANGLE)
	return if target and RocketAim.canSee(origin, target) then target else nil
end

local function fire(runner: Runner, direction: Vector3)
	if not runner.HasLauncher or os.clock() - runner.LastAttackAt < RELOAD_SECONDS then
		return
	end
	runner.LastAttackAt = os.clock()
	local isGolden = RunnerServerService:IsPowered(runner)
	local origin = runner.Root.Position + Vector3.yAxis * 2
	RocketServerService:Fire(
		origin + direction * 2,
		direction * (if isGolden then GOLDEN_ROCKET_SPEED else ROCKET_SPEED),
		isGolden,
		runner.Player,
		findTarget(runner, origin, direction)
	)
	RunnerServerService:SetRocketReadyAt(runner, workspace:GetServerTimeNow() + RELOAD_SECONDS)
end

local function defeatDriver(blast: RocketServerService.Blast, position: Vector3)
	local driver = VehicleServerService:GetDriverPlayer()
	local character = driver and driver.Character
	VehicleServerService:DefeatDriver()
	if driver and character then
		local away = (position - blast.Position) * Vector3.new(1, 0, 1)
		RunnerServerService:SendFlying(
			character,
			driver.DisplayName,
			if away.Magnitude > 0.1 then away.Unit else -Vector3.zAxis,
			blast.ByPlayer
		)
	end
end

local function onBlast(blast: RocketServerService.Blast)
	local radius = if blast.IsGolden then GOLDEN_BLAST_RADIUS else BLAST_RADIUS
	-- Walls protect whoever is behind them.
	local function isReached(part: BasePart): boolean
		local offset = part.Position - blast.Position
		local gap = (part:GetClosestPointOnSurface(blast.Position) - blast.Position).Magnitude
		return gap <= radius and RocketServerService:Raycast(blast.Position, offset) == nil
	end

	local chassis = VehicleServerService:GetChassis()
	if not chassis or not isReached(chassis) then
		return
	end
	local position = chassis.Position
	local isInside = not VehicleServerService:IsDriverOut()
	if VehicleServerService:Damage(DAMAGE) and isInside then
		defeatDriver(blast, position)
	end
end

function Module:Init()
	RocketServerService:SetWorld(function()
		return workspace:FindFirstChild("Hill")
	end, function()
		local target = VehicleServerService:GetChassis()
		return if target then { target } else {}
	end)
	RocketServerService:OnBlast(onBlast)
	RunnerServerService:RegisterAction("FireRocket", fire)

	PickupServerService:RegisterKind("Launcher", {
		Label = "Rocket Launcher",
		IsWeapon = true,
		Color = Color3.fromRGB(255, 120, 100),
		Diameter = 5,
		Display = ToyBuilder.buildLauncherDisplay,
		Collect = function(runner: Runner)
			if runner.HasLauncher then
				return false
			end
			RunnerServerService:SetLauncher(runner, true)
			ReplicatedStorage.Remotes.Effect:FireAllClients("Pickup", runner.Root.Position)
			return true
		end,
	})
	PickupServerService:RegisterKind("GoldenOrb", {
		Label = "Golden Orb",
		Color = Color3.fromRGB(255, 205, 84),
		Diameter = 4,
		Collect = function(runner: Runner)
			if RunnerServerService:IsPowered(runner) then
				return false
			end
			RunnerServerService:Power(runner, POWER_SECONDS)
			return true
		end,
	})
end

return Module
