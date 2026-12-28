--!strict

const CollectionService = game:GetService("CollectionService")
const GuiService = game:GetService("GuiService")
const Players = game:GetService("Players")

const WheelPanel = require("./WheelPanel")

const CHASE_SECONDS = 0.35
const LIT = Color3.fromRGB(255, 236, 170)
const UNLIT = Color3.fromRGB(176, 110, 74)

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

-- Every third light is on, and they run around the rim.
local function chaseLightsAsync()
	local step = 0
	while true do
		for _, bulb in CollectionService:GetTagged("WheelBulb") do
			local index = bulb:GetAttribute("Index")
			if bulb:IsA("BasePart") and typeof(index) == "number" then
				bulb.Color = if (index - step) % 3 == 0 then LIT else UNLIT
			end
		end
		if not GuiService.ReducedMotionEnabled then
			step += 1
		end
		task.wait(CHASE_SECONDS)
	end
end

function Module:Start()
	task.spawn(chaseLightsAsync)
	CollectionService:GetInstanceAddedSignal("WheelPrompt"):Connect(onPromptAdded)
	for _, prompt in CollectionService:GetTagged("WheelPrompt") do
		onPromptAdded(prompt)
	end
end

return Module
