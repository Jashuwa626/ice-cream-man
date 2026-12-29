--!strict

const ReplicatedStorage = game:GetService("ReplicatedStorage")

const CollisionGroups = require("@game/ServerScriptService/Modules/Utilities/CollisionGroups")
const HillFooting = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/HillSystem/SystemPackage/HillFooting"
)
const Ragdoll = require("./Ragdoll")
const RunnerItems = require("./RunnerItems")
const ToyBuilder = require("./ToyBuilder")

export type Runner = {
	Character: Model,
	Humanoid: Humanoid,
	Root: BasePart,
	Player: Player?, -- nil for a bot
	IsAlive: boolean,
	HammerCharges: number,
	PoweredUntil: number, -- workspace server time
	BoostedUntil: number,
	LastHitAt: number,
	LastAttackAt: number,
	ChargingSince: number?,
	RayReadyAt: number, -- workspace server time
	Toy: Model?,
	SpeedShare: number, -- from a pet
	GroundShare: number, -- of their speed, from what they wade through
	StunShare: number,
	Training: Training,
	GrappleShots: number,
	VanishReadyAt: number, -- workspace server time
	Bananas: number,
	RayShots: number,
	HasLauncher: boolean,
	Weapon: string?, -- the one of their own they get in place of a launcher
	HeldItem: RunnerItems.ItemName?, -- what a player swapped to, nil for a bot
	ProtectedUntil: number, -- from every bump except the front of the truck
	DodgingUntil: number, -- from every bump
	RollingUntil: number,
	HasLeft: boolean, -- their body vanished without a knockout
}

-- What a runner carries, to give back after a lost connection.
export type Belongings = {
	Health: number,
	HammerCharges: number,
	Bananas: number,
	RayShots: number,
	GrappleShots: number,
	HasLauncher: boolean,
	VanishReadyAt: number,
	RayReadyAt: number,
}

-- From skills, as shares of what is normal.
export type Training = {
	Speed: number,
	Harm: number, -- how much a hit from the truck takes
	Stun: number, -- how long a fall lasts
}

export type ActionHandler = (runner: Runner, direction: Vector3) -> ()

const WALK_SPEED = 14
const POWER_SPEED_SHARE = 1.5
const BOOST_SPEED_SHARE = 1.6
const CHARGE_SPEED_SHARE = 0.6
const KNOCKOUT_SECONDS = 4.5
const SWING_ANIMATION = "rbxassetid://522635514"
const HOLD_ANIMATION = "rbxassetid://507768375"
const MAX_HEALTH = 100
const LAUNCH_STUN_SECONDS = 1
const MOST_THROW = 42
const MOST_LIFT = 38

local Module = {}

local runners: { Runner } = {}
local actionHandlers: { [string]: ActionHandler? } = {}
local downedHandlers: { (runner: Runner, byPlayer: Player?) -> () } = {}
local rescue: ((runner: Runner, direction: Vector3) -> boolean)? = nil
local addedHandlers: { (runner: Runner) -> () } = {}

local function refreshSpeed(runner: Runner)
	local speed = WALK_SPEED * runner.SpeedShare * runner.GroundShare * runner.Training.Speed
	if runner.BoostedUntil > workspace:GetServerTimeNow() then
		speed *= BOOST_SPEED_SHARE
	end
	if Module:IsPowered(runner) then
		speed *= POWER_SPEED_SHARE
	end
	if runner.ChargingSince then
		speed *= CHARGE_SPEED_SHARE
	end
	runner.Humanoid.WalkSpeed = speed
end

local function setDowned(runner: Runner, byPlayer: Player?)
	if not runner.IsAlive then
		return
	end
	runner.IsAlive = false
	runner.Character:SetAttribute("IsRunner", false)
	Ragdoll.stop(runner.Character)
	for _, handler in downedHandlers do
		handler(runner, byPlayer)
	end
end

