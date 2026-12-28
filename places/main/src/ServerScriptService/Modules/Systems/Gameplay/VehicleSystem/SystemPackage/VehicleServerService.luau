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
	-- Where the truck may come back after it gets lost, picked at random.
	Returns: { CFrame },
	IsLost: (position: Vector3) -> boolean,
}

const RESET_COOLDOWN = 6
const LAUNCH_LOOSE_SECONDS = 1.1
const LOST_SECONDS = 0.7
const HONK_COOLDOWN = 1

-- How many rockets it takes to blow the truck up.
const ARMOR = 3
const SLIP_COOLDOWN = 5
const ENTER_RANGE = 13
const WALKER_SPEED = 16
const WALKER_JUMP_HEIGHT = 8

const DISABLED_SECONDS = 2.5
-- Starts when a zap lands. However many runners shoot, the truck loses at most
-- DISABLED_SECONDS out of every SHIELD_SECONDS.
const SHIELD_SECONDS = 14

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
	LastResetAt: number,
	LastHonkAt: number,
	LostSince: number?,
	DisabledUntil: number, -- workspace server time
	ShieldedUntil: number,
	IsLive: boolean,
	Armor: number,
	LastSlipAt: number,
	IsDriverOut: boolean,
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
local lastWalkerSpot: CFrame? = nil
local walkerSpot: CFrame? = nil -- where a driver on foot was when they left
local canExit = false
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
		return
	end
	local now = os.clock()
	local lostSince = vehicle.LostSince or now
	if vehicle.LostSince == nil then
		ReplicatedStorage.Remotes.Effect:FireAllClients("Swallow", position)
	end
	vehicle.LostSince = lostSince
	if now - lostSince >= LOST_SECONDS then
		moveTruck(vehicle, track.Returns[math.random(#track.Returns)])
		ReplicatedStorage.Remotes.Effect:FireAllClients("SpitOut", vehicle.Chassis.Position)
	end
end

local function onPreSimulation(deltaTime: number)
	local walkingRoot = Module:GetWalkingRoot()
	if walkingRoot then
		lastWalkerSpot = walkingRoot.CFrame
	end
	local vehicle = active
	local track = activeTrack
	if not vehicle or not track or not vehicle.IsLive then
		return
	end
	if vehicle.IsDriverOut then
		return
	end
	recoverLostTruck(vehicle, track)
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
		or vehicle.IsDriverOut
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
	Replaces the truck with a new one, frozen at home with its driver inside
	until Release.
]]
function Module:Spawn(definition: VehicleCatalog.Vehicle, driver: Driver)
	Module:Clear()
	local track = activeTrack
	assert(track, "SetTrack must run before Spawn")

	local model = VehicleModelBuilder.build(definition, track.Home)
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
		LastResetAt = 0,
		LastHonkAt = 0,
		LostSince = nil,
		DisabledUntil = 0,
		ShieldedUntil = 0,
		IsLive = false,
		Armor = ARMOR,
		LastSlipAt = 0,
		IsDriverOut = false,
	}
	model:SetAttribute("DriverUserId", if driver.Player then driver.Player.UserId else 0)
	model.Parent = workspace
	if definition.CannonReloadSeconds then
		model:SetAttribute("CannonReadyAt", 0)
	end
	if definition.HoseSeconds then
		model:SetAttribute("Water", 1)
	end
	model:SetAttribute("Armor", ARMOR)
	active = vehicle
	driverPlayer = driver.Player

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
	canExit = false
	isDefeated = false
	isDriverAway = false
	walkerSpot = nil
end

--[[
	Takes armor off, and blows the truck up when none is left. Returns whether
	it blew up.
]]
function Module:DamageArmor(amount: number): boolean
	local vehicle = active
	if not vehicle or not vehicle.IsLive then
		return false
	end
	vehicle.Armor -= amount
	vehicle.Model:SetAttribute("Armor", vehicle.Armor)
	if vehicle.Armor > 0 then
		ReplicatedStorage.Remotes.Effect:FireAllClients("ArmorHit", vehicle.Chassis.Position)
		return false
	end
	ReplicatedStorage.Remotes.Effect:FireAllClients("Explosion", vehicle.Chassis.Position)
	removeTruck()
	return true
end

