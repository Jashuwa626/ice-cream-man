--!strict

const Players = game:GetService("Players")
const ReplicatedStorage = game:GetService("ReplicatedStorage")
const RunService = game:GetService("RunService")

export type KnockoutMoment = "Impact" | "Launch" | "Star"

export type Knockout = {
	Position: Vector3,
	Name: string,
	IsVictim: boolean, -- this client's own runner
	IsMine: boolean, -- this client was driving
}

const CAMERA_STEP_NAME = "KnockoutCamera"

-- Only the victim sees the frozen, zoomed-in moment. Everybody else sees the
-- launch at once, so the round never slows down for them.
const FREEZE_SECONDS = 1.15
const FLIGHT_SECONDS = 1.9
const AFTERGLOW_SECONDS = 1

const FLIGHT_FORWARD = 330
const FLIGHT_UP = 300
const TUMBLE_SPEED = 15

local Module = {}

local isCalm = false

local player = Players.LocalPlayer
local handlers: { (moment: KnockoutMoment, knockout: Knockout) -> () } = {}

local function notify(moment: KnockoutMoment, knockout: Knockout)
	for _, handler in handlers do
		handler(moment, knockout)
	end
end

local function getJoints(character: Model): { Motor6D }
	local joints: { Motor6D } = {}
	for _, descendant in character:GetDescendants() do
		if descendant:IsA("Motor6D") then
			table.insert(joints, descendant)
		end
	end
	return joints
end

local function flail(joints: { Motor6D }, time: number, amount: number)
	for index, joint in joints do
		local wave = time * 17 + index * 1.7
		joint.Transform = CFrame.Angles(math.sin(wave) * amount, 0, math.cos(wave * 0.8) * amount)
	end
end

local function getFlightPosition(start: Vector3, direction: Vector3, time: number): Vector3
	local progress = math.clamp(time / FLIGHT_SECONDS, 0, 1)
	-- Fast off the bumper, then easing out as it shrinks into the sky.
	local eased = 1 - (1 - progress) ^ 1.7
	return start + direction * FLIGHT_FORWARD * eased + Vector3.yAxis * FLIGHT_UP * eased
end

local function playVictimCamera(start: CFrame, direction: Vector3, startedAt: number)
	local side = direction:Cross(Vector3.yAxis)
	RunService:BindToRenderStep(CAMERA_STEP_NAME, Enum.RenderPriority.Camera.Value + 2, function()
		local camera = workspace.CurrentCamera
		if not camera then
			return
		end
		local time = os.clock() - startedAt
		camera.CameraType = Enum.CameraType.Scriptable
		if time < FREEZE_SECONDS then
			local progress = time / FREEZE_SECONDS
			local zoom = 1 - (1 - progress) ^ 3
			local shake = if isCalm then 0 else (1 - progress) * 0.35
			local jolt = Vector3.new(math.sin(time * 90), math.cos(time * 77), 0) * shake
			local orbit = side * (13 - zoom * 5)
				+ direction * (4 + progress * 3)
				+ Vector3.yAxis * (1 - zoom * 2)
			camera.FieldOfView = 70 - zoom * 32
			camera.CFrame = CFrame.lookAt(start.Position + orbit + jolt, start.Position)
				* CFrame.Angles(0, 0, math.rad(9) * zoom)
			return
		end
		local flightTime = time - FREEZE_SECONDS
		local target = getFlightPosition(start.Position, direction, flightTime)
		camera.FieldOfView = 38 + math.min(flightTime * 60, 40)
		camera.CFrame =
			CFrame.lookAt(start.Position + side * 9 - direction * 9 + Vector3.yAxis * 1.5, target)
	end)
end

local function stopVictimCamera()
	RunService:UnbindFromRenderStep(CAMERA_STEP_NAME)
	local camera = workspace.CurrentCamera
	if camera then
		camera.CameraType = Enum.CameraType.Custom
		camera.FieldOfView = 70
	end
end

local function hide(character: Model)
	for _, descendant in character:GetDescendants() do
		if descendant:IsA("BasePart") then
			descendant.LocalTransparencyModifier = 1
		elseif descendant:IsA("Decal") then
			descendant.Transparency = 1
		end
	end
end

local function onKnockout(
	character: Model?,
	start: CFrame,
	direction: Vector3,
	name: string,
	byPlayer: Player?
)
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not character or not root or not root:IsA("BasePart") then
		return
	end
	local knockout: Knockout = {
		Position = start.Position,
		Name = name,
		IsVictim = character == player.Character,
		IsMine = byPlayer == player,
	}
	local freezeSeconds = if knockout.IsVictim then FREEZE_SECONDS else 0.06
	local startedAt = os.clock()
	local joints = getJoints(character)
	local hasLaunched = false
	local lean = CFrame.lookAlong(start.Position, -direction)

	notify("Impact", knockout)
	if knockout.IsVictim then
		playVictimCamera(start, direction, startedAt)
	end

	local connection: RBXScriptConnection
	connection = RunService.PreSimulation:Connect(function()
		local time = os.clock() - startedAt
		if not root.Parent or time > freezeSeconds + FLIGHT_SECONDS then
			connection:Disconnect()
			knockout.Position = getFlightPosition(start.Position, direction, FLIGHT_SECONDS)
			hide(character)
			notify("Star", knockout)
			if knockout.IsVictim then
				task.delay(AFTERGLOW_SECONDS, stopVictimCamera)
			end
			return
		end
		if time < freezeSeconds then
			-- Slow motion: the body barely drifts while it folds over the hood.
			local drift = direction * time * 1.6 + Vector3.yAxis * time * 1.2
			root.CFrame = lean * CFrame.Angles(math.rad(-25) - time * 0.35, 0, 0) + drift
			flail(joints, time * 0.12, 0.7)
			return
		end
		if not hasLaunched then
			hasLaunched = true
			notify("Launch", knockout)
		end
		local flightTime = time - freezeSeconds
		root.CFrame = CFrame.new(getFlightPosition(start.Position, direction, flightTime))
			* lean.Rotation
			* CFrame.Angles(-flightTime * TUMBLE_SPEED, flightTime * 3, 0)
		flail(joints, flightTime, 1.1)
	end)
end

--[[
	Calls a handler at each beat of a knockout, for sounds and effects.
]]
function Module:OnMoment(handler: (moment: KnockoutMoment, knockout: Knockout) -> ())
	table.insert(handlers, handler)
end

--[[
	Keeps the camera from shaking when the player is hit.
]]
function Module:SetCalm(newIsCalm: boolean)
	isCalm = newIsCalm
end

function Module:Init()
	ReplicatedStorage.Remotes.RunnerKnockout.OnClientEvent:Connect(onKnockout)
end

return Module
