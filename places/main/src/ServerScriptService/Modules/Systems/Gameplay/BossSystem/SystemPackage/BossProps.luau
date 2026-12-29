--!strict

const BossRules = require("./BossRules")
const BossSculpture = require("./BossSculpture")
const BossTypes = require("./BossTypes")
const Shapes = require("@game/ServerScriptService/Modules/Utilities/Shapes")

type Look = BossTypes.Look
type Piece = BossSculpture.Piece
type Bones = { [string]: CFrame }

type Move = (bones: Bones, now: number, isArmed: boolean) -> ()

export type Prop = {
	Model: Model,
	Pieces: { Piece },
	Poofs: { string }, -- the bones it appears on, in a cloud each
	-- Adds the bones of whatever moves by itself.
	Move: Move?,
}

type Add = (part: BasePart, bone: string, offset: CFrame) -> ()

const PAPER = Color3.fromRGB(244, 238, 222)
const PRINT = Color3.fromRGB(96, 90, 92)
const IRON = Color3.fromRGB(70, 70, 82)
const GOLD = Color3.fromRGB(240, 190, 76)
const GLASS = Color3.fromRGB(206, 236, 248)
const LEAF = Color3.fromRGB(96, 142, 74)
const STEEL = Color3.fromRGB(214, 220, 232)
const PETALS = 8
const SCOOPS = 3
-- One half of the newspaper, and how far the halves fold toward the reader.
const PAGE_SIZE = Vector2.new(24, 32)
const PAGE_FOLD = 0.2
const PAGE_LIFT = 3 -- the middle of the page over the hands
-- From the wrist to where the thumb parts from the fingers: out, and ahead.
const CROOK = Vector2.new(-3, -9.7)
const PAGE_SECONDS = 2.8 -- as fast as the queen reads
-- Hands further apart than this tear the paper.
const PAPER_STRENGTH = BossRules.PaperReach * 2 + 6
const AWAY = CFrame.new(0, -900, 0) -- out of sight, under the map
const STARS = 6
const DRIFTERS = 9

local Module = {}

local function at(x: number, y: number, z: number): CFrame
	return CFrame.new(x, y, z)
end

local function block(x: number, y: number, z: number, color: Color3): BasePart
	return Shapes.block("Prop", Vector3.new(x, y, z), CFrame.identity, color)
end

local function puff(x: number, y: number, z: number, color: Color3): BasePart
	return Shapes.puff("Prop", Vector3.new(x, y, z), CFrame.identity, color)
end

-- An upright cylinder, or one along another axis with the turn given.
local function column(diameter: number, height: number, color: Color3): BasePart
	return Shapes.column("Prop", diameter, height, CFrame.identity, color)
end

const UPRIGHT = CFrame.Angles(0, 0, math.rad(90))

local function addNewspaperText(part: BasePart, text: string)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.Bangers
	label.Text = text
	label.TextColor3 = PAPER
	label.TextScaled = true
	label.Parent = gui
	gui.Parent = part
end

