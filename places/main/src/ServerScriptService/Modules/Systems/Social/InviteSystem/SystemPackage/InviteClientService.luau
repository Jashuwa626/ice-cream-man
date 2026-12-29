--!strict

const Players = game:GetService("Players")
const SocialService = game:GetService("SocialService")

local Module = {}

--[[
	Opens Roblox's own window to invite friends. Returns whether it opened.
]]
function Module:PromptAsync(): boolean
	const player = Players.LocalPlayer
	-- Both calls throw outside a published game and for accounts that may not
	-- send invites.
	local hasOpened, canInvite = pcall(function()
		local canSend = SocialService:CanSendGameInviteAsync(player)
		if canSend then
			SocialService:PromptGameInvite(player)
		end
		return canSend
	end)
	return hasOpened and canInvite
end

return Module
