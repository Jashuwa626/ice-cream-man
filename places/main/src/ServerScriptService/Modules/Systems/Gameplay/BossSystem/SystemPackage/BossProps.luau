--!strict

const BossRules = require("./BossRules")
const BossSculpture = require("./BossSculpture")
const BossTypes = require("./BossTypes")
const Shapes = require("@game/ServerScriptService/Modules/Utilities/Shapes")

type Look = BossTypes.Look
type Piece = BossSculpture.Piece
type Bones = { [string]: CFrame }

export type Prop = {
	Model: Model,
	Pieces: { Piece },
	Poofs: { string }, -- the bones it appears on, in a cloud each
	-- Adds the bones of whatever moves by itself.
	Move: ((bones: Bones, now: number) -> ())?,
}

type Add = (part: BasePart, bone: string, offset: CFrame) -> ()

const PAPER = Color3.fromRGB(244, 238, 222)
const PRINT = Color3.fromRGB(96, 90, 92)
const IRON = Color3.fromRGB(70, 70, 82)
const GOLD = Color3.fromRGB(240, 190, 76)
const GLASS = Color3.fromRGB(206, 236, 248)
const CLOUD = Color3.fromRGB(150, 146, 184)
const RAIN = Color3.fromRGB(150, 190, 255)
const SCOOPS = 3
const DROPS = 7
-- One half of the newspaper, and how far the halves fold toward the reader.
const PAGE_SIZE = Vector2.new(24, 32)
const PAGE_FOLD = 0.2
const PAGE_LIFT = 3 -- the middle of the page over the hands
-- From the wrist to where the thumb parts from the fingers: out, and ahead.
const CROOK = Vector2.new(-3, -9.7)
const PAGE_SECONDS = 2.8 -- as fast as the Schemer reads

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
local function addNewspaper(add: Add, look: Look): (bones: Bones, now: number) -> ()
	local width, height = PAGE_SIZE.X, PAGE_SIZE.Y
	local lean = CFrame.Angles(-BossRules.PaperLean, 0, 0)
	for _, side in { -1, 1 } do
		local half = lean
			* at(side * (BossRules.PaperReach + CROOK.X), PAGE_LIFT, CROOK.Y)
			* CFrame.Angles(0, side * -PAGE_FOLD, 0)
			* at(side * -width / 2, 0, 0)
		add(block(width, height, 0.5, PAPER), "Paper", half)
		local faint = PRINT:Lerp(PAPER, 0.35)
		local head = block(width * 0.84, 5, 0.3, PRINT)
		-- The front page is the right one of somebody who faces the boss.
		addNewspaperText(head, if side == -1 then "DAILY SCOOP" else "MELTDOWN!")
		add(head, "Paper", half * at(0, height / 2 - 4.4, -0.3))
		local inner = side * -width * 0.22
		add(block(width * 0.38, 9, 0.3, faint), "Paper", half * at(inner, 3.4, -0.3))
		add(puff(5, 4.4, 0.6, look.Scoops[3]), "Paper", half * at(inner, 4.6, -0.4))
		add(block(3, 3.4, 0.4, look.Waffle), "Paper", half * at(inner, 1.4, -0.4))
		for line = 0, 7 do
			local isShort = line < 4
			local span = if isShort then width * 0.38 else width * 0.84
			local x = if isShort then -inner else 0
			local y = height / 2 - 9.6 - line * 2.6
			add(block(span, 0.8, 0.3, faint), "Paper", half * at(x, y, -0.3))
		end
		-- The pages it reads.
		add(block(width * 0.84, 2.4, 0.3, PRINT), "Paper", half * at(0, height / 2 - 3.4, 0.3))
		for line = 0, 8 do
			local y = height / 2 - 7.4 - line * 2.6
			add(block(width * 0.84, 0.7, 0.3, faint), "Paper", half * at(0, y, 0.3))
		end
	end
	return function(bones)
		bones.Paper = bones.LeftGrip:Lerp(bones.RightGrip, 0.5)
	end
end

local function addJuggling(add: Add, look: Look): (bones: Bones, now: number) -> ()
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

local function addBook(add: Add, look: Look): (bones: Bones, now: number) -> ()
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

