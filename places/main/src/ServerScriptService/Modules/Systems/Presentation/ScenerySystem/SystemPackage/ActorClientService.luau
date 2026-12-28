--!strict

const RunService = game:GetService("RunService")

const Shapes = require("@game/ServerScriptService/Modules/Utilities/Shapes")

export type ActorPiece = {
	Size: Vector3,
	Offset: CFrame,
	Color: Color3,
	Shape: "Rounded" | "Block" | "Wedge" | nil, -- rounded unless told otherwise
	-- Swings the piece around its top, in radians: legs, wings, tails.
	Swing: number?,
	-- Swings around the body's length, as wings do, and not across it.
	IsWing: boolean?,
	Material: Enum.Material?,
}

-- Returns where the actor is after some seconds, or nil once it is done.
export type Path = (seconds: number) -> CFrame?

type Actor = {
	Parts: { BasePart },
	Pieces: { ActorPiece },
	Path: Path,
	StartedAt: number,
	SwingSpeed: number,
	Parent: Instance,
}

const SEEN_DISTANCE = 900
const CREATORS: { [string]: (string, Vector3, CFrame, Color3) -> BasePart } = {
	Rounded = Shapes.puff,
	Block = Shapes.block,
	Wedge = Shapes.wedge,
}

local Module = {}

local actors: { Actor } = {}

local function remove(index: number)
	for _, part in actors[index].Parts do
		part:Destroy()
	end
	table.remove(actors, index)
end

local function update()
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local parts: { BasePart } = {}
	local cframes: { CFrame } = {}
	for index = #actors, 1, -1 do
		local actor = actors[index]
		local seconds = os.clock() - actor.StartedAt
		local base = if actor.Parent.Parent then actor.Path(seconds) else nil
		if not base then
			remove(index)
			continue
		end
		if (base.Position - camera.CFrame.Position).Magnitude > SEEN_DISTANCE then
			continue
		end
		local swing = math.sin(seconds * actor.SwingSpeed)
		for pieceIndex, piece in actor.Pieces do
			local offset = piece.Offset
			if piece.Swing then
				local angle = piece.Swing * swing
				local turn = if piece.IsWing
					then CFrame.Angles(0, 0, angle)
					else CFrame.Angles(angle, 0, 0)
				local hinge = if piece.IsWing
					then CFrame.new(-math.sign(offset.X) * piece.Size.X / 2, 0, 0)
					else CFrame.new(0, piece.Size.Y / 2, 0)
				offset = offset * hinge * turn * hinge:Inverse()
			end
			table.insert(parts, actor.Parts[pieceIndex])
			table.insert(cframes, base * offset)
		end
	end
	workspace:BulkMoveTo(parts, cframes, Enum.BulkMoveMode.FireCFrameChanged)
end

--[[
	Adds a little creature or toy that follows a path until the path ends or its
	parent is destroyed. It is only for the eye, and nothing can touch it.
]]
function Module:Add(parent: Instance, pieces: { ActorPiece }, swingSpeed: number, path: Path)
	local start = path(0)
	if not start then
		return
	end
	local parts: { BasePart } = {}
	for _, piece in pieces do
		local create = CREATORS[piece.Shape or "Rounded"]
		local part = create("Actor", piece.Size, start * piece.Offset, piece.Color)
		part.Material = piece.Material or part.Material
		part.CastShadow = false
		part.Parent = parent
		table.insert(parts, part)
	end
	table.insert(actors, {
		Parts = parts,
		Pieces = pieces,
		Path = path,
		StartedAt = os.clock(),
		SwingSpeed = swingSpeed,
		Parent = parent,
	})
end

function Module:Init()
	RunService.PreRender:Connect(update)
end

return Module
