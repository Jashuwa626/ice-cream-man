--!strict

const ReplicatedStorage = game:GetService("ReplicatedStorage")

const PetFace = require("./PetFace")
const PetPieces = require("./PetPieces")

export type Pet = PetPieces.Pet
export type PetPiece = PetPieces.PetPiece

const add = PetPieces.addPuff
const addBlock = PetPieces.addBlock
const addColumn = PetPieces.addColumn
const addWheel = PetPieces.addWheel
const at = PetPieces.at

const WHITE = Color3.fromRGB(255, 252, 246)
const DARK = Color3.fromRGB(46, 36, 56)
const PINK = Color3.fromRGB(255, 140, 184)
const CHERRY = Color3.fromRGB(230, 40, 62)
const WAFFLE = Color3.fromRGB(232, 170, 92)
const CHOCOLATE = Color3.fromRGB(112, 66, 46)

const BLUSH = Color3.fromRGB(255, 150, 160)

local Module = {}

local function rgb(red: number, green: number, blue: number): Color3
	return Color3.fromRGB(red, green, blue)
end

local function buildSprinkles(pet: Pet)
	pet.Bounce = 0.5
	add(pet, Vector3.new(2.2, 1.9, 2.2), at(0, 0.95, 0), WAFFLE)
	add(pet, Vector3.new(2.6, 1.2, 2.6), at(0, 2.05, 0), PINK)
	add(pet, Vector3.new(1.8, 1, 1.8), at(0, 2.65, 0), WHITE)
	add(pet, Vector3.new(0.7, 0.7, 0.7), at(0, 3.3, 0), CHERRY)
	addColumn(pet, 0.08, 0.5, at(0.1, 3.75, 0) * CFrame.Angles(0, 0, -0.4), CHOCOLATE)
	for index = 1, 7 do
		local angle = index / 7 * math.pi * 2
		add(
			pet,
			Vector3.new(0.18, 0.18, 0.5),
			CFrame.Angles(0, angle, 0) * at(0, 2.3, 1.12) * CFrame.Angles(0, index, 0),
			Color3.fromHSV(index / 7, 0.6, 1)
		)
	end
	for _, side in { -1, 1 } do
		add(pet, Vector3.new(0.7, 0.5, 1), at(side * 0.5, 0.1, -0.2), CHERRY)
	end
	local cup = PetFace.ball(Vector3.new(0, 0.95, 0), Vector3.new(2.2, 1.9, 2.2))
	PetFace.addEyes(pet, cup, {
		Kind = "Round",
		Y = 1.15,
		Spread = 0.4,
		Size = 0.66,
		Iris = rgb(82, 156, 222),
		Pupil = 0.66,
		Lid = rgb(206, 142, 70),
		Cheeks = BLUSH,
	})
	PetFace.addMouth(pet, cup, { Kind = "Open", Y = 0.7, Width = 0.44, HasTongue = true })
end

local function buildBoingo(pet: Pet)
	const GREEN = Color3.fromRGB(110, 214, 90)
	const LIME = Color3.fromRGB(214, 244, 130)
	pet.Bounce = 1.5
	add(pet, Vector3.new(2.6, 1.8, 2.3), at(0, 1.6, 0), GREEN)
	add(pet, Vector3.new(2.1, 1.2, 1.4), at(0, 1.35, -0.6), LIME)
	-- A toy spring in place of legs.
	for coil = 0, 3 do
		add(
			pet,
			Vector3.new(1.1, 0.22, 1.1),
			at(0, 0.65 - coil * 0.24, 0) * CFrame.Angles(0.25, 0, 0),
			if coil % 2 == 0 then Color3.fromRGB(255, 208, 64) else WHITE
		)
	end
	for _, side in { -1, 1 } do
		add(pet, Vector3.new(0.6, 0.35, 1), at(side * 1.35, 1.3, -0.3), GREEN)
	end
	local bulges = PetFace.wall(Vector3.new(0, 1.6, 0), -0.45)
	PetFace.addEyes(pet, bulges, {
		Kind = "Round",
		Y = 2.65,
		Spread = 0.62,
		Size = 1,
		Iris = rgb(255, 184, 52),
		Droop = 0.24,
		Gaze = Vector2.new(0.06, 0),
		Lid = rgb(84, 180, 72),
	})
	local belly = PetFace.both(
		PetFace.ball(Vector3.new(0, 1.6, 0), Vector3.new(2.6, 1.8, 2.3)),
		PetFace.ball(Vector3.new(0, 1.35, -0.6), Vector3.new(2.1, 1.2, 1.4))
	)
	PetFace.addMouth(
		pet,
		belly,
		{ Kind = "Line", Y = 1.55, Width = 1.5, Curve = 0.17, HasTongue = true }
	)
end

