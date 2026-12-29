--!strict

const ReplicatedStorage = game:GetService("ReplicatedStorage")

const BossManners = require("./BossManners")
const BossRules = require("./BossRules")
const BossTypes = require("./BossTypes")
const Shapes = require("@game/ServerScriptService/Modules/Utilities/Shapes")

type Goal = BossManners.Goal
type Rig = BossTypes.Rig

-- A part, and where it is from a bone in the units it was sculpted in.
export type Piece = { Part: BasePart, Bone: string, Offset: CFrame }
export type Boss = { Model: Model, Pieces: { Piece } }

const SIDES: { [string]: number } = { Left = -1, Right = 1 }
-- How wide each half of a leg is, next to the whole.
const LEG_SHARES: { [string]: number } = { Upper = 1, Fore = 0.86 }
-- The right hand around the edge of a page: it points forward, with the thumb
-- up on the reader's side and the fingers behind the page.
const GRASP = CFrame.Angles(-BossRules.PaperLean, 0, 0)
	* CFrame.fromMatrix(
		Vector3.zero,
		-Vector3.yAxis,
		Vector3.new(0.08, 0, 1),
		Vector3.new(-1, 0, 0.08)
	)
const HEAD_PIECES = { Head = true, Glow = true, Jaw = true }

local Module = {}

local function getMeshes(mapId: string): Instance
	return ReplicatedStorage:WaitForChild("BossModels"):WaitForChild(mapId)
end

--[[
	Bends a limb between two points, with its joint out along a pole. Bones hang down
	from their joint when straight, with their back along the last vector.
]]
local function bendLimb(
	from: Vector3,
	to: Vector3,
	lengths: Vector2,
	pole: Vector3,
	back: Vector3
): (CFrame, CFrame, Vector3)
	local offset = to - from
	local reach = math.clamp(
		offset.Magnitude,
		math.abs(lengths.X - lengths.Y) + 2,
		lengths.X + lengths.Y - 0.3
	)
	local along = offset.Unit
	local out = (pole - along * pole:Dot(along)).Unit
	local ahead = (reach ^ 2 + lengths.X ^ 2 - lengths.Y ^ 2) / (2 * reach)
	local aside = math.sqrt(math.max(lengths.X ^ 2 - ahead ^ 2, 0))
	local joint = from + along * ahead + out * aside
	local tip = from + along * reach
	local function getBone(top: Vector3, bottom: Vector3): CFrame
		local up = (top - bottom).Unit
		local right = up:Cross(back).Unit
		return CFrame.fromMatrix(top, right, up, right:Cross(up))
	end
	return getBone(from, joint), getBone(joint, tip), tip
end

local function getHeadBones(rig: Rig, head: CFrame, roar: number): { [string]: CFrame }
	return {
		Head = head,
		Glow = head,
		Jaw = head * CFrame.new(rig.Jaw - rig.Neck) * CFrame.Angles(-roar * 0.42, 0, 0),
	}
end

-- The sculptures end at the waist. Their sleeves, cut to another size, are the legs,
-- over a pair of square boots.
local function addLegs(look: BossTypes.Look, meshes: Instance, add: (Piece) -> ())
	local rig = look.Rig
	local stretch = rig.Leg / (rig.Upper + rig.Fore)
	for side in SIDES do
		for name, share in LEG_SHARES do
			local mesh = meshes:FindFirstChild(side .. name) :: BasePart
			local offset = mesh:GetAttribute("Offset") :: CFrame
			local part = mesh:Clone()
			local width = rig.LegWidth * share / math.max(mesh.Size.X, mesh.Size.Z)
			part.Size *= Vector3.new(width, stretch, width)
			add({
				Part = part,
				Bone = side .. (if name == "Upper" then "Thigh" else "Shin"),
				Offset = CFrame.new(offset.Position * Vector3.new(width, stretch, width)),
			})
		end
		local width = rig.LegWidth
		local function addBoot(part: BasePart, offset: CFrame)
			part.CastShadow = true
			add({ Part = part, Bone = side .. "Foot", Offset = offset })
		end
		local ground = -BossRules.AnkleHeight
		-- One slope from the ankle down to a blunt toe.
		local wide = width * 0.92
		addBoot(
			Shapes.block("Boot", Vector3.new(wide, 8, width), CFrame.identity, look.Boot),
			CFrame.new(0, ground + 5.5, 0)
		)
		addBoot(
			Shapes.wedge("Boot", Vector3.new(wide, 5, width), CFrame.identity, look.Boot),
			CFrame.new(0, ground + 7, -width)
		)
		addBoot(
			Shapes.block("Boot", Vector3.new(wide, 3.2, width), CFrame.identity, look.Boot),
			CFrame.new(0, ground + 3, -width)
		)
		addBoot(
			Shapes.block(
				"Sole",
				Vector3.new(width * 1.02, 2, width * 2.08),
				CFrame.identity,
				look.Waffle
			),
			CFrame.new(0, ground + 1, -width * 0.5)
		)
		addBoot(
			Shapes.block(
				"Cuff",
				Vector3.new(width * 1.06, 3.4, width * 1.06),
				CFrame.identity,
				look.Sauce
			),
			CFrame.new(0, ground + 10.4, 0)
		)
	end
