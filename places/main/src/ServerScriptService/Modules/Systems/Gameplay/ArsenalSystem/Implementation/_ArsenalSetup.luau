--!strict

const ReplicatedStorage = game:GetService("ReplicatedStorage")

const PickupServerService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/PickupSystem/SystemPackage/PickupServerService"
)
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

-- One spare, so a runner who won't fire theirs can't hold up the game. A lost
-- launcher counts as put back.
const MOST_LAUNCHERS = 2
const POWER_SECONDS = 25

const RELOAD_SECONDS = 2.4
const ROCKET_SPEED = 135
const GOLDEN_ROCKET_SPEED = 220
const BLAST_RADIUS = 9
const GOLDEN_BLAST_RADIUS = 14
-- Golden rockets fly faster and blast wider, but hit no harder, so a truck always
-- takes the same number of rockets.
const DAMAGE = 1

local Module = {}

local function countLaunchers(): number
	local count = 0
	for _, runner in RunnerServerService:GetAlive() do
		if runner.HasLauncher then
			count += 1
		end
	end
	return count
end

local function fire(runner: Runner, direction: Vector3)
	if not runner.HasLauncher or os.clock() - runner.LastAttackAt < RELOAD_SECONDS then
		return
	end
	runner.LastAttackAt = os.clock()
	local isGolden = RunnerServerService:IsPowered(runner)
	RocketServerService:Fire(
		runner.Root.Position + Vector3.yAxis * 2 + direction * 2,
		direction * (if isGolden then GOLDEN_ROCKET_SPEED else ROCKET_SPEED),
		isGolden,
		runner.Player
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
	-- Walls protect whoever is behind them, so a hiding driver has to be found.
	local function isReached(part: BasePart): boolean
		local offset = part.Position - blast.Position
		local gap = (part:GetClosestPointOnSurface(blast.Position) - blast.Position).Magnitude
		return gap <= radius and RocketServerService:Raycast(blast.Position, offset) == nil
	end

	local root = VehicleServerService:GetWalkingRoot()
	if root and isReached(root) then
		defeatDriver(blast, root.Position)
		return
	end
	local chassis = VehicleServerService:GetChassis()
	if not chassis or not isReached(chassis) then
		return
	end
	local position = chassis.Position
	local isInside = not VehicleServerService:IsDriverOut()
	if VehicleServerService:DamageArmor(DAMAGE) and isInside then
		defeatDriver(blast, position)
	end
end

function Module:Init()
	RocketServerService:SetWorld(function()
		return workspace:FindFirstChild("Hill")
	end, function()
		local target: BasePart? = VehicleServerService:GetWalkingRoot()
			or VehicleServerService:GetChassis()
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
		IsAvailable = function()
			return countLaunchers() < MOST_LAUNCHERS
		end,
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
