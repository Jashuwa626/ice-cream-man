--!strict

const RunService = game:GetService("RunService")

export type Shot = {
	Seconds: number,
	FieldOfView: number,
	-- Where the camera is and what it looks at, as the shot starts and ends.
	From: { Eye: Vector3, Target: Vector3 },
	To: { Eye: Vector3, Target: Vector3 },
}

const STEP_NAME = "IntroShots"

local Module = {}

local version = 0

--[[
	Plays camera shots one after another over any other camera, then hands the
	camera back.
]]
function Module:PlayAsync(shots: { Shot }, isStill: boolean)
	version += 1
	local playVersion = version
	local startedAt = os.clock()
	local total = 0
	for _, shot in shots do
		total += shot.Seconds
	end
	RunService:BindToRenderStep(STEP_NAME, Enum.RenderPriority.Camera.Value + 5, function()
		local camera = workspace.CurrentCamera
		local time = math.min(os.clock() - startedAt, total - 0.001)
		for _, shot in shots do
			if time >= shot.Seconds then
				time -= shot.Seconds
				continue
			end
			local share = if isStill then 0.5 else time / shot.Seconds
			camera.CameraType = Enum.CameraType.Scriptable
			camera.FieldOfView = shot.FieldOfView
			camera.CFrame = CFrame.lookAt(
				shot.From.Eye:Lerp(shot.To.Eye, share),
				shot.From.Target:Lerp(shot.To.Target, share)
			)
			break
		end
	end)
	while playVersion == version and os.clock() - startedAt < total do
		task.wait()
	end
	if playVersion == version then
		Module:Stop()
	end
end

function Module:Stop()
	version += 1
	RunService:UnbindFromRenderStep(STEP_NAME)
end

return Module
