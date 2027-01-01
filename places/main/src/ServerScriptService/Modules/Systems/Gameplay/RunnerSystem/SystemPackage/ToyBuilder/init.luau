--!strict

const Sculpts = require("@game/ServerScriptService/Modules/Utilities/Sculpts")
const Shapes = require("@game/ServerScriptService/Modules/Utilities/Shapes")

const RED = Color3.fromRGB(226, 72, 62)
const TEAL = Color3.fromRGB(52, 172, 168)
const YELLOW = Color3.fromRGB(250, 188, 62)
const PURPLE = Color3.fromRGB(112, 88, 180)
const CELL = Color3.fromRGB(110, 240, 224)
const BONE = Color3.fromRGB(250, 240, 220)
const STEEL = Color3.fromRGB(178, 186, 200)
const WOOD = Color3.fromRGB(196, 142, 90)
const BANANA_TIP = Color3.fromRGB(110, 82, 40)
const DARK = Color3.fromRGB(56, 52, 68)
const METAL = Enum.Material.Metal
const HELD_RAY_GUN_SCALE = 0.7
const BANANA_SKIN = Color3.fromRGB(255, 214, 40)
const BANANA_SHADE = Color3.fromRGB(240, 190, 30)
-- The curve of a held banana from its bottom to its stem, each point with how
-- thick the banana is there.
const BANANA_CURVE: { { At: Vector3, Width: number } } = {
	{ At = Vector3.new(0, -1.35, 0.4), Width = 0.3 },
	{ At = Vector3.new(0, -0.85, 0.02), Width = 0.56 },
	{ At = Vector3.new(0, -0.1, -0.2), Width = 0.66 },
	{ At = Vector3.new(0, 0.65, -0.05), Width = 0.6 },
	{ At = Vector3.new(0, 1.1, 0.25), Width = 0.4 },
	{ At = Vector3.new(0, 1.4, 0.5), Width = 0.22 },
}

local Module = {}

-- Where to look at a display from.
Module.BestView = Vector3.new(-1, 0.3, -0.35).Unit

type Adder = {
	Block: (size: Vector3, offset: CFrame, color: Color3, material: Enum.Material?) -> Part,
	Wedge: (size: Vector3, offset: CFrame, color: Color3, material: Enum.Material?) -> BasePart,
	Cone: (diameter: number, height: number, offset: CFrame, color: Color3) -> Part,
	Column: (
		diameter: number,
		height: number,
		offset: CFrame,
		color: Color3,
		material: Enum.Material?
	) -> Part,
}

-- Everything a toy adds is welded to its root and placed relative to it.
local function createAdder(model: Model, root: Part): Adder
	local function add<T>(part: T & BasePart): T & BasePart
		Shapes.weld(part, root)
		part.Parent = model
		return part
	end
	return {
		Block = function(size, offset, color, material)
			return add(Shapes.block("Toy", size, root.CFrame * offset, color, {
				Material = material,
				IsWelded = true,
			}))
		end,
		Wedge = function(size, offset, color, material)
			return add(Shapes.wedge("Toy", size, root.CFrame * offset, color, {
				Material = material,
				IsWelded = true,
			}))
		end,
		Cone = function(diameter, height, offset, color)
			return add(Shapes.cone("Toy", diameter, height, root.CFrame * offset, color, {
				IsWelded = true,
			}))
		end,
		Column = function(diameter, height, offset, color, material)
			return add(Shapes.column("Toy", diameter, height, root.CFrame * offset, color, {
				Material = material,
				IsWelded = true,
			}))
		end,
	}
end

local function createToy(name: string, size: Vector3, cframe: CFrame, color: Color3): (Model, Part)
	local model = Instance.new("Model")
	model.Name = name
	local root = Shapes.block("Grip", size, cframe, color, { IsWelded = true })
	root.Parent = model
	model.PrimaryPart = root
	return model, root
end

-- Builds a toy from its modeled pieces, or returns nil when it has none.
local function buildSculpted(name: string, cframe: CFrame): Model?
	local sculpt = Sculpts.get("ToyModels", name)
	if not sculpt then
		return nil
	end
	local model, root = createToy(name, Vector3.one * 0.4, cframe, DARK)
	root.Transparency = 1
	for _, piece in sculpt:GetChildren() do
		if piece:IsA("MeshPart") then
			Sculpts.addPiece(piece, cframe, root, model)
		end
	end
	return model
