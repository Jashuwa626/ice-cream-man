--!strict

const Players = game:GetService("Players")
const ReplicatedStorage = game:GetService("ReplicatedStorage")
const RunService = game:GetService("RunService")
const StarterGui = game:GetService("StarterGui")
const UserInputService = game:GetService("UserInputService")

const DopplerRules = require("./DopplerRules")
const HoseRules = require("./HoseRules")
const TruckOrbit = require("./TruckOrbit")
const VehicleCatalog = require("./VehicleCatalog")
const VehicleDriveModel = require("./VehicleDriveModel")

const CAMERA_STEP_NAME = "TruckCamera"
const CAMERA_DISTANCE = 27
const CAMERA_HEIGHT = 13
const CAMERA_TURN_RESPONSE = 6
const CAMERA_FIELD_OF_VIEW = 75
const CAMERA_LEAD = 12
const CAMERA_REACH = math.sqrt(CAMERA_DISTANCE ^ 2 + CAMERA_HEIGHT ^ 2)
const CAMERA_PITCH = math.atan2(CAMERA_HEIGHT, CAMERA_DISTANCE)
const LOOK_BY_MOUSE = 0.006 -- radians a pixel
const LOOK_BY_TOUCH = 0.008
const LOOK_BY_STICK = 2.8 -- radians a second
const STICK_DEAD_ZONE = 0.2
const MOVING_SPEED = 6

const HOSE_SEND_SECONDS = 0.1
-- Pushing the pedal this long without getting anywhere means the truck is stuck.
const STUCK_SECONDS = 3
const STUCK_DISTANCE = 6
const OVERTURNED = 0.3 -- of straight up
const OVERTURNED_SECONDS = 1.5

const TUNE_NOTE_SECONDS = 0.21
-- "Pop Goes the Weasel", a public domain tune, in semitones from C. A rest is
-- false.
const JINGLE: { number | false } = {
	0,
	false,
	0,
	2,
	false,
	2,
	4,
	7,
	4,
	0,
	false,
	false,
	0,
	false,
	0,
	2,
	false,
	2,
	4,
	false,
	false,
	0,
	false,
	false,
	0,
	false,
	0,
	2,
	false,
	2,
	4,
	7,
	4,
	0,
	false,
	false,
	9,
	false,
	false,
	2,
	false,
	5,
	4,
	false,
	false,
	0,
	false,
	false,
} -- stylua: ignore
-- Two rounds of "nee-naw", then a rest, so it never drones on.
const FIRE_SIREN: { number | false } = {
	5,
	5,
	5,
	0,
	0,
	0,
	5,
	5,
	5,
	0,
	0,
	0,
	false,
	false,
	false,
	false,
	false,
	false,
	false,
	false,
	false,
	false,
	false,
	false,
	false,
	false,
	false,
	false,
} -- stylua: ignore
-- Two rising whoops, then the same rest.
const POLICE_SIREN: { number | false } = {
	0,
	3,
	6,
	9,
	12,
	false,
	0,
	3,
	6,
	9,
	12,
	false,
	false,
	false,
	false,
	false,
	false,
	false,
	false,
	false,
	false,
	false,
	false,
	false,
	false,
	false,
	false,
	false,
} -- stylua: ignore
const JINGLE_VOLUME = 0.35
const SIREN_VOLUME = 0.22

local Module = {}

local player = Players.LocalPlayer
local controls: any = nil
local gotAwayAt = 0
local stuckFrom = Vector3.zero
local uprightAt = 0
local driveModel: VehicleDriveModel.DriveModel? = nil
local drivenModel: Model? = nil
local cameraLook = Vector3.zAxis
local orbit = TruckOrbit.new()
local isMouseLooking = false
-- Fingers looking around, which are the ones on no button or thumbstick.
local lookTouches: { [InputObject]: Vector3? } = {}
local isDriftButtonHeld = false
-- Each button that holds the hose, so letting go of one leaves the others.
local hoseHolds: { [string]: boolean? } = {}
local hoseSentAt = 0

local function getTruck(): (Model?, BasePart?)
	local model = workspace:FindFirstChild("Truck") :: Model?
	local chassis = model and model:FindFirstChild("Chassis") :: BasePart?
	return model, chassis
