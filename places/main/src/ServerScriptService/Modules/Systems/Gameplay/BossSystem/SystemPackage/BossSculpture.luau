--!strict

const ReplicatedStorage = game:GetService("ReplicatedStorage")

const BossModelBuilder = require("./BossModelBuilder")
const BossPose = require("./BossPose")
const BossStance = require("./BossStance")
const BossTypes = require("./BossTypes")

const ARMS: { [string]: number } = { Left = -1, Right = 1 }
const HEAD_PIECES = { Head = true, Glow = true, Jaw = true }
-- How far under the moat each one waits: more than the tallest stands over it.
const SUNK = 112

local Module = {}

--[[
	Returns the models made by tools/bosses, one folder for each map, or nil while
	they have not been brought into Studio.
]]
local function getMeshes(mapId: string): Instance?
	local models = ReplicatedStorage:FindFirstChild("BossModels")
	return models and models:FindFirstChild(mapId)
end

local function getHeadBones(rig: BossTypes.Rig, head: CFrame, roar: number): { [string]: CFrame }
	return {
		Head = head,
		Glow = head,
		Jaw = head * CFrame.new(rig.Jaw - rig.Neck) * CFrame.Angles(-roar * 0.42, 0, 0),
	}
end

--[[
	Bends an arm from its shoulder to a wrist, with the elbow out to the side. Bones
	hang down from their joint when straight, with the front along -Z.
]]
local function bendArm(
	rig: BossTypes.Rig,
	shoulder: Vector3,
	wrist: Vector3,
	side: number
): (CFrame, CFrame, CFrame)
	local offset = wrist - shoulder
	local reach =
		math.clamp(offset.Magnitude, math.abs(rig.Upper - rig.Fore) + 2, rig.Upper + rig.Fore - 0.3)
	local along = offset.Unit
	local out = Vector3.new(side * 0.75, -0.45, 0.6)
	local pole = (out - along * out:Dot(along)).Unit
	local ahead = (reach ^ 2 + rig.Upper ^ 2 - rig.Fore ^ 2) / (2 * reach)
	local aside = math.sqrt(math.max(rig.Upper ^ 2 - ahead ^ 2, 0))
	local elbow = shoulder + along * ahead + pole * aside
	local hand = shoulder + along * reach
	local function getBone(from: Vector3, to: Vector3): CFrame
		local up = (from - to).Unit
		local right = up:Cross(pole).Unit
		return CFrame.fromMatrix(from, right, up, right:Cross(up))
	end
	local fore = getBone(elbow, hand)
	return getBone(shoulder, elbow), fore, fore.Rotation + hand
end

--[[
	Builds a map's sculpted boss at rest, or nil without its meshes. A portrait is only
	the head.
]]
function Module.build(look: BossTypes.Look, isPortrait: boolean?): BossModelBuilder.Boss?
	local rig = look.Rig
	local meshes = getMeshes(rig.Meshes)
	if not meshes then
		return nil
	end
	local model = Instance.new("Model")
	model.Name = "Boss"
	local pieces: { BossModelBuilder.Piece } = {}
	for _, mesh in meshes:GetChildren() do
		if not mesh:IsA("BasePart") or isPortrait and not HEAD_PIECES[mesh.Name] then
			continue
		end
		local offset = mesh:GetAttribute("Offset") :: CFrame
		local part = mesh:Clone()
		part.CFrame = (getHeadBones(rig, CFrame.new(rig.Neck), 0)[mesh.Name] or CFrame.identity)
			* offset
		part.Parent = model
		table.insert(pieces, { Part = part, Bone = mesh.Name :: any, Offset = offset })
	end
	return { Model = model, Pieces = pieces }
end

--[[
	Returns where every bone is, from the middle of the foot.
]]
function Module.getPose(look: BossTypes.Look, moment: BossPose.Moment): { [string]: CFrame }
	local rig = look.Rig
	local acting = BossPose.act(moment, BossStance.get(rig, moment.Now), SUNK)
	local breath = math.sin(moment.Now * 1.7)
	local body = CFrame.new(0, acting.Height, 0) * acting.Lean
	local chest = body * CFrame.new(0, breath * 0.5, 0) * CFrame.Angles(0, moment.Heading * 0.35, 0)
	local pose = getHeadBones(
		rig,
		chest
			* CFrame.new(rig.Neck)
			* CFrame.Angles(0, moment.Heading * 0.65, 0)
			* CFrame.Angles(acting.Roar * 0.16 + acting.Nod, 0, acting.Tilt),
		acting.Roar
	)
	pose.Chest = chest
	for name, side in ARMS do
		local hand = if side == 1 then acting.Right else acting.Left
		local upper, fore, wrist = bendArm(
			rig,
			rig.Shoulder * Vector3.new(side, 1, 1),
			hand * Vector3.new(side, 1, 1),
			side
		)
		pose[`{name}Upper`] = chest * upper
		pose[`{name}Fore`] = chest * fore
		pose[`{name}Hand`] = chest * wrist
	end
	return pose
end

return Module
