--!strict

const CollectionService = game:GetService("CollectionService")

local Module = {}

-- Parts with this tag are what a rocket can lock on to.
Module.TargetTag = "RocketTarget"

const LONGEST_LOCK = 340
-- The one locked on to already keeps the lock while another is barely closer.
const KEEP_ANGLE = math.rad(6)
-- A player who aims this close to a target locks on to it. Their screen does the same.
const LOCK_ANGLE = math.rad(5)
-- Radians a second. A truck that swerves behind something still gets away.
const TURN_RATE = 1

local function getAngle(from: Vector3, look: Vector3, to: Vector3): number
	local offset = to - from
	return if offset.Magnitude > 0.1 then look:Angle(offset) else 0
end

--[[
	Returns the target nearest to the middle of a view, or nil with none inside the
	widest angle.
]]
function Module.choose(
	eye: Vector3,
	look: Vector3,
	targets: { BasePart },
	widest: number,
	current: BasePart?
): BasePart?
	local best: BasePart? = nil
	local bestAngle = widest
	for _, target in targets do
		local angle = getAngle(eye, look, target.Position)
		if target == current then
			angle -= KEEP_ANGLE
		end
		if angle <= bestAngle and (target.Position - eye).Magnitude <= LONGEST_LOCK then
			best = target
			bestAngle = angle
		end
	end
	return best
end

--[[
	Returns a rocket's velocity after it turned toward its target for a while. One that
	flew past its target goes on straight.
]]
function Module.steer(
	velocity: Vector3,
	position: Vector3,
	goal: Vector3,
	deltaTime: number
): Vector3
	local offset = goal - position
	if offset.Magnitude < 1 or velocity:Dot(offset) <= 0 then
		return velocity
	end
	local angle = velocity:Angle(offset)
	local share = if angle > 0.0001 then math.min(TURN_RATE * deltaTime / angle, 1) else 1
	return velocity.Unit:Lerp(offset.Unit, share).Unit * velocity.Magnitude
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

--[[
	Returns the target a player who aims this way is locked on to, or nil.
]]
function Module.findTarget(origin: Vector3, direction: Vector3): BasePart?
	local target = Module.choose(origin, direction, Module.getTargets(), LOCK_ANGLE)
	return if target and Module.canSee(origin, target) then target else nil
end

return Module
