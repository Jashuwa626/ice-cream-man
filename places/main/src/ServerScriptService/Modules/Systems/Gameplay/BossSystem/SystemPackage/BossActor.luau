--!strict

const BossManners = require("./BossManners")
const BossRules = require("./BossRules")
const BossTypes = require("./BossTypes")

type Goal = BossManners.Goal
type Rig = BossTypes.Rig

export type Moment = {
	Stage: BossTypes.Stage,
	Age: number, -- seconds into the stage
	Now: number, -- workspace server time
	Attack: BossTypes.Attack?, -- the last one it started
	-- Which way whoever it watches is, in radians from straight ahead.
	Heading: number,
	HurtShare: number, -- 1 right after a rocket, down to 0
	IsTalking: boolean,
	IsResting: boolean, -- between two rounds of attacks
}

-- Where in the world it stands and sits, on the ground.
export type Marks = {
	Middle: Vector3,
	Throne: Vector3,
}

export type Acting = {
	Goal: Goal,
	Place: Vector3, -- on the ground
	Facing: number, -- radians around, with 0 toward the castle and pi toward the crest
	HasProp: boolean,
	IsWalking: boolean,
}

const IDLE_SECONDS = 6
const REST_SECONDS = 7
const SIT_SECONDS = 1.1
const DAZE_SECONDS = 3.4 -- on its throne, before it gets up
const STEPS_LENGTH = 18 -- studs in front of the throne that lead up to it
const STROLL_SPEED = 13
const STROLL_WIDTH = 24 -- studs either side of the middle
const STROLL_LENGTH = 26
const WATCH_TURN = 0.65 -- of the way is the head's, and the rest the chest's

local Module = {}

local function ease(share: number): number
	local clamped = math.clamp(share, 0, 1)
	return clamped * clamped * (3 - 2 * clamped)
end

-- Up over the first part of the warning, held, then down as it lands.
local function getStrike(age: number, landsAt: number): (number, number)
	local lift = ease(age / (landsAt * 0.6))
	local drop = ease((age - landsAt + 0.18) / 0.18)
	local back = ease((age - landsAt - 0.5) / 0.7)
	return lift * (1 - drop), drop * (1 - back)
end

local function getHold(age: number, from: number, to: number): number
	return ease((age - from) / 0.35) * (1 - ease((age - to) / 0.4))
end

local function mix(from: Vector3, to: Vector3, share: number): Vector3
	return from:Lerp(to, share)
end

-- A step is on the ground for half of its turn, and goes back as fast as the boss
-- goes forward, so no foot slides.
local function getStep(turn: number, stride: number, lift: number): Vector3
	local share = turn % 1
	if share < 0.5 then
		return Vector3.new(0, 0, stride * (share * 2 - 0.5))
	end
	local swing = share * 2 - 1
	return Vector3.new(0, math.sin(swing * math.pi) * lift, stride * (0.5 - swing))
end

local function walk(goal: Goal, rig: Rig, studs: number, now: number)
	local gait = BossManners.get(rig.Stance).Gait
	local stride = rig.Leg * 0.8
	local turn = studs / BossRules.Scale / (stride * 2)
	local swing = math.sin(turn * math.pi * 2)
	goal.RightFoot += getStep(turn, stride, gait.Lift)
	goal.LeftFoot += getStep(turn + 0.5, stride, gait.Lift)
	goal.Hips += Vector3.yAxis * (math.abs(swing) * gait.Bounce - gait.Bounce - 3)
	goal.Lean = Vector3.new(gait.Lean, swing * gait.Sway * 0.6, swing * gait.Sway)
	goal.Nod = gait.Nod
	goal.Haste = 22
	gait.Arms(goal, rig, swing, now)
end

local function sit(goal: Goal, rig: Rig, now: number)
	goal.Hips = Vector3.new(0, BossRules.getSeat(rig), 0)
	BossManners.get(rig.Stance).Sit(goal, rig, now)
end

