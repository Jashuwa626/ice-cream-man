--!strict

const RunService = game:GetService("RunService")

const BoxModelBuilder = require("./BoxModelBuilder")
const BoxScene = require("./BoxScene")
const Shapes = require("@game/ServerScriptService/Modules/Utilities/Shapes")
const playSound = require("@game/ServerScriptService/Modules/Utilities/playSound")

export type SceneOptions = {
	Character: Model,
	Stance: CFrame, -- of the character's middle
	Height: number, -- of that middle above the floor
	Color: Color3, -- of the prize
	Grade: number, -- from 1 for the most common prize up
	Camera: ("None" | "Cut" | "Glide")?,
}
type Joint = { Motor: Motor6D, Rest: CFrame }
type Scene = {
	Options: SceneOptions,
	StartedAt: number,
	Joints: { [string]: Joint },
	Box: BoxModelBuilder.Box,
	Orb: Model?,
	NextCue: number,
	View: CFrame?,
}
type Cue = { At: number, Sound: string }

const CAMERA_STEP = "BoxCamera"
const BLEND_SECONDS = 0.25
const LID_ANGLE = math.rad(115)
const SPARKLE = "rbxasset://textures/particles/sparkles_main.dds"
const GOLD = Color3.fromRGB(255, 214, 90)
const VIEW_SHARE = 4 -- how fast the camera glides, as a response rate

const CUES: { Cue } = {
	{ At = 0, Sound = "Pop" },
	{ At = BoxScene.LandSeconds, Sound = "Land" },
	{ At = BoxScene.OpenSeconds, Sound = "Squeak" },
	{ At = BoxScene.DigSeconds, Sound = "Rustle" },
	{ At = BoxScene.DigSeconds + 0.6, Sound = "Rustle" },
	{ At = BoxScene.FallSeconds, Sound = "PetBoing" },
	{ At = BoxScene.FallSeconds + 0.4, Sound = "Rustle" },
	{ At = BoxScene.RevealSeconds, Sound = "Twinkle" },
}

local Module = {}

local scenes: { [Model]: Scene } = {}
local cameraScene: Scene? = nil

-- Newer avatars have AnimationConstraints, which are posed the same way as a
-- Motor6D.
local function findJoints(character: Model): { [string]: Joint }
	local joints: { [string]: Joint } = {}
	for _, instance in character:GetDescendants() do
		if instance:IsA("Motor6D") then
			joints[instance.Name] = { Motor = instance, Rest = instance.C0.Rotation }
		elseif instance:IsA("AnimationConstraint") then
			local attachment = instance.Attachment0
			joints[instance.Name] = {
				Motor = instance :: any,
				Rest = if attachment then attachment.CFrame.Rotation else CFrame.identity,
			}
		end
	end
	return joints
end

local function poseCharacter(scene: Scene, seconds: number)
	local pose = BoxScene.getPose(seconds)
	local weight = math.clamp(math.min(seconds, BoxScene.Seconds - seconds) / BLEND_SECONDS, 0, 1)
	local size = scene.Options.Height / 3
	local function turn(
		name: string,
		pitch: number,
		roll: number?,
		twist: number?,
		offset: Vector3?
	)
		local joint = scene.Joints[name]
		if joint then
			local target = CFrame.Angles(math.rad(pitch), 0, math.rad(roll or 0))
					* CFrame.Angles(0, math.rad(twist or 0), 0)
				+ (offset or Vector3.zero) * size
			-- The pose turns about the body's axes, and a joint about its own.
			local rest = joint.Rest
			joint.Motor.Transform =
				joint.Motor.Transform:Lerp(rest:Inverse() * target * rest, weight)
		end
	end
	local isDigging = seconds > BoxScene.DigSeconds and seconds < BoxScene.PullSeconds
	local isFalling = seconds > BoxScene.FallSeconds and seconds < BoxScene.PullSeconds
	local dig = if isDigging then math.sin(seconds * 13) else 0
	local kick = if isFalling then math.sin(seconds * 17) * 24 else 0
	turn("Root", pose.Lean, dig * 3, 0, Vector3.new(pose.Side, pose.Rise, pose.Reach))
	turn("Waist", pose.Waist, 0, pose.Twist + dig * 5)
	turn("Neck", pose.Neck)
	turn("RightShoulder", pose.RightShoulder + dig * 9, dig * 4 - pose.Twist * 0.2)
	turn("RightElbow", pose.RightElbow + math.abs(dig) * 14)
	turn("RightWrist", 0)
	turn("LeftShoulder", pose.LeftShoulder)
	turn("LeftElbow", pose.LeftElbow)
	turn("LeftWrist", 0)
	turn("RightHip", pose.Hip + kick)
	turn("LeftHip", pose.Hip - kick)
	turn("RightKnee", pose.Knee + kick * 0.6)
	turn("LeftKnee", pose.Knee - kick * 0.6)
	-- Feet stay flat while the legs bend.
	local ankle = if isFalling then 0 else -(pose.Lean + pose.Hip + pose.Knee)
	turn("RightAnkle", ankle)
	turn("LeftAnkle", ankle)
