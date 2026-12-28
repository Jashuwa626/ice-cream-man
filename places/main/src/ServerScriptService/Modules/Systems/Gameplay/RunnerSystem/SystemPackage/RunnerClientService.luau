--!strict

const Players = game:GetService("Players")
const ReplicatedStorage = game:GetService("ReplicatedStorage")
const RunService = game:GetService("RunService")
const UserInputService = game:GetService("UserInputService")

const RunnerItems = require("./RunnerItems")
const playLocalSound = require("@game/ServerScriptService/Modules/Utilities/playLocalSound")

export type Action =
	"Banana"
	| "Grapple"
	| "Attack"
	| "ChargeRay"
	| "FireRay"
	| "FireRocket"
	| "Ultimate"

-- One button does everything, so phones need only it and jump. These are extras
-- for keyboards and gamepads.
const KEY_ACTIONS: { [Enum.KeyCode]: Action? } = {
	[Enum.KeyCode.G] = "Grapple",
	[Enum.KeyCode.Q] = "Banana",
	[Enum.KeyCode.ButtonR1] = "Grapple",
	[Enum.KeyCode.ButtonL1] = "Banana",
}
const ITEM_ACTIONS: { [RunnerItems.ItemName]: Action? } = {
	Launcher = "FireRocket",
	Hammer = "Attack",
	RayGun = "ChargeRay",
	Grapple = "Grapple",
	Banana = "Banana",
}
const SLOT_KEYS: { [Enum.KeyCode]: number? } = {
	[Enum.KeyCode.One] = 1,
	[Enum.KeyCode.Two] = 2,
	[Enum.KeyCode.Three] = 3,
	[Enum.KeyCode.Four] = 4,
	[Enum.KeyCode.Five] = 5,
}
const STEP_KEYS: { [Enum.KeyCode]: number? } = {
	[Enum.KeyCode.X] = 1,
	[Enum.KeyCode.DPadRight] = 1,
	[Enum.KeyCode.DPadLeft] = -1,
}

const AIM_DISTANCE = 600
const MUSHROOM_BOUNCE = 62
const MUSHROOM_COOLDOWN = 0.5

local Module = {}

local player = Players.LocalPlayer
local lastBounceAt = 0
local isTriggerHeld = false
local lastRunner: Humanoid? = nil
local holdHandlers: { [Action]: ((isHeld: boolean) -> ())? } = {}
local heldAction: Action? = nil
local selected: RunnerItems.ItemName? = nil
local lastCounts: RunnerItems.Counts = {}
local order = RunnerItems.readOrder("")
local bouncedHandlers: { (mushroom: BasePart) -> () } = {}

local function getRunnerHumanoid(): Humanoid?
	local character = player.Character
	if not character or not character:GetAttribute("IsRunner") then
		return nil
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	return if humanoid and humanoid.Health > 0 then humanoid else nil
end

-- A driver who got out can be shoved too.
local function getThrownHumanoid(): Humanoid?
	local character = player.Character
	if character and character:GetAttribute("IsDriverOnFoot") then
		return character:FindFirstChildOfClass("Humanoid")
	end
	return getRunnerHumanoid()
end

local function onLaunch(velocity: Vector3, stunSeconds: number)
	local humanoid = getThrownHumanoid()
	local root = humanoid and humanoid.RootPart
	if not humanoid or not root then
		return
	end
	humanoid.PlatformStand = true
	root.AssemblyLinearVelocity = velocity
	-- Head over heels, for laughs.
	root.AssemblyAngularVelocity = Vector3.new(9, 4, -7)
	task.delay(stunSeconds, function()
		humanoid.PlatformStand = false
		humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
	end)
end

