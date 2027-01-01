--!strict

--[[
	Turns a pose into joints for one avatar. The pose says where the hands and feet go,
	and the arms and legs bend to get there, so a short and a tall avatar both hold the
	box by its sides instead of reaching into it. Everything is around the middle of the
	standing avatar, facing -Z.
]]

export type Pose = {
	-- Degrees about the body's own X axis. Back is above zero.
	Lean: number,
	Waist: number,
	Neck: number,
	Twist: number, -- degrees the chest turns, bringing the right shoulder forward
	-- Studs the hips move, for an avatar whose middle is 3 above the floor.
	Side: number,
	Rise: number,
	Reach: number, -- back from the box above zero
	-- Where the hands are. Outside moves one out by half its width, to lie against
	-- something instead of in it.
	RightX: number,
	RightY: number,
	RightZ: number,
	RightOutside: number,
	LeftX: number,
	LeftY: number,
	LeftZ: number,
	LeftOutside: number,
	Splay: number, -- how far the elbows point to the outside
	-- How far the feet are from where they stand, and 1 for flat ones.
	FootX: number,
	FootY: number,
	FootZ: number,
	FootFlat: number,
	Kick: number, -- the right foot up and the left one down
}
export type Joint = {
	Parent: string,
	Child: string,
	C0: CFrame,
	C1: CFrame,
	Motor: Motor6D, -- or an AnimationConstraint, which is posed the same way
}
export type Rig = { Joints: { [string]: Joint }, Sizes: { [string]: Vector3 } }
export type Solved = {
	Transforms: { [string]: CFrame },
	Parts: { [string]: CFrame },
}

const USUAL_HEIGHT = 3
-- Parents before children.
const ORDER = {
	"Root",
	"Waist",
	"Neck",
	"RightShoulder",
	"RightElbow",
	"RightWrist",
	"LeftShoulder",
	"LeftElbow",
	"LeftWrist",
	"RightHip",
	"RightKnee",
	"RightAnkle",
	"LeftHip",
	"LeftKnee",
	"LeftAnkle",
}
-- Never quite straight, where an elbow has no side to bend to.
const MOST_STRETCH = 0.995
const TRIES = 4

local Module = {}

Module.Order = ORDER

--[[
	Reads the joints of an avatar, or returns nil for one that isn't R15.
]]
function Module.findRig(character: Model): Rig?
	local rig: Rig = { Joints = {}, Sizes = {} }
	for _, instance in character:GetDescendants() do
		if not table.find(ORDER, instance.Name) then
			continue
		end
		local part0: Instance?, part1: Instance? = nil, nil
		local c0, c1 = CFrame.identity, CFrame.identity
		if instance:IsA("Motor6D") then
			part0, part1, c0, c1 = instance.Part0, instance.Part1, instance.C0, instance.C1
		elseif instance:IsA("AnimationConstraint") then
			local first, second = instance.Attachment0, instance.Attachment1
			if first and second then
				part0, part1, c0, c1 = first.Parent, second.Parent, first.CFrame, second.CFrame
			end
		end
		if part0 and part1 and part0:IsA("BasePart") and part1:IsA("BasePart") then
			rig.Joints[instance.Name] = {
				Parent = part0.Name,
				Child = part1.Name,
				C0 = c0,
				C1 = c1,
				Motor = instance :: any,
			}
			rig.Sizes[part1.Name] = part1.Size
		end
	end
	for _, name in ORDER do
		if not rig.Joints[name] then
			return nil
		end
	end
	return rig
end

--[[
	Bends two bones toward a goal, as far as they reach. Returns which way each points.
]]
function Module.bend(
	start: Vector3,
	goal: Vector3,
	first: number,
	second: number,
	pole: Vector3
): (Vector3, Vector3)
	local offset = goal - start
	local direction = if offset.Magnitude > 0.001 then offset.Unit else -Vector3.yAxis
	local distance = math.clamp(
		offset.Magnitude,
		math.abs(first - second) + 0.01,
		(first + second) * MOST_STRETCH
	)
	local cosine = (first * first + distance * distance - second * second) / (2 * first * distance)
	local angle = math.acos(math.clamp(cosine, -1, 1))
	local side = pole - direction * pole:Dot(direction)
	side = if side.Magnitude > 0.001 then side.Unit else Vector3.zAxis
	local elbow = direction * math.cos(angle) * first + side * math.sin(angle) * first
	local hand = direction * distance
	return elbow.Unit, (hand - elbow).Unit
end

-- A limb hangs along its -Y and looks along its -Z.
local function getLimbRotation(along: Vector3, front: Vector3): CFrame
	local up = -along
	local back = -(front - up * front:Dot(up))
	back = if back.Magnitude > 0.001 then back.Unit else Vector3.zAxis
	return CFrame.fromMatrix(Vector3.zero, up:Cross(back), up, back)
