--!strict

const RunService = game:GetService("RunService")

export type Target = {
	Name: string,
	Root: BasePart,
	IsTruck: boolean,
}

-- Low enough to look in under the signs and awnings runners hide behind.
const RUNNER_VIEW = Vector3.new(0, 4.5, 13)
const TRUCK_VIEW = Vector3.new(0, 15, 34)
const FOLLOW_RESPONSE = 5
const TURN_RESPONSE = 2.5
const JUMP_DISTANCE = 120
const WALL_GAP = 1
const NEAREST_VIEW = 4
const SEE_THROUGH = 0.7
const MOST_WINDOWS = 6 -- see-through parts looked past in one frame

local Module = {}

local isWatching = false
local getTargets: () -> { Target } = function()
	return {}
end
local target: Target? = nil
local leaveHandlers: { () -> () } = {}
local focus = Vector3.zero
local heading = -Vector3.zAxis
local getScenery: () -> { Instance } = function()
	return {}
end

-- Moves the view in front of any wall between it and whoever is watched, since
-- runners spend much of a round hiding indoors.
local function clearView(from: Vector3, eye: Vector3): Vector3
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = getScenery()
	local direction = (eye - from).Unit
	local start = from
	for _ = 1, MOST_WINDOWS do
		local hit = workspace:Raycast(start, eye - start, params)
		if not hit then
			return eye
		end
		if hit.Instance.Transparency < SEE_THROUGH then
			local distance = (hit.Position - from).Magnitude - WALL_GAP
			return from + direction * math.max(distance, NEAREST_VIEW)
		end
		start = hit.Position + direction * 0.05
	end
	return eye
end

-- Whoever is highest up the hill, which is where the game is decided.
local function findLeader(): Target?
	local leader: Target? = nil
	for _, candidate in getTargets() do
		if
			not leader
			or not candidate.IsTruck and candidate.Root.Position.Y > leader.Root.Position.Y
		then
			leader = candidate
		end
	end
	return leader
end

-- Turns with the target slowly, so a spinning truck can't make anybody dizzy.
local function follow(deltaTime: number)
	local camera = workspace.CurrentCamera
	if target and not target.Root:IsDescendantOf(workspace) then
		target = nil
	end
	if not target then
		target = findLeader()
	end
	if not camera or not target then
		return
	end
	local root = target.Root
	if (root.Position - focus).Magnitude > JUMP_DISTANCE then
		focus = root.Position
	end
	focus = focus:Lerp(root.Position, 1 - math.exp(-FOLLOW_RESPONSE * deltaTime))
	local flat = root.CFrame.LookVector * Vector3.new(1, 0, 1)
	if flat.Magnitude > 0.1 then
		local turned = heading:Lerp(flat.Unit, 1 - math.exp(-TURN_RESPONSE * deltaTime))
		if turned.Magnitude > 0.1 then
			heading = turned.Unit
		end
	end
	local view = if target.IsTruck then TRUCK_VIEW else RUNNER_VIEW
	local eye = CFrame.lookAlong(focus, heading) * view
	camera.CameraType = Enum.CameraType.Scriptable
	local head = focus + Vector3.yAxis * 2
	camera.CFrame = CFrame.lookAt(clearView(head, eye), head)
	camera.Focus = CFrame.new(focus)
end

--[[
	Sets who can be watched, in the order they come up.
]]
function Module:SetSource(newGetTargets: () -> { Target })
	getTargets = newGetTargets
end

--[[
	Sets what blocks the view.
]]
function Module:SetScenery(newGetScenery: () -> { Instance })
	getScenery = newGetScenery
end

function Module:IsWatching(): boolean
	return isWatching
end

function Module:GetTargetName(): string?
	return if target then target.Name else nil
end

function Module:Begin()
	if not isWatching then
		isWatching = true
		target = nil
		RunService:BindToRenderStep("Spectate", Enum.RenderPriority.Camera.Value + 2, follow)
	end
end

function Module:Stop()
	if not isWatching then
		return
	end
	isWatching = false
	target = nil
	RunService:UnbindFromRenderStep("Spectate")
	local camera = workspace.CurrentCamera
	if camera then
		camera.CameraType = Enum.CameraType.Custom
	end
end

--[[
	Asks whoever began the watching to end it.
]]
function Module:Leave()
	for _, handler in leaveHandlers do
		handler()
	end
end

function Module:OnLeave(handler: () -> ())
	table.insert(leaveHandlers, handler)
end

function Module:WatchNext()
	local targets = getTargets()
	if #targets == 0 then
		return
	end
	local index = 0
	for position, candidate in targets do
		if target and candidate.Root == target.Root then
			index = position
		end
	end
	target = targets[index % #targets + 1]
end

return Module