local function addDumbbell(add: Add, look: Look)
	local grip = at(0, -5, -5)
	add(column(3, 26, IRON), "LeftGrip", grip * UPRIGHT * UPRIGHT)
	for _, side in { -1, 1 } do
		for ring, width in { 18, 14 } do
			local color = if ring == 1 then look.Waffle else look.Scoops[1]
			add(
				column(width, 4, color),
				"LeftGrip",
				grip * at(side * (7 + ring * 4), 0, 0) * UPRIGHT * UPRIGHT
			)
		end
	end
end

local function addTub(add: Add, look: Look): (bones: Bones, now: number) -> ()
	local tub = at(1, 1, -8)
	add(column(17, 15, PAPER), "LeftGrip", tub * UPRIGHT)
	add(column(17.4, 5, look.Scoops[2]), "LeftGrip", tub * UPRIGHT)
	add(column(18.4, 2, look.Scoops[1]), "LeftGrip", tub * at(0, 8, 0) * UPRIGHT)
	for scoop, x in { -4, 4 } do
		add(puff(10, 8, 11, look.Scoops[scoop + 1]), "LeftGrip", tub * at(x, 10, 0))
	end
	add(block(1.4, 15, 1.4, IRON), "RightGrip", at(-2, 5, -7) * CFrame.Angles(0.5, 0, 0.3))
	add(puff(5, 6.4, 2.6, IRON), "RightGrip", at(-4, 13, -3))
	for index, size in { 26, 20, 20, 15, 15 } do
		local side = if index % 2 == 0 then -1 else 1
		add(
			puff(size, size * 0.72, size * 0.9, CLOUD:Lerp(PAPER, index * 0.05)),
			"Air",
			at(side * (index // 2) * 10, 6 - (index // 2) * 1.8, 0)
		)
	end
	for drop = 1, DROPS do
		add(puff(1.6, 5, 1.6, RAIN), `Drop{drop}`, CFrame.identity)
	end
	return function(bones, now)
		for drop = 1, DROPS do
			local fall = (now * 1.1 + drop * 0.37) % 1
			local across = (drop - (DROPS + 1) / 2) * 6
			bones[`Drop{drop}`] = bones.Air * at(across, -fall * 40, math.sin(drop * 9) * 9)
		end
	end
end

local function addMirror(add: Add, look: Look)
	local mirror = at(0, 13, -7) * CFrame.Angles(0.1, 0.12, 0)
	add(column(3, 16, GOLD), "LeftGrip", at(0, 1, -7) * UPRIGHT)
	add(puff(25, 29, 3.4, GOLD), "LeftGrip", mirror)
	add(puff(21, 25, 3.8, GLASS), "LeftGrip", mirror)
	add(puff(6, 6, 5, look.Scoops[3]), "LeftGrip", mirror * at(0, 15, 0))
	for _, side in { -1, 1 } do
		add(puff(4, 4, 4, look.Eye), "LeftGrip", mirror * at(side * 12.4, 0, 0))
	end
	add(
		block(2, 13, 0.4, Color3.new(1, 1, 1)),
		"LeftGrip",
		mirror * at(-4, 2, 1.9) * CFrame.Angles(0, 0, -0.5)
	)
end

--[[
	Builds what a boss brings out to pass the time, over the bones of its body.
]]
function Module.build(look: Look): Prop
	local model = Instance.new("Model")
	model.Name = "BossProp"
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
	local stance = look.Rig.Stance
	local prop: Prop = { Model = model, Pieces = pieces, Poofs = { "LeftGrip" } }
	if stance == "Grump" then
		prop.Move = addNewspaper(add, look)
		prop.Poofs = { "LeftGrip", "RightGrip" }
	elseif stance == "Showman" then
		prop.Move = addJuggling(add, look)
		prop.Poofs = { "LeftGrip", "RightGrip" }
	elseif stance == "Schemer" then
		prop.Move = addBook(add, look)
	elseif stance == "Flexer" then
		addDumbbell(add, look)
	elseif stance == "Moper" then
		prop.Move = addTub(add, look)
		prop.Poofs = { "LeftGrip", "Air" }
	else
		addMirror(add, look)
	end
	return prop
end

return Module
