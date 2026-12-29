--!strict

const Shapes = require("@game/ServerScriptService/Modules/Utilities/Shapes")
const WeaponCatalog = require("./WeaponCatalog")

-- What a fighter holds and wears. A blade points along the -Z of its grip, with its edge
-- down. A bow shoots along -Z, with its limbs up and down.
export type Set = {
	Right: Model?,
	Left: Model?,
	Back: Model?,
}

type Add = {
	Block: (size: Vector3, offset: CFrame, color: Color3, material: Enum.Material?) -> Part,
	Wedge: (size: Vector3, offset: CFrame, color: Color3, material: Enum.Material?) -> BasePart,
	Rod: (width: number, length: number, offset: CFrame, color: Color3, Enum.Material?) -> Part,
	Puff: (size: Vector3, offset: CFrame, color: Color3, material: Enum.Material?) -> Part,
	Cone: (width: number, length: number, offset: CFrame, color: Color3) -> Part,
}

const METAL = Enum.Material.Metal
const NEON = Enum.Material.Neon
const FABRIC = Enum.Material.Fabric
const BLACK = Color3.fromRGB(26, 24, 30)
const COAL = Color3.fromRGB(44, 42, 52)
const GOLD = Color3.fromRGB(232, 178, 72)
const DARK_GOLD = Color3.fromRGB(176, 122, 48)
const BONE = Color3.fromRGB(226, 214, 190)
const STEEL = Color3.fromRGB(150, 156, 172)
const PALE = Color3.fromRGB(255, 252, 244)

const KATANA_LENGTH = 4.7
const KATANA_PIECES = 7
const KATANA_CURVE = math.rad(2.6) -- between two pieces
const CHAIN_PIECES = 11
const CHAIN_LENGTH = 3.7
const CHAIN_WAVE = 0.17
const CHAIN_TURNS = math.pi * 3.2 -- how far the wave of the blade goes
const LIMB = {
	Vector3.new(0, 0.55, -0.05),
	Vector3.new(0, 1.15, -0.42),
	Vector3.new(0, 1.85, -0.5),
	Vector3.new(0, 2.45, -0.18),
	Vector3.new(0, 2.8, 0.32),
}

local Module = {}

-- Where a bow's string is tied, relative to its grip.
Module.StringTip = Vector3.new(0, 2.72, 0.3)
-- How far out a tip of the longest blade is.
Module.BladeTip = KATANA_LENGTH + 0.9

local function create(name: string): (Model, Part, Add)
	local model = Instance.new("Model")
	model.Name = name
	local grip = Shapes.block("Grip", Vector3.one * 0.3, CFrame.identity, BLACK, {
		IsWelded = true,
		Transparency = 1,
	})
	grip.Parent = model
	model.PrimaryPart = grip
	local function finish<T>(part: T & BasePart): T & BasePart
		part.CastShadow = false
		Shapes.weld(part, grip)
		part.Parent = model
		return part
	end
	local function getOptions(material: Enum.Material?): Shapes.ShapeOptions
		return { Material = material, IsWelded = true }
	end
	local add: Add = {
		Block = function(size, offset, color, material)
			return finish(Shapes.block("Piece", size, offset, color, getOptions(material)))
		end,
		Wedge = function(size, offset, color, material)
			return finish(Shapes.wedge("Piece", size, offset, color, getOptions(material)))
		end,
		-- A round bar along Z.
		Rod = function(width, length, offset, color, material)
			local upright = offset * CFrame.Angles(math.rad(90), 0, 0)
			return finish(
				Shapes.column("Piece", width, length, upright, color, getOptions(material))
			)
		end,
		Puff = function(size, offset, color, material)
			return finish(Shapes.puff("Piece", size, offset, color, getOptions(material)))
		end,
		Cone = function(width, length, offset, color)
			return finish(Shapes.cone("Piece", width, length, offset, color, getOptions(nil)))
		end,
	}
	return model, grip, add
end