local function buildZoomer(pet: Pet)
	const SHELL = Color3.fromRGB(255, 150, 50)
	const BODY = Color3.fromRGB(255, 226, 150)
	pet.Bounce = 0.25
	add(pet, Vector3.new(1.4, 0.9, 3.4), at(0, 0.4, 0), BODY)
	add(pet, Vector3.new(1.3, 1.6, 1.2), at(0, 1.1, -1.3), BODY)
	add(pet, Vector3.new(1.7, 2.3, 2.3), at(0, 1.5, 0.4), SHELL)
	add(pet, Vector3.new(1.85, 1.5, 1.5), at(0, 1.5, 0.4), Color3.fromRGB(255, 208, 64))
	add(pet, Vector3.new(2, 0.7, 0.7), at(0, 1.5, 0.4), SHELL)
	for _, side in { -1, 1 } do
		add(pet, Vector3.new(0.2, 1, 0.2), at(side * 0.4, 1.9, -1.35), BODY)
	end
	-- A firework strapped to the shell.
	add(pet, Vector3.new(0.8, 0.8, 2.2), at(0, 2.9, 0.6), CHERRY)
	add(pet, Vector3.new(0.6, 0.6, 0.8), at(0, 2.9, -0.5), WHITE)
	local flame = add(pet, Vector3.new(0.6, 0.6, 1.3), at(0, 2.9, 2), Color3.fromRGB(255, 214, 70))
	flame.Part.Material = Enum.Material.Neon
	-- Low lids and a smirk: this snail knows how fast it is.
	local stalks = PetFace.wall(Vector3.new(0, 1.1, -1.3), -1.4)
	PetFace.addEyes(pet, stalks, {
		Kind = "Round",
		Y = 2.4,
		Spread = 0.45,
		Size = 0.8,
		Iris = rgb(206, 92, 50),
		Droop = 0.34,
		Tilt = 0.32,
		Lid = rgb(240, 196, 110),
	})
	local head = PetFace.ball(Vector3.new(0, 1.1, -1.3), Vector3.new(1.3, 1.6, 1.2))
	PetFace.addMouth(pet, head, { Kind = "Line", Y = 0.98, Width = 0.7, Curve = 0.16, Skew = 0.1 })
end

local function buildBooBubble(pet: Pet)
	const BLUE = Color3.fromRGB(90, 170, 255)
	pet.Hover = 1.4
	pet.Bounce = 0.6
	add(pet, Vector3.new(2.4, 2.8, 2.3), at(0, 1.6, 0), BLUE, 0.3)
	add(pet, Vector3.new(1.5, 1.8, 1.4), at(0, 1.7, 0.1), Color3.fromRGB(180, 224, 255), 0.35)
	for lobe = 0, 4 do
		local angle = lobe / 5 * math.pi * 2
		add(
			pet,
			Vector3.new(0.85, 1.3, 0.85),
			at(math.cos(angle) * 0.75, 0.35, math.sin(angle) * 0.75),
			BLUE,
			0.3
		)
	end
	for _, side in { -1, 1 } do
		add(pet, Vector3.new(0.6, 0.9, 0.6), at(side * 1.25, 1.7, -0.4), BLUE, 0.2).Flap = side
			* 0.3
	end
	add(pet, Vector3.new(0.4, 0.5, 0.2), at(-0.6, 2.6, -0.75), WHITE)
	-- More scared of you than you are of it.
	local bubble = PetFace.ball(Vector3.new(0, 1.6, 0), Vector3.new(2.4, 2.8, 2.3))
	PetFace.addEyes(pet, bubble, {
		Kind = "Bead",
		Y = 1.95,
		Spread = 0.42,
		Size = 0.72,
		Width = 0.72,
		Height = 1.05,
		Lid = rgb(120, 190, 255),
		Brow = { Color = rgb(40, 92, 176), Angle = -0.5, Raise = 0.05, Thickness = 0.13 },
		Cheeks = rgb(255, 176, 208),
	})
	PetFace.addMouth(pet, bubble, { Kind = "Oh", Y = 1.3, Width = 0.36 })
end

