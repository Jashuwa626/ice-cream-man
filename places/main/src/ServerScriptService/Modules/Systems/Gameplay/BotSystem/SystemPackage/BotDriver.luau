--!strict

const BaseRoute =
	require("@game/ServerScriptService/Modules/Systems/Gameplay/HillSystem/SystemPackage/BaseRoute")
const BotProfiles = require("./BotProfiles")
const HillCourse = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/HillSystem/SystemPackage/HillCourse"
)
const HillLayout = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/HillSystem/SystemPackage/HillLayout"
)

export type DriveInput = {
	Throttle: number,
	Steer: number,
	IsDrifting: boolean,
	IsDisabled: boolean?,
	IsBoosting: boolean?,
}

-- What a bot driver slows to among the flower beds, and how far ahead it starts.
const CURVE_SPEED = 27
const CURVE_WARNING = 30
-- The base is too tight to go full speed around the spawn pad.
const BASE_SPEED = 26
-- A truck is stuck when it stands still this long, or has not got this far in
-- the longer time, even with its wheels turning.
const STILL_SPEED = 3
const STILL_SECONDS = 0.6
const PROGRESS_DISTANCE = 6
const PROGRESS_SECONDS = 2.6
const BACK_UP_SECONDS = 0.9
-- Backing into something ends the maneuver early.
const BLOCKED_SECONDS = 0.45
const BLOCKED_SPEED = 2
const MOST_TRIES = 4
-- Turning tighter than its circle allows, a truck would lap its prey forever, so
-- it slows down and backs up to face it.
const CIRCLING_DISTANCE = 30
const CIRCLING_SPEED = 9
-- Nothing gets a cable car to budge, so the driver goes around it.
const CAR_WARNING = 60
const CAR_HALF_LENGTH = 20
const CAR_CLEARANCE = 10
const CAR_LANE = 15
const GATE_REACH = 24
const GATE_HALF_WIDTH = 17
const ARENA_EDGE = 12
const COAST: DriveInput = { Throttle = 0, Steer = 0, IsDrifting = false }

local BotDriver = {}
BotDriver.__index = BotDriver

type BotDriverData = {
	_Skill: BotProfiles.Skill,
	_PatrolsUphill: boolean,
	_Anchor: Vector3?, -- where it last made progress
	_AnchoredAt: number,
	_RolledAt: number,
	_BackUpUntil: number,
	_BackUpSteer: number,
	_BlockedSince: number,
	_Tries: number,
}

export type BotDriver = typeof(setmetatable({} :: BotDriverData, BotDriver))

local Module = {}

--[[
	Drives a truck for a bot. It keeps track of one truck, so make a new one for
	each.
]]
function Module.new(skill: BotProfiles.Skill): BotDriver
	return setmetatable(
		{
			_Skill = skill,
			_PatrolsUphill = false,
			_Anchor = nil,
			_AnchoredAt = 0,
			_RolledAt = 0,
			_BackUpUntil = 0,
			_BackUpSteer = 1,
			_BlockedSince = 0,
			_Tries = 0,
		} :: BotDriverData,
		BotDriver
	)
end

function BotDriver._GetGoal(self: BotDriver, position: Vector3, prey: Vector3?): Vector3
	if prey then
		return prey
	end
	local distance = HillLayout.toHill(position).Z
	if distance > HillLayout.RampLength - 40 then
		self._PatrolsUphill = false
	elseif distance < 25 then
		self._PatrolsUphill = true
	end
	return HillLayout.toWorld(0, 0, if self._PatrolsUphill then HillLayout.RampLength - 25 else 20)
end

local function getWayAroundCar(from: Vector3, waypoint: Vector3): Vector3
	local cableCar = workspace:FindFirstChild("CableCar")
	local deck = cableCar and cableCar:FindFirstChild("Deck")
	if not deck or not deck:IsA("BasePart") then
		return waypoint
	end
	local distance = HillLayout.toHill(deck.Position).Z
	local heading = math.sign(waypoint.Z - from.Z)
	local ahead = (distance - from.Z) * heading
	local isPast = (waypoint.Z - distance) * heading < 0
	if isPast or ahead < -CAR_HALF_LENGTH or ahead > CAR_WARNING then
		return waypoint
	end
	local side = if math.abs(from.X) > 3 then math.sign(from.X) else 1
	if math.abs(waypoint.X) > CAR_CLEARANCE and math.abs(from.X) > CAR_CLEARANCE then
		return waypoint
	end
	return Vector3.new(side * CAR_LANE, 0, distance + heading * CAR_HALF_LENGTH)
end

-- Through the castle's gate, or nil away from it.
local function getArenaWaypoint(position: Vector3, goal: Vector3): Vector3?
	local crest = HillLayout.CrestPosition
	local isInside = HillLayout.hasCrossed(position)
	local isGoalInside = HillLayout.hasCrossed(goal)
	local isNearGate = math.abs(position.Z - crest.Z) < GATE_REACH
		and math.abs(position.X) < GATE_HALF_WIDTH
	if isInside and isGoalInside then
		local half = HillLayout.SummitWidth / 2 - ARENA_EDGE
		return Vector3.new(math.clamp(goal.X, -half, half), goal.Y, goal.Z)
	elseif isInside then
		return crest + Vector3.zAxis * (if isNearGate then GATE_REACH else -GATE_REACH / 2)
	elseif isGoalInside and isNearGate then
		return crest - Vector3.zAxis * GATE_REACH
	end
	return nil