end

--[[
	Builds a map's boss. A portrait is only its head, as big as it was sculpted.
]]
function Module.build(look: BossTypes.Look, isPortrait: boolean?): Boss
	local rig = look.Rig
	local meshes = getMeshes(rig.Meshes)
	local model = Instance.new("Model")
	model.Name = "Boss"
	local pieces: { Piece } = {}
	local function add(piece: Piece)
		if not isPortrait then
			piece.Part.Size *= BossRules.Scale
			local mesh = piece.Part:FindFirstChildOfClass("SpecialMesh")
			if mesh and mesh.MeshType == Enum.MeshType.FileMesh then
				mesh.Scale *= BossRules.Scale
			end
		end
		piece.Part.Parent = model
		table.insert(pieces, piece)
	end
	for _, mesh in meshes:GetChildren() do
		if not mesh:IsA("BasePart") or isPortrait and not HEAD_PIECES[mesh.Name] then
			continue
		end
		local offset = mesh:GetAttribute("Offset") :: CFrame
		local part = mesh:Clone()
		part.CFrame = (getHeadBones(rig, CFrame.new(rig.Neck), 0)[mesh.Name] or CFrame.identity)
			* offset
		add({ Part = part, Bone = mesh.Name, Offset = offset })
	end
	if not isPortrait then
		addLegs(look, meshes, add)
	end
	return { Model = model, Pieces = pieces }
end

--[[
	Returns where every bone is from the ground under a boss. Next to its body are the
	bones its props hang on: a grip for each hand that stays upright, and the air over
	its head.
]]
function Module.getBones(rig: Rig, goal: Goal): { [string]: CFrame }
	local hips = CFrame.new(goal.Hips)
	-- The hips follow the chest a little, or its coat would tear off its legs.
	local pelvis = hips * CFrame.Angles(goal.Lean.X * 0.25, goal.Lean.Y * 0.4, goal.Lean.Z * 0.4)
	local chest = hips * CFrame.Angles(goal.Lean.X, goal.Lean.Y, goal.Lean.Z)
	local bones = getHeadBones(
		rig,
		chest
			* CFrame.new(rig.Neck)
			* CFrame.Angles(0, goal.Turn, 0)
			* CFrame.Angles(goal.Roar * 0.16 + goal.Nod * (1 - goal.Roar), 0, goal.Tilt),
		goal.Roar
	)
	bones.Chest = chest
	bones.Air = CFrame.new(chest * (rig.Neck + Vector3.yAxis * 40))
	for name, side in SIDES do
		local mirror = Vector3.new(side, 1, 1)
		local hand = (if side == 1 then goal.Right else goal.Left) * mirror
		-- The elbow goes out to the side.
		local out = Vector3.new(side * 0.75, -0.45, 0.6)
		local upper, fore, wrist =
			bendLimb(rig.Shoulder * mirror, hand, Vector2.new(rig.Upper, rig.Fore), out, out)
		bones[`{name}Upper`] = chest * upper
		bones[`{name}Fore`] = chest * fore
		-- The left hand is the right one in a mirror, and so is its turn.
		local grasp = CFrame.fromMatrix(
			Vector3.zero,
			-GRASP.RightVector * mirror * side,
			GRASP.UpVector * mirror,
			-GRASP.LookVector * mirror
		)
		bones[`{name}Hand`] = chest * (fore.Rotation:Lerp(grasp, goal.Grasp) + wrist)
		bones[`{name}Grip`] = chest * CFrame.new(wrist)

		local foot = (if side == 1 then goal.RightFoot else goal.LeftFoot) * mirror
		local share = rig.Leg / (rig.Upper + rig.Fore)
		local thigh, shin, ankle = bendLimb(
			pelvis * Vector3.new(side * rig.Hip, 0, 0),
			foot,
			Vector2.new(rig.Upper, rig.Fore) * share,
			Vector3.new(side * 0.12, 0.5, -1),
			Vector3.new(0, 0.6, 1)
		)
		bones[`{name}Thigh`] = thigh
		bones[`{name}Shin`] = shin
		bones[`{name}Foot`] = CFrame.new(ankle) * CFrame.Angles(0, -side * 0.18, 0)
	end
	return bones
end

return Module