-- The boss reads from behind (+Z), and everybody else sees the front page. It hangs
-- between both hands, with its sides in the crooks of the thumbs.
local function addNewspaper(add: Add, look: Look): Move
	local width, height = PAGE_SIZE.X, PAGE_SIZE.Y
	local lean = CFrame.Angles(-BossRules.PaperLean, 0, 0)
	for _, side in { -1, 1 } do
		local bone = if side == -1 then "LeftPaper" else "RightPaper"
		local half = lean
			* at(side * (BossRules.PaperReach + CROOK.X), PAGE_LIFT, CROOK.Y)
			* CFrame.Angles(0, side * -PAGE_FOLD, 0)
			* at(side * -width / 2, 0, 0)
		add(block(width, height, 0.5, PAPER), bone, half)
		local faint = PRINT:Lerp(PAPER, 0.35)
		local head = block(width * 0.84, 5, 0.3, PRINT)
		-- The front page is the right one of somebody who faces the boss.
		addNewspaperText(head, if side == -1 then "DAILY SCOOP" else "MELTDOWN!")
		add(head, bone, half * at(0, height / 2 - 4.4, -0.3))
		local inner = side * -width * 0.22
		add(block(width * 0.38, 9, 0.3, faint), bone, half * at(inner, 3.4, -0.3))
		add(puff(5, 4.4, 0.6, look.Scoops[3]), bone, half * at(inner, 4.6, -0.4))
		add(block(3, 3.4, 0.4, look.Waffle), bone, half * at(inner, 1.4, -0.4))
		for line = 0, 7 do
			local isShort = line < 4
			local span = if isShort then width * 0.38 else width * 0.84
			local x = if isShort then -inner else 0
			local y = height / 2 - 9.6 - line * 2.6
			add(block(span, 0.8, 0.3, faint), bone, half * at(x, y, -0.3))
		end
		-- The pages it reads.
		add(block(width * 0.84, 2.4, 0.3, PRINT), bone, half * at(0, height / 2 - 3.4, 0.3))
		for line = 0, 8 do
			local y = height / 2 - 7.4 - line * 2.6
			add(block(width * 0.84, 0.7, 0.3, faint), bone, half * at(0, y, 0.3))
		end
	end
	return function(bones)
		local left, right = bones.LeftGrip, bones.RightGrip
		if (left.Position - right.Position).Magnitude < PAPER_STRENGTH then
			local middle = left:Lerp(right, 0.5)
			bones.LeftPaper, bones.RightPaper = middle, middle
			return
		end
		-- Each hand keeps its half.
		bones.LeftPaper = left * CFrame.Angles(0, 0, 0.5) * at(BossRules.PaperReach, 0, 0)
		bones.RightPaper = right * CFrame.Angles(0, 0, -0.5) * at(-BossRules.PaperReach, 0, 0)
	end
end

local function addJuggling(add: Add, look: Look): Move
	for index = 1, SCOOPS do
		local bone = `Scoop{index}`
		add(puff(11, 10, 11, look.Sprinkles[1]:Lerp(look.Scoops[index], 0.85)), bone, at(0, 2, 0))
		add(puff(9, 5, 9, look.Sauce), bone, at(0, 5.4, 0))
		add(
			Shapes.cone("Prop", 9, 13, CFrame.identity, look.Waffle),
			bone,
			at(0, -6, 0) * CFrame.Angles(math.pi, 0, 0)
		)
	end
	return function(bones, now)
		local left, right = bones.LeftGrip.Position, bones.RightGrip.Position
		for index = 1, SCOOPS do
			local turn = now * 0.95 + index * 2 / SCOOPS
			local share = turn % 1
			local isBack = math.floor(turn) % 2 == 1
			local from, to = if isBack then right else left, if isBack then left else right
			local spot = from:Lerp(to, share)
				+ Vector3.new(0, 12 + 34 * 4 * share * (1 - share), -4)
			bones[`Scoop{index}`] = CFrame.new(spot) * CFrame.Angles(turn * 5, 0, turn * 3)
		end
	end
end

local function addBook(add: Add, look: Look): Move
	local spine = at(2, 6, -8) * CFrame.Angles(0.75, 0, 0)
	for _, side in { -1, 1 } do
		local half = spine * CFrame.Angles(0, side * -0.2, 0) * at(side * 7.6, 0, 0)
		add(block(15.6, 22, 1, look.Scoops[1]), "LeftGrip", half * at(0, 0, -1.4))
		add(block(14.2, 20, 1.8, PAPER), "LeftGrip", half)
		for line = 0, 5 do
			add(
				block(10.6, 0.7, 0.3, PRINT:Lerp(PAPER, 0.4)),
				"LeftGrip",
				half * at(0, 7 - line * 2.8, 1)
			)
		end
		add(block(9, 5, 0.4, look.Scoops[3]), "LeftGrip", half * at(0, 3, -2))
	end
	add(block(14, 19.6, 0.4, PAPER), "Page", at(7, 0, 0))
	return function(bones, now)
		local turn = math.clamp((now % PAGE_SECONDS) / PAGE_SECONDS / 0.3, 0, 1)
		bones.Page = bones.LeftGrip
			* spine
			* at(0, 0, 1.4)
			* CFrame.Angles(0, -math.pi * turn * 0.96, 0)
	end
end

