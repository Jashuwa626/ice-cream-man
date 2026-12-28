--!strict

const BossTypes = require("./BossTypes")
const Shapes = require("@game/ServerScriptService/Modules/Utilities/Shapes")

type Look = BossTypes.Look

export type Bone =
	"Base"
	| "Belly"
	| "Head"
	| "Jaw"
	| "LeftHand"
	| "RightHand"
	| "LeftArm1"
	| "LeftArm2"
	| "LeftArm3"
	| "RightArm1"
	| "RightArm2"
	| "RightArm3"

export type Piece = {
	Part: BasePart,
	Bone: Bone,
	Offset: CFrame,
}

export type Boss = {
	Model: Model,
	Pieces: { Piece },
}

const DARK = Color3.fromRGB(34, 22, 30)
const CREAM = Color3.fromRGB(255, 244, 224)
const CHERRY = Color3.fromRGB(206, 28, 52)
const GOLD = Color3.fromRGB(240, 186, 70)
const NEON = { Material = Enum.Material.Neon }

local Module = {}

-- Where each bone rests, from the middle of the foot. The front looks along -Z.
const REST: { [string]: CFrame } = {
	Base = CFrame.new(0, 4, 0),
	Belly = CFrame.new(0, 28, 0),
	Head = CFrame.new(0, 52, 0),
	Jaw = CFrame.new(0, 45, -11),
	LeftHand = CFrame.new(-40, 24, -14),
	RightHand = CFrame.new(40, 24, -14),
	LeftArm1 = CFrame.new(-22, 36, 0),
	LeftArm2 = CFrame.new(-31, 34, -3),
	LeftArm3 = CFrame.new(-37, 30, -8),
	RightArm1 = CFrame.new(22, 36, 0),
	RightArm2 = CFrame.new(31, 34, -3),
	RightArm3 = CFrame.new(37, 30, -8),
}
Module.Rest = REST

type Add = (part: BasePart, bone: Bone, offset: CFrame) -> ()

-- A scoop: a ball with a ragged skirt of lumps where it was pressed down.
local function addScoop(add: Add, bone: Bone, width: number, color: Color3, seed: number)
	add(
		Shapes.puff("Scoop", Vector3.new(width, width * 0.92, width), CFrame.identity, color),
		bone,
		CFrame.identity
	)
	const LUMPS = 11
	for lump = 1, LUMPS do
		-- The mouth takes the place of the front ones.
		if bone == "Head" and math.cos(lump * math.pi * 2 / LUMPS) < -0.6 then
			continue
		end
		local size = width * (0.3 + (lump * seed * 0.37) % 0.12)
		add(
			Shapes.puff("Scoop", Vector3.new(size * 1.1, size * 0.8, size), CFrame.identity, color),
			bone,
			CFrame.Angles(0, lump * math.pi * 2 / LUMPS, 0)
				* CFrame.new(0, -width * 0.27 - (lump * 0.7) % 1, width * 0.41)
		)
	end
end

-- Sauce poured over the top, with long drips.
local function addSauce(add: Add, bone: Bone, width: number, color: Color3, drips: number)
	add(
		Shapes.puff(
			"Sauce",
			Vector3.new(width * 0.88, width * 0.5, width * 0.88),
			CFrame.identity,
			color
		),
		bone,
		CFrame.new(0, width * 0.24, 0)
	)
	for drip = 1, drips do
		local length = width * (0.2 + (drip * 0.618) % 0.22)
		add(
			Shapes.puff(
				"Sauce",
				Vector3.new(width * 0.13, length, width * 0.1),
				CFrame.identity,
				color
			),
			bone,
			CFrame.Angles(0, drip * math.pi * 2 / drips + 0.2, 0)
				* CFrame.new(0, width * 0.17, width * 0.43)
				* CFrame.Angles(0.4, 0, 0)
		)
	end
end

