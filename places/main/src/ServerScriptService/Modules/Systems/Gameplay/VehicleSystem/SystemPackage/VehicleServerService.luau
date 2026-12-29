--!strict

const Players = game:GetService("Players")
const ReplicatedStorage = game:GetService("ReplicatedStorage")
const RunService = game:GetService("RunService")

const CollisionGroups = require("@game/ServerScriptService/Modules/Utilities/CollisionGroups")
const VehicleCatalog = require("./VehicleCatalog")
const VehicleDriveModel = require("./VehicleDriveModel")
const VehicleModelBuilder = require("./VehicleModelBuilder")

type DriveInput = VehicleDriveModel.DriveInput

export type Driver = {
	Player: Player?, -- nil for a bot
	Character: Model?,
	-- A bot's steering, read every physics frame.
	GetInput: (() -> DriveInput)?,
	-- Returns the stats with a bot's skills on top. A player's client has its own.
	Tune: ((model: Model, stats: VehicleCatalog.VehicleStats) -> VehicleCatalog.VehicleStats)?,
}

export type Track = {
	Ground: Instance, -- the folder the wheels treat as ground
	Home: CFrame,
	-- Returns the nearest free piece of road to a place the truck was.
	GetRoadSpot: (position: Vector3, look: Vector3) -> CFrame,
	IsLost: (position: Vector3) -> boolean,
}

const UNSTICK_COOLDOWN = 5
const STUCK_DISTANCE = 7
const STUCK_SECONDS = 2
const OVERTURNED = 0.4 -- of straight up
const LAUNCH_LOOSE_SECONDS = 1.1
const LOST_SECONDS = 0.7
const HONK_COOLDOWN = 1

const MAX_HEALTH = 100
-- A truck nobody hits for a while mends itself, slowly enough that a team that keeps
-- at it still wins.
const MEND_AFTER_SECONDS = 5
const MEND_SPEED = 4 -- health a second
const SLIP_COOLDOWN = 5

const DISABLED_SECONDS = 2.5

local Module = {}

type ActiveVehicle = {
	Model: Model,
	Definition: VehicleCatalog.Vehicle,
	CannonReadyAt: number,
	Water: number, -- seconds of spraying left
	Chassis: Part,
	Seat: Seat,
	Driver: Driver,
	DriveModel: VehicleDriveModel.DriveModel,
	LastUnstickAt: number,
	LastMoveAt: number,
	LastMovedTo: Vector3,
	LastRoadSpot: CFrame?, -- where it last was on the road
	LastHonkAt: number,
	LostSince: number?,
	DisabledUntil: number, -- workspace server time
	IsLive: boolean,
	Health: number,
	LastHurtAt: number,
	LastSlipAt: number,
}

local active: ActiveVehicle? = nil
local activeTrack: Track? = nil
local defeatedHandlers: { () -> () } = {}
local ultimate: ((player: Player?) -> ())? = nil
local driverPlayer: Player? = nil
-- Decides whether the truck waits for a driver who left the server.
local seatKeeper: ((player: Player) -> boolean)? = nil
local isDriverAway = false
local wasLive = false
local isDefeated = false

local function seatDriver(vehicle: ActiveVehicle)
	local character = vehicle.Driver.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid and humanoid.Health > 0 and vehicle.Seat.Occupant ~= humanoid then
		vehicle.Seat:Sit(humanoid)
	end
end

local function prepareDriverCharacter(character: Model)
	for _, descendant in character:GetDescendants() do
		if descendant:IsA("BasePart") then
			descendant.CollisionGroup = "Driver"
			descendant.Massless = true
			descendant.CanQuery = false
		end
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, false)
		humanoid.JumpHeight = 0
	end
end

-- The free truck plays what its driver picked, also when they change it on the way.
local function followSong(vehicle: ActiveVehicle)
	local player = vehicle.Driver.Player
	local model = vehicle.Model
	if not player or model:GetAttribute("VehicleId") ~= VehicleCatalog.Default.Id then
		return
	end
	local function update()
		model:SetAttribute("SongId", player:GetAttribute("TruckSong"))
	end
	local connection = player:GetAttributeChangedSignal("TruckSong"):Connect(update)
	model.Destroying:Connect(function()
		connection:Disconnect()
	end)
	update()
