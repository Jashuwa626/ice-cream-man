--!strict

const Shapes = require("@game/ServerScriptService/Modules/Utilities/Shapes")

export type Kind = "Pine" | "Fir" | "Oak" | "Birch" | "Cypress" | "Palm" | "Blossom" | "Bare"

export type TreePlan = {
	Kind: Kind,
	Position: Vector3,
	Scale: number,
	IsDetailed: boolean,
	IsFar: boolean?, -- too deep in the wood for anybody to see its trunk
}

export type Piece = {
	Part: BasePart,
	Offset: CFrame, -- from the tree's root, at rest
	Looseness: number, -- 0 at the roots to 1 at the top
}

export type Tree = {
	Root: CFrame,
	Pieces: { Piece },
}

type Grower = (tree: Tree, plan: TreePlan, random: Random, parent: Instance) -> ()

const BARK = {
	Color3.fromRGB(104, 84, 68),
	Color3.fromRGB(88, 72, 60),
	Color3.fromRGB(120, 98, 80),
}
const BIRCH_BARK = Color3.fromRGB(206, 200, 188)
const PALM_BARK = Color3.fromRGB(142, 122, 100)
-- Darkest first. A tree goes from its first tone at the foot to the next one up.
const NEEDLES = {
	Color3.fromRGB(46, 82, 58),
	Color3.fromRGB(56, 98, 62),
	Color3.fromRGB(70, 114, 68),
	Color3.fromRGB(86, 128, 74),
}
const LEAVES = {
	Color3.fromRGB(84, 126, 62),
	Color3.fromRGB(100, 144, 70),
	Color3.fromRGB(122, 162, 80),
}
const BIRCH_LEAVES = {
	Color3.fromRGB(160, 160, 72),
	Color3.fromRGB(176, 172, 78),
	Color3.fromRGB(192, 182, 86),
}
const PETALS = {
	Color3.fromRGB(202, 112, 148),
	Color3.fromRGB(222, 138, 170),
	Color3.fromRGB(236, 166, 190),
}
const DEAD_BARK = Color3.fromRGB(74, 62, 72)
const FRONDS = { Color3.fromRGB(86, 138, 70), Color3.fromRGB(108, 158, 80) }
const DRY_FROND = Color3.fromRGB(148, 126, 86)

const FROND_COUNT = 9
const PALM_SEGMENTS = 5

local Module = {}

