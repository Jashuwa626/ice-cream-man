--!strict

const GuiService = game:GetService("GuiService")
const Players = game:GetService("Players")
const ReplicatedStorage = game:GetService("ReplicatedStorage")
const RunService = game:GetService("RunService")
const SoundService = game:GetService("SoundService")

const HudView = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/HudSystem/SystemPackage/HudView"
)
const IconKit = require("@game/ServerScriptService/Modules/Utilities/IconKit")
const ModalPanel = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/HudSystem/SystemPackage/ModalPanel"
)
const ModelPicture = require("@game/ServerScriptService/Modules/Utilities/ModelPicture")
const WheelRules = require("../SystemPackage/WheelRules")
const formatNumber = require("@game/ServerScriptService/Modules/Utilities/formatNumber")

const PANEL_SIZE = Vector2.new(560, 400)
const WHEEL_SIZE = 272
const RIM_SIZE = 312
const WHEEL_CENTER = Vector2.new(180, 232)
const BULBS = 24
const BULB_REACH = 146
const BULB_SIZE = 11
const CHASE_SPEED = 3 -- lights per second, and faster while it spins
const SPIN_CHASE_SPEED = 14
const PLUM = Color3.fromRGB(34, 26, 52)
const CREAM = Color3.fromRGB(255, 250, 240)
const GOLD = Color3.fromRGB(255, 205, 84)
const GREEN = Color3.fromRGB(150, 240, 150)
const GRAY = Color3.fromRGB(150, 134, 148)
const WAFFLE = Color3.fromRGB(196, 126, 70)
const RIM = Color3.fromRGB(190, 60, 78)
const CHERRY = Color3.fromRGB(222, 62, 74)
const PINK = Color3.fromRGB(255, 158, 184)
const UNLIT = Color3.fromRGB(120, 46, 60)
const LIT = Color3.fromRGB(255, 240, 190)
-- Neighboring slices never share a color, and the best one is the only gold.
const FLAVORS = {
	PINK,
	Color3.fromRGB(255, 242, 222),
	Color3.fromRGB(146, 219, 205),
	Color3.fromRGB(200, 176, 250),
}
const TURNS = 5
const RADIUS = 4
const TICK_ID = "rbxassetid://9120519034"

local Module = {}

local player = Players.LocalPlayer
local angle = 0 -- degrees, kept from one opening of the panel to the next
local spinStop: number? = nil

local function getMark(name: string): number?
	local value = player:GetAttribute("Mark_" .. name)
	return if typeof(value) == "number" then value else nil
end

local function getWait(): number
	return WheelRules.getWait(getMark(WheelRules.TimeMark), workspace:GetServerTimeNow())
end

--[[
	Returns how many spins the player has right now.
]]
function Module.countSpins(): number
	if player:GetAttribute("IsWalletLoaded") ~= true then
		return 0
	end
	return WheelRules.getSaved(getMark(WheelRules.EarnedMark), getMark(WheelRules.UsedMark))
		+ (if getWait() <= 0 then 1 else 0)
end

local function addCircle(parent: Instance, name: string, size: number, color: Color3): Frame
	local circle = Instance.new("Frame")
	circle.Name = name
	circle.AnchorPoint = Vector2.new(0.5, 0.5)
	circle.Size = UDim2.fromOffset(size, size)
	circle.BackgroundColor3 = color
	circle.BorderSizePixel = 0
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = circle
	circle.Parent = parent
	return circle
end

-- A fairground rim that stays still, with lights that run around it.
local function addRim(parent: Instance)
	local rim = addCircle(parent, "Rim", RIM_SIZE, RIM)
	rim.Position = UDim2.fromOffset(WHEEL_CENTER.X, WHEEL_CENTER.Y)
	local edge = Instance.new("UIStroke")
	edge.Color = GOLD
	edge.Thickness = 4
	edge.Parent = rim
	local bulbs: { Frame } = {}
	for index = 1, BULBS do
		local turn = index / BULBS * math.pi * 2
		local bulb = addCircle(rim, "Bulb", BULB_SIZE, LIT)
		bulb.Position =
			UDim2.new(0.5, math.sin(turn) * BULB_REACH, 0.5, -math.cos(turn) * BULB_REACH)
		bulbs[index] = bulb
	end
	local progress = 0
	local connection = RunService.Heartbeat:Connect(function(deltaTime: number)
		if not GuiService.ReducedMotionEnabled then
			local isFast = Module.isSpinning()
			progress += deltaTime * (if isFast then SPIN_CHASE_SPEED else CHASE_SPEED)
		end
		for index, bulb in bulbs do
			local isLit = (index - math.floor(progress)) % 3 == 0
			bulb.BackgroundColor3 = if isLit then LIT else UNLIT
		end
	end)
	rim.Destroying:Connect(function()
		connection:Disconnect()
	end)
