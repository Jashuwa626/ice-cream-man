--!strict

const BossCasts = require("./BossCasts")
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
	HealthShare: number,
	RageAge: number, -- seconds since it lost half its health
	TauntAge: number, -- seconds since a runner went down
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
	IsArmed: boolean, -- with what it keeps for its attacks
	IsWalking: boolean,
	Spin: number, -- radians, backward around its middle
	IsGone: boolean,
}

const ARMED_CASTS: { [BossTypes.Cast]: boolean? } = { Conduct = true, Slash = true }
const IDLE_SECONDS = 6
const REST_SECONDS = 7
const SIT_SECONDS = 1.1
const STEPS_LENGTH = 18 -- studs in front of the throne that lead up to it
const WATCH_TURN = 0.65 -- of the way is the head's, and the rest the chest's

local Module = {}

local function ease(share: number): number
	local clamped = math.clamp(share, 0, 1)
	return clamped * clamped * (3 - 2 * clamped)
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
	-- Capes stream out behind.
	goal.Flow += Vector3.new(-0.22, 0, swing * 0.08)
	goal.Lean = Vector3.new(gait.Lean, swing * gait.Sway * 0.6, swing * gait.Sway)
	goal.Nod = gait.Nod
	goal.Haste = 22
	gait.Arms(goal, rig, swing, now)
end

local function sit(goal: Goal, rig: Rig, now: number)
	goal.Hips = Vector3.new(0, BossRules.getSeat(rig), 0)
	BossManners.get(rig.Stance).Sit(goal, rig, now)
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

-- The last rocket throws it off its throne and into the sky, head over heels.
local function flyOff(acting: Acting, rig: Rig, moment: Moment, marks: Marks)
	local goal = acting.Goal
	local flight = moment.Age - BossRules.FlingAt
	local tumble = moment.Now * 13
	goal.Haste = 20
	BossManners.get(rig.Stance).Fly(goal, rig, moment.Now)
	goal.Flow = Vector3.new(0.7 + math.sin(tumble) * 0.2, 0, math.cos(tumble) * 0.3)
	if flight < 0 then
		-- Held for a breath, bent over the blast.
		sit(goal, rig, moment.Now)
		goal.Lean = Vector3.new(0.3, 0, math.sin(moment.Now * 60) * 0.05)
		goal.Nod = 0.3
		goal.Roar = 1
		return
	end
	local share = math.min(flight / BossRules.FlightSeconds, 1)
	-- Fast off its seat, then easing out as it shrinks into the sky.
	local eased = 1 - (1 - share) ^ 1.3
	-- Steep, because the towers behind its castle would hide it.
	acting.Place = marks.Throne + Vector3.new(30, 440, -50) * eased
	acting.Spin = flight * 7
	acting.IsGone = share >= 1
end

-- What happens in the fight decides, with the most dramatic first.
local function actThrone(acting: Acting, rig: Rig, moment: Moment)
	local goal, now = acting.Goal, moment.Now
	local manners = BossManners.get(rig.Stance)
	local attack = moment.Attack
	local isCasting = attack ~= nil and now < BossRules.getEnd(attack) + 1
	if moment.RageAge < BossRules.RageSeconds then
		manners.Rage(goal, rig, moment.RageAge)
		-- Its sword, or the paper it is about to tear. The queen needs only her palm.
		acting.IsArmed = rig.Stance ~= "Regal"
		acting.HasProp = rig.Stance == "Grump"
	elseif attack and isCasting then
		BossCasts.act(goal, rig, attack, now)
		acting.IsArmed = ARMED_CASTS[attack.Cast] == true
	elseif moment.TauntAge < BossRules.TauntSeconds then
		manners.Taunt(goal, rig, moment.TauntAge)
	elseif moment.HealthShare <= BossRules.WeakShare then
		manners.Weak(goal, rig, now)
	elseif moment.IsResting then
		acting.HasProp = true
		manners.Rest(goal, rig, now)
	end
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
		IsArmed = false,
		IsWalking = false,
		Spin = 0,
		IsGone = false,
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
	elseif moment.Stage == "Falling" then
		flyOff(acting, rig, moment, marks)
		watch = 0
	elseif moment.Stage == "Scoop" then
		acting.IsGone = true
	else
		acting.Place = marks.Throne
		sit(goal, rig, now)
		actThrone(acting, rig, moment)
		if acting.HasProp then
			watch *= 0.3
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