local function bounceOffMushrooms()
	local humanoid = getRunnerHumanoid()
	local root = humanoid and humanoid.RootPart
	local hill = workspace:FindFirstChild("Hill")
	if not humanoid or not root or not hill or os.clock() - lastBounceAt < MUSHROOM_COOLDOWN then
		return
	end
	for _, mushroom in hill:GetChildren() do
		if not mushroom:IsA("BasePart") or not mushroom:HasTag("BounceMushroom") then
			continue
		end
		local offset = mushroom.CFrame:PointToObjectSpace(root.Position)
		local isOver = (offset * Vector3.new(1, 0, 1)).Magnitude < mushroom.Size.X / 2 + 0.5
		if isOver and offset.Y > -3 and offset.Y < 5.5 then
			lastBounceAt = os.clock()
			local velocity = root.AssemblyLinearVelocity
			root.AssemblyLinearVelocity = Vector3.new(velocity.X, MUSHROOM_BOUNCE, velocity.Z)
			humanoid:ChangeState(Enum.HumanoidStateType.Freefall)
			for _, handler in bouncedHandlers do
				handler(mushroom)
			end
		end
	end
end

-- Runners arrive from the hub with the camera wherever it was, so it is turned
-- uphill once.
local function faceUphill()
	local humanoid = getRunnerHumanoid()
	local root = humanoid and humanoid.RootPart
	local camera = workspace.CurrentCamera
	if root and camera and lastRunner ~= humanoid then
		lastRunner = humanoid
		camera.CFrame = CFrame.lookAlong(root.Position, Vector3.new(0, -0.15, -1))
	end
end

local function holdItem(item: RunnerItems.ItemName?)
	if item and item ~= selected then
		playLocalSound("Equip")
		ReplicatedStorage.Remotes.ItemSelect:FireServer(item)
	end
	selected = item
end

-- Follows what the runner picks up and uses up.
local function updateItems()
	local character = player.Character
	if not character or not getRunnerHumanoid() then
		selected = nil
		table.clear(lastCounts)
		return
	end
	local counts = RunnerItems.getCounts(character)
	holdItem(RunnerItems.choose(lastCounts, counts, selected))
	lastCounts = counts
end

--[[
	Returns the item in the runner's hand and how many they have of each.
]]
function Module:GetItems(): (RunnerItems.ItemName?, RunnerItems.Counts)
	return selected, lastCounts
end

--[[
	Sets the order of the slots, which number keys and swapping follow.
]]
function Module:SetOrder(newOrder: { RunnerItems.ItemName })
	order = newOrder
end

--[[
	Swaps to an item the runner carries.
]]
function Module:SelectItem(item: RunnerItems.ItemName)
	if (lastCounts[item] or 0) > 0 then
		holdItem(item)
	end
end

-- Slots are numbered as they show on screen, without the empty ones.
local function selectSlot(slot: number)
	local place = 0
	for _, name in order do
		if (lastCounts[name] or 0) > 0 then
			place += 1
			if place == slot then
				holdItem(name :: RunnerItems.ItemName)
				return
			end
		end
	end
end

--[[
	Returns what the one main button does right now, which depends on the item in
	the runner's hand. Returns nil with nothing to use.
]]
function Module:GetMainAction(): Action?
	return if selected and getRunnerHumanoid() then ITEM_ACTIONS[selected] else nil
end

local function spectate()
	local camera = workspace.CurrentCamera
	if not camera or camera.CameraType == Enum.CameraType.Scriptable then
		return
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid and humanoid.Health > 0 and not humanoid.PlatformStand then
		if camera.CameraSubject ~= humanoid then
			camera.CameraSubject = humanoid
		end
		return
	end
	if getRunnerHumanoid() then
		return
	end
	local truck = workspace:FindFirstChild("Truck")
	local chassis = truck and truck:FindFirstChild("Chassis")
	if chassis and chassis:IsA("BasePart") and camera.CameraSubject ~= chassis then
		camera.CameraSubject = chassis
	end
end

