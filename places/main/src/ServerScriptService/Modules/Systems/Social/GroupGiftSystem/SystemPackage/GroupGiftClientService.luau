--!strict

const GroupService = game:GetService("GroupService")
const Players = game:GetService("Players")
const ReplicatedStorage = game:GetService("ReplicatedStorage")

const GroupGiftRules = require("./GroupGiftRules")

local Module = {}

--[[
	Asks a player to join the group, and claims the gift once they are in it.
	Somebody who joined long ago claims it right away.
]]
function Module:JoinAsync()
	const player = Players.LocalPlayer
	-- Throws when Roblox can't answer or show the window right now.
	local hasAnswer, status = pcall(function()
		if player:IsInGroupAsync(GroupGiftRules.GroupId) then
			return Enum.GroupMembershipStatus.AlreadyMember
		end
		return GroupService:PromptJoinAsync(GroupGiftRules.GroupId)
	end)
	if
		hasAnswer
		and (
			status == Enum.GroupMembershipStatus.Joined
			or status == Enum.GroupMembershipStatus.AlreadyMember
		)
	then
		ReplicatedStorage.Remotes.GroupGift:FireServer()
	end
end

return Module
