--!strict

const Players = game:GetService("Players")
const RunService = game:GetService("RunService")

const BotDriver = require("./BotDriver")
const BotProfiles = require("./BotProfiles")
const HillCourse = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/HillSystem/SystemPackage/HillCourse"
)
const HillLayout = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/HillSystem/SystemPackage/HillLayout"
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
	GetRunners: () -> { BotRunner },
	GetChassis: () -> BasePart?,
	-- The driver, in the truck or on foot.
	GetTarget: () -> BasePart?,
	FindPickup: (kind: string) -> Vector3?,
	IsPowered: (runner: BotRunner) -> boolean,
	Act: (runner: BotRunner, action: string, direction: Vector3) -> (),
	-- The ground under every trip wire, which runs along its X axis.
	GetWires: () -> { CFrame },
	-- Puts the truck back on the road.
	ResetTruck: () -> (),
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
	TakesTrail: boolean, -- leaves its haven by the back way next
	MouthDistance: number?, -- up the slope to the trail mouth it waits at
	SearchCount: number, -- havens it has looked in for a driver on foot
	MovedAt: number,
	WeavesUntil: number,
	WeaveSide: number,
	RunTrack: AnimationTrack?,
}

const THINK_SECONDS = 0.1
const ARRIVE_DISTANCE = 2.5
const RUNNER_SPEED = 12.5
const TRUCK_SPEED = 48
const TRUCK_TURN_SECONDS = 3
-- How long past its patience a bot lets a parked truck block the way.
const PARKED_PATIENCE = 6
const TRAIL_CHANCE = 0.45
-- Seconds before contact a dodging bot jumps, near the middle of its airtime.
const DODGE_TIME = 0.4
const WIRE_NOTICE_SECONDS = 0.45
const WIRE_REACH = 11 -- studs either side of a mine
const HAMMER_RANGE = 20
const BANANA_NEAR = 30
const BANANA_FAR = 110
const ROCKET_SPEED = 135
const ROCKET_RANGE = 330
-- How near a hunting bot wants to get, and how much more often than its skill
-- says it shoots, since ending the game is the point.
const CLOSE_RANGE = 75
const HUNT_FIRE_SHARE = 2
const DANGER_DISTANCE = 70
const DANGER_SPEED = 14
const COVER_DISTANCE = 26
const SNAG_SECONDS = 0.5
-- Hunters accept a tighter gap in front of the truck than their skill would.
const HUNTER_CAUTION_SHARE = 0.75
const HUNTER_PATIENCE = NumberRange.new(0.3, 1.5)
const STRAGGLER_PATIENCE_SHARE = 1.5
const RUN_ANIMATION = "rbxassetid://507767714"

local Module = {}

local botWorld: BotWorld? = nil
local bots: { Bot } = {}
local random = Random.new()

-- Skills come from shuffled decks. The driver keeps its own, which lasts from
-- round to round, so easy and hard drivers take turns.
local runnerDeck: { BotProfiles.SkillName } = {}
local driverDeck: { BotProfiles.SkillName } = {}
local roleDeck: { BotProfiles.Role } = {}
local takenNames: { [string]: boolean? } = {}
local driverSkill = BotProfiles.Skills["Regular" :: BotProfiles.SkillName]
local driver = BotDriver.new(driverSkill)

local function getFlatDistance(from: Vector3, to: Vector3): number
	return ((from - to) * Vector3.new(1, 0, 1)).Magnitude
end

local function getInside(index: number): Vector3
	return HillLayout.getShopFront(HillLayout.getCubbies()[index]) * Vector3.new(0, 3, 7)
end

local function getDoor(index: number): Vector3
	return HillLayout.getShopFront(HillLayout.getCubbies()[index]) * Vector3.new(0, 3, -4)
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