end

local function readInput(): VehicleDriveModel.DriveInput
	local move = if controls then controls:GetMoveVector() :: Vector3 else Vector3.zero
	local throttle = -move.Z
	local isDrifting = isDriftButtonHeld
		or UserInputService:IsKeyDown(Enum.KeyCode.Space)
		or UserInputService:IsGamepadButtonDown(Enum.UserInputType.Gamepad1, Enum.KeyCode.ButtonX)

	for _, input in UserInputService:GetGamepadState(Enum.UserInputType.Gamepad1) do
		if input.KeyCode == Enum.KeyCode.ButtonR2 and input.Position.Z > 0.1 then
			throttle = input.Position.Z
		elseif input.KeyCode == Enum.KeyCode.ButtonL2 and input.Position.Z > 0.1 then
			throttle = -input.Position.Z
		end
	end
	-- A thumbstick pushed mostly forward should still give full power.
	if math.abs(throttle) > 0.6 then
		throttle = math.sign(throttle)
	end
	return {
		Throttle = math.clamp(throttle, -1, 1),
		Steer = math.clamp(move.X, -1, 1),
		IsDrifting = isDrifting,
	}
end

local tuneStats: ((stats: VehicleCatalog.VehicleStats) -> VehicleCatalog.VehicleStats)? = nil
local limitCamera: ((position: Vector3) -> Vector3)? = nil

local function look(delta: Vector3 | Vector2, scale: number)
	orbit:Turn(-delta.X * scale, delta.Y * scale)
end

local function setMouseLooking(isLooking: boolean)
	if isMouseLooking and not isLooking then
		UserInputService.MouseBehavior = Enum.MouseBehavior.Default
	end
	isMouseLooking = isLooking
end

local function updateOrbit(chassis: BasePart, deltaTime: number)
	if isMouseLooking then
		-- Every frame, because Roblox's camera script sets it too.
		UserInputService.MouseBehavior = Enum.MouseBehavior.LockCurrentPosition
	end
	if isMouseLooking or next(lookTouches) then
		orbit:Turn(0, 0)
	end
	for _, input in UserInputService:GetGamepadState(Enum.UserInputType.Gamepad1) do
		local stick = input.Position * Vector3.new(1, -1, 0)
		if input.KeyCode == Enum.KeyCode.Thumbstick2 and stick.Magnitude > STICK_DEAD_ZONE then
			look(stick, LOOK_BY_STICK * deltaTime)
		end
	end
	orbit:Update(deltaTime, chassis.AssemblyLinearVelocity.Magnitude > MOVING_SPEED)
end

local function updateCamera(deltaTime: number)
	local _, chassis = getTruck()
	local camera = workspace.CurrentCamera
	if not chassis or not camera then
		return
	end
	local nose = chassis.CFrame.LookVector * Vector3.new(1, 0, 1)
	-- Mid-somersault the nose points everywhere, so the camera holds still.
	if nose.Magnitude > 0.1 and chassis.CFrame.UpVector.Y > 0.6 then
		cameraLook = cameraLook:Lerp(nose.Unit, 1 - math.exp(-CAMERA_TURN_RESPONSE * deltaTime))
		if cameraLook.Magnitude < 0.05 then
			cameraLook = nose.Unit
		end
	end
	updateOrbit(chassis, deltaTime)
	local focus = chassis.Position + Vector3.yAxis * 4
	-- Tilting with the slope keeps the runners below in view on the way down.
	local slope = math.clamp(chassis.CFrame.LookVector.Y, -0.3, 0.3)
	local forward = CFrame.Angles(0, orbit.Yaw, 0) * cameraLook.Unit
	local pitch = CAMERA_PITCH + orbit.Pitch
	local distance = CAMERA_REACH * math.cos(pitch)
	-- From the front, the slope runs the other way.
	local height = CAMERA_REACH * math.sin(pitch) - slope * distance * math.cos(orbit.Yaw)
	local position = focus - forward * distance + Vector3.yAxis * height
	if limitCamera then
		position = limitCamera(position)
	end
	camera.CameraType = Enum.CameraType.Scriptable
	camera.FieldOfView = CAMERA_FIELD_OF_VIEW
	camera.CFrame = CFrame.lookAt(position, focus + forward * CAMERA_LEAD)
