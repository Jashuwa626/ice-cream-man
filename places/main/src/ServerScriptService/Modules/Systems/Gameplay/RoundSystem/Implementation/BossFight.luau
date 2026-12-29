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
const HillCourse = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/HillSystem/SystemPackage/HillCourse"
)
const HillLayout = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/HillSystem/SystemPackage/HillLayout"
)
const HillServerService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/HillSystem/SystemPackage/HillServerService"
)
const PickupServerService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/PickupSystem/SystemPackage/PickupServerService"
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
const SAFE_AFTER_ENTRANCE = 1.5
-- A head start inside, before the truck can follow.
const GATE_SECONDS = 2
-- A health pack turns up this often, while fewer than two are waiting.
const PACK_SECONDS = 18
const MOST_PACKS = 2
-- Studs across, and studs from the crest: in the open between the pillars.
const PACK_SPOTS = {
	Vector2.new(-86, -84),
	Vector2.new(86, -84),
	Vector2.new(-28, -66),
	Vector2.new(28, -66),
}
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

local function dropPacksAsync(startVersion: number)
	local packs: { [Vector2]: BasePart? } = {}
	while true do
		task.wait(PACK_SECONDS)
		if startVersion ~= version or BossServerService:GetStage() ~= "Fighting" then
			return
		end
		local free: { Vector2 } = {}
		for _, spot in PACK_SPOTS do
			local pack = packs[spot]
			if not pack or not PickupServerService:IsWaiting(pack) then
				table.insert(free, spot)
			end
		end
		if #PACK_SPOTS - #free < MOST_PACKS then
			local spot = free[math.random(#free)]
			local position = HillLayout.CrestPosition + Vector3.new(spot.X, 0, spot.Y)
			packs[spot] = PickupServerService:Place("Heal", position)
			ReplicatedStorage.Remotes.Effect:FireAllClients("Heal", position)
		end
	end
end

local function shieldEverybody(seconds: number)
	for _, runner in RunnerServerService:GetAlive() do
		RunnerServerService:Shield(runner, seconds)
	end
end

local function getChallenge(mapId: string): number
	return HillCourse.getChallenge(HillCourse.get(mapId), HillLayout.RampLength)
end

--[[
	Returns how long everything takes from when a map's boss wakes up until the driver
	wins.
]]
function Module.getSeconds(mapId: string): number
	return BossRules.EntranceSeconds + BossRules.getFightSeconds(getChallenge(mapId))
end

--[[
	Has a map's boss show off to whoever is inside, then starts the fight. The truck and
	everybody still on the hill carry on meanwhile, and the castle opens to the truck
	right after.
]]
function Module.start(mapId: string)
	local hill = workspace:FindFirstChild("Hill")
	if not hill then
		return
	end
	version += 1
	local boss = BossCatalog.get(mapId)
	local body: { Vector2 } = {}
	for _, ball in boss.Rig.Body do
		table.insert(body, ball * BossRules.Scale)
	end
	local startVersion = version
	table.clear(hurtAt)
	local audience: { Runner } = {}
	for _, runner in RunnerServerService:GetAlive() do
		if HillLayout.hasCrossed(runner.Root.Position) then
			table.insert(audience, runner)
			RunnerServerService:Shield(runner, BossRules.EntranceSeconds + SAFE_AFTER_ENTRANCE)
			RunnerServerService:SetFrozen(runner, true)
			runner.Character:SetAttribute("IsInAudience", true)
		end
	end
	BossServerService:Wake({
		Map = hill,
		Boss = HillLayout.ThronePosition
			+ Vector3.yAxis * BossRules.getSeat(boss.Rig) * BossRules.Scale,
		Center = HillLayout.CrestPosition - Vector3.zAxis * HillLayout.SummitDepth / 2,
		HalfWidth = HillLayout.SummitWidth / 2,
		HalfDepth = HillLayout.SummitDepth / 2,
		Body = body,
		Challenge = getChallenge(mapId),
		Moves = boss.Moves,
		GetVictims = getVictims,
		CanStand = canStand,
	}, boss.Name, RunnerServerService:CountPlayers())
	local state = ReplicatedStorage.RoundState
	local opensIn = BossRules.EntranceSeconds + GATE_SECONDS
	state:SetAttribute("CastleOpensAt", workspace:GetServerTimeNow() + opensIn)
	task.delay(opensIn, function()
		if startVersion == version then
			HillServerService:SetArenaOpen(true)
			state:SetAttribute("CastleOpensAt", nil)
		end
	end)
	task.delay(BossRules.EntranceSeconds, function()
		for _, runner in audience do
			RunnerServerService:SetFrozen(runner, false)
			runner.Character:SetAttribute("IsInAudience", nil)
		end
		if startVersion ~= version then
			return
		end
		BossServerService:Fight()
		dropPacksAsync(startVersion)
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

function Module.stopAttacks()
	BossServerService:StopAttacking()
end

function Module.clear()
	version += 1
	ReplicatedStorage.RoundState:SetAttribute("CastleOpensAt", nil)
	BossServerService:Clear()
end

--[[
	Keeps everybody safe from the moment a boss falls, and calls a handler then.
	Call it once.
]]
function Module.watch(onWon: () -> ())
	BossServerService:OnDefeated(function()
		onWon()
		shieldEverybody(VICTORY_SHIELD_SECONDS)
	end)
end

return Module
