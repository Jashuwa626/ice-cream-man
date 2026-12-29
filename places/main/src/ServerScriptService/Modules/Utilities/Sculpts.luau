--!strict

const ReplicatedStorage = game:GetService("ReplicatedStorage")

const Shapes = require("./Shapes")

export type Collection = "VehicleModels" | "ToyModels"

const GLOWING = { Glow = true, Tip = true }

local Module = {}

--[[
	Returns the modeled pieces of a thing, or nil when it has none and has to be put
	together from simple shapes.
]]
function Module.get(collection: Collection, id: string): Instance?
	local models = ReplicatedStorage:FindFirstChild(collection)
	return models and models:FindFirstChild(id)
end

--[[
	Welds a copy of a piece to a part. Its offset is relative to the origin it was
	modeled around.
]]
function Module.addPiece(piece: MeshPart, origin: CFrame, to: BasePart, parent: Instance): MeshPart
	local part = piece:Clone()
	part.Anchored = false
	part.Massless = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.Material = if GLOWING[piece.Name] then Enum.Material.Neon else Enum.Material.SmoothPlastic
	part.CFrame = origin * (piece:GetAttribute("Offset") :: CFrame)
	Shapes.weld(part, to)
	part.Parent = parent
	return part
end

return Module
