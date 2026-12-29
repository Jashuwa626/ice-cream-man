--!strict

const RunService = game:GetService("RunService")

const BrushStrokes = require("./BrushStrokes")
const Shapes = require("@game/ServerScriptService/Modules/Utilities/Shapes")

-- What one swing paints in the air around whoever makes it.
type Swing = {
	At: number, -- seconds into the clip
	Kind: "Ring" | "Fan",
	IsLeft: boolean, -- which blade's color it has
	Frame: CFrame,
	From: number, -- degrees from the front, clockwise seen from above
	To: number,
	Reach: number,
	Seconds: number, -- from its start to its end
}

type Painted = {
	Holder: Part,
	Root: BasePart,
	Pieces: { BrushStrokes.Piece },
	StartedAt: number,
	Seconds: number,
}

const HOLD_SECONDS = 0.1
const FADE_SECONDS = 0.26
-- Loose hairs of the brush beside the thick stroke: how far out, where they start and
-- end along it, and how thick.
const HAIRS = {
	{ Out = 0.86, From = 0.3, To = 0.94, Width = 0.2 },
	{ Out = 0.93, From = 0.1, To = 1.03, Width = 0.34 },
	{ Out = 1.07, From = 0.22, To = 1.05, Width = 0.3 },
	{ Out = 1.13, From = 0.45, To = 0.97, Width = 0.16 },
}
const PETAL_STEP = 28

local Module = {}

local painted: { Painted } = {}
local connection: RBXScriptConnection? = nil

local function lean(roll: number, pitch: number, y: number?): CFrame
	return CFrame.new(0, y or 0.2, 0) * CFrame.Angles(math.rad(pitch), 0, math.rad(roll))
end

local function ring(at: number, isLeft: boolean, frame: CFrame, from: number, to: number): Swing
	return {
		At = at,
		Kind = "Ring",
		IsLeft = isLeft,
		Frame = frame,
		From = from,
		To = to,
		Reach = 6.4,
		Seconds = 0.15,
	}
end

local function fan(at: number, isLeft: boolean, frame: CFrame, from: number, to: number): Swing
	return {
		At = at,
		Kind = "Fan",
		IsLeft = isLeft,
		Frame = frame,
		From = from,
		To = to,
		Reach = 8.5,
		Seconds = 0.2,
	}
end

local function getStorm(): { Swing }
	local swings: { Swing } = {}
	for index = 0, 5 do
		local frame = lean(math.sin(index * 2) * 26, math.cos(index * 2) * 18, 2.4)
		table.insert(swings, ring(0.36 + index * 0.1, index % 2 == 1, frame, 170, -170))
	end
	return swings
end

local function getCyclone(): { Swing }
	local swings: { Swing } = {}
	for turn = 0, 2 do
		local frame = lean(math.sin(turn * 2) * 10, 8, 1.6)
		table.insert(swings, fan(0.22 + turn * 0.3, false, frame, 90, -90))
		table.insert(swings, fan(0.22 + turn * 0.3, true, frame, 270, 90))
	end
	return swings
end

const SWINGS: { [string]: { Swing }? } = {
	KatanaRight = { ring(0.04, false, lean(28, 6), 160, -150) },
	KatanaLeft = { ring(0.04, true, lean(22, -12), -160, 150) },
	KatanaRise = { ring(0.05, false, lean(84, 0, 1), -125, 160) },
	KatanaCross = {
		ring(0.25, false, lean(48, 8), 165, -120),
		ring(0.25, true, lean(-48, 8), -165, 120),
	},
	KatanaStorm = getStorm(),
	ChainThrowRight = { fan(0.04, false, lean(24, 10), 120, -30) },
	ChainThrowLeft = { fan(0.04, true, lean(-24, 10), -120, 30) },
	ChainCrush = {
		fan(0.1, false, lean(0, 6, 2.6), 180, -20),
		fan(0.1, true, lean(0, 6, 2.6), 0, -200),
		fan(0.46, false, CFrame.new(1.4, 1, 0) * lean(90, 0), 130, -10),
		fan(0.46, true, CFrame.new(-1.4, 1, 0) * lean(90, 0), 130, -10),
	},
	ChainCyclone = getCyclone(),
}

