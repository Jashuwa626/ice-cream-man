--!strict

const CollectionService = game:GetService("CollectionService")

const Shapes = require("@game/ServerScriptService/Modules/Utilities/Shapes")
const SuitBuilder = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/LoadoutSystem/SystemPackage/SuitBuilder"
)

const EYE_COLOR = Color3.fromRGB(24, 16, 22)

local Module = {}

local copies: { [string]: Model? } = {}

local function dress(model: Model)
	for name in model:GetAttributes() do
		model:SetAttribute(name, nil)
	end
	for _, descendant in model:GetDescendants() do
		-- The body under a suit is hidden, so the suit stays on.
		local isCarried = descendant:IsA("Model") and not descendant:HasTag(SuitBuilder.Tag)
		if isCarried or descendant:IsA("BaseScript") or descendant:IsA("Sound") then
			descendant:Destroy()
		elseif descendant:IsA("Motor6D") or descendant:IsA("AnimationConstraint") then
			(descendant :: any).Enabled = true
		elseif descendant:IsA("BasePart") then
			descendant.CanCollide = false
			descendant.CanQuery = false
			descendant.CanTouch = false
			descendant.LocalTransparencyModifier = 0
		end
	end
end

--[[
	Copies a runner, frozen and without anything they carry.
]]
function Module.copy(character: Model): Model?
	character.Archivable = true
	local model = character:Clone()
	dress(model)
	for _, tag in CollectionService:GetTags(model) do
		model:RemoveTag(tag)
	end
	model.Name = "Marcher"
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local root = model:FindFirstChild("HumanoidRootPart")
	if not humanoid or not root or not root:IsA("BasePart") then
		model:Destroy()
		return nil
	end
	humanoid.PlatformStand = false
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	root.Anchored = true
	model.PrimaryPart = root
	return model
end

--[[
	Remembers how one more runner of this round looks, because nothing is left of them
	once they are knocked out.
]]
function Module.rememberNext()
	for _, character in workspace:GetChildren() do
		if
			character:IsA("Model")
			and character:GetAttribute("IsRunner")
			and not copies[character.Name]
		then
			local humanoid = character:FindFirstChildOfClass("Humanoid")
			if humanoid and humanoid.Health > 0 and not humanoid.PlatformStand then
				copies[character.Name] = Module.copy(character)
				return
			end
		end
	end
end

function Module.getAll(): { Model }
	local all: { Model } = {}
	for _, model in copies do
		if model then
			table.insert(all, model)
		end
	end
	return all
end

function Module.clear()
	for _, model in copies do
		if model then
			model:Destroy()
		end
	end
	table.clear(copies)
end

--[[
	Returns how high a copy's middle is off the ground when it stands.
]]
function Module.getHeight(model: Model): number
	local humanoid = model:FindFirstChildOfClass("Humanoid") :: Humanoid
	local root = model.PrimaryPart :: BasePart
	return humanoid.HipHeight + root.Size.Y / 2
end

function Module.playTrack(model: Model, id: string, priority: Enum.AnimationPriority)
	local humanoid = model:FindFirstChildOfClass("Humanoid") :: Humanoid
	local animator = humanoid:FindFirstChildOfClass("Animator") or Instance.new("Animator")
	animator.Parent = humanoid
	local animation = Instance.new("Animation")
	animation.AnimationId = id
	local track = animator:LoadAnimation(animation)
	track.Looped = true
	track.Priority = priority
	track:Play()
end

--[[
	Turns a joint by the name of the part it moves, on either kind of body.
]]
function Module.turnJoint(model: Model, name: string, turn: CFrame)
	local joint = model:FindFirstChild(name, true)
	if joint and (joint:IsA("Motor6D") or joint:IsA("AnimationConstraint")) then
		(joint :: any).Transform = turn
	end
end

--[[
	Crosses out both eyes, like in a cartoon.
]]
function Module.crossEyes(model: Model)
	local head = model:FindFirstChild("Head")
	if not head or not head:IsA("BasePart") then
		return
	end
	local unit = head.Size.Y
	for _, side in { -1, 1 } do
		for _, tilt in { -1, 1 } do
			local bar = Shapes.block(
				"Eye",
				Vector3.new(unit * 0.32, unit * 0.075, 0.06),
				head.CFrame
					* CFrame.new(side * unit * 0.2, unit * 0.1, -head.Size.Z / 2 - 0.06)
					* CFrame.Angles(0, 0, tilt * math.pi / 4),
				EYE_COLOR,
				{ IsWelded = true }
			)
			Shapes.weld(bar, head)
			bar.Parent = model
		end
	end
end

return Module
