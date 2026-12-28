--!strict

const BossServerService = require("../SystemPackage/BossServerService")
const RocketServerService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/ArsenalSystem/SystemPackage/RocketServerService"
)
const RunnerServerService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/RunnerSystem/SystemPackage/RunnerServerService"
)

const BLAST_REACH = 5

local Module = {}

function Module:Init()
	RocketServerService:OnBlast(function(blast)
		if BossServerService:IsReached(blast.Position, BLAST_REACH) then
			BossServerService:HitWithRocket(blast.IsGolden, #RunnerServerService:GetAlive())
		end
	end)
end

return Module
