--!strict

const Shapes = require("@game/ServerScriptService/Modules/Utilities/Shapes")

-- How a limb of a modeled pet moves: legs step, arms sway against them, and wings
-- beat. Side is -1 on the left and 1 on the right.
export type Limb = { Kind: "Arm" | "Leg" | "Wing", Side: number, Pivot: Vector3 }

export type PetPiece = {
	Part: BasePart,
	Offset: CFrame,
	Flap: number, -- radians a wing swings, signed by side
	-- The middle of the body a face sits on. The face moves with that spot when the
	-- pet squashes, or it would slide off.
	Rides: Vector3?,
	Blink: Vector3?, -- how far an eyelid comes forward to close
	IsClosedLid: boolean?, -- only shows while the eyes are closed
	IsOpenEye: boolean?, -- only shows while they are open
	SoftSize: Vector3?, -- the size of a mesh that squashes along with the pet
	Limb: Limb?,
}

export type Pet = {
	Model: Model,
	Pieces: { PetPiece },
	Hover: number, -- studs off the ground at rest
	Bounce: number,
	IsRigid: boolean?, -- true for hard things, which hop without squashing
}

local Module = {}

local function addPart(pet: Pet, part: BasePart, offset: CFrame): PetPiece
	part.Parent = pet.Model
	local piece: PetPiece = { Part = part, Offset = offset, Flap = 0 }
	table.insert(pet.Pieces, piece)
	return piece
end

function Module.at(x: number, y: number, z: number): CFrame
	return CFrame.new(x, y, z)
end

function Module.addPuff(
	pet: Pet,
	size: Vector3,
	offset: CFrame,
	color: Color3,
	transparency: number?
): PetPiece
	local part =
		Shapes.puff("PetPiece", size, CFrame.identity, color, { Transparency = transparency })
	return addPart(pet, part, offset)
end

function Module.addBlock(pet: Pet, size: Vector3, offset: CFrame, color: Color3): PetPiece
	return addPart(pet, Shapes.block("PetPiece", size, CFrame.identity, color), offset)
end

--[[
	Adds a cylinder standing along Y.
]]
function Module.addColumn(
	pet: Pet,
	diameter: number,
	height: number,
	offset: CFrame,
	color: Color3
): PetPiece
	local part = Shapes.column("PetPiece", diameter, height, CFrame.identity, color)
	return addPart(pet, part, offset * part.CFrame)
end

--[[
	Adds a cylinder with its flat side to the front, like a coin on its edge.
]]
function Module.addWheel(
	pet: Pet,
	diameter: number,
	depth: number,
	offset: CFrame,
	color: Color3
): PetPiece
	return Module.addColumn(pet, diameter, depth, offset * CFrame.Angles(math.rad(90), 0, 0), color)
end

--[[
	Adds a smooth rounded line through a list of points.
]]
function Module.addStroke(pet: Pet, points: { Vector3 }, thickness: number, color: Color3)
	for index, point in points do
		Module.addPuff(pet, Vector3.one * thickness, CFrame.new(point), color)
		local to = points[index + 1]
		if to and (to - point).Magnitude > 0.001 then
			local length = (to - point).Magnitude
			local middle = CFrame.lookAt((point + to) / 2, to)
			Module.addWheel(pet, thickness, length, middle, color)
		end
	end
end

--[[
	Adds a thin flat triangle, out of the two right-angled wedges it splits into.
]]
function Module.addTriangle(pet: Pet, a: Vector3, b: Vector3, c: Vector3, color: Color3)
	local ab, ac, bc = b - a, c - a, c - b
	-- The split has to start at the corner across from the longest side.
	if ab.Magnitude > ac.Magnitude and ab.Magnitude > bc.Magnitude then
		a, c = c, a
	elseif ac.Magnitude > bc.Magnitude then
		a, b = b, a
	end
	ab, ac, bc = b - a, c - a, c - b
	local across = ac:Cross(ab)
	if across.Magnitude < 1e-5 then
		return
	end
	local right = across.Unit
	local up = bc:Cross(right).Unit
	local back = bc.Unit
	local height = math.abs(ab:Dot(up))
	const THICKNESS = 0.04
	addPart(
		pet,
		Shapes.wedge(
			"PetPiece",
			Vector3.new(THICKNESS, height, math.abs(ab:Dot(back))),
			CFrame.identity,
			color
		),
		CFrame.fromMatrix((a + b) / 2, right, up, back)
	)
	addPart(
		pet,
		Shapes.wedge(
			"PetPiece",
			Vector3.new(THICKNESS, height, math.abs(ac:Dot(back))),
			CFrame.identity,
			color
		),
		CFrame.fromMatrix((a + c) / 2, -right, up, -back)
	)
end

return Module
