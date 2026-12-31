--!strict

--[[
	The message that the game was updated, with a button that leads to the hub.
]]

const GuiService = game:GetService("GuiService")
const Players = game:GetService("Players")
const ReplicatedStorage = game:GetService("ReplicatedStorage")
const TweenService = game:GetService("TweenService")
const UserInputService = game:GetService("UserInputService")

const NetworkPortalRules = require("../SystemPackage/NetworkPortalRules")

const INK = Color3.fromRGB(24, 16, 48)
const CARD_COLOR = Color3.fromRGB(56, 42, 108)
const GOLD = Color3.fromRGB(255, 205, 74)
const WHITE = Color3.new(1, 1, 1)
const CARD_SIZE = Vector2.new(560, 330)
-- How much of a small screen the card may fill.
const SCREEN_SHARE = 0.86
const COUNT_SECONDS = 0.1
const POP = TweenInfo.new(0.25, Enum.EasingStyle.Back)

local function round(parent: GuiObject, radius: number)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius)
	corner.Parent = parent
end

local function outline(parent: GuiObject, color: Color3)
	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Color = color
	stroke.Thickness = 4
	stroke.Parent = parent
end

local function addText(
	card: Frame,
	text: string,
	top: number,
	size: Vector2,
	color: Color3
): TextLabel
	local label = Instance.new("TextLabel")
	label.AnchorPoint = Vector2.new(0.5, 0)
	label.Position = UDim2.new(0.5, 0, 0, top)
	label.Size = UDim2.fromOffset(size.X, size.Y)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.Text = text
	label.TextColor3 = color
	label.TextScaled = true
	label.TextWrapped = true
	label.Parent = card
	return label
end

local function addButton(card: Frame): TextButton
	local button = Instance.new("TextButton")
	button.Name = "Accept"
	button.AnchorPoint = Vector2.new(0.5, 1)
	button.Position = UDim2.new(0.5, 0, 1, -28)
	button.Size = UDim2.fromOffset(260, 80)
	button.BackgroundColor3 = GOLD
	button.Font = Enum.Font.FredokaOne
	button.Text = "OK"
	button.TextColor3 = INK
	button.TextSize = 44
	-- Frees a mouse that the camera holds on to.
	button.Modal = true
	round(button, 40)
	outline(button, INK)
	button.Parent = card
	return button
end

local function build(): (ScreenGui, UIScale, TextButton, TextLabel)
	local gui = Instance.new("ScreenGui")
	gui.Name = "UpdateNotice"
	-- Over everything but the trip screen of the portal.
	gui.DisplayOrder = 49
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	gui.Enabled = false

	local shade = Instance.new("Frame")
	shade.Size = UDim2.fromScale(1, 1)
	shade.BackgroundColor3 = INK
	shade.BackgroundTransparency = 0.45
	-- Keeps clicks off what is behind it.
	shade.Active = true
	shade.Parent = gui

	local card = Instance.new("Frame")
	card.Name = "Card"
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	card.Position = UDim2.fromScale(0.5, 0.5)
	card.Size = UDim2.fromOffset(CARD_SIZE.X, CARD_SIZE.Y)
	card.BackgroundColor3 = CARD_COLOR
	round(card, 28)
	outline(card, INK)
	local scale = Instance.new("UIScale")
	scale.Parent = card
	card.Parent = shade

	addText(card, "Update available!", 28, Vector2.new(480, 62), GOLD)
	local detail = addText(card, "", 104, Vector2.new(460, 84), WHITE)
	return gui, scale, addButton(card), detail
end

local function getDetail(leavesAt: unknown): string
	if typeof(leavesAt) ~= "number" then
		return "Press OK to go to the OPN Hub, then hop back in."
	end
	local seconds = math.max(math.ceil(leavesAt - workspace:GetServerTimeNow()), 0)
	return `Going to the OPN Hub in {seconds}. Hop back in from there!`
end

local function getScale(): number
	local screen = workspace.CurrentCamera.ViewportSize * SCREEN_SHARE
	return math.min(1, screen.X / CARD_SIZE.X, screen.Y / CARD_SIZE.Y)
end

local function runAsync()
	local player = Players.LocalPlayer
	local gui, scale, button, detail = build()
	gui.Parent = player:WaitForChild("PlayerGui")
	local remote =
		ReplicatedStorage:WaitForChild(NetworkPortalRules.AcceptUpdateRemote) :: RemoteEvent

	local function showDetail()
		detail.Text = getDetail(player:GetAttribute(NetworkPortalRules.UpdateLeavesAtAttribute))
	end

	local function update()
		local isShown = player:GetAttribute(NetworkPortalRules.UpdateAttribute) == true
			and not player:GetAttribute(NetworkPortalRules.LeavingAttribute)
		if isShown == gui.Enabled then
			return
		end
		gui.Enabled = isShown
		if isShown then
			showDetail()
			scale.Scale = getScale() * 0.8
			TweenService:Create(scale, POP, { Scale = getScale() }):Play()
			if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
				GuiService.SelectedObject = button
			end
		elseif GuiService.SelectedObject == button then
			GuiService.SelectedObject = nil
		end
	end

	button.Activated:Connect(function()
		remote:FireServer()
	end)
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(function()
		scale.Scale = getScale()
	end)
	player:GetAttributeChangedSignal(NetworkPortalRules.UpdateAttribute):Connect(update)
	player:GetAttributeChangedSignal(NetworkPortalRules.LeavingAttribute):Connect(update)
	update()
	while true do
		task.wait(COUNT_SECONDS)
		if gui.Enabled then
			showDetail()
		end
	end
end

local Module = {}

function Module:Start()
	task.spawn(runAsync)
end

return Module
