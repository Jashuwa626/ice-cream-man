--!strict

const ReplicatedStorage = game:GetService("ReplicatedStorage")

const BossManners = require("./BossManners")
const BossRules = require("./BossRules")
const BossTypes = require("./BossTypes")

type Goal = BossManners.Goal
type Rig = BossTypes.Rig

-- A part, and where it is from a bone in the units it was sculpted in.
export type Piece = { Part: BasePart, Bone: string, Offset: CFrame }
export type Boss = { Model: Model, Pieces: { Piece } }

const SIDES: { [string]: number } = { Left = -1, Right = 1 }
-- How much of a head's turn long hair follows. The rest hangs down the back.
const HAIR_FOLLOWS = 0.45
-- A lifted foot points the way its shin does, this much at most.
const FOOT_TILT = 0.55
const FOOT_LIFT = 10 -- off the ground, for all of that
const CROSSED_LIFT = 24 -- between two feet, for legs that are crossed
-- The right hand around the edge of a page: it points forward, with the thumb
-- up on the reader's side and the fingers behind the page.
const GRASP = CFrame.Angles(-BossRules.PaperLean, 0, 0)
	* CFrame.fromMatrix(
		Vector3.zero,
		-Vector3.yAxis,
		Vector3.new(0.08, 0, 1),
		Vector3.new(-1, 0, 0.08)
	)
const HEAD_PIECES = { Head = true, Glow = true, Jaw = true, Hair = true }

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

-- Knees always bend ahead, so a leg faces that way however far it is lifted.
local function faceAhead(bone: CFrame): CFrame
	local up = bone.UpVector
	local right = (Vector3.xAxis - up * up.X).Unit
	return CFrame.fromMatrix(bone.Position, right, up)
end

local function getHeadBones(rig: Rig, head: CFrame, roar: number): { [string]: CFrame }
	return {
		Head = head,
		Glow = head,
		Jaw = head * CFrame.new(rig.Jaw - rig.Neck) * CFrame.Angles(-roar * 0.42, 0, 0),
	}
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
		local place = getHeadBones(rig, CFrame.new(rig.Neck), 0)[mesh.Name] or CFrame.identity
		if mesh.Name == "Hair" and rig.Hair then
			place = CFrame.new(rig.Hair)
		end
		part.CFrame = place * offset
		add({ Part = part, Bone = mesh.Name, Offset = offset })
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
	-- Loose things swing from where they are tied on.
	local flow = CFrame.Angles(goal.Flow.X, 0, goal.Flow.Z)
	if rig.Hair then
		local root = bones.Head * (rig.Hair - rig.Neck)
		bones.Hair = CFrame.new(root)
			* chest.Rotation:Lerp(bones.Head.Rotation, HAIR_FOLLOWS)
			* flow
	end
	if rig.Cape then
		-- Its back is in the way ahead.
		bones.Cape = chest
			* CFrame.new(rig.Cape)
			* CFrame.Angles(math.min(goal.Flow.X, 0), 0, goal.Flow.Z)
	end
	bones.Pelvis = pelvis
	local thighs, shins, feet = {}, {}, {}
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
		thigh, shin = faceAhead(thigh), faceAhead(shin)
		bones[`{name}Thigh`] = thigh
		bones[`{name}Shin`] = shin
		local level = CFrame.Angles(0, -side * 0.18, 0)
		local lift = math.clamp((ankle.Y - BossRules.AnkleHeight) / FOOT_LIFT, 0, 1)
		bones[`{name}Foot`] = CFrame.new(ankle) * level:Lerp(shin.Rotation, lift * FOOT_TILT)
		table.insert(thighs, thigh)
		table.insert(shins, shin)
		table.insert(feet, ankle.Y)
	end
	-- A skirt lies over both thighs, then hangs from both knees. With its legs
	-- crossed, only the one on the floor counts.
	local share = 0.5 + math.clamp((feet[1] - feet[2]) / CROSSED_LIFT, -0.5, 0.5)
	local lap = thighs[1].Rotation:Lerp(thighs[2].Rotation, share)
	bones.SkirtTop = CFrame.new(pelvis.Position) * pelvis.Rotation:Lerp(lap, rig.Lap or 1)
	local hem = shins[1].Rotation:Lerp(shins[2].Rotation, share)
	bones.SkirtLow = CFrame.new(shins[1].Position:Lerp(shins[2].Position, share))
		* hem
		* CFrame.Angles(goal.Flow.X * 0.3, 0, goal.Flow.Z * 0.3)
	return bones
end

return Module