end

local function moveTruck(vehicle: ActiveVehicle, cframe: CFrame)
	local chassis = vehicle.Chassis
	vehicle.LostSince = nil
	if vehicle.IsLive then
		-- The server only moves a truck reliably while it owns it.
		chassis:SetNetworkOwner(nil)
	end
	vehicle.Model:PivotTo(cframe)
	chassis.AssemblyLinearVelocity = Vector3.zero
	chassis.AssemblyAngularVelocity = Vector3.zero
	local player = vehicle.Driver.Player
	if vehicle.IsLive and player then
		task.delay(0.2, function()
			if active == vehicle and player.Parent then
				chassis:SetNetworkOwner(player)
			end
		end)
	end
end

local function recoverLostTruck(vehicle: ActiveVehicle, track: Track)
	local position = vehicle.Chassis.Position
	if not track.IsLost(position) then
		vehicle.LostSince = nil
		vehicle.LastRoadSpot = vehicle.Chassis.CFrame
		return
	end
	local now = os.clock()
	local lostSince = vehicle.LostSince or now
	if vehicle.LostSince == nil then
		ReplicatedStorage.Remotes.Effect:FireAllClients("Swallow", position)
	end
	vehicle.LostSince = lostSince
	if now - lostSince >= LOST_SECONDS then
		local last = vehicle.LastRoadSpot or vehicle.Chassis.CFrame
		moveTruck(vehicle, track.GetRoadSpot(last.Position, last.LookVector))
		ReplicatedStorage.Remotes.Effect:FireAllClients("SpitOut", vehicle.Chassis.Position)
	end
end

local function setHealth(vehicle: ActiveVehicle, health: number)
	vehicle.Health = math.clamp(health, 0, MAX_HEALTH)
	vehicle.Model:SetAttribute("Health", vehicle.Health)
end

local function mend(vehicle: ActiveVehicle, deltaTime: number)
	if vehicle.Health < MAX_HEALTH and os.clock() - vehicle.LastHurtAt > MEND_AFTER_SECONDS then
		setHealth(vehicle, vehicle.Health + MEND_SPEED * deltaTime)
	end
end

local function onPreSimulation(deltaTime: number)
	local vehicle = active
	local track = activeTrack
	if not vehicle or not track or not vehicle.IsLive then
		return
	end
	recoverLostTruck(vehicle, track)
	mend(vehicle, deltaTime)
	local position = vehicle.Chassis.Position
	if (position - vehicle.LastMovedTo).Magnitude > STUCK_DISTANCE then
		vehicle.LastMovedTo = position
		vehicle.LastMoveAt = os.clock()
	end
	local getInput = vehicle.Driver.GetInput
	if getInput then
		local input = table.clone(getInput())
		input.IsDisabled = Module:IsDisabled()
		const turboUntil = vehicle.Model:GetAttribute("TurboUntil")
		input.IsBoosting = typeof(turboUntil) == "number"
			and turboUntil > workspace:GetServerTimeNow()
		vehicle.DriveModel:Step(input, deltaTime)
	else
		seatDriver(vehicle)
	end
end

local function honk(player: Player)
	local vehicle = active
	if
		not vehicle
		or vehicle.Driver.Player ~= player
		or os.clock() - vehicle.LastHonkAt < HONK_COOLDOWN
	then
		return
	end
	vehicle.LastHonkAt = os.clock()
	ReplicatedStorage.Remotes.Effect:FireAllClients("Honk", vehicle.Chassis.Position)
end

local function setQuiet(player: Player, isQuiet: unknown)
	local vehicle = active
	if vehicle and vehicle.Driver.Player == player and typeof(isQuiet) == "boolean" then
		vehicle.Model:SetAttribute("IsQuiet", isQuiet)
	end
