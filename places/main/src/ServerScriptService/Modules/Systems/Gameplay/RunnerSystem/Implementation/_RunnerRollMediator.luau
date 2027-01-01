--!strict

const RollServerService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/RollSystem/SystemPackage/RollServerService"
)
const RunnerServerService = require("../SystemPackage/RunnerServerService")

-- As long as the dash. Rolling nonstop still leaves a runner open three quarters of
-- the time.
const SAFE_SECONDS = 0.75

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
