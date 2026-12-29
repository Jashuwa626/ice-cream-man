--!strict

const RollServerService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/RollSystem/SystemPackage/RollServerService"
)
const RunnerServerService = require("../SystemPackage/RunnerServerService")

-- As long as the whole roll, and the trip its message takes.
const SAFE_SECONDS = 0.95

local Module = {}

function Module:Init()
	RollServerService:OnRolled(function(player)
		local runner = RunnerServerService:Find(player)
		if runner then
			RunnerServerService:Dodge(runner, SAFE_SECONDS)
		end
	end)
end

return Module