local function buildToasty(pet: Pet)
	const SCALE = Color3.fromRGB(160, 96, 230)
	const BELLY = Color3.fromRGB(255, 214, 150)
	const WING = Color3.fromRGB(255, 128, 92)
	const HORN = Color3.fromRGB(255, 236, 190)
	pet.Hover = 2.4
	pet.Bounce = 0.7
	add(pet, Vector3.new(1.9, 2, 1.8), at(0, 1, 0.2), SCALE)
	add(pet, Vector3.new(1.4, 1.6, 1.2), at(0, 0.95, -0.35), BELLY)
	add(pet, Vector3.new(2.5, 2.1, 2.1), at(0, 2.7, -0.3), SCALE)
	add(pet, Vector3.new(1.6, 1, 1.1), at(0, 2.2, -1.2), BELLY)
	for _, side in { -1, 1 } do
		add(pet, Vector3.new(0.18, 0.13, 0.12), at(side * 0.24, 2.46, -1.6), DARK)
		add(
			pet,
			Vector3.new(0.4, 1, 0.4),
			at(side * 0.8, 3.8, 0) * CFrame.Angles(0.4, 0, side * -0.35),
			HORN
		)
		add(pet, Vector3.new(0.65, 0.5, 0.9), at(side * 0.55, 0.05, -0.2), SCALE)
		add(pet, Vector3.new(0.4, 0.7, 0.4), at(side * 0.95, 1.2, -0.5), SCALE)
		for rib = 0, 2 do
			add(
				pet,
				Vector3.new(1.5 - rib * 0.25, 1.1 - rib * 0.15, 0.22),
				at(side * (1.3 + rib * 0.65), 1.9 - rib * 0.12, 0.7),
				if rib % 2 == 0 then WING else HORN
			).Flap = side
				* 0.75
		end
	end
	for spike = 0, 2 do
		add(pet, Vector3.new(0.3, 0.7, 0.5), at(0, 3.7 - spike * 1, 0.5 + spike * 0.25), WING)
	end
	for joint = 1, 4 do
		add(
			pet,
			Vector3.one * (1 - joint * 0.17),
			at(math.sin(joint) * 0.2, 0.6 - joint * 0.08, 0.8 + joint * 0.45),
			SCALE
		)
	end
	local ember = add(pet, Vector3.one * 0.5, at(0, 0.3, 2.9), Color3.fromRGB(255, 196, 60))
	ember.Part.Material = Enum.Material.Neon
	local head = PetFace.ball(Vector3.new(0, 2.7, -0.3), Vector3.new(2.5, 2.1, 2.1))
	PetFace.addEyes(pet, head, {
		Kind = "Round",
		Y = 3.05,
		Spread = 0.55,
		Size = 0.8,
		Iris = rgb(255, 176, 46),
		Droop = 0.22,
		Tilt = 0.24,
		Lid = rgb(126, 70, 196),
		Brow = { Color = rgb(92, 46, 150), Angle = 0.42, Raise = -0.04, Thickness = 0.22 },
	})
	local muzzle = PetFace.ball(Vector3.new(0, 2.2, -1.2), Vector3.new(1.6, 1, 1.1))
	for _, side in { -1, 1 } do
		add(pet, Vector3.new(0.15, 0.3, 0.13), at(side * 0.34, 1.95, -1.66), WHITE).Rides =
			muzzle.Middle
	end
	PetFace.addMouth(pet, muzzle, { Kind = "Line", Y = 2.02, Width = 1, Curve = 0.14, Skew = 0.05 })
end

local function addFeet(pet: Pet, color: Color3, spread: number)
	for _, side in { -1, 1 } do
		add(pet, Vector3.new(0.7, 0.45, 0.95), at(side * spread, 0.1, -0.15), color)
	end
end

local function buildScoopy(pet: Pet)
	const MINT = Color3.fromRGB(150, 226, 196)
	pet.Hover = 0.5
	pet.Bounce = 0.7
	for ring = 0, 5 do
		addColumn(pet, 0.45 + ring * 0.27, 0.34, at(0, 0.15 + ring * 0.33, 0), WAFFLE)
		addColumn(
			pet,
			0.6 + ring * 0.27,
			0.08,
			at(0, 0.3 + ring * 0.33, 0),
			Color3.fromRGB(196, 124, 62)
		)
	end
	add(pet, Vector3.new(2.7, 2.4, 2.7), at(0, 2.9, 0), MINT)
	for drip = 0, 6 do
		local turn = CFrame.Angles(0, drip / 7 * math.pi * 2, 0)
		add(pet, Vector3.new(0.75, 0.9 + drip % 2 * 0.4, 0.6), turn * at(0, 2.1, 0.98), MINT)
	end
	add(pet, Vector3.new(1.1, 0.7, 1.1), at(0, 4, 0), CHOCOLATE)
	add(pet, Vector3.one * 0.6, at(0.1, 4.5, 0), CHERRY)
	local scoop = PetFace.ball(Vector3.new(0, 2.9, 0), Vector3.new(2.7, 2.4, 2.7))
	PetFace.addEyes(pet, scoop, {
		Kind = "Round",
		Y = 3.2,
		Spread = 0.46,
		Size = 0.74,
		Iris = rgb(80, 168, 104),
		Pupil = 0.62,
		Lashes = 3,
		Lid = rgb(116, 198, 166),
		Cheeks = rgb(255, 164, 178),
	})
	PetFace.addMouth(
		pet,
		scoop,
		{ Kind = "Open", Y = 2.72, Width = 0.8, HasTeeth = true, HasTongue = true }
	)
end

local function buildOatie(pet: Pet)
	const COOKIE = Color3.fromRGB(206, 148, 88)
	const RAISIN = Color3.fromRGB(84, 48, 62)
	pet.IsRigid = true
	pet.Bounce = 0.6
	addWheel(pet, 3.1, 0.55, at(0, 1.8, 0), COOKIE)
	addWheel(pet, 2.7, 0.75, at(0, 1.8, 0), Color3.fromRGB(222, 168, 104))
	for index, spot in
		{
			Vector2.new(-0.95, 2.6),
			Vector2.new(0.9, 2.75),
			Vector2.new(1.05, 1.5),
			Vector2.new(-1.05, 1.3),
			Vector2.new(0.35, 0.75),
			Vector2.new(-0.1, 3),
		}
	do
		for _, face in { -1, 1 } do
			add(
				pet,
				Vector3.new(0.42, 0.34, 0.26),
				at(spot.X, spot.Y, face * 0.38) * CFrame.Angles(0, 0, index),
				RAISIN
			)
		end
		add(
			pet,
			Vector3.new(0.5, 0.16, 0.2),
			at(0, 1.8, 0) * CFrame.Angles(0, 0, index / 6 * math.pi * 2 + 0.2) * at(0, 1.2, -0.36),
			Color3.fromRGB(240, 208, 150)
		)
	end
	addFeet(pet, RAISIN, 0.55)
	local front = PetFace.wall(Vector3.new(0, 1.8, 0), -0.38)
	PetFace.addEyes(pet, front, {
		Kind = "Bead",
		Y = 2,
		Spread = 0.42,
		Size = 0.56,
		Width = 0.8,
		Lid = rgb(196, 138, 78),
		Brow = { Color = rgb(122, 74, 40), Raise = 0.1, Angle = -0.2, Thickness = 0.18 },
		Cheeks = rgb(240, 146, 116),
	})
	PetFace.addMouth(pet, front, { Kind = "Line", Y = 1.4, Width = 0.62, Curve = 0.3 })