-- Marks both ends of a blade for its trail, and a part for its fire to come out of.
local function addEnds(grip: Part, add: Add, from: number, to: number)
	for name, distance in { Base = from, Tip = to } :: { [string]: number } do
		local attachment = Instance.new("Attachment")
		attachment.Name = name
		attachment.Position = Vector3.new(0, 0, -distance)
		attachment.Parent = grip
	end
	local fire =
		add.Block(Vector3.new(0.12, 0.3, to - from), CFrame.new(0, 0, -(from + to) / 2), PALE)
	fire.Name = "Fire"
	fire.Transparency = 1
end

-- A black handle with gold cord woven around it in crosses.
local function addWovenHandle(add: Add)
	add.Rod(0.3, 1.7, CFrame.new(0, 0, 0.1), BLACK, FABRIC)
	for index = 0, 4 do
		local spot = CFrame.new(0, 0, -0.55 + index * 0.32)
		for _, lean in { -1, 1 } do
			add.Block(
				Vector3.new(0.34, 0.34, 0.06),
				spot * CFrame.Angles(0, lean * 0.6, math.pi / 4),
				if lean == 1 then GOLD else DARK_GOLD,
				METAL
			)
		end
	end
	add.Rod(0.38, 0.18, CFrame.new(0, 0, 1.02), GOLD, METAL)
	add.Rod(0.4, 0.14, CFrame.new(0, 0, -0.78), GOLD, METAL)
	-- The guard: a disc with four notched petals.
	add.Rod(0.95, 0.1, CFrame.new(0, 0, -0.92), BLACK, METAL)
	for petal = 0, 3 do
		add.Rod(
			0.42,
			0.13,
			CFrame.new(0, 0, -0.92)
				* CFrame.Angles(0, 0, petal * math.pi / 2 + math.pi / 4)
				* CFrame.new(0, 0.42, 0),
			GOLD,
			METAL
		)
	end
end

local function buildKatana(blade: Color3, spine: Color3, edge: Color3): Model
	local model, grip, add = create("Katana")
	addWovenHandle(add)
	add.Block(Vector3.new(0.16, 0.42, 0.3), CFrame.new(0, 0, -1.1), GOLD, METAL)
	local length = KATANA_LENGTH / KATANA_PIECES
	local at = CFrame.new(0, 0, -1.1)
	for index = 1, KATANA_PIECES do
		local middle = at * CFrame.new(0, 0, -length / 2)
		local height = 0.44 - index * 0.012
		if index < KATANA_PIECES then
			add.Block(Vector3.new(0.09, height, length + 0.03), middle, blade, METAL)
			add.Block(
				Vector3.new(0.13, height * 0.3, length + 0.03),
				middle * CFrame.new(0, height * 0.38, 0),
				spine,
				METAL
			)
			-- The bright edge, with a wavy line over it like a tempered one.
			add.Block(
				Vector3.new(0.05, 0.1, length + 0.04),
				middle * CFrame.new(0, -height / 2 - 0.02, 0),
				edge,
				NEON
			)
			for _, side in { -1, 1 } do
				add.Block(
					Vector3.new(0.02, 0.05, length * 0.72),
					middle
						* CFrame.new(side * 0.05, -height * 0.2, 0)
						* CFrame.Angles(if index % 2 == 0 then 0.22 else -0.22, 0, 0),
					edge:Lerp(PALE, 0.35),
					NEON
				)
			end
		else
			-- Upright at the back and sharp in front, turned so the edge sweeps up to the tip.
			add.Wedge(
				Vector3.new(0.09, height + 0.06, length * 1.25),
				middle * CFrame.new(0, 0, -length * 0.12) * CFrame.Angles(0, 0, math.pi),
				blade,
				METAL
			)
			add.Block(
				Vector3.new(0.05, 0.08, length * 1.32),
				middle
					* CFrame.new(0, -height * 0.05, -length * 0.12)
					* CFrame.Angles(math.atan2(height, length * 1.25), 0, 0),
				edge,
				NEON
			)
		end
		at = middle * CFrame.new(0, 0, -length / 2) * CFrame.Angles(KATANA_CURVE, 0, 0)
	end
	addEnds(grip, add, 1.4, Module.BladeTip)
	return model
end