-- Every attack starts with something this boss would do.
local function cast(goal: Goal, rig: Rig, attack: BossTypes.Attack, now: number)
	local age = now - attack.StartsAt
	local ends = BossRules.getEnd(attack) - attack.StartsAt
	local shoulder = rig.Shoulder
	local raised = shoulder + Vector3.new(5, 30, -12)
	if attack.Cast == "Throw" then
		local lift, drop = getStrike(age, BossRules.ConeWarning * 0.45)
		goal.Right = mix(mix(goal.Right, raised, lift), shoulder + Vector3.new(4, 4, -34), drop)
		goal.Lean += Vector3.new(lift * 0.14 - drop * 0.18, lift * -0.25 + drop * 0.25, 0)
		goal.Roar = math.max(goal.Roar, drop)
		goal.Haste = 22
	elseif attack.Cast == "Shake" then
		-- Holding on to the armrests, it shakes its head until everything flies off.
		local hold = getHold(age, 0.2, ends - 0.3)
		local grip = Vector3.new(shoulder.X + 7, 14, -18)
		goal.Left = mix(goal.Left, grip, hold)
		goal.Right = mix(goal.Right, grip, hold)
		goal.Lean += Vector3.new(-0.14 * hold, 0, math.sin(now * 15) * 0.06 * hold)
		goal.Turn += math.sin(now * 15) * 0.75 * hold
		goal.Tilt += math.cos(now * 15) * 0.2 * hold
		goal.Nod -= 0.12 * hold
		goal.Roar = math.max(goal.Roar, 0.7 * hold)
		goal.Haste = 26
	elseif attack.Cast == "Stomp" then
		local lift, drop = getStrike(age, BossRules.SlamWarning)
		goal.RightFoot = mix(goal.RightFoot, goal.RightFoot + Vector3.new(2, 20, -4), lift)
		goal.LeftFoot = mix(goal.LeftFoot, goal.LeftFoot + Vector3.new(2, 12, -4), lift * 0.4)
		goal.Left = mix(goal.Left, raised, lift * 0.8)
		goal.Right = mix(goal.Right, raised, lift * 0.8)
		goal.Lean += Vector3.new(lift * 0.16 - drop * 0.2, 0, 0)
		goal.Roar = math.max(goal.Roar, drop, lift * 0.5)
		goal.Haste = 24
	elseif attack.Cast == "Pound" then
		local lift, drop = getStrike(age, BossRules.SlamWarning)
		local pounded = Vector3.new(shoulder.X - 2, 6, -34)
		goal.Left = mix(mix(goal.Left, raised, lift), pounded, drop)
		goal.Right = mix(mix(goal.Right, raised, lift), pounded, drop)
		goal.Lean += Vector3.new(lift * 0.14 - drop * 0.3, 0, 0)
		goal.Roar = math.max(goal.Roar, drop)
		goal.Haste = 24
	elseif attack.Cast == "Snap" then
		-- Two fingers. It does not even get up.
		local hold = getHold(age, 0, 1.3)
		local snap = math.max(1 - math.abs(age - 0.9) / 0.12, 0)
		goal.Right = mix(goal.Right, shoulder + Vector3.new(8, 12 + snap * 5, -20), hold)
		goal.Tilt += 0.1 * hold
		goal.Haste = 18
	elseif attack.Cast == "Glare" then
		local hold = getHold(age, 0.1, ends)
		goal.Right = mix(goal.Right, Vector3.new(6, rig.Neck.Y + 2, rig.Neck.Z - 14), hold)
		goal.Lean += Vector3.new(-0.16 * hold, 0, 0)
		goal.Nod -= 0.14 * hold
		goal.Haste = 12
	elseif attack.Cast == "Point" then
		local hold = getHold(age, 0.1, ends - 0.2)
		local sweep = math.sin(age * 1.6) * 8
		goal.Right = mix(goal.Right, shoulder + Vector3.new(4 + sweep, 24, -20), hold)
		goal.Lean += Vector3.new(0.08 * hold, 0, 0)
		goal.Nod += 0.1 * hold
		goal.Roar = math.max(goal.Roar, 0.6 * hold)
		goal.Haste = 14
	else
		-- Face in its hands, with its shoulders going up and down.
		local hold = getHold(age, 0.1, ends - 0.2)
		local sob = math.sin(now * 13) * hold
		local face = Vector3.new(3, rig.Neck.Y + 2 + sob, rig.Neck.Z - 15)
		goal.Left = mix(goal.Left, face, hold)
		goal.Right = mix(goal.Right, face, hold)
		goal.Hips += Vector3.yAxis * sob * 0.8
		goal.Lean += Vector3.new(-0.14 * hold, 0, 0)
		goal.Nod -= 0.12 * hold
		goal.Haste = 14
	end
end

-- Across the floor and up the steps. The last studs go up.
local function getGround(marks: Marks, spot: Vector3): Vector3
	local left = (spot - marks.Throne) * Vector3.new(1, 0, 1)
	local climb = 1 - ease((left.Magnitude - 4) / STEPS_LENGTH)
	local floor = marks.Middle.Y
	return Vector3.new(spot.X, floor + (marks.Throne.Y - floor) * climb, spot.Z)
end