local function holdToy(runner: Runner)
	local hand = runner.Character:FindFirstChild("RightHand")
	if not hand or not hand:IsA("BasePart") then
		return
	end
	if runner.Toy then
		runner.Toy:Destroy()
	end
	-- The same item in "before" and "now" makes this pick what is chosen, or the
	-- first one left.
	local counts = RunnerItems.getCounts(runner.Character)
	local item = RunnerItems.choose(counts, counts, runner.HeldItem)
	local weapon = if item == "Launcher" then runner.Weapon else nil
	runner.Character:SetAttribute("HeldWeapon", weapon)
	if item == "Launcher" then
		-- Clients draw a weapon of a runner's own, so it moves as smoothly as they do.
		runner.Toy = if runner.Weapon then nil else ToyBuilder.giveLauncher(hand)
	elseif item == "Hammer" then
		runner.Toy = ToyBuilder.giveHammer(hand)
	elseif item == "RayGun" then
		runner.Toy = ToyBuilder.giveRayGun(hand)
	elseif item == "Banana" then
		runner.Toy = ToyBuilder.giveBanana(hand)
	else
		-- The plunger blaster is worn on the back.
		runner.Toy = nil
	end
end

local function playAnimation(humanoid: Humanoid, id: string, isLooped: boolean)
	local animator = humanoid:FindFirstChildOfClass("Animator") or Instance.new("Animator")
	animator.Parent = humanoid
	local animation = Instance.new("Animation")
	animation.AnimationId = id
	local track = animator:LoadAnimation(animation)
	track.Looped = isLooped
	-- A swing plays over the arm that holds the toy up.
	track.Priority = if isLooped
		then Enum.AnimationPriority.Action
		else Enum.AnimationPriority.Action2
	track:Play()
end

local function getRunner(player: Player): Runner?
	for _, runner in runners do
		if runner.Player == player and runner.IsAlive then
			return runner
		end
	end
	return nil
end

local function onRunnerAction(player: Player, action: unknown, direction: unknown)
	if typeof(action) ~= "string" or typeof(direction) ~= "Vector3" then
		return
	end
	-- A NaN or zero vector fails this check and has no usable direction.
	if not (direction.Magnitude > 0.5 and direction.Magnitude < 1.5) then
		return
	end
	local runner = getRunner(player)
	if runner then
		Module:Act(runner, action, direction.Unit)
	end
end

local function onItemSelected(player: Player, itemName: unknown)
	local runner = getRunner(player)
	if runner and RunnerItems.find(itemName) then
		runner.HeldItem = itemName :: RunnerItems.ItemName
		holdToy(runner)
	end
end

--[[
	Turns a character into a runner: slow, unable to jump, and without regeneration.
]]
function Module:Add(character: Model, player: Player?): Runner?
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart")
	if not humanoid or not root or not root:IsA("BasePart") then
		return nil
	end
	local runner: Runner = {
		Character = character,
		Humanoid = humanoid,
		Root = root,
		Player = player,
		IsAlive = true,
		HammerCharges = 0,
		PoweredUntil = 0,
		BoostedUntil = 0,
		LastHitAt = 0,
		LastAttackAt = 0,
		ChargingSince = nil,
		RayReadyAt = 0,
		Toy = nil,
		SpeedShare = 1,
		GroundShare = 1,
		StunShare = 1,
		Training = { Speed = 1, Harm = 1, Stun = 1 },
		GrappleShots = 0,
		VanishReadyAt = 0,
		Bananas = 0,
		RayShots = 0,
		HasLauncher = false,
		Weapon = nil,
		HeldItem = nil,
		ProtectedUntil = 0,
		DodgingUntil = 0,
		RollingUntil = 0,
		HasLeft = false,
	}
	humanoid.MaxHealth = MAX_HEALTH
	humanoid.Health = MAX_HEALTH
	humanoid.UseJumpPower = false
	humanoid.JumpHeight = 0
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, false)
	refreshSpeed(runner)
	character:SetAttribute("IsRunner", true)
	for _, descendant in character:GetDescendants() do
		if descendant:IsA("BasePart") then
			descendant.CollisionGroup = "Runner"
		end
	end

	humanoid.Died:Connect(function()
		setDowned(runner)
	end)
	character.AncestryChanged:Connect(function()
		if not character:IsDescendantOf(workspace) then
			runner.HasLeft = runner.IsAlive and humanoid.Health > 0
			setDowned(runner)
		end
	end)
	holdToy(runner)
	playAnimation(humanoid, HOLD_ANIMATION, true)
	table.insert(runners, runner)
	for _, handler in addedHandlers do
		handler(runner)
	end
	return runner
