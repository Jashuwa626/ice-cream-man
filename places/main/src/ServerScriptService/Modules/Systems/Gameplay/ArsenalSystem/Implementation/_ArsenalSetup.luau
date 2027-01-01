--!strict

const ReplicatedStorage = game:GetService("ReplicatedStorage")

const CriticalRules = require("../SystemPackage/CriticalRules")
const HitReportServerService = require("../SystemPackage/HitReportServerService")
const PickupServerService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/PickupSystem/SystemPackage/PickupServerService"
)
const RocketRules = require("../SystemPackage/RocketRules")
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
const WeaponCatalog = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/WeaponSystem/SystemPackage/WeaponCatalog"
)
const WeaponServerService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/WeaponSystem/SystemPackage/WeaponServerService"
)

type Runner = RunnerServerService.Runner

const POWER_SECONDS = 25

const RELOAD_SECONDS = 2.4
-- Golden rockets fly faster and blast wider, but hit no harder, so a truck always
-- takes three rockets, or a fourth when it had time to mend.
const DAMAGE = 34
const BOSS_DAMAGE = 1
const GOLDEN_BOSS_DAMAGE = 2

local Module = {}

local function fire(runner: Runner, direction: Vector3)
	local hasRocket = runner.HasLauncher and not runner.Weapon
	if not hasRocket or os.clock() - runner.LastAttackAt < RELOAD_SECONDS then
		return
	end
	runner.LastAttackAt = os.clock()
	local isGolden = RunnerServerService:IsPowered(runner)
	local origin = runner.Root.Position + Vector3.yAxis * RocketRules.MuzzleHeight
	RocketServerService:Fire({
		Origin = origin + direction * RocketRules.MuzzleReach,
		Velocity = direction * (if isGolden then RocketRules.GoldenSpeed else RocketRules.Speed),
		IsGolden = isGolden,
		ByPlayer = runner.Player,
		Power = {
			Radius = if isGolden then RocketRules.GoldenRadius else RocketRules.Radius,
			BossDamage = if isGolden then GOLDEN_BOSS_DAMAGE else BOSS_DAMAGE,
			TruckDamage = DAMAGE,
		},
		CanCrit = true,
		OnHit = function()
			WeaponServerService:AddRage(runner, WeaponCatalog.Launcher.RageForHit)
		end,
	})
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
	-- Walls protect whoever is behind them.
	local function isReached(part: BasePart): boolean
		local offset = part.Position - blast.Position
		local gap = (part:GetClosestPointOnSurface(blast.Position) - blast.Position).Magnitude
		return gap <= blast.Power.Radius
			and RocketServerService:Raycast(blast.Position, offset) == nil
	end

	local chassis = VehicleServerService:GetChassis()
	if not chassis or not isReached(chassis) then
		return
	end
	local position = chassis.Position
	local isInside = not VehicleServerService:IsDriverOut()
	if blast.OnHit then
		blast.OnHit()
	end
	const direct = blast.Direct
	local isCritical = direct ~= nil
		and direct.Part == chassis
		and CriticalRules.isTruckBack(
			chassis.CFrame,
			chassis.Size,
			direct.Position,
			direct.Direction
		)
	local damage = blast.Power.TruckDamage * if isCritical then CriticalRules.Multiplier else 1
	local isLive = VehicleServerService:IsLive()
	local isWrecked = VehicleServerService:Damage(damage)
	if isLive then
		HitReportServerService:Report(
			blast.ByPlayer,
			position,
			damage,
			if isWrecked then "Final" elseif isCritical then "Critical" else "Normal"
		)
	end
	if isWrecked and isInside then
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
