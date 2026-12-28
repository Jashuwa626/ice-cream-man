--!strict

export type Pose = {
	At: number, -- seconds into the scene
	-- Degrees about the body's own X axis. Up and back are above zero, and a leg
	-- or arm that swings forward is too.
	Lean: number,
	Waist: number,
	Neck: number,
	RightShoulder: number,
	RightElbow: number,
	LeftShoulder: number,
	LeftElbow: number,
	Hip: number,
	Knee: number,
	Rise: number, -- studs the hips move up
	Reach: number, -- studs the hips move, back from the box above zero
	Twist: number, -- degrees the chest turns, bringing the right shoulder forward
	Side: number, -- studs the hips move to the right
}

const BOX_DISTANCE = 2.6

-- Hold the box, set it down, peek, dig, nearly fall in, and come up with a prize.
-- Straight legs need a hip that undoes the lean. The chest twists while the arm
-- digs, since shoulders are as wide as the box.
const POSES: { Pose } = {
	{
		At = 0,
		Lean = 0,
		Waist = 0,
		Neck = 0,
		RightShoulder = 72,
		RightElbow = 15,
		LeftShoulder = 72,
		LeftElbow = 15,
		Hip = 0,
		Knee = 0,
		Rise = 0,
		Reach = 0,
		Twist = 0,
		Side = 0,
	},
	{
		At = 0.5,
		Lean = 4,
		Waist = 3,
		Neck = 0,
		RightShoulder = 76,
		RightElbow = 15,
		LeftShoulder = 76,
		LeftElbow = 15,
		Hip = -4,
		Knee = 0,
		Rise = 0,
		Reach = 0,
		Twist = 0,
		Side = 0,
	},
	{
		At = 1,
		Lean = -28,
		Waist = -28,
		Neck = 15,
		RightShoulder = 70,
		RightElbow = 8,
		LeftShoulder = 70,
		LeftElbow = 8,
		Hip = 58,
		Knee = -58,
		Rise = -0.3,
		Reach = 0,
		Twist = 0,
		Side = 0,
	},
	{
		At = 1.45,
		Lean = 0,
		Waist = 0,
		Neck = -12,
		RightShoulder = 12,
		RightElbow = 12,
		LeftShoulder = 12,
		LeftElbow = 12,
		Hip = 0,
		Knee = 0,
		Rise = 0,
		Reach = 0,
		Twist = 0,
		Side = 0,
	},
	{
		At = 1.8,
		Lean = 6,
		Waist = 6,
		Neck = -14,
		RightShoulder = 45,
		RightElbow = 80,
		LeftShoulder = 45,
		LeftElbow = 80,
		Hip = -6,
		Knee = 0,
		Rise = 0,
		Reach = 0,
		Twist = 0,
		Side = 0,
	},
	{
		At = 2.4,
		Lean = -22,
		Waist = -20,
		Neck = -12,
		RightShoulder = 25,
		RightElbow = 25,
		LeftShoulder = 70,
		LeftElbow = 20,
		Hip = 22,
		Knee = 0,
		Rise = 0,
		Reach = 0,
		Twist = 18,
		Side = -0.3,
	},
	{
		At = 2.9,
		Lean = -46,
		Waist = -34,
		Neck = 12,
		RightShoulder = 92,
		RightElbow = 0,
		LeftShoulder = 78,
		LeftElbow = 45,
		Hip = 46,
		Knee = 0,
		Rise = 0,
		Reach = -0.2,
		Twist = 38,
		Side = -0.75,
	},
	{
		At = 4.1,
		Lean = -52,
		Waist = -38,
		Neck = 16,
		RightShoulder = 98,
		RightElbow = 0,
		LeftShoulder = 82,
		LeftElbow = 50,
		Hip = 52,
		Knee = 0,
		Rise = 0,
		Reach = -0.3,
		Twist = 42,
		Side = -0.8,
	},
	{
		At = 4.5,
		Lean = -96,
		Waist = -30,
		Neck = 10,
		RightShoulder = 122,
		RightElbow = 0,
		LeftShoulder = 96,
		LeftElbow = 40,
		Hip = 2,
		Knee = -30,
		Rise = 0.8,
		Reach = -0.6,
		Twist = 38,
		Side = -0.8,
	},
	{
		At = 5.2,
		Lean = -98,
		Waist = -32,
		Neck = 10,
		RightShoulder = 126,
		RightElbow = 0,
		LeftShoulder = 96,
		LeftElbow = 40,
		Hip = 2,
		Knee = -30,
		Rise = 0.8,
		Reach = -0.6,
		Twist = 38,
		Side = -0.8,
	},
	{
		At = 5.6,
		Lean = -14,
		Waist = -10,
		Neck = 10,
		RightShoulder = 105,
		RightElbow = 10,
		LeftShoulder = 25,
		LeftElbow = 20,
		Hip = 16,
		Knee = -6,
		Rise = 0,
		Reach = 0,
		Twist = 12,
		Side = -0.4,
	},
	{
		At = 5.95,
		Lean = 5,
		Waist = 6,
		Neck = 22,
		RightShoulder = 172,
		RightElbow = 4,
		LeftShoulder = -14,
		LeftElbow = 25,
		Hip = -5,
		Knee = 0,
		Rise = 0,
		Reach = 0,
		Twist = 0,
		Side = 0,
	},
	{
		At = 8,
		Lean = 4,
		Waist = 5,
		Neck = 20,
		RightShoulder = 174,
		RightElbow = 4,
		LeftShoulder = -10,
		LeftElbow = 25,
		Hip = -4,
		Knee = 0,
		Rise = 0,
		Reach = 0,
		Twist = 0,
		Side = 0,
	},
}

local Module = {}

Module.Seconds = 8
Module.LandSeconds = 1
Module.OpenSeconds = 1.6
Module.DigSeconds = 2.9
Module.FallSeconds = 4.3
Module.PullSeconds = 5.25
-- The prize is up in the air from here on.
Module.RevealSeconds = 5.9

--[[
	Returns where the box stands for a player with their middle at a CFrame, this
	high above the floor.
]]
function Module.getFloorSpot(stance: CFrame, height: number): CFrame
	return stance * CFrame.new(0, -height, -BOX_DISTANCE)
end

--[[
	Returns the pose at a time, eased between the two around it.
]]
function Module.getPose(seconds: number): Pose
	local before = POSES[1]
	for _, after in POSES do
		if after.At > seconds then
			local share = (seconds - before.At) / math.max(after.At - before.At, 0.001)
			local eased = (1 - math.cos(math.clamp(share, 0, 1) * math.pi)) / 2
			local mixed = {}
			for name, value in before :: any do
				mixed[name] = value + ((after :: any)[name] - value) * eased
			end
			return mixed :: any
		end
		before = after
	end
	return before
end

return Module
