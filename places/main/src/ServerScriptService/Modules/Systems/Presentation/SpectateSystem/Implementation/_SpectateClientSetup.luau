--!strict

const CollectionService = game:GetService("CollectionService")
const Players = game:GetService("Players")
const ReplicatedStorage = game:GetService("ReplicatedStorage")
const RunService = game:GetService("RunService")
const UserInputService = game:GetService("UserInputService")

const SpectateClientService = require("../SystemPackage/SpectateClientService")

type Target = SpectateClientService.Target

const WRECK_SECONDS = 1.8 -- a driver sees their truck blow up first

const player = Players.LocalPlayer

local Module = {}

local isAtScreen = false
local wreckedAt: number? = nil
local controls: any = nil

local function getTargets(): { Target }
	local targets: { Target } = {}
	for _, character in workspace:GetChildren() do
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		local root = character:FindFirstChild("HumanoidRootPart")
		if
			character:GetAttribute("IsRunner") == true
			and character ~= player.Character
			and humanoid
			and humanoid.Health > 0
			and root
			and root:IsA("BasePart")
			and not root.Anchored
		then
			local owner = Players:GetPlayerFromCharacter(character :: Model)
			table.insert(targets, {
				Name = if owner then owner.DisplayName else character.Name,
				Root = root,
				IsTruck = false,
			})
		end
	end
	table.sort(targets, function(first, second)
		return first.Name < second.Name
	end)
	local truck = workspace:FindFirstChild("Truck")
	local chassis = truck and truck:FindFirstChild("Chassis")
	if chassis and chassis:IsA("BasePart") then
		table.insert(targets, { Name = "the truck", Root = chassis, IsTruck = true })
	end
	return targets
end

local function isGameOn(): boolean
	local phase = ReplicatedStorage.RoundState:GetAttribute("Phase")
	return phase == "HeadStart" or phase == "Live"
end

-- Walking keys would otherwise steer the body left behind in the hub.
local function setControls(isEnabled: boolean)
	if not controls then
		local scripts = player:FindFirstChild("PlayerScripts")
		local playerModule = scripts and scripts:FindFirstChild("PlayerModule")
		if not playerModule then
			return
		end
		controls = (require :: any)(playerModule):GetControls()
	end
	if isEnabled then
		controls:Enable()
	else
		controls:Disable()
	end
end

-- A driver between two trucks looks on until the new one is there.
local function isBetweenTrucks(activity: unknown): boolean
	local returnsAt = ReplicatedStorage.RoundState:GetAttribute("DriverReturnsAt")
	if activity ~= "Round" or player:GetAttribute("Side") ~= "Driver" or returnsAt == nil then
		wreckedAt = nil
		return false
	end
	local since = wreckedAt or os.clock()
	wreckedAt = since
	return os.clock() - since > WRECK_SECONDS
end

local function update()
	local activity = player:GetAttribute("Activity")
	local isOut = activity == "Watching"
	if isAtScreen and (activity == "Round" or isOut or not isGameOn()) then
		isAtScreen = false
	end
	local shouldWatch = isAtScreen or isOut or isBetweenTrucks(activity)
	if shouldWatch == SpectateClientService:IsWatching() then
		return
	end
	setControls(not shouldWatch)
	if shouldWatch then
		SpectateClientService:Begin()
	else
		SpectateClientService:Stop()
	end
end

local function onScreenAdded(prompt: Instance)
	if not prompt:IsA("ProximityPrompt") then
		return
	end
	prompt.Triggered:Connect(function(by: Player)
		if by == player and isGameOn() then
			isAtScreen = true
		end
	end)
end

-- Clicks on the buttons count as handled, so only clicks on the game itself move
-- on. Phones use the Next player button.
local function onInputBegan(input: InputObject, isHandled: boolean)
	local isNext = input.UserInputType == Enum.UserInputType.MouseButton1
		or input.KeyCode == Enum.KeyCode.ButtonR1
	if isNext and not isHandled and SpectateClientService:IsWatching() then
		SpectateClientService:WatchNext()
	end
end

function Module:Start()
	UserInputService.InputBegan:Connect(onInputBegan)
	SpectateClientService:SetSource(getTargets)
	SpectateClientService:SetScenery(function()
		return { workspace:FindFirstChild("Hill") }
	end)
	SpectateClientService:OnLeave(function()
		isAtScreen = false
	end)
	CollectionService:GetInstanceAddedSignal("WatchPrompt"):Connect(onScreenAdded)
	for _, prompt in CollectionService:GetTagged("WatchPrompt") do
		onScreenAdded(prompt)
	end
	RunService.Heartbeat:Connect(update)
end

return Module