end

local function buildSmudge(pet: Pet)
	pet.Bounce = 0.5
	addBlock(pet, Vector3.new(1.7, 1.2, 1.3), at(0, 2.5, 0) * CFrame.Angles(0, 0, 0.06), PINK)
	add(pet, Vector3.new(1.75, 0.8, 1.35), at(0.05, 3, 0), PINK)
	addBlock(pet, Vector3.new(1.8, 1.5, 1.4), at(0, 1.2, 0), Color3.fromRGB(96, 150, 226))
	addBlock(pet, Vector3.new(1.84, 0.4, 1.44), at(0, 1.2, 0), WHITE)
	addFeet(pet, PINK, 0.5)
	-- Smug, since it never says sorry.
	local front = PetFace.wall(Vector3.new(0, 2.5, 0), -0.67)
	PetFace.addEyes(pet, front, {
		Kind = "Round",
		Y = 2.7,
		Spread = 0.38,
		Size = 0.6,
		Droop = 0.42,
		Gaze = Vector2.new(0.16, 0),
		Lid = rgb(222, 104, 148),
		Brow = { Color = rgb(150, 56, 96), Raise = -0.02, Cocked = 0.28, Thickness = 0.17 },
	})
	PetFace.addMouth(pet, front, { Kind = "Line", Y = 2.16, Width = 0.6, Curve = 0.1, Skew = 0.16 })
end

local function buildStubby(pet: Pet)
	const YELLOW = Color3.fromRGB(250, 200, 70)
	pet.IsRigid = true
	pet.Bounce = 0.9
	addColumn(pet, 1.3, 2.1, at(0, 1.6, 0), YELLOW)
	addColumn(pet, 1.36, 0.4, at(0, 0.5, 0), Color3.fromRGB(196, 206, 222))
	addColumn(pet, 1.25, 0.5, at(0, 0.15, 0), PINK)
	for ring = 0, 3 do
		addColumn(pet, 1.15 - ring * 0.25, 0.28, at(0, 2.8 + ring * 0.26, 0), WAFFLE)
	end
	addColumn(pet, 0.26, 0.4, at(0, 3.95, 0), DARK)
	for _, side in { -1, 1 } do
		add(pet, Vector3.new(0.3, 0.9, 0.3), at(side * 0.8, 1.5, 0), YELLOW).Flap = side * 0.4
	end
	local side = PetFace.drum(Vector3.new(0, 1.6, 0), 1.3)
	PetFace.addEyes(pet, side, {
		Kind = "Round",
		Y = 2.08,
		Spread = 0.3,
		Size = 0.58,
		Height = 1.15,
		Pupil = 0.42,
		Lid = rgb(224, 168, 44),
		Brow = { Color = rgb(150, 92, 34), Raise = 0.14, Angle = -0.1, Thickness = 0.15 },
	})
	PetFace.addMouth(
		pet,
		side,
		{ Kind = "Open", Y = 1.5, Width = 0.56, Drop = 0.6, HasTeeth = true, HasTongue = true }
	)
end

local function buildSudsy(pet: Pet)
	const SPONGE = Color3.fromRGB(246, 206, 92)
	pet.Bounce = 0.8
	addBlock(pet, Vector3.new(2.6, 1.7, 1.2), at(0, 1.3, 0), SPONGE)
	addBlock(pet, Vector3.new(2.62, 0.45, 1.22), at(0, 0.5, 0), Color3.fromRGB(84, 176, 120))
	for index = 0, 6 do
		add(
			pet,
			Vector3.one * (0.6 + index % 3 * 0.22),
			at(index * 0.38 - 1.15, 2.25 + index % 2 * 0.25, index % 3 * 0.25 - 0.25),
			WHITE,
			0.1
		)
	end
	for _, spot in
		{ Vector2.new(-1, 1.8), Vector2.new(1, 1.2), Vector2.new(-0.95, 1), Vector2.new(0.9, 1.85) }
	do
		add(
			pet,
			Vector3.new(0.3, 0.26, 0.1),
			at(spot.X, spot.Y, -0.6),
			Color3.fromRGB(214, 164, 56)
		)
	end
	local front = PetFace.wall(Vector3.new(0, 1.3, 0), -0.62)
	PetFace.addEyes(pet, front, {
		Kind = "Happy",
		Y = 1.72,
		Spread = 0.46,
		Size = 0.58,
		Lid = SPONGE,
		Cheeks = rgb(250, 146, 118),
	})
	PetFace.addMouth(
		pet,
		front,
		{ Kind = "Open", Y = 1.32, Width = 0.72, HasTeeth = true, HasTongue = true }
	)