local function addSprinkles(add: Add, bone: Bone, width: number, look: Look, count: number)
	for sprinkle = 1, count do
		local around = sprinkle * 2.399
		local up = 0.25 + (sprinkle * 0.618) % 0.75
		add(
			Shapes.block(
				"Sprinkle",
				Vector3.new(0.8, 0.8, 2.6),
				CFrame.identity,
				look.Sprinkles[sprinkle % #look.Sprinkles + 1]
			),
			bone,
			CFrame.Angles(0, around, 0)
				* CFrame.Angles(-up * 1.2, 0, 0)
				* CFrame.new(0, 0, -width * 0.485)
				* CFrame.Angles(0, 0, sprinkle)
				* CFrame.Angles(0, 1.5, 0)
		)
	end
end

local function addFace(add: Add, look: Look)
	-- Eyes: gumdrops that glow deep in dark sockets, under slabs of fudge.
	for _, side in { -1, 1 } do
		local eye = CFrame.Angles(0, side * -0.4, 0) * CFrame.new(0, 3.4, -15.4)
		add(Shapes.puff("Socket", Vector3.new(9.4, 8, 4), CFrame.identity, DARK), "Head", eye)
		add(
			Shapes.puff("Eye", Vector3.new(6, 5, 3.4), CFrame.identity, look.Eye, NEON),
			"Head",
			eye * CFrame.new(side * -0.4, -0.3, -1.3)
		)
		add(
			Shapes.block("Pupil", Vector3.new(1.1, 4, 0.8), CFrame.identity, DARK),
			"Head",
			eye * CFrame.new(side * -0.9, -0.3, -2.9)
		)
		add(
			Shapes.block("Brow", Vector3.new(11.6, 3.6, 4.6), CFrame.identity, look.Sauce),
			"Head",
			eye * CFrame.new(side * -0.5, 4.2, -1.4) * CFrame.Angles(0, 0, side * 0.42)
		)
		-- Wafer cheekbones, so the head has some edges.
		add(
			Shapes.wedge("Cheek", Vector3.new(3, 5.4, 9), CFrame.identity, look.Waffle),
			"Head",
			CFrame.Angles(0, side * -0.88, 0)
				* CFrame.new(0, -3.4, -15.6)
				* CFrame.Angles(0.2, math.pi, side * 0.3)
		)
	end
	add(
		Shapes.puff("Mouth", Vector3.new(19, 13, 9), CFrame.identity, look.Mouth),
		"Head",
		CFrame.new(0, -7.4, -12)
	)
	-- Broken wafer cones for teeth, big ones at the corners.
	for tooth = -3, 3 do
		local isFang = math.abs(tooth) == 2
		add(
			Shapes.cone(
				"Tooth",
				if isFang then 3.8 else 2.9,
				if isFang then 6.8 else 4.2,
				CFrame.identity,
				CREAM
			),
			"Head",
			CFrame.Angles(0, tooth * -0.15, 0)
				* CFrame.new(0, -4.6 - (if isFang then 1.2 else 0), -16)
				* CFrame.Angles(math.pi, 0, 0)
		)
	end
	-- The jaw is its own scoop, which drops open.
	add(
		Shapes.puff("Jaw", Vector3.new(21, 8.4, 13), CFrame.identity, look.Scoops[3]),
		"Jaw",
		CFrame.new(0, -5, 1)
	)
	for tooth = -3, 3 do
		add(
			Shapes.cone("Tooth", 2.9, 4.4, CFrame.identity, CREAM),
			"Jaw",
			CFrame.Angles(0, tooth * -0.15, 0) * CFrame.new(tooth * 0.5, -0.4, -4)
		)
	end
	add(
		Shapes.puff("Tongue", Vector3.new(10, 2.4, 8), CFrame.identity, CHERRY),
		"Jaw",
		CFrame.new(0, -1.6, -0.6)
	)
end

local function addTopper(add: Add, look: Look)
	local top = CFrame.new(0, 17, 0)
	if look.Topper == "Crown" or look.Topper == "Laurel" then
		local color = if look.Topper == "Crown" then look.Waffle else GOLD
		add(
			Shapes.column("Crown", 23, 5, CFrame.identity, color),
			"Head",
			top * CFrame.new(0, -1.4, 0) * CFrame.Angles(0, 0, math.rad(90))
		)
		for spike = 0, 8 do
			local turned = top * CFrame.Angles(0, spike * math.pi * 2 / 9, 0)
			add(
				Shapes.cone("Crown", 7.4, 13, CFrame.identity, color),
				"Head",
				turned * CFrame.new(0, 6.4, -10) * CFrame.Angles(-0.16, 0, 0)
			)
			add(
				Shapes.puff(
					"Jewel",
					Vector3.one * 3,
					CFrame.identity,
					look.Sprinkles[spike % #look.Sprinkles + 1],
					NEON
				),
				"Head",
				turned * CFrame.new(0, -1.4, -11.8)
			)
		end
		add(
			Shapes.puff("Cherry", Vector3.one * 11, CFrame.identity, CHERRY),
			"Head",
			top * CFrame.new(0, 5, 0)
		)
	elseif look.Topper == "Cherry" then
		-- Cone horns, and leaves around a cherry.
		add(
			Shapes.puff("Cherry", Vector3.one * 10, CFrame.identity, CHERRY),
			"Head",
			top * CFrame.new(0, 3, 0)
		)
		add(
			Shapes.block(
				"Stem",
				Vector3.new(0.9, 9, 0.9),
				CFrame.identity,
				Color3.fromRGB(78, 98, 52)
			),
			"Head",
			top * CFrame.new(1.4, 10.6, 0) * CFrame.Angles(0, 0, -0.3)
		)
		for leaf = 0, 4 do
			add(
				Shapes.wedge(
					"Leaf",
					Vector3.new(6, 1, 10),
					CFrame.identity,
					Color3.fromRGB(62, 132, 88)
				),
				"Head",
				top
					* CFrame.Angles(0, leaf * math.pi * 0.4, 0)
					* CFrame.new(0, -0.4, -8)
					* CFrame.Angles(-0.3, 0, 0)
			)
		end
	elseif look.Topper == "Anchor" then
		-- A captain's hat of wafer, with a peak and an anchor.
		add(
			Shapes.column("Hat", 25, 7, CFrame.identity, CREAM),
			"Head",
			top * CFrame.new(0, 1, 0) * CFrame.Angles(0, 0, math.rad(90))
		)
		add(
			Shapes.column("Hat", 21, 5, CFrame.identity, look.Sauce),
			"Head",
			top * CFrame.new(0, -2.6, 0) * CFrame.Angles(0, 0, math.rad(90))
		)
		add(
			Shapes.wedge("Hat", Vector3.new(18, 1.6, 8), CFrame.identity, DARK),
			"Head",
			top * CFrame.new(0, -4, -13)
		)
		for _, bar in
			{
				{ Vector3.new(1.4, 7.4, 1), Vector3.new(0, 1.6, -12.8) },
				{ Vector3.new(5, 1.2, 1), Vector3.new(0, 3.6, -12.8) },
				{ Vector3.new(7, 1.4, 1), Vector3.new(0, -1.4, -12.8) },
			}
		do
			add(
				Shapes.block("Badge", bar[1], CFrame.identity, GOLD),
				"Head",
				top * CFrame.new(bar[2])
			)
		end
	elseif look.Topper == "Trolley" then
		-- A cable car rides on its head like a hat.
		add(
			Shapes.block(
				"Trolley",
				Vector3.new(24, 3, 13),
				CFrame.identity,
				Color3.fromRGB(122, 44, 40)
			),
			"Head",
			top
		)
		add(
			Shapes.block(
				"Trolley",
				Vector3.new(20, 9, 10),
				CFrame.identity,
				Color3.fromRGB(154, 62, 50)
			),
			"Head",
			top * CFrame.new(0, 5.4, 0)
		)
		add(
			Shapes.block("Trolley", Vector3.new(26, 1.6, 14), CFrame.identity, CREAM),
			"Head",
			top * CFrame.new(0, 10.4, 0)
		)
		for pane = -2, 2 do
			add(
				Shapes.block("Window", Vector3.new(2.8, 4.4, 10.6), CFrame.identity, look.Eye, NEON),
				"Head",
				top * CFrame.new(pane * 3.8, 6.2, 0)
			)
		end
	else
		-- A crater that glows.
		add(
			Shapes.cone(
				"Crater",
				27,
				16,
				CFrame.identity,
				look.Scoops[1],
				{ Material = Enum.Material.Basalt }
			),
			"Head",
			top * CFrame.new(0, 3.4, 0)
		)
		add(
			Shapes.puff("Lava", Vector3.new(10, 5, 10), CFrame.identity, look.Sauce, NEON),
			"Head",
			top * CFrame.new(0, 9.4, 0)
		)
		for flow = 0, 5 do
			add(
				Shapes.block("Lava", Vector3.new(1.6, 14, 1.2), CFrame.identity, look.Sauce, NEON),
				"Head",
				top
					* CFrame.Angles(0, flow * math.pi / 3 + 0.3, 0)
					* CFrame.new(0, 3, -7.4)
					* CFrame.Angles(0.72, 0, 0)
			)
		end
	end
end

local function addArm(add: Add, side: "Left" | "Right", look: Look)
	local sign = if side == "Left" then -1 else 1
	for index, width in { 17, 14.5, 13 } do
		local bone = `{side}Arm{index}` :: any
		add(
			Shapes.puff(
				"Arm",
				Vector3.new(width, width * 0.94, width),
				CFrame.identity,
				if index % 2 == 1 then look.Arm else look.Scoops[2]
			),
			bone,
			CFrame.identity
		)
		if index == 1 then
			-- Waffle armor on the shoulder.
			for plate = 0, 2 do
				add(
					Shapes.cone("Spike", 6 - plate, 10 - plate * 2, CFrame.identity, look.Waffle),
					bone,
					CFrame.Angles(0, 0, sign * (-0.3 - plate * 0.62)) * CFrame.new(0, 10.4, 0)
				)
			end
		end
	end
	local hand = `{side}Hand` :: any
	add(
		Shapes.puff("Hand", Vector3.new(18, 15, 18), CFrame.identity, look.Arm),
		hand,
		CFrame.identity
	)
	add(
		Shapes.puff("Sauce", Vector3.new(15, 8, 15), CFrame.identity, look.Sauce),
		hand,
		CFrame.new(0, 4.6, 0)
	)
	-- Claws of waffle cone.
	for claw = -1, 1 do
		add(
			Shapes.cone("Claw", 6.4, 15, CFrame.identity, look.Waffle),
			hand,
			CFrame.Angles(0, claw * -0.62, 0)
				* CFrame.new(0, -3, -12.4)
				* CFrame.Angles(-1.95, 0, 0)
		)
	end
	add(
		Shapes.cone("Claw", 5.4, 11, CFrame.identity, look.Waffle),
		hand,
		CFrame.Angles(0, sign * 1.6, 0) * CFrame.new(0, -3, -9.4) * CFrame.Angles(-2, 0, 0)
	)
end

--[[
	Builds a boss at rest around the origin. Each piece rides on a bone, for whoever
	animates it to place.
]]
function Module.build(look: Look, isPortrait: boolean?): Boss
	local model = Instance.new("Model")
	model.Name = "Boss"
	local pieces: { Piece } = {}
	local function add(part: BasePart, bone: Bone, offset: CFrame)
		-- Columns lie on their side until they are turned.
		part.CastShadow = part.Name == "Scoop"
		part.CFrame = REST[bone] * offset
		part.Parent = model
		table.insert(pieces, { Part = part, Bone = bone, Offset = offset })
	end
	addScoop(add, "Head", 34, look.Scoops[3], 3)
	addSauce(add, "Head", 34, look.Sauce, 9)
	addFace(add, look)
	addTopper(add, look)
	if not isPortrait then
		addScoop(add, "Base", 46, look.Scoops[1], 1)
		addScoop(add, "Belly", 40, look.Scoops[2], 2)
		addSauce(add, "Belly", 40, look.Sauce, 8)
		addSprinkles(add, "Head", 34, look, 16)
		addSprinkles(add, "Belly", 40, look, 16)
		-- A belt of waffle plates.
		for plate = 0, 9 do
			add(
				Shapes.block("Belt", Vector3.new(9, 9, 1.8), CFrame.identity, look.Waffle),
				"Belly",
				CFrame.Angles(0, plate * math.pi / 5, 0)
					* CFrame.new(0, -9, -19.4)
					* CFrame.Angles(-0.3, 0, math.rad(45))
			)
		end
		addArm(add, "Left", look)
		addArm(add, "Right", look)
	end
	return { Model = model, Pieces = pieces }
end

return Module
