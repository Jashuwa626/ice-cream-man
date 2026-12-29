--!strict

const PathfindingService = game:GetService("PathfindingService")
const Players = game:GetService("Players")
const RunService = game:GetService("RunService")

const BotDriver = require("./BotDriver")
const BotProfiles = require("./BotProfiles")
const BotWardrobe = require("./BotWardrobe")
const BotWarmup = require("./BotWarmup")
const HillCourse = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/HillSystem/SystemPackage/HillCourse"
)
const HillLayout = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/HillSystem/SystemPackage/HillLayout"
)
const VehicleCatalog = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/VehicleSystem/SystemPackage/VehicleCatalog"
)

-- What a bot reads from the runner it plays, and from its teammates.
export type BotRunner = {
	Character: Model,
	Humanoid: Humanoid,
	Root: BasePart,
	Player: Player?,
	IsAlive: boolean,
	HammerCharges: number,
	Bananas: number,
	HasLauncher: boolean,
}

export type BotWorld = {
	AddRunner: (character: Model) -> BotRunner?,
	-- Whether the match has yet to start.
	IsWaiting: () -> boolean,
	GetRunners: () -> { BotRunner },
	GetChassis: () -> BasePart?,
	-- The nearest one from a position.
	FindPickup: (kind: string, from: Vector3) -> Vector3?,
	IsPowered: (runner: BotRunner) -> boolean,
	Act: (runner: BotRunner, action: string, direction: Vector3) -> (),
	-- Uses whatever is in its hands. Returns whether that is faster than a launcher.
	Shoot: (runner: BotRunner, direction: Vector3) -> boolean,
	-- The ground under every trip wire, which runs along its X axis.
	GetMines: () -> { CFrame },
	-- Sets a truck that is stuck back on the road beside it.
	UnstickTruck: () -> (),
	-- Gives a new bot its skills and maybe a pet, before it becomes a runner.
	Prepare: (character: Model, skillPoints: number) -> (),
	-- Gives a truck's driver skills and returns the stats they make.
	TuneTruck: (
		truck: Model,
		stats: VehicleCatalog.VehicleStats,
		skillPoints: number
	) -> VehicleCatalog.VehicleStats,
	-- The ultimate that is ready to use, if any.
	GetUltimate: (runner: BotRunner) -> string?,
	GetDriverUltimate: () -> string?,
	UseDriverUltimate: () -> (),
	-- Where the boss is in its fight, or nil while it sleeps.
	GetBossStage: () -> string?,
	-- The way out of whatever the boss is about to drop on a position.
	GetEscape: (position: Vector3) -> Vector3?,
}

type Bot = {
	Runner: BotRunner,
	Skill: BotProfiles.Skill,
	Role: BotProfiles.Role,
	IsHunting: boolean, -- made it to the top and is after the driver
	Path: { Vector3 },
	CubbyIndex: number, -- 0 at the base, one past the last cubby at the goal
	NextIndex: number, -- the haven it is on its way to
	ShelteredSince: number,
	Patience: number,
	WillDodge: boolean,
	DodgeTo: Vector3?, -- where it is stepping out of the truck's way
	DodgesUntil: number,
	TakesTrail: boolean, -- leaves its haven by the back way next
	MouthDistance: number?, -- up the slope to the trail mouth it waits at
	MovedAt: number,
	Goal: Vector3?, -- where it is walking, and the nearest it has been to that
	NearestToGoal: number,
	SnagCount: number,
	Way: { Vector3 }, -- around whatever it got stuck on
	Pace: number, -- seconds it means to take for the whole hill
	WeavesUntil: number,
	WeaveSide: number,
	FiresAt: number, -- its next rocket at the boss
	-- Its habits, so no two bots play alike.
	Warmup: BotWarmup.BotWarmup?, -- until the match starts
	StartsAt: number, -- when it reacts to the start
	Reaction: number,
	Lane: number, -- how far beside the middle it likes to run
	FidgetsAt: number,
	RunTrack: AnimationTrack,
	JumpTrack: AnimationTrack,
}

const THINK_SECONDS = 0.1
const ARRIVE_DISTANCE = 2.5
const RUNNER_SPEED = 14
const TRUCK_SPEED = 48
const TRUCK_TURN_SECONDS = 3
-- How long past its patience a bot lets a parked truck block the way.
const PARKED_PATIENCE = 6
const TRAIL_CHANCE = 0.45
-- Seconds before contact a dodging bot steps aside, and how far.
const DODGE_TIME = 1.1
const DODGE_STEP = 11
const DODGE_SECONDS = 0.7
const MINE_NOTICE = 11 -- studs
const MINE_BERTH = 4.5
const MINE_DETOUR = 7
const HAMMER_RANGE = 20
const BANANA_NEAR = 30
const BANANA_FAR = 110
const ROCKET_SPEED = 135
const ROCKET_RANGE = 330
-- How near a hunting bot wants to get, and how much more often than its skill
-- says it shoots, since ending the game is the point.
const CLOSE_RANGE = 75
const HURT_SHARE = 0.55 -- of full health, to go for a pack in the arena
-- What is left of the wait between shots with a weapon that attacks more often.
const QUICK_WAIT_SHARE = 0.35
const HUNT_FIRE_SHARE = 1.2
-- How often a shot goes at a truck nearby instead of at the boss.
const BOSS_TRUCK_SHARE = 0.15
const DANGER_DISTANCE = 70
const DANGER_SPEED = 14
const COVER_DISTANCE = 26
const SNAG_SECONDS = 0.6
const SIDESTEP = 7
const WAY_AGENT = { AgentRadius = 1.6, AgentHeight = 5, AgentCanJump = false }
-- Seconds in one haven: to keep to its pace, before it goes at the first gap, and
-- before it goes whatever the truck does.
const PACED_STAY = 3.5
const LONG_STAY = 5
const LONGEST_STAY = 9
const CLEAR_DISTANCE = 45
const HUNTER_PACE = NumberRange.new(62, 88)
const STRAGGLER_PACE = NumberRange.new(85, 125)
-- Hunters accept a tighter gap in front of the truck than their skill would.
const HUNTER_CAUTION_SHARE = 0.75
const HUNTER_PATIENCE = NumberRange.new(0.3, 1.5)
const STRAGGLER_PATIENCE_SHARE = 1.5
const RUN_ANIMATION = "rbxassetid://507767714"
const IDLE_ANIMATION = "rbxassetid://507766388"
const JUMP_ANIMATION = "rbxassetid://507765000"
const REACTION_SECONDS = NumberRange.new(0.05, 1.1)
const FIDGET_SECONDS = NumberRange.new(0.7, 3.2)
const WIDEST_LANE = 2 -- still fits through a door
-- On a longer run a bot drifts across the road on the way.
const DRIFT_DISTANCE = 30
const DRIFT_ACROSS = 24
const PUSH_REACH = 7
const PUSH_FACING = 0.6 -- cosine of the widest angle off to the side
-- Bots only shove each other and players in the race for first place, up here.
const PUSH_FROM_SHARE = 0.7
-- When a bot driver reaches for each ultimate: how far off its prey is, and the
-- cosine of the widest angle to it.
const DRIVER_MOMENTS: { [string]: { Range: NumberRange, Facing: number }? } = {
	Turbo = { Range = NumberRange.new(25, 100), Facing = 0.95 },
	TripMines = { Range = NumberRange.new(10, 45), Facing = -1 },
	HomingMissile = { Range = NumberRange.new(30, 150), Facing = 0.6 },
}

