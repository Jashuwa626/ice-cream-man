--!strict

const PetPieces = require("./PetPieces")

type Pet = PetPieces.Pet

-- The front of a body that a face is drawn on.
export type Canvas = {
	Depth: (x: number, y: number) -> number, -- Z of the surface
	Middle: Vector3,
}

export type Brow = {
	Color: Color3,
	Angle: number?, -- above 0 is fierce, below 0 is worried
	Raise: number?, -- share of the eye's size
	Thickness: number?,
	Cocked: number?, -- how much higher the right one sits
}

export type EyesLook = {
	Kind: "Round" | "Bead" | "Happy",
	Y: number,
	Spread: number, -- studs from the middle
	Size: number,
	Width: number?, -- share of the size
	Height: number?,
	Iris: Color3?,
	Pupil: number?, -- share of the size, iris included
	Lid: Color3, -- what a blink shows
	Droop: number?, -- share of the eye the lid covers
	Tilt: number?, -- radians the lid leans: up for fierce, below 0 for sad
	Gaze: Vector2?, -- where both eyes look, as shares of the size
	Lashes: number?,
	Brow: Brow?,
	HasWink: boolean?,
	Cheeks: Color3?,
}

export type MouthLook = {
	Kind: "Line" | "Open" | "Gritted" | "Oh",
	Y: number,
	Width: number,
	X: number?,
	Curve: number?, -- how far the corners turn up, as a share of the width
	Skew: number?, -- lifts one corner for a smirk
	Drop: number?, -- how far an open mouth hangs, as a share of the width
	Thickness: number?,
	HasTeeth: boolean?,
	HasTongue: boolean?,
}

const WHITE = Color3.fromRGB(255, 252, 246)
const DARK = Color3.fromRGB(44, 34, 52)
const MOUTH = Color3.fromRGB(92, 26, 48)
const TONGUE = Color3.fromRGB(246, 112, 134)
const DEFAULT_PUPIL = 0.56
const LINE_STEPS = 7
const LINE_THICKNESS = 0.1
const LIFT = 0.03 -- studs between a layer of the mouth and the one under it

local Module = {}

--[[
	A canvas over the front of a rounded body.
]]
function Module.ball(middle: Vector3, size: Vector3): Canvas
	return {
		Middle = middle,
		Depth = function(x, y)
			local across = (x - middle.X) / (size.X / 2)
			local up = (y - middle.Y) / (size.Y / 2)
			return middle.Z - size.Z / 2 * math.sqrt(math.max(0, 1 - across ^ 2 - up ^ 2))
		end,
	}
end

--[[
	A canvas over the front of an upright cylinder.
]]
function Module.drum(middle: Vector3, diameter: number): Canvas
	return {
		Middle = middle,
		Depth = function(x)
			return middle.Z - math.sqrt(math.max(0, (diameter / 2) ^ 2 - (x - middle.X) ^ 2))
		end,
	}
end

--[[
	A flat canvas at a Z.
]]
function Module.wall(middle: Vector3, z: number): Canvas
	return {
		Middle = middle,
		Depth = function()
			return z
		end,
	}
end

--[[
	A canvas over whichever of two bodies is in front, moving with the first.
]]
function Module.both(first: Canvas, second: Canvas): Canvas
	return {
		Middle = first.Middle,
		Depth = function(x, y)
			return math.min(first.Depth(x, y), second.Depth(x, y))
		end,
	}
end

local function getSpot(canvas: Canvas, x: number, y: number, lift: number): Vector3
	return Vector3.new(x, y, canvas.Depth(x, y) - lift)
end

-- Looks out of the canvas, turned part of the way toward its curve.
local function getFrame(canvas: Canvas, x: number, y: number): CFrame
	const STEP = 0.05
	local slopeX = (canvas.Depth(x + STEP, y) - canvas.Depth(x - STEP, y)) / (STEP * 2)
	local slopeY = (canvas.Depth(x, y + STEP) - canvas.Depth(x, y - STEP)) / (STEP * 2)
	local normal = Vector3.new(slopeX, slopeY, -1).Unit
	return CFrame.lookAlong(getSpot(canvas, x, y, 0), (normal - Vector3.zAxis).Unit)
