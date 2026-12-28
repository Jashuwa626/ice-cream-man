--!strict

const CollectionService = game:GetService("CollectionService")
const RunService = game:GetService("RunService")

const Shapes = require("@game/ServerScriptService/Modules/Utilities/Shapes")
const TreeBuilder = require("./TreeBuilder")

export type TreeRow = {
	Spots: { Vector3 },
	IsDetailed: boolean,
	IsFar: boolean?,
	Scale: number?,
	-- Repeating a kind makes it more common.
	Kinds: { TreeBuilder.Kind },
}

type Swayer = {
	Tree: TreeBuilder.Tree,
	Position: Vector3,
	Phase: number,
	Lean: number, -- the jiggle spring's stretch
	LeanSpeed: number,
}

-- One place's scenery, replaced as a whole.
export type Group = {
	Folder: Folder,
	Swayers: { Swayer },
}

const SWAY_DISTANCE = 170
const SWAY_ANGLE = math.rad(0.7)
const SWAY_SPEED = 1.1
const MOST_LEAN = 0.09

-- Stiff wood: a knocked tree shudders once or twice and stands still.
const JIGGLE_STIFFNESS = 120
const JIGGLE_DAMPING = 11
const JIGGLE_KICK_DISTANCE = 34

const HEDGE_CLUMP_SPACING = 4.5

-- Planting a whole forest in one frame would freeze the screen.
const TREES_PER_FRAME = 32

local Module = {}

local groups: { [string]: Group? } = {}
local random = Random.new(7)

local function addSwayer(group: Group, tree: TreeBuilder.Tree)
	table.insert(group.Swayers, {
		Tree = tree,
		Position = tree.Root.Position,
		Phase = tree.Root.Position.X * 0.05 + tree.Root.Position.Z * 0.03,
		Lean = 0,
		LeanSpeed = 0,
	})
end

--[[
	Starts an empty group, throwing away the last one with that name.
]]
function Module:OpenGroup(name: string): Group
	local last = groups[name]
	if last then
		last.Folder:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = name .. "Scenery"
	folder.Parent = workspace
	local group: Group = { Folder = folder, Swayers = {} }
	groups[name] = group
	return group
end

--[[
	Whether a group is still shown, for work spread over many frames.
]]
function Module:IsOpen(group: Group): boolean
	return group.Folder.Parent ~= nil
end

function Module:AddTree(group: Group, tree: TreeBuilder.Tree)
	addSwayer(group, tree)
end

--[[
	Plants rows of trees over several frames.
]]
function Module:PlantTreesAsync(group: Group, rows: { TreeRow })
	local planted = 0
	for _, row in rows do
		for _, spot in row.Spots do
			if not Module:IsOpen(group) then
				return
			end
			local tree = TreeBuilder.build({
				Kind = row.Kinds[random:NextInteger(1, #row.Kinds)],
				Position = spot,
				Scale = row.Scale or 1,
				IsDetailed = row.IsDetailed,
				IsFar = row.IsFar,
			}, random, group.Folder)
			addSwayer(group, tree)
			planted += 1
			if planted % TREES_PER_FRAME == 0 then
				task.wait()
			end
		end
	end
end

--[[
	Covers a hedge with square clumps of leaves, set at slight angles.
]]
function Module:DressHedge(group: Group, hedge: BasePart, colors: { Color3 })
	local isAlongX = hedge.Size.X > hedge.Size.Z
	local length = math.max(hedge.Size.X, hedge.Size.Z)
	local count = math.max(math.floor(length / HEDGE_CLUMP_SPACING), 1)
	for index = 1, count do
		local along = -length / 2 + length * (index - 0.5) / count
		local offset = if isAlongX then Vector3.new(along, 0.6, 0) else Vector3.new(0, 0.6, along)
		local cframe = hedge.CFrame * CFrame.new(offset)
		local size = Vector3.new(3, random:NextNumber(4.4, 5.6), 5.2)
		if isAlongX then
			size = Vector3.new(size.Z, size.Y, size.X)
		end
		local turn = CFrame.Angles(0, random:NextNumber(-0.35, 0.35), random:NextNumber(-0.1, 0.1))
		Shapes.block("HedgeClump", size, cframe * turn, colors[index % #colors + 1], {
			Material = Enum.Material.SmoothPlastic,
		}).Parent =
			group.Folder
	end
end

--[[
	Makes everything near a point wobble, harder the closer it is.
]]
function Module:Jiggle(position: Vector3, strength: number, radius: number)
	for _, group in groups do
		if not group then
			continue
		end
		for _, swayer in group.Swayers do
			local distance = (swayer.Position - position).Magnitude
			if distance < radius then
				swayer.LeanSpeed += strength * (1 - distance / radius)
			end
		end
	end
end

local function kickFromTruck(deltaTime: number)
	local truck = workspace:FindFirstChild("Truck")
	local chassis = truck and truck:FindFirstChild("Chassis")
	if chassis and chassis:IsA("BasePart") then
		local speed = chassis.AssemblyLinearVelocity.Magnitude
		if speed > 25 then
			Module:Jiggle(chassis.Position, speed * 0.045 * deltaTime * 10, JIGGLE_KICK_DISTANCE)
		end
	end
end

local function poseTrees(
	group: Group,
	step: number,
	parts: { BasePart },
	cframes: { CFrame },
	eye: Vector3
)
	local now = os.clock()
	for _, swayer in group.Swayers do
		swayer.LeanSpeed -= (swayer.Lean * JIGGLE_STIFFNESS + swayer.LeanSpeed * JIGGLE_DAMPING) * step
		swayer.Lean = math.clamp(swayer.Lean + swayer.LeanSpeed * step, -MOST_LEAN, MOST_LEAN)
		if (swayer.Position - eye).Magnitude > SWAY_DISTANCE then
			continue
		end
		for _, piece in swayer.Tree.Pieces do
			local looseness = piece.Looseness
			if looseness == 0 then
				continue
			end
			-- Looser pieces lag a little behind the trunk, like branches do.
			local late = math.sin(now * SWAY_SPEED + swayer.Phase - looseness * 1.1)
			local angle = (SWAY_ANGLE * late + swayer.Lean) * looseness
			table.insert(parts, piece.Part)
			table.insert(
				cframes,
				swayer.Tree.Root * CFrame.Angles(angle, 0, angle * 0.6) * piece.Offset
			)
		end
	end
end

local function update(deltaTime: number)
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	-- A long frame would make the spring overshoot and blow up.
	local step = math.min(deltaTime, 1 / 30)
	kickFromTruck(step)
	local parts: { BasePart } = {}
	local cframes: { CFrame } = {}
	for _, group in groups do
		if group then
			poseTrees(group, step, parts, cframes, camera.CFrame.Position)
		end
	end
	workspace:BulkMoveTo(parts, cframes, Enum.BulkMoveMode.FireCFrameChanged)
end

--[[
	Runs a callback for every part with a tag, now and later.
]]
function Module:ForEachTagged(tag: string, callback: (part: BasePart) -> ())
	local function onAdded(instance: Instance)
		if instance:IsA("BasePart") then
			callback(instance)
		end
	end
	CollectionService:GetInstanceAddedSignal(tag):Connect(onAdded)
	for _, instance in CollectionService:GetTagged(tag) do
		onAdded(instance)
	end
end

function Module:Init()
	RunService.PreRender:Connect(update)
end

return Module