-- Finds whatever is under the cursor, or under the middle of the screen without
-- one.
local function findAimPoint(camera: Camera): Vector3
	local point = camera.ViewportSize / 2
	if UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse then
		point = UserInputService:GetMouseLocation()
	end
	local ray = camera:ViewportPointToRay(point.X, point.Y)
	local targets: { Instance } = {}
	for _, name in { "Hill", "Truck" } do
		local target = workspace:FindFirstChild(name)
		if target then
			table.insert(targets, target)
		end
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = targets
	local hit = workspace:Raycast(ray.Origin, ray.Direction * AIM_DISTANCE, params)
	return if hit then hit.Position else ray.Origin + ray.Direction * AIM_DISTANCE
end

-- The camera sits behind the runner, so its own direction would miss.
local function getAim(root: BasePart, camera: Camera): Vector3
	local target = findAimPoint(camera)
	local offset = target - (root.Position + Vector3.yAxis * 2)
	return if offset.Magnitude > 1 then offset.Unit else camera.CFrame.LookVector
end

--[[
	Asks the server to act toward whatever the player is aiming at.
]]
function Module:Act(action: Action)
	local camera = workspace.CurrentCamera
	local humanoid = getRunnerHumanoid()
	local root = humanoid and humanoid.RootPart
	if camera and root then
		ReplicatedStorage.Remotes.RunnerAction:FireServer(action, getAim(root, camera))
	end
end

local function setHeld(action: Action, isHeld: boolean)
	local handler = holdHandlers[action]
	heldAction = if isHeld then action else nil
	if handler and (not isHeld or getRunnerHumanoid()) then
		handler(isHeld)
	end
end

--[[
	Returns the spot in the world the player is aiming at while they can act.
]]
function Module:GetAimPoint(): Vector3?
	local camera = workspace.CurrentCamera
	return if camera and getRunnerHumanoid() then findAimPoint(camera) else nil
end

--[[
	Makes an action wait for its button to be let go. The handler hears both.
]]
function Module:OnHold(action: Action, handler: (isHeld: boolean) -> ())
	holdHandlers[action] = handler
end

--[[
	Holds or lets go of the one main button. The ray gun charges while it is held
	and shoots on release.
]]
function Module:SetTriggerHeld(isHeld: boolean)
	if isHeld then
		local action = Module:GetMainAction()
		if action and holdHandlers[action :: Action] then
			setHeld(action :: Action, true)
			return
		end
		isTriggerHeld = action == "ChargeRay"
		if action then
			Module:Act(action :: Action)
		end
	elseif heldAction then
		setHeld(heldAction, false)
	elseif isTriggerHeld then
		isTriggerHeld = false
		Module:Act("FireRay")
	end
end

function Module:OnBounced(handler: (mushroom: BasePart) -> ())
	table.insert(bouncedHandlers, handler)
end

function Module:Init()
	ReplicatedStorage.Remotes.RunnerLaunch.OnClientEvent:Connect(onLaunch)
	RunService.Heartbeat:Connect(function()
		spectate()
		faceUphill()
		bounceOffMushrooms()
		updateItems()
	end)

	local function isTrigger(input: InputObject): boolean
		return input.UserInputType == Enum.UserInputType.MouseButton1
			or input.KeyCode == Enum.KeyCode.E
			or input.KeyCode == Enum.KeyCode.ButtonR2
	end
	UserInputService.InputBegan:Connect(function(input: InputObject, isHandled: boolean)
		if isHandled then
			return
		end
		local action = KEY_ACTIONS[input.KeyCode]
		local direction = STEP_KEYS[input.KeyCode]
		local slot = SLOT_KEYS[input.KeyCode]
		if slot then
			selectSlot(slot :: number)
		elseif direction then
			holdItem(RunnerItems.step(order, lastCounts, selected, direction :: number))
		elseif isTrigger(input) then
			Module:SetTriggerHeld(true)
		elseif action and holdHandlers[action :: Action] then
			setHeld(action :: Action, true)
		elseif action then
			Module:Act(action :: Action)
		end
	end)
	UserInputService.InputEnded:Connect(function(input: InputObject)
		local isHeldKey = heldAction ~= nil and KEY_ACTIONS[input.KeyCode] == heldAction
		if isTrigger(input) or isHeldKey then
			Module:SetTriggerHeld(false)
		end
	end)
end

return Module