local function getPathToNext(bot: Bot): { Vector3 }
	local cubbies = HillLayout.getCubbies()
	local path: { Vector3 } = {}
	if bot.CubbyIndex > 0 and not bot.MouthDistance then
		table.insert(path, getDoor(bot.CubbyIndex))
	elseif bot.MouthDistance then
		local cubby = cubbies[bot.CubbyIndex]
		local across = cubby.Side * (HillLayout.RampWidth / 2 - 4)
		table.insert(path, HillLayout.toWorld(across, 3, bot.MouthDistance))
	end
	bot.NextIndex = pickNext(bot.CubbyIndex)
	if bot.NextIndex <= #cubbies then
		local door = getDoor(bot.NextIndex)
		local goal = HillLayout.toHill(door)
		local from = HillLayout.toHill(path[1] or bot.Runner.Root.Position)
		local around = HillCourse.getWayAroundIsland(HillCourse.getCurrent(), from, goal)
		if around ~= goal then
			table.insert(path, HillLayout.toWorld(around.X, 3, around.Z))
		end
		table.insert(path, door)
		table.insert(path, getInside(bot.NextIndex))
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
	if waited > bot.Patience + PARKED_PATIENCE and chassis.AssemblyLinearVelocity.Magnitude < 5 then
		return true
	end
	local caution = math.clamp(1 - (waited - bot.Patience) / 10, 0.5, 0.95)
	local share = if bot.Role == "Hunter" then HUNTER_CAUTION_SHARE else 1
	return distance > 20 and seconds > needed * caution * bot.Skill.Caution * share
end

local function drawPatience(role: BotProfiles.Role, skill: BotProfiles.Skill): number
	if role == "Hunter" then
		return random:NextNumber(HUNTER_PATIENCE.Min, HUNTER_PATIENCE.Max)
	end
	return random:NextNumber(skill.Patience.Min, skill.Patience.Max) * STRAGGLER_PATIENCE_SHARE
end

-- At a haven's door a hunter runs right on to the next one when it can, without
-- stopping inside.
local function tryRunPast(bot: Bot, chassis: BasePart?): boolean
	local index = bot.NextIndex
	if bot.Role ~= "Hunter" or #bot.Path ~= 1 or index > #HillLayout.getCubbies() then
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
		runner.Humanoid.Jump = true
	end
end

-- Hops a wire just ahead, unless this bot isn't looking.
local function hopWires(bot: Bot)
	assert(botWorld, "SetWorld must run first")
	local runner = bot.Runner
	local ahead = runner.Root.AssemblyLinearVelocity * WIRE_NOTICE_SECONDS
	for _, wire in botWorld.GetWires() do
		local now = wire:PointToObjectSpace(runner.Root.Position)
		local soon = wire:PointToObjectSpace(runner.Root.Position + ahead)
		local isCrossing = math.abs(now.X) < WIRE_REACH and now.Z * soon.Z < 0
		if isCrossing and bot.WillDodge then
			runner.Humanoid.Jump = true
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

-- Walks somewhere, hopping over whatever holds the bot up.
local function walkTo(bot: Bot, goal: Vector3)
	local runner = bot.Runner
	local now = os.clock()
	local speed = (runner.Root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)).Magnitude
	if speed > 3 or getFlatDistance(runner.Root.Position, goal) < 3 then
		bot.MovedAt = now
	elseif now - bot.MovedAt > SNAG_SECONDS then
		bot.MovedAt = now
		runner.Humanoid.Jump = true
	end
	runner.Humanoid:MoveTo(goal)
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
		walkTo(bot, getDoor(haven))
		return
	end
	local goalOnHill = HillLayout.toHill(goal)
	local around = HillCourse.getWayAroundIsland(
		HillCourse.getCurrent(),
		HillLayout.toHill(position),
		goalOnHill
	)
	walkTo(bot, if around == goalOnHill then goal else HillLayout.toWorld(around.X, 3, around.Z))
end