end

--[[
	Replaces the truck with a new one, frozen at home or at another spot with its
	driver inside until Release.
]]
function Module:Spawn(definition: VehicleCatalog.Vehicle, driver: Driver, spot: CFrame?)
	Module:Clear()
	local track = activeTrack
	assert(track, "SetTrack must run before Spawn")

	local model = VehicleModelBuilder.build(definition, spot or track.Home)
	local chassis = model.PrimaryPart :: Part
	const stats = if driver.Tune then driver.Tune(model, definition.Stats) else definition.Stats
	local vehicle: ActiveVehicle = {
		Model = model,
		Definition = definition,
		CannonReadyAt = 0,
		Water = definition.HoseSeconds or 0,
		Chassis = chassis,
		Seat = model:FindFirstChildOfClass("Seat") :: Seat,
		Driver = driver,
		DriveModel = VehicleDriveModel.new(chassis, stats, track.Ground),
		LastUnstickAt = 0,
		LastMoveAt = os.clock(),
		LastMovedTo = Vector3.zero,
		LastRoadSpot = nil,
		LastHonkAt = 0,
		LostSince = nil,
		DisabledUntil = 0,
		IsLive = false,
		Health = MAX_HEALTH,
		LastHurtAt = 0,
		LastSlipAt = 0,
	}
	model:SetAttribute("DriverUserId", if driver.Player then driver.Player.UserId else 0)
	-- Thumbs get help aiming at this.
	chassis:AddTag("RocketTarget")
	model.Parent = workspace
	if definition.CannonReloadSeconds then
		model:SetAttribute("CannonReadyAt", 0)
	end
	if definition.HoseSeconds then
		model:SetAttribute("Water", 1)
	end
	model:SetAttribute("MaxHealth", MAX_HEALTH)
	model:SetAttribute("Health", MAX_HEALTH)
	active = vehicle
	driverPlayer = driver.Player
	followSong(vehicle)

	if driver.Character then
		prepareDriverCharacter(driver.Character)
		seatDriver(vehicle)
	end
end

--[[
	Unfreezes the truck and hands its physics to the driver.
]]
function Module:Release()
	local vehicle = active
	if isDriverAway then
		wasLive = true
		return
	end
	if not vehicle or vehicle.IsLive then
		return
	end
	vehicle.IsLive = true
	vehicle.Chassis.Anchored = false
	vehicle.Chassis:SetNetworkOwner(vehicle.Driver.Player)
	vehicle.Model:SetAttribute("IsLive", true)
end

-- Drivers pass through the ground, so one whose truck is gone would fall forever.
local function standDriver(vehicle: ActiveVehicle, cframe: CFrame)
	local character = vehicle.Driver.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local track = activeTrack
	if not character or not humanoid or not track or not root or not root:IsA("BasePart") then
		return
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { track.Ground }
	local position = cframe.Position
	if track.IsLost(position) then
		position = track.GetRoadSpot(position, cframe.LookVector).Position
	end
	local hit = workspace:Raycast(position + Vector3.yAxis * 4, -Vector3.yAxis * 80, params)
	local ground = if hit then hit.Position else position
	local look = cframe.LookVector * Vector3.new(1, 0, 1)
	root.Anchored = true
	character:PivotTo(
		CFrame.lookAlong(
			ground + Vector3.yAxis * (humanoid.HipHeight + root.Size.Y / 2),
			if look.Magnitude > 0.1 then look.Unit else -Vector3.zAxis
		)
	)
end

local function removeTruck()
	local vehicle = active
	active = nil
	if vehicle then
		vehicle.Model:Destroy()
	end
end

function Module:Clear()
	removeTruck()
	driverPlayer = nil
	isDefeated = false
	isDriverAway = false
end

--[[
	Takes the truck off the map for the rest of the round, in a puff of smoke.
	Rockets still in the air can't defeat its driver afterward.
]]
function Module:Retire()
	local vehicle = active
	isDefeated = true
	isDriverAway = false
	if vehicle then
		ReplicatedStorage.Remotes.Effect:FireAllClients("TruckGone", vehicle.Chassis.Position)
		removeTruck()
	end
