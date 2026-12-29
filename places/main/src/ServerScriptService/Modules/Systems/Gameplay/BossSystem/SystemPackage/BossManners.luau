--!strict

const BossRules = require("./BossRules")
const BossTypes = require("./BossTypes")

type Rig = BossTypes.Rig

-- Where a boss wants every part of itself, in the units it was sculpted in. The front
-- is along -Z. Hands are in the chest's space and ankles in the ground's, each as if
-- it were the right one: X goes out from the body.
export type Goal = {
	Hips: Vector3, -- over the ground
	Lean: Vector3, -- radians: back, around, and to its left
	Left: Vector3,
	Right: Vector3,
	LeftFoot: Vector3,
	RightFoot: Vector3,
	Nod: number, -- radians, up when positive
	Turn: number,
	Tilt: number,
	Roar: number, -- how far its mouth is open, up to 1
	-- Up to 1, how far the wrists are turned to hold a sheet of paper by its sides.
	Grasp: number,
	Haste: number, -- how fast it gets there: a share of the gap for each second
}

export type Gait = {
	Lift: number, -- of each foot
	Bounce: number,
	Lean: number,
	Sway: number,
	Nod: number,
	Arms: (goal: Goal, rig: Rig, swing: number, now: number) -> (),
}

export type Manners = {
	Idle: (goal: Goal, rig: Rig, now: number) -> (),
	-- With its prop in hand, on its feet or on its throne.
	Rest: (goal: Goal, rig: Rig, now: number) -> (),
	-- What it does to show off, by seconds into it.
	Show: (goal: Goal, rig: Rig, age: number) -> (),
	Thumps: { number }, -- when that shakes the ground
	Sit: (goal: Goal, rig: Rig, now: number) -> (),
	Gait: Gait,
}

local Module = {}

local function ease(share: number): number
	local clamped = math.clamp(share, 0, 1)
	return clamped * clamped * (3 - 2 * clamped)
end

-- From 0 to 1 and back, resting at both ends.
local function rock(now: number, seconds: number): number
	return (math.clamp(math.sin(now * math.pi * 2 / seconds) * 1.6, -1, 1) + 1) / 2
end

local function isBetween(value: number, from: number, to: number): boolean
	return value >= from and value < to
end

local function getThigh(rig: Rig): number
	return rig.Leg * rig.Upper / (rig.Upper + rig.Fore)
end

-- A knee of a seated boss, in its chest's space while it sits up straight.
local function getKnee(rig: Rig, out: number): Vector3
	return Vector3.new(rig.Hip + out, rig.LegWidth / 2, -getThigh(rig) + 3)
end

local function setFeet(goal: Goal, rig: Rig, out: number, ahead: number)
	local foot = Vector3.new(rig.Hip + out, BossRules.AnkleHeight, -getThigh(rig) - ahead)
	goal.LeftFoot = foot
	goal.RightFoot = foot
end

const LINE_SECONDS = 1.3
const LINES = 5