end

local function stopDriving()
	driveModel = nil
	drivenModel = nil
	table.clear(hoseHolds)
	table.clear(lookTouches)
	setMouseLooking(false)
	RunService:UnbindFromRenderStep(CAMERA_STEP_NAME)
	local camera = workspace.CurrentCamera
	if camera then
		camera.CameraType = Enum.CameraType.Custom
		camera.FieldOfView = 70
	end
	StarterGui:SetCore("ResetButtonCallback", true)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
	end
end

local function startDriving(model: Model, chassis: BasePart)
	local definition = VehicleCatalog.find(model:GetAttribute("VehicleId"))
	local hill = workspace:FindFirstChild("Hill")
	if not definition or not hill then
		return
	end
	drivenModel = model
	local stats = if tuneStats then tuneStats(definition.Stats) else definition.Stats
	driveModel = VehicleDriveModel.new(chassis, stats, hill)
	cameraLook = chassis.CFrame.LookVector
	orbit = TruckOrbit.new()
	RunService:BindToRenderStep(
		CAMERA_STEP_NAME,
		Enum.RenderPriority.Camera.Value + 1,
		updateCamera
	)
	StarterGui:SetCore("ResetButtonCallback", false)

	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		-- Jumping is how a seat is left, and the driver stays in this one.
		humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, false)
	end
end

local function updateDriver()
	local model, chassis = getTruck()
	local isParked = model ~= nil and model:GetAttribute("IsParked") == true
	if drivenModel and (drivenModel ~= model or isParked) then
		stopDriving()
	end
	if
		model
		and chassis
		and not drivenModel
		and not isParked
		and model:GetAttribute("DriverUserId") == player.UserId
	then
		startDriving(model, chassis)
	end
end

-- Where the mouse points on the truck's own ground.
local function getMouseSpot(chassis: BasePart): Vector3?
	local camera = workspace.CurrentCamera
	if not camera then
		return nil
	end
	local point = UserInputService:GetMouseLocation()
	local ray = camera:ViewportPointToRay(point.X, point.Y)
	local up = chassis.CFrame.UpVector
	local slope = ray.Direction:Dot(up)
	-- Pointing at the sky never meets the ground, so any far spot does.
	if slope > -0.02 then
		return ray.Origin + ray.Direction * 1000
	end
	return ray.Origin + ray.Direction * ((chassis.Position - ray.Origin):Dot(up) / slope)
end

-- Without a mouse the gun turns itself to the nearest runner it can reach, or to
-- where the driver is looking.
local function getOwnYaw(chassis: BasePart): number
	local nearest = HoseRules.Range
	local camera = workspace.CurrentCamera
	local yaw = if camera
		then HoseRules.getYawTo(
			chassis.CFrame,
			chassis.CFrame * HoseRules.Pivot + camera.CFrame.LookVector * nearest
		)
		else 0
	for _, character in workspace:GetChildren() do
		local root = character:FindFirstChild("HumanoidRootPart")
		if not character:GetAttribute("IsRunner") or not root or not root:IsA("BasePart") then
			continue
		end
		local distance = (root.Position - chassis.Position).Magnitude
		if distance < nearest then
			nearest = distance
			yaw = HoseRules.getYawTo(chassis.CFrame, root.Position)
		end
	end
	return yaw
end

local function updateHose()
	local _, chassis = getTruck()
	local water = drivenModel and drivenModel:GetAttribute("Water")
	if
		next(hoseHolds) == nil
		or not chassis
		or typeof(water) ~= "number"
		or water <= 0
		or os.clock() - hoseSentAt < HOSE_SEND_SECONDS
	then
		return
	end
	hoseSentAt = os.clock()
	local hasMouse = UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse
	local spot = if hasMouse then getMouseSpot(chassis) else nil
	local yaw = if spot then HoseRules.getYawTo(chassis.CFrame, spot) else getOwnYaw(chassis)
	ReplicatedStorage.Remotes.HoseSpray:FireServer(yaw)