end

--[[
	Takes health off, and blows the truck up when none is left. Returns whether
	it blew up.
]]
function Module:Damage(amount: number): boolean
	local vehicle = active
	if not vehicle or not vehicle.IsLive then
		return false
	end
	vehicle.LastHurtAt = os.clock()
	setHealth(vehicle, vehicle.Health - amount)
	if vehicle.Health > 0 then
		ReplicatedStorage.Remotes.Effect:FireAllClients("ArmorHit", vehicle.Chassis.Position)
		return false
	end
	const wreckage = vehicle.Chassis.CFrame
	ReplicatedStorage.Remotes.Effect:FireAllClients("Explosion", wreckage.Position)
	removeTruck()
	standDriver(vehicle, wreckage)
	return true
end

--[[
	Ends the driver's game. Rockets still in the air
	afterward can't defeat them again.
]]
function Module:DefeatDriver()
	if isDefeated then
		return
	end
	isDefeated = true
	for _, handler in defeatedHandlers do
		handler()
	end
end

function Module:OnDriverDefeated(handler: () -> ())
	table.insert(defeatedHandlers, handler)
end

local function getDriverBody(): (Humanoid?, BasePart?)
	local character = driverPlayer and driverPlayer.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not character or not humanoid or humanoid.Health <= 0 then
		return nil, nil
	end
	return humanoid, character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

function Module:GetDriverPlayer(): Player?
	return driverPlayer
end

function Module:IsDriverOut(): boolean
	return isDriverAway or (driverPlayer ~= nil and not active)
end

--[[
	Whether there is still a driver to beat. A bot is gone with its truck.
]]
function Module:HasDriver(): boolean
	if isDriverAway then
		return true
	elseif not driverPlayer then
		return active ~= nil
	end
	local humanoid = getDriverBody()
	return humanoid ~= nil
end

--[[
	Sets who decides, when a driver leaves the server, whether their truck waits.
]]
function Module:SetSeatKeeper(keeper: (player: Player) -> boolean)
	seatKeeper = keeper
end

-- Stops the truck where it is, and puts it to sleep until its driver returns.
local function parkForDriver()
	local vehicle = active
	isDriverAway = true
	wasLive = vehicle ~= nil and vehicle.IsLive
	if not vehicle then
		return
	end
	vehicle.IsLive = false
	vehicle.Model:SetAttribute("IsLive", false)
	-- Its driver's client would take the wheel while they are still in the hub.
	vehicle.Model:SetAttribute("IsParked", true)
	vehicle.Chassis.AssemblyLinearVelocity = Vector3.zero
	vehicle.Chassis.AssemblyAngularVelocity = Vector3.zero
	vehicle.Chassis.Anchored = true
end

--[[
	Gives a driver who is back in the server their truck back.
]]
function Module:ReturnDriver(player: Player)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not isDriverAway or not character or not humanoid then
		return
	end
	isDriverAway = false
	driverPlayer = player
	local vehicle = active
	if vehicle then
		vehicle.Driver = { Player = player, Character = character }
		followSong(vehicle)
		vehicle.IsLive = wasLive
		vehicle.Model:SetAttribute("IsLive", wasLive)
	end
	if not vehicle then
		return
	end
	character:PivotTo(vehicle.Chassis.CFrame + Vector3.yAxis * 6)
	prepareDriverCharacter(character)
	seatDriver(vehicle)
	if wasLive then
		vehicle.Chassis.Anchored = false
		vehicle.Chassis:SetNetworkOwner(player)
	end
	vehicle.Model:SetAttribute("IsParked", nil)
end

local function onDriverLeaving(player: Player)
	if isDefeated or not seatKeeper or not seatKeeper(player) then
		Module:Clear()
		return
	end
	parkForDriver()
end