local MANNERS: { [BossTypes.Stance]: Manners } = {
	-- Arms crossed, one foot tapping. Its rest is the morning paper.
	Grump = {
		Idle = function(goal: Goal, rig: Rig, now: number)
			goal.Left = Vector3.new(-9, rig.Shoulder.Y - 15, -25)
			goal.Right = Vector3.new(-9, rig.Shoulder.Y - 8, -27)
			goal.RightFoot += Vector3.new(4, math.max(math.sin(now * 9), 0) * 3, -5)
			goal.Nod = -0.08
			goal.Tilt = math.sin(now * 2.6) * 0.07
		end,
		Rest = function(goal: Goal, rig: Rig, now: number)
			-- Every few seconds the paper gets an angry shake.
			local shake = math.max(math.sin(now * 1.7) - 0.8, 0) * math.sin(now * 34) * 9
			local hand = Vector3.new(BossRules.PaperReach, rig.Shoulder.Y - 6 + shake, -23)
			goal.Left = hand
			goal.Right = hand
			goal.Grasp = 1
			-- It reads line by line, down the page and back to the top.
			local line = now / LINE_SECONDS
			local along = math.min(line % 1 / 0.85, 1)
			goal.Turn = (0.5 - along) * 0.3
			goal.Nod = -0.2 - math.floor(line) % LINES / LINES * 0.16
			goal.Haste = 14
		end,
		Show = function(goal: Goal, rig: Rig, age: number)
			goal.Lean = Vector3.new(-0.1, 0, 0)
			if age < 1.8 then
				-- Two stomps, like a child that was told no.
				local lift = math.max(math.sin(age / 0.9 * math.pi * 2 - math.pi / 2), 0)
				goal.RightFoot += Vector3.new(3, lift * 14, -6)
				goal.Left = Vector3.new(rig.Shoulder.X + 8, 12, -8)
				goal.Right = goal.Left
				goal.Roar = 0.4
			else
				goal.Left = Vector3.new(rig.Shoulder.X + 6, 10, -4)
				goal.Right = rig.Shoulder + Vector3.new(4, 20 + math.sin(age * 22) * 6, -20)
				goal.Roar = 1
			end
			goal.Haste = 18
		end,
		Thumps = { 0.9, 1.8 },
		Sit = function(goal: Goal, rig: Rig, now: number)
			setFeet(goal, rig, 9, 0)
			goal.Lean = Vector3.new(-0.22, 0, 0)
			local fist = getKnee(rig, 10) + Vector3.new(0, 7, -4)
			goal.Left = fist
			goal.Right = fist + Vector3.yAxis * math.max(math.sin(now * 5) - 0.6, 0) * 8
			goal.Nod = 0.12
			goal.Tilt = math.sin(now * 2.6) * 0.06
		end,
		Gait = {
			Lift = 13,
			Bounce = 3,
			Lean = -0.16,
			Sway = 0.1,
			Nod = 0,
			Arms = function(goal: Goal, rig: Rig, swing: number)
				goal.Left = Vector3.new(rig.Shoulder.X + 8, 12, -8 - swing * 14)
				goal.Right = Vector3.new(rig.Shoulder.X + 8, 12, -8 + swing * 14)
			end,
		},
	},
	-- Hands on its hips, laughing. Its rest is a juggling act.
	Showman = {
		Idle = function(goal: Goal, rig: Rig, now: number)
			local laugh = rock(now, 5)
			goal.Hips += Vector3.yAxis * laugh * math.sin(now * 14) * 0.8
			goal.Left = Vector3.new(rig.Shoulder.X + 9, 12, -6)
			goal.Right = goal.Left
			goal.Lean = Vector3.new(0.05 + laugh * 0.08, math.sin(now * 0.8) * 0.14, 0)
			goal.Roar = laugh * (0.5 + 0.3 * math.sin(now * 14))
			goal.Nod = laugh * 0.16
		end,
		Rest = function(goal: Goal, rig: Rig, now: number)
			local throw = math.sin(now * 7)
			goal.Left = Vector3.new(10, rig.Shoulder.Y - 14 + throw * 3, -26)
			goal.Right = Vector3.new(10, rig.Shoulder.Y - 14 - throw * 3, -26)
			goal.Nod = 0.26
			goal.Tilt = math.sin(now * 3.5) * 0.08
			goal.Roar = 0.35
			goal.Haste = 20
		end,
		Show = function(goal: Goal, rig: Rig, age: number)
			if age < 1.6 then
				-- A deep bow, with the hand swept across.
				local bow = math.sin(math.clamp(age / 1.6, 0, 1) * math.pi)
				goal.Lean = Vector3.new(-0.62 * bow, 0, 0)
				goal.LeftFoot += Vector3.new(0, 0, 12 * bow)
				goal.Left = Vector3.new(rig.Shoulder.X + 18, rig.Shoulder.Y, 10)
				goal.Right = Vector3.new(-6 + 20 * (1 - bow), 18, -22)
			else
				local wave = math.sin(age * 9) * 4
				goal.Lean = Vector3.new(0.16, 0, 0)
				goal.Left = rig.Shoulder + Vector3.new(24, 20 + wave, -10)
				goal.Right = rig.Shoulder + Vector3.new(24, 20 - wave, -10)
				goal.Roar = 1
				goal.Nod = 0.12
			end
			goal.Haste = 14
		end,
		Thumps = { 1.9 },
		Sit = function(goal: Goal, rig: Rig, now: number)
			-- Sprawled out, with a leg thrown over the armrest.
			setFeet(goal, rig, 4, 6)
			goal.RightFoot =
				Vector3.new(rig.Hip + 26, BossRules.getSeat(rig) + 4, -getThigh(rig) * 0.8)
			goal.RightFoot += Vector3.yAxis * math.sin(now * 3) * 2.4
			goal.Lean = Vector3.new(0.08, 0, 0.2)
			goal.Left = rig.Shoulder + Vector3.new(20, 0, 2)
			local sweep = rock(now, 6)
			goal.Right = Vector3.new(rig.Shoulder.X - 4 + sweep * 18, rig.Shoulder.Y - 14, -24)
			goal.Tilt = -0.12
			goal.Roar = 0.2
		end,
		Gait = {
			Lift = 16,
			Bounce = 5,
			Lean = 0.08,
			Sway = 0.12,
			Nod = 0.08,
			Arms = function(goal: Goal, rig: Rig, swing: number, now: number)
				goal.Left = Vector3.new(rig.Shoulder.X + 8, 16, -10 - swing * 12)
				goal.Right = rig.Shoulder + Vector3.new(12 + math.sin(now * 7) * 8, 20, -14)
			end,
		},
	},
	-- A hand behind its back, and one for its glasses. Its rest is a good book.
	Schemer = {
		Idle = function(goal: Goal, rig: Rig, now: number)
			local lift = math.clamp(math.sin(now * 0.8) * 3 - 1.6, 0, 1)
			local low = Vector3.new(rig.Shoulder.X + 5, 20, -6)
			local glasses = Vector3.new(5.5, rig.Neck.Y + 1, rig.Neck.Z - 15)
			goal.Left = Vector3.new(2, 14, 13)
			goal.Right = low:Lerp(glasses, lift)
			goal.Lean = Vector3.new(0.03, math.sin(now * 0.5) * 0.08, 0)
			goal.LeftFoot += Vector3.new(0, 0, 4)
			goal.Nod = 0.06
		end,
		Rest = function(goal: Goal, rig: Rig, now: number)
			-- A page every few seconds.
			local page = (now % 2.8) / 2.8
			local flick = math.sin(math.clamp(page / 0.3, 0, 1) * math.pi)
			goal.Left = Vector3.new(3, rig.Shoulder.Y - 12, -26)
			goal.Right =
				Vector3.new(12 - flick * 13, rig.Shoulder.Y - 12 + flick * 5, -24 - flick * 4)
			goal.Nod = -0.3
			goal.Turn = 0.12 - page * 0.24
		end,
		Show = function(goal: Goal, rig: Rig, age: number)
			goal.Left = Vector3.new(2, 14, 13)
			goal.Lean = Vector3.new(0.05, 0.1, 0)
			if age < 1.5 then
				goal.Right = Vector3.new(5.5, rig.Neck.Y + 1, rig.Neck.Z - 15)
				goal.Nod = -0.1 + ease(age / 1.2) * 0.2
			else
				-- One finger, wagged. No, no, no.
				local wag = math.sin((age - 1.5) * 9)
				goal.Right = rig.Shoulder + Vector3.new(5 + wag * 7, 14, -22)
				goal.Tilt = 0.12 + wag * 0.05
				goal.Roar = 0.25
			end
			goal.Haste = 9
		end,
		Thumps = {},
		Sit = function(goal: Goal, rig: Rig, now: number)
			-- One leg over the other, fingertips together.
			setFeet(goal, rig, 0, 2)
			goal.RightFoot = Vector3.new(
				-rig.Hip - 7,
				BossRules.getSeat(rig) - rig.Leg * 0.18,
				-getThigh(rig) - rig.Leg * 0.36
			)
			local tap = math.max(math.sin(now * 4), 0) * 1.4
			goal.Left = Vector3.new(1 + tap, rig.Shoulder.Y - 20, -22)
			goal.Right = goal.Left
			goal.Lean = Vector3.new(0.1, 0, 0)
			goal.Tilt = 0.08
			goal.Nod = -0.08
		end,
		Gait = {
			Lift = 6,
			Bounce = 1,
			Lean = 0.03,
			Sway = 0.02,
			Nod = 0.05,
			Arms = function(goal: Goal)
				goal.Left = Vector3.new(2, 14, 13)
				goal.Right = Vector3.new(2, 17, 13)
			end,
		},
	},
	-- One pose after another. Its rest is a set of curls.
	Flexer = {
		Idle = function(goal: Goal, rig: Rig, now: number)
			local pose = rock(now, 7)
			local proud = rig.Shoulder + Vector3.new(9, 21 + math.sin(now * 7) * 0.7, -6)
			local low = Vector3.new(rig.Shoulder.X - 6, 12, -22)
			goal.Left = low:Lerp(proud, pose)
			goal.Right = goal.Left
			goal.Lean = Vector3.new(0.06, math.sin(now * 0.45) * 0.25, 0)
			goal.LeftFoot += Vector3.new(4, 0, -4)
			goal.RightFoot += Vector3.new(4, 0, 4)
			goal.Turn = math.sin(now * 0.45) * 0.5
			goal.Roar = 0.2
		end,
		Rest = function(goal: Goal, rig: Rig, now: number)
			local curl = rock(now, 1.7)
			local down = Vector3.new(rig.Shoulder.X + 7, 16, -16)
			local up = Vector3.new(rig.Shoulder.X + 5, rig.Shoulder.Y + 3, -22)
			goal.Left = down:Lerp(up, curl)
			goal.Right = down:Lerp(up, 1 - curl)
			-- It watches whichever arm is up.
			goal.Turn = (curl - 0.5) * 0.9
			goal.Roar = 0.4
			goal.Haste = 14
		end,
		Show = function(goal: Goal, rig: Rig, age: number)
			goal.LeftFoot += Vector3.new(5, 0, -4)
			goal.RightFoot += Vector3.new(5, 0, 4)
			if age < 2.1 then
				-- Bring it on: an open hand held out, and curled in twice.
				local beckon = math.max(math.sin((age - 0.4) * math.pi * 2 / 0.75), 0)
				local out = rig.Shoulder + Vector3.new(-4, -6, -34)
				goal.Right = if age < 0.4
					then out
					else out:Lerp(rig.Shoulder + Vector3.new(0, 4, -18), beckon)
				goal.Left = Vector3.new(rig.Shoulder.X + 6, 10, -6)
				goal.Lean = Vector3.new(0.04, 0.25, 0)
				goal.Nod = 0.14 * beckon
				goal.Tilt = 0.1
			else
				goal.Left = rig.Shoulder + Vector3.new(9, 22, -6)
				goal.Right = goal.Left
				goal.Lean = Vector3.new(0.12, 0, math.sin(age * 40) * 0.01)
				goal.Roar = 1
			end
			goal.Haste = 18
		end,
		Thumps = { 2.2 },
		Sit = function(goal: Goal, rig: Rig, now: number)
			-- As much of the bench as one pair of legs can take up.
			setFeet(goal, rig, 17, 0)
			local curl = rock(now, 2.2)
			goal.Lean = Vector3.new(-0.12, 0, -0.08)
			goal.Left = getKnee(rig, 12) + Vector3.new(0, 8, 0)
			goal.Right = getKnee(rig, 6)
				+ Vector3.new(0, 10 + curl * (rig.Shoulder.Y - 14), -8 + curl * 2)
			goal.Turn = -0.12
			goal.Nod = 0.1
			goal.Tilt = 0.08
		end,
		Gait = {
			Lift = 9,
			Bounce = 2,
			Lean = 0.08,
			Sway = 0.16,
			Nod = 0.1,
			Arms = function(goal: Goal, rig: Rig, swing: number)
				-- Lats too wide for its arms to hang down.
				goal.Left = Vector3.new(rig.Shoulder.X + 14, 18, -4 - swing * 10)
				goal.Right = Vector3.new(rig.Shoulder.X + 14, 18, -4 + swing * 10)
			end,
		},
	},
	-- Hands that just hang there. Its rest is a tub of ice cream, under its own cloud.
	Moper = {
		Idle = function(goal: Goal, rig: Rig, now: number)
			local sway = math.sin(now * 0.7) * 2.5
			goal.Left = Vector3.new(rig.Shoulder.X + 3 + sway, 3, -10)
			goal.Right = Vector3.new(rig.Shoulder.X + 3 - sway, 3, -10)
			goal.Lean = Vector3.new(-0.16, 0, sway * 0.02)
			goal.Nod = -0.24
			goal.Tilt = math.sin(now * 0.7) * 0.07
			goal.RightFoot += Vector3.new(-3, 0, -3)
		end,
		Rest = function(goal: Goal, rig: Rig, now: number)
			local bite = rock(now, 3.2)
			local tub = Vector3.new(3, rig.Shoulder.Y - 22, -26)
			goal.Left = tub
			goal.Right = Vector3.new(-1, tub.Y + 7, -26)
				:Lerp(Vector3.new(3, rig.Neck.Y + 1, rig.Neck.Z - 17), bite)
			goal.Lean = Vector3.new(-0.1, 0, 0)
			goal.Nod = -0.18
			goal.Roar = if bite > 0.7 then 0.5 else 0.05
		end,
		Show = function(goal: Goal, rig: Rig, age: number)
			if age < 1 then
				-- A breath in, and then it all goes out of it.
				local sigh = ease(age / 0.9)
				goal.Left = Vector3.new(rig.Shoulder.X + 6, 8 + sigh * 4, -8)
				goal.Right = goal.Left
				goal.Lean = Vector3.new(0.1 * sigh, 0, 0)
				goal.Nod = 0.15 * sigh
			elseif age < 2.5 then
				goal.Left = Vector3.new(rig.Shoulder.X + 2, 0, -14)
				goal.Right = Vector3.new(1, rig.Neck.Y + 4, rig.Neck.Z - 17)
				goal.Lean = Vector3.new(-0.3, 0, 0)
				goal.Nod = -0.3
				goal.Tilt = math.sin(age * 5) * 0.08
				goal.Roar = 0.2
			else
				-- The smallest wave there is.
				goal.Left = Vector3.new(rig.Shoulder.X + 2, 0, -14)
				goal.Right = Vector3.new(rig.Shoulder.X + 2 + math.sin(age * 9) * 4, 38, -26)
				goal.Lean = Vector3.new(-0.2, 0, 0.08)
				goal.Nod = -0.1
				goal.Tilt = 0.16
			end
			goal.Haste = 7
		end,
		Thumps = {},
		Sit = function(goal: Goal, rig: Rig, now: number)
			-- Knees together, chin in its hand.
			setFeet(goal, rig, -3, -6)
			local sigh = math.sin(now * 0.7)
			goal.Lean = Vector3.new(-0.3 + sigh * 0.03, 0, -0.1)
			goal.Right = Vector3.new(3, rig.Neck.Y - 6, rig.Neck.Z - 14)
			goal.Left = Vector3.new(4, 16, -22)
			goal.Nod = 0.08
			goal.Tilt = -0.2
		end,
		Gait = {
			Lift = 2.5,
			Bounce = 0.6,
			Lean = -0.24,
			Sway = 0.07,
			Nod = -0.26,
			Arms = function(goal: Goal, rig: Rig, swing: number)
				goal.Left = Vector3.new(rig.Shoulder.X + 2, 0, -14 - swing * 4)
				goal.Right = Vector3.new(rig.Shoulder.X + 2, 0, -14 + swing * 4)
			end,
		},
	},
	-- An open palm for everybody's worship. Its rest is a mirror.
	Tyrant = {
		Idle = function(goal: Goal, rig: Rig, now: number)
			goal.Left =
				Vector3.new(rig.Shoulder.X + 14, rig.Shoulder.Y - 8 + math.sin(now * 0.9) * 2, -20)
			goal.Right = Vector3.new(rig.Shoulder.X + 7, rig.Shoulder.Y - 20, -20)
			goal.Lean = Vector3.new(0.08, math.sin(now * 0.4) * 0.1, 0)
			goal.LeftFoot += Vector3.new(2, 0, -5)
			-- It looks down on everything.
			goal.Nod = 0.06
			goal.Tilt = math.sin(now * 0.6) * 0.05
		end,
		Rest = function(goal: Goal, rig: Rig, now: number)
			goal.Left = Vector3.new(6, rig.Shoulder.Y + 4, -30)
			goal.Right = Vector3.new(rig.Shoulder.X + 9, 18, -16)
			goal.Turn = math.sin(now * 1.3) * 0.34
			goal.Tilt = math.sin(now * 1.3) * 0.12
			goal.Nod = 0.04
			goal.Roar = 0.12
		end,
		Show = function(goal: Goal, rig: Rig, age: number)
			goal.LeftFoot += Vector3.new(3, 0, -8)
			if age < 1.6 then
				goal.Right = rig.Shoulder + Vector3.new(6, 24, -14)
				goal.Left = Vector3.new(rig.Shoulder.X + 14, rig.Shoulder.Y - 6, -18)
				goal.Lean = Vector3.new(0.14, 0, 0)
				goal.Nod = 0.16
				goal.Roar = 0.3
			else
				-- Kneel: the other hand points at the floor.
				goal.Right = Vector3.new(rig.Shoulder.X + 9, 18, -18)
				goal.Left = Vector3.new(4, 14, -36)
				goal.Lean = Vector3.new(0.04, 0, 0)
				goal.Nod = 0.04
				goal.Roar = 1
			end
			goal.Haste = 12
		end,
		Thumps = { 1.7 },
		Sit = function(goal: Goal, rig: Rig, now: number)
			-- A cheek on its fist, bored already.
			setFeet(goal, rig, 3, 0)
			goal.RightFoot += Vector3.new(2, 0, -8)
			goal.Lean = Vector3.new(0.05, 0, 0.1)
			goal.Left = Vector3.new(9, rig.Neck.Y + 3, rig.Neck.Z - 7)
			goal.Right = Vector3.new(rig.Shoulder.X + 9, 20 + math.sin(now * 0.9), -16)
			goal.Tilt = 0.2
			goal.Nod = 0.04
		end,
		Gait = {
			Lift = 8,
			Bounce = 1.5,
			Lean = 0.08,
			Sway = 0.03,
			Nod = 0.12,
			Arms = function(goal: Goal, rig: Rig, swing: number)
				goal.Left = Vector3.new(rig.Shoulder.X + 6, 16, -8 - swing * 10)
				goal.Right = Vector3.new(rig.Shoulder.X + 8, 20, -18)
			end,
		},
	},
}