end

-- Toys point where the forearm does, so the grip turns them forward.
local function getGripCFrame(hand: BasePart): CFrame
	return hand.CFrame * CFrame.new(0, -0.15, -0.1) * CFrame.Angles(math.rad(-90), 0, 0)
end

local function facing(offset: Vector3): CFrame
	return CFrame.new(offset) * CFrame.Angles(math.rad(90), 0, 0)
end

-- Two boxes turned against each other: a chunky ring with eight points.
local function addNut(add: Adder, offset: CFrame, width: number, length: number, color: Color3)
	for turn = 0, 1 do
		add.Block(
			Vector3.new(width, width, length),
			offset * CFrame.Angles(0, 0, turn * math.pi / 4),
			color
		)
	end
end

-- Square cartoon eyes, looking along -Z from their offset.
local function addEyes(add: Adder, offset: CFrame, size: number, gap: number)
	for _, side in { -1, 1 } do
		local eye = offset * CFrame.new(side * gap, 0, 0)
		add.Block(Vector3.new(size, size * 1.15, 0.2), eye, BONE)
		add.Block(
			Vector3.new(size * 0.45, size * 0.55, 0.12),
			eye * CFrame.new(side * -size * 0.16, -size * 0.1, -0.1),
			DARK
		)
		-- One brow sits higher than the other, for a silly look.
		add.Block(
			Vector3.new(size * 1.1, size * 0.26, 0.3),
			eye * CFrame.new(0, size * (0.72 + side * 0.1), -0.05) * CFrame.Angles(0, 0, side * 0.2),
			DARK
		)
	end
end

-- A fat space blaster with a flared mouth, big fins, and a fizzing cell.
local function buildRayGun(cframe: CFrame): Model
	local sculpted = buildSculpted("RayGun", cframe)
	if sculpted then
		return sculpted
	end
	local model, root = createToy("RayGun", Vector3.new(0.62, 1.4, 0.85), cframe, PURPLE)
	local add = createAdder(model, root)
	add.Block(Vector3.new(1.5, 1.5, 2.6), CFrame.new(0, 1.2, -0.6), TEAL)
	add.Block(Vector3.new(1.6, 0.36, 2.7), CFrame.new(0, 0.82, -0.6), YELLOW)
	add.Block(Vector3.new(1, 0.9, 1.3), CFrame.new(0, 2.15, -0.5), CELL, Enum.Material.Neon)
	for _, z in { -1.25, 0.25 } do
		add.Block(Vector3.new(1.2, 1.1, 0.24), CFrame.new(0, 2.15, z), STEEL, METAL)
	end
	for fin = -1, 1 do
		add.Wedge(
			Vector3.new(0.26, 1.3, 1.5),
			CFrame.new(0, 1.2, 0.7) * CFrame.Angles(0, 0, fin * 1.2) * CFrame.new(0, 1, 0),
			RED
		)
	end
	add.Block(Vector3.new(0.8, 0.8, 1.2), CFrame.new(0, 1.2, -2.3), STEEL, METAL)
	addNut(add, CFrame.new(0, 1.2, -2.2), 1.15, 0.3, YELLOW)
	addNut(add, CFrame.new(0, 1.2, -2.95), 1.45, 0.45, RED)
	add.Block(Vector3.one * 0.85, CFrame.new(0, 1.2, -3.2), CELL, Enum.Material.Neon).Name = "Tip"
	add.Block(Vector3.new(0.22, 0.5, 0.6), CFrame.new(0, 0.35, -0.7), YELLOW)
	return model
end

