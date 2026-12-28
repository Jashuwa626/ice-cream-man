--!strict

const CollectionService = game:GetService("CollectionService")
const Players = game:GetService("Players")

const WheelPanel = require("./WheelPanel")

local Module = {}

local function onPromptAdded(prompt: Instance)
	if prompt:IsA("ProximityPrompt") then
		prompt.Triggered:Connect(function(by: Player)
			if by == Players.LocalPlayer then
				WheelPanel.open()
			end
		end)
	end
end

function Module:Start()
	CollectionService:GetInstanceAddedSignal("WheelPrompt"):Connect(onPromptAdded)
	for _, prompt in CollectionService:GetTagged("WheelPrompt") do
		onPromptAdded(prompt)
	end
end

return Module
