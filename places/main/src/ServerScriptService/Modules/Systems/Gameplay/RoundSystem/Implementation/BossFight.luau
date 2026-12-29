--!strict

const ReplicatedStorage = game:GetService("ReplicatedStorage")

const BossCatalog = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/BossSystem/Implementation/BossCatalog"
)
const BossRules =
	require("@game/ServerScriptService/Modules/Systems/Gameplay/BossSystem/SystemPackage/BossRules")
const BossServerService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/BossSystem/SystemPackage/BossServerService"
)
const HillLayout = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/HillSystem/SystemPackage/HillLayout"
)
const HillServerService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/HillSystem/SystemPackage/HillServerService"
)
const RunnerServerService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/RunnerSystem/SystemPackage/RunnerServerService"
)
const VehicleServerService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/VehicleSystem/SystemPackage/VehicleServerService"
)

type Runner = RunnerServerService.Runner

-- One attack at most hurts somebody this often.
const HURT_COOLDOWN = 1.1
const SAFE_AFTER_RISE = 1.5
const VICTORY_SHIELD_SECONDS = 60
-- A truck this near knocks a fallen cone over.
const CONE_SMASH_DISTANCE = 13

local Module = {}

local version = 0
local hurtAt: { [Runner]: number? } = {}

local function hurt(runner: Runner, damage: number, from: Vector3)
	local now = os.clock()
	local isDodging = runner.DodgingUntil > workspace:GetServerTimeNow()
	if isDodging or now - (hurtAt[runner] or 0) < HURT_COOLDOWN then
		return
	end
	hurtAt[runner] = now
	local away = (runner.Root.Position - from) * Vector3.new(1, 0, 1)
	local direction = if away.Magnitude > 0.1 then away.Unit else Vector3.zAxis
	if damage >= RunnerServerService:GetHealth(runner) then
		RunnerServerService:KnockOut(runner, direction, nil)
		return
	end
	RunnerServerService:Damage(runner, damage)
	RunnerServerService:Launch(runner, direction * 24 + Vector3.yAxis * 30)
	ReplicatedStorage.Remotes.Effect:FireAllClients("Hit", runner.Root.Position)
end

local function getVictims(): { BossServerService.Victim }
	local victims: { BossServerService.Victim } = {}
	for _, runner in RunnerServerService:GetAlive() do
		if HillLayout.hasCrossed(runner.Root.Position) then
			table.insert(victims, {
				Position = runner.Root.Position,
				Velocity = runner.Root.AssemblyLinearVelocity,
				Hurt = function(damage, from)
					hurt(runner, damage, from)
				end,
			})
		end
	end
	return victims
end

local function canStand(spot: Vector3): boolean
	local chassis = VehicleServerService:GetChassis()
	return chassis == nil
		or ((chassis.Position - spot) * Vector3.new(1, 0, 1)).Magnitude > CONE_SMASH_DISTANCE
end

local function shieldEverybody(seconds: number)
	for _, runner in RunnerServerService:GetAlive() do
		RunnerServerService:Shield(runner, seconds)
	end
end

--[[
	Wakes a map's boss up while everybody is held still, then opens the castle and
	starts the fight.
]]
function Module.start(mapId: string)
	local hill = workspace:FindFirstChild("Hill")
	if not hill then
		return
	end
	version += 1
	local boss = BossCatalog.get(mapId)
	local isSculpted = ReplicatedStorage:FindFirstChild("BossModels") ~= nil
	local startVersion = version
	table.clear(hurtAt)
	shieldEverybody(BossRules.RiseSeconds + SAFE_AFTER_RISE)
	RunnerServerService:SetPlayersFrozen(true)
	VehicleServerService:Hold()
	BossServerService:Wake({
		Map = hill,
		Boss = HillLayout.BossPosition,
		Center = HillLayout.CrestPosition - Vector3.zAxis * HillLayout.SummitDepth / 2,
		HalfWidth = HillLayout.SummitWidth / 2,
		HalfDepth = HillLayout.SummitDepth / 2,
		Body = if isSculpted then boss.Rig.Body else nil,
		GetVictims = getVictims,
		CanStand = canStand,
	}, boss.Name, #RunnerServerService:GetAlive())
	task.delay(BossRules.RiseSeconds, function()
		if startVersion ~= version then
			return
		end
		HillServerService:SetArenaOpen(true)
		RunnerServerService:SetPlayersFrozen(false)
		VehicleServerService:Release()
		BossServerService:Fight()
	end)
end

function Module.isAwake(): boolean
	return BossServerService:GetStage() ~= nil
end

function Module.isFighting(): boolean
	return BossServerService:GetStage() == "Fighting"
end

--[[
	Whether the boss is beaten, and only the Golden Scoop is left to take.
]]
function Module.isWon(): boolean
	local stage = BossServerService:GetStage()
	return stage == "Falling" or stage == "Scoop"
end

--[[
	Returns who takes the Golden Scoop: the first to reach it, or after a while the
	nearest one, players first.
]]
function Module.findScoopHolder(): Runner?
	local state = ReplicatedStorage.RoundState
	local stageAt = state:GetAttribute("BossStageAt")
	if BossServerService:GetStage() ~= "Scoop" or typeof(stageAt) ~= "number" then
		return nil
	end
	local isLate = workspace:GetServerTimeNow() - stageAt > BossRules.ScoopSeconds
	local best: Runner? = nil
	local bestCost = if isLate then math.huge else BossRules.ScoopReach
	for _, runner in RunnerServerService:GetAlive() do
		local cost = (runner.Root.Position - HillLayout.GoalPosition).Magnitude
		if isLate and not runner.Player then
			cost += 10000
		end
		if cost < bestCost then
			best = runner
			bestCost = cost
		end
	end
	return best
end

function Module.clear()
	version += 1
	BossServerService:Clear()
end

--[[
	Keeps everybody safe from the moment a boss falls. Call it once.
]]
function Module.watch()
	BossServerService:OnDefeated(function()
		VehicleServerService:Hold()
		shieldEverybody(VICTORY_SHIELD_SECONDS)
	end)
end

return Module
