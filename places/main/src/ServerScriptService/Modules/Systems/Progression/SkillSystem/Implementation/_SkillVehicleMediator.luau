--!strict

const ReplicatedStorage = game:GetService("ReplicatedStorage")

const HillLayout = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/HillSystem/SystemPackage/HillLayout"
)
const MineRules =
	require("@game/ServerScriptService/Modules/Systems/Gameplay/TrapSystem/SystemPackage/MineRules")
const MineServerService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/TrapSystem/SystemPackage/MineServerService"
)
const MissileServerService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/ArsenalSystem/SystemPackage/MissileServerService"
)
const RunnerServerService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/RunnerSystem/SystemPackage/RunnerServerService"
)
const SkillServerService = require("../SystemPackage/SkillServerService")
const VehicleServerService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/VehicleSystem/SystemPackage/VehicleServerService"
)

const FLAT = Vector3.new(1, 0, 1)

const MINE_SECONDS = 20
-- Of the full throw, tried in turn until one lands on open ground.
const THROW_SHARES = { 1, 0.8, 0.6 }
const THROW_CLEARANCE = 4 -- studs over the ground, so curbs don't stop a mine
const MOST_STEP = 3 -- studs a landing may be off the truck's own ground
const FLATTEST = 0.8 -- upward part of the normal of ground a mine can stand on

const LOCK_RANGE = 170
const LOCK_WIDTH = 0.45 -- cosine of the widest angle off to the side
const MISSILE_RADIUS = 10

const EDGE_SHARE = 0.5 -- of the damage, at the rim of a blast
const BLAST_PUSH = 26
const BLAST_LIFT = 30
const BLAST_STUN_SECONDS = 0.9

type Ultimate = {
	Id: string,
	ReloadSeconds: number,
	-- Returns false when there is nowhere for it to go, which costs nothing.
	Use: (player: Player?, chassis: BasePart, amount: number) -> boolean,
}

local Module = {}

local function isSafe(position: Vector3): boolean
	return HillLayout.findHaven(position) ~= nil or HillLayout.isSafeAtTop(position)
end

local function isShielded(runner: RunnerServerService.Runner): boolean
	return runner.DodgingUntil > workspace:GetServerTimeNow()
end

-- Never enough for a healthy runner, but it finishes off a hurt one.
local function blast(position: Vector3, radius: number, damage: number, byPlayer: Player?)
	ReplicatedStorage.Remotes.Effect:FireAllClients("RocketBlast", position)
	for _, runner in RunnerServerService:GetAlive() do
		local offset = runner.Root.Position - position
		if offset.Magnitude > radius or isSafe(runner.Root.Position) then
			continue
		end
		local hurt = damage * (1 - offset.Magnitude / radius * (1 - EDGE_SHARE))
		local flat = offset * FLAT
		local away = if flat.Magnitude > 0.1 then flat.Unit else Vector3.zAxis
		if RunnerServerService:GetHealth(runner) <= hurt then
			RunnerServerService:KnockOut(runner, away, byPlayer)
		else
			RunnerServerService:Damage(runner, hurt)
			RunnerServerService:Topple(
				runner,
				away * BLAST_PUSH + Vector3.yAxis * BLAST_LIFT,
				BLAST_STUN_SECONDS
			)
		end
	end
end

-- Everybody in the blast flies off, and whoever stepped on the mine always does.
local function blowMine(position: Vector3, stepped: BasePart, radius: number, byPlayer: Player?)
	ReplicatedStorage.Remotes.Effect:FireAllClients("RocketBlast", position)
	for _, runner in RunnerServerService:GetAlive() do
		local offset = runner.Root.Position - position
		local isCaught = runner.Root == stepped
			or (offset.Magnitude <= radius and not isShielded(runner))
		if isCaught and not isSafe(runner.Root.Position) then
			local flat = offset * FLAT
			local away = if flat.Magnitude > 0.1 then flat.Unit else Vector3.zAxis
			RunnerServerService:KnockOut(runner, away, byPlayer)
		end
	end
end

-- Returns open ground some way off from the truck, short of any wall.
local function findLanding(chassis: BasePart, throw: Vector3): CFrame?
	local hill = workspace:FindFirstChild("Hill")
	if not hill then
		return nil
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { hill }
	params.RespectCanCollide = true
	local under = workspace:Raycast(chassis.Position, Vector3.yAxis * -30, params)
	if not under then
		return nil
	end
	local along = throw - under.Normal * throw:Dot(under.Normal)
	local from = under.Position + Vector3.yAxis * THROW_CLEARANCE
	for _, share in THROW_SHARES do
		local reach = along * share
		if workspace:Raycast(from, reach, params) then
			continue
		end
		local hit = workspace:Raycast(from + reach, Vector3.yAxis * -THROW_CLEARANCE * 3, params)
		if
			hit
			and hit.Normal.Y > FLATTEST
			and math.abs(hit.Position.Y - under.Position.Y - reach.Y) < MOST_STEP
			and not isSafe(hit.Position)
		then
			local up = hit.Normal
			return CFrame.fromMatrix(hit.Position, up:Cross(Vector3.zAxis).Unit, up)
		end
	end
	return nil
