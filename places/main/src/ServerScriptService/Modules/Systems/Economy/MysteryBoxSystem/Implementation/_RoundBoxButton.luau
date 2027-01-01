--!strict

--[[
	Opens a box somebody has while they are in a game or watch one. It sells none: that
	takes the shop in the hub, which shows the chances first.
]]

const Players = game:GetService("Players")
const ReplicatedStorage = game:GetService("ReplicatedStorage")
const RunService = game:GetService("RunService")

const BoxSceneClientService = require(
	"@game/ServerScriptService/Modules/Systems/Core/OpnSystem/SystemPackage/BoxSceneClientService"
)
const HudView = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/HudSystem/SystemPackage/HudView"
)

const COLOR = Color3.fromRGB(255, 205, 84)
const SIZE = UDim2.fromOffset(132, 48)

local Module = {}

function Module.start(isInHub: () -> boolean)
	local player = Players.LocalPlayer
	local gui = Instance.new("ScreenGui")
	gui.Name = "RoundBox"
	gui.ResetOnSpawn = false
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	local button = HudView.createButton({
		Name = "OpenBox",
		Text = "",
		Size = SIZE,
		Color = COLOR,
	}, gui)
	button.AnchorPoint = Vector2.new(1, 0)
	button.Position = UDim2.new(1, -14, 0, 8)
	button.Activated:Connect(function()
		ReplicatedStorage.Remotes.Shop:FireServer("OpenBox")
	end)
	task.spawn(function()
		gui.Parent = player:WaitForChild("PlayerGui")
	end)
	RunService.Heartbeat:Connect(function()
		local boxes = player:GetAttribute("Boxes")
		local count = if typeof(boxes) == "number" then boxes else 0
		button.Visible = count > 0 and not isInHub() and not BoxSceneClientService:IsPlaying()
		button.Text = `Open box ({count})`
	end)
end

return Module