end

-- An ice cream cone points at the prize.
local function addPointer(parent: Instance)
	local pointer = IconKit.addIcon(function(model)
		IconKit.triangle(model, 2.3, 3.2, IconKit.at(0, -1.3, 0, 180), WAFFLE)
		IconKit.puff(model, Vector3.new(2.8, 2.2, 1.7), IconKit.at(0, 0.9), PINK)
		IconKit.puff(model, Vector3.new(2, 1.5, 1.5), IconKit.at(0, 2.1), CREAM)
		IconKit.puff(model, Vector3.one * 0.9, IconKit.at(0.1, 3.1), CHERRY)
	end, parent)
	pointer.Name = "Pointer"
	pointer.AnchorPoint = Vector2.new(0.5, 1)
	pointer.Position = UDim2.fromOffset(WHEEL_CENTER.X, WHEEL_CENTER.Y - WHEEL_SIZE / 2 + 20)
	pointer.Size = UDim2.fromOffset(64, 70)
	pointer.ZIndex = 3
end

local function buildWheel(parent: Instance): Frame
	addRim(parent)
	local count = #WheelRules.Slices
	local step = 360 / count
	local wheel = Instance.new("Frame")
	wheel.Name = "Wheel"
	wheel.BackgroundTransparency = 1
	wheel.AnchorPoint = Vector2.new(0.5, 0.5)
	wheel.Position = UDim2.fromOffset(WHEEL_CENTER.X, WHEEL_CENTER.Y)
	wheel.Size = UDim2.fromOffset(WHEEL_SIZE, WHEEL_SIZE)
	wheel.Rotation = angle
	wheel.Parent = parent

	local model = Instance.new("Model")
	IconKit.disc(model, RADIUS * 2.1, 0.4, IconKit.at(0, 0, -0.6), GOLD)
	local width = 2 * RADIUS * math.tan(math.rad(step / 2))
	for index, coins in WheelRules.Slices do
		local turn = CFrame.Angles(0, 0, -math.rad((index - 1) * step))
		IconKit.triangle(
			model,
			width,
			RADIUS,
			turn * IconKit.at(0, RADIUS / 2, 0, 180),
			if coins >= 1000 then GOLD else FLAVORS[index % #FLAVORS + 1]
		)
		local edge = turn * CFrame.Angles(0, 0, math.rad(step / 2))
		IconKit.block(
			model,
			Vector3.new(0.09, RADIUS, 0.8),
			edge * IconKit.at(0, RADIUS / 2),
			WAFFLE
		)
	end
	IconKit.disc(model, 1.9, 1, IconKit.at(0, 0, 0.3), GOLD)
	IconKit.disc(model, 1.5, 1.2, IconKit.at(0, 0, 0.35), CREAM)
	IconKit.puff(model, Vector3.one * 1.05, IconKit.at(0, 0, 0.9), CHERRY)
	local picture = ModelPicture.add(model, Vector3.zAxis, 1, wheel)
	picture.Size = UDim2.fromScale(1, 1)

	for index, coins in WheelRules.Slices do
		local spoke = Instance.new("Frame")
		spoke.Name = "Spoke"
		spoke.BackgroundTransparency = 1
		spoke.AnchorPoint = Vector2.new(0.5, 0.5)
		spoke.Position = UDim2.fromScale(0.5, 0.5)
		spoke.Size = UDim2.fromScale(1, 1)
		spoke.Rotation = (index - 1) * step
		spoke.Parent = wheel
		local label = Instance.new("TextLabel")
		label.BackgroundTransparency = 1
		label.AnchorPoint = Vector2.new(0.5, 0.5)
		label.Position = UDim2.fromScale(0.5, 0.15)
		label.Size = UDim2.fromOffset(62, 24)
		label.Font = Enum.Font.FredokaOne
		label.Text = formatNumber(coins)
		label.TextSize = if coins >= 1000 then 23 else 20
		label.TextColor3 = PLUM
		label.Parent = spoke
	end

	addPointer(parent)
	return wheel
end

local function addText(parent: Instance, size: number, y: number, height: number): TextLabel
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextSize = size
	label.TextColor3 = CREAM
	label.TextWrapped = true
	label.Position = UDim2.fromOffset(348, y)
	label.Size = UDim2.new(1, -368, 0, height)
	label.Parent = parent
	return label
end

-- Slows down onto the middle of the slice, with a tick for every slice it passes.
local function spinAsync(wheel: Frame, slice: number)
	local step = 360 / #WheelRules.Slices
	local from = angle % 360
	local target = -(slice - 1) * step
	local turn = (target - from) % 360 + TURNS * 360
	local isStill = GuiService.ReducedMotionEnabled
	local startedAt = os.clock()
	local tick = Instance.new("Sound")
	tick.SoundId = TICK_ID
	tick.Volume = 0.16
	tick.Parent = SoundService
	local lastSlice = 0
	local seconds = if isStill then 0.4 else WheelRules.SpinSeconds - 0.4
	while wheel.Parent do
		local share = math.min((os.clock() - startedAt) / seconds, 1)
		angle = if isStill then target else from + turn * (1 - (1 - share) ^ 3)
		wheel.Rotation = angle
		local passed = math.floor(angle / step)
		if passed ~= lastSlice and not isStill then
			lastSlice = passed
			tick.PlaybackSpeed = 1.5 + share * 0.3
			SoundService:PlayLocalSound(tick)
		end
		if share >= 1 then
			break
		end
		RunService.RenderStepped:Wait()
	end
	angle = target
	tick:Destroy()
end

--[[
	Opens the wheel and returns its panel.
]]
function Module.open(): Frame
	local panel = ModalPanel.open("Wheel", "Lucky wheel", PANEL_SIZE, { IsWhole = true })
	local wheel = buildWheel(panel)
	local result = addText(panel, 32, 84, 76)
	result.Name = "Result"
	result.Font = Enum.Font.PermanentMarker
	result.TextColor3 = GOLD
	result.Text = "Free OPN Coins!"
	local spin = HudView.createButton({
		Name = "Spin",
		Text = "Spin!",
		Size = UDim2.new(1, -388, 0, 74),
		Color = GOLD,
	}, panel)
	spin.Position = UDim2.fromOffset(358, 172)
	spin.Font = Enum.Font.PermanentMarker
	spin.TextSize = 30
	spin.Visible = true
	local hint = addText(panel, 17, 262, 50)
	hint.Name = "Hint"
	local fine = addText(panel, 14, 326, 40)
	fine.Name = "Odds"
	fine.Text = `Always free. Every slice is 1 in {#WheelRules.Slices}`

	local isSpinning = false
	local function refresh()
		local spins = Module.countSpins()
		local canSpin = spins > 0 and not isSpinning
		spin.BackgroundColor3 = if canSpin then GOLD else GRAY
		spin.AutoButtonColor = canSpin
		spin.Text = if isSpinning then "..." elseif spins > 1 then `Spin! x{spins}` else "Spin!"
		local wait = math.ceil(getWait())
		hint.Text = if spins > 0
			then "Every game you play adds a spin"
			else string.format(
				"Play a game for a spin, or wait %d:%02d",
				wait // 60,
				wait % 60
			)
	end
	spin.Activated:Connect(function()
		if not isSpinning and Module.countSpins() > 0 then
			ReplicatedStorage.Remotes.Wheel:FireServer()
		end
	end)
	local connection = ReplicatedStorage.Remotes.Wheel.OnClientEvent:Connect(function(slice: number)
		isSpinning = true
		spinStop = os.clock() + WheelRules.SpinSeconds
		result.Text = "..."
		refresh()
		spinAsync(wheel, slice)
		isSpinning = false
		spinStop = nil
		if panel.Parent then
			result.Text = `+{formatNumber(WheelRules.Slices[slice])} OPN Coins!`
			result.TextColor3 = GREEN
			refresh()
		end
	end)
	panel.Destroying:Connect(function()
		connection:Disconnect()
	end)
	refresh()
	task.spawn(function()
		while panel.Parent do
			refresh()
			task.wait(0.5)
		end
	end)
	return panel
end

--[[
	Whether the wheel is still turning, so what it gives stays a surprise.
]]
function Module.isSpinning(): boolean
	return spinStop ~= nil and os.clock() < spinStop and ModalPanel.isOpen("Wheel")
end

return Module