--[[
	Sends the truck into a spin. Returns false when it slipped a moment ago, so
	a road full of peels can't hold it in place.
]]
function Module:SpinOut(): boolean
	local vehicle = active
	local now = os.clock()
	if not vehicle or not vehicle.IsLive or now - vehicle.LastSlipAt < SLIP_COOLDOWN then
		return false
	end
	vehicle.LastSlipAt = now
	local player = vehicle.Driver.Player
	if player then
		ReplicatedStorage.Remotes.VehicleLaunch:FireClient(player, nil)
	else
		vehicle.DriveModel:SpinOut()
	end
	return true
end

function Module:GetChassis(): Part?
	return if active then active.Chassis else nil
end

--[[
	Returns the fastest the truck goes on the slope it is facing, or nil without
	a truck.
]]
function Module:GetTopSpeed(): number?
	local vehicle = active
	return if vehicle
		then VehicleDriveModel.getTopSpeed(
			vehicle.Definition.Stats,
			vehicle.Chassis.CFrame.LookVector
		)
		else nil
end

function Module:IsLive(): boolean
	return active ~= nil and active.IsLive
end

function Module:IsDisabled(): boolean
	return active ~= nil and active.DisabledUntil > workspace:GetServerTimeNow()
end

local function showCannonLoad(model: Model, isLoaded: boolean)
	for _, part in model:GetChildren() do
		if part.Name == "CannonLoad" and part:IsA("BasePart") then
			part.Transparency = if isLoaded then 0 else 1
		end
	end
end

-- The truck, when this player is driving it and may use its weapon. No player
-- stands for a bot.
local function getArmed(player: Player?): ActiveVehicle?
	local vehicle = active
	if
		not vehicle
		or not vehicle.IsLive
		or vehicle.Driver.Player ~= player
		or Module:IsDisabled()
	then
		return nil
	end
	return vehicle
end

--[[
	Fires the driver's cannon and starts loading the next scoop. Returns false when
	it cannot fire.
]]
function Module:UseCannonShot(player: Player): boolean
	local vehicle = getArmed(player)
	if not vehicle then
		return false
	end
	local reloadSeconds = vehicle.Definition.CannonReloadSeconds
	local now = workspace:GetServerTimeNow()
	if not reloadSeconds or now < vehicle.CannonReadyAt then
		return false
	end
	vehicle.CannonReadyAt = now + reloadSeconds
	vehicle.Model:SetAttribute("CannonReadyAt", vehicle.CannonReadyAt)
	showCannonLoad(vehicle.Model, false)
	task.delay(reloadSeconds, showCannonLoad, vehicle.Model, true)
	return true
end

--[[
	Whether this player, or a bot without one, drives a truck that can use its
	ultimate now.
]]
function Module:IsUltimateReady(player: Player?): boolean
	local vehicle = getArmed(player)
	local readyAt = vehicle and vehicle.Model:GetAttribute("UltimateReadyAt")
	return vehicle ~= nil
		and (typeof(readyAt) ~= "number" or workspace:GetServerTimeNow() >= readyAt)
end

--[[
	Sets what using a driver's ultimate does.
]]
function Module:SetUltimate(handler: (player: Player?) -> ())
	ultimate = handler
end

--[[
	Uses the ultimate of a bot at the wheel.
]]
function Module:UseBotUltimate()
	if ultimate then
		ultimate(nil)
	end
end

--[[
	Starts the wait until the next ultimate, which the driver's screen counts down.
]]
function Module:StartUltimateReload(seconds: number)
	if active then
		active.Model:SetAttribute("UltimateReadyAt", workspace:GetServerTimeNow() + seconds)
	end
end

function Module:StartTurbo(seconds: number)
	if active then
		active.Model:SetAttribute("TurboUntil", workspace:GetServerTimeNow() + seconds)
	end
end

function Module:HasWater(player: Player): boolean
	local vehicle = getArmed(player)
	return vehicle ~= nil and vehicle.Water > 0
end

