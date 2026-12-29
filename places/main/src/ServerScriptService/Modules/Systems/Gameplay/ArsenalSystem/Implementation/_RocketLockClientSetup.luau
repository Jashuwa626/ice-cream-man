--!strict

const Players = game:GetService("Players")
const RunService = game:GetService("RunService")
const UserInputService = game:GetService("UserInputService")

const RocketAim = require("../SystemPackage/RocketAim")
const RunnerClientService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/RunnerSystem/SystemPackage/RunnerClientService"
)

type Reticle = { Gui: ScreenGui, Ring: Frame, Scale: UIScale, Dot: Frame, Strokes: { UIStroke } }

-- How far off the middle of the view a target can be. Thumbs aim roughly, so on a
-- phone anything on the screen counts.
const LOCK_ANGLES: { [Enum.PreferredInput]: number } = {
	-- A thumb on the fire button can't aim too, so anything in the open will do.
	[Enum.PreferredInput.Touch] = math.pi,
	[Enum.PreferredInput.Gamepad] = math.rad(24),
	[Enum.PreferredInput.KeyboardAndMouse] = math.rad(8),
}
-- Firing at something farther off than this turns the camera to it.
const TURN_ANGLE = math.rad(30)
const TURN_SECONDS = 0.6
const TURN_RESPONSE = 9
const LAUNCH_HEIGHT = 2 -- of the rocket over the middle of a runner
const RING_SIZE = 74
const LOCKED = Color3.fromRGB(255, 78, 78)
const LOADING = Color3.fromRGB(214, 206, 214)
const INK = Color3.fromRGB(40, 24, 34)
const SPIN_SPEED = 70
const GROW_RESPONSE = 14
const START_SCALE = 2

const AIMED_ACTIONS: { [string]: true? } = {
	FireRocket = true,
	DrawBow = true,
	WeaponBasic = true,
	WeaponHeavy = true,
	WeaponUltimate = true,
}

local Module = {}

local player = Players.LocalPlayer
local turnsUntil = 0
local locked: BasePart? = nil

local function build(): Reticle
	local gui = Instance.new("ScreenGui")
	gui.Name = "RocketLock"
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	gui.DisplayOrder = -1
	gui.Enabled = false
	local strokes: { UIStroke } = {}
	local ring = Instance.new("Frame")
	ring.Name = "Ring"
	ring.AnchorPoint = Vector2.new(0.5, 0.5)
	ring.Size = UDim2.fromOffset(RING_SIZE, RING_SIZE)
	ring.BackgroundTransparency = 1
	local scale = Instance.new("UIScale")
	scale.Parent = ring
	-- Dark under light, so it reads over the sky and over the road.
	for index, look in { { Color = INK, Width = 8 }, { Color = LOCKED, Width = 4 } } do
		local circle = Instance.new("Frame")
		circle.Size = UDim2.fromScale(1, 1)
		circle.BackgroundTransparency = 1
		circle.ZIndex = index
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0.5, 0)
		corner.Parent = circle
		local stroke = Instance.new("UIStroke")
		stroke.Color = look.Color
		stroke.Thickness = look.Width
		stroke.Parent = circle
		table.insert(strokes, stroke)
		circle.Parent = ring
	end
	for side = 0, 3 do
		local angle = side * math.pi / 2
		local tick = Instance.new("Frame")
		tick.Name = "Tick"
		tick.AnchorPoint = Vector2.new(0.5, 0.5)
		tick.Position = UDim2.fromScale(0.5 + math.cos(angle) * 0.5, 0.5 + math.sin(angle) * 0.5)
		tick.Size = UDim2.fromOffset(20, 6)
		tick.Rotation = math.deg(angle)
		tick.BorderSizePixel = 0
		tick.BackgroundColor3 = LOCKED
		tick.ZIndex = 3
		tick.Parent = ring
	end
	ring.Parent = gui
	local dot = Instance.new("Frame")
	dot.Name = "Dot"
	dot.AnchorPoint = Vector2.new(0.5, 0.5)
	dot.Position = UDim2.fromScale(0.5, 0.5)
	dot.Size = UDim2.fromOffset(8, 8)
	dot.BackgroundColor3 = Color3.new(1, 1, 1)
	local dotCorner = Instance.new("UICorner")
	dotCorner.CornerRadius = UDim.new(0.5, 0)
	dotCorner.Parent = dot
	local dotStroke = Instance.new("UIStroke")
	dotStroke.Color = INK
	dotStroke.Thickness = 2
	dotStroke.Parent = dot
	dot.Parent = gui
	gui.Parent = player:WaitForChild("PlayerGui")
	return { Gui = gui, Ring = ring, Scale = scale, Dot = dot, Strokes = strokes }