-- A horned skull bites the bottom of a wavy blade.
local function buildChainBlade(glow: Color3, metal: Color3): Model
	local model, grip, add = create("ChainBlade")
	add.Rod(0.3, 1.3, CFrame.new(0, 0, 0.1), BLACK, FABRIC)
	for index = 0, 5 do
		add.Rod(
			0.36,
			0.08,
			CFrame.new(0, 0, -0.42 + index * 0.21) * CFrame.Angles(0.22, 0, 0),
			COAL
		)
	end
	add.Rod(0.44, 0.22, CFrame.new(0, 0, 0.82), DARK_GOLD, METAL)
	add.Rod(0.26, 0.2, CFrame.new(0, 0, 1), GOLD, METAL)
	local skull = CFrame.new(0, 0, -0.85)
	add.Puff(Vector3.new(0.72, 0.8, 0.72), skull, BONE)
	add.Block(Vector3.new(0.44, 0.34, 0.5), skull * CFrame.new(0, -0.38, -0.12), BONE)
	for _, side in { -1, 1 } do
		add.Puff(Vector3.new(0.2, 0.2, 0.24), skull * CFrame.new(side * 0.34, 0.02, -0.1), BLACK)
		add.Puff(
			Vector3.new(0.1, 0.1, 0.14),
			skull * CFrame.new(side * 0.4, 0.02, -0.12),
			glow,
			NEON
		)
		-- Each horn bends once.
		local root = skull * CFrame.new(0, 0.32, 0.05) * CFrame.Angles(0, 0, side * -0.95)
		add.Rod(0.2, 0.46, root * CFrame.new(0, 0.3, 0) * CFrame.Angles(math.pi / 2, 0, 0), COAL)
		add.Cone(
			0.2,
			0.6,
			root * CFrame.new(0, 0.52, 0) * CFrame.Angles(0, 0, side * 0.8) * CFrame.new(0, 0.24, 0),
			COAL
		)
	end
	local function at(share: number): Vector3
		local wave = math.sin(share * CHAIN_TURNS) * CHAIN_WAVE * (1 - share * 0.5)
		return Vector3.new(0, wave, -1.1 - share * CHAIN_LENGTH)
	end
	for index = 1, CHAIN_PIECES do
		local from, to = at((index - 1) / CHAIN_PIECES), at(index / CHAIN_PIECES)
		local share = (index - 1) / CHAIN_PIECES
		local height = 0.66 * (1 - share * 0.68)
		local middle = CFrame.lookAt((from + to) / 2, to)
		local length = (to - from).Magnitude * 1.2
		add.Block(Vector3.new(0.12, height, length), middle, metal, METAL)
		-- Bright steel along both edges, and a glow that runs up the middle.
		for _, side in { -1, 1 } do
			local edge = middle * CFrame.new(0, side * height / 2, 0)
			add.Block(Vector3.new(0.07, 0.09, length), edge, STEEL, METAL)
		end
		add.Block(Vector3.new(0.16, 0.08 * (1.4 - share), length), middle, glow, NEON)
		-- A hook on the outside of every bend.
		if index % 3 == 2 then
			local side = if from.Y + to.Y > 0 then 1 else -1
			add.Wedge(
				Vector3.new(0.09, 0.3, 0.42),
				middle
					* CFrame.new(0, side * (height / 2 + 0.12), 0)
					* CFrame.Angles(0, 0, if side == 1 then 0 else math.pi),
				STEEL,
				METAL
			)
		end
	end
	local tip = at(1)
	for _, side in { -1, 1 } do
		add.Wedge(
			Vector3.new(0.1, 0.13, 0.7),
			CFrame.new(tip + Vector3.new(0, side * 0.065, -0.3))
				* CFrame.Angles(0, 0, if side == 1 then 0 else math.pi)
				* CFrame.Angles(0, math.pi, 0),
			STEEL,
			METAL
		)
	end
	addEnds(grip, add, 1.1, CHAIN_LENGTH + 1.8)
	return model
end

