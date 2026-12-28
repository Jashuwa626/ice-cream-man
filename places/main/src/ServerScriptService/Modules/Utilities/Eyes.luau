--!strict

export type EyeLook = {
	Kind: "Open" | "Bead" | "Happy",
	Width: number?, -- share of the eye's size
	Height: number?,
	Iris: Color3?,
	Pupil: number?, -- share of the eye's width, iris included
	Droop: number?, -- share of the eye its lid covers
	Tilt: number?, -- radians the lid leans: up for grumpy, below 0 for sad
	Lid: Color3?,
	HasLashes: boolean?,
}

export type EyePiece = {
	Size: Vector3,
	Offset: CFrame,
	Color: Color3,
}

const WHITE = Color3.fromRGB(255, 252, 246)
const DARK = Color3.fromRGB(44, 34, 52)
const DEFAULT_PUPIL = 0.5

local Module = {}

local function addLashes(add: (Vector3, CFrame, Color3) -> (), side: number, tall: number)
	for lash = 0, 2 do
		local angle = math.rad(28 + lash * 26)
		local offset = CFrame.new(
			side * math.cos(angle) * 0.56,
			math.sin(angle) * 0.56 * tall,
			-0.12
		) * CFrame.Angles(0, 0, side * (angle - math.pi / 2))
		add(Vector3.new(0.1, 0.3, 0.12), offset, DARK)
	end
end

--[[
	Returns the rounded pieces of one eye, centered on it and looking along -Z.
	Side is -1 for the left eye and 1 for the right one, so both look inward.
]]
function Module.getPieces(look: EyeLook, size: number, side: number): { EyePiece }
	local pieces: { EyePiece } = {}
	local wide = look.Width or 1
	local tall = look.Height or 1
	local function add(pieceSize: Vector3, offset: CFrame, color: Color3)
		table.insert(pieces, {
			Size = pieceSize * size,
			Offset = offset.Rotation + offset.Position * size,
			Color = color,
		})
	end

	if look.Kind == "Happy" then
		for bend = -1, 1 do
			add(
				Vector3.new(0.5, 0.24, 0.3) * wide,
				CFrame.new(bend * 0.3 * wide, 0.1 - math.abs(bend) * 0.14, 0)
					* CFrame.Angles(0, 0, bend * -0.7),
				DARK
			)
		end
		return pieces
	elseif look.Kind == "Bead" then
		add(Vector3.new(wide, tall, 0.6), CFrame.identity, DARK)
		add(Vector3.new(0.3, 0.3, 0.2), CFrame.new(side * -0.12 * wide, tall * 0.22, -0.24), WHITE)
		if look.HasLashes then
			addLashes(add, side, tall)
		end
		return pieces
	end

	add(Vector3.new(wide, tall, 0.7), CFrame.identity, WHITE)
	local share = look.Pupil or DEFAULT_PUPIL
	local x = side * -0.1 * wide
	if look.Iris then
		add(Vector3.new(share, share * 1.1, 0.3), CFrame.new(x, -0.03, -0.29), look.Iris)
		add(Vector3.new(share * 0.58, share * 0.64, 0.2), CFrame.new(x, -0.03, -0.39), DARK)
	else
		add(Vector3.new(share, share * 1.1, 0.3), CFrame.new(x, -0.03, -0.31), DARK)
	end
	add(
		Vector3.new(0.3, 0.3, 0.2) * share,
		CFrame.new(x + share * 0.16, share * 0.22, -0.47),
		WHITE
	)
	if look.Droop then
		add(
			Vector3.new(wide * 1.14, tall * look.Droop * 1.4, 1.2),
			CFrame.new(0, tall * (0.52 - look.Droop * 0.42), 0)
				* CFrame.Angles(0, 0, side * (look.Tilt or 0)),
			look.Lid or DARK
		)
	end
	if look.HasLashes then
		addLashes(add, side, tall)
	end
	return pieces
end

return Module