end

--[[
	Forgets every runner without counting them as downed.
]]
function Module:Clear()
	for _, runner in runners do
		runner.IsAlive = false
	end
	table.clear(runners)
end

function Module:GetAlive(): { Runner }
	local alive: { Runner } = {}
	for _, runner in runners do
		if runner.IsAlive then
			table.insert(alive, runner)
		end
	end
	return alive
end

--[[
	Returns how many of the runners still in it are real players.
]]
function Module:CountPlayers(): number
	local count = 0
	for _, runner in runners do
		if runner.IsAlive and runner.Player then
			count += 1
		end
	end
	return count
end

--[[
	Holds a player in place, or lets them go. A bot looks after itself.
]]
function Module:SetFrozen(runner: Runner, isFrozen: boolean)
	if runner.Player and runner.IsAlive then
		runner.Root.Anchored = isFrozen
	end
end

--[[
	Holds every player in place, or lets them all go. The rest look after
	themselves.
]]
function Module:SetPlayersFrozen(isFrozen: boolean)
	for _, runner in Module:GetAlive() do
		if runner.Player then
			runner.Root.Anchored = isFrozen
		end
	end
end

function Module:Damage(runner: Runner, amount: number)
	runner.Humanoid.Health = math.max(runner.Humanoid.Health - amount, 1)
end

function Module:GetHealth(runner: Runner): number
	return runner.Humanoid.Health
end

--[[
	Takes a runner out of the round. Clients send the body flying, so the server
	only freezes it and clears it away afterward. A rescue can keep them in.
]]
function Module:KnockOut(runner: Runner, direction: Vector3, byPlayer: Player?)
	if not runner.IsAlive or (rescue and rescue(runner, direction)) then
		return
	end
	local character = runner.Character
	setDowned(runner, byPlayer)
	local name = if runner.Player then runner.Player.DisplayName else character.Name
	Module:SendFlying(character, name, direction, byPlayer)
end

--[[
	Has every client send a body flying, then clears it away.
]]
function Module:SendFlying(character: Model, name: string, direction: Vector3, byPlayer: Player?)
	local root = character:FindFirstChild("HumanoidRootPart")
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not root or not root:IsA("BasePart") or not humanoid then
		return
	end
	root.Anchored = true
	humanoid.PlatformStand = true
	ReplicatedStorage.Remotes.RunnerKnockout:FireAllClients(
		character,
		root.CFrame,
		direction,
		name,
		byPlayer
	)
	task.delay(KNOCKOUT_SECONDS, function()
		character:Destroy()
	end)
end

function Module:Heal(runner: Runner, amount: number)
	runner.Humanoid.Health = math.min(runner.Humanoid.Health + amount, MAX_HEALTH)
end

function Module:IsHurt(runner: Runner): boolean
	return runner.Humanoid.Health < MAX_HEALTH
end

--[[
	Knocks a runner off their feet for some seconds, wherever their physics run. No
	throw goes into a wall.
]]
function Module:Launch(runner: Runner, throw: Vector3, stunSeconds: number?)
	local seconds = Module:GetStunSeconds(runner, stunSeconds or LAUNCH_STUN_SECONDS)
	local flat = throw * Vector3.new(1, 0, 1)
	if flat.Magnitude > MOST_THROW then
		flat = flat.Unit * MOST_THROW
	end
	local velocity = HillFooting.keepOffWalls(
		runner.Root.Position,
		flat + Vector3.yAxis * math.min(throw.Y, MOST_LIFT)
	)
	if runner.Player then
		ReplicatedStorage.Remotes.RunnerLaunch:FireClient(runner.Player, velocity, seconds)
		return
	end
	runner.Humanoid.PlatformStand = true
	runner.Root.AssemblyLinearVelocity = velocity
	runner.Root.AssemblyAngularVelocity = Vector3.new(9, 4, -7)
	task.delay(seconds, function()
		if runner.IsAlive then
			runner.Humanoid.PlatformStand = false
		end
	end)
