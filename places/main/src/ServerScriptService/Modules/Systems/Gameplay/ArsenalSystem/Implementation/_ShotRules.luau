--!strict

const RocketAim = require("../SystemPackage/RocketAim")
const RocketRules = require("../SystemPackage/RocketRules")
const WeaponCatalog = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/WeaponSystem/SystemPackage/WeaponCatalog"
)

export type Shot = {
	Speed: number,
	Radius: number,
	MuzzleHeight: number, -- above the middle of whoever fires
	MuzzleReach: number,
	Range: number,
	IsRain: boolean,
	ReadyAttribute: string?, -- when the next one can be fired
}

export type Hit = { Position: Vector3, Normal: Vector3, IsOnTarget: boolean }

const ROCKET_RANGE = 700
-- What the ray gun's beam does on the server.
const RAY_RANGE = 70
const RAY_RADIUS = 4
const INSTANT = 1e6

const ATTACKS: { [string]: WeaponCatalog.AttackName? } = {
	WeaponBasic = "Basic",
	DrawBow = "Basic",
	WeaponHeavy = "Heavy",
	WeaponUltimate = "Ultimate",
}

local Module = {}

local function getDraw(character: Model): number
	local drawnSince = character:GetAttribute("DrawnSince")
	if typeof(drawnSince) ~= "number" then
		return 1
	end
	local seconds = workspace:GetServerTimeNow() - drawnSince
	return math.clamp(seconds / WeaponCatalog.DrawSeconds, 0, 1)
end

local function getWeaponShot(character: Model, name: WeaponCatalog.AttackName): Shot?
	local weapon = WeaponCatalog.find(character:GetAttribute("HeldWeapon"))
	local attack = WeaponCatalog.getAttack(weapon, name)
	if not attack or not weapon and not character:GetAttribute("HoldsRockets") then
		return nil
	end
	local first = attack.Variants[1].Shots[1]
	if weapon and weapon.Draws and name == "Basic" then
		first = WeaponCatalog.weaken(first, getDraw(character))
	end
	local isRain = first.IsRain == true
	return {
		Speed = first.Speed,
		Radius = first.Radius + (if isRain then WeaponCatalog.RainSpread else 0),
		MuzzleHeight = WeaponCatalog.MuzzleHeight,
		MuzzleReach = WeaponCatalog.MuzzleReach,
		Range = if isRain then WeaponCatalog.RainRange else ROCKET_RANGE,
		IsRain = isRain,
		-- The basic attack is ready again before anybody could miss the marker.
		ReadyAttribute = if name == "Basic" then nil else `Weapon{name}ReadyAt`,
	}
end

--[[
	Returns what an action of a runner shoots, or nil for one that shoots nothing.
]]
function Module.getShot(character: Model, action: string?): Shot?
	local attack = ATTACKS[action or ""]
	if attack then
		return getWeaponShot(character, attack :: WeaponCatalog.AttackName)
	elseif action == "FireRocket" then
		local poweredUntil = character:GetAttribute("PoweredUntil")
		local isGolden = typeof(poweredUntil) == "number"
			and poweredUntil > workspace:GetServerTimeNow()
		return {
			Speed = if isGolden then RocketRules.GoldenSpeed else RocketRules.Speed,
			Radius = if isGolden then RocketRules.GoldenRadius else RocketRules.Radius,
			MuzzleHeight = RocketRules.MuzzleHeight,
			MuzzleReach = RocketRules.MuzzleReach,
			Range = ROCKET_RANGE,
			IsRain = false,
			ReadyAttribute = "RocketReadyAt",
		}
	elseif action == "ChargeRay" then
		return {
			Speed = INSTANT,
			Radius = RAY_RADIUS,
			MuzzleHeight = RocketRules.MuzzleHeight,
			MuzzleReach = 0,
			Range = RAY_RANGE,
			IsRain = false,
			ReadyAttribute = "RayReadyAt",
		}
	end
	return nil
end

local function isNearTarget(position: Vector3, radius: number): boolean
	for _, target in RocketAim.getTargets() do
		if (target:GetClosestPointOnSurface(position) - position).Magnitude <= radius then
			return true
		end
	end
	return false
end

local function raycast(origin: Vector3, offset: Vector3): RaycastResult?
	local hill = workspace:FindFirstChild("Hill")
	if not hill then
		return nil
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { hill }
	params.RespectCanCollide = true
	return workspace:Raycast(origin, offset, params)
end

--[[
	Returns where a shot goes off, or nil when it flies away. A target the aim was led onto
	counts where it will be when the shot gets there.
]]
function Module.findHit(shot: Shot, from: Vector3, aim: Vector3, ledTarget: BasePart?): Hit?
	local origin = from + aim * shot.MuzzleReach
	local target = ledTarget or RocketAim.findInLine(origin, aim)
	if target then
		local near = target:GetClosestPointOnSurface(origin)
		local distance = (near - origin).Magnitude
		if distance <= shot.Range then
			local drift = if ledTarget
				then target.AssemblyLinearVelocity * (distance / shot.Speed)
				else Vector3.zero
			local normal = if shot.IsRain then Vector3.yAxis else -aim
			return { Position = near + drift, Normal = normal, IsOnTarget = true }
		end
	end
	local wall = raycast(origin, aim * shot.Range)
	if wall then
		return {
			Position = wall.Position,
			Normal = wall.Normal,
			IsOnTarget = isNearTarget(wall.Position, shot.Radius),
		}
	elseif not shot.IsRain then
		return nil
	end
	-- Rain aimed at the sky still comes down somewhere.
	local below = raycast(origin + aim * shot.Range / 3, Vector3.yAxis * -shot.Range)
	return if below
		then {
			Position = below.Position,
			Normal = below.Normal,
			IsOnTarget = isNearTarget(below.Position, shot.Radius),
		}
		else nil
end

return Module
