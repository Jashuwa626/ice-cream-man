--!strict

const BossServerService = require("../SystemPackage/BossServerService")
const RocketServerService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/ArsenalSystem/SystemPackage/RocketServerService"
)
const RunnerServerService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/RunnerSystem/SystemPackage/RunnerServerService"
)

const LEAST_REACH = 5

local Module = {}

function Module:Init()
	RocketServerService:OnBlast(function(blast)
		local power = blast.Power
		if BossServerService:IsReached(blast.Position, math.max(power.Radius, LEAST_REACH)) then
			local hasHit = BossServerService:Hit(power.BossDamage, #RunnerServerService:GetAlive())
			if hasHit and blast.OnHit then
				blast.OnHit()
			end
		end
	end)
end

return Module
