--!strict

export type Stroke = {
	Radius: Vector2, -- to the side and to the front
	From: number, -- degrees from the front, clockwise seen from above
	To: number,
	Width: number,
	Peak: number, -- where along it the stroke is widest, from 0 to 1
	Color: Color3,
	Transparency: number,
	Sharpness: number?, -- higher ones narrow sooner on both sides of the peak
	Glow: number?,
	Layer: number?, -- higher ones cover lower ones
	Pieces: number?,
}

export type Petal = {
	Angle: number,
	Length: number,
	Bulge: number,
	Color: Color3,
	Transparency: number,
	IsLeading: boolean,
}

export type Piece = {
	Beam: Beam,
	At: number, -- how far along its stroke, from 0 to 1
	Transparency: number,
	Width0: number,
	Width1: number,
}

const PIECES = 6
const OVERLAP = 0.12
const SHARPNESS = 1.3
const WHITE = Color3.fromRGB(255, 252, 244)

local Module = {}

local function createBeam(
	holder: BasePart,
	from: Attachment,
	to: Attachment,
	color: Color3,
	transparency: number,
	glow: number,
	layer: number
): Beam
	local beam = Instance.new("Beam")
	beam.Attachment0 = from
	beam.Attachment1 = to
	beam.Color = ColorSequence.new(color)
	beam.Transparency = NumberSequence.new(transparency)
	beam.LightEmission = glow
	beam.LightInfluence = 0
	beam.FaceCamera = true
	beam.Segments = 14
	beam.ZOffset = layer * 0.5
	beam.Parent = holder
	return beam
end

local function createEnd(
	holder: BasePart,
	frame: CFrame,
	position: Vector3,
	along: Vector3
): Attachment
	local attachment = Instance.new("Attachment")
	attachment.CFrame = frame * CFrame.fromMatrix(position, along.Unit, Vector3.yAxis)
	attachment.Parent = holder
	return attachment
end

-- Nothing at both ends and 1 at the peak.
local function swell(share: number, peak: number, sharpness: number): number
	local side = if share < peak then share / peak else (1 - share) / (1 - peak)
	return math.sin(math.clamp(side, 0, 1) * math.pi / 2) ^ sharpness
end

type Paint = {
	Width: number,
	Peak: number,
	Sharpness: number,
	Color: Color3,
	Transparency: number,
	Glow: number,
	Layer: number,
}

-- Follows a curve that is given by its spots and its speed, both from 0 to 1, with one
-- beam after another.
local function paint(
	holder: BasePart,
	frame: CFrame,
	count: number,
	at: (share: number) -> (Vector3, Vector3),
	style: Paint
): { Piece }
	local pieces: { Piece } = {}
	for index = 1, count do
		-- Pieces overlap a little, or wedges of sky show where they bend.
		local from = math.max((index - 1 - OVERLAP) / count, 0)
		local to = math.min((index + OVERLAP) / count, 1)
		local start, startSpeed = at(from)
		local finish, finishSpeed = at(to)
		local beam = createBeam(
			holder,
			createEnd(holder, frame, start, startSpeed),
			createEnd(holder, frame, finish, finishSpeed),
			style.Color,
			style.Transparency,
			style.Glow,
			style.Layer
		)
		beam.CurveSize0 = startSpeed.Magnitude * (to - from) / 3
		beam.CurveSize1 = finishSpeed.Magnitude * (to - from) / 3
		beam.Width0 = style.Width * swell(from, style.Peak, style.Sharpness)
		beam.Width1 = style.Width * swell(to, style.Peak, style.Sharpness)
		table.insert(pieces, {
			Beam = beam,
			At = (index - 0.5) / count,
			Transparency = style.Transparency,
			Width0 = beam.Width0,
			Width1 = beam.Width1,
		})
	end
	return pieces
end

--[[
	Paints a smooth part of an ellipse that thins out toward both ends.
]]
function Module.stroke(holder: BasePart, frame: CFrame, stroke: Stroke): { Piece }
	local from = math.rad(stroke.From)
	local span = math.rad(stroke.To) - from
	local side, front = stroke.Radius.X, stroke.Radius.Y
	return paint(holder, frame, stroke.Pieces or PIECES, function(share)
		local angle = from + span * share
		return Vector3.new(math.sin(angle) * side, 0, -math.cos(angle) * front),
			Vector3.new(math.cos(angle) * side, 0, math.sin(angle) * front) * span
	end, {
		Width = stroke.Width,
		Peak = stroke.Peak,
		Sharpness = stroke.Sharpness or SHARPNESS,
		Color = stroke.Color,
		Transparency = stroke.Transparency,
		Glow = stroke.Glow or 0,
		Layer = stroke.Layer or 0,
	})
end

--[[
	Paints a leaf from the middle of the frame outward. The leading one of a fan has a
	thick white edge.
]]
function Module.petal(holder: BasePart, frame: CFrame, petal: Petal): { Piece }
	local turned = frame * CFrame.Angles(0, -math.rad(petal.Angle), 0)
	local pieces: { Piece } = {}
	local function line(bulge: number, width: number, color: Color3, clear: number, layer: number)
		local transparency = 1 - (1 - petal.Transparency) * (1 - clear)
		local painted = paint(holder, turned, 3, function(share)
			local turn = share * math.pi
			return Vector3.new(math.sin(turn) * bulge, 0, -petal.Length * share),
				Vector3.new(math.cos(turn) * bulge * math.pi, 0, -petal.Length)
		end, {
			Width = width,
			Peak = 0.55,
			Sharpness = SHARPNESS,
			Color = color,
			Transparency = transparency,
			Glow = 0.15,
			Layer = layer,
		})
		for _, piece in painted do
			table.insert(pieces, piece)
		end
	end
	local bulge = petal.Bulge
	local size = math.abs(bulge)
	line(bulge * 0.6, size * 1.05, petal.Color, 0.1, 0)
	line(bulge * 0.55, 0.12, WHITE, 0.45, 1)
	line(bulge * 1.1, if petal.IsLeading then size * 0.42 else 0.2, WHITE, 0, 2)
	return pieces
end

return Module
