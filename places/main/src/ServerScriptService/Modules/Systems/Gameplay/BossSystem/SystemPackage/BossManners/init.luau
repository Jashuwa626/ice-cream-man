--!strict

const BossRules = require("./BossRules")
const BossTypes = require("./BossTypes")
const EnchantressManners = require("@self/EnchantressManners")
const FlexerManners = require("@self/FlexerManners")
const GrumpManners = require("@self/GrumpManners")
const MannerKit = require("./MannerKit")
const RegalManners = require("@self/RegalManners")
const ShowmanManners = require("@self/ShowmanManners")
const StargazerManners = require("@self/StargazerManners")

type Rig = BossTypes.Rig

export type Goal = MannerKit.Goal
export type Manners = MannerKit.Manners

const MANNERS: { [BossTypes.Stance]: Manners } = {
	Enchantress = EnchantressManners,
	Flexer = FlexerManners,
	Grump = GrumpManners,
	Regal = RegalManners,
	Showman = ShowmanManners,
	Stargazer = StargazerManners,
}
-- Hair and capes hang from springs. These settle after one small swing.
const FLOW_PULL = 46
const FLOW_DRAG = 7
const FLOW_CATCH = 9 -- how much of a sudden move they stay behind by
const LONGEST_STEP = 1 / 30 -- seconds, or a slow frame would shake them loose

local Module = {}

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
	local foot = Vector3.new(rig.Hip + 1, BossRules.AnkleHeight, 0)
	local hand = Vector3.new(rig.Shoulder.X + 6, 12, -6)
	return {
		Hips = Vector3.yAxis * (rig.Leg + BossRules.AnkleHeight - 1 + math.sin(now * 1.7) * 0.4),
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
		Flow = Vector3.new(math.sin(now * 1.1), 0, math.sin(now * 0.8)) * 0.035,
		FlowSpeed = Vector3.zero,
		Haste = 8,
	}
end

--[[
	Moves a boss's pose toward another one. Every part of it chases where it wants to
	be, so nothing it does ever snaps.
]]
function Module.follow(goal: Goal, wanted: Goal, deltaTime: number)
	local share = 1 - math.exp(-wanted.Haste * deltaTime)
	local leanBefore = goal.Lean + Vector3.new(goal.Nod, goal.Turn, goal.Tilt) * 0.5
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

	local step = math.min(deltaTime, LONGEST_STEP)
	local moved = goal.Lean + Vector3.new(goal.Nod, goal.Turn, goal.Tilt) * 0.5 - leanBefore
	local caught = Vector3.new(moved.X, 0, moved.Z + moved.Y * 0.6) * FLOW_CATCH
	goal.FlowSpeed += ((wanted.Flow - goal.Flow) * FLOW_PULL - goal.FlowSpeed * FLOW_DRAG) * step
	goal.FlowSpeed -= caught
	goal.Flow += goal.FlowSpeed * step
end

--[[
	Whether one of a boss's thumps falls between two ages of its show.
]]
function Module.isThump(stance: BossTypes.Stance, from: number, to: number): boolean
	for _, thump in MANNERS[stance].Thumps do
		if thump >= from and thump < to then
			return true
		end
	end
	return false
end

return Module
