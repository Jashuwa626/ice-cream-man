--!strict

const Players = game:GetService("Players")
const ReplicatedStorage = game:GetService("ReplicatedStorage")
const RunService = game:GetService("RunService")
const SoundService = game:GetService("SoundService")
const TweenService = game:GetService("TweenService")
const UserInputService = game:GetService("UserInputService")

const HudView = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/HudSystem/SystemPackage/HudView"
)
const WheelPanel = require(
	"@game/ServerScriptService/Modules/Systems/Economy/WheelSystem/Implementation/WheelPanel"
)
const getBalance = require("../SystemPackage/getBalance")
const formatNumber = require("@game/ServerScriptService/Modules/Utilities/formatNumber")

const GOLD = Color3.fromRGB(255, 205, 84)
const RIM = Color3.fromRGB(226, 150, 40)
const POPUP_SECONDS = 2.2
const COUNT_SPEED = 9
-- Each coin in a quick run rings a little higher than the last.
const STREAK_SECONDS = 1.5
const LONGEST_STREAK = 8

local Module = {}

local player = Players.LocalPlayer
local shownCoins: number? = nil
local streak = 0
local lastCoinAt = 0
local ring: Sound
local popupOrder = 2
local isAtTop = false

local function build(): (Frame, TextLabel, UIScale)
	local gui = Instance.new("ScreenGui")
	gui.Name = "Wallet"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 5
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	local stack = HudView.createStack("Coins", UDim2.new(), Vector2.zero, gui)
	-- Beside the mute button, with messages on the side toward the middle.
	local function place()
		local hasTouch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
		local activity = player:GetAttribute("Activity")
		-- In town the settings button comes in between.
		local left = if activity == "Hub" or activity == "Queued" then 120 else 68
		stack.AnchorPoint = Vector2.new(0, if hasTouch then 0 else 1)
		stack.Position = if hasTouch then UDim2.fromOffset(left, 8) else UDim2.new(0, 68, 1, -12)
		popupOrder = if hasTouch then 2 else -1
		isAtTop = hasTouch
	end
	HudView.observeTouch(place)
	player:GetAttributeChangedSignal("Activity"):Connect(place)
	local count = HudView.createLabel("Count", 24, stack)
	local padding = count:FindFirstChildOfClass("UIPadding")
	if padding then
		padding.PaddingLeft = UDim.new(0, 42)
	end
	local icon = Instance.new("Frame")
	icon.Name = "Icon"
	icon.Size = UDim2.fromOffset(24, 24)
	icon.AnchorPoint = Vector2.new(0, 0.5)
	icon.Position = UDim2.new(0, -33, 0.5, 0)
	icon.BackgroundColor3 = GOLD
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = icon
	local stroke = Instance.new("UIStroke")
	stroke.Color = RIM
	stroke.Thickness = 3
	stroke.Parent = icon
	icon.Parent = count
	local scale = Instance.new("UIScale")
	scale.Parent = count
	gui.Parent = player:WaitForChild("PlayerGui")
	return stack, count, scale
end

local function playRing(speed: number)
	ring.PlaybackSpeed = speed
	SoundService:PlayLocalSound(ring)
end

local function hideCoin(index: number)
	local folder = workspace:FindFirstChild("HillCoins")
	for _, coin in if folder then folder:GetChildren() else {} do
		if coin:IsA("BasePart") and coin:GetAttribute("Index") == index then
			coin.Transparency = 1
		end
	end
	local now = os.clock()
	streak = if now - lastCoinAt < STREAK_SECONDS then math.min(streak + 1, LONGEST_STREAK) else 0
	lastCoinAt = now
	playRing(1 + streak * 0.08)
end

local function showPopup(stack: Frame, text: string)
	local popup = HudView.createLabel("Popup", 18, stack)
	popup.LayoutOrder = popupOrder
	popup.Text = text
	popup.TextColor3 = GOLD
	task.delay(POPUP_SECONDS, function()
		local info = TweenInfo.new(0.3)
		TweenService:Create(popup, info, { TextTransparency = 1, BackgroundTransparency = 1 })
			:Play()
		task.wait(0.3)
		popup:Destroy()
	end)
end

local function spinCoins()
	local folder = workspace:FindFirstChild("HillCoins")
	if not folder then
		return
	end
	local turn = CFrame.Angles(0, os.clock() * 2.6, 0)
	for _, coin in folder:GetChildren() do
		if coin:IsA("BasePart") then
			coin.CFrame = CFrame.new(coin.Position) * turn
		end
	end
end

function Module:Init()
	ring = Instance.new("Sound")
	ring.Name = "CoinRing"
	ring.SoundId = "rbxassetid://9120519034"
	ring.Volume = 0.45
	ring.Parent = SoundService
end

function Module:Start()
	task.spawn(function()
		local stack, count, scale = build()
		ReplicatedStorage.Remotes.Coins.OnClientEvent:Connect(
			function(amount: number, reason: string, coinIndex: number?)
				if coinIndex then
					hideCoin(coinIndex)
				elseif amount > 0 then
					showPopup(stack, `+{formatNumber(amount)}  {reason}`)
					playRing(1.25)
				else
					showPopup(stack, reason)
				end
				if amount > 0 then
					scale.Scale = 1.15
					TweenService
						:Create(scale, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Scale = 1 })
						:Play()
				end
			end
		)
		RunService.RenderStepped:Connect(function(deltaTime: number)
			spinCoins()
			-- The boss's health bar takes this spot on a phone.
			const stage = ReplicatedStorage.RoundState:GetAttribute("BossStage")
			const hasBar = player:GetAttribute("Activity") ~= "Hub"
				and (stage == "Fighting" or stage == "Falling")
			stack.Visible = not (isAtTop and hasBar)
			local coins = getBalance(player)
			if not coins then
				count.Text = "Loading"
				return
			elseif WheelPanel.isSpinning() then
				return
			end
			-- The number rolls up to its new value.
			local shown = shownCoins or coins
			shown += (coins - shown) * math.min(deltaTime * COUNT_SPEED, 1)
			if math.abs(coins - shown) < 1 then
				shown = coins
			end
			shownCoins = shown
			count.Text = formatNumber(math.round(shown))
		end)
	end)
end

return Module