end

local function buildGulp(pet: Pet)
	const BLUE = Color3.fromRGB(110, 190, 240)
	pet.Bounce = 0.6
	addColumn(pet, 1.5, 2.2, at(0, 1.2, 0), BLUE)
	add(pet, Vector3.new(1.5, 1, 1.5), at(0, 2.3, 0), BLUE)
	addColumn(pet, 1.54, 0.5, at(0, 0.55, 0), WHITE)
	addColumn(pet, 0.8, 0.5, at(0, 2.95, 0), Color3.fromRGB(255, 120, 90))
	addColumn(pet, 0.4, 0.4, at(0, 3.35, 0), WHITE)
	addFeet(pet, Color3.fromRGB(255, 120, 90), 0.45)
	local side = PetFace.drum(Vector3.new(0, 1.2, 0), 1.5)
	PetFace.addEyes(pet, side, {
		Kind = "Round",
		Y = 1.92,
		Spread = 0.34,
		Size = 0.58,
		Iris = rgb(40, 104, 190),
		Pupil = 0.62,
		Droop = 0.16,
		Lashes = 2,
		Lid = rgb(76, 156, 214),
		Cheeks = rgb(255, 156, 150),
	})
	PetFace.addMouth(
		pet,
		side,
		{ Kind = "Line", Y = 1.3, Width = 0.62, Curve = 0.22, HasTongue = true }
	)
end

local function buildDumbelle(pet: Pet)
	const IRON = Color3.fromRGB(92, 98, 120)
	pet.IsRigid = true
	pet.Hover = 0.3
	pet.Bounce = 0.35
	local along = CFrame.Angles(0, 0, math.rad(90))
	addColumn(pet, 0.6, 2.6, at(0, 1.4, 0) * along, Color3.fromRGB(196, 206, 222))
	for _, side in { -1, 1 } do
		addColumn(pet, 2.3, 0.6, at(side * 1.2, 1.4, 0) * along, IRON)
		addColumn(pet, 1.7, 0.4, at(side * 1.7, 1.4, 0) * along, PINK)
	end
	add(pet, Vector3.new(1.5, 1.4, 1.3), at(0, 1.4, 0), PINK)
	-- A sweatband, for the hard days.
	addColumn(pet, 1.46, 0.24, at(0, 2, 0), WHITE)
	-- One more rep.
	local grip = PetFace.ball(Vector3.new(0, 1.4, 0), Vector3.new(1.5, 1.4, 1.3))
	PetFace.addEyes(pet, grip, {
		Kind = "Round",
		Y = 1.6,
		Spread = 0.28,
		Size = 0.46,
		Droop = 0.2,
		Tilt = 0.28,
		Lid = rgb(218, 96, 142),
		Brow = { Color = rgb(120, 44, 84), Angle = 0.5, Raise = -0.12, Thickness = 0.24 },
	})
	PetFace.addMouth(
		pet,
		grip,
		{ Kind = "Gritted", Y = 1.2, Width = 0.56, Curve = 0.08, Drop = 0.34, Thickness = 0.07 }
	)
end

local function buildTreads(pet: Pet)
	const RUBBER = Color3.fromRGB(56, 54, 66)
	pet.IsRigid = true
	pet.Bounce = 0.7
	addWheel(pet, 3, 1.1, at(0, 1.6, 0), RUBBER)
	addWheel(pet, 1.9, 1.2, at(0, 1.6, 0), Color3.fromRGB(214, 220, 232))
	addWheel(pet, 1.6, 1.3, at(0, 1.6, 0), WHITE)
	for lug = 0, 11 do
		local turn = at(0, 1.6, 0) * CFrame.Angles(0, 0, lug / 12 * math.pi * 2)
		addBlock(pet, Vector3.new(0.36, 0.3, 1.14), turn * at(0, 1.48, 0), RUBBER)
	end
	local hub = PetFace.wall(Vector3.new(0, 1.6, 0), -0.66)
	PetFace.addEyes(pet, hub, {
		Kind = "Round",
		Y = 1.8,
		Spread = 0.33,
		Size = 0.54,
		Iris = rgb(230, 120, 48),
		Droop = 0.36,
		Tilt = 0.12,
		Lid = rgb(120, 122, 142),
		Brow = { Color = RUBBER, Angle = 0.15, Raise = -0.06, Cocked = 0.2, Thickness = 0.22 },
	})
	PetFace.addMouth(pet, hub, { Kind = "Line", Y = 1.27, Width = 0.66, Curve = 0.16, Skew = 0.1 })
end