end

-- Makes everything drawn since a piece count move along with the canvas.
local function attach(pet: Pet, from: number, canvas: Canvas)
	for index = from + 1, #pet.Pieces do
		pet.Pieces[index].Rides = canvas.Middle
	end
end

local function addArc(pet: Pet, frame: CFrame, width: number, height: number, thickness: number)
	local points: { Vector3 } = {}
	for step = -3, 3 do
		local share = step / 3
		table.insert(
			points,
			frame * Vector3.new(share * width / 2, height * (0.5 - share ^ 2), -0.03)
		)
	end
	PetPieces.addStroke(pet, points, thickness, DARK)
end

local function addEye(pet: Pet, frame: CFrame, look: EyesLook, side: number)
	local size = look.Size
	local wide = look.Width or 1
	local tall = look.Height or 1
	if look.Kind == "Happy" or (look.HasWink and side == 1) then
		addArc(pet, frame, size * wide * 0.95, size * 0.42, size * 0.17)
		return
	end
	local function add(width: number, height: number, depth: number, offset: CFrame, color: Color3)
		return PetPieces.addPuff(
			pet,
			Vector3.new(width, height, depth) * size,
			frame * (offset.Rotation + offset.Position * size),
			color
		)
	end

	local gaze = look.Gaze or Vector2.zero
	local x = gaze.X - side * 0.05 * wide
	local front = 0.3
	local open = tall
	local y = gaze.Y
	if look.Kind == "Bead" then
		add(wide, tall, 0.6, CFrame.identity, DARK)
		add(wide * 0.36, wide * 0.36, 0.14, CFrame.new(-0.14 * wide, tall * 0.2, -0.26), WHITE)
		add(wide * 0.17, wide * 0.17, 0.12, CFrame.new(0.16 * wide, tall * -0.2, -0.26), WHITE)
	else
		local droop = look.Droop or 0
		if droop > 0 then
			-- The eyeball is all lid, and the white is an opening that stands out of it.
			-- A lid laid over the white would hover like a cap.
			add(wide * 1.12, tall * 1.12, 0.46, CFrame.identity, look.Lid)
			open = tall * (1 - droop)
			y += tall * droop * -0.46
			front = 0.36
			add(
				wide,
				open,
				0.5,
				CFrame.new(0, tall * droop * -0.46, -0.11)
					* CFrame.Angles(0, 0, side * (look.Tilt or 0)),
				WHITE
			)
		else
			add(wide, tall, 0.6, CFrame.identity, WHITE)
		end
		local share = look.Pupil or DEFAULT_PUPIL
		local height = math.min(share * 1.08, open * 0.88)
		local inner = if look.Iris then 0.6 else 1
		if look.Iris then
			add(share, height, 0.24, CFrame.new(x, y, 0.06 - front), look.Iris)
		end
		add(share * inner, height * inner, 0.16, CFrame.new(x, y, -0.02 - front), DARK)
		local glint = share * 0.34
		add(glint, glint, 0.1, CFrame.new(x - share * 0.17, y + height * 0.2, -0.07 - front), WHITE)
		add(
			glint * 0.5,
			glint * 0.5,
			0.1,
			CFrame.new(x + share * 0.17, y - height * 0.2, -0.06 - front),
			WHITE
		)
	end

	for lash = 1, look.Lashes or 0 do
		local angle = math.rad(8 + lash * 24)
		local rim = Vector3.new(side * math.cos(angle) * wide, math.sin(angle) * tall, 0) * 0.5
		local tip = Vector3.new(side * math.cos(angle), math.sin(angle) + 0.25, 0) * 0.24
		PetPieces.addStroke(
			pet,
			{ frame * (rim * size), frame * ((rim + tip) * size) },
			size * 0.08,
			DARK
		)
	end

	-- Waits behind the eye until a blink brings it forward.
	local lid = add(wide * 1.06, tall * 1.06, 0.6, CFrame.new(0, 0, 0.32), look.Lid)
	local crease = add(wide * 0.8, 0.07, 0.1, CFrame.new(0, -0.14 * tall, 0.03), DARK)
	local shift = frame:VectorToWorldSpace(-Vector3.zAxis * size * 0.62)
	lid.Blink = shift
	crease.Blink = shift