end

local function getLauncherRoot(): BasePart?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local isAiming = AIMED_ACTIONS[RunnerClientService:GetMainAction() or ""]
	return if isAiming and root and root:IsA("BasePart") then root else nil
end

local function getMuzzle(root: BasePart): Vector3
	return root.Position + Vector3.yAxis * LAUNCH_HEIGHT
end

local function findTarget(root: BasePart, camera: Camera): BasePart?
	local input = UserInputService.PreferredInput
	local look = camera.CFrame.LookVector
	if input == Enum.PreferredInput.KeyboardAndMouse then
		local mouse = UserInputService:GetMouseLocation()
		look = camera:ViewportPointToRay(mouse.X, mouse.Y).Direction
	end
	local visible: { BasePart } = {}
	for _, target in RocketAim.getTargets() do
		if RocketAim.canSee(getMuzzle(root), target) then
			table.insert(visible, target)
		end
	end
	return RocketAim.choose(camera.CFrame.Position, look, visible, LOCK_ANGLES[input], locked)
end

local function getAngle(camera: Camera, target: BasePart): number
	return camera.CFrame.LookVector:Angle(target.Position - camera.CFrame.Position)
end

local function turn(camera: Camera, target: BasePart, deltaTime: number)
	if os.clock() > turnsUntil then
		return
	end
	const goal = CFrame.lookAt(camera.CFrame.Position, target.Position)
	camera.CFrame = camera.CFrame:Lerp(goal, 1 - math.exp(-TURN_RESPONSE * deltaTime))
end

local function isLoading(): boolean
	local readyAt = player.Character and player.Character:GetAttribute("RocketReadyAt")
	return typeof(readyAt) == "number" and readyAt > workspace:GetServerTimeNow()
end

local function update(reticle: Reticle, deltaTime: number)
	local camera = workspace.CurrentCamera
	local root = getLauncherRoot()
	if not camera or not root or camera.CameraType == Enum.CameraType.Scriptable then
		locked = nil
		reticle.Gui.Enabled = false
		return
	end
	local target = findTarget(root, camera)
	if target ~= locked then
		locked = target
		reticle.Scale.Scale = START_SCALE
	end
	reticle.Gui.Enabled = true
	reticle.Ring.Visible = target ~= nil
	reticle.Dot.Visible = target == nil
		and UserInputService.PreferredInput ~= Enum.PreferredInput.KeyboardAndMouse
	if not target then
		return
	end
	turn(camera, target, deltaTime)
	local point = camera:WorldToViewportPoint(target.Position)
	reticle.Ring.Visible = point.Z > 0
	reticle.Ring.Position = UDim2.fromOffset(point.X, point.Y)
	reticle.Ring.Rotation = os.clock() * SPIN_SPEED % 360
	reticle.Scale.Scale += (1 - reticle.Scale.Scale) * (1 - math.exp(-GROW_RESPONSE * deltaTime))
	local color = if isLoading() then LOADING else LOCKED
	reticle.Strokes[2].Color = color
	for _, tick in reticle.Ring:GetChildren() do
		if tick.Name == "Tick" then
			(tick :: Frame).BackgroundColor3 = color
		end
	end
end

function Module:Start()
	RunnerClientService:SetAimAssist(function(action, root)
		if not AIMED_ACTIONS[action] or not locked or not locked.Parent then
			return nil
		end
		const hasTouch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
		if hasTouch and getAngle(workspace.CurrentCamera, locked) > TURN_ANGLE then
			turnsUntil = os.clock() + TURN_SECONDS
		end
		return (locked.Position - getMuzzle(root)).Unit
	end)
	task.spawn(function()
		local reticle = build()
		RunService:BindToRenderStep(
			"RocketLock",
			Enum.RenderPriority.Last.Value,
			function(deltaTime)
				update(reticle, deltaTime)
			end
		)
	end)
end

return Module