local function addDumbbells(add: Add, look: Look)
	local grip = at(0, -5, -5)
	for _, hand in { "LeftGrip", "RightGrip" } do
		add(column(3, 26, IRON), hand, grip * UPRIGHT * UPRIGHT)
		for _, side in { -1, 1 } do
			for ring, width in { 18, 14 } do
				local color = if ring == 1 then look.Waffle else look.Scoops[1]
				add(
					column(width, 4, color),
					hand,
					grip * at(side * (7 + ring * 4), 0, 0) * UPRIGHT * UPRIGHT
				)
			end
		end
	end
end

-- One flower, turned between its fingers.
local function addFlower(add: Add, look: Look): Move
	add(column(1.5, 24, LEAF), "Flower", at(0, -4, 0) * UPRIGHT)
	add(puff(8, 2, 4, LEAF), "Flower", at(4, -8, 0) * CFrame.Angles(0, 0, 0.5))
	for petal = 1, PETALS do
		local turn = CFrame.Angles(0, petal * math.pi * 2 / PETALS, 0)
		add(
			puff(6, 2, 10, look.Scoops[2 + petal % 2]),
			"Flower",
			at(0, 9, 0) * turn * CFrame.Angles(0.5, 0, 0) * at(0, 0, -6)
		)
	end
	add(puff(6, 5, 6, look.Eye), "Flower", at(0, 10, 0))
	return function(bones, now)
		bones.Flower = bones.RightGrip
			* at(0, 0, -7)
			* CFrame.Angles(-0.2, 0, 0)
			* CFrame.Angles(0, now * 2.4, 0)
	end
end

local function addMirror(add: Add, look: Look)
	local mirror = at(0, 13, -7) * CFrame.Angles(0.1, 0.12, 0)
	add(column(3, 16, GOLD), "LeftGrip", at(0, 1, -7) * UPRIGHT)
	add(puff(25, 29, 3.4, GOLD), "LeftGrip", mirror)
	add(puff(21, 25, 3.8, GLASS), "LeftGrip", mirror)
	for turn = 0, 1 do
		add(
			block(7, 7, 4, look.Eye),
			"LeftGrip",
			mirror * at(0, 16, 0) * CFrame.Angles(0, 0, turn * math.pi / 4)
		)
	end
	for _, side in { -1, 1 } do
		add(puff(4, 4, 4, look.Eye), "LeftGrip", mirror * at(side * 12.4, 0, 0))
	end
	add(
		block(2, 13, 0.4, Color3.new(1, 1, 1)),
		"LeftGrip",
		mirror * at(-4, 2, 1.9) * CFrame.Angles(0, 0, -0.5)
	)
end

-- The queen's own silver is gold.
local function addSpoon(add: Add, look: Look): Move
	local handle = CFrame.Angles(-0.9, 0, 0)
	add(column(2, 34, GOLD), "Spoon", handle * at(0, 8, 0) * UPRIGHT)
	add(puff(12, 16, 4, GOLD), "Spoon", handle * at(0, 32, 0))
	add(puff(9, 10, 6, look.Scoops[3]), "Spoon", handle * at(0, 33, -2))
	add(puff(4, 4, 4, look.Sauce), "Spoon", handle * at(0, -9, 0))
	return function(bones, _, isArmed)
		bones.Spoon = if isArmed then bones.RightHand * at(0, -5, -5) else AWAY
	end
end

-- It hangs on the captain's belt until it is needed.
local function addCutlass(add: Add, look: Look): Move
	local blade = CFrame.Angles(math.pi / 2, 0, 0)
	for piece = 0, 5 do
		-- A little more of a curve with each piece.
		local place = blade * CFrame.Angles(piece * 0.05, 0, 0) * at(0, 6 + piece * 6, 0)
		add(block(1.2, 7, 5.4 - piece * 0.5, STEEL), "Cutlass", place)
	end
	add(puff(3, 5, 11, GOLD), "Cutlass", blade * at(0, 1.6, 0))
	add(column(2.4, 10, look.Sauce), "Cutlass", blade * at(0, -4, 0) * UPRIGHT)
	add(puff(4, 4, 4, GOLD), "Cutlass", blade * at(0, -9, 0))
	return function(bones, _, isArmed)
		bones.Cutlass = if isArmed
			then bones.RightHand * at(0, -5, -4)
			else bones.Pelvis * at(-15, 3, 0) * CFrame.Angles(math.pi - 0.5, 0, 0)
	end