end

-- Around the spawn pad down in the base, and past beds and islands on the road.
local function getWaypoint(position: Vector3, goal: Vector3): Vector3
	local gate = getArenaWaypoint(position, goal)
	if gate then
		return gate
	end
	if BaseRoute.isInBase(position) then
		return BaseRoute.getWaypoint(position, goal)
	end
	local roadGoal = if BaseRoute.isInBase(goal) then BaseRoute.getGate(goal) else goal
	local from = HillLayout.toHill(position)
	-- Past the gate already, so straight on into the base.
	if BaseRoute.isInBase(goal) and from.Z < 16 then
		return BaseRoute.getWaypoint(position, goal)
	end
	local waypoint = getWayAroundCar(
		from,
		HillCourse.getWaypoint(HillCourse.getCurrent(), from, HillLayout.toHill(roadGoal))
	)
	local lane = HillLayout.getRampWidth() / 2 - 7
	return HillLayout.toWorld(math.clamp(waypoint.X, -lane, lane), waypoint.Y, waypoint.Z)
end

local function isOnCurves(distance: number): boolean
	return #HillCourse.getCurrent().Beds > 0
		and distance > HillCourse.CurvesFrom - CURVE_WARNING
		and distance < HillCourse.CurvesTo + CURVE_WARNING
end

function BotDriver._BackUp(self: BotDriver, steer: number, seconds: number, now: number)
	self._BackUpSteer = steer
	self._BackUpUntil = now + seconds
	self._AnchoredAt = self._BackUpUntil
	self._BlockedSince = now
end

-- Backing up while steering this way swings the nose toward the goal.
local function getBackUpSteer(angle: number): number
	return if angle < 0 then 1 else -1
end

function BotDriver._CheckProgress(
	self: BotDriver,
	chassis: BasePart,
	speed: number,
	angle: number,
	now: number
)
	local position = chassis.Position
	if math.abs(speed) > STILL_SPEED then
		self._RolledAt = now
	end
	local anchor = self._Anchor
	if not anchor or (position - anchor).Magnitude > PROGRESS_DISTANCE then
		if not anchor then
			self._RolledAt = now
		elseif now > self._BackUpUntil + 1 then
			self._Tries = 0
		end
		self._Anchor = position
		self._AnchoredAt = now
	end
	local isStill = now - math.max(self._RolledAt, self._BackUpUntil) > STILL_SECONDS
	if now < self._BackUpUntil or not isStill and now - self._AnchoredAt < PROGRESS_SECONDS then
		return
	end
	self._Tries += 1
	-- When that did not help, the other way might.
	local steer = getBackUpSteer(angle) * (if self._Tries % 2 == 1 then 1 else -1)
	self:_BackUp(steer, BACK_UP_SECONDS + self._Tries * 0.25, now)
end

--[[
	Whether the driver has tried everything and needs its truck put back on the
	road. Asking starts the count over.
]]
function BotDriver.TakeSurrender(self: BotDriver): boolean
	if self._Tries <= MOST_TRIES then
		return false
	end
	self._Tries = 0
	self._Anchor = nil
	return true
end

--[[
	Steers toward the prey, or patrols the road without any. Call it every physics
	frame.
]]
function BotDriver.GetInput(self: BotDriver, chassis: BasePart, prey: Vector3?): DriveInput
	local now = os.clock()
	local position = chassis.Position
	local goal = self:_GetGoal(position, prey)
	local waypoint = getWaypoint(position, goal)
	local target = chassis.CFrame:PointToObjectSpace(waypoint)
	local angle = math.atan2(target.X, -target.Z)
	local speed = chassis.AssemblyLinearVelocity:Dot(chassis.CFrame.LookVector)
	if chassis.Anchored then
		self._Anchor = nil
		return COAST
	end

	self:_CheckProgress(chassis, speed, angle, now)
	if now < self._BackUpUntil then
		if math.abs(speed) > BLOCKED_SPEED then
			self._BlockedSince = now
		elseif now - self._BlockedSince > BLOCKED_SECONDS then
			self._BackUpUntil = now
			self._AnchoredAt = now
		end
		return { Throttle = -1, Steer = self._BackUpSteer, IsDrifting = false }
	end

	local isSharp = math.abs(angle) > 1.2
	local isRushing = isOnCurves(HillLayout.toHill(position).Z) and speed > CURVE_SPEED
	local isCircling = isSharp and (waypoint - position).Magnitude < CIRCLING_DISTANCE
	if isCircling and speed < CIRCLING_SPEED then
		self:_BackUp(getBackUpSteer(angle), BACK_UP_SECONDS, now)
	end
	local isTight = speed > BASE_SPEED and BaseRoute.isInBase(position)
	return {
		Throttle = if isRushing
				or isTight
				or isCircling
				or (isSharp and speed > 26)
			then -0.4
			else self._Skill.MostThrottle,
		Steer = math.clamp(angle * self._Skill.SteerGain, -1, 1),
		IsDrifting = isSharp and speed > 32,
	}
end

return Module
