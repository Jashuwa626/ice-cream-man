--!strict

const BossCatalog = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/BossSystem/Implementation/BossCatalog"
)
const BossManners = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/BossSystem/SystemPackage/BossManners"
)
const BossRules =
	require("@game/ServerScriptService/Modules/Systems/Gameplay/BossSystem/SystemPackage/BossRules")
const BossSculpture = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/BossSystem/SystemPackage/BossSculpture"
)
const BossTypes =
	require("@game/ServerScriptService/Modules/Systems/Gameplay/BossSystem/SystemPackage/BossTypes")
const Shapes = require("@game/ServerScriptService/Modules/Utilities/Shapes")

export type Puppet = {
	Look: BossTypes.Look,
	Model: Model,
	Pieces: { BossSculpture.Piece },
	Scale: number, -- studs for each unit it was sculpted in
	Goal: BossManners.Goal,
}

const CROSS = Color3.fromRGB(26, 16, 22)
const ONE_EYE_WIDTH = 8
const CROSS_EDGE = Color3.fromRGB(255, 246, 228)

local Module = {}

--[[
	Builds this map's boss for a scene, at a share of its size.
]]
function Module.build(size: number, parent: Instance): Puppet
	local hill = workspace:FindFirstChild("Hill")
	local look = BossCatalog.get(hill and hill:GetAttribute("MapId") or "")
	local boss = BossSculpture.build(look)
	for _, piece in boss.Pieces do
		piece.Part.Size *= size
		piece.Part.Anchored = true
		local mesh = piece.Part:FindFirstChildOfClass("SpecialMesh")
		if mesh and mesh.MeshType == Enum.MeshType.FileMesh then
			mesh.Scale *= size
		end
	end
	boss.Model.Parent = parent
	return {
		Look = look,
		Model = boss.Model,
		Pieces = boss.Pieces,
		Scale = BossRules.Scale * size,
		Goal = BossManners.getPlain(look.Rig, 0),
	}
end

--[[
	Moves a puppet toward a pose, at a place on the ground.
]]
function Module.pose(puppet: Puppet, wanted: BossManners.Goal, root: CFrame, deltaTime: number)
	BossManners.follow(puppet.Goal, wanted, deltaTime)
	local bones = BossSculpture.getBones(puppet.Look.Rig, puppet.Goal)
	local parts: { BasePart } = {}
	local cframes: { CFrame } = {}
	for _, piece in puppet.Pieces do
		local place = bones[piece.Bone] * piece.Offset
		table.insert(parts, piece.Part)
		table.insert(cframes, root * (place.Rotation + place.Position * puppet.Scale))
	end
	workspace:BulkMoveTo(parts, cframes, Enum.BulkMoveMode.FireCFrameChanged)
end

--[[
	Swaps a puppet's eyes for two big crosses.
]]
function Module.crossEyes(puppet: Puppet)
	local eyes: BossSculpture.Piece? = nil
	for _, piece in puppet.Pieces do
		if piece.Part.Name == "Glow" then
			eyes = piece
		end
	end
	if not eyes then
		return
	end
	eyes.Part.Transparency = 1
	local width = eyes.Part.Size.X / puppet.Scale
	-- One has a patch over the other eye.
	local isSingle = width < ONE_EYE_WIDTH
	local bar = if isSingle then width * 1.1 else width * 0.5
	local sides: { number } = if isSingle then { 0 } else { -1, 1 }
	for _, side in sides do
		for _, tilt in { -1, 1 } do
			for layer = 1, 2 do
				local size = if layer == 1
					then Vector3.new(bar * 1.24, bar * 0.36, 0.6)
					else Vector3.new(bar, bar * 0.17, 0.6)
				local part = Shapes.block(
					"Cross",
					size * puppet.Scale,
					CFrame.identity,
					if layer == 1 then CROSS_EDGE else CROSS
				)
				part.CastShadow = false
				part.Parent = puppet.Model
				local spot = eyes.Offset.Position
					+ Vector3.new(side * width * 0.31, 0, -2.4 - layer * 0.35)
				table.insert(puppet.Pieces, {
					Part = part :: BasePart,
					Bone = eyes.Bone,
					Offset = CFrame.new(spot) * CFrame.Angles(0, 0, tilt * math.pi / 4),
				})
			end
		end
	end
end

return Module
