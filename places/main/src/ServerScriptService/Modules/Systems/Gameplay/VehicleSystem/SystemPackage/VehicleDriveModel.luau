--!strict

const VehicleCatalog = require("./VehicleCatalog")

export type DriveInput = {
	Throttle: number, -- -1 to 1
	Steer: number, -- -1 (left) to 1 (right)
	IsDrifting: boolean,
	IsDisabled: boolean?, -- a zapped truck only rolls to a stop
	IsBoosting: boolean?, -- the turbo pushes it past its top speed
}

-- On top of the world's low gravity, so runners float while the truck stays
-- planted.
const EXTRA_GRAVITY = 55

const WHEEL_REACH = 3.2 -- studs from the body's underside to an unloaded wheel's contact
const SPRING_SAG = 1.1 -- studs the springs settle under the truck's own weight
const SPRING_DAMPING = 14

const COAST_DECELERATION = 22
const DISABLED_DECELERATION = 40
const DRIFT_DECELERATION = 26
const DRIFT_TURN_BOOST = 1.45
-- A nudge to catch somebody with, not a way to outrun every dodge.
const TURBO_SPEED = 14
const TURBO_ACCELERATION = 48
const SPIN_SECONDS = 0.8
const SPIN_ANGLE = math.pi * 2
-- Strong enough to pin a spinning truck to its spot.
const SPIN_GRIP = 12
const TURN_RESPONSE = 6
const HIGH_SPEED = 52
-- With its nose against a wall a truck has no speed to steer with, so after a
-- moment it turns on the spot.
const PINNED_SPEED = 3
const PINNED_SECONDS = 0.2
const PINNED_TURN_RATE = 0.9
-- A truck hung up with its wheels off the ground hops free.
const STRANDED_SECONDS = 0.8
const STRANDED_HOP = 16

const UPRIGHT_STRENGTH = 26
const UPRIGHT_DAMPING = 5

const STEEPEST_GRADE = math.sin(math.rad(14))

type Flip = {
	Axis: Vector3,
	Seconds: number,
	StartedAt: number,
	Rotation: CFrame, -- level, and what the truck lands with
}

local DriveModel = {}
DriveModel.__index = DriveModel

type DriveModelData = {
	_Chassis: BasePart,
	_Stats: VehicleCatalog.VehicleStats,
	_WheelOffsets: { Vector3 },
	_RaycastParams: RaycastParams,
	_LooseUntil: number,
	_Flip: Flip?,
	_SpinUntil: number,
	_MovedAt: number, -- when it last drove or had no reason to
	_LandedAt: number,
}

export type DriveModel = typeof(setmetatable({} :: DriveModelData, DriveModel))

local Module = {}

-- Studs from the body's underside to the ground on settled springs.
Module.RestHeight = WHEEL_REACH - SPRING_SAG

--[[
	Returns where the four wheels hang from a body of the given size, relative
	to its center.
]]
function Module.getWheelOffsets(size: Vector3): { Vector3 }
	local across = size.X / 2 - 0.9
	local along = size.Z / 2 - 2.6
	local offsets: { Vector3 } = {}
	for _, x in { -across, across } do
		for _, z in { -along, along } do
			table.insert(offsets, Vector3.new(x, -size.Y / 2, z))
		end
	end
	return offsets
end

--[[
	Returns the fastest a truck goes forward on the slope it is facing.
]]
function Module.getTopSpeed(stats: VehicleCatalog.VehicleStats, forward: Vector3): number
	local downhill = math.clamp(-forward.Y / STEEPEST_GRADE, -1, 1)
	return math.lerp(stats.UphillSpeed, stats.DownhillSpeed, (downhill + 1) / 2)
end

--[[
	Drives a chassis with impulses. Run it only where the chassis is simulated:
	on the driver's client, or on the server for a bot. The ground is whatever
	is inside groundFolder.
]]
function Module.new(
	chassis: BasePart,
	stats: VehicleCatalog.VehicleStats,
	groundFolder: Instance
): DriveModel
	local raycastParams = RaycastParams.new()
	raycastParams.FilterType = Enum.RaycastFilterType.Include
	raycastParams.FilterDescendantsInstances = { groundFolder }
	raycastParams.RespectCanCollide = true

	return setmetatable(
		{
			_Chassis = chassis,
			_Stats = stats,
			_WheelOffsets = Module.getWheelOffsets(chassis.Size),
			_RaycastParams = raycastParams,
			_LooseUntil = 0,
			_Flip = nil,
			_SpinUntil = 0,
			_MovedAt = os.clock(),
			_LandedAt = os.clock(),
		} :: DriveModelData,
		DriveModel
	)
end