-- Looks inside the havens nearest the empty truck first, since a driver on foot
-- cannot be far from it.
local function searchHavens(bot: Bot, chassis: BasePart?)
	local target = bot.Path[1]
	if not target then
		local truck = if chassis then HillLayout.toHill(chassis.Position).Z else 0
		local havens = table.clone(HillLayout.getCubbies())
		table.sort(havens, function(left, right)
			return math.abs(left.Distance - truck) < math.abs(right.Distance - truck)
		end)
		local index = havens[bot.SearchCount % #havens + 1].Index
		bot.SearchCount += 1
		bot.Path = { getDoor(index), getInside(index), getDoor(index) }
		return
	end
	if getFlatDistance(bot.Runner.Root.Position, target) > ARRIVE_DISTANCE then
		if #bot.Path == 3 then
			walkRoad(bot, target)
		else
			walkTo(bot, target)
		end
		return
	end
	table.remove(bot.Path, 1)
end

local function shootAt(bot: Bot, target: BasePart)
	assert(botWorld, "SetWorld must run first")
	if random:NextNumber() > bot.Skill.RocketChance * HUNT_FIRE_SHARE then
		return
	end
	local eyes = bot.Runner.Root.Position + Vector3.yAxis * 2
	local offset = target.Position - eyes
	local sloppiness = bot.Skill.RocketSloppiness
	local lead = target.AssemblyLinearVelocity * (offset.Magnitude / ROCKET_SPEED)
	local wobble = CFrame.Angles(
		random:NextNumber(-sloppiness, sloppiness),
		random:NextNumber(-sloppiness, sloppiness),
		0
	)
	local aim = CFrame.lookAlong(Vector3.zero, offset + lead) * wobble
	botWorld.Act(bot.Runner, "FireRocket", aim.LookVector)
end

-- Out of the way of a truck that is coming: into a haven when one is close, or
-- else to the side of the road the truck is not on.
local function takeCover(bot: Bot, chassis: BasePart)
	local position = bot.Runner.Root.Position
	local nearest: number? = nil
	local nearestDistance = COVER_DISTANCE
	for index = 1, #HillLayout.getCubbies() do
		local distance = getFlatDistance(position, getDoor(index))
		if distance < nearestDistance then
			nearest = index
			nearestDistance = distance
		end
	end
	if nearest then
		local isAtDoor = nearestDistance < ARRIVE_DISTANCE * 2 or getHavenAt(position) == nearest
		walkTo(bot, if isAtDoor then getInside(nearest) else getDoor(nearest))
		return
	end
	local spot = HillLayout.toHill(position)
	local side = if spot.X > HillLayout.toHill(chassis.Position).X then 1 else -1
	walkTo(bot, HillLayout.toWorld(side * (HillLayout.RampWidth / 2 - 4), 3, spot.Z))
end

-- Goes down the road after the target and keeps moving once it is in range.
local function closeIn(bot: Bot, target: BasePart, isVisible: boolean)
	local position = bot.Runner.Root.Position
	local spot = HillLayout.toHill(position)
	local quarry = HillLayout.toHill(target.Position)
	local across = HillLayout.RampWidth / 2 - 8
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

-- What a bot does from the finish line on: arm itself, go back down, and hunt
-- the driver. One that finds no launcher left goes along with its bananas.
local function hunt(bot: Bot)
	assert(botWorld, "SetWorld must run first")
	local runner = bot.Runner
	local position = runner.Root.Position
	local hasCrossed = HillLayout.hasCrossed(position)
	local chassis = botWorld.GetChassis()
	local launcher = if runner.HasLauncher then nil else botWorld.FindPickup("Launcher")
	if launcher then
		table.clear(bot.Path)
		walkRoad(bot, launcher)
		return
	end
	local orb = botWorld.FindPickup("GoldenOrb")
	if orb and hasCrossed and runner.HasLauncher and not botWorld.IsPowered(runner) then
		walkTo(bot, orb)
		return
	end
	local target = botWorld.GetTarget()
	if not target then
		return
	end

	local offset = target.Position - position
	local isVisible = offset.Magnitude < ROCKET_RANGE
		and canSee(position + Vector3.yAxis * 2, target)
	if isVisible and runner.HasLauncher then
		shootAt(bot, target)
	elseif chassis and not runner.HasLauncher then
		useBanana(bot, chassis)
	end

	if chassis and not hasCrossed then
		local toBot = position - chassis.Position
		local approach = chassis.AssemblyLinearVelocity:Dot(toBot.Unit)
		if toBot.Magnitude < DANGER_DISTANCE and approach > DANGER_SPEED then
			table.clear(bot.Path)
			takeCover(bot, chassis)
			return
		end
	end
	if target == chassis or isVisible then
		table.clear(bot.Path)
		closeIn(bot, target, isVisible)
	else
		searchHavens(bot, chassis)
	end
end

local function think(bot: Bot)
	assert(botWorld, "SetWorld must run first")
	local runner = bot.Runner
	local position = runner.Root.Position
	local chassis = botWorld.GetChassis()
	if chassis and not HillLayout.isSheltered(position) then
		hopWires(bot)
		reactToTruck(bot, chassis)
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
	if not track then
		return
	end
	local speed = (bot.Runner.Root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)).Magnitude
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
			think(bot)
			updateAnimation(bot)
		end
	end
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
		botWorld.ResetTruck()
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

