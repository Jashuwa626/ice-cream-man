--!strict

const SkillCatalog = require("./SkillCatalog")

export type Points = { [string]: number? }
export type Answer = "Ready" | "Full" | "Locked" | "NoPoints"

-- An ordinary game pays 100 to 200, so the first level takes about one game and
-- an ultimate skill about a dozen.
const FIRST_LEVEL_EXP = 100
const MORE_EXP_EACH_LEVEL = 15
-- Points a tree needs before each of its tiers opens.
const TIER_POINTS = { 0, 3, 9 }

local Module = {}

local function getMostLevel(tree: SkillCatalog.Tree): number
	return #tree.Skills * SkillCatalog.MostPoints + 1
end

--[[
	Returns the level, the EXP collected toward the next one, and what that one
	costs. The cost is 0 at the last level, which fills the tree.
]]
function Module.getLevel(tree: SkillCatalog.Tree, exp: number): (number, number, number)
	local level = 1
	local left = exp
	local mostLevel = getMostLevel(tree)
	while level < mostLevel do
		local cost = FIRST_LEVEL_EXP + (level - 1) * MORE_EXP_EACH_LEVEL
		if left < cost then
			return level, left, cost
		end
		left -= cost
		level += 1
	end
	return level, 0, 0
end

function Module.getSpent(tree: SkillCatalog.Tree, points: Points): number
	local spent = 0
	for _, skill in tree.Skills do
		spent += points[skill.Id] or 0
	end
	return spent
end

--[[
	Returns how many more points a tier needs in its tree before it opens.
]]
function Module.getPointsToOpen(tree: SkillCatalog.Tree, points: Points, tier: number): number
	return math.max((TIER_POINTS[tier] or 0) - Module.getSpent(tree, points), 0)
end

--[[
	Returns the points a player can still spend. Every level after the first
	gives one.
]]
function Module.getUnspent(tree: SkillCatalog.Tree, points: Points, exp: number): number
	local level = Module.getLevel(tree, exp)
	return math.max(level - 1 - Module.getSpent(tree, points), 0)
end

--[[
	Whether a point can go into a skill right now, and why not.
]]
function Module.check(
	tree: SkillCatalog.Tree,
	skill: SkillCatalog.Skill,
	points: Points,
	exp: number
): Answer
	if (points[skill.Id] or 0) >= SkillCatalog.MostPoints then
		return "Full"
	elseif Module.getPointsToOpen(tree, points, skill.Tier) > 0 then
		return "Locked"
	elseif Module.getUnspent(tree, points, exp) == 0 then
		return "NoPoints"
	end
	return "Ready"
end

return Module