local function buildGlobey(pet: Pet)
	const LAND = Color3.fromRGB(110, 196, 104)
	pet.IsRigid = true
	pet.Bounce = 0.4
	addColumn(pet, 1.7, 0.3, at(0, 0.15, 0), Color3.fromRGB(150, 98, 60))
	addColumn(pet, 0.3, 0.8, at(0, 0.6, 0), Color3.fromRGB(240, 200, 90))
	add(pet, Vector3.one * 2.5, at(0, 2.1, 0), Color3.fromRGB(92, 164, 232))
	for index = 0, 5 do
		local turn = at(0, 2.1, 0)
			* CFrame.Angles(0, index * 1.05 + 0.5, 0)
			* CFrame.Angles((index % 3 - 1) * 0.5, 0, 0)
		add(pet, Vector3.new(1.1, 0.8, 0.3), turn * at(0, 0, 1.12), LAND)
	end
	add(pet, Vector3.new(1.2, 0.4, 1.2), at(0, 3.2, 0), WHITE)
	-- A classroom know-it-all, monocle and all.
	local globe = PetFace.ball(Vector3.new(0, 2.1, 0), Vector3.new(2.62, 2.62, 2.62))
	PetFace.addEyes(pet, globe, {
		Kind = "Round",
		Y = 2.42,
		Spread = 0.44,
		Size = 0.66,
		Iris = rgb(134, 84, 52),
		Lid = rgb(62, 128, 196),
		Brow = { Color = rgb(238, 240, 244), Raise = 0.08, Cocked = 0.18, Thickness = 0.22 },
	})
	PetFace.addMonocle(pet, globe, 0.44, 2.42, 0.86, rgb(240, 200, 90))
	PetFace.addMouth(
		pet,
		globe,
		{ Kind = "Line", Y = 1.72, Width = 0.7, Curve = 0.22, Thickness = 0.11 }
	)
end

local function buildKettle(pet: Pet)
	const IRON = Color3.fromRGB(88, 94, 124)
	pet.IsRigid = true
	pet.Bounce = 0.3
	add(pet, Vector3.new(2.6, 2.4, 2.6), at(0, 1.3, 0), IRON)
	addColumn(pet, 1.9, 0.3, at(0, 0.2, 0), IRON)
	local handle: { Vector3 } = {}
	for step = 0, 10 do
		local angle = math.rad(step / 10 * 180)
		table.insert(handle, Vector3.new(math.cos(angle) * 0.85, 2.2 + math.sin(angle) * 1, 0))
	end
	PetPieces.addStroke(pet, handle, 0.42, Color3.fromRGB(150, 110, 240))
	-- Arms that never skip a day.
	for _, side in { -1, 1 } do
		add(pet, Vector3.new(0.8, 0.8, 0.8), at(side * 1.5, 1.7, 0), IRON).Flap = side * 0.2
		add(pet, Vector3.new(0.5, 0.9, 0.5), at(side * 1.75, 2.3, 0), IRON).Flap = side * 0.2
	end
	local belly = PetFace.ball(Vector3.new(0, 1.3, 0), Vector3.new(2.6, 2.4, 2.6))
	PetFace.addEyes(pet, belly, {
		Kind = "Round",
		Y = 1.62,
		Spread = 0.42,
		Size = 0.66,
		Iris = rgb(140, 98, 236),
		Droop = 0.2,
		Tilt = 0.2,
		Lid = rgb(62, 66, 92),
		Brow = { Color = rgb(168, 130, 250), Angle = 0.32, Raise = -0.02, Thickness = 0.24 },
	})
	PetFace.addMouth(
		pet,
		belly,
		{ Kind = "Gritted", Y = 1.12, Width = 0.9, Curve = 0.16, Drop = 0.42, Thickness = 0.08 }
	)
end

local function buildSparky(pet: Pet)
	const STEEL = Color3.fromRGB(190, 200, 220)
	pet.IsRigid = true
	pet.Hover = 1.2
	pet.Bounce = 0.5
	addColumn(pet, 1.4, 1.5, at(0, 2.2, 0), WHITE)
	for rib = 0, 1 do
		addColumn(pet, 1.6, 0.16, at(0, 1.6 + rib * 1.3, 0), STEEL)
	end
	addColumn(pet, 1.6, 0.6, at(0, 1.2, 0), STEEL)
	addColumn(pet, 1, 0.8, at(0, 0.6, 0), STEEL)
	addColumn(pet, 0.5, 0.5, at(0, 3.2, 0), STEEL)
	for index = 0, 4 do
		local turn = CFrame.Angles(0, index / 5 * math.pi * 2, 0)
		local spark = add(
			pet,
			Vector3.new(0.14, 0.7, 0.14),
			turn * at(0.55, 0, 0) * CFrame.Angles(0, 0, 0.6),
			Color3.fromRGB(255, 226, 110)
		)
		spark.Part.Material = Enum.Material.Neon
	end
	-- Permanently one spark past awake.
	local shell = PetFace.drum(Vector3.new(0, 2.2, 0), 1.4)
	PetFace.addEyes(pet, shell, {
		Kind = "Round",
		Y = 2.42,
		Spread = 0.32,
		Size = 0.6,
		Height = 1.1,
		Iris = rgb(255, 186, 30),
		Pupil = 0.44,
		Lid = rgb(176, 190, 214),
		Brow = { Color = rgb(70, 78, 104), Angle = -0.35, Raise = -0.02, Thickness = 0.14 },
	})
	PetFace.addMouth(
		pet,
		shell,
		{ Kind = "Gritted", Y = 1.98, Width = 0.68, Curve = 0.02, Drop = 0.3, Thickness = 0.07 }
	)
end