-- A mallet far too big for anybody, with a silly face on the side.
local function buildHammer(cframe: CFrame): Model
	local sculpted = buildSculpted("Hammer", cframe)
	if sculpted then
		return sculpted
	end
	local model, root = createToy("Hammer", Vector3.new(0.62, 1.4, 0.72), cframe, PURPLE)
	local add = createAdder(model, root)
	add.Block(Vector3.new(0.54, 4, 0.62), CFrame.new(0, 2.2, 0), WOOD, Enum.Material.Wood)
	add.Block(Vector3.new(0.8, 0.45, 0.9), CFrame.new(0, -0.8, 0), YELLOW)
	add.Block(Vector3.new(0.86, 0.45, 0.96), CFrame.new(0, 3.3, 0), YELLOW)
	local head = CFrame.new(0, 5.1, 0)
	addNut(add, head, 2.7, 2.8, TEAL)
	for _, side in { -1, 1 } do
		addNut(add, head * CFrame.new(0, 0, side * 1.5), 2.35, 0.4, BONE)
		addNut(add, head * CFrame.new(0, 0, side * 2.1), 3.2, 0.9, RED)
		addNut(add, head * CFrame.new(0, 0, side * 2.6), 2.5, 0.25, YELLOW)
		local face = head * CFrame.new(side * 1.92, 0, 0) * CFrame.Angles(0, -side * math.pi / 2, 0)
		addEyes(add, face * CFrame.new(0, 0.35, 0), 0.8, 0.52)
		add.Block(Vector3.new(1.3, 0.3, 0.16), face * CFrame.new(0, -0.6, 0), DARK)
		add.Block(Vector3.new(0.36, 0.3, 0.2), face * CFrame.new(0.2, -0.56, -0.02), BONE)
	end
	return model
end

-- A shoulder cannon that fires an enormous plunger off a tank of air.
local function buildPlungerBlaster(cframe: CFrame): Model
	local sculpted = buildSculpted("PlungerBlaster", cframe)
	if sculpted then
		return sculpted
	end
	local model, root = createToy("PlungerBlaster", Vector3.new(1.7, 1.5, 0.5), cframe, DARK)
	local add = createAdder(model, root)
	add.Block(Vector3.new(2, 2.7, 1.7), CFrame.new(0, 0.1, 1.15), RED)
	add.Block(Vector3.new(1.5, 0.5, 1.2), CFrame.new(0, 1.7, 1.15), RED)
	for _, height in { -0.85, 0.9 } do
		add.Block(Vector3.new(2.16, 0.4, 1.86), CFrame.new(0, height, 1.15), YELLOW)
	end
	add.Block(Vector3.new(0.9, 0.5, 0.9), CFrame.new(0, 2.1, 1.15), STEEL, METAL)
	-- The pressure gauge, with its needle deep in the red.
	add.Block(Vector3.new(1.1, 1.1, 0.2), CFrame.new(0, 0.05, 2.05), BONE)
	add.Block(
		Vector3.new(0.16, 0.6, 0.1),
		CFrame.new(0.14, 0.18, 2.2) * CFrame.Angles(0, 0, -0.7),
		DARK
	)
	local barrel = CFrame.new(1.45, 2, 0)
	add.Block(Vector3.new(1.4, 1.4, 3), barrel * CFrame.new(0, 0, -0.3), TEAL)
	addNut(add, barrel * CFrame.new(0, 0, 1.25), 1.5, 0.45, YELLOW)
	addNut(add, barrel * CFrame.new(0, 0, -1.85), 1.6, 0.5, YELLOW)
	addEyes(add, barrel * CFrame.new(0, 0.95, -1.5), 0.5, 0.34)
	add.Block(Vector3.new(0.9, 0.5, 0.7), CFrame.new(0.55, 2, 0.8), PURPLE)
	add.Column(0.46, 1.5, facing(Vector3.new(1.45, 2, -2.7)), WOOD, Enum.Material.Wood).Name =
		"Plunger"
	add.Column(1.5, 0.5, facing(Vector3.new(1.45, 2, -3.4)), RED).Name = "Plunger"
	add.Column(2.2, 0.5, facing(Vector3.new(1.45, 2, -3.85)), RED).Name = "Plunger"
	return model
end

