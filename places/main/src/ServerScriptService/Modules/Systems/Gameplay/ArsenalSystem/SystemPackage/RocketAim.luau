--!strict

const CollectionService = game:GetService("CollectionService")

local Module = {}

-- Parts with this tag are what a thumb gets help aiming at.
Module.TargetTag = "RocketTarget"

const LONGEST_HELP = 340

--[[
	Returns the target nearest to the middle of a cone, or nil with none inside it. The
	angle is from its middle to its edge.
]]
function Module.choose(eye: Vector3, look: Vector3, targets: { BasePart }, angle: number): BasePart?
	local best: BasePart? = nil
	local bestAngle = angle
	for _, target in targets do
		local offset = target.Position - eye
		local gap = if offset.Magnitude > 0.1 then look:Angle(offset) else 0
		if gap <= bestAngle and offset.Magnitude <= LONGEST_HELP then
			best = target
			bestAngle = gap
		end
	end
	return best
end

--[[
	Returns which way to fire at something that moves, so that a straight shot and it
	get to the same place.
]]
function Module.lead(from: Vector3, goal: Vector3, velocity: Vector3, speed: number): Vector3
	local seconds = (goal - from).Magnitude / speed
	return (goal + velocity * seconds - from).Unit
end

--[[
	Returns the target a line goes through, or nil.
]]
function Module.findInLine(origin: Vector3, direction: Vector3): BasePart?
	for _, target in Module.getTargets() do
		local offset = target.Position - origin
		local along = offset:Dot(direction)
		local miss = (offset - direction * along).Magnitude
		if along > 0 and miss < target.Size.Magnitude / 2 and Module.canSee(origin, target) then
			return target
		end
	end
	return nil
end

--[[
	Returns every target in the world right now.
]]
function Module.getTargets(): { BasePart }
	local targets: { BasePart } = {}
	for _, target in CollectionService:GetTagged(Module.TargetTag) do
		if target:IsA("BasePart") and target:IsDescendantOf(workspace) then
			table.insert(targets, target)
		end
	end
	return targets
end

--[[
	Whether no wall of the map stands between a spot and a target.
]]
function Module.canSee(from: Vector3, target: BasePart): boolean
	local hill = workspace:FindFirstChild("Hill")
	if not hill then
		return true
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { hill }
	params.RespectCanCollide = true
	local offset = target.Position - from
	local hit = workspace:Raycast(from, offset, params)
	-- A boss's body is part of the map, and so are its other parts around this one.
	return hit == nil
		or hit.Instance.Name == target.Name
		or (hit.Position - from).Magnitude > offset.Magnitude - target.Size.Magnitude / 2
end

return Module
