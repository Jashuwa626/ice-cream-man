--!strict

const ReplicatedStorage = game:GetService("ReplicatedStorage")

const Shapes = require("@game/ServerScriptService/Modules/Utilities/Shapes")

const SKIN = Color3.fromRGB(242, 196, 158)
const BLACK = Color3.fromRGB(34, 32, 40)
-- Of the figure tools/suit/build.py makes the suit for, which has the middle of its
-- upper torso here.
const TORSO_HEIGHT = 1.6
const HEAD_HEIGHT = 1.2
const TORSO_MIDDLE = Vector3.new(0, 0.2, 0)
const SMALLEST_SCALE = 0.7
const LARGEST_SCALE = 1.35
-- Holds the arms out over the belly.
const ARM_SPREAD = 0.5
const ARM_LEAN = math.rad(32)
-- Where the arms of the suit start, by how far down an arm each bone is.
const ARM_BONES = { { Name = "Arm", Down = -0.35 }, { Name = "Forearm", Down = -1.3 } }
-- The suit is the body, so what it stands in for is hidden. Hands and feet stay.
const HIDDEN_LIMBS = {
	"UpperTorso",
	"LowerTorso",
	"LeftUpperArm",
	"LeftLowerArm",
	"RightUpperArm",
	"RightLowerArm",
	"LeftUpperLeg",
	"LeftLowerLeg",
	"RightUpperLeg",
	"RightLowerLeg",
}

type Limb = { Size: Vector3, At: CFrame }

-- What the suit leaves bare, for one on show without a player.
const DISPLAY_LIMBS: { [string]: Limb } = {
	Head = { Size = Vector3.new(1.15, 1.2, 1.15), At = CFrame.new(0, 1.6, 0) },
}

local function getShoulder(side: string): CFrame
	local out = if side == "Left" then -1 else 1
	return CFrame.new(out * (1 + ARM_SPREAD), 0.65, 0) * CFrame.Angles(0, 0, out * ARM_LEAN)
end

for _, side in { "Left", "Right" } do
	const out = if side == "Left" then -1 else 1
	const shoulder = getShoulder(side)
	DISPLAY_LIMBS[side .. "Hand"] =
		{ Size = Vector3.new(0.75, 0.6, 0.75), At = shoulder * CFrame.new(out * 0.4, -2.05, 0) }
	DISPLAY_LIMBS[side .. "Foot"] =
		{ Size = Vector3.new(0.95, 0.45, 1.4), At = CFrame.new(out * 0.6, -3.1, -0.15) }
end

-- The suit is made for limbs with their middles at these bones.
const LIMB_BY_BONE: { [string]: string } = {
	Hips = "LowerTorso",
	Chest = "UpperTorso",
	LeftArm = "LeftUpperArm",
	LeftForearm = "LeftLowerArm",
	LeftThigh = "LeftUpperLeg",
	LeftShin = "LeftLowerLeg",
	RightArm = "RightUpperArm",
	RightForearm = "RightLowerArm",
	RightThigh = "RightUpperLeg",
	RightShin = "RightLowerLeg",
}

local Module = {
	-- Which limb moves each bone.
	LimbByBone = LIMB_BY_BONE,
	-- On every suit, for the clients that move it.
	Tag = "SumoSuit",
	-- How long a suit that took a hit squashes and springs back before it pops.
	PopSeconds = 0.45,
}

local function addMesh(name: string, model: Model, scale: number): MeshPart?
	local models = ReplicatedStorage:FindFirstChild("SuitModels")
	local template = models and models:FindFirstChild(name)
	if not template or not template:IsA("MeshPart") then
		return nil
	end
	local part = template:Clone()
	part.Size *= scale
	for _, bone in part:GetChildren() do
		if bone:IsA("Bone") then
			bone.CFrame = bone.CFrame.Rotation + bone.Position * scale
		end
	end
	part.Parent = model
	return part
end

-- Moves an arm's joint outward. Newer avatars hang the arm from an attachment
-- in place of a Motor6D.
local function spreadArm(character: Model, side: string, scale: number): (() -> ())?
	local arm = character:FindFirstChild(side .. "UpperArm")
	local joint = arm and arm:FindFirstChild(side .. "Shoulder")
	local out = if side == "Left" then -1 else 1
	local move = CFrame.new(out * ARM_SPREAD * scale, 0, 0) * CFrame.Angles(0, 0, out * ARM_LEAN)
	if joint and joint:IsA("Motor6D") then
		local before = joint.C0
		joint.C0 = CFrame.new(before.Position) * move * before.Rotation
		return function()
			joint.C0 = before
		end
	end
	local holder = if joint and joint:IsA("AnimationConstraint") then joint.Attachment0 else nil
	if holder then
		local before = holder.CFrame
		holder.CFrame = CFrame.new(before.Position) * move * before.Rotation
		return function()
			holder.CFrame = before
		end
	end
	return nil
end