local function buildTickTock(pet: Pet)
	const RED = Color3.fromRGB(226, 82, 76)
	pet.IsRigid = true
	pet.Bounce = 0.8
	addWheel(pet, 2.8, 0.9, at(0, 1.8, 0), RED)
	addWheel(pet, 2.4, 1, at(0, 1.8, 0), WHITE)
	for mark = 0, 11 do
		local turn = at(0, 1.8, 0) * CFrame.Angles(0, 0, mark / 12 * math.pi * 2)
		addBlock(pet, Vector3.new(0.1, 0.24, 0.06), turn * at(0, 1.02, -0.51), DARK)
	end
	for _, side in { -1, 1 } do
		add(pet, Vector3.new(1.1, 0.8, 0.9), at(side * 0.8, 3.2, 0), Color3.fromRGB(240, 200, 90)).Flap = side
			* 0.12
		addColumn(pet, 0.3, 0.7, at(side * 0.8, 0.4, 0) * CFrame.Angles(0, 0, side * 0.4), DARK)
	end
	local dial = PetFace.wall(Vector3.new(0, 1.8, 0), -0.51)
	PetFace.addEyes(pet, dial, {
		Kind = "Round",
		Y = 2.02,
		Spread = 0.36,
		Size = 0.56,
		Height = 1.15,
		Iris = rgb(52, 150, 150),
		Lid = rgb(214, 206, 196),
		Brow = { Color = DARK, Angle = -0.15, Raise = 0.02, Thickness = 0.16 },
		Cheeks = rgb(250, 150, 140),
	})
	PetFace.addMouth(
		pet,
		dial,
		{ Kind = "Open", Y = 1.5, Width = 0.62, HasTeeth = true, HasTongue = true }
	)
end

local function buildChamp(pet: Pet)
	const GOLD = Color3.fromRGB(255, 190, 60)
	const SHINE = Color3.fromRGB(255, 226, 140)
	pet.IsRigid = true
	pet.Bounce = 0.6
	addBlock(pet, Vector3.new(1.9, 0.6, 1.5), at(0, 0.3, 0), Color3.fromRGB(104, 66, 48))
	addBlock(pet, Vector3.new(1, 0.3, 0.1), at(0, 0.32, -0.76), SHINE)
	addColumn(pet, 0.5, 0.7, at(0, 0.9, 0), GOLD)
	add(pet, Vector3.new(2.2, 2.4, 2.2), at(0, 2.2, 0), GOLD)
	addColumn(pet, 2.4, 0.35, at(0, 3.1, 0), SHINE)
	for _, side in { -1, 1 } do
		local handle: { Vector3 } = {}
		for step = 0, 8 do
			local angle = math.rad(step / 8 * 200 - 100)
			table.insert(
				handle,
				Vector3.new(side * (1.05 + math.cos(angle) * 0.62), 2.3 + math.sin(angle) * 0.7, 0)
			)
		end
		PetPieces.addStroke(pet, handle, 0.26, SHINE)
	end
	for point = -1, 1 do
		add(pet, Vector3.new(0.4, 0.9, 0.4), at(point * 0.65, 3.6, 0), CHERRY)
	end
	local cup = PetFace.ball(Vector3.new(0, 2.2, 0), Vector3.new(2.2, 2.4, 2.2))
	PetFace.addEyes(pet, cup, {
		Kind = "Round",
		Y = 2.36,
		Spread = 0.4,
		Size = 0.64,
		Iris = rgb(64, 126, 200),
		HasWink = true,
		Lid = rgb(226, 156, 40),
		Brow = { Color = rgb(150, 92, 24), Angle = 0.18, Raise = 0.02, Thickness = 0.2 },
	})
	PetFace.addMouth(pet, cup, {
		Kind = "Open",
		Y = 1.95,
		Width = 0.9,
		Skew = 0.05,
		HasTeeth = true,
		HasTongue = true,
	})
end

local function buildDisco(pet: Pet)
	pet.IsRigid = true
	pet.Hover = 1.8
	pet.Bounce = 0.5
	add(pet, Vector3.one * 2.5, at(0, 1.6, 0), Color3.fromRGB(150, 156, 190))
	for row = -2, 2 do
		local tilt = row * 0.52
		local count = 12 - math.abs(row) * 3
		for tile = 0, count - 1 do
			local turn = CFrame.Angles(0, tile / count * math.pi * 2, 0) * CFrame.Angles(tilt, 0, 0)
			addBlock(
				pet,
				Vector3.new(0.46, 0.46, 0.1),
				at(0, 1.6, 0) * turn * at(0, 0, -1.25),
				Color3.fromHSV((tile / count + row * 0.13) % 1, 0.42, 1)
			).Part.Reflectance =
				0.25
		end
	end
	addColumn(pet, 0.5, 0.4, at(0, 2.95, 0), Color3.fromRGB(255, 190, 60))
	-- Star-shaped shades are a must on a dance floor.
	local mirrors = PetFace.ball(Vector3.new(0, 1.6, 0), Vector3.new(2.64, 2.64, 2.64))
	PetFace.addStarShades(pet, mirrors, 1.95, 0.5, 1.05, rgb(255, 92, 162), rgb(72, 34, 92))
	PetFace.addMouth(pet, mirrors, { Kind = "Open", Y = 1.32, Width = 0.86, HasTeeth = true })
