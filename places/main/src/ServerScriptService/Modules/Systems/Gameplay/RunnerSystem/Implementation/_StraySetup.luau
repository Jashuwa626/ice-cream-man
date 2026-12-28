--!strict

const RunService = game:GetService("RunService")

const HillFooting = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/HillSystem/SystemPackage/HillFooting"
)
const RunnerServerService = require("../SystemPackage/RunnerServerService")

type Runner = RunnerServerService.Runner

const CHECK_SECONDS = 0.1
-- A body may brush past an edge for a moment on its way back down.
const ASTRAY_SECONDS = 0.3
const STANDING_REACH = 1 -- studs the middle of a standing runner may be off

local Module = {}

type Track = { LastSpot: CFrame?, AstraySince: number? }

local tracks: { [Runner]: Track? } = setmetatable({}, { __mode = "k" }) :: any
local sinceCheck = 0

local function check(runner: Runner)
	local track: Track = tracks[runner] or { LastSpot = nil, AstraySince = nil }
	tracks[runner] = track
	local position = runner.Root.Position
	local now = os.clock()
	if not HillFooting.isAstray(position) then
		track.AstraySince = nil
		local ground = HillFooting.findGround(position)
		if ground and math.abs(position.Y - ground.Y - 3) < STANDING_REACH then
			local look = runner.Root.CFrame.LookVector * Vector3.new(1, 0, 1)
			track.LastSpot = CFrame.lookAlong(
				ground + Vector3.yAxis * 3.2,
				if look.Magnitude > 0.1 then look else -Vector3.zAxis
			)
		end
		return
	end
	local since = track.AstraySince or now
	track.AstraySince = since
	if now - since >= ASTRAY_SECONDS and track.LastSpot then
		track.AstraySince = nil
		RunnerServerService:Place(runner, track.LastSpot :: CFrame)
	end
end

-- Whatever throws a runner about, this brings them back from past the walls, under
-- the ground, or on top of something to where they last stood.
function Module:Init()
	RunService.Heartbeat:Connect(function(deltaTime)
		sinceCheck += deltaTime
		if sinceCheck < CHECK_SECONDS or not workspace:FindFirstChild("Hill") then
			return
		end
		sinceCheck = 0
		for _, runner in RunnerServerService:GetAlive() do
			if not runner.Root.Anchored then
				check(runner)
			end
		end
	end)
end

return Module