--[[
	Returns how a kind of boss carries itself.
]]
function Module.get(stance: BossTypes.Stance): Manners
	return MANNERS[stance]
end

--[[
	Returns a boss that stands with its arms down and does nothing.
]]
function Module.getPlain(rig: Rig, now: number): Goal
	local foot = Vector3.new(rig.Hip + 2, BossRules.AnkleHeight, 0)
	local hand = Vector3.new(rig.Shoulder.X + 6, 12, -6)
	return {
		Hips = Vector3.yAxis * (rig.Leg + BossRules.AnkleHeight - 1.5 + math.sin(now * 1.7) * 0.4),
		Lean = Vector3.zero,
		Left = hand,
		Right = hand,
		LeftFoot = foot,
		RightFoot = foot,
		Nod = 0,
		Turn = 0,
		Tilt = 0,
		Roar = 0.05,
		Grasp = 0,
		Haste = 8,
	}
end

--[[
	Moves a boss's pose toward another one. Every part of it chases where it wants to
	be, so nothing it does ever snaps.
]]
function Module.follow(goal: Goal, wanted: Goal, deltaTime: number)
	local share = 1 - math.exp(-wanted.Haste * deltaTime)
	goal.Hips = goal.Hips:Lerp(wanted.Hips, share)
	goal.Lean = goal.Lean:Lerp(wanted.Lean, share)
	goal.Left = goal.Left:Lerp(wanted.Left, share)
	goal.Right = goal.Right:Lerp(wanted.Right, share)
	goal.LeftFoot = goal.LeftFoot:Lerp(wanted.LeftFoot, share)
	goal.RightFoot = goal.RightFoot:Lerp(wanted.RightFoot, share)
	goal.Nod += (wanted.Nod - goal.Nod) * share
	goal.Turn += (wanted.Turn - goal.Turn) * share
	goal.Tilt += (wanted.Tilt - goal.Tilt) * share
	goal.Grasp += (wanted.Grasp - goal.Grasp) * share
	goal.Roar += (wanted.Roar - goal.Roar) * share
end

--[[
	Whether one of a boss's thumps falls between two ages of its show.
]]
function Module.isThump(stance: BossTypes.Stance, from: number, to: number): boolean
	for _, thump in MANNERS[stance].Thumps do
		if isBetween(thump, from, to) then
			return true
		end
	end
	return false
end

return Module