local function addArrow(add: Add, offset: CFrame, glow: Color3)
	add.Rod(0.09, 2.9, offset * CFrame.new(0, 0, -1.45), COAL)
	add.Rod(0.15, 0.1, offset * CFrame.new(0, 0, -2.4), glow, NEON)
	add.Rod(0.15, 0.1, offset * CFrame.new(0, 0, -2.6), glow, NEON)
	add.Rod(0.2, 0.36, offset * CFrame.new(0, 0, -2.95), STEEL, METAL)
	add.Cone(0.3, 0.5, offset * CFrame.new(0, 0, -3.35) * CFrame.Angles(-math.pi / 2, 0, 0), glow)
	for fin = 0, 2 do
		add.Wedge(
			Vector3.new(0.04, 0.24, 0.6),
			offset
				* CFrame.Angles(0, 0, fin * math.pi * 2 / 3)
				* CFrame.new(0, 0.16, -0.35)
				* CFrame.Angles(0, 0, 0),
			glow
		)
	end
end

-- A heavy machine of a bow: a braced riser, bent limbs with a wheel at each end, and an
-- emblem that glows.
local function buildBow(glow: Color3): Model
	local model, _, add = create("Bow")
	add.Rod(0.3, 0.8, CFrame.Angles(math.pi / 2, 0, 0), BLACK, FABRIC)
	add.Block(Vector3.new(0.34, 0.5, 0.5), CFrame.new(0, 0.55, -0.1), COAL, METAL)
	add.Block(Vector3.new(0.34, 0.5, 0.5), CFrame.new(0, -0.55, -0.1), COAL, METAL)
	add.Block(Vector3.new(0.2, 1.5, 0.18), CFrame.new(0, 0, -0.55), STEEL, METAL)
	-- A bolt of lightning on each face of the riser.
	for _, side in { -1, 1 } do
		add.Rod(
			0.62,
			0.08,
			CFrame.new(side * 0.2, 0.72, -0.3) * CFrame.Angles(0, math.pi / 2, 0),
			BLACK,
			METAL
		)
		for step = -1, 1, 2 do
			add.Block(
				Vector3.new(0.06, 0.3, 0.09),
				CFrame.new(side * 0.25, 0.72 + step * 0.1, -0.3 + step * 0.05)
					* CFrame.Angles(-0.5, 0, 0),
				glow,
				NEON
			)
		end
	end
	for _, up in { 1, -1 } do
		for index = 2, #LIMB do
			local from = LIMB[index - 1] * Vector3.new(1, up, 1)
			local to = LIMB[index] * Vector3.new(1, up, 1)
			local width = 0.4 - index * 0.045
			local middle = CFrame.lookAt((from + to) / 2, to, Vector3.xAxis)
			local reach = (to - from).Magnitude + 0.12
			add.Block(Vector3.new(width, width * 0.8, reach), middle, COAL, METAL)
			add.Block(
				Vector3.new(width * 0.25, width * 0.84, reach * 0.8),
				middle,
				if index % 2 == 0 then glow else DARK_GOLD,
				if index % 2 == 0 then NEON else METAL
			)
			-- Plates that stick out like feathers.
			add.Wedge(
				Vector3.new(0.1, width * 1.1, reach * 0.8),
				CFrame.lookAt((from + to) / 2, from, -Vector3.zAxis) * CFrame.new(0, width * 0.8, 0),
				STEEL,
				METAL
			)
		end
		local wheel = CFrame.new(0, 2.78 * up, 0.28) * CFrame.Angles(0, math.pi / 2, 0)
		add.Rod(0.5, 0.16, wheel, DARK_GOLD, METAL)
		add.Rod(0.22, 0.2, wheel, glow, NEON)
	end
	return model
end