end

local function addBrow(pet: Pet, canvas: Canvas, look: EyesLook, brow: Brow, side: number)
	local size = look.Size
	local tall = look.Height or 1
	-- Short enough that the two brows never meet over the nose.
	local length = math.min(size * (look.Width or 1) * 1.05, look.Spread * 1.6)
	local base = look.Y + size * (tall * 0.5 + 0.16 + (brow.Raise or 0))
	if side == 1 then
		base += size * (brow.Cocked or 0)
	end
	local points: { Vector3 } = {}
	for step = -2, 2 do
		local share = step / 2
		local x = side * (look.Spread + share * length / 2)
		local y = base + (brow.Angle or 0) * share * length / 2 + (1 - share ^ 2) * size * 0.1
		-- Out past the bulge of the eye, which would swallow a low brow.
		table.insert(points, getSpot(canvas, x, y, size * 0.12))
	end
	PetPieces.addStroke(pet, points, size * (brow.Thickness or 0.16), brow.Color)
end

--[[
	Adds a pair of eyes, with whatever brows and cheeks go with them.
]]
function Module.addEyes(pet: Pet, canvas: Canvas, look: EyesLook)
	local from = #pet.Pieces
	for _, side in { -1, 1 } do
		addEye(pet, getFrame(canvas, side * look.Spread, look.Y), look, side)
		if look.Brow then
			addBrow(pet, canvas, look, look.Brow, side)
		end
		if look.Cheeks then
			local size = look.Size
			local frame = getFrame(canvas, side * (look.Spread + size * 0.42), look.Y - size * 0.72)
			PetPieces.addPuff(
				pet,
				Vector3.new(size * 0.5, size * 0.3, size * 0.16),
				frame,
				look.Cheeks
			)
		end
	end
	attach(pet, from, canvas)
end

-- Fills the shape between two curves that run across the mouth.
local function fill(
	pet: Pet,
	canvas: Canvas,
	from: number,
	to: number,
	getEdges: (share: number) -> (number, number, number),
	lift: number,
	color: Color3
)
	const COLUMNS = 6
	local function getEnds(column: number): (Vector3, Vector3)
		local x, top, bottom = getEdges(from + (to - from) * column / COLUMNS)
		return getSpot(canvas, x, top, lift), getSpot(canvas, x, bottom, lift)
	end
	local top, bottom = getEnds(0)
	for column = 1, COLUMNS do
		local nextTop, nextBottom = getEnds(column)
		PetPieces.addTriangle(pet, top, bottom, nextTop, color)
		PetPieces.addTriangle(pet, bottom, nextBottom, nextTop, color)
		top, bottom = nextTop, nextBottom
	end
end