end

local function layMines(player: Player?, chassis: BasePart, radius: number): boolean
	local forward = chassis.CFrame.LookVector * FLAT
	if forward.Magnitude < 0.1 then
		return false
	end
	local facing = CFrame.lookAlong(Vector3.zero, forward.Unit)
	local laid = 0
	for _, landing in MineRules.getLandings(math.random) do
		local ground = findLanding(chassis, facing * landing)
		if ground then
			MineServerService:Lay(
				chassis.Position + Vector3.yAxis * chassis.Size.Y / 2,
				ground,
				laid * MineRules.TossGap,
				MINE_SECONDS,
				function(position, stepped)
					blowMine(position, stepped, radius, player)
				end
			)
			laid += 1
		end
	end
	if laid > 0 then
		ReplicatedStorage.Remotes.Effect:FireAllClients("MinesOut", chassis.Position)
	end
	return laid > 0
end

local function findTarget(origin: Vector3, forward: Vector3): BasePart?
	local best = LOCK_RANGE
	local found: BasePart? = nil
	for _, runner in RunnerServerService:GetAlive() do
		local offset = (runner.Root.Position - origin) * FLAT
		if
			offset.Magnitude < best
			and offset.Magnitude > 0.1
			and offset.Unit:Dot(forward) > LOCK_WIDTH
			and not isSafe(runner.Root.Position)
		then
			best = offset.Magnitude
			found = runner.Root
		end
	end
	return found
end

local function fireMissile(player: Player?, chassis: BasePart, damage: number): boolean
	local forward = chassis.CFrame.LookVector * FLAT
	if forward.Magnitude < 0.1 then
		return false
	end
	local target = findTarget(chassis.Position, forward.Unit)
	if not target then
		return false
	end
	local muzzle = chassis.CFrame * Vector3.new(0, chassis.Size.Y / 2 + 1, -chassis.Size.Z / 2)
	MissileServerService:Fire(
		CFrame.lookAlong(muzzle, chassis.CFrame.LookVector),
		target,
		function(position)
			blast(position, MISSILE_RADIUS, damage, player)
		end
	)
	ReplicatedStorage.Remotes.Effect:FireAllClients("MissileFired", muzzle)
	return true
end

const ULTIMATES: { Ultimate } = {
	{
		Id = "Turbo",
		ReloadSeconds = 5,
		Use = function(_player, chassis, seconds)
			VehicleServerService:StartTurbo(seconds)
			ReplicatedStorage.Remotes.Effect:FireAllClients("Turbo", chassis.Position)
			return true
		end,
	},
	{ Id = "TripMines", ReloadSeconds = 30, Use = layMines },
	{ Id = "HomingMissile", ReloadSeconds = 30, Use = fireMissile },
}

-- No player means the driver is a bot, whose truck holds its skills.
local function useUltimate(player: Player?)
	local chassis = VehicleServerService:GetChassis()
	local owner = player or (chassis and chassis.Parent)
	if not chassis or not owner or not VehicleServerService:IsUltimateReady(player) then
		return
	end
	for _, ultimate in ULTIMATES do
		local amount = SkillServerService:GetAmount(owner, ultimate.Id)
		if amount > 0 then
			if ultimate.Use(player, chassis, amount) then
				VehicleServerService:StartUltimateReload(ultimate.ReloadSeconds)
			elseif player then
				ReplicatedStorage.Remotes.UltimateDenied:FireClient(player, ultimate.Id)
			end
			return
		end
	end
end

function Module:Init()
	MineServerService:SetWalkers(function()
		local roots: { BasePart } = {}
		for _, runner in RunnerServerService:GetAlive() do
			if not isSafe(runner.Root.Position) and not isShielded(runner) then
				table.insert(roots, runner.Root)
			end
		end
		return roots
	end)
	MissileServerService:SetChaseRule(function(target)
		return not isSafe(target.Position)
	end)
	VehicleServerService:SetUltimate(useUltimate)
	ReplicatedStorage.Remotes.DriverUltimate.OnServerEvent:Connect(function(player: Player)
		useUltimate(player)
	end)
end

return Module