-- The quiver hangs across the back, full of arrows. Its root goes in the middle of it.
local function buildQuiver(glow: Color3): Model
	local model, _, add = create("Quiver")
	local tube = CFrame.new(0, -0.1, 0.35) * CFrame.Angles(0, 0, math.rad(-32))
	local upright = tube * CFrame.Angles(math.pi / 2, 0, 0)
	add.Rod(0.85, 2.3, upright, COAL, Enum.Material.Leather)
	add.Rod(0.95, 0.2, upright * CFrame.new(0, 0, -1.05), DARK_GOLD, METAL)
	add.Rod(0.95, 0.2, upright * CFrame.new(0, 0, 0.95), DARK_GOLD, METAL)
	add.Rod(0.9, 0.1, upright * CFrame.new(0, 0, 0), glow, NEON)
	add.Block(
		Vector3.new(0.25, 2.4, 0.08),
		CFrame.new(0, 0, -0.1) * CFrame.Angles(0, 0, 0.7),
		BLACK
	)
	for index = 0, 4 do
		local angle = index * math.pi * 2 / 5
		-- Heads down, so the feathers show over the shoulder.
		local spot = tube
			* CFrame.new(math.cos(angle) * 0.22, 1.35 + (index % 2) * 0.12, math.sin(angle) * 0.22)
		add.Rod(0.08, 1, spot * CFrame.Angles(math.pi / 2, 0, 0), COAL)
		for fin = 0, 2 do
			add.Block(
				Vector3.new(0.03, 0.5, 0.18),
				spot * CFrame.Angles(0, fin * math.pi * 2 / 3, 0) * CFrame.new(0, 0.32, 0.1),
				if index % 2 == 0 then glow else BONE
			)
		end
	end
	return model
end

--[[
	Builds an arrow whose nock is at the middle of its root.
]]
function Module.buildArrow(glow: Color3): Model
	local model, _, add = create("Arrow")
	addArrow(add, CFrame.identity, glow)
	return model
end

function Module.build(id: string): Set
	local weapon = WeaponCatalog.find(id)
	assert(weapon, "Unknown weapon")
	local right, left = weapon.RightColor, weapon.LeftColor
	if id == "EmberFrost" then
		return {
			Right = buildKatana(
				Color3.fromRGB(196, 30, 34),
				Color3.fromRGB(96, 14, 24),
				Color3.fromRGB(255, 120, 60)
			),
			Left = buildKatana(
				Color3.fromRGB(104, 184, 250),
				Color3.fromRGB(34, 78, 150),
				Color3.fromRGB(190, 240, 255)
			),
		}
	elseif id == "ReaperChains" then
		return {
			Right = buildChainBlade(right, Color3.fromRGB(70, 84, 92)),
			Left = buildChainBlade(left, Color3.fromRGB(58, 70, 84)),
		}
	end
	return { Left = buildBow(right), Back = buildQuiver(right) }
end

--[[
	Builds a weapon to stand still on show: a pair crossed, or a bow with an arrow.
]]
function Module.buildDisplay(id: string): Model
	local set = Module.build(id)
	local display = Instance.new("Model")
	display.Name = id
	local root = Shapes.block("Root", Vector3.one * 0.2, CFrame.identity, BLACK, {
		Transparency = 1,
	})
	root.Parent = display
	display.PrimaryPart = root
	local function place(model: Model?, offset: CFrame)
		if not model then
			return
		end
		model:PivotTo(offset)
		for _, part in model:GetDescendants() do
			if part:IsA("BasePart") then
				part.Anchored = true
			end
		end
		model.Parent = display
	end
	if id == "ThunderBow" then
		local bow = CFrame.Angles(0, math.rad(90), 0) * CFrame.Angles(math.rad(18), 0, 0)
		place(set.Left, bow)
		for _, up in { 1, -1 } do
			local from = bow * (Module.StringTip * Vector3.new(1, up, 1))
			local nock = bow * Vector3.new(0, 0, 1.4)
			local cord = Shapes.block(
				"String",
				Vector3.new(0.06, 0.06, (nock - from).Magnitude),
				CFrame.lookAt((from + nock) / 2, nock),
				BONE
			)
			cord.Parent = display
		end
		place(
			Module.buildArrow((WeaponCatalog.find(id) :: WeaponCatalog.Weapon).RightColor),
			CFrame.Angles(0, math.rad(90), 0)
				* CFrame.Angles(math.rad(18), 0, 0)
				* CFrame.new(0, 0, 1.4)
		)
	else
		-- Points up and out, one blade in front of the other.
		for side, model in { [1] = set.Right, [-1] = set.Left } do
			place(
				model,
				CFrame.new(-side * 1.1, -1.7, side * 0.15)
					* CFrame.Angles(0, 0, -side * math.rad(32))
					* CFrame.Angles(math.rad(90), 0, 0)
					* CFrame.Angles(0, 0, side * math.pi / 2)
			)
		end
	end
	return display
end

return Module
