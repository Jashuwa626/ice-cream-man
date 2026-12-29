--!strict

const CollectionService = game:GetService("CollectionService")
const Players = game:GetService("Players")

const InviteClientService = require("../SystemPackage/InviteClientService")

const player = Players.LocalPlayer

local Module = {}

local function onPromptAdded(prompt: Instance)
	if prompt:IsA("ProximityPrompt") then
		prompt.Triggered:Connect(function(by: Player)
			if by == player then
				InviteClientService:PromptAsync()
			end
		end)
	end
end

function Module:Start()
	CollectionService:GetInstanceAddedSignal("InvitePrompt"):Connect(onPromptAdded)
	for _, prompt in CollectionService:GetTagged("InvitePrompt") do
		onPromptAdded(prompt)
	end
end

return Module
