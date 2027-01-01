--!strict

const Players = game:GetService("Players")
const RunService = game:GetService("RunService")
const UserInputService = game:GetService("UserInputService")

const RocketAim = require("../SystemPackage/RocketAim")
const ShotMarker = require("../SystemPackage/ShotMarker")
const ShotRules = require("./_ShotRules")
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
const ON_TARGET = 0.5 -- studs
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

local function getMuzzle(root: BasePart, shot: ShotRules.Shot): Vector3
	return root.Position + Vector3.yAxis * shot.MuzzleHeight
end

-- Looked up at the moment of the shot, and never held on to.
local function findTarget(muzzle: Vector3, camera: Camera, angle: number): BasePart?
	local visible: { BasePart } = {}
	for _, target in RocketAim.getTargets() do
		if RocketAim.canSee(muzzle, target) then
			table.insert(visible, target)
		end
	end
	return RocketAim.choose(camera.CFrame.Position, camera.CFrame.LookVector, visible, angle)
end

-- Whoever already points at a part of the target hits what they point at. Otherwise the
-- help would pull every shot at a boss's head down to its belly.
local function getGoal(target: BasePart): Vector3
	local point = RunnerClientService:GetAimPoint()
	if point and target.Parent then
		for _, part in target.Parent:GetChildren() do
			if part.Name == target.Name and part:IsA("BasePart") then
				if (part:GetClosestPointOnSurface(point) - point).Magnitude < ON_TARGET then
					return point
				end
			end
		end
	end
	return target.Position
end

local function lead(muzzle: Vector3, target: BasePart, shot: ShotRules.Shot): Vector3
	return RocketAim.lead(muzzle, getGoal(target), target.AssemblyLinearVelocity, shot.Speed)
end

local function canShoot(character: Model, shot: ShotRules.Shot): boolean
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local readyAt = if shot.ReadyAttribute then character:GetAttribute(shot.ReadyAttribute) else nil
	return humanoid ~= nil
		and not humanoid.PlatformStand
		and (typeof(readyAt) ~= "number" or readyAt <= workspace:GetServerTimeNow())
end

-- Only thumbs get it. A mouse or a stick already shows where it points.
local function placeMarker(
	marker: ShotMarker.Marker,
	character: Model,
	muzzle: Vector3,
	shot: ShotRules.Shot,
	target: BasePart?
)
	local aim = if target then lead(muzzle, target, shot) else RunnerClientService:GetOwnAim()
	local isShown = UserInputService.PreferredInput == Enum.PreferredInput.Touch
		and canShoot(character, shot)
	local hit = if aim and isShown then ShotRules.findHit(shot, muzzle, aim, target) else nil
	if hit then
		ShotMarker.show(marker, hit.Position, hit.Normal, shot.Radius, hit.IsOnTarget)
	else
		ShotMarker.hide(marker)
	end
end

local function update(reticle: Reticle, marker: ShotMarker.Marker)
	local camera = workspace.CurrentCamera
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local action = RunnerClientService:GetAimedAction()
	local shot = if character and action then ShotRules.getShot(character, action) else nil
	local angle = CONE_ANGLES[UserInputService.PreferredInput]
	if
		not camera
		or not character
		or not root
		or not root:IsA("BasePart")
		or not shot
		or not angle
		or camera.CameraType == Enum.CameraType.Scriptable
	then
		reticle.Gui.Enabled = false
		ShotMarker.hide(marker)
		return
	end
	local muzzle = getMuzzle(root, shot)
	if not AIMED_ACTIONS[action or ""] then
		reticle.Gui.Enabled = false
		placeMarker(marker, character, muzzle, shot, nil)
		return
	end
	reticle.Gui.Enabled = true
	local share = math.tan(angle) / math.tan(math.rad(camera.FieldOfView) / 2)
	local width = camera.ViewportSize.Y * share
	reticle.Ring.Size = UDim2.fromOffset(width, width)
	local target = findTarget(muzzle, camera, angle)
	placeMarker(marker, character, muzzle, shot, target)
	local isReady = target ~= nil
	reticle.Line.Color = if isReady then READY else IDLE
	reticle.Line.Transparency = if isReady then 0.25 else 0.7
end

function Module:Start()
	RunnerClientService:SetAimAssist(function(action, root)
		local camera = workspace.CurrentCamera
		local angle = CONE_ANGLES[UserInputService.PreferredInput]
		local character = root.Parent
		if not AIMED_ACTIONS[action] or not camera or not angle or not character then
			return nil
		end
		local shot = ShotRules.getShot(character :: Model, action)
		if not shot then
			return nil
		end
		local muzzle = getMuzzle(root, shot)
		local target = findTarget(muzzle, camera, angle)
		return if target then lead(muzzle, target, shot) else nil
	end)
	task.spawn(function()
		local reticle = build()
		local marker = ShotMarker.new()
		RunService:BindToRenderStep("AimCone", Enum.RenderPriority.Last.Value, function()
			update(reticle, marker)
		end)
	end)
end

return Module