end

-- A truck on its roof slides too fast to count as stuck, and can't steer either.
local function checkOverturned(chassis: BasePart)
	if chassis.CFrame.UpVector.Y > OVERTURNED then
		uprightAt = os.clock()
	elseif os.clock() - uprightAt > OVERTURNED_SECONDS then
		uprightAt = os.clock()
		ReplicatedStorage.Remotes.VehicleUnstick:FireServer()
	end
end

-- Measures the distance, since a truck pushing at a wall still reports a speed.
local function checkStuck(chassis: BasePart, input: VehicleDriveModel.DriveInput)
	local isTrying = math.abs(input.Throttle) > 0.3 and not input.IsDisabled
	local position = chassis.Position
	if not isTrying or (position - stuckFrom).Magnitude > STUCK_DISTANCE then
		gotAwayAt = os.clock()
		stuckFrom = position
	elseif os.clock() - gotAwayAt > STUCK_SECONDS then
		gotAwayAt = os.clock()
		ReplicatedStorage.Remotes.VehicleUnstick:FireServer()
	end
end

local function onPreSimulation(deltaTime: number)
	updateDriver()
	updateHose()
	local _, chassis = getTruck()
	if driveModel and drivenModel and chassis and not chassis.Anchored then
		local input = readInput()
		local disabledUntil = drivenModel:GetAttribute("DisabledUntil")
		input.IsDisabled = typeof(disabledUntil) == "number"
			and disabledUntil > workspace:GetServerTimeNow()
		local turboUntil = drivenModel:GetAttribute("TurboUntil")
		input.IsBoosting = typeof(turboUntil) == "number"
			and turboUntil > workspace:GetServerTimeNow()
		driveModel:Step(input, deltaTime)
		checkStuck(chassis, input)
		checkOverturned(chassis)
	end
end

-- The driver rides along with the tune, so only the others hear it bend.
local function getTunePitch(chassis: BasePart): number
	if drivenModel then
		return 1
	end
	local camera = workspace.CurrentCamera
	local subject = camera.CameraSubject
	local body = if subject and subject:IsA("Humanoid") then subject.RootPart else nil
	return DopplerRules.getPitch(
		DopplerRules.getClosingSpeed(
			chassis.Position,
			chassis.AssemblyLinearVelocity,
			if body then body.Position else camera.CFrame.Position,
			if body then body.AssemblyLinearVelocity else Vector3.zero
		)
	)
end

-- The boss has music of its own.
local function isJingleOff(model: Model): boolean
	return model:GetAttribute("IsQuiet") == true
		or ReplicatedStorage.RoundState:GetAttribute("BossStage") ~= nil
end

local function playTuneAsync()
	local noteIndex = 0
	while true do
		task.wait(TUNE_NOTE_SECONDS)
		local model, chassis = getTruck()
		if not model or not chassis or chassis.Anchored or isJingleOff(model) then
			noteIndex = 0
			continue
		end
		local vehicle = VehicleCatalog.find(model:GetAttribute("VehicleId"))
		local siren = vehicle and vehicle.Siren
		local tune = if siren == "Police"
			then POLICE_SIREN
			elseif siren == "Fire" then FIRE_SIREN
			else JINGLE
		noteIndex = noteIndex % #tune + 1
		local semitone = tune[noteIndex]
		if typeof(semitone) ~= "number" then
			continue
		end
		local sound = Instance.new("Sound")
		sound.SoundId = "rbxasset://sounds/electronicpingshort.wav"
		sound.PlaybackSpeed = 2 ^ (semitone / 12) * getTunePitch(chassis)
		sound.Volume = if siren then SIREN_VOLUME else JINGLE_VOLUME
		sound.RollOffMaxDistance = 260
		sound.RollOffMinDistance = 25
		sound.PlayOnRemove = true
		sound.Parent = chassis
		sound:Destroy()
	end
end

--[[
	Whether this player is in the driver's seat.
]]
function Module:IsDriving(): boolean
	return drivenModel ~= nil
end