local function paintRing(holder: BasePart, swing: Swing, color: Color3): { BrushStrokes.Piece }
	local size = Vector2.new(swing.Reach, swing.Reach * 0.86)
	local span = swing.To - swing.From
	local pieces = BrushStrokes.stroke(holder, swing.Frame, {
		Radius = size,
		From = swing.From,
		To = swing.To,
		Width = 1.5,
		Peak = 0.78,
		Color = color,
		Transparency = 0.05,
		Pieces = 9,
	})
	for index, hair in HAIRS do
		local strand = BrushStrokes.stroke(holder, swing.Frame, {
			Radius = size * hair.Out,
			From = swing.From + span * hair.From,
			To = swing.From + span * hair.To,
			Width = hair.Width,
			Peak = 0.6,
			Color = color:Lerp(Color3.new(), 0.08 * (index % 3)),
			Transparency = 0.1,
			Pieces = 5,
		})
		for _, piece in strand do
			piece.At = hair.From + (hair.To - hair.From) * piece.At
			table.insert(pieces, piece)
		end
	end
	return pieces
end

local function paintFan(holder: BasePart, swing: Swing, color: Color3): { BrushStrokes.Piece }
	local pieces: { BrushStrokes.Piece } = {}
	local span = swing.To - swing.From
	local count = math.round(math.abs(span) / PETAL_STEP)
	for index = 0, count do
		local share = index / count
		local petal = BrushStrokes.petal(holder, swing.Frame, {
			Angle = swing.From + span * share,
			Length = swing.Reach * (0.72 + 0.28 * share),
			Bulge = 1.7 * math.sign(span),
			Color = color,
			Transparency = 0.5 - 0.45 * share,
			IsLeading = index == count,
		})
		for _, piece in petal do
			piece.At = share
			table.insert(pieces, piece)
		end
	end
	return pieces
end

local function update()
	local now = os.clock()
	for index = #painted, 1, -1 do
		local current = painted[index]
		local seconds = now - current.StartedAt
		local isOver = seconds > current.Seconds + HOLD_SECONDS + FADE_SECONDS
		if isOver or not current.Root:IsDescendantOf(workspace) then
			current.Holder:Destroy()
			table.remove(painted, index)
			continue
		end
		current.Holder.CFrame = current.Root.CFrame
		for _, piece in current.Pieces do
			local age = seconds - piece.At * current.Seconds
			local gone = math.clamp((age - HOLD_SECONDS) / FADE_SECONDS, 0, 1)
			local beam = piece.Beam
			beam.Enabled = age >= 0 and gone < 1
			if beam.Enabled and gone > 0 then
				local clear = piece.Transparency + (1 - piece.Transparency) * gone
				beam.Transparency = NumberSequence.new(clear)
				-- The paint dries into thin lines.
				beam.Width0 = piece.Width0 * (1 - gone * 0.6)
				beam.Width1 = piece.Width1 * (1 - gone * 0.6)
			end
		end
	end
	if #painted == 0 and connection then
		connection:Disconnect()
		connection = nil
	end
end

local function paint(root: BasePart, swing: Swing, color: Color3)
	local holder = Shapes.block("Swing", Vector3.one * 0.2, root.CFrame, color, {
		Transparency = 1,
	})
	holder.Anchored = true
	local isRing = swing.Kind == "Ring"
	local pieces: { BrushStrokes.Piece } = if isRing
		then paintRing(holder, swing, color)
		else paintFan(holder, swing, color)
	for _, piece in pieces do
		piece.Beam.Enabled = false
	end
	holder.Parent = workspace
	table.insert(painted, {
		Holder = holder,
		Root = root,
		Pieces = pieces,
		StartedAt = os.clock(),
		Seconds = swing.Seconds,
	})
	connection = connection or RunService.PreRender:Connect(update)
end

--[[
	Paints every swing of a clip in the air, each as its blade gets there. isCurrent tells
	whether the clip still plays.
]]
function Module.play(
	root: BasePart,
	clipName: string,
	colors: { Right: Color3, Left: Color3 },
	isCurrent: () -> boolean
)
	const swings: { Swing } = SWINGS[clipName] or {}
	for _, swing in swings do
		task.delay(swing.At, function()
			if isCurrent() and root:IsDescendantOf(workspace) then
				paint(root, swing, if swing.IsLeft then colors.Left else colors.Right)
			end
		end)
	end
end

return Module
