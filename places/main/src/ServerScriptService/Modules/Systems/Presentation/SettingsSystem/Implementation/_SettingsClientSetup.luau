--!strict

const Players = game:GetService("Players")
const SoundService = game:GetService("SoundService")
const UserInputService = game:GetService("UserInputService")

const AnnouncerClientService = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/AnnouncerSystem/SystemPackage/AnnouncerClientService"
)
const HudView = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/HudSystem/SystemPackage/HudView"
)
const KnockoutClientService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/RunnerSystem/SystemPackage/KnockoutClientService"
)
const MusicClientService = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/MusicSystem/SystemPackage/MusicClientService"
)
const SettingsClientService = require("../SystemPackage/SettingsClientService")
const SettingsRules = require("../SystemPackage/SettingsRules")
const ShakeClientService = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/EffectsSystem/SystemPackage/ShakeClientService"
)
const TalkBeeps = require("@game/ServerScriptService/Modules/Utilities/TalkBeeps")

const MINT = Color3.fromRGB(146, 219, 205)
const MUTED_COLOR = Color3.fromRGB(255, 160, 185)
const MUTE_KEY = Enum.KeyCode.M

local Module = {}

local sounds: SoundGroup

-- Every sound but the music goes through one group, so one number sets them all.
local function addToGroup(instance: Instance)
	if instance:IsA("Sound") and not string.find(instance.Name, "Music") then
		instance.SoundGroup = sounds
	end
end

local function watch(parent: Instance)
	parent.DescendantAdded:Connect(addToGroup)
	for _, descendant in parent:GetDescendants() do
		addToGroup(descendant)
	end
end

local function toggleMute()
	SettingsClientService:Change({ IsMusicMuted = not SettingsClientService:Get().IsMusicMuted })
end

-- It stays in the same corner in town and in a game.
local function buildMuteButton()
	local gui = Instance.new("ScreenGui")
	gui.Name = "MuteButton"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 6
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	local button = HudView.createButton({
		Name = "Mute",
		Text = "\u{266B}",
		Size = UDim2.fromOffset(46, 46),
		Color = MINT,
	}, gui)
	HudView.observeTouch(function(hasTouch)
		button.AnchorPoint = Vector2.new(0, if hasTouch then 0 else 1)
		button.Position = if hasTouch then UDim2.fromOffset(12, 6) else UDim2.new(0, 12, 1, -10)
	end)
	button.TextSize = 28
	button.Visible = true
	button.Activated:Connect(toggleMute)
	local slash = Instance.new("Frame")
	slash.Name = "Slash"
	slash.AnchorPoint = Vector2.new(0.5, 0.5)
	slash.Position = UDim2.fromScale(0.5, 0.5)
	slash.Size = UDim2.fromOffset(44, 5)
	slash.Rotation = -45
	slash.BackgroundColor3 = Color3.fromRGB(176, 36, 52)
	slash.BorderSizePixel = 0
	slash.Parent = button
	SettingsClientService:Observe(function(settings)
		slash.Visible = settings.IsMusicMuted
		button.BackgroundColor3 = if settings.IsMusicMuted then MUTED_COLOR else MINT
	end)
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
end

function Module:Init()
	sounds = Instance.new("SoundGroup")
	sounds.Name = "Sounds"
	sounds.Parent = SoundService
	watch(SoundService)
	watch(workspace)
end

function Module:Start()
	SettingsClientService:Observe(function(settings)
		sounds.Volume = settings.Sounds / SettingsRules.Loudest
		MusicClientService:SetMuted(settings.IsMusicMuted)
		MusicClientService:SetVolume(settings.Music / SettingsRules.Loudest)
		AnnouncerClientService:SetSpeaking(settings.HasVoice)
		TalkBeeps.setLoudness(if settings.HasVoice then 1 else 0)
		KnockoutClientService:SetCalm(settings.HasCalmCamera)
		ShakeClientService:SetCalm(settings.HasCalmCamera)
	end)
	UserInputService.InputBegan:Connect(function(input: InputObject, wasHandled: boolean)
		if input.KeyCode == MUTE_KEY and not wasHandled then
			toggleMute()
		end
	end)
	task.spawn(function()
		local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
		watch(playerGui)
		buildMuteButton()
	end)
end

return Module