-- A stubby, oversized bazooka with a rocket peeking out of it.
local function buildLauncher(cframe: CFrame): Model
	local sculpted = buildSculpted("Launcher", cframe)
	if sculpted then
		return sculpted
	end
	local model, root = createToy("Launcher", Vector3.new(0.6, 1.5, 0.8), cframe, PURPLE)
	local add = createAdder(model, root)
	local barrel = CFrame.new(0, 1.8, 0)
	addNut(add, barrel * CFrame.new(0, 0, 0.2), 1.8, 4.4, TEAL)
	addNut(add, barrel * CFrame.new(0, 0, -2.1), 2.4, 0.6, YELLOW)
	addNut(add, barrel * CFrame.new(0, 0, 2.6), 2.7, 0.9, RED)
	addNut(add, barrel * CFrame.new(0, 0, 1.1), 1.95, 0.5, BONE)
	add.Column(1.6, 0.9, facing(Vector3.new(0, 1.8, -2.6)), BONE)
	add.Cone(1.6, 1.7, CFrame.new(0, 1.8, -3.8) * CFrame.Angles(math.rad(-90), 0, 0), RED)
	add.Block(Vector3.new(0.4, 0.8, 0.6), CFrame.new(0, 3.1, -0.6), STEEL, METAL)
	add.Block(Vector3.new(1.1, 0.9, 1.1), CFrame.new(0, 3.7, -0.6), PURPLE)
	add.Block(Vector3.new(0.75, 0.55, 0.2), CFrame.new(0, 3.7, -1.15), CELL, Enum.Material.Neon)
	add.Block(Vector3.new(0.6, 1.1, 0.7), CFrame.new(0, 0.4, -1.5), PURPLE)
	return model
end

local function buildBanana(cframe: CFrame): Model
	local sculpted = buildSculpted("Bananas", cframe)
	if sculpted then
		return sculpted
	end
	local model, root = createToy("Bananas", Vector3.new(0.3, 0.5, 0.3), cframe, BANANA_TIP)
	root.Transparency = 1
	local add = createAdder(model, root)
	for index = 2, #BANANA_CURVE do
		local from = BANANA_CURVE[index - 1]
		local to = BANANA_CURVE[index]
		local width = (from.Width + to.Width) / 2
		local length = (to.At - from.At).Magnitude + width * 0.35
		add.Block(
			Vector3.new(width, width, length),
			CFrame.lookAt((from.At + to.At) / 2, to.At, Vector3.xAxis),
			if index % 2 == 0 then BANANA_SKIN else BANANA_SHADE
		)
	end
	for _, point in { BANANA_CURVE[1], BANANA_CURVE[#BANANA_CURVE] } do
		add.Block(Vector3.one * 0.26, CFrame.new(point.At), BANANA_TIP)
	end
	return model
end

local function attach(toy: Model, to: BasePart): Model
	Shapes.weld(toy.PrimaryPart :: Part, to)
	toy:SetAttribute("HeldBy", to.Name)
	toy.Parent = to.Parent
	return toy
end

--[[
	Puts a ray gun in a hand. Its Tip part is what glows as it charges.
]]
function Module.giveRayGun(hand: BasePart): Model
	local toy = buildRayGun(getGripCFrame(hand))
	-- Full size, it hides the face of whoever holds it.
	toy:ScaleTo(HELD_RAY_GUN_SCALE)
	return attach(toy, hand)
end

function Module.giveLauncher(hand: BasePart): Model
	return attach(buildLauncher(getGripCFrame(hand)), hand)
end

function Module.giveBanana(hand: BasePart): Model
	return attach(buildBanana(getGripCFrame(hand)), hand)
end

function Module.buildLauncherDisplay(): Model
	local toy = buildLauncher(CFrame.identity)
	local root = toy.PrimaryPart :: Part
	root.Anchored = true
	return toy
end

function Module.giveHammer(hand: BasePart): Model
	return attach(buildHammer(getGripCFrame(hand)), hand)
end

--[[
	Straps the plunger cannon and its air tank to a runner's back.
]]
function Module.givePlungerBlaster(torso: BasePart): Model
	return attach(buildPlungerBlaster(torso.CFrame * CFrame.new(0, 0.2, 0.6)), torso)
end

function Module.buildBananaDisplay(): Model
	local toy = buildBanana(CFrame.identity)
	local root = toy.PrimaryPart :: Part
	root.Anchored = true
	return toy
end

--[[
	Builds a gadget to stand still on show, or nil for an unknown one.
]]
function Module.buildDisplay(gadgetId: string): Model?
	local toy: Model? = nil
	if gadgetId == "PlungerBlaster" then
		toy = buildPlungerBlaster(CFrame.identity)
	elseif gadgetId == "Squeakinator" then
		toy = buildHammer(CFrame.identity)
	elseif gadgetId == "FizzZapper" then
		toy = buildRayGun(CFrame.identity)
	end
	if toy then
		(toy.PrimaryPart :: Part).Anchored = true
	end
	return toy
end

return Module
