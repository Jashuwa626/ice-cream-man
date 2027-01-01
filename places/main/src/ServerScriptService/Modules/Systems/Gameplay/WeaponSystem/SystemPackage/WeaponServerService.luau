--!strict

const ReplicatedStorage = game:GetService("ReplicatedStorage")

const RocketAim = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/ArsenalSystem/SystemPackage/RocketAim"
)
const RocketServerService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/ArsenalSystem/SystemPackage/RocketServerService"
)
const RunnerServerService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/RunnerSystem/SystemPackage/RunnerServerService"
)
const WeaponCatalog = require("./WeaponCatalog")

type Runner = RunnerServerService.Runner
type AttackName = WeaponCatalog.AttackName

type Hands = {
	Rage: number,
	Count: number, -- of basic attacks
	ReadyAt: { [string]: number },
	DrawnSince: number?,
}

-- Forgives a click that arrives a moment early.
const COOLDOWN_SLACK = 0.06
const RAIN_HEIGHT = 62
-- The storm flips over the truck, so nothing hits its middle.
const ULTIMATE_SHIELD_SECONDS = 1.1

local Module = {}

local hands: { [Runner]: Hands? } = {}
local random = Random.new()

local function getHands(runner: Runner): Hands
	local found = hands[runner]
	if found then
		return found
	end
	local new: Hands = { Rage = 0, Count = 0, ReadyAt = {}, DrawnSince = nil }
	hands[runner] = new
	return new
end

local function setRage(runner: Runner, rage: number)
	local clamped = math.clamp(rage, 0, WeaponCatalog.FullRage)
	getHands(runner).Rage = clamped
	runner.Character:SetAttribute("Rage", clamped)
end

local function canFight(runner: Runner): boolean
	return runner.IsAlive
		and (runner.Character:GetAttribute("HeldWeapon") ~= nil or runner.Character:GetAttribute(
			"HoldsRockets"
		) == true)
		and not runner.Humanoid.PlatformStand
		and not runner.Root.Anchored
end

local function setDrawn(runner: Runner, drawnSince: number?)
	getHands(runner).DrawnSince = drawnSince
	runner.Character:SetAttribute("DrawnSince", drawnSince)
end

local function launch(
	runner: Runner,
	attack: WeaponCatalog.Attack,
	shot: WeaponCatalog.Shot,
	aim: Vector3,
	canCrit: boolean
)
	if not runner.IsAlive or not runner.Root:IsDescendantOf(workspace) then
		return
	end
	local direction = CFrame.Angles(0, math.rad(shot.Yaw or 0), 0) * aim
	local right = aim:Cross(Vector3.yAxis)
	local side = if right.Magnitude > 0.01 then right.Unit * (shot.Side or 0) else Vector3.zero
	local origin = runner.Root.Position + Vector3.yAxis * WeaponCatalog.MuzzleHeight + side
	if shot.IsRain then
		local target = RocketAim.findInLine(origin, aim)
		local wall = RocketServerService:Raycast(origin, aim * WeaponCatalog.RainRange)
		local spot = if target
			then target.Position
			elseif wall then wall.Position
			else origin + aim * WeaponCatalog.RainRange / 3
		const spread = shot.Spread or WeaponCatalog.RainSpread
		spot += Vector3.new(
			random:NextNumber(-spread, spread),
			0,
			random:NextNumber(-spread, spread)
		)
		-- Slanted toward where it was aimed, so it does not land on a boss's hat.
		origin = spot + Vector3.yAxis * RAIN_HEIGHT - aim * Vector3.new(1, 0, 1) * RAIN_HEIGHT / 2
		direction = (spot - origin).Unit
	else
		origin += direction * WeaponCatalog.MuzzleReach
	end
	RocketServerService:Fire({
		Origin = origin,
		Velocity = direction * shot.Speed,
		IsGolden = RunnerServerService:IsPowered(runner),
		ByPlayer = runner.Player,
		Look = shot.Look,
		Roll = shot.Roll,
		FuseSeconds = shot.FuseSeconds,
		Power = {
			Radius = shot.Radius,
			BossDamage = shot.BossDamage,
			TruckDamage = shot.TruckDamage,
		},
		CanCrit = canCrit and not shot.IsRain,
		IsFinisher = shot.IsFinisher,
		OnHit = function()
			Module:AddRage(runner, attack.Rage)
		end,
	})