--[[
	Adds a bot to the runners' team at the base.
]]
function Module:AddRunnerAsync(index: number): boolean
	assert(botWorld, "SetWorld must run before AddRunnerAsync")
	local description = Instance.new("HumanoidDescription")
	local profile = BotProfiles.create(runnerDeck, takenNames, random)
	local outfit = profile.Outfit
	description.HeadColor = outfit.Skin
	description.TorsoColor = outfit.Skin
	description.LeftArmColor = outfit.Skin
	description.RightArmColor = outfit.Skin
	description.LeftLegColor = outfit.Skin
	description.RightLegColor = outfit.Skin
	description.HairAccessory = tostring(outfit.Hair)
	description.Shirt = outfit.Shirt
	description.Pants = outfit.Pants
	description.HeightScale = outfit.Height

	local isLoaded, result = pcall(function()
		return Players:CreateHumanoidModelFromDescriptionAsync(
			description,
			Enum.HumanoidRigType.R15
		)
	end)
	-- Building an avatar can fail when Roblox's avatar service is down.
	if not isLoaded then
		warn(`Bot runner did not load: {result}`)
		return false
	end
	local character = result :: Model
	character.Name = profile.Name
	character:PivotTo(CFrame.new(HillLayout.BasePosition + Vector3.new((index - 2.5) * 7, 4, -4)))
	-- The default Animate and Health scripts expect a player.
	for _, child in character:GetChildren() do
		if child:IsA("BaseScript") then
			child:Destroy()
		end
	end
	character.Parent = workspace

	local runner = botWorld.AddRunner(character)
	if not runner then
		character:Destroy()
		return false
	end
	runner.Root:SetNetworkOwner(nil)

	local animator = runner.Humanoid:FindFirstChildOfClass("Animator") or Instance.new("Animator")
	animator.Parent = runner.Humanoid
	local animation = Instance.new("Animation")
	animation.AnimationId = RUN_ANIMATION
	local track = animator:LoadAnimation(animation)
	track.Looped = true

	local skill = BotProfiles.Skills[profile.Skill]
	local role: BotProfiles.Role = BotProfiles.drawRole(roleDeck, random)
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
		TakesTrail = false,
		MouthDistance = nil,
		SearchCount = #bots % 2,
		MovedAt = os.clock(),
		WeavesUntil = 0,
		WeaveSide = if #bots % 2 == 0 then 1 else -1,
		RunTrack = track,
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
		if sinceThink >= THINK_SECONDS then
			sinceThink = 0
			onHeartbeat()
		end
	end)
end

return Module
