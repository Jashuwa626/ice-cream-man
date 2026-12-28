--!strict

const CollectionService = game:GetService("CollectionService")
const Players = game:GetService("Players")
const SocialService = game:GetService("SocialService")

const player = Players.LocalPlayer

local Module = {}

local function inviteAsync()
	-- Both calls throw outside a published game and for accounts that may not
	-- send invites.
	pcall(function()
		if SocialService:CanSendGameInviteAsync(player) then
			SocialService:PromptGameInvite(player)
		end
	end)
end

local function onPromptAdded(prompt: Instance)
	if prompt:IsA("ProximityPrompt") then
		prompt.Triggered:Connect(function(by: Player)
			if by == player then
				inviteAsync()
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
