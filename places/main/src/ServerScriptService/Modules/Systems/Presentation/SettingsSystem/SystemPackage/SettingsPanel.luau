--!strict

const ModalPanel = require("../../HudSystem/SystemPackage/ModalPanel")
const SettingsClientService = require("./SettingsClientService")
const SettingsRules = require("./SettingsRules")

type Settings = SettingsRules.Settings

const PANEL_SIZE = Vector2.new(520, 432)
const PANEL_COLOR = Color3.fromRGB(34, 26, 52)
const ROW_COLOR = Color3.fromRGB(56, 44, 82)
const CREAM = Color3.fromRGB(255, 250, 240)
const GOLD = Color3.fromRGB(255, 205, 84)
const GREEN = Color3.fromRGB(150, 240, 150)
const OFF_COLOR = Color3.fromRGB(196, 184, 196)
const ROW_HEIGHT = 54
const ROW_STEP = 60

local Module = {}

local function addText(parent: Instance, text: string, position: UDim2, size: UDim2): TextLabel
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.Text = text
	label.TextSize = 20
	label.TextColor3 = CREAM
	label.Position = position
	label.Size = size
	label.Parent = parent
	return label
end

local function addButton(parent: Instance, name: string, text: string, x: number, width: number)
	local button = Instance.new("TextButton")
	button.Name = name
	button.Text = text
	button.Font = Enum.Font.FredokaOne
	button.TextSize = 22
	button.TextColor3 = PANEL_COLOR
	button.BackgroundColor3 = GOLD
	button.BorderSizePixel = 0
	button.AnchorPoint = Vector2.new(1, 0.5)
	button.Position = UDim2.new(1, x, 0.5, 0)
	button.Size = UDim2.fromOffset(width, 46)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 12)
	corner.Parent = button
	button.Parent = parent
	return button
end

local function addRow(panel: ScrollingFrame, name: string, title: string, order: number): Frame
	local row = Instance.new("Frame")
	row.Name = name
	row.BackgroundColor3 = ROW_COLOR
	row.BorderSizePixel = 0
	row.Position = UDim2.fromOffset(0, (order - 1) * ROW_STEP)
	row.Size = UDim2.new(1, -16, 0, ROW_HEIGHT)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 14)
	corner.Parent = row
	addText(row, title, UDim2.fromOffset(16, 0), UDim2.new(0, 220, 1, 0)).TextXAlignment =
		Enum.TextXAlignment.Left
	row.Parent = panel
	return row
end

local function addList(panel: Frame): ScrollingFrame
	local list = Instance.new("ScrollingFrame")
	list.Name = "List"
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.Position = UDim2.fromOffset(16, 62)
	list.Size = UDim2.new(1, -20, 1, -70)
	list.CanvasSize = UDim2.fromOffset(0, 7 * ROW_STEP - 6)
	list.ScrollBarThickness = 10
	list.Parent = panel
	return list
end

type Refresh = (settings: Settings) -> ()

local function addVolume(
	panel: ScrollingFrame,
	name: string,
	title: string,
	order: number,
	read: (settings: Settings) -> number
): Refresh
	local row = addRow(panel, name, title, order)
	local number = addText(row, "", UDim2.new(1, -136, 0, 0), UDim2.new(0, 76, 1, 0))
	local function step(change: number)
		SettingsClientService:Change({ [name] = read(SettingsClientService:Get()) + change })
	end
	local less = addButton(row, "Less", "-", -140, 54)
	less.Activated:Connect(function()
		step(-1)
	end)
	local more = addButton(row, "More", "+", -4, 54)
	more.Activated:Connect(function()
		step(1)
	end)
	return function(settings)
		local volume = read(settings)
		number.Text = if volume == 0 then "Off" else tostring(volume)
		less.BackgroundColor3 = if volume == 0 then OFF_COLOR else GOLD
		more.BackgroundColor3 = if volume == SettingsRules.Loudest then OFF_COLOR else GOLD
	end
end

local function addSwitch(
	panel: ScrollingFrame,
	name: string,
	title: string,
	order: number,
	read: (settings: Settings) -> boolean
): Refresh
	local row = addRow(panel, name, title, order)
	local button = addButton(row, "Switch", "", -4, 112)
	button.Activated:Connect(function()
		SettingsClientService:Change({ [name] = not read(SettingsClientService:Get()) })
	end)
	return function(settings)
		local isOn = read(settings)
		button.Text = if isOn then "On" else "Off"
		button.BackgroundColor3 = if isOn then GREEN else OFF_COLOR
	end
end

local refreshers: { Refresh } = {}
local isObserving = false

--[[
	Opens the settings.
]]
function Module.open()
	local panel = addList(ModalPanel.open("Settings", "Settings", PANEL_SIZE))
	refreshers = {
		addVolume(panel, "Music", "Music volume", 1, function(settings)
			return settings.Music
		end),
		addVolume(panel, "Sounds", "Sound volume", 2, function(settings)
			return settings.Sounds
		end),
		addSwitch(panel, "IsMusicMuted", "Mute music", 3, function(settings)
			return settings.IsMusicMuted
		end),
		addSwitch(panel, "HasMatchMusic", "Music in matches", 4, function(settings)
			return settings.HasMatchMusic
		end),
		addSwitch(panel, "HasVoice", "Voices", 5, function(settings)
			return settings.HasVoice
		end),
		addSwitch(panel, "HasCalmCamera", "Calm camera", 6, function(settings)
			return settings.HasCalmCamera
		end),
		addSwitch(panel, "HasBuzz", "Phone buzz", 7, function(settings)
			return settings.HasBuzz
		end),
	}
	if isObserving then
		for _, refresh in refreshers do
			refresh(SettingsClientService:Get())
		end
		return
	end
	isObserving = true
	SettingsClientService:Observe(function(settings)
		for _, refresh in refreshers do
			refresh(settings)
		end
	end)
end

return Module
