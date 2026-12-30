--!strict

const HubServerService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/HubSystem/SystemPackage/HubServerService"
)
const UpdateNoticeServerService = require("../SystemPackage/UpdateNoticeServerService")

local Module = {}

function Module:Start()
	UpdateNoticeServerService:Watch(function(player: Player): boolean
		-- A box that is opening shows its prize first.
		return table.find(HubServerService:GetInHub(), player) ~= nil
			and not player:GetAttribute("IsOpeningBox")
	end)
end

return Module
