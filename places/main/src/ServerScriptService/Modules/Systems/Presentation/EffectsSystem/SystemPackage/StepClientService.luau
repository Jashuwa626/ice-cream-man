--!strict

const RunService = game:GetService("RunService")

const playSound = require("@game/ServerScriptService/Modules/Utilities/playSound")

const STRIDE = 5.5 -- studs between squishes
const GROUND_REACH = 4.4
const DUST_COLORS = ColorSequence.new(Color3.fromRGB(255, 236, 214), Color3.fromRGB(255, 214, 230))

type Walker = {
	LastPosition: Vector3,
	Traveled: number,
	IsGrounded: boolean,
	Dust: ParticleEmitter,
}

local Module = {}

local walkers: { [Model]: Walker? } = {}
local groundParams = RaycastParams.new()

local function createDust(root: BasePart): ParticleEmitter
	local attachment = Instance.new("Attachment")
	attachment.Position = Vector3.new(0, -2.8, 0.4)
	local dust = Instance.new("ParticleEmitter")
	dust.Texture = "rbxasset://textures/particles/smoke_main.dds"
	dust.Color = DUST_COLORS
	dust.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.3),
		NumberSequenceKeypoint.new(0.3, 1.3),
		NumberSequenceKeypoint.new(1, 0),
	})
	dust.Transparency = NumberSequence.new(0.35, 1)
	dust.Lifetime = NumberRange.new(0.35, 0.6)
	dust.Speed = NumberRange.new(1.5, 3.5)
	dust.SpreadAngle = Vector2.new(70, 70)
	dust.Rate = 0
	dust.Parent = attachment
	attachment.Parent = root
	return dust
end

-- Roblox's own footstep and jump sounds would play over the squishy ones.
local function muteDefaultSounds(root: BasePart)
	for _, name in { "Running", "Jumping", "Landing", "GettingUp" } do
		local sound = root:FindFirstChild(name)
		if sound and sound:IsA("Sound") then
			sound.Volume = 0
		end
	end
end

local function updateWalker(character: Model, root: BasePart)
	local walker = walkers[character]
	if not walker then
		walkers[character] = {
			LastPosition = root.Position,
			Traveled = 0,
			IsGrounded = true,
			Dust = createDust(root),
		}
		return
	end
	local position = root.Position
	local isGrounded = workspace:Raycast(position, Vector3.yAxis * -GROUND_REACH, groundParams)
		~= nil
	if walker.IsGrounded and not isGrounded and root.AssemblyLinearVelocity.Y > 8 then
		playSound("Jump", root)
		walker.Dust:Emit(6)
	elseif isGrounded and not walker.IsGrounded then
		playSound("Land", root)
		walker.Dust:Emit(10)
		walker.Traveled = 0
	elseif isGrounded then
		walker.Traveled += ((position - walker.LastPosition) * Vector3.new(1, 0, 1)).Magnitude
		if walker.Traveled > STRIDE then
			walker.Traveled = 0
			playSound("Step", root)
			walker.Dust:Emit(3)
		end
	end
	walker.IsGrounded = isGrounded
	walker.LastPosition = position
end

local function update()
	local hill = workspace:FindFirstChild("Hill")
	if not hill then
		return
	end
	groundParams.FilterDescendantsInstances = { hill }
	for _, character in workspace:GetChildren() do
		if character:IsA("Model") and character:GetAttribute("IsRunner") then
			local root = character:FindFirstChild("HumanoidRootPart")
			if root and root:IsA("BasePart") then
				muteDefaultSounds(root)
				updateWalker(character, root)
			end
		end
	end
	for character in walkers do
		if not character.Parent then
			walkers[character] = nil
		end
	end
end

function Module:Init()
	groundParams.FilterType = Enum.RaycastFilterType.Include
	groundParams.RespectCanCollide = true
	local sinceUpdate = 0
	RunService.Heartbeat:Connect(function(deltaTime: number)
		sinceUpdate += deltaTime
		if sinceUpdate > 0.06 then
			sinceUpdate = 0
			update()
		end
	end)
end

return Module