--[[
	Drains the tank by some seconds of spraying. Nothing fills it again until the
	next truck. Returns false when the driver cannot spray.
]]
function Module:UseWater(player: Player, seconds: number): boolean
	local vehicle = getArmed(player)
	local most = vehicle and vehicle.Definition.HoseSeconds
	if not vehicle or not most or vehicle.Water <= 0 then
		return false
	end
	vehicle.Water = math.max(vehicle.Water - seconds, 0)
	-- Whole percents, so the gauge does not replicate every frame.
	vehicle.Model:SetAttribute("Water", math.ceil(vehicle.Water / most * 100) / 100)
	return true
end

function Module:SetHose(isSpraying: boolean, yaw: number)
	if active then
		active.Model:SetAttribute("IsSpraying", isSpraying)
		active.Model:SetAttribute("HoseYaw", yaw)
	end
end

--[[
	Cuts the engine for a moment.
]]
function Module:Disable()
	local vehicle = active
	if not vehicle or not vehicle.IsLive then
		return
	end
	vehicle.DisabledUntil = workspace:GetServerTimeNow() + DISABLED_SECONDS
	vehicle.Model:SetAttribute("DisabledUntil", vehicle.DisabledUntil)
end

--[[
	Throws the truck with a new velocity, wherever its physics run.
]]
function Module:Launch(velocity: Vector3)
	local vehicle = active
	if not vehicle or not vehicle.IsLive then
		return
	end
	local player = vehicle.Driver.Player
	if player then
		ReplicatedStorage.Remotes.VehicleLaunch:FireClient(player, velocity, LAUNCH_LOOSE_SECONDS)
	else
		vehicle.DriveModel:Launch(velocity, LAUNCH_LOOSE_SECONDS)
	end
end

--[[
	Somersaults the truck around an axis, wherever its physics run.
]]
function Module:Flip(velocity: Vector3, axis: Vector3, seconds: number)
	local vehicle = active
	if not vehicle or not vehicle.IsLive then
		return
	end
	local player = vehicle.Driver.Player
	if player then
		ReplicatedStorage.Remotes.VehicleLaunch:FireClient(player, velocity, seconds, axis)
	else
		vehicle.DriveModel:Flip(velocity, axis, seconds)
	end
end

--[[
	Sets a truck that can't move back on its wheels, on the road right beside it.
]]
function Module:Unstick()
	local vehicle = active
	local track = activeTrack
	if
		not vehicle
		or not track
		or not vehicle.IsLive
		or Module:IsDisabled()
		or os.clock() - vehicle.LastMoveAt < STUCK_SECONDS and vehicle.Chassis.CFrame.UpVector.Y > OVERTURNED
		or os.clock() - vehicle.LastUnstickAt < UNSTICK_COOLDOWN
	then
		return
	end
	vehicle.LastUnstickAt = os.clock()
	local cframe = vehicle.Chassis.CFrame
	moveTruck(vehicle, track.GetRoadSpot(cframe.Position, cframe.LookVector))
end

--[[
	Returns the vehicle a player picked, or the free one.
]]
function Module:GetChoice(player: Player): VehicleCatalog.Vehicle
	return VehicleCatalog.find(player:GetAttribute("VehicleId")) or VehicleCatalog.Default
end

function Module:Choose(player: Player, vehicle: VehicleCatalog.Vehicle)
	player:SetAttribute("VehicleId", vehicle.Id)
end

function Module:SetTrack(track: Track)
	activeTrack = track
end

function Module:Init()
	CollisionGroups.register()
	RunService.PreSimulation:Connect(onPreSimulation)

	ReplicatedStorage.Remotes.VehicleHonk.OnServerEvent:Connect(honk)
	ReplicatedStorage.Remotes.VehicleQuiet.OnServerEvent:Connect(setQuiet)
	ReplicatedStorage.Remotes.VehicleUnstick.OnServerEvent:Connect(function(player: Player)
		if active and active.Driver.Player == player then
			Module:Unstick()
		end
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		if driverPlayer == player and not isDriverAway then
			onDriverLeaving(player)
		end
	end)
end

return Module
