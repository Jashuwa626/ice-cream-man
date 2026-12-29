--!strict

const Players = game:GetService("Players")
const RunService = game:GetService("RunService")
const UserInputService = game:GetService("UserInputService")

const RocketAim = require("../SystemPackage/RocketAim")
const RunnerClientService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/RunnerSystem/SystemPackage/RunnerClientService"
)

type Reticle = { Gui: ScreenGui, Ring: Frame, Line: UIStroke }

-- From the middle of the view to the edge of the cone. A mouse aims well enough on
-- its own, so it gets no help at all.
const CONE_ANGLES: { [Enum.PreferredInput]: number? } = {
	[Enum.PreferredInput.Touch] = math.rad(14),
	[Enum.PreferredInput.Gamepad] = math.rad(8),
}
const SHOT_SPEED = 150 -- about what every weapon has, to lead a moving truck by
const LAUNCH_HEIGHT = 2 -- of the shot over the middle of a runner
const READY = Color3.fromRGB(255, 78, 78)
const IDLE = Color3.fromRGB(255, 255, 255)
const INK = Color3.fromRGB(40, 24, 34)

const AIMED_ACTIONS: { [string]: true? } = {
	FireRocket = true,
	DrawBow = true,
	WeaponBasic = true,
	WeaponHeavy = true,
	WeaponUltimate = true,
}

local Module = {}

local player = Players.LocalPlayer

local function addCorner(frame: Frame)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = frame
end

local function build(): Reticle
	local gui = Instance.new("ScreenGui")
	gui.Name = "AimCone"
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	gui.DisplayOrder = -1
	gui.Enabled = false
	local ring = Instance.new("Frame")
	ring.Name = "Ring"
	ring.AnchorPoint = Vector2.new(0.5, 0.5)
	ring.Position = UDim2.fromScale(0.5, 0.5)
	ring.BackgroundTransparency = 1
	addCorner(ring)
	local line = Instance.new("UIStroke")
	line.Thickness = 2
	line.Parent = ring
	ring.Parent = gui
	local dot = Instance.new("Frame")
	dot.Name = "Dot"
	dot.AnchorPoint = Vector2.new(0.5, 0.5)
	dot.Position = UDim2.fromScale(0.5, 0.5)
	dot.Size = UDim2.fromOffset(8, 8)
	dot.BackgroundColor3 = IDLE
	addCorner(dot)
	local edge = Instance.new("UIStroke")
	edge.Color = INK
	edge.Thickness = 2
	edge.Parent = dot
	dot.Parent = gui
	gui.Parent = player:WaitForChild("PlayerGui")
	return { Gui = gui, Ring = ring, Line = line }
end

local function getMuzzle(root: BasePart): Vector3
	return root.Position + Vector3.yAxis * LAUNCH_HEIGHT
end

-- Looked up at the moment of the shot, and never held on to.
local function findTarget(root: BasePart, camera: Camera, angle: number): BasePart?
	local visible: { BasePart } = {}
	for _, target in RocketAim.getTargets() do
		if RocketAim.canSee(getMuzzle(root), target) then
			table.insert(visible, target)
		end
	end
	return RocketAim.choose(camera.CFrame.Position, camera.CFrame.LookVector, visible, angle)
end

local function getAimingRoot(): BasePart?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local isAiming = AIMED_ACTIONS[RunnerClientService:GetMainAction() or ""]
	return if isAiming and root and root:IsA("BasePart") then root else nil
end

local function update(reticle: Reticle)
	local camera = workspace.CurrentCamera
	local root = getAimingRoot()
	local angle = CONE_ANGLES[UserInputService.PreferredInput]
	if not camera or not root or not angle or camera.CameraType == Enum.CameraType.Scriptable then
		reticle.Gui.Enabled = false
		return
	end
	reticle.Gui.Enabled = true
	local share = math.tan(angle) / math.tan(math.rad(camera.FieldOfView) / 2)
	local width = camera.ViewportSize.Y * share
	reticle.Ring.Size = UDim2.fromOffset(width, width)
	local isReady = findTarget(root, camera, angle) ~= nil
	reticle.Line.Color = if isReady then READY else IDLE
	reticle.Line.Transparency = if isReady then 0.25 else 0.7
end

function Module:Start()
	RunnerClientService:SetAimAssist(function(action, root)
		local camera = workspace.CurrentCamera
		local angle = CONE_ANGLES[UserInputService.PreferredInput]
		if not AIMED_ACTIONS[action] or not camera or not angle then
			return nil
		end
		local target = findTarget(root, camera, angle)
		return if target
			then RocketAim.lead(
				getMuzzle(root),
				target.Position,
				target.AssemblyLinearVelocity,
				SHOT_SPEED
			)
			else nil
	end)
	task.spawn(function()
		local reticle = build()
		RunService:BindToRenderStep("AimCone", Enum.RenderPriority.Last.Value, function()
			update(reticle)
		end)
	end)
end

return Module