end

function Module:GetStunSeconds(runner: Runner, seconds: number): number
	return seconds * runner.Training.Stun * runner.StunShare
end

--[[
	Trips a runner, who flops about with loose arms and legs until they can get up.
]]
function Module:Topple(runner: Runner, velocity: Vector3, seconds: number)
	Ragdoll.start(runner.Character)
	Module:Launch(runner, velocity, seconds)
	task.delay(Module:GetStunSeconds(runner, seconds), Ragdoll.stop, runner.Character)
end

function Module:SetHammerCharges(runner: Runner, charges: number)
	runner.HammerCharges = charges
	runner.Character:SetAttribute("HammerCharges", charges)
	holdToy(runner)
end

function Module:SetBananas(runner: Runner, count: number)
	runner.Bananas = count
	runner.Character:SetAttribute("Bananas", count)
	holdToy(runner)
end

function Module:SetRayShots(runner: Runner, shots: number)
	runner.RayShots = shots
	runner.Character:SetAttribute("RayShots", shots)
	holdToy(runner)
end

function Module:SetLauncher(runner: Runner, hasLauncher: boolean)
	runner.HasLauncher = hasLauncher
	runner.Character:SetAttribute("HasLauncher", hasLauncher)
	holdToy(runner)
end

--[[
	Sets the weapon a runner gets in place of a launcher, or nil for the launcher.
]]
function Module:SetWeapon(runner: Runner, weapon: string?)
	runner.Weapon = weapon
	holdToy(runner)
end

function Module:SetRocketReadyAt(runner: Runner, readyAt: number)
	runner.Character:SetAttribute("RocketReadyAt", readyAt)
end

function Module:PlaySwing(runner: Runner)
	playAnimation(runner.Humanoid, SWING_ANIMATION, false)
end

--[[
	Applies a pet's perk as a share of the normal speed, and of the time a fall takes.
]]
function Module:SetPerks(runner: Runner, speedShare: number, stunShare: number)
	runner.SpeedShare = speedShare
	runner.StunShare = stunShare
	refreshSpeed(runner)
end

--[[
	Slows a runner down to a share of their speed while the ground holds them back.
]]
function Module:SetGroundShare(runner: Runner, share: number)
	if runner.GroundShare ~= share then
		runner.GroundShare = share
		runner.Character:SetAttribute("IsInBrush", if share < 1 then true else nil)
		refreshSpeed(runner)
	end
end

--[[
	Applies what a player's skills change, on top of any pet.
]]
function Module:SetTraining(runner: Runner, training: Training)
	runner.Training = training
	refreshSpeed(runner)
end

function Module:SetGrappleShots(runner: Runner, shots: number)
	runner.GrappleShots = shots
	runner.Character:SetAttribute("GrappleShots", shots)
end

--[[
	Keeps the truck's sides from hurting a runner for a moment, but not its front.
]]
function Module:Protect(runner: Runner, seconds: number)
	runner.ProtectedUntil = workspace:GetServerTimeNow() + seconds
end

--[[
	Keeps the truck from hurting a runner at all for a moment.
]]
function Module:Shield(runner: Runner, seconds: number)
	runner.DodgingUntil = math.max(runner.DodgingUntil, workspace:GetServerTimeNow() + seconds)
end

--[[
	Keeps a runner who rolls safe from everything until they are back on their feet,
	and lets everybody see it.
]]
function Module:Dodge(runner: Runner, seconds: number)
	Module:Shield(runner, seconds)
	runner.RollingUntil = workspace:GetServerTimeNow() + seconds
	runner.Character:SetAttribute("BubbleUntil", runner.DodgingUntil)
end

function Module:GetBelongings(runner: Runner): Belongings
	return {
		Health = runner.Humanoid.Health,
		HammerCharges = runner.HammerCharges,
		Bananas = runner.Bananas,
		RayShots = runner.RayShots,
		GrappleShots = runner.GrappleShots,
		HasLauncher = runner.HasLauncher,
		VanishReadyAt = runner.VanishReadyAt,
		RayReadyAt = runner.RayReadyAt,
	}
