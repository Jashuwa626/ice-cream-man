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
const WHEEL_SIZE = 300
const PLUM = Color3.fromRGB(52, 36, 48)
const CREAM = Color3.fromRGB(255, 250, 240)
const GOLD = Color3.fromRGB(255, 205, 84)
const GREEN = Color3.fromRGB(150, 240, 150)
const GRAY = Color3.fromRGB(150, 134, 148)
const WAFFLE = Color3.fromRGB(196, 126, 70)
-- Neighboring slices never share a color, and the best one is the only gold.
const FLAVORS = {
	Color3.fromRGB(255, 158, 184),
	Color3.fromRGB(255, 242, 222),
	Color3.fromRGB(146, 219, 205),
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

local function buildWheel(parent: Instance): Frame
	local count = #WheelRules.Slices
	local step = 360 / count
	local wheel = Instance.new("Frame")
	wheel.Name = "Wheel"
	wheel.BackgroundTransparency = 1
	wheel.AnchorPoint = Vector2.new(0.5, 0.5)
	wheel.Position = UDim2.fromOffset(24 + WHEEL_SIZE / 2, 78 + WHEEL_SIZE / 2)
	wheel.Size = UDim2.fromOffset(WHEEL_SIZE, WHEEL_SIZE)
	wheel.Rotation = angle
	wheel.Parent = parent

	local model = Instance.new("Model")
	IconKit.disc(model, RADIUS * 2.16, 0.4, IconKit.at(0, 0, -0.6), WAFFLE)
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
	end
	IconKit.disc(model, 1.7, 1, IconKit.at(0, 0, 0.3), WAFFLE)
	IconKit.disc(model, 1.2, 1.2, IconKit.at(0, 0, 0.35), CREAM)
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
		label.Position = UDim2.fromScale(0.5, 0.17)
		label.Size = UDim2.fromOffset(62, 24)
		label.Font = Enum.Font.FredokaOne
		label.Text = formatNumber(coins)
		label.TextSize = if coins >= 1000 then 23 else 20
		label.TextColor3 = PLUM
		label.Parent = spoke
	end

	local pointer = Instance.new("TextLabel")
	pointer.Name = "Pointer"
	pointer.BackgroundTransparency = 1
	pointer.AnchorPoint = Vector2.new(0.5, 0.5)
	pointer.Position = UDim2.fromOffset(24 + WHEEL_SIZE / 2, 74)
	pointer.Size = UDim2.fromOffset(40, 34)
	pointer.Font = Enum.Font.FredokaOne
	pointer.Text = "\u{25BC}"
	pointer.TextSize = 36
	pointer.TextColor3 = GOLD
	pointer.ZIndex = 3
	local stroke = Instance.new("UIStroke")
	stroke.Color = PLUM
	stroke.Thickness = 3
	stroke.Parent = pointer
	pointer.Parent = parent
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
	Opens the wheel.
]]
function Module.open()
	local panel = ModalPanel.open("Wheel", "Lucky wheel", PANEL_SIZE)
	local wheel = buildWheel(panel)
	local result = addText(panel, 32, 84, 76)
	result.Name = "Result"
	result.TextColor3 = GOLD
	result.Text = "Free coins!"
	local spin = HudView.createButton({
		Name = "Spin",
		Text = "Spin!",
		Size = UDim2.new(1, -388, 0, 74),
		Color = GOLD,
	}, panel)
	spin.Position = UDim2.fromOffset(358, 172)
	spin.TextSize = 28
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
			result.Text = `+{formatNumber(WheelRules.Slices[slice])} coins!`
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
end

--[[
	Whether the wheel is still turning, so what it gives stays a surprise.
]]
function Module.isSpinning(): boolean
	return spinStop ~= nil and os.clock() < spinStop and ModalPanel.isOpen("Wheel")
end

return Module