end

--[[
	Returns how each joint turns for a pose, and where that puts every part.
]]
function Module.solve(rig: Rig, pose: Pose, height: number): Solved
	local size = height / USUAL_HEIGHT
	local solved: Solved = { Transforms = {}, Parts = { HumanoidRootPart = CFrame.identity } }

	local function getSocket(name: string): CFrame
		local joint = rig.Joints[name]
		return (solved.Parts[joint.Parent] or CFrame.identity) * joint.C0
	end
	local function set(name: string, transform: CFrame)
		local joint = rig.Joints[name]
		solved.Parts[joint.Child] = getSocket(name) * transform * joint.C1:Inverse()
		solved.Transforms[name] = transform
	end
	-- Turns about the body's axes, while a joint turns about its own.
	local function turn(name: string, pitch: number, yaw: number, offset: Vector3?)
		local target = CFrame.Angles(math.rad(pitch), 0, 0) * CFrame.Angles(0, math.rad(yaw), 0)
			+ (offset or Vector3.zero)
		local rest = rig.Joints[name].C0.Rotation
		set(name, rest:Inverse() * target * rest)
	end
	local function setRotation(name: string, rotation: CFrame)
		local joint = rig.Joints[name]
		set(name, getSocket(name).Rotation:Inverse() * rotation * joint.C1.Rotation)
	end
	--[[
		Bends a limb of two bones so its end is at a goal. The bones are not in line with
		their joints, so each try starts from where the last one put them.
	]]
	local function reach(upper: string, lower: string, tip: CFrame, goal: Vector3, splay: number)
		local joint, hinge = rig.Joints[upper], rig.Joints[lower]
		local first = hinge.C0.Position - joint.C1.Position
		local second = tip.Position - hinge.C1.Position
		local isLeg = upper == "RightHip" or upper == "LeftHip"
		local socket = getSocket(upper).Position
		local flat = Vector3.new(1, 0, 1)
		local upTurn, downTurn = CFrame.identity, CFrame.identity
		for _ = 1, TRIES do
			local start = socket + upTurn * (first * flat)
			local finish = goal - downTurn * (second * flat)
			local along = if (finish - start).Magnitude > 0.001
				then (finish - start).Unit
				else -Vector3.yAxis
			-- Elbows bend the way they do on a person wherever the arm points: back while
			-- it hangs, down in front, and forward above the head.
			local pole = if isLeg
				then -Vector3.zAxis
				else along:Cross(Vector3.xAxis) + Vector3.xAxis * splay
			local upBone, downBone =
				Module.bend(start, finish, math.abs(first.Y), math.abs(second.Y), pole)
			local front = if isLeg then pole else -pole
			upTurn = getLimbRotation(upBone, front)
			downTurn = getLimbRotation(downBone, front)
		end
		setRotation(upper, upTurn)
		setRotation(lower, downTurn)
	end

	turn("Root", pose.Lean, 0, Vector3.new(pose.Side, pose.Rise, pose.Reach) * size)
	turn("Waist", pose.Waist, pose.Twist)
	turn("Neck", pose.Neck, -pose.Twist * 0.5)

	for _, side in { "Right", "Left" } do
		local sign = if side == "Right" then 1 else -1
		local values = pose :: any
		local hand = rig.Sizes[`{side}Hand`]
		local goal = Vector3.new(values[`{side}X`], values[`{side}Y`], values[`{side}Z`]) * size
			+ Vector3.xAxis * sign * values[`{side}Outside`] * hand.X / 2
		local shoulder, elbow, wrist = `{side}Shoulder`, `{side}Elbow`, `{side}Wrist`
		-- The middle of the hand, seen from the lower arm.
		local palm = rig.Joints[wrist].C0 * rig.Joints[wrist].C1:Inverse()
		reach(shoulder, elbow, palm, goal, sign * pose.Splay)
		set(wrist, CFrame.identity)

		local hip, knee, ankle = `{side}Hip`, `{side}Knee`, `{side}Ankle`
		-- Where the ankle is on somebody who just stands.
		local stand = rig.Joints.Root.C0 * rig.Joints.Root.C1:Inverse()
		for _, name in { hip, knee } do
			stand *= rig.Joints[name].C0 * rig.Joints[name].C1:Inverse()
		end
		stand *= rig.Joints[ankle].C0
		local step = Vector3.new(pose.FootX, pose.FootY + sign * pose.Kick, pose.FootZ) * size
		reach(hip, knee, rig.Joints[ankle].C0, stand.Position + step, 0)
		local loose = (getSocket(ankle) * rig.Joints[ankle].C1:Inverse()).Rotation
		setRotation(ankle, loose:Lerp(CFrame.identity, pose.FootFlat))
	end
	return solved
end

return Module