end

-- Little stars that never leave the prince alone.
local function addStars(add: Add, look: Look): Move
	for star = 1, STARS do
		local size = 3 + star % 3
		for turn = 0, 1 do
			local part = block(size, size, 1.6, if star % 2 == 0 then look.Eye else GOLD)
			part.Material = Enum.Material.Neon
			add(part, `Star{star}`, CFrame.Angles(0, 0, turn * math.pi / 4))
		end
	end
	return function(bones, now, isArmed)
		local speed = if isArmed then 5 else 0.8
		local head = bones.Head.Position
		for star = 1, STARS do
			local turn = now * speed + star * math.pi * 2 / STARS
			local rise = math.sin(now * 1.3 + star * 2) * 3
			local reach = 25 + star % 2 * 5
			bones[`Star{star}`] = CFrame.new(
				head + Vector3.new(math.cos(turn) * reach, 14 + rise, math.sin(turn) * reach)
			) * CFrame.Angles(0, turn, now)
		end
	end
end

-- Petals fall wherever she is, and drift back up around her.
local function addPetals(add: Add, look: Look): Move
	for petal = 1, DRIFTERS do
		add(puff(3, 0.9, 5, look.Scoops[2 + petal % 2]), `Petal{petal}`, CFrame.identity)
	end
	return function(bones, now, isArmed)
		local speed = if isArmed then 0.9 else 0.16
		local chest = bones.Chest.Position
		for petal = 1, DRIFTERS do
			local share = (now * speed + petal / DRIFTERS) % 1
			local turn = share * math.pi * 4 + petal * 2.4
			local reach = 24 + math.sin(petal * 5) * 5
			-- They are smallest where they come and go, which hides the jump.
			local height = share * 100 - 40
			bones[`Petal{petal}`] = CFrame.new(
				chest + Vector3.new(math.cos(turn) * reach, height, math.sin(turn) * reach)
			) * CFrame.Angles(turn * 1.3, turn, now * 2)
		end
	end
end

local function start(name: string): (Prop, Add)
	local model = Instance.new("Model")
	model.Name = name
	local pieces: { Piece } = {}
	local function add(part: BasePart, bone: string, offset: CFrame)
		part.Size *= BossRules.Scale
		local mesh = part:FindFirstChildOfClass("SpecialMesh")
		if mesh and mesh.MeshType == Enum.MeshType.FileMesh then
			mesh.Scale *= BossRules.Scale
		end
		part.Parent = model
		table.insert(pieces, { Part = part, Bone = bone, Offset = offset })
	end
	return { Model = model, Pieces = pieces, Poofs = { "LeftGrip" } }, add
end

--[[
	Builds what a boss always has about it, or nil for one that needs nothing. Its
	bones move with whether the boss is armed.
]]
function Module.buildCharm(look: Look): Prop?
	local charm, add = start("BossCharm")
	local stance = look.Rig.Stance
	if stance == "Regal" then
		charm.Move = addSpoon(add, look)
	elseif stance == "Showman" then
		charm.Move = addCutlass(add, look)
	elseif stance == "Stargazer" then
		charm.Move = addStars(add, look)
	elseif stance == "Enchantress" then
		charm.Move = addPetals(add, look)
	else
		return nil
	end
	return charm
end

--[[
	Builds what a boss brings out to pass the time, over the bones of its body.
]]
function Module.build(look: Look): Prop
	local prop, add = start("BossProp")
	local stance = look.Rig.Stance
	if stance == "Grump" then
		prop.Move = addNewspaper(add, look)
		prop.Poofs = { "LeftGrip", "RightGrip" }
	elseif stance == "Showman" then
		prop.Move = addJuggling(add, look)
		prop.Poofs = { "LeftGrip", "RightGrip" }
	elseif stance == "Regal" then
		prop.Move = addBook(add, look)
	elseif stance == "Flexer" then
		addDumbbells(add, look)
		prop.Poofs = { "LeftGrip", "RightGrip" }
	elseif stance == "Enchantress" then
		prop.Move = addFlower(add, look)
		prop.Poofs = { "RightGrip" }
	else
		addMirror(add, look)
	end
	return prop
end

return Module
