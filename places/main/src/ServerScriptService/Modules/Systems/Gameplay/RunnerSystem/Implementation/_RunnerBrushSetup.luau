--!strict

const RunService = game:GetService("RunService")

const HillCourse = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/HillSystem/SystemPackage/HillCourse"
)
const HillLayout = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/HillSystem/SystemPackage/HillLayout"
)
const RunnerServerService = require("../SystemPackage/RunnerServerService")

const CHECK_SECONDS = 0.1
const BRUSH_SHARE = 0.5

local Module = {}

local sinceCheck = 0

-- No truck gets into the beds, so whoever hides in one pays for it with their speed.
function Module:Init()
	RunService.Heartbeat:Connect(function(deltaTime)
		sinceCheck += deltaTime
		if sinceCheck < CHECK_SECONDS then
			return
		end
		sinceCheck = 0
		local course = HillCourse.getCurrent()
		for _, runner in RunnerServerService:GetAlive() do
			local spot = HillLayout.toHill(runner.Root.Position)
			local isInBrush = HillLayout.isOnRamp(runner.Root.Position)
				and HillCourse.isInBed(course, spot.X, spot.Z, 0)
			RunnerServerService:SetGroundShare(runner, if isInBrush then BRUSH_SHARE else 1)
		end
	end)
end

return Module