local Module = {}

local botWorld: BotWorld? = nil
local bots: { Bot } = {}
local random = Random.new()

-- Skills come from shuffled decks. The driver keeps its own, which lasts from
-- round to round, so easy and hard drivers take turns.
local runnerDeck: { BotProfiles.SkillName } = {}
local driverDeck: { BotProfiles.SkillName } = {}
local roleDeck: { BotProfiles.Role } = {}
local favoriteDeck: { BotWarmup.Activity } = {}
-- Two for each thing in the way between two havens.
const MOST_STEPS = 4

-- Kept between rounds on purpose.
local closet: BotWardrobe.Closet = {}
local takenNames: { [string]: boolean? } = {}
local driverSkill = BotProfiles.Skills["Regular" :: BotProfiles.SkillName]
local driver = BotDriver.new(driverSkill)

local function getFlatDistance(from: Vector3, to: Vector3): number
	return ((from - to) * Vector3.new(1, 0, 1)).Magnitude
end

local function getInside(index: number, lane: number): Vector3
	return HillLayout.getShopFront(HillLayout.getCubbies()[index]) * Vector3.new(lane, 3, 7)
end

local function getDoor(index: number, lane: number): Vector3
	return HillLayout.getShopFront(HillLayout.getCubbies()[index]) * Vector3.new(lane, 3, -4)
end

-- Two havens can face each other, and then a bot picks either and skips the other.
local function pickNext(index: number): number
	local cubbies = HillLayout.getCubbies()
	local from = if index > 0 then cubbies[index].Distance else 0
	for candidate = index + 1, #cubbies do
		if cubbies[candidate].Distance > from then
			local after = cubbies[candidate + 1]
			local hasTwin = after ~= nil and after.Distance == cubbies[candidate].Distance
			return if hasTwin then candidate + random:NextInteger(0, 1) else candidate
		end
	end
	return #cubbies + 1
end

-- Where a runner goes next on the way to a goal, around whatever the road has in
-- the middle of it. Both are in hill space.
local function getStep(from: Vector3, goal: Vector3): Vector3
	local course = HillCourse.getCurrent()
	if #course.Terraces > 0 then
		return HillCourse.getWayThroughTerraces(course, from, goal, "Runner")
	end
	return HillCourse.getWayAroundIsland(course, from, goal)
end

-- A spot off the straight line, so bots on the same trip spread over the road.
local function pickDetour(from: Vector3, goal: Vector3): Vector3?
	if math.abs(goal.Z - from.Z) < DRIFT_DISTANCE then
		return nil
	end
	local spot = from:Lerp(goal, random:NextNumber(0.35, 0.65))
	local edge = HillLayout.getRoadWidth() / 2 - 5
	local across = spot.X + random:NextNumber(-DRIFT_ACROSS, DRIFT_ACROSS)
	spot = Vector3.new(math.clamp(across, -edge, edge), 0, spot.Z)
	local course = HillCourse.getCurrent()
	local isBlocked = HillCourse.isInBed(course, spot.X, spot.Z, 3)
		or HillCourse.isInTerrace(course, spot.X, spot.Z, 2)
		or #course.Obstacles > 0 and HillCourse.getWayAroundIsland(course, from, spot) ~= spot
	return if isBlocked then nil else HillLayout.toWorld(spot.X, 3, spot.Z)
end

local function getPathToNext(bot: Bot): { Vector3 }
	local cubbies = HillLayout.getCubbies()
	local path: { Vector3 } = {}
	if bot.CubbyIndex > 0 and not bot.MouthDistance then
		table.insert(path, getDoor(bot.CubbyIndex, bot.Lane))
	elseif bot.MouthDistance then
		local cubby = cubbies[bot.CubbyIndex]
		local across = cubby.Side * (HillLayout.getRampWidth() / 2 - 4)
		table.insert(path, HillLayout.toWorld(across, 3, bot.MouthDistance))
	end
	bot.NextIndex = pickNext(bot.CubbyIndex)
	if bot.NextIndex <= #cubbies then
		local door = getDoor(bot.NextIndex, bot.Lane)
		local goal = HillLayout.toHill(door)
		local from = HillLayout.toHill(path[1] or bot.Runner.Root.Position)
		for _ = 1, MOST_STEPS do
			local step = getStep(from, goal)
			if step == goal then
				break
			end
			table.insert(path, HillLayout.toWorld(step.X, 3, step.Z))
			from = step
		end
		local detour = pickDetour(from, goal)
		if detour then
			table.insert(path, detour)
		end
		table.insert(path, door)
		table.insert(path, getInside(bot.NextIndex, bot.Lane))
	else
		table.insert(path, HillLayout.toWorld(0, 3, HillLayout.RampLength))
		table.insert(path, HillLayout.CrestPosition + Vector3.new(0, 3, -10))
	end
	return path
