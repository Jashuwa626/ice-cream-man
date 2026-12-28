--!strict

const FOLDER_NAME = "Ragdoll"
const JOINT_ANGLE = 65
const TWIST_ANGLE = 25
const COLLIDER_SHARE = 0.65
-- A humanoid dies without its neck, and the root carries the camera.
const KEPT_JOINTS = { Neck = true, Root = true, RootJoint = true, Waist = true }

local Module = {}

local function addSocket(from: Attachment, to: Attachment, folder: Folder)
	local socket = Instance.new("BallSocketConstraint")
	socket.Attachment0 = from
	socket.Attachment1 = to
	socket.LimitsEnabled = true
	socket.UpperAngle = JOINT_ANGLE
	socket.TwistLimitsEnabled = true
	socket.TwistLowerAngle = -TWIST_ANGLE
	socket.TwistUpperAngle = TWIST_ANGLE
	socket.Parent = folder
end

-- Humanoids turn off collisions on limbs, so each gets a hidden part that keeps
-- it above the ground.
local function addCollider(limb: BasePart, folder: Folder)
	local collider = Instance.new("Part")
	collider.Name = "Collider"
	collider.Size = limb.Size * COLLIDER_SHARE
	collider.CFrame = limb.CFrame
	collider.Transparency = 1
	collider.Massless = true
	collider.CanTouch = false
	collider.CanQuery = false
	collider.CollisionGroup = limb.CollisionGroup
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = limb
	weld.Part1 = collider
	weld.Parent = collider
	collider.Parent = folder
end

local function addAttachment(part: BasePart, cframe: CFrame, folder: Folder): Attachment
	local attachment = Instance.new("Attachment")
	attachment.Name = "RagdollJoint"
	attachment.CFrame = cframe
	attachment.Parent = part
	-- The folder keeps track of what to clear away.
	local link = Instance.new("ObjectValue")
	link.Value = attachment
	link.Parent = folder
	return attachment
end

local function getJoints(character: Model): { Motor6D | AnimationConstraint }
	local joints: { Motor6D | AnimationConstraint } = {}
	for _, descendant in character:GetDescendants() do
		if KEPT_JOINTS[descendant.Name] then
			continue
		end
		-- Newer avatars have AnimationConstraints where older ones have Motor6Ds.
		if descendant:IsA("Motor6D") or descendant:IsA("AnimationConstraint") then
			table.insert(joints, descendant)
		end
	end
	return joints
end

local function setJointsEnabled(character: Model, isEnabled: boolean)
	for _, joint in getJoints(character) do
		-- Luau can't write a property through a union of classes.
		(joint :: any).Enabled = isEnabled
	end
end

--[[
	Lets a character's arms and legs hang loose until stop.
]]
function Module.start(character: Model)
	if character:FindFirstChild(FOLDER_NAME) then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = FOLDER_NAME
	for _, joint in getJoints(character) do
		if joint:IsA("Motor6D") then
			local from = joint.Part0
			local to = joint.Part1
			if from and to then
				addSocket(
					addAttachment(from, joint.C0, folder),
					addAttachment(to, joint.C1, folder),
					folder
				)
				addCollider(to, folder)
			end
		else
			local from = joint.Attachment0
			local to = joint.Attachment1
			if from and to then
				addSocket(from, to, folder)
				if to.Parent and to.Parent:IsA("BasePart") then
					addCollider(to.Parent, folder)
				end
			end
		end
	end
	folder.Parent = character
	setJointsEnabled(character, false)
end

--[[
	Pulls a character's limbs back together. Does nothing to one already whole.
]]
function Module.stop(character: Model)
	local folder = character:FindFirstChild(FOLDER_NAME)
	if not folder then
		return
	end
	setJointsEnabled(character, true)
	for _, link in folder:GetChildren() do
		if link:IsA("ObjectValue") and link.Value then
			link.Value:Destroy()
		end
	end
	folder:Destroy()
end

return Module
