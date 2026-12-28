--!strict

const ReplicatedStorage = game:GetService("ReplicatedStorage")

const HillCourse = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/HillSystem/SystemPackage/HillCourse"
)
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

const MINES_AHEAD = 36 -- studs, so a driver sees the wires go up
const MINE_SECONDS = 14
const LOWEST_MINE = 10 -- studs up the slope
const MINE_ROOM = 12 -- studs of road kept clear below the finish
const MINE_RADIUS = 7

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
const MINES_OFF_TERRACE = HillCourse.TerraceDepth / 2 + 3

local Module = {}

local function isSafe(position: Vector3): boolean
	return HillLayout.findHaven(position) ~= nil or HillLayout.isSafeAtTop(position)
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

local function layMines(player: Player?, chassis: BasePart, damage: number): boolean
	local spot = HillLayout.toHill(chassis.Position)
	local isUphill = chassis.CFrame.LookVector.Z < 0
	local distance = spot.Z + (if isUphill then MINES_AHEAD else -MINES_AHEAD)
	if
		not HillLayout.isOnRamp(chassis.Position)
		or distance < LOWEST_MINE
		or distance > HillLayout.RampLength - MINE_ROOM
	then
		return false
	end
	local reach = HillLayout.getRampWidth() / 2 - MineRules.Spacing * 1.5
	local middle = math.clamp(spot.X, -reach, reach)
	-- Short of a row of houses rather than inside it.
	for _, terrace in HillCourse.getCurrent().Terraces do
		if math.abs(distance - terrace.Distance) < MINES_OFF_TERRACE then
			distance = terrace.Distance + (if isUphill then -1 else 1) * MINES_OFF_TERRACE
		end
	end
	for index = -1, 1 do
		local position = HillLayout.toWorld(middle + index * MineRules.Spacing, 0, distance)
		MineServerService:Lay(
			chassis.CFrame,
			CFrame.new(position) * HillLayout.HillCFrame.Rotation,
			MINE_SECONDS,
			function(root)
				blast(root.Position, MINE_RADIUS, damage, player)
			end
		)
	end
	ReplicatedStorage.Remotes.Effect:FireAllClients("MinesOut", chassis.Position)
	return true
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
			if not isSafe(runner.Root.Position) then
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