--[[
	Adds a mouth.
]]
function Module.addMouth(pet: Pet, canvas: Canvas, look: MouthLook)
	local from = #pet.Pieces
	local width = look.Width
	local middle = look.X or 0
	local thickness = look.Thickness or LINE_THICKNESS
	local curve = look.Curve or 0.2
	local skew = look.Skew or 0
	local drop = look.Drop or 0.5

	-- Shares run from -1 at one corner of the mouth to 1 at the other.
	local function getTop(share: number): number
		return look.Y + (curve * share ^ 2 + skew * share) * width
	end
	local function getBottom(share: number): number
		return getTop(share) - drop * width * math.sqrt(math.max(0, 1 - share ^ 2))
	end
	local function getX(share: number): number
		return middle + share * width / 2
	end
	local function addLine(getY: (share: number) -> number, size: number)
		local points: { Vector3 } = {}
		for step = 0, LINE_STEPS do
			local share = step / LINE_STEPS * 2 - 1
			table.insert(points, getSpot(canvas, getX(share), getY(share), 0.02))
		end
		PetPieces.addStroke(pet, points, size, DARK)
	end

	if look.Kind == "Oh" then
		local frame = getFrame(canvas, middle, look.Y)
		PetPieces.addPuff(pet, Vector3.new(width, width * 1.25, 0.16), frame, MOUTH)
		PetPieces.addPuff(
			pet,
			Vector3.new(width * 0.62, width * 0.4, 0.12),
			frame * CFrame.new(0, width * -0.32, -0.05),
			TONGUE
		)
	elseif look.Kind == "Line" then
		if look.HasTongue then
			local share = 0.3
			local x, y = getX(share), getTop(share)
			PetPieces.addPuff(
				pet,
				Vector3.new(width * 0.26, width * 0.36, 0.14),
				CFrame.new(getSpot(canvas, x, y - width * 0.14, 0.02)),
				TONGUE
			)
		end
		addLine(getTop, thickness)
	else
		local isGritted = look.Kind == "Gritted"
		fill(pet, canvas, -1, 1, function(share)
			return getX(share), getTop(share), getBottom(share)
		end, LIFT, if isGritted then WHITE else MOUTH)
		if isGritted then
			for _, share in { -0.5, 0, 0.5 } do
				PetPieces.addStroke(pet, {
					getSpot(canvas, getX(share), getTop(share), LIFT * 2.4),
					getSpot(canvas, getX(share), getBottom(share), LIFT * 2.4),
				}, thickness * 0.5, DARK)
			end
			addLine(getTop, thickness * 0.8)
			addLine(getBottom, thickness * 0.8)
		end
		if look.HasTeeth then
			fill(pet, canvas, -0.86, 0.86, function(share)
				local reach = drop * width * 0.34 * (1 - (share / 0.9) ^ 4)
				return getX(share), getTop(share), getTop(share) - reach
			end, LIFT * 2, WHITE)
		end
		if look.HasTongue then
			fill(pet, canvas, -0.56, 0.56, function(share)
				local hump = drop * width * 0.36 * (1 - (share / 0.6) ^ 2)
				return getX(share), getBottom(share) + hump, getBottom(share)
			end, LIFT * 1.8, TONGUE)
		end
	end
	attach(pet, from, canvas)
end

--[[
	Adds a ring around one eye, for a monocle.
]]
function Module.addMonocle(
	pet: Pet,
	canvas: Canvas,
	x: number,
	y: number,
	size: number,
	color: Color3
)
	local from = #pet.Pieces
	local frame = getFrame(canvas, x, y)
	local points: { Vector3 } = {}
	for step = 0, 14 do
		local angle = step / 14 * math.pi * 2
		table.insert(
			points,
			frame * Vector3.new(math.cos(angle) * size / 2, math.sin(angle) * size / 2, -0.1)
		)
	end
	PetPieces.addStroke(pet, points, size * 0.09, color)
	attach(pet, from, canvas)
end

--[[
	Adds star-shaped sunglasses.
]]
function Module.addStarShades(
	pet: Pet,
	canvas: Canvas,
	y: number,
	spread: number,
	size: number,
	rim: Color3,
	lens: Color3
)
	local from = #pet.Pieces
	local function addStar(frame: CFrame, radius: number, color: Color3)
		local corners: { Vector3 } = {}
		for corner = 0, 9 do
			local reach = if corner % 2 == 0 then radius else radius * 0.52
			local angle = math.rad(90 + corner * 36)
			table.insert(
				corners,
				frame * Vector3.new(math.cos(angle) * reach, math.sin(angle) * reach, 0)
			)
		end
		for corner, spot in corners do
			PetPieces.addTriangle(pet, frame.Position, spot, corners[corner % 10 + 1], color)
		end
	end
	for _, side in { -1, 1 } do
		local frame = getFrame(canvas, side * spread, y) * CFrame.new(0, 0, -0.1)
		addStar(frame, size / 2, rim)
		addStar(frame * CFrame.new(0, 0, -0.04), size * 0.36, lens)
		PetPieces.addStroke(pet, {
			frame * Vector3.new(-size * 0.12, size * 0.02, -0.06),
			frame * Vector3.new(-size * 0.02, size * 0.13, -0.06),
		}, size * 0.06, WHITE)
	end
	PetPieces.addStroke(pet, {
		getSpot(canvas, -spread * 0.4, y, 0.12),
		getSpot(canvas, spread * 0.4, y, 0.12),
	}, size * 0.1, rim)
	attach(pet, from, canvas)
end

return Module