end

local function buildNova(pet: Pet)
	const CYAN = Color3.fromRGB(90, 236, 255)
	const DEEP = Color3.fromRGB(58, 70, 170)
	pet.Hover = 2
	pet.Bounce = 0.6
	for ring = 0, 4 do
		addColumn(pet, 0.4 + ring * 0.3, 0.36, at(0, 0.2 + ring * 0.35, 0), DEEP)
	end
	for tier = 0, 3 do
		local swirl = add(
			pet,
			Vector3.new(2.5 - tier * 0.55, 0.95, 2.5 - tier * 0.55),
			at(math.sin(tier * 2) * 0.12, 2.2 + tier * 0.62, 0),
			if tier % 2 == 0 then CYAN else Color3.fromRGB(150, 130, 255)
		)
		swirl.Part.Material = Enum.Material.Neon
		swirl.Part.Transparency = 0.12
	end
	for star = 0, 7 do
		local angle = star / 8 * math.pi * 2
		local dot = add(
			pet,
			Vector3.one * (0.22 + star % 3 * 0.1),
			at(math.cos(angle) * 2, 2.4 + math.sin(angle) * 0.6, math.sin(angle) * 2),
			if star % 2 == 0 then WHITE else CYAN
		)
		dot.Part.Material = Enum.Material.Neon
	end
	local cream = PetFace.both(
		PetFace.ball(Vector3.new(0, 2.2, 0), Vector3.new(2.5, 0.95, 2.5)),
		PetFace.ball(Vector3.new(0, 2.6, 0), Vector3.new(2.3, 1.7, 2.3))
	)
	PetFace.addEyes(pet, cream, {
		Kind = "Round",
		Y = 2.62,
		Spread = 0.42,
		Size = 0.7,
		Iris = rgb(150, 78, 236),
		Pupil = 0.74,
		Lashes = 2,
		Lid = rgb(110, 96, 214),
	})
	PetFace.addMouth(pet, cream, { Kind = "Open", Y = 2.2, Width = 0.44, HasTongue = true })
end

const BUILDERS: { [string]: ((pet: Pet) -> ())? } = {
	Sprinkles = buildSprinkles,
	Boingo = buildBoingo,
	Zoomer = buildZoomer,
	BooBubble = buildBooBubble,
	Toasty = buildToasty,
	Scoopy = buildScoopy,
	Oatie = buildOatie,
	Smudge = buildSmudge,
	Stubby = buildStubby,
	Sudsy = buildSudsy,
	Gulp = buildGulp,
	Dumbelle = buildDumbelle,
	Treads = buildTreads,
	Globey = buildGlobey,
	Kettle = buildKettle,
	Sparky = buildSparky,
	TickTock = buildTickTock,
	Champ = buildChamp,
	Disco = buildDisco,
	Nova = buildNova,
}

const LIMBS: { [string]: ("Arm" | "Leg" | "Wing")? } = {
	ArmL = "Arm",
	ArmR = "Arm",
	LegL = "Leg",
	LegR = "Leg",
	WingL = "Wing",
	WingR = "Wing",
}

-- A pet modeled in Blender: a Model of MeshParts, each with where it goes
-- ("Offset") and where it turns ("Pivot") as attributes. tools/pets makes them.
local function buildFromTemplate(petId: string): Pet?
	local templates = ReplicatedStorage:FindFirstChild("PetModels")
	local template = templates and templates:FindFirstChild(petId)
	if not template or not template:IsA("Model") then
		return nil
	end
	local model = template:Clone()
	local isRigid = template:GetAttribute("IsRigid") == true
	local pet: Pet = {
		Model = model,
		Pieces = {},
		Hover = (template:GetAttribute("Hover") :: any) or 0,
		Bounce = (template:GetAttribute("Bounce") :: any) or 0,
		IsRigid = isRigid,
	}
	for _, part in model:GetChildren() do
		if not part:IsA("BasePart") then
			continue
		end
		local isLid = part.Name == "Lids"
		part.Transparency = if isLid then 1 else 0
		local kind = LIMBS[part.Name]
		local pivot = (part:GetAttribute("Pivot") :: any) or Vector3.zero
		table.insert(pet.Pieces, {
			Part = part,
			Offset = (part:GetAttribute("Offset") :: any) or CFrame.identity,
			Flap = 0,
			IsClosedLid = isLid,
			IsOpenEye = part.Name == "Eyes",
			SoftSize = if isRigid then nil else part.Size,
			Limb = if kind
				then { Kind = kind, Side = math.sign(pivot.X), Pivot = pivot } :: any
				else nil,
		})
	end
	return pet
end

--[[
	Builds a pet around its feet, facing -Z, or returns nil for an unknown one. A
	pet without a modeled version is put together from simple shapes.
]]
function Module.build(petId: string): Pet?
	local modeled = buildFromTemplate(petId)
	if modeled then
		return modeled
	end
	local builder = BUILDERS[petId]
	if not builder then
		return nil
	end
	local model = Instance.new("Model")
	model.Name = petId
	local pet: Pet = { Model = model, Pieces = {}, Hover = 0, Bounce = 0 }
	builder(pet)
	return pet
end

return Module
