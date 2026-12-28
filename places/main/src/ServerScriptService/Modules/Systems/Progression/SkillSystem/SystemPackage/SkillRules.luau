--!strict

const SkillCatalog = require("./SkillCatalog")

export type Points = { [string]: number? }
export type Answer = "Ready" | "Full" | "Locked" | "NoPoints" | "Switch"

-- An ordinary game pays 100 to 200, so the first level takes about one game and
-- an ultimate skill about a dozen.
const FIRST_LEVEL_EXP = 100
const MORE_EXP_EACH_LEVEL = 15
-- Points a tree needs before each of its tiers opens.
const TIER_POINTS = { 0, 3, 9 }

local Module = {}

local function getMostLevel(tree: SkillCatalog.Tree): number
	-- All the ultimates share one set of points.
	local count = 1
	for _, skill in tree.Skills do
		if skill.Tier ~= SkillCatalog.UltimateTier then
			count += 1
		end
	end
	return count * SkillCatalog.MostPoints + 1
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

--[[
	Returns the ultimate that has the player's points, if any does.
]]
function Module.getUltimate(tree: SkillCatalog.Tree, points: Points): SkillCatalog.Skill?
	for _, skill in tree.Skills do
		if skill.Tier == SkillCatalog.UltimateTier and (points[skill.Id] or 0) > 0 then
			return skill
		end
	end
	return nil
end

--[[
	Returns the points that count when a tree's ultimates share theirs. They all go
	to the chosen one, or without a choice to the one that has the most.
]]
function Module.shareUltimate(tree: SkillCatalog.Tree, points: Points, choice: string?): Points
	local shared = table.clone(points)
	local most = 0
	local owner: string? = nil
	for _, skill in tree.Skills do
		if skill.Tier ~= SkillCatalog.UltimateTier then
			continue
		end
		local count = points[skill.Id] or 0
		if count > most then
			most = count
			owner = skill.Id
		end
		shared[skill.Id] = 0
	end
	local chosen = SkillCatalog.find(choice)
	if chosen and table.find(tree.Skills, chosen) then
		owner = chosen.Id
	end
	if owner then
		shared[owner] = most
	end
	return shared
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
	local ultimate = Module.getUltimate(tree, points)
	if skill.Tier == SkillCatalog.UltimateTier and ultimate and ultimate ~= skill then
		return "Switch"
	elseif (points[skill.Id] or 0) >= SkillCatalog.MostPoints then
		return "Full"
	elseif Module.getPointsToOpen(tree, points, skill.Tier) > 0 then
		return "Locked"
	elseif Module.getUnspent(tree, points, exp) == 0 then
		return "NoPoints"
	end
	return "Ready"
end

--[[
	Spends points at random the way a player could, one at a time in whatever is
	open. Skipped skills stay empty.
]]
function Module.spendAtRandom(
	tree: SkillCatalog.Tree,
	count: number,
	random: Random,
	skipped: { string }
): Points
	local points: Points = {}
	for _ = 1, count do
		local open: { string } = {}
		for _, skill in tree.Skills do
			local isOpen = Module.check(tree, skill, points, math.huge) == "Ready"
			if isOpen and not table.find(skipped, skill.Id) then
				table.insert(open, skill.Id)
			end
		end
		if #open == 0 then
			break
		end
		local id = open[random:NextInteger(1, #open)]
		points[id] = (points[id] or 0) + 1
	end
	return points
end

return Module