end

function Module:SetBelongings(runner: Runner, belongings: Belongings)
	runner.Humanoid.Health = belongings.Health
	Module:SetVanishReadyAt(runner, belongings.VanishReadyAt)
	Module:SetRayReadyAt(runner, belongings.RayReadyAt)
	Module:SetHammerCharges(runner, belongings.HammerCharges)
	Module:SetBananas(runner, belongings.Bananas)
	Module:SetRayShots(runner, belongings.RayShots)
	Module:SetGrappleShots(runner, belongings.GrappleShots)
	Module:SetLauncher(runner, belongings.HasLauncher)
end

--[[
	Puts a runner somewhere else, standing still.
]]
function Module:Place(runner: Runner, spot: CFrame)
	runner.Character:PivotTo(spot)
	runner.Root.AssemblyLinearVelocity = Vector3.zero
	runner.Root.AssemblyAngularVelocity = Vector3.zero
end

--[[
	Returns the runner a player controls right now, if any.
]]
function Module:Find(player: Player): Runner?
	return getRunner(player)
end

function Module:OnAdded(handler: (runner: Runner) -> ())
	table.insert(addedHandlers, handler)
end

--[[
	Sets what may save a runner from a knockout. It returns whether it did, and
	moves them to safety itself.
]]
function Module:SetRescue(newRescue: (runner: Runner, direction: Vector3) -> boolean)
	rescue = newRescue
end

function Module:SetCharging(runner: Runner, isCharging: boolean)
	runner.ChargingSince = if isCharging then workspace:GetServerTimeNow() else nil
	runner.Character:SetAttribute("ChargingSince", runner.ChargingSince)
	refreshSpeed(runner)
end

function Module:SetRayReadyAt(runner: Runner, readyAt: number)
	runner.RayReadyAt = readyAt
	runner.Character:SetAttribute("RayReadyAt", readyAt)
end

function Module:Power(runner: Runner, seconds: number)
	runner.PoweredUntil = workspace:GetServerTimeNow() + seconds
	runner.Character:SetAttribute("PoweredUntil", runner.PoweredUntil)
	refreshSpeed(runner)
	task.delay(seconds + 0.05, function()
		if runner.IsAlive then
			refreshSpeed(runner)
		end
	end)
end

function Module:IsPowered(runner: Runner): boolean
	return runner.PoweredUntil > workspace:GetServerTimeNow()
end

function Module:Boost(runner: Runner, seconds: number)
	-- A short burst never cuts a longer one off.
	runner.BoostedUntil = math.max(runner.BoostedUntil, workspace:GetServerTimeNow() + seconds)
	refreshSpeed(runner)
	task.delay(seconds + 0.05, function()
		if runner.IsAlive then
			refreshSpeed(runner)
		end
	end)
end

--[[
	Sets when a runner can turn invisible again. Their button shows for as long
	as the character carries the attribute.
]]
function Module:SetVanishReadyAt(runner: Runner, readyAt: number)
	runner.VanishReadyAt = readyAt
	runner.Character:SetAttribute("VanishReadyAt", readyAt)
end

--[[
	Sets what an action does. Players trigger it through the RunnerAction
	remote, and bots through Act.
]]
function Module:RegisterAction(action: string, handler: ActionHandler)
	actionHandlers[action] = handler
end

function Module:Act(runner: Runner, action: string, direction: Vector3)
	local handler = actionHandlers[action]
	if handler and runner.IsAlive then
		handler(runner, direction)
	end
end

function Module:OnDowned(handler: (runner: Runner, byPlayer: Player?) -> ())
	table.insert(downedHandlers, handler)
end

function Module:Init()
	CollisionGroups.register()
	ReplicatedStorage.Remotes.RunnerAction.OnServerEvent:Connect(onRunnerAction)
	ReplicatedStorage.Remotes.ItemSelect.OnServerEvent:Connect(onItemSelected)
end

return Module