local function actEntrance(acting: Acting, rig: Rig, moment: Moment, marks: Marks)
	local goal = acting.Goal
	local age = moment.Age
	local manners = BossManners.get(rig.Stance)
	if age < BossRules.EmoteFrom then
		manners.Idle(goal, rig, moment.Now)
	elseif age < BossRules.EmoteTo then
		manners.Show(goal, rig, age - BossRules.EmoteFrom)
	elseif age < BossRules.TurnedAt then
		walk(goal, rig, (age - BossRules.EmoteTo) * 12, moment.Now)
		acting.Facing = 0
	elseif age < BossRules.ArrivedAt then
		local share = (age - BossRules.TurnedAt) / (BossRules.ArrivedAt - BossRules.TurnedAt)
		local path = marks.Throne - marks.Middle
		acting.Place = getGround(marks, marks.Middle + path * share)
		acting.Facing = 0
		acting.IsWalking = true
		walk(goal, rig, path.Magnitude * share, moment.Now)
	else
		acting.Place = marks.Throne
		if age - BossRules.ArrivedAt > SIT_SECONDS / 2 then
			sit(goal, rig, moment.Now)
		else
			walk(goal, rig, (age - BossRules.ArrivedAt) * 14, moment.Now)
		end
	end
end

-- From its throne to the middle of the floor, and then around it for as long as
-- anybody watches.
local function stroll(acting: Acting, rig: Rig, moment: Moment, marks: Marks)
	local studs = moment.Age * STROLL_SPEED
	local start = marks.Middle - Vector3.zAxis * 14
	local path = start - marks.Throne
	acting.IsWalking = true
	walk(acting.Goal, rig, studs, moment.Now)
	if studs < path.Magnitude then
		acting.Place = getGround(marks, marks.Throne + path.Unit * studs)
		return
	end
	local angle = (studs - path.Magnitude) / ((STROLL_WIDTH + STROLL_LENGTH) / 2)
	local middle = start + Vector3.zAxis * STROLL_LENGTH
	acting.Place = middle
		+ Vector3.new(math.sin(angle) * STROLL_WIDTH, 0, -math.cos(angle) * STROLL_LENGTH)
	local along = Vector3.new(math.cos(angle) * STROLL_WIDTH, 0, math.sin(angle) * STROLL_LENGTH)
	acting.Facing = math.atan2(-along.X, -along.Z)
end

--[[
	Whether a waiting boss has its prop out at a time.
]]
function Module.hasPropOut(now: number): boolean
	return now % (IDLE_SECONDS + REST_SECONDS) > IDLE_SECONDS
end

--[[
	Returns what a boss does at a moment, and where.
]]
function Module.act(rig: Rig, moment: Moment, marks: Marks): Acting
	local now = moment.Now
	local goal = BossManners.getPlain(rig, now)
	local acting: Acting = {
		Goal = goal,
		Place = marks.Middle,
		Facing = math.pi,
		HasProp = false,
		IsWalking = false,
	}
	local manners = BossManners.get(rig.Stance)
	local watch = moment.Heading

	if moment.Stage == "Waiting" then
		manners.Idle(goal, rig, now)
		if Module.hasPropOut(now) then
			acting.HasProp = true
			manners.Rest(goal, rig, now)
			watch = 0
		end
	elseif moment.Stage == "Entrance" then
		actEntrance(acting, rig, moment, marks)
		watch = 0
	elseif moment.Stage == "Scoop" then
		stroll(acting, rig, moment, marks)
		watch = 0
	else
		acting.Place = marks.Throne
		sit(goal, rig, now)
		if moment.Stage == "Falling" then
			-- It reels in its seat, and then goes for a walk.
			local daze = 1 - ease((moment.Age - DAZE_SECONDS) / 0.8)
			goal.Left = mix(goal.Left, rig.Shoulder + Vector3.new(16, 18, -10), daze)
			goal.Right = mix(goal.Right, Vector3.new(4, rig.Neck.Y + 8, rig.Neck.Z - 12), daze)
			goal.Lean = Vector3.new(math.sin(now * 5) * 0.1, 0, math.sin(now * 3.4) * 0.22) * daze
			goal.Tilt = math.sin(now * 4.4) * 0.3 * daze
			goal.Roar = 0.6 * daze
			watch = 0
		elseif moment.IsResting then
			acting.HasProp = true
			manners.Rest(goal, rig, now)
			watch *= 0.3
		else
			local attack = moment.Attack
			if attack and now < BossRules.getEnd(attack) + 1 then
				cast(goal, rig, attack, now)
			end
		end
	end

	goal.Turn += watch * WATCH_TURN
	goal.Lean += Vector3.new(
		moment.HurtShare * 0.12,
		watch * (1 - WATCH_TURN),
		math.sin(now * 40) * 0.03 * moment.HurtShare
	)
	if moment.IsTalking then
		local talk = 0.2 + 0.28 * math.abs(math.sin(now * 9) + math.sin(now * 13.7)) / 2
		goal.Roar = math.max(goal.Roar, talk)
	end
	return acting
end

return Module