end

local function placeBox(scene: Scene, seconds: number)
	local options = scene.Options
	local floor = BoxScene.getFloorSpot(options.Stance, options.Height)
	local held = options.Stance * CFrame.new(0, 0.1 - BoxModelBuilder.Size / 2, -2.45)
	local down = math.clamp((seconds - 0.45) / (BoxScene.LandSeconds - 0.45), 0, 1)
	local spot = held:Lerp(floor, down * down)
	local open = math.clamp((seconds - BoxScene.OpenSeconds) / 0.3, 0, 1)
	-- The lid swings past its stop once and settles.
	local swing = LID_ANGLE * open
		+ math.sin(math.max(seconds - BoxScene.OpenSeconds, 0) * 14)
			* math.exp(-math.max(seconds - BoxScene.OpenSeconds, 0) * 4)
			* 0.25
			* open
	if seconds > BoxScene.DigSeconds and seconds < BoxScene.PullSeconds then
		local rock = math.sin(seconds * 13) * 0.035
		spot *= CFrame.Angles(0, rock, rock)
	end
	BoxModelBuilder.place(scene.Box, spot, swing)
end

local function addSparkles(parent: BasePart, color: Color3, rate: number, size: number)
	local sparkles = Instance.new("ParticleEmitter")
	sparkles.Texture = SPARKLE
	sparkles.Color = ColorSequence.new(color)
	sparkles.LightEmission = 0.7
	sparkles.Rate = rate
	sparkles.Lifetime = NumberRange.new(0.5, 1.1)
	sparkles.Speed = NumberRange.new(2, 5)
	sparkles.SpreadAngle = Vector2.new(180, 180)
	sparkles.Size = NumberSequence.new(size, 0)
	sparkles.Parent = parent
	return sparkles
end

local function buildOrb(options: SceneOptions): Model
	local orb = Instance.new("Model")
	orb.Name = "PrizeOrb"
	local neon = { Material = Enum.Material.Neon }
	local core = Shapes.block("Core", Vector3.one * 0.95, CFrame.identity, options.Color, neon)
	core.Shape = Enum.PartType.Ball
	core.Parent = orb
	orb.PrimaryPart = core
	local halo = Shapes.block("Halo", Vector3.one * 1.45, CFrame.identity, options.Color, {
		Material = Enum.Material.ForceField,
	})
	halo.Shape = Enum.PartType.Ball
	halo.Parent = orb
	local shine = Shapes.block("Shine", Vector3.one * 1.9, CFrame.identity, options.Color, {
		Material = Enum.Material.Neon,
		Transparency = 0.8,
	})
	shine.Shape = Enum.PartType.Ball
	shine.Parent = orb
	local light = Instance.new("PointLight")
	light.Color = options.Color
	light.Brightness = 0.6 + options.Grade * 0.25
	light.Range = 9 + options.Grade * 2
	light.Parent = core
	addSparkles(core, options.Color, 10 + options.Grade * 9, 0.35 + options.Grade * 0.06)
	orb.Parent = workspace
	return orb
end

