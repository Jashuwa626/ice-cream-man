--!strict

const BossRules = require("../SystemPackage/BossRules")
const BossServerService = require("../SystemPackage/BossServerService")
const CriticalRules = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/ArsenalSystem/SystemPackage/CriticalRules"
)
const HitReportServerService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/ArsenalSystem/SystemPackage/HitReportServerService"
)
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
			local share = if blast.ByPlayer then 1 else BossRules.BotShare
			const direct = blast.Direct
			local isCritical = direct ~= nil and BossServerService:IsHead(direct.Part)
			local damage = power.BossDamage
				* share
				* (if isCritical then CriticalRules.Multiplier else 1)
			if not BossServerService:Hit(damage, RunnerServerService:CountPlayers()) then
				return
			end
			if blast.OnHit then
				blast.OnHit()
			end
			local isFinal = BossServerService:GetStage() ~= "Fighting"
			HitReportServerService:Report(
				blast.ByPlayer,
				blast.Position,
				HitReportServerService:GetPoints(damage),
				if isFinal then "Final" elseif isCritical then "Critical" else "Normal"
			)
		end
	end)
end

return Module