end

-- Around the counter, out the back, and along one of the trails to the road.
local function getTrailPath(index: number): ({ Vector3 }, number)
	local cubby = HillLayout.getCubbies()[index]
	local path: { Vector3 } = {}
	local front = HillLayout.getShopFront(cubby)
	for _, z in { 10, HillLayout.getHavenDepth(cubby) + 3 } do
		table.insert(path, front * Vector3.new(HillLayout.getBackExitX(cubby), 3, z))
	end
	local landing = HillLayout.getLanding(cubby)
	table.insert(path, HillLayout.toWorld(landing[2].X, 3, landing[2].Z))
	local trails = HillLayout.getTrails(cubby)
	local trail = trails[random:NextInteger(1, #trails)]
	for corner = 1, #trail, 2 do
		local spot = trail[corner]
		local across = if corner == #trail then spot.X + cubby.Side * 6 else spot.X
		table.insert(path, HillLayout.toWorld(across, 3, spot.Z))
	end
	return path, trail[#trail].Z
end

-- From here on nobody dawdles in a haven.
local function isBossAwake(): boolean
	return botWorld ~= nil and botWorld.GetBossStage() ~= nil
end

--[[
	Estimates whether the truck stays away long enough to reach the end of a
	path. Waiting bots grow bolder, so a parked truck can't stall them forever.
]]
local function isSafe(bot: Bot, destination: Vector3, chassis: BasePart?): boolean
	if not chassis then
		return true
	end
	local from = HillLayout.toHill(bot.Runner.Root.Position).Z
	local to = HillLayout.toHill(destination).Z
	local truck = HillLayout.toHill(chassis.Position).Z
	local truckSpeed = HillLayout.toHill(chassis.Position + chassis.AssemblyLinearVelocity).Z
		- truck
	local nearest = math.clamp(truck, math.min(from, to), math.max(from, to))
	local distance = math.abs(truck - nearest)
	local seconds = distance / TRUCK_SPEED
	if (nearest - truck) * truckSpeed < 0 then
		seconds = distance / TRUCK_SPEED + TRUCK_TURN_SECONDS
	end
	local needed = getFlatDistance(bot.Runner.Root.Position, destination) / RUNNER_SPEED
	local waited = os.clock() - bot.ShelteredSince
	local isNear = distance < CLEAR_DISTANCE and (nearest - truck) * truckSpeed > 0
	-- Everybody has a nerve of their own, or bots in one haven would leave as a group.
	local nerve = bot.Reaction * 2
	if waited > LONGEST_STAY + nerve or waited > LONG_STAY + nerve and not isNear then
		return true
	end
	if waited > bot.Patience + PARKED_PATIENCE and chassis.AssemblyLinearVelocity.Magnitude < 5 then
		return true
	end
	local caution = math.clamp(1 - (waited - bot.Patience) / 10, 0.5, 0.95)
	local share = if bot.Role == "Hunter" then HUNTER_CAUTION_SHARE else 1
	return distance > 20 and seconds > needed * caution * bot.Skill.Caution * share
end

local function drawPatience(role: BotProfiles.Role, skill: BotProfiles.Skill): number
	if role == "Hunter" or isBossAwake() then
		return random:NextNumber(HUNTER_PATIENCE.Min, HUNTER_PATIENCE.Max)
	end
	return random:NextNumber(skill.Patience.Min, skill.Patience.Max) * STRAGGLER_PATIENCE_SHARE
end

-- Whether a bot is early for how far up it is, so some climb fast and some slowly.
local function isAheadOfPace(bot: Bot): boolean
	if isBossAwake() then
		return false
	end
	local share = bot.CubbyIndex / #HillLayout.getCubbies()
	return os.clock() - bot.StartsAt < share * bot.Pace
end

-- At a haven's door a hunter runs right on to the next one when it can, without
-- stopping inside.
local function tryRunPast(bot: Bot, chassis: BasePart?): boolean
	local index = bot.NextIndex
	if
		isAheadOfPace(bot)
		or bot.Role ~= "Hunter"
		or #bot.Path ~= 1
		or index > #HillLayout.getCubbies()
	then
		return false
	end
	local from = bot.CubbyIndex
	local mouth = bot.MouthDistance
	bot.CubbyIndex = index
	bot.MouthDistance = nil
	bot.ShelteredSince = os.clock()
	local path = getPathToNext(bot)
	if isSafe(bot, path[#path], chassis) then
		bot.Path = path
		return true
	end
	bot.CubbyIndex = from
	bot.MouthDistance = mouth
	bot.NextIndex = index
	return false
end

local function startDodge(bot: Bot, spot: Vector3)
	bot.DodgeTo = spot
	bot.DodgesUntil = os.clock() + DODGE_SECONDS
end

local function reactToTruck(bot: Bot, chassis: BasePart)
	assert(botWorld, "SetWorld must run first")
	local runner = bot.Runner
	local offset = runner.Root.Position - chassis.Position
	local distance = offset.Magnitude

	local approach = chassis.AssemblyLinearVelocity:Dot(offset.Unit)
	if approach < 15 then
		-- Decided once per pass, or every think tick would roll again.
		bot.WillDodge = random:NextNumber() < bot.Skill.DodgeChance
		return
	end
	if distance < HAMMER_RANGE and runner.HammerCharges > 0 then
		botWorld.Act(runner, "Attack", -offset.Unit)
	elseif bot.WillDodge and (distance - chassis.Size.Z / 2) / approach < DODGE_TIME then
		-- Off to the side it is already on, or the other one if a wall is there.
		local right = chassis.CFrame.RightVector * Vector3.new(1, 0, 1)
		local side = if offset:Dot(right) < 0 then -1 else 1
		local step = right.Unit * side * DODGE_STEP
		local across = HillLayout.toHill(runner.Root.Position + step).X
		if math.abs(across) > HillLayout.getRampWidth() / 2 - 2 then
			step = -step
		end
		startDodge(bot, runner.Root.Position + step)
	end
end

-- Goes around a mine just ahead, unless this bot isn't looking.
local function avoidMines(bot: Bot)
	assert(botWorld, "SetWorld must run first")
	local position = bot.Runner.Root.Position
	local velocity = bot.Runner.Root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)
	if not bot.WillDodge or velocity.Magnitude < 1 then
		return
	end
	local heading = velocity.Unit
	for _, mine in botWorld.GetMines() do
		local offset = (mine.Position - position) * Vector3.new(1, 0, 1)
		local ahead = offset:Dot(heading)
		local across = offset - heading * ahead
		if ahead > 0 and ahead < MINE_NOTICE and across.Magnitude < MINE_BERTH then
			local side = if across.Magnitude > 0.1
				then -across.Unit
				else heading:Cross(Vector3.yAxis)
			local around = mine.Position + side * MINE_DETOUR
			if math.abs(HillLayout.toHill(around).X) > HillLayout.getRampWidth() / 2 - 1 then
				around = mine.Position - side * MINE_DETOUR
			end
			startDodge(bot, around)
			return
		end
	end
end

-- Bots toss peels at a truck that is on its way.
local function useBanana(bot: Bot, chassis: BasePart)
	assert(botWorld, "SetWorld must run first")
	local runner = bot.Runner
	local offset = chassis.Position - runner.Root.Position
	local approach = -chassis.AssemblyLinearVelocity:Dot(offset.Unit)
	local isComing = offset.Magnitude > BANANA_NEAR
		and offset.Magnitude < BANANA_FAR
		and approach > 25
	if isComing and runner.Bananas > 0 and random:NextNumber() < bot.Skill.BananaChance then
		botWorld.Act(runner, "Banana", offset.Unit)
	end
end

local function canSee(from: Vector3, target: BasePart): boolean
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { workspace:FindFirstChild("Hill") } :: { Instance }
	params.RespectCanCollide = true
	return workspace:Raycast(from, target.Position - from, params) == nil
end

-- Runners fit through what only stops trucks, which the path finder can't tell.
local function openTruckGuards()
	local hill = workspace:FindFirstChild("Hill")
	if not hill or hill:GetAttribute("HasOpenGuards") then
		return
	end
	hill:SetAttribute("HasOpenGuards", true)
	for _, part in hill:GetDescendants() do
		if part:IsA("BasePart") and part.CollisionGroup == "TruckGuard" then
			local modifier = Instance.new("PathfindingModifier")
			modifier.PassThrough = true
			modifier.Parent = part
		end
	end
end

local function findWayAsync(bot: Bot, goal: Vector3)
	openTruckGuards()
	local start = bot.Runner.Root.Position
	local path = PathfindingService:CreatePath(WAY_AGENT)
	-- Throws when the path finder is down.
	local hasRun = pcall(function()
		path:ComputeAsync(start, goal)
	end)
	if bot.Goal ~= goal then
		return
	end
	table.clear(bot.Way)
	if hasRun and path.Status == Enum.PathStatus.Success then
		for index, waypoint in path:GetWaypoints() do
			if index > 1 then
				table.insert(bot.Way, waypoint.Position)
			end
		end
	else
		local turn = CFrame.Angles(0, random:NextNumber(-math.pi, math.pi), 0)
		table.insert(bot.Way, start + turn.LookVector * SIDESTEP)
	end
end

-- Walks somewhere. A bot that gets no nearer finds a way around.
local function walkTo(bot: Bot, goal: Vector3)
	local runner = bot.Runner
	local position = runner.Root.Position
	local now = os.clock()
	local distance = getFlatDistance(position, goal)
	if not bot.Goal or getFlatDistance(bot.Goal, goal) > 4 then
		bot.Goal = goal
		bot.NearestToGoal = distance
		bot.MovedAt = now
		bot.SnagCount = 0
		table.clear(bot.Way)
	elseif distance < bot.NearestToGoal - 1 or distance < 3 then
		bot.NearestToGoal = distance
		bot.MovedAt = now
		bot.SnagCount = 0
	elseif now - bot.MovedAt > SNAG_SECONDS then
		bot.MovedAt = now
		bot.SnagCount += 1
		-- A way around takes it farther off at first, so it gets time to work.
		if bot.SnagCount % 5 == 1 then
			task.spawn(findWayAsync, bot, bot.Goal :: Vector3)
		end
	end
	while bot.Way[1] and getFlatDistance(position, bot.Way[1]) < 2 do
		table.remove(bot.Way, 1)
	end
	runner.Humanoid:MoveTo(bot.Way[1] or goal)
end

local function getHavenAt(position: Vector3): number?
	local index = HillLayout.findHaven(position)
	return if index and index <= #HillLayout.getCubbies() then index else nil
end

-- Walks along the road, out of a haven first and around one in the way.
local function walkRoad(bot: Bot, goal: Vector3)
	local position = bot.Runner.Root.Position
	local haven = getHavenAt(position)
	if haven then
		walkTo(bot, getDoor(haven, bot.Lane))
		return
	end
	local goalOnHill = HillLayout.toHill(goal)
	local around = getStep(HillLayout.toHill(position), goalOnHill)
	walkTo(bot, if around == goalOnHill then goal else HillLayout.toWorld(around.X, 3, around.Z))
end

local function shootAt(bot: Bot, target: Vector3, velocity: Vector3): boolean
	assert(botWorld, "SetWorld must run first")
	local eyes = bot.Runner.Root.Position + Vector3.yAxis * 2
	local offset = target - eyes
	local sloppiness = bot.Skill.RocketSloppiness
	local lead = velocity * (offset.Magnitude / ROCKET_SPEED)
	local wobble = CFrame.Angles(
		random:NextNumber(-sloppiness, sloppiness),
		random:NextNumber(-sloppiness, sloppiness),
		0
	)
	local aim = CFrame.lookAlong(Vector3.zero, offset + lead) * wobble
	return botWorld.Shoot(bot.Runner, aim.LookVector)
end

-- Whether a bot thinks of shooting the truck right now.
local function wantsTruckShot(bot: Bot): boolean
	return random:NextNumber() < bot.Skill.RocketChance * HUNT_FIRE_SHARE
end

-- Keeps a bot's launcher on the boss and fires it, whatever its feet are doing.
local function shootBoss(bot: Bot)
	assert(botWorld, "SetWorld must run first")
	local runner = bot.Runner
	local root = runner.Root
	local isAiming = runner.HasLauncher
		and botWorld.GetBossStage() == "Fighting"
		and HillLayout.hasCrossed(root.Position)
	runner.Humanoid.AutoRotate = not isAiming
	if not isAiming then
		return
	end
	-- One that was knocked over gets up first.
	if root.CFrame.UpVector.Y > 0.9 then
		local boss = HillLayout.BossPosition
		local level = Vector3.new(boss.X, root.Position.Y, boss.Z)
		root.CFrame = CFrame.lookAt(root.Position, level)
	end
	local now = os.clock()
	if now < bot.FiresAt then
		return
	end
	local chassis = botWorld.GetChassis()
	local isTruckNear = chassis and (chassis.Position - root.Position).Magnitude < CLOSE_RANGE
	local isQuick = false
	if chassis and isTruckNear and random:NextNumber() < BOSS_TRUCK_SHARE then
		isQuick = shootAt(bot, chassis.Position, chassis.AssemblyLinearVelocity)
	else
		isQuick = shootAt(bot, HillLayout.BossPosition, Vector3.zero)
	end
	local wait = bot.Skill.BossFireSeconds
	local share = if isQuick then QUICK_WAIT_SHARE else 1
	bot.FiresAt = now + random:NextNumber(wait.Min, wait.Max) * share
end

-- Out of the way of a truck that is coming: into a haven when one is close, or
-- else to the side of the road the truck is not on.
local function takeCover(bot: Bot, chassis: BasePart)
	local position = bot.Runner.Root.Position
	local nearest: number? = nil
	local nearestDistance = COVER_DISTANCE
	for index = 1, #HillLayout.getCubbies() do
		local distance = getFlatDistance(position, getDoor(index, bot.Lane))
		if distance < nearestDistance then
			nearest = index
			nearestDistance = distance
		end
	end
	if nearest then
		local isAtDoor = nearestDistance < ARRIVE_DISTANCE * 2 or getHavenAt(position) == nearest
		walkTo(bot, if isAtDoor then getInside(nearest, bot.Lane) else getDoor(nearest, bot.Lane))
		return
	end
	local spot = HillLayout.toHill(position)
	local side = if spot.X > HillLayout.toHill(chassis.Position).X then 1 else -1
	walkTo(bot, HillLayout.toWorld(side * (HillLayout.getRampWidth() / 2 - 4), 3, spot.Z))
end

-- Goes down the road after the target and keeps moving once it is in range.
local function closeIn(bot: Bot, target: BasePart, isVisible: boolean)
	local position = bot.Runner.Root.Position
	local spot = HillLayout.toHill(position)
	local quarry = HillLayout.toHill(target.Position)
	local across = HillLayout.getRampWidth() / 2 - 8
	if isVisible and (target.Position - position).Magnitude < CLOSE_RANGE then
		-- Weaving from side to side, so it is hard to run over.
		if os.clock() > bot.WeavesUntil then
			bot.WeavesUntil = os.clock() + random:NextNumber(0.9, 1.7)
			bot.WeaveSide = -bot.WeaveSide
		end
		walkRoad(bot, HillLayout.toWorld(bot.WeaveSide * across, 3, spot.Z))
		return
	end
	local side = if spot.Z >= quarry.Z then 1 else -1
	local distance = math.clamp(quarry.Z + side * CLOSE_RANGE * 0.6, 20, HillLayout.RampLength - 8)
	walkRoad(bot, HillLayout.toWorld(math.clamp(quarry.X, -across, across), 3, distance))
end

-- Keeps moving about the castle floor, out of the way of whatever comes down.
local function fightBoss(bot: Bot, stage: string)
	assert(botWorld, "SetWorld must run first")
	local runner = bot.Runner
	local humanoid = runner.Humanoid
	local position = runner.Root.Position
	if stage == "Entrance" then
		humanoid:MoveTo(position)
		return
	elseif stage == "Falling" or stage == "Scoop" then
		-- The prize is for a player, as long as one is left.
		for _, other in botWorld.GetRunners() do
			if other.Player then
				humanoid:MoveTo(position)
				return
			end
		end
		walkTo(bot, HillLayout.GoalPosition)
		return
	end
	local now = os.clock()
	if now > bot.WeavesUntil then
		bot.WeavesUntil = now + random:NextNumber(1.2, 2.6)
		-- Each think rolls again, so this is how fast they notice, too.
		local reach = Vector3.new(random:NextNumber(-78, 78), 0, random:NextNumber(-52, 52))
		bot.Path = { HillLayout.GoalPosition + reach }
	end
	local escape = botWorld.GetEscape(position)
	if escape and random:NextNumber() < bot.Skill.DodgeChance * 0.4 then
		bot.Path = { escape }
		bot.WeavesUntil = now + 0.9
	end
	local goal = bot.Path[1]
	if goal then
		walkTo(bot, goal)
	end
end

-- What a bot does from the finish line on: arm itself, go back down, and hunt
-- the driver. One that finds no launcher left goes along with its bananas.
local function hunt(bot: Bot)
	assert(botWorld, "SetWorld must run first")
	local runner = bot.Runner
	local position = runner.Root.Position
	local hasCrossed = HillLayout.hasCrossed(position)
	local chassis = botWorld.GetChassis()
	local isFighting = botWorld.GetBossStage() == "Fighting"
	if isFighting and hasCrossed and runner.HasLauncher and botWorld.GetEscape(position) then
		fightBoss(bot, "Fighting")
		return
	end
	local launcher = if runner.HasLauncher then nil else botWorld.FindPickup("Launcher", position)
	if launcher then
		table.clear(bot.Path)
		walkRoad(bot, launcher)
		return
	end
	local orb = botWorld.FindPickup("GoldenOrb", position)
	if orb and hasCrossed and runner.HasLauncher and not botWorld.IsPowered(runner) then
		walkTo(bot, orb)
		return
	end
	local stage = botWorld.GetBossStage()
	local pack = botWorld.FindPickup("Heal", position)
	local health = runner.Humanoid.Health / runner.Humanoid.MaxHealth
	if stage and pack and hasCrossed and HillLayout.hasCrossed(pack) and health < HURT_SHARE then
		walkTo(bot, pack)
		return
	end
	if stage and hasCrossed then
		fightBoss(bot, stage)
		return
	end
	local target = chassis
	if not target then
		return
	end

	local offset = target.Position - position
	local isVisible = offset.Magnitude < ROCKET_RANGE
		and canSee(position + Vector3.yAxis * 2, target)
	if isVisible and runner.HasLauncher then
		if wantsTruckShot(bot) then
			shootAt(bot, target.Position, target.AssemblyLinearVelocity)
		end
	elseif not runner.HasLauncher then
		useBanana(bot, target)
	end

	if not hasCrossed then
		local toBot = position - target.Position
		local approach = target.AssemblyLinearVelocity:Dot(toBot.Unit)
		if toBot.Magnitude < DANGER_DISTANCE and approach > DANGER_SPEED then
			table.clear(bot.Path)
			takeCover(bot, target)
			return
		end
	end
	table.clear(bot.Path)
	closeIn(bot, target, isVisible)
end

-- Nobody stands perfectly still in a hiding place.
local function fidget(bot: Bot)
	local now = os.clock()
	if now < bot.FidgetsAt or bot.CubbyIndex == 0 then
		return
	end
	bot.FidgetsAt = now + random:NextNumber(FIDGET_SECONDS.Min, FIDGET_SECONDS.Max)
	local humanoid = bot.Runner.Humanoid
	humanoid:MoveTo(getInside(bot.CubbyIndex, random:NextNumber(-3, 3)))
end

-- Messes about at the base. Returns whether the bot is still at it.
local function warmUp(bot: Bot): boolean
	assert(botWorld, "SetWorld must run first")
	local warmup = bot.Warmup
	if warmup and botWorld.IsWaiting() then
		local taken: { [BotWarmup.Activity]: boolean? } = {}
		local people: { BotWarmup.Person } = {}
		for _, runner in botWorld.GetRunners() do
			if runner.Player then
				table.insert(people, { Root = runner.Root, Humanoid = runner.Humanoid })
			end
		end
		for _, other in bots do
			local runner = other.Runner
			table.insert(
				people,
				{ Root = runner.Root, Humanoid = runner.Humanoid, Warmup = other.Warmup }
			)
			local activity = other.Warmup and other.Warmup.Activity
			if other ~= bot and activity then
				taken[activity :: BotWarmup.Activity] = true
			end
		end
		warmup:Update(people, taken)
		return true
	end
	if warmup then
		warmup:Stop()
		bot.Warmup = nil
		bot.StartsAt = os.clock() + bot.Reaction
		bot.ShelteredSince = os.clock() - random:NextNumber(5, 9) -- off right away
	end
	return os.clock() < bot.StartsAt
end

-- Whether somebody worth a shove is right in front of a bot.
local function hasPushTarget(bot: Bot): boolean
	assert(botWorld, "SetWorld must run first")
	local root = bot.Runner.Root
	local function isInReach(target: BasePart): boolean
		local offset = target.Position - root.Position
		return offset.Magnitude < PUSH_REACH
			and offset.Magnitude > 0.1
			and offset.Unit:Dot(root.CFrame.LookVector) > PUSH_FACING
	end
	local climb = HillLayout.toHill(root.Position).Z / HillLayout.RampLength
	if climb < PUSH_FROM_SHARE or bot.IsHunting then
		return false
	end
	for _, rival in botWorld.GetRunners() do
		if rival ~= bot.Runner and isInReach(rival.Root) then
			return true
		end
	end
	return false
end

local function useUltimate(bot: Bot)
	assert(botWorld, "SetWorld must run first")
	local runner = bot.Runner
	local ultimate = botWorld.GetUltimate(runner)
	if not ultimate or random:NextNumber() > bot.Skill.UltimateChance then
		return
	end
	local isRunning = runner.Root.AssemblyLinearVelocity.Magnitude > RUNNER_SPEED / 2
	if ultimate == "SpeedBurst" and isRunning or ultimate == "BigPush" and hasPushTarget(bot) then
		botWorld.Act(runner, "Ultimate", runner.Root.CFrame.LookVector)
	end
end

local function useDriverUltimate()
	local ultimate = botWorld and botWorld.GetDriverUltimate()
	local chassis = botWorld and botWorld.GetChassis()
	local moment = ultimate and DRIVER_MOMENTS[ultimate]
	if not botWorld or not chassis or not moment then
		return
	end
	if random:NextNumber() > driverSkill.UltimateChance then
		return
	end
	for _, runner in botWorld.GetRunners() do
		local offset = runner.Root.Position - chassis.Position
		local distance = offset.Magnitude
		if
			distance > moment.Range.Min
			and distance < moment.Range.Max
			and offset.Unit:Dot(chassis.CFrame.LookVector) > moment.Facing
			and not HillLayout.isSheltered(runner.Root.Position)
		then
			botWorld.UseDriverUltimate()
			return
		end
	end
end

local function think(bot: Bot)
	assert(botWorld, "SetWorld must run first")
	local runner = bot.Runner
	local position = runner.Root.Position
	local chassis = botWorld.GetChassis()
	shootBoss(bot)
	if chassis and not HillLayout.isSheltered(position) then
		if os.clock() > bot.DodgesUntil then
			avoidMines(bot)
			reactToTruck(bot, chassis)
		end
		useUltimate(bot)
		if bot.DodgeTo and os.clock() < bot.DodgesUntil then
			runner.Humanoid:MoveTo(bot.DodgeTo)
			return
		end
	end
	if runner.HasLauncher or bot.IsHunting or HillLayout.hasCrossed(position) then
		if not bot.IsHunting then
			bot.IsHunting = true
			table.clear(bot.Path)
		end
		hunt(bot)
		return
	end
	if chassis then
		useBanana(bot, chassis)
	end

	local target = bot.Path[1]
	if target then
		if getFlatDistance(position, target) > ARRIVE_DISTANCE then
			walkTo(bot, target)
			return
		end
		table.remove(bot.Path, 1)
		if tryRunPast(bot, chassis) then
			return
		end
		if #bot.Path == 0 then
			bot.ShelteredSince = os.clock()
			if bot.TakesTrail then
				bot.TakesTrail = false
				bot.Patience = random:NextNumber(1, 3)
				return
			end
			bot.CubbyIndex = bot.NextIndex
			bot.MouthDistance = nil
			local cubby = HillLayout.getCubbies()[bot.CubbyIndex]
			bot.TakesTrail = bot.Role == "Straggler"
				and cubby ~= nil
				and cubby.HasBackExit
				and random:NextNumber() < TRAIL_CHANCE
			bot.Patience = drawPatience(bot.Role, bot.Skill)
		end
		return
	end

	if bot.CubbyIndex > #HillLayout.getCubbies() then
		return
	end
	fidget(bot)
	if isAheadOfPace(bot) and os.clock() - bot.ShelteredSince < PACED_STAY then
		return
	end
	if bot.TakesTrail then
		if os.clock() - bot.ShelteredSince > bot.Patience then
			bot.Path, bot.MouthDistance = getTrailPath(bot.CubbyIndex)
		end
		return
	end
	local path = getPathToNext(bot)
	if isSafe(bot, path[#path], chassis) then
		bot.Path = path
	end
end

local function updateAnimation(bot: Bot)
	local track = bot.RunTrack
	local speed = (bot.Runner.Root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)).Magnitude
	local isInAir = bot.Runner.Humanoid.FloorMaterial == Enum.Material.Air
	if isInAir and not bot.JumpTrack.IsPlaying then
		bot.JumpTrack:Play(0.1)
	elseif not isInAir and bot.JumpTrack.IsPlaying then
		bot.JumpTrack:Stop(0.1)
	end
	if speed > 1 and not track.IsPlaying then
		track:Play(0.15)
	elseif speed <= 1 and track.IsPlaying then
		track:Stop(0.15)
	end
	track:AdjustSpeed(speed / 14)
end

local function onHeartbeat()
	for _, bot in bots do
		if bot.Runner.IsAlive then
			if not warmUp(bot) then
				think(bot)
			end
			updateAnimation(bot)
		end
	end
	useDriverUltimate()
end

local function findPrey(chassis: BasePart): Vector3?
	assert(botWorld, "SetWorld must run first")
	local best: Vector3? = nil
	local bestCost = math.huge
	for _, runner in botWorld.GetRunners() do
		local position = runner.Root.Position
		local vanishedUntil = runner.Character:GetAttribute("VanishedUntil")
		local isHidden = typeof(vanishedUntil) == "number"
			and vanishedUntil > workspace:GetServerTimeNow()
		if isHidden or HillLayout.isSheltered(position) then
			continue
		end
		local offset = position - chassis.Position
		local isBehind = offset:Dot(chassis.CFrame.LookVector) < 0
		local cost = offset.Magnitude + (if isBehind then 60 else 0)
		if cost < bestCost then
			best = position
				+ runner.Root.AssemblyLinearVelocity
					* math.min(offset.Magnitude / 70, 1)
					* driverSkill.Lead
			bestCost = cost
		end
	end
	return best
end

--[[
	Steers the truck for a bot driver: chase the nearest exposed runner, or
	patrol the ramp when everybody is hiding.
]]
function Module.getDriverInput(): BotDriver.DriveInput
	local chassis = botWorld and botWorld.GetChassis()
	if not botWorld or not chassis then
		return { Throttle = 0, Steer = 0, IsDrifting = false }
	end
	local input = driver:GetInput(chassis, findPrey(chassis))
	if driver:TakeSurrender() then
		botWorld.UnstickTruck()
	end
	return input
end

--[[
	Makes up a bot driver for the round and returns its name.
]]
function Module:PickDriver(): string
	local profile = BotProfiles.create(driverDeck, takenNames, random)
	driverSkill = BotProfiles.Skills[profile.Skill]
	driver = BotDriver.new(driverSkill)
	return profile.Name
end

-- How far a bot got with its skills, which differs even between two Pros.
local function drawSkillPoints(skill: BotProfiles.Skill): number
	return random:NextInteger(skill.SkillPoints.Min, skill.SkillPoints.Max)
end

--[[
	Puts the round's bot driver's skills into its truck.
]]
function Module.tuneTruck(
	truck: Model,
	stats: VehicleCatalog.VehicleStats
): VehicleCatalog.VehicleStats
	assert(botWorld, "SetWorld must run before tuneTruck")
	return botWorld.TuneTruck(truck, stats, drawSkillPoints(driverSkill))
end

local function loadTrack(
	animator: Animator,
	id: string,
	priority: Enum.AnimationPriority
): AnimationTrack
	local animation = Instance.new("Animation")
	animation.AnimationId = id
	local track = animator:LoadAnimation(animation)
	track.Priority = priority
	return track
end

local function buildCharacterAsync(): Model?
	local outfit = BotWardrobe.dress(closet, random)
	for _, isPlain in { false, true } do
		-- Building an avatar can fail when Roblox's avatar service is down, or over a
		-- single item.
		local isLoaded, result = pcall(function()
			return Players:CreateHumanoidModelFromDescriptionAsync(
				BotWardrobe.describe(outfit, isPlain),
				Enum.HumanoidRigType.R15
			)
		end)
		if isLoaded then
			return result :: Model
		end
		warn(`Bot runner did not load: {result}`)
	end
	return nil
end

--[[
	Adds a bot to the runners' team at the base.
]]
function Module:AddRunnerAsync(index: number): boolean
	assert(botWorld, "SetWorld must run before AddRunnerAsync")
	local profile = BotProfiles.create(runnerDeck, takenNames, random)
	local character = buildCharacterAsync()
	if not character then
		return false
	end
	character.Name = profile.Name
	character:PivotTo(CFrame.new(HillLayout.BasePosition + Vector3.new((index - 2.5) * 7, 4, -4)))
	-- The default Animate and Health scripts expect a player.
	for _, child in character:GetChildren() do
		if child:IsA("BaseScript") then
			child:Destroy()
		end
	end
	character.Parent = workspace

	botWorld.Prepare(character, drawSkillPoints(BotProfiles.Skills[profile.Skill]))
	local runner = botWorld.AddRunner(character)
	if not runner then
		character:Destroy()
		return false
	end
	runner.Root:SetNetworkOwner(nil)

	local animator = runner.Humanoid:FindFirstChildOfClass("Animator") or Instance.new("Animator")
	animator.Parent = runner.Humanoid
	local idleTrack = loadTrack(animator, IDLE_ANIMATION, Enum.AnimationPriority.Idle)
	idleTrack.Looped = true
	idleTrack:Play()
	local runTrack = loadTrack(animator, RUN_ANIMATION, Enum.AnimationPriority.Movement)
	runTrack.Looped = true
	local jumpTrack = loadTrack(animator, JUMP_ANIMATION, Enum.AnimationPriority.Movement)

	local skill = BotProfiles.Skills[profile.Skill]
	local role: BotProfiles.Role = BotProfiles.drawRole(roleDeck, random)
	local pace = if role == "Hunter" then HUNTER_PACE else STRAGGLER_PACE
	table.insert(bots, {
		Runner = runner,
		Skill = skill,
		Role = role :: BotProfiles.Role,
		IsHunting = false,
		Path = {},
		CubbyIndex = 0,
		NextIndex = 1,
		ShelteredSince = os.clock() - random:NextNumber(5, 9), -- off right away
		Patience = drawPatience(role, skill),
		WillDodge = random:NextNumber() < skill.DodgeChance,
		DodgeTo = nil,
		DodgesUntil = 0,
		TakesTrail = false,
		MouthDistance = nil,
		MovedAt = os.clock(),
		Goal = nil,
		NearestToGoal = 0,
		SnagCount = 0,
		Way = {},
		Pace = random:NextNumber(pace.Min, pace.Max),
		WeavesUntil = 0,
		WeaveSide = if #bots % 2 == 0 then 1 else -1,
		FiresAt = 0,
		Warmup = BotWarmup.new(
			{ Humanoid = runner.Humanoid, Root = runner.Root, Animator = animator },
			HillLayout.BasePosition,
			BotWarmup.drawFavorite(favoriteDeck, random),
			Random.new()
		),
		StartsAt = 0,
		Reaction = random:NextNumber(REACTION_SECONDS.Min, REACTION_SECONDS.Max),
		Lane = random:NextNumber(-WIDEST_LANE, WIDEST_LANE),
		FidgetsAt = 0,
		RunTrack = runTrack,
		JumpTrack = jumpTrack,
	})
	return true
end

local function findReplaceable(): (number?, Bot?)
	for index, bot in bots do
		if bot.Runner.IsAlive then
			return index, bot
		end
	end
	return nil, nil
end

function Module:CanTakeOver(): boolean
	return findReplaceable() ~= nil
end

--[[
	Removes a bot so a player can have its place, and returns where it stood.
]]
function Module:TakeOver(): CFrame?
	local index, bot = findReplaceable()
	if not index or not bot then
		return nil
	end
	local spot = bot.Runner.Root.CFrame
	table.remove(bots, index)
	bot.Runner.Character:Destroy()
	return spot
end

function Module:Clear()
	for _, bot in bots do
		bot.Runner.Character:Destroy()
	end
	table.clear(bots)
	table.clear(runnerDeck)
	table.clear(roleDeck)
	table.clear(favoriteDeck)
	table.clear(takenNames)
	driver = BotDriver.new(driverSkill)
end

function Module:SetWorld(newWorld: BotWorld)
	botWorld = newWorld
end

function Module:Init()
	local sinceThink = 0
	RunService.Heartbeat:Connect(function(deltaTime: number)
		sinceThink += deltaTime
		for _, bot in bots do
			if bot.Warmup and bot.Runner.IsAlive then
				bot.Warmup:Turn(deltaTime)
			end
		end
		if sinceThink >= THINK_SECONDS then
			sinceThink = 0
			onHeartbeat()
		end
	end)
end

return Module
