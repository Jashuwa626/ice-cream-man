--!strict

const CollectionService = game:GetService("CollectionService")
const Players = game:GetService("Players")
const UserInputService = game:GetService("UserInputService")

const RollClientService = require("../SystemPackage/RollClientService")

const OWNED_ATTRIBUTE = "Owns_DodgeRoll"
const SHOWCASE_TAG = "RollShowcase"
const SHOWCASE_SECONDS = 2.4

local Module = {}

local function isRollKey(key: Enum.KeyCode): boolean
	return key == Enum.KeyCode.LeftShift
		or key == Enum.KeyCode.RightShift
		or key == Enum.KeyCode.ButtonB
end

function Module:Init()
	-- Owners can also practice in the hub, right after they buy it.
	RollClientService:SetRule(function()
		return Players.LocalPlayer:GetAttribute(OWNED_ATTRIBUTE) == true
	end)
	UserInputService.InputBegan:Connect(function(input: InputObject, isHandled: boolean)
		if isRollKey(input.KeyCode) and not isHandled then
			RollClientService:TryRoll()
		end
	end)
end

function Module:Start()
	task.spawn(function()
		while true do
			for _, showcase in CollectionService:GetTagged(SHOWCASE_TAG) do
				if showcase:IsA("Model") then
					RollClientService:Play(showcase)
				end
			end
			task.wait(SHOWCASE_SECONDS)
		end
	end)
end

return Module