--[[
	Throws the truck and takes its grip away for a moment, so the tires don't
	cancel the throw.
]]
function DriveModel.Launch(self: DriveModel, velocity: Vector3, looseSeconds: number)
	local chassis = self._Chassis
	chassis.AssemblyLinearVelocity = velocity
	chassis.AssemblyAngularVelocity += Vector3.yAxis * 2.5
	self._LooseUntil = os.clock() + looseSeconds * (self._Stats.UnsettledShare or 1)
end

--[[
	Throws the truck into one full somersault that ends level, facing the way it
	did before.
]]
function DriveModel.Flip(self: DriveModel, velocity: Vector3, axis: Vector3, seconds: number)
	local chassis = self._Chassis
	local look = chassis.CFrame.LookVector * Vector3.new(1, 0, 1)
	local heading = if look.Magnitude > 0.1 then look.Unit else -Vector3.zAxis
	chassis.AssemblyLinearVelocity = velocity
	self._Flip = {
		Axis = axis,
		Seconds = seconds,
		StartedAt = os.clock(),
		Rotation = CFrame.lookAlong(Vector3.zero, heading),
	}
end

--[[
	Stops the truck dead and whirls it around once on the spot, as on a
	banana peel, so whoever threw the peel gets away. It ends up pointing about
	where it was.
]]
function DriveModel.SpinOut(self: DriveModel)
	local chassis = self._Chassis
	chassis.AssemblyLinearVelocity *= Vector3.yAxis
	self._SpinUntil = os.clock() + SPIN_SECONDS * (self._Stats.UnsettledShare or 1)
end

-- Posing the turn directly, instead of spinning it with forces, is what makes
-- it always land on its wheels. Returns whether a flip is running.
function DriveModel._ApplyFlip(self: DriveModel): boolean
	local flip = self._Flip
	if not flip then
		return false
	end
	local chassis = self._Chassis
	local progress = math.min((os.clock() - flip.StartedAt) / flip.Seconds, 1)
	local turn = CFrame.fromAxisAngle(flip.Axis, progress * math.pi * 2)
	chassis.CFrame = CFrame.new(chassis.Position) * turn * flip.Rotation
	chassis.AssemblyAngularVelocity = Vector3.zero
	if progress >= 1 then
		self._Flip = nil
	end
	return true
end

function DriveModel._ApplySprings(self: DriveModel, deltaTime: number): (number, Vector3)
	local chassis = self._Chassis
	local cframe = chassis.CFrame
	local down = -cframe.UpVector
	local mass = chassis.AssemblyMass
	local stiffness = (workspace.Gravity + EXTRA_GRAVITY) / (4 * SPRING_SAG)
	local contacts = 0
	local normalSum = Vector3.zero

	for _, offset in self._WheelOffsets do
		-- Starting a stud inside the body keeps the ray above ground when the
		-- springs bottom out.
		local origin = cframe * (offset + Vector3.yAxis)
		local hit = workspace:Raycast(origin, down * (WHEEL_REACH + 1), self._RaycastParams)
		if not hit then
			continue
		end
		contacts += 1
		normalSum += hit.Normal

		local compression = WHEEL_REACH + 1 - hit.Distance
		local springSpeed = chassis:GetVelocityAtPosition(origin):Dot(hit.Normal)
		local push = stiffness * compression - SPRING_DAMPING / 4 * springSpeed
		if push > 0 then
			chassis:ApplyImpulseAtPosition(hit.Normal * (push * mass * deltaTime), origin)
		end
	end

	return contacts, if contacts > 0 then normalSum.Unit else Vector3.yAxis
end

function DriveModel._ApplyUpright(
	self: DriveModel,
	up: Vector3,
	yawChange: number,
	deltaTime: number
)
	local chassis = self._Chassis
	local spin = chassis.AssemblyAngularVelocity
	local tumble = spin - up * spin:Dot(up)
	local tilt = chassis.CFrame.UpVector:Cross(up)
	-- An upside-down truck has no tilt axis to correct, so it rolls sideways.
	if chassis.CFrame.UpVector:Dot(up) < -0.95 then
		tilt = chassis.CFrame.LookVector
	end
	local acceleration = tilt * UPRIGHT_STRENGTH
		- tumble * UPRIGHT_DAMPING
		+ up * (yawChange / deltaTime)
	chassis:ApplyAngularImpulse(chassis:AngularAccelerationToTorque(acceleration) * deltaTime)
end

function DriveModel._GetTopSpeed(self: DriveModel, throttle: number, forward: Vector3): number
	if throttle < 0 then
		return self._Stats.ReverseSpeed
	end
	return Module.getTopSpeed(self._Stats, forward)
end

