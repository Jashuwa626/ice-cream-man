--!strict

--[[
	Covers the screen while a player is on the way to the hub, and says so when the
	trip falls through.
]]

const Players = game:GetService("Players")
const TweenService = game:GetService("TweenService")

const NetworkPortalRules = require("../SystemPackage/NetworkPortalRules")

const COVER_COLOR = Color3.fromRGB(24, 16, 48)
const FADE = TweenInfo.new(0.4)
const TRIP_TEXT = "Off to the OPN Hub!"
const SAVING_TEXT = "Saving your OPN Coins..."
const NOT_SAVED_TEXT = "Your OPN Coins aren't saved yet. Try again in a moment."
const FAILED_TEXT = "Couldn't get to the hub. Try again."
const NOTE_SECONDS = 3

local function createLabel(parent: Instance, position: UDim2): TextLabel
	local label = Instance.new("TextLabel")
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Position = position
	label.Size = UDim2.fromScale(0.8, 0.1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextScaled = true
	label.TextTransparency = 1
	label.Text = ""
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = 56
	limit.Parent = label
	label.Parent = parent
	return label
end

local function buildAsync()
	local player = Players.LocalPlayer
	local gui = Instance.new("ScreenGui")
	gui.Name = "NetworkPortalHud"
	gui.DisplayOrder = 50
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false

	local cover = Instance.new("Frame")
	cover.Size = UDim2.fromScale(1, 1)
	cover.BackgroundColor3 = COVER_COLOR
	cover.BackgroundTransparency = 1
	cover.Parent = gui
	local destination = createLabel(cover, UDim2.fromScale(0.5, 0.5))
	destination.Text = TRIP_TEXT
	local note = createLabel(gui, UDim2.fromScale(0.5, 0.2))
	gui.Parent = player:WaitForChild("PlayerGui")

	player:GetAttributeChangedSignal(NetworkPortalRules.LeavingAttribute):Connect(function()
		local hidden = if player:GetAttribute(NetworkPortalRules.LeavingAttribute) then 0 else 1
		TweenService:Create(cover, FADE, { BackgroundTransparency = hidden }):Play()
		TweenService:Create(destination, FADE, { TextTransparency = hidden }):Play()
	end)
	player:GetAttributeChangedSignal(NetworkPortalRules.SavingAttribute):Connect(function()
		const isSaving = player:GetAttribute(NetworkPortalRules.SavingAttribute)
		destination.Text = if isSaving then SAVING_TEXT else TRIP_TEXT
	end)
	player:GetAttributeChangedSignal(NetworkPortalRules.FailuresAttribute):Connect(function()
		local failures = player:GetAttribute(NetworkPortalRules.FailuresAttribute)
		note.Text = if player:GetAttribute(NetworkPortalRules.NotSavedAttribute)
			then NOT_SAVED_TEXT
			else FAILED_TEXT
		note.TextTransparency = 0
		task.wait(NOTE_SECONDS)
		-- A newer failure keeps the note up for its own time.
		if player:GetAttribute(NetworkPortalRules.FailuresAttribute) == failures then
			TweenService:Create(note, FADE, { TextTransparency = 1 }):Play()
		end
	end)
end

local Module = {}

function Module:Start()
	task.spawn(buildAsync)
end

return Module
