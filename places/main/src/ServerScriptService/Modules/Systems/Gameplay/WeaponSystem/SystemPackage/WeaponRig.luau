--!strict

-- Where a fighter's body is, in studs of an avatar of the usual height. Every spot is
-- relative to the middle of the body, with the aim along -Z.
export type Pose = {
	Hips: Vector3, -- how far the hips move
	Turn: Vector3, -- of the hips, in degrees about each axis
	Chest: Vector3, -- of the chest, in degrees
	Spin: Vector3, -- of everything around the hips, in degrees
	RightHand: Vector3,
	RightBlade: Vector3, -- where what it holds points
	LeftHand: Vector3,
	LeftBlade: Vector3,
	RightFoot: Vector3, -- its height is over the floor
	LeftFoot: Vector3,
	RightTwirl: number, -- of the weapon in the hand, in degrees
	LeftTwirl: number,
	RightReach: number, -- how far out on its chain a blade is
	LeftReach: number,
}

type Joint = { Motor: Motor6D, C0: CFrame, C1: CFrame }

export type Rig = {
	Joints: { [string]: Joint },
	Scale: number,
	Floor: number, -- how high the floor is, relative to the middle of the body
}

const JOINT_NAMES = {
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
const VECTORS = { "Hips", "Turn", "Chest", "Spin", "RightFoot", "LeftFoot" }
const HANDS = { "RightHand", "LeftHand" }
const BLADES = { "RightBlade", "LeftBlade" }
const NUMBERS = { "RightTwirl", "LeftTwirl", "RightReach", "LeftReach" }
-- The hip height of the avatar poses are made for.
const POSE_HIP_HEIGHT = 2
-- Hands swing around this spot instead of cutting through the body.
const SWING_CENTER = Vector3.new(0, 0.8, 0)
const HEAD_SHARE = 0.85 -- how much of a turn of the chest the head undoes
const KNEE_SHARE = 0.6 -- how much knees and feet turn along with the hips

local Module = {}

local function getTurn(degrees: Vector3): CFrame
	return CFrame.fromEulerAnglesYXZ(
		math.rad(degrees.X),
		math.rad(degrees.Y),
		math.rad(degrees.Z)
	)
end

local function slerp(from: Vector3, to: Vector3, share: number): Vector3
	local angle = from:Angle(to)
	if angle < 0.02 or angle > 3.12 then
		local mixed = from:Lerp(to, share)
		return if mixed.Magnitude > 0.01 then mixed.Unit else to
	end
	return (from * math.sin((1 - share) * angle) + to * math.sin(share * angle)) / math.sin(angle)
end

local function swing(from: Vector3, to: Vector3, share: number): Vector3
	local a = from - SWING_CENTER
	local b = to - SWING_CENTER
	if a.Magnitude < 0.1 or b.Magnitude < 0.1 then
		return from:Lerp(to, share)
	end
	local reach = a.Magnitude + (b.Magnitude - a.Magnitude) * share
	return SWING_CENTER + slerp(a.Unit, b.Unit, share) * reach
end

--[[
	Returns the pose a share of the way between two.
]]
function Module.mix(from: Pose, to: Pose, share: number): Pose
	if share <= 0 then
		return from
	elseif share >= 1 then
		return to
	end
	local a, b = from :: any, to :: any
	local mixed: any = {}
	for _, key in VECTORS do
		mixed[key] = a[key]:Lerp(b[key], share)
	end
	for _, key in HANDS do
		mixed[key] = swing(a[key], b[key], share)
	end
	for _, key in BLADES do
		mixed[key] = slerp(a[key], b[key], share)
	end
	for _, key in NUMBERS do
		mixed[key] = a[key] + (b[key] - a[key]) * share
	end
	return mixed
end

--[[
	Finds the joints of an avatar, or returns nil for one that is not whole.
]]
function Module.find(character: Model): Rig?
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart")
	if not humanoid or not root or not root:IsA("BasePart") then
		return nil
	end
	local joints: { [string]: Joint } = {}
	for _, descendant in character:GetDescendants() do
		if not table.find(JOINT_NAMES, descendant.Name) then
			continue
		end
		if descendant:IsA("Motor6D") then
			joints[descendant.Name] =
				{ Motor = descendant, C0 = descendant.C0, C1 = descendant.C1 }
		elseif descendant:IsA("AnimationConstraint") then
			local from = descendant.Attachment0
			local to = descendant.Attachment1
			if from and to then
				-- Newer avatars have these, which are posed the same way.
				joints[descendant.Name] =
					{ Motor = descendant :: any, C0 = from.CFrame, C1 = to.CFrame }
			end
		end
	end
	for _, name in JOINT_NAMES do
		if not joints[name] then
			return nil
		end
	end
	return {
		Joints = joints,
		Scale = humanoid.HipHeight / POSE_HIP_HEIGHT,
		Floor = -(humanoid.HipHeight + root.Size.Y / 2),
	}
end

-- Turns a joint so that what hangs off it faces a way, given where its parent is.
-- Returns where that part ends up.
local function aim(joint: Joint, parent: CFrame, turn: CFrame, weight: number): CFrame
	local target = (parent.Rotation * joint.C0.Rotation):Inverse() * turn * joint.C1.Rotation
	joint.Motor.Transform = joint.Motor.Transform:Lerp(target, weight)
	return parent * joint.C0 * target * joint.C1:Inverse()
end

-- Bends an arm or a leg so its end is at a spot. Returns the turns of both halves.
local function bend(
	upper: Joint,
	middle: Joint,
	last: Joint,
	from: Vector3,
	to: Vector3,
	pole: Vector3,
	isLeg: boolean
): (CFrame, CFrame)
	local first = (middle.C0.Position - upper.C1.Position).Magnitude
	local second = (last.C0.Position - middle.C1.Position).Magnitude
	local offset = to - from
	local direction = if offset.Magnitude > 0.01 then offset.Unit else -Vector3.yAxis
	local shortest = math.abs(first - second) + 0.08
	local distance = math.clamp(offset.Magnitude, shortest, first + second - 0.01)
	local side = pole - direction * pole:Dot(direction)
	if side.Magnitude < 0.05 then
		side = Vector3.zAxis - direction * direction.Z
	end
	side = side.Unit
	local cosine = (first * first + distance * distance - second * second)
		/ (2 * first * distance)
	local angle = math.acos(math.clamp(cosine, -1, 1))
	local along = direction * math.cos(angle) + side * math.sin(angle)
	local rest = (direction * distance - along * first).Unit
	local across = (if isLeg then direction:Cross(side) else side:Cross(direction)).Unit
	return CFrame.fromMatrix(Vector3.zero, across, -along),
		CFrame.fromMatrix(Vector3.zero, across, -rest)
end

local function poseArm(
	rig: Rig,
	side: string,
	chest: CFrame,
	hand: Vector3,
	blade: Vector3,
	weight: number
)
	local shoulder = rig.Joints[side .. "Shoulder"]
	local elbow = rig.Joints[side .. "Elbow"]
	local wrist = rig.Joints[side .. "Wrist"]
	local out = if side == "Right" then 1 else -1
	local pole = chest.Rotation * Vector3.new(out * 0.9, -0.7, 0.45)
	local from = (chest * shoulder.C0).Position
	local upper, fore = bend(shoulder, elbow, wrist, from, hand * rig.Scale, pole, false)
	local upperArm = aim(shoulder, chest, upper, weight)
	local lowerArm = aim(elbow, upperArm, fore, weight)
	local back = -blade.Unit
	local up = fore.UpVector - back * fore.UpVector:Dot(back)
	if up.Magnitude < 0.15 then
		-- The blade points along the arm, so any way up will do as long as it stays put.
		up = Vector3.yAxis - back * back.Y
		if up.Magnitude < 0.15 then
			up = Vector3.xAxis
		end
	end
	up = up.Unit
	aim(wrist, lowerArm, CFrame.fromMatrix(Vector3.zero, up:Cross(back), up, back), weight)
end

local function poseLeg(
	rig: Rig,
	side: string,
	hips: CFrame,
	foot: Vector3,
	turn: CFrame,
	weight: number
)
	local hip = rig.Joints[side .. "Hip"]
	local knee = rig.Joints[side .. "Knee"]
	local ankle = rig.Joints[side .. "Ankle"]
	local out = if side == "Right" then 1 else -1
	local from = (hips * hip.C0).Position
	-- An ankle is about this high over the sole.
	local lift = 0.35 + foot.Y
	local to = Vector3.new(foot.X * rig.Scale, rig.Floor + lift * rig.Scale, foot.Z * rig.Scale)
	local pole = turn * Vector3.new(out * 0.45, 0.1, -1)
	local upper, lower = bend(hip, knee, ankle, from, to, pole, true)
	local thigh = aim(hip, hips, upper, weight)
	local shin = aim(knee, thigh, lower, weight)
	aim(ankle, shin, turn * CFrame.Angles(0, -out * 0.35, 0), weight)
end

--[[
	Puts a body in a pose over whatever its animations do. The legs have a weight of
	their own, so a fighter can walk and swing at once. A pitch in radians tips the arms
	and chest up toward what is aimed at.
]]
function Module.apply(rig: Rig, pose: Pose, weight: number, legWeight: number, pitch: number)
	local joints = rig.Joints
	local root = joints.Root
	local rest = root.C0 * root.C1:Inverse()
	local wanted = CFrame.new(rest.Position + pose.Hips * rig.Scale) * getTurn(pose.Turn)
	local current = root.C0 * root.Motor.Transform * root.C1:Inverse()
	local hips = current:Lerp(wanted, legWeight)
	local spin = getTurn(pose.Spin * weight)
	local spun = CFrame.new(hips.Position) * spin * hips.Rotation
	root.Motor.Transform = root.C0:Inverse() * spun * root.C1

	local tip = CFrame.Angles(pitch, 0, 0)
	local chestTurn = CFrame.Angles(pitch * 0.4, 0, 0) * getTurn(pose.Chest)
	local chest = aim(joints.Waist, hips, chestTurn, weight)
	aim(joints.Neck, chest, chestTurn:Lerp(tip, HEAD_SHARE), weight)
	local center = SWING_CENTER
	for _, side in { "Right", "Left" } do
		local hand = (pose :: any)[side .. "Hand"]
		local blade = (pose :: any)[side .. "Blade"]
		poseArm(rig, side, chest, center + tip * (hand - center), tip * blade, weight)
	end
	if legWeight <= 0.01 then
		return
	end
	local legTurn = CFrame.Angles(0, math.rad(pose.Turn.Y) * KNEE_SHARE, 0)
	poseLeg(rig, "Right", hips, pose.RightFoot, legTurn, legWeight)
	poseLeg(rig, "Left", hips, pose.LeftFoot, legTurn, legWeight)
end

return Module