local function pick<T>(list: { T }, random: Random): T
	return list[random:NextInteger(1, #list)]
end

local function addPiece(
	tree: Tree,
	part: BasePart,
	offset: CFrame,
	looseness: number,
	parent: Instance
)
	part.CFrame = tree.Root * offset
	part.Parent = parent
	table.insert(tree.Pieces, { Part = part, Offset = offset, Looseness = looseness })
end

local function addTrunk(tree: Tree, width: number, height: number, color: Color3, parent: Instance)
	addPiece(
		tree,
		Shapes.column("Trunk", width, height + 2, CFrame.identity, color, {
			Material = Enum.Material.Wood,
		}),
		CFrame.new(0, height / 2 - 1, 0) * CFrame.Angles(0, 0, math.rad(90)),
		0.2,
		parent
	)
end

-- Skirts of needles that shrink toward the tip, each a little turned and tilted.
local function addSkirts(
	tree: Tree,
	plan: TreePlan,
	random: Random,
	parent: Instance,
	shape: { From: number, To: number, Width: number, Tiers: number }
)
	local tiers = if plan.IsFar
		then 2
		elseif plan.IsDetailed then shape.Tiers
		else math.max(shape.Tiers - 2, 3)
	local tone = random:NextInteger(1, #NEEDLES - 1)
	local span = shape.To - shape.From
	for tier = 1, tiers do
		local share = (tier - 1) / tiers
		local width = shape.Width * (1 - share * 0.78) * random:NextNumber(0.92, 1.08)
		-- Overlapping by half hides the trunk between two skirts.
		local height = span / tiers * 1.75
		local bottom = shape.From + span * share
		addPiece(
			tree,
			Shapes.cone(
				"Needles",
				width,
				height,
				CFrame.identity,
				NEEDLES[tone + (if share >= 0.5 then 1 else 0)]
			),
			CFrame.new(0, bottom + height / 2, 0)
				* CFrame.Angles(
					random:NextNumber(-0.05, 0.05),
					random:NextNumber(0, 6),
					random:NextNumber(-0.05, 0.05)
				),
			0.35 + share * 0.65,
			parent
		)
	end
end

local function growPine(tree: Tree, plan: TreePlan, random: Random, parent: Instance)
	local scale = plan.Scale
	local height = random:NextNumber(27, 38) * scale
	if not plan.IsFar then
		addTrunk(tree, 1.7 * scale, height * 0.6, pick(BARK, random), parent)
	end
	addSkirts(tree, plan, random, parent, {
		From = height * 0.28,
		To = height * 0.92,
		Width = 11.5 * scale,
		Tiers = 6,
	})
end

local function growFir(tree: Tree, plan: TreePlan, random: Random, parent: Instance)
	local scale = plan.Scale
	local height = random:NextNumber(19, 27) * scale
	if not plan.IsFar then
		addTrunk(tree, 1.8 * scale, height * 0.3, pick(BARK, random), parent)
	end
	addSkirts(tree, plan, random, parent, {
		From = 2.4 * scale,
		To = height * 0.9,
		Width = 13.5 * scale,
		Tiers = 5,
	})
end

-- Slabs of leaves, cut square and set at angles, stacked around the trunk.
local function addLeafSlabs(
	tree: Tree,
	random: Random,
	parent: Instance,
	shape: {
		From: number,
		To: number,
		Width: number,
		Count: number,
		Colors: { Color3 },
	}
)
	for slab = 1, shape.Count do
		local share = (slab - 0.5) / shape.Count
		-- Widest a third of the way up, like a crown grown in the open.
		local bulge = math.sin(math.pi * (0.28 + share * 0.66))
		local width = shape.Width * (0.5 + 0.5 * bulge) * random:NextNumber(0.85, 1.1)
		local reach = if slab == shape.Count then 0 else shape.Width * 0.24 * bulge
		local around = slab * 2.4
		addPiece(
			tree,
			Shapes.block(
				"Leaves",
				Vector3.new(width, width * random:NextNumber(0.42, 0.58), width * 0.86),
				CFrame.identity,
				shape.Colors[math.clamp(math.ceil(share * #shape.Colors), 1, #shape.Colors)],
				{ Material = Enum.Material.SmoothPlastic }
			),
			CFrame.new(
				math.cos(around) * reach,
				shape.From + (shape.To - shape.From) * share,
				math.sin(around) * reach
			)
				* CFrame.Angles(
					random:NextNumber(-0.3, 0.3),
					random:NextNumber(0, 6),
					random:NextNumber(-0.3, 0.3)
				),
			0.5 + share * 0.5,
			parent
		)
	end
end

local function growCrown(
	tree: Tree,
	plan: TreePlan,
	random: Random,
	parent: Instance,
	leaves: { Color3 },
	width: number,
	slabs: number
)
	local scale = plan.Scale
	local height = random:NextNumber(9, 13) * scale
	local bark = pick(BARK, random)
	if not plan.IsFar then
		addTrunk(tree, 2.3 * scale, height + 3 * scale, bark, parent)
	end
	if plan.IsDetailed then
		for limb = 1, 3 do
			local length = 7 * scale
			addPiece(
				tree,
				Shapes.block(
					"Limb",
					Vector3.new(0.9 * scale, length, 0.9 * scale),
					CFrame.identity,
					bark,
					{ Material = Enum.Material.Wood }
				),
				CFrame.new(0, height * 0.8, 0)
					* CFrame.Angles(0, limb * 2.1, 0)
					* CFrame.Angles(0, 0, -0.8)
					* CFrame.new(0, length / 2, 0),
				0.35,
				parent
			)
		end
	end
	addLeafSlabs(tree, random, parent, {
		From = height * 0.92,
		To = height + 11 * scale,
		Width = width * scale,
		Count = if plan.IsDetailed then slabs else slabs // 2,
		Colors = leaves,
	})
end

local function growOak(tree: Tree, plan: TreePlan, random: Random, parent: Instance)
	growCrown(tree, plan, random, parent, LEAVES, 14, 8)
end

local function growBlossom(tree: Tree, plan: TreePlan, random: Random, parent: Instance)
	growCrown(tree, plan, random, parent, PETALS, 9.5, 14)
end

-- A dead tree, all crooked limbs that fork toward the sky.
local function growBare(tree: Tree, plan: TreePlan, random: Random, parent: Instance)
	local function addLimb(foot: CFrame, length: number, width: number, forks: number)
		addPiece(
			tree,
			Shapes.block(
				"Limb",
				Vector3.new(width, length, width),
				CFrame.identity,
				DEAD_BARK,
				{ Material = Enum.Material.Wood }
			),
			foot * CFrame.new(0, length / 2, 0),
			0.15 * (3 - forks),
			parent
		)
		if forks == 0 then
			return
		end
		local tip = foot * CFrame.new(0, length * 0.94, 0)
		local turn = random:NextNumber(0, 6)
		for fork = 1, 3 do
			local bent = tip
				* CFrame.Angles(0, turn + fork * 2.1, 0)
				* CFrame.Angles(0, 0, random:NextNumber(0.4, 0.95))
			addLimb(bent, length * random:NextNumber(0.5, 0.78), width * 0.58, forks - 1)
		end
	end
	addLimb(CFrame.new(0, -1, 0), 10 * plan.Scale, 2.2 * plan.Scale, 2)
end

local function growBirch(tree: Tree, plan: TreePlan, random: Random, parent: Instance)
	local scale = plan.Scale
	local height = random:NextNumber(12, 16) * scale
	if not plan.IsFar then
		addTrunk(tree, 1.2 * scale, height + 4 * scale, BIRCH_BARK, parent)
	end
	addLeafSlabs(tree, random, parent, {
		From = height * 0.75,
		To = height + 11 * scale,
		Width = 8.5 * scale,
		Count = if plan.IsDetailed then 7 else 4,
		Colors = BIRCH_LEAVES,
	})
end

local function growCypress(tree: Tree, plan: TreePlan, random: Random, parent: Instance)
	local scale = plan.Scale
	local height = random:NextNumber(22, 30) * scale
	if not plan.IsFar then
		addTrunk(tree, 1.4 * scale, 4 * scale, pick(BARK, random), parent)
	end
	local tone = random:NextInteger(1, #NEEDLES)
	for layer = 0, 1 do
		addPiece(
			tree,
			Shapes.cone(
				"Needles",
				(6.4 - layer * 1.6) * scale,
				height * (1 - layer * 0.3),
				CFrame.identity,
				NEEDLES[tone]
			),
			CFrame.new(0, 1.6 * scale + height * (0.5 + layer * 0.24), 0),
			0.6 + layer * 0.3,
			parent
		)
	end
end

-- A blade that starts square and ends in a point, bent once on the way out.
local function addFrond(tree: Tree, at: CFrame, scale: number, color: Color3, parent: Instance)
	local options: Shapes.ShapeOptions = { Material = Enum.Material.SmoothPlastic }
	local inner = 4.6 * scale
	local outer = 6 * scale
	local width = 2 * scale
	local thickness = 0.22 * scale
	addPiece(
		tree,
		Shapes.block("Frond", Vector3.new(inner, thickness, width), CFrame.identity, color, options),
		at * CFrame.new(inner / 2, 0, 0),
		0.8,
		parent
	)
	-- The wedge lies flat, with its point outward.
	local flat = CFrame.fromMatrix(Vector3.zero, Vector3.yAxis, -Vector3.zAxis, -Vector3.xAxis)
	addPiece(
		tree,
		Shapes.wedge("Frond", Vector3.new(thickness, width, outer), CFrame.identity, color, options),
		at
			* CFrame.new(inner * 0.97, 0, 0)
			* CFrame.Angles(0, 0, -0.55)
			* CFrame.new(outer / 2, 0, 0)
			* flat,
		1,
		parent
	)
end

local function growPalm(tree: Tree, plan: TreePlan, random: Random, parent: Instance)
	local scale = plan.Scale
	local height = random:NextNumber(18, 24) * scale
	local lean = random:NextNumber(1, 3.4) * scale
	local segments = if plan.IsDetailed then PALM_SEGMENTS else 2
	local function getPoint(share: number): Vector3
		return Vector3.new(lean * share * share, height * share, 0)
	end
	local top = CFrame.identity
	for segment = 1, segments do
		local from = getPoint((segment - 1) / segments)
		local to = getPoint(segment / segments)
		local up = (to - from).Unit
		local turn = CFrame.fromMatrix(Vector3.zero, up:Cross(Vector3.zAxis), up)
		addPiece(
			tree,
			Shapes.column(
				"Trunk",
				(1.7 - segment / segments * 0.6) * scale,
				(to - from).Magnitude * 1.03,
				CFrame.identity,
				PALM_BARK,
				{ Material = Enum.Material.Wood }
			),
			CFrame.new((from + to) / 2) * turn * CFrame.Angles(0, 0, math.rad(90)),
			segment / segments * 0.4,
			parent
		)
		top = CFrame.new(to) * turn
	end
	local fronds = if plan.IsDetailed then FROND_COUNT else 7
	for frond = 1, fronds do
		addFrond(
			tree,
			top
				* CFrame.Angles(0, frond / fronds * math.pi * 2, 0)
				* CFrame.Angles(0, 0, random:NextNumber(-0.12, 0.42)),
			scale * random:NextNumber(0.9, 1.1),
			FRONDS[frond % 2 + 1],
			parent
		)
	end
	if not plan.IsDetailed then
		return
	end
	-- The skirt of dead leaves every street palm wears under its crown.
	addPiece(
		tree,
		Shapes.cone("DryFronds", 3.2 * scale, 4 * scale, CFrame.identity, DRY_FROND),
		top * CFrame.new(0, -1.7 * scale, 0),
		0.6,
		parent
	)
end

const GROWERS: { [Kind]: Grower } = {
	Pine = growPine,
	Fir = growFir,
	Oak = growOak,
	Birch = growBirch,
	Cypress = growCypress,
	Palm = growPalm,
	Blossom = growBlossom,
	Bare = growBare,
}

--[[
	Grows one tree of the planned kind. Detailed trees cost more parts, for the
	rows a player sees up close.
]]
function Module.build(plan: TreePlan, random: Random, parent: Instance): Tree
	local tree: Tree = {
		Root = CFrame.new(plan.Position) * CFrame.Angles(0, random:NextNumber(0, math.pi * 2), 0),
		Pieces = {},
	}
	GROWERS[plan.Kind](tree, {
		Kind = plan.Kind,
		Position = plan.Position,
		Scale = plan.Scale * random:NextNumber(0.85, 1.2),
		IsDetailed = plan.IsDetailed,
		IsFar = plan.IsFar,
	}, random, parent)
	return tree
end

--[[
	Wraps parts that already exist as something that sways like a tree.
]]
function Module.wrap(root: CFrame, parts: { BasePart }): Tree
	local tree: Tree = { Root = root, Pieces = {} }
	for _, part in parts do
		table.insert(tree.Pieces, {
			Part = part,
			Offset = root:ToObjectSpace(part.CFrame),
			Looseness = 1,
		})
	end
	return tree
end

Module.Needles = NEEDLES
Module.Leaves = LEAVES

return Module