local function updateOrb(scene: Scene, seconds: number)
	local hand = scene.Options.Character:FindFirstChild("RightHand")
	if seconds < BoxScene.PullSeconds or not hand or not hand:IsA("BasePart") then
		return
	end
	local orb = scene.Orb
	if not orb then
		orb = buildOrb(scene.Options)
		scene.Orb = orb
	end
	local reach = hand.Size.Y / 2 + 0.55
	local bob = math.sin(seconds * 5) * 0.05
	(orb :: Model):PivotTo(hand.CFrame * CFrame.new(0, -reach - bob, 0))
end

local function moveCamera(deltaTime: number)
	local scene = cameraScene
	local camera = workspace.CurrentCamera
	if not scene or not camera then
		return
	end
	local seconds = os.clock() - scene.StartedAt
	local stance = scene.Options.Stance
	local eye = Vector3.new(6.4, 3, -6.6)
	local target = Vector3.new(0, -0.7, -1.3)
	if seconds > BoxScene.RevealSeconds - 0.4 then
		-- From the side, so the open lid does not hide the prize or its winner.
		eye, target = Vector3.new(7.4, 1.8, -4.8), Vector3.new(0, -0.9, -0.9)
	elseif seconds > BoxScene.DigSeconds then
		eye, target = Vector3.new(5.6, 3.4, -4.2), Vector3.new(0, -1, -1.6)
	end
	local goal = CFrame.lookAt(stance * eye, stance * target)
	local view = scene.View or camera.CFrame
	view = if scene.Options.Camera == "Cut"
		then goal
		else view:Lerp(goal, 1 - math.exp(-VIEW_SHARE * deltaTime))
	scene.View = view
	camera.CameraType = Enum.CameraType.Scriptable
	camera.CFrame = view
end

local function stop(scene: Scene)
	scenes[scene.Options.Character] = nil
	for _, joint in scene.Joints do
		joint.Motor.Transform = CFrame.identity
	end
	playSound("Pop", scene.Box.Glow.Position)
	scene.Box.Model:Destroy()
	if scene.Orb then
		scene.Orb:Destroy()
	end
	if cameraScene == scene then
		cameraScene = nil
		RunService:UnbindFromRenderStep(CAMERA_STEP)
		workspace.CurrentCamera.CameraType = Enum.CameraType.Custom
	end
end

local function update()
	local now = os.clock()
	for character, scene in scenes do
		local seconds = now - scene.StartedAt
		if seconds >= BoxScene.Seconds or not character:IsDescendantOf(workspace) then
			stop(scene)
			continue
		end
		poseCharacter(scene, seconds)
		placeBox(scene, seconds)
		local cue = CUES[scene.NextCue]
		if cue and seconds >= cue.At then
			scene.NextCue += 1
			playSound(cue.Sound, scene.Box.Glow)
			if cue.Sound == "Squeak" then
				local light = Instance.new("PointLight")
				light.Color = GOLD
				light.Brightness = 1.2
				light.Range = 7
				light.Parent = scene.Box.Glow
				addSparkles(scene.Box.Glow, GOLD, 14, 0.4)
			end
		end
	end
end

--[[
	Shows a character opening a box, from setting it down to holding up the prize.
]]
function Module:Play(options: SceneOptions)
	Module:Stop(options.Character)
	local box = BoxModelBuilder.build()
	local scene: Scene = {
		Options = options,
		StartedAt = os.clock(),
		Joints = findJoints(options.Character),
		Box = box,
		NextCue = 1,
	}
	placeBox(scene, 0)
	box.Model.Parent = workspace
	scenes[options.Character] = scene
	if options.Camera and options.Camera ~= "None" then
		cameraScene = scene
		RunService:BindToRenderStep(CAMERA_STEP, Enum.RenderPriority.Camera.Value + 3, moveCamera)
	end
end

--[[
	Ends a character's scene early.
]]
function Module:Stop(character: Model)
	local scene = scenes[character]
	if scene then
		stop(scene)
	end
end

function Module:Init()
	-- Animations write their poses before this event, so the scene goes on top.
	RunService.PreSimulation:Connect(update)
	-- The hand only has its new place once the frame's poses are applied.
	RunService.PreRender:Connect(function()
		for _, scene in scenes do
			updateOrb(scene, os.clock() - scene.StartedAt)
		end
	end)
end

return Module