-- The body under the suit, and hair, hats and clothes that would poke out of it.
local function hideAvatar(character: Model): () -> ()
	local shownAs: { [BasePart]: number } = {}
	local function hide(part: Instance?)
		if part and part:IsA("BasePart") then
			shownAs[part] = part.Transparency
			part.Transparency = 1
		end
	end
	for _, name in HIDDEN_LIMBS do
		hide(character:FindFirstChild(name))
	end
	for _, child in character:GetChildren() do
		if child:IsA("Accessory") and child.AccessoryType ~= Enum.AccessoryType.Face then
			hide(child:FindFirstChild("Handle"))
		end
	end
	return function()
		for part, transparency in shownAs do
			part.Transparency = transparency
		end
	end
end

--[[
	Puts the sumo suit on a character. Returns what takes it off again, or nil
	for a character without a body to put it on.
]]
function Module.wear(character: Model): (() -> ())?
	local torso = character:FindFirstChild("UpperTorso")
	local head = character:FindFirstChild("Head")
	if not torso or not torso:IsA("BasePart") or not head or not head:IsA("BasePart") then
		return nil
	end
	local scale = math.clamp(torso.Size.Y / TORSO_HEIGHT, SMALLEST_SCALE, LARGEST_SCALE)
	local headScale = head.Size.Y / HEAD_HEIGHT
	local model = Instance.new("Model")
	model.Name = "SumoSuit"
	model:SetAttribute("Scale", scale)
	local body = addMesh("Body", model, scale)
	local hair = addMesh("Hair", model, headScale)
	if not body or not hair then
		model:Destroy()
		return nil
	end
	body.Color = head.Color
	body.CFrame = torso.CFrame
		* CFrame.new(((body:GetAttribute("Middle") :: Vector3) - TORSO_MIDDLE) * scale)
	hair.CFrame = head.CFrame * CFrame.new((hair:GetAttribute("Middle") :: Vector3) * headScale)
	Shapes.weld(body, torso)
	Shapes.weld(hair, head)
	local undo: { () -> () } = { hideAvatar(character) }
	for _, side in { "Left", "Right" } do
		local lower = spreadArm(character, side, scale)
		if lower then
			table.insert(undo, lower)
		end
	end
	model:AddTag(Module.Tag)
	model.Parent = character
	return function()
		model:Destroy()
		for _, restore in undo do
			restore()
		end
	end
end

--[[
	Bends the suit to the limbs under it once, for a character that is only a picture.
]]
function Module.settle(character: Model)
	local model = character:FindFirstChild("SumoSuit")
	local body = model and model:FindFirstChild("Body")
	if not body or not body:IsA("MeshPart") then
		return
	end
	for boneName, limbName in LIMB_BY_BONE do
		local bone = body:FindFirstChild(boneName)
		local limb = character:FindFirstChild(limbName)
		if bone and bone:IsA("Bone") and limb and limb:IsA("BasePart") then
			bone.CFrame = body.CFrame:ToObjectSpace(limb.CFrame)
		end
	end
end

-- The suit is made with its arms held up, and no limbs move them on a plain figure.
local function lowerArms(body: MeshPart)
	for _, side in { "Left", "Right" } do
		for _, entry in ARM_BONES do
			local bone = body:FindFirstChild(side .. entry.Name)
			if bone and bone:IsA("Bone") then
				local out = if side == "Left" then -1 else 1
				bone.CFrame = body.CFrame:ToObjectSpace(
					getShoulder(side) * CFrame.new(out * 0.4, entry.Down, 0)
				)
			end
		end
	end
end

--[[
	Builds the suit on a plain figure, to stand still on show.
]]
function Module.buildDisplay(): Model
	local model = Instance.new("Model")
	model.Name = "SumoSuitDisplay"
	local root = Shapes.block("Root", Vector3.one, CFrame.identity, SKIN, { Transparency = 1 })
	root.Parent = model
	model.PrimaryPart = root
	for name, limb in DISPLAY_LIMBS do
		local part: Part
		if name == "Head" then
			part = Shapes.block(name, limb.Size, limb.At, SKIN, { IsWelded = true })
			local mesh = Instance.new("SpecialMesh")
			mesh.MeshType = Enum.MeshType.Head
			mesh.Scale = Vector3.one * 1.06
			mesh.Parent = part
		else
			part = Shapes.puff(name, limb.Size, limb.At, SKIN, { IsWelded = true })
		end
		Shapes.weld(part, root)
		part.Parent = model
	end
	local head = model:FindFirstChild("Head") :: BasePart
	for _, name in { "Body", "Hair" } do
		local part = addMesh(name, model, 1)
		if part then
			local origin = if name == "Hair" then head.Position else Vector3.zero
			part.CFrame = CFrame.new(origin + part:GetAttribute("Middle") :: Vector3)
			if name == "Body" then
				part.Color = SKIN
				lowerArms(part)
			end
			Shapes.weld(part, root)
		end
	end
	for _, side in { -1, 1 } do
		local eye = head.CFrame
			* CFrame.new(side * 0.22, 0.02, -0.58)
			* CFrame.Angles(0, -side * 0.34, 0)
		local part =
			Shapes.block("Eye", Vector3.new(0.13, 0.24, 0.06), eye, BLACK, { IsWelded = true })
		Shapes.weld(part, head)
		part.Parent = model
	end
	return model
end

return Module