--[[
	Sets what keeps the chase camera inside the map. It gets the spot the
	camera wants and returns the one it may have.
]]
function Module:SetCameraLimit(limit: (position: Vector3) -> Vector3)
	limitCamera = limit
end

--[[
	Sets what changes a truck's stats for this driver as they get in.
]]
function Module:SetTuner(tuner: (stats: VehicleCatalog.VehicleStats) -> VehicleCatalog.VehicleStats)
	tuneStats = tuner
end

function Module:SetDriftHeld(isHeld: boolean)
	isDriftButtonHeld = isHeld
end

--[[
	Fires the cannon of a vehicle that has one.
]]
function Module:FireCannon()
	local readyAt = drivenModel and drivenModel:GetAttribute("CannonReadyAt")
	if typeof(readyAt) == "number" and workspace:GetServerTimeNow() >= readyAt then
		ReplicatedStorage.Remotes.CannonFire:FireServer()
	end
end

--[[
	Holds or lets go of the hose with one button, on a vehicle that has one.
]]
function Module:SetHoseHeld(button: string, isHeld: boolean)
	hoseHolds[button] = if isHeld then true else nil
end

--[[
	Turns the truck's tune off or back on for everyone, to sneak up on runners.
]]
function Module:ToggleQuiet()
	if drivenModel then
		ReplicatedStorage.Remotes.VehicleQuiet:FireServer(not drivenModel:GetAttribute("IsQuiet"))
	end
end

function Module:Honk()
	ReplicatedStorage.Remotes.VehicleHonk:FireServer()
end

function Module:Init()
	RunService.PreSimulation:Connect(onPreSimulation)
	ReplicatedStorage.Remotes.VehicleLaunch.OnClientEvent:Connect(
		function(velocity: Vector3?, seconds: number, flipAxis: Vector3?)
			if not driveModel then
				return
			elseif not velocity then
				driveModel:SpinOut()
			elseif flipAxis then
				driveModel:Flip(velocity, flipAxis, seconds)
			else
				driveModel:Launch(velocity, seconds)
			end
		end
	)
	UserInputService.InputBegan:Connect(function(input: InputObject, isHandled: boolean)
		if isHandled then
			return
		end
		if not drivenModel then
			return
		end
		if input.KeyCode == Enum.KeyCode.F or input.KeyCode == Enum.KeyCode.ButtonR1 then
			Module:FireCannon()
			Module:SetHoseHeld(input.KeyCode.Name, true)
		elseif input.UserInputType == Enum.UserInputType.MouseButton1 then
			Module:SetHoseHeld("Mouse", true)
		elseif input.UserInputType == Enum.UserInputType.MouseButton2 then
			setMouseLooking(true)
		elseif input.UserInputType == Enum.UserInputType.Touch then
			lookTouches[input] = input.Position
		elseif input.KeyCode == Enum.KeyCode.H or input.KeyCode == Enum.KeyCode.ButtonL3 then
			Module:Honk()
		elseif input.KeyCode == Enum.KeyCode.T or input.KeyCode == Enum.KeyCode.DPadDown then
			Module:ToggleQuiet()
		end
	end)
	UserInputService.InputChanged:Connect(function(input: InputObject)
		local lastPosition = lookTouches[input]
		if lastPosition then
			look(input.Position - lastPosition, LOOK_BY_TOUCH)
			lookTouches[input] = input.Position
		elseif isMouseLooking and input.UserInputType == Enum.UserInputType.MouseMovement then
			look(input.Delta, LOOK_BY_MOUSE)
		end
	end)
	UserInputService.InputEnded:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			Module:SetHoseHeld("Mouse", false)
		elseif input.UserInputType == Enum.UserInputType.MouseButton2 then
			setMouseLooking(false)
		elseif input.UserInputType == Enum.UserInputType.Touch then
			lookTouches[input] = nil
		else
			Module:SetHoseHeld(input.KeyCode.Name, false)
		end
	end)
	task.spawn(function()
		local playerModule = player:WaitForChild("PlayerScripts"):WaitForChild("PlayerModule")
		controls = (require :: any)(playerModule):GetControls()
	end)
	task.spawn(playTuneAsync)
end

return Module