function DriveModel._GetSpeedChange(
	self: DriveModel,
	input: DriveInput,
	speed: number,
	forward: Vector3,
	deltaTime: number
): number
	local stats = self._Stats
	local target = input.Throttle * self:_GetTopSpeed(input.Throttle, forward)
	local rate = stats.Acceleration
	if input.IsDisabled then
		target = 0
		rate = DISABLED_DECELERATION
	elseif input.IsDrifting then
		target = 0
		rate = DRIFT_DECELERATION
	elseif input.IsBoosting and input.Throttle > -0.05 then
		target = self:_GetTopSpeed(1, forward) + TURBO_SPEED
		rate = TURBO_ACCELERATION
	elseif math.abs(input.Throttle) < 0.05 then
		target = 0
		rate = COAST_DECELERATION
	elseif target * speed < 0 and math.abs(speed) > 3 then
		rate = stats.Braking
	end
	return math.clamp(target - speed, -rate * deltaTime, rate * deltaTime)
end

function DriveModel._GetYawRate(self: DriveModel, input: DriveInput, speed: number): number
	if input.IsDisabled then
		return 0
	end
	local stats = self._Stats
	local pace = math.abs(speed)
	local limit = math.lerp(
		stats.TurnRate,
		stats.HighSpeedTurnRate,
		math.clamp((pace - 25) / (HIGH_SPEED - 25), 0, 1)
	)
	local yawRate = math.min(pace / stats.TurnRadius, limit)
	if input.IsDrifting then
		yawRate *= DRIFT_TURN_BOOST
	end
	-- Pinned, the truck turns the way it would if it were rolling.
	if os.clock() - self._MovedAt > PINNED_SECONDS then
		return -input.Steer * math.max(yawRate, PINNED_TURN_RATE) * math.sign(input.Throttle)
	end
	return -input.Steer * yawRate * math.sign(speed)
end

-- Notes whether the truck is held up, on its wheels or off them.
function DriveModel._CheckHeldUp(self: DriveModel, input: DriveInput, contacts: number)
	local chassis = self._Chassis
	local now = os.clock()
	local pace = chassis.AssemblyLinearVelocity.Magnitude
	if pace > PINNED_SPEED or math.abs(input.Throttle) < 0.3 or input.IsDisabled then
		self._MovedAt = now
	end
	if contacts >= 2 or pace > PINNED_SPEED then
		self._LandedAt = now
	elseif now - self._LandedAt > STRANDED_SECONDS and math.abs(input.Throttle) > 0.3 then
		self._LandedAt = now
		local forward = chassis.CFrame.LookVector * math.sign(input.Throttle)
		chassis:ApplyImpulse((Vector3.yAxis + forward) * STRANDED_HOP * chassis.AssemblyMass)
	end
end

--[[
	Advances the truck by one physics frame. Call it from
	RunService.PreSimulation.
]]
function DriveModel.Step(self: DriveModel, input: DriveInput, deltaTime: number)
	local chassis = self._Chassis
	local mass = chassis.AssemblyMass
	local velocity = chassis.AssemblyLinearVelocity
	local extraGravity = Vector3.yAxis * -EXTRA_GRAVITY
	chassis:ApplyImpulse(extraGravity * (mass * deltaTime))
	if self:_ApplyFlip() then
		return
	end

	local contacts, normal = self:_ApplySprings(deltaTime)
	self:_CheckHeldUp(input, contacts)
	if contacts < 2 or os.clock() < self._LooseUntil then
		self:_ApplyUpright(Vector3.yAxis, 0, deltaTime)
		return
	end

	local look = chassis.CFrame.LookVector
	local forward = (look - normal * look:Dot(normal)).Unit
	local right = forward:Cross(normal)
	local speed = velocity:Dot(forward)
	local slide = velocity:Dot(right)

	-- Top speeds already differ uphill and downhill, so the pull along the
	-- slope is removed and a parked truck stays parked.
	local gravity = Vector3.yAxis * -(workspace.Gravity + EXTRA_GRAVITY)
	local slopePull = gravity - normal * gravity:Dot(normal)

	local isSpinning = os.clock() < self._SpinUntil
	local grip = if input.IsDrifting then self._Stats.DriftGrip else self._Stats.Grip
	local speedChange = self:_GetSpeedChange(input, speed, forward, deltaTime)
	local yawRate = self:_GetYawRate(input, speed)
	if isSpinning then
		grip = SPIN_GRIP
		speedChange = -speed * (1 - math.exp(-grip * deltaTime))
		yawRate = SPIN_ANGLE / (SPIN_SECONDS * (self._Stats.UnsettledShare or 1))
	end
	local change = forward * speedChange
		- right * (slide * (1 - math.exp(-grip * deltaTime)))
		- slopePull * deltaTime
	chassis:ApplyImpulse(change * mass)

	local yaw = chassis.AssemblyAngularVelocity:Dot(normal)
	local response = TURN_RESPONSE * (self._Stats.ControlShare or 1)
	local yawChange = (yawRate - yaw) * (1 - math.exp(-response * deltaTime))
	self:_ApplyUpright(normal, yawChange, deltaTime)
end

return Module