--[[
	Ends the driver's game, on foot or in the truck. Rockets still in the air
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

local function getWalker(): (Humanoid?, BasePart?)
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
	return isDriverAway or (driverPlayer ~= nil and (not active or active.IsDriverOut))
end

--[[
	Returns the driver's body while they are on foot and still in the game.
]]
function Module:GetWalkingRoot(): BasePart?
	if isDefeated or not Module:IsDriverOut() then
		return nil
	end
	local _, root = getWalker()
	return root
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
	local humanoid = getWalker()
	return humanoid ~= nil
end

--[[
	Lets the driver leave the truck from now on.
]]
function Module:AllowExit()
	canExit = true
	if active then
		active.Model:SetAttribute("CanExit", true)
	end
end

local function prepareWalker(character: Model, humanoid: Humanoid)
	for _, descendant in character:GetDescendants() do
		if descendant:IsA("BasePart") then
			descendant.CollisionGroup = "Walker"
			descendant.Massless = false
		end
	end
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, true)
	humanoid.WalkSpeed = WALKER_SPEED
	humanoid.UseJumpPower = false
	humanoid.JumpHeight = WALKER_JUMP_HEIGHT
	character:SetAttribute("IsDriverOnFoot", true)
end

local function leaveTruck(vehicle: ActiveVehicle)
	local humanoid, root = getWalker()
	local character = root and root.Parent
	if not humanoid or not root or not character or not character:IsA("Model") then
		return
	end
	vehicle.IsDriverOut = true
	vehicle.Model:SetAttribute("IsDriverOut", true)
	local chassis = vehicle.Chassis
	chassis:SetNetworkOwner(nil)
	chassis.AssemblyLinearVelocity = Vector3.zero
	chassis.Anchored = true
	local seatWeld = vehicle.Seat:FindFirstChild("SeatWeld")
	if seatWeld then
		seatWeld:Destroy()
	end
	vehicle.Seat.Disabled = true
	humanoid.Sit = false
	prepareWalker(character, humanoid)
	-- Out on the side nearer the middle of the road, clear of any wall.
	local side = if chassis.CFrame.RightVector.X * chassis.Position.X > 0 then -1 else 1
	local door = chassis.CFrame * Vector3.new(side * (chassis.Size.X / 2 + 3), 1, 0)
	character:PivotTo(CFrame.lookAlong(door, chassis.CFrame.LookVector * Vector3.new(1, 0, 1)))
end

local function returnToTruck(vehicle: ActiveVehicle, player: Player)
	local _, root = getWalker()
	local character = root and root.Parent
	if not root or not character or not character:IsA("Model") then
		return
	end
	if (root.Position - vehicle.Chassis.Position).Magnitude > ENTER_RANGE then
		return
	end
	character:SetAttribute("IsDriverOnFoot", nil)
	prepareDriverCharacter(character)
	vehicle.Seat.Disabled = false
	vehicle.IsDriverOut = false
	seatDriver(vehicle)
	vehicle.Chassis.Anchored = false
	vehicle.Chassis:SetNetworkOwner(player)
	vehicle.Model:SetAttribute("IsDriverOut", nil)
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
	vehicle.Model:SetAttribute("IsDriverOut", true)
	vehicle.Chassis.AssemblyLinearVelocity = Vector3.zero
	vehicle.Chassis.AssemblyAngularVelocity = Vector3.zero
	vehicle.Chassis.Anchored = true
end

--[[
	Gives a driver who is back in the server their game back: at the wheel, or on
	foot where they stood.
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
		vehicle.IsLive = wasLive
		vehicle.Model:SetAttribute("IsLive", wasLive)
	end
	if walkerSpot then
		prepareWalker(character, humanoid)
		character:PivotTo(walkerSpot)
		walkerSpot = nil
		return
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
	vehicle.Model:SetAttribute("IsDriverOut", nil)
end

local function onDriverLeaving(player: Player)
	-- Read before the keeper runs, while their body may still be there.
	local isOut = Module:IsDriverOut()
	local character = player.Character
	local spot = if character then character:GetPivot() else nil
	if isDefeated or not seatKeeper or not seatKeeper(player) then
		Module:Clear()
		return
	end
	if isOut then
		walkerSpot = spot or lastWalkerSpot
	end
	parkForDriver()
end

local function onExitRequested(player: Player)
	local vehicle = active
	if not vehicle or not vehicle.IsLive or not canExit or vehicle.Driver.Player ~= player then
		return
	end
	if vehicle.IsDriverOut then
		returnToTruck(vehicle, player)
	else
		leaveTruck(vehicle)
	end
end

--[[
	Sends the truck into a spin. Returns false when it slipped a moment ago, so
	a road full of peels can't hold it in place.
]]
function Module:SpinOut(): boolean
	local vehicle = active
	local now = os.clock()
	if
		not vehicle
		or not vehicle.IsLive
		or vehicle.IsDriverOut
		or now - vehicle.LastSlipAt < SLIP_COOLDOWN
	then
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

function Module:IsShielded(): boolean
	return active ~= nil and active.ShieldedUntil > workspace:GetServerTimeNow()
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
		or vehicle.IsDriverOut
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
	Cuts the engine for a moment. Returns false when the shield left by the last
	time blocks it.
]]
function Module:Disable(): boolean
	local vehicle = active
	if not vehicle or not vehicle.IsLive or Module:IsShielded() then
		return false
	end
	local now = workspace:GetServerTimeNow()
	vehicle.DisabledUntil = now + DISABLED_SECONDS
	vehicle.ShieldedUntil = now + SHIELD_SECONDS
	vehicle.Model:SetAttribute("DisabledUntil", vehicle.DisabledUntil)
	vehicle.Model:SetAttribute("ShieldedUntil", vehicle.ShieldedUntil)
	return true
end

--[[
	Throws the truck with a new velocity, wherever its physics run.
]]
function Module:Launch(velocity: Vector3)
	local vehicle = active
	if not vehicle or not vehicle.IsLive or vehicle.IsDriverOut then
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
	if not vehicle or not vehicle.IsLive or vehicle.IsDriverOut then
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
	Sends the truck back to the top. Returns false while the cooldown runs.
]]
function Module:Reset(): boolean
	local vehicle = active
	local track = activeTrack
	if
		not vehicle
		or not track
		or not vehicle.IsLive
		or vehicle.IsDriverOut
		or Module:IsDisabled()
	then
		return false
	end
	if os.clock() - vehicle.LastResetAt < RESET_COOLDOWN then
		return false
	end
	vehicle.LastResetAt = os.clock()
	moveTruck(vehicle, track.Home)
	return true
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

	ReplicatedStorage.Remotes.VehicleExit.OnServerEvent:Connect(onExitRequested)
	ReplicatedStorage.Remotes.VehicleHonk.OnServerEvent:Connect(honk)
	ReplicatedStorage.Remotes.VehicleQuiet.OnServerEvent:Connect(setQuiet)
	ReplicatedStorage.Remotes.VehicleReset.OnServerEvent:Connect(function(player: Player)
		if active and active.Driver.Player == player then
			Module:Reset()
		end
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		if driverPlayer == player and not isDriverAway then
			onDriverLeaving(player)
		end
	end)
end

return Module