end

local function getDraw(runner: Runner): number
	local drawnSince = getHands(runner).DrawnSince
	if not runner.Player then
		return random:NextNumber(0.6, 1)
	end
	local seconds = if drawnSince then workspace:GetServerTimeNow() - drawnSince else 0
	return math.clamp((seconds + COOLDOWN_SLACK) / WeaponCatalog.DrawSeconds, 0, 1)
end

--[[
	Attacks with the weapon in a runner's hands. Returns whether it did.
]]
function Module:Attack(runner: Runner, name: AttackName, direction: Vector3): boolean
	local weapon = WeaponCatalog.find(runner.Weapon)
	local attack = WeaponCatalog.getAttack(weapon, name)
	if not attack or not canFight(runner) then
		return false
	end
	local own = getHands(runner)
	local now = workspace:GetServerTimeNow()
	if now + COOLDOWN_SLACK < (own.ReadyAt[name] or 0) then
		return false
	end
	if name == "Ultimate" then
		if own.Rage < WeaponCatalog.FullRage then
			return false
		end
		setRage(runner, 0)
		RunnerServerService:Shield(runner, ULTIMATE_SHIELD_SECONDS)
	end
	own.ReadyAt[name] = now + attack.Cooldown
	runner.Character:SetAttribute(`Weapon{name}ReadyAt`, own.ReadyAt[name])
	local draw = if weapon and weapon.Draws and name == "Basic" then getDraw(runner) else 1
	setDrawn(runner, nil)
	local index = WeaponCatalog.getVariant(attack, own.Count)
	if name == "Basic" then
		own.Count += 1
	end
	ReplicatedStorage.Remotes.WeaponMotion:FireAllClients(runner.Character, name, index, direction)
	for _, shot in attack.Variants[index].Shots do
		const weaker = WeaponCatalog.weaken(shot, draw)
		task.delay(shot.At, launch, runner, attack, weaker, direction, draw >= 1)
	end
	return true
end

--[[
	Fills a runner's rage by the given amount, out of WeaponCatalog.FullRage.
]]
function Module:AddRage(runner: Runner, amount: number)
	if runner.IsAlive then
		setRage(runner, getHands(runner).Rage + amount)
	end
end

--[[
	Starts to draw a bow. The basic attack lets it go.
]]
function Module:Draw(runner: Runner)
	local weapon = WeaponCatalog.find(runner.Weapon)
	if weapon and weapon.Draws and canFight(runner) then
		setDrawn(runner, workspace:GetServerTimeNow())
	end
end

--[[
	Attacks with the best that is ready, for runners without a player.
]]
function Module:AttackFreely(runner: Runner, direction: Vector3)
	if Module:Attack(runner, "Ultimate", direction) then
		return
	end
	if random:NextNumber() < 0.35 and Module:Attack(runner, "Heavy", direction) then
		return
	end
	Module:Attack(runner, "Basic", direction)
end

function Module:Init()
	for _, name in { "Basic", "Heavy", "Ultimate" } do
		RunnerServerService:RegisterAction("Weapon" .. name, function(runner, direction)
			Module:Attack(runner, name :: AttackName, direction)
		end)
	end
	RunnerServerService:RegisterAction("DrawBow", function(runner)
		Module:Draw(runner)
	end)
	RunnerServerService:OnDowned(function(runner)
		hands[runner] = nil
	end)
end

return Module
