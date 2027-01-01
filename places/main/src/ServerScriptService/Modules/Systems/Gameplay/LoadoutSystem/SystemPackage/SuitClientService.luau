--!strict

const CollectionService = game:GetService("CollectionService")
const Players = game:GetService("Players")
const RunService = game:GetService("RunService")

const SuitBuilder = require("./SuitBuilder")
const SumoPoses = require("./SumoPoses")
const WeaponRig = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/WeaponSystem/SystemPackage/WeaponRig"
)

-- A soft part that trails behind the body and swings until it settles.
type Spring = { Offset: Vector3, Speed: Vector3, Carried: Vector3, LastSpot: Vector3? }
type Feel = { Stiffness: number, Damping: number, Inertia: number, Reach: number }
type Follower = { Bone: Bone, Limb: BasePart }
type Suit = {
	Model: Model,
	Body: MeshPart,
	Size: Vector3,
	Scale: number,
	Character: Model,
	Humanoid: Humanoid?,
	Root: BasePart?,
	Rig: WeaponRig.Rig?,
	Followers: { Follower },
	Chest: Follower,
	Hips: Follower,
	BellyBone: Bone,
	FlapBone: Bone,
	Belly: Spring,
	Flap: Spring,
	Weight: number,
	Arms: number,
	Walk: number,
	Air: number,
	Phase: number,
	Heading: Vector3,
	Sink: number,
	SinkSpeed: number,
	FallSpeed: number,
	ShikoAt: number?,
	HasStomped: boolean,
	PoppedAt: number?,
}

-- Which limb moves each bone. The suit is made for limbs with their middles there.
const LIMB_BY_BONE: { [string]: string } = {
	Hips = "LowerTorso",
	Chest = "UpperTorso",
	LeftArm = "LeftUpperArm",
	LeftForearm = "LeftLowerArm",
	LeftThigh = "LeftUpperLeg",
	LeftShin = "LeftLowerLeg",
	RightArm = "RightUpperArm",
	RightForearm = "RightLowerArm",
	RightThigh = "RightUpperLeg",
	RightShin = "RightLowerLeg",
}
const FARTHEST = 220 -- studs from the camera
const SLOWEST_WALK = 1.5
const BLEND_RESPONSE = 11
const BELLY: Feel = { Stiffness = 190, Damping = 8, Inertia = 0.35, Reach = 0.42 }
const FLAP: Feel = { Stiffness = 90, Damping = 6, Inertia = 0.5, Reach = 0.8 }
const FLAP_LENGTH = 1 -- studs
-- How far it swings, in radians. Behind it are the legs.
const LEAST_FLAP = -0.08
const MOST_FLAP = 1
-- Any jump between two frames this long is a teleport.
const TELEPORT = 12
const SINK_STIFFNESS = 150
const SINK_DAMPING = 13
const MOST_SINK = 1
const SOFTEST_LANDING = 10
const LANDING_SHARE = 0.17
const REFRESH_SECONDS = 0.1
-- After this long, a suit was put on before this client came to look.
const LATEST_SHIKO = 1.5
const SQUASH = 0.45

local Module = {}

local suits: { [Model]: Suit } = {}
local rule: ((character: Model) -> boolean)? = nil
local stompHandlers: { (spot: Vector3) -> () } = {}

local function createSpring(): Spring
	return { Offset = Vector3.zero, Speed = Vector3.zero, Carried = Vector3.zero, LastSpot = nil }
end

local function findSuit(model: Model): Suit?
	local body = model:FindFirstChild("Body")
	local character = model.Parent
	if not body or not body:IsA("MeshPart") or not character or not character:IsA("Model") then
		return nil
	end
	local followers: { Follower } = {}
	local byBone: { [string]: Follower } = {}
	for boneName, limbName in LIMB_BY_BONE do
		local bone = body:FindFirstChild(boneName)
		local limb = character:FindFirstChild(limbName)
		if not bone or not bone:IsA("Bone") or not limb or not limb:IsA("BasePart") then
			return nil
		end
		local follower = { Bone = bone, Limb = limb }
		byBone[boneName] = follower
		table.insert(followers, follower)
	end
	local belly, flap = body:FindFirstChild("Belly"), body:FindFirstChild("Flap")
	if not belly or not belly:IsA("Bone") or not flap or not flap:IsA("Bone") then
		return nil
	end
	local root = character:FindFirstChild("HumanoidRootPart")
	local isPlayer = Players:GetPlayerFromCharacter(character) ~= nil
	local scale = model:GetAttribute("Scale")
	return {
		Model = model,
		Body = body,
		Size = body.Size,
		Scale = if typeof(scale) == "number" then scale else 1,
		Character = character,
		Humanoid = character:FindFirstChildOfClass("Humanoid"),
		Root = if root and root:IsA("BasePart") then root else nil,
		-- Copies of a player in a scene are posed by that scene.
		Rig = if isPlayer then WeaponRig.find(character) else nil,
		Followers = followers,
		Chest = byBone.Chest,
		Hips = byBone.Hips,
		BellyBone = belly,
		FlapBone = flap,
		Belly = createSpring(),
		Flap = createSpring(),
		Weight = 0,
		Arms = 0,
		Walk = 0,
		Air = 0,
		Phase = 0,
		Heading = -Vector3.zAxis,
		Sink = 0,
		SinkSpeed = 0,
		FallSpeed = 0,
		ShikoAt = nil,
		HasStomped = false,
		PoppedAt = nil,
	}
end

local function approach(from: number, to: number, deltaTime: number): number
	return from + (to - from) * (1 - math.exp(-BLEND_RESPONSE * deltaTime))
end

local function stepSink(suit: Suit, humanoid: Humanoid, climb: number, deltaTime: number)
	if humanoid.FloorMaterial == Enum.Material.Air then
		suit.FallSpeed = math.max(-climb, 0)
	elseif suit.FallSpeed > 0 then
		if suit.FallSpeed > SOFTEST_LANDING then
			suit.SinkSpeed += suit.FallSpeed * LANDING_SHARE
		end
		suit.FallSpeed = 0
	end
	suit.SinkSpeed -= (suit.Sink * SINK_STIFFNESS + suit.SinkSpeed * SINK_DAMPING) * deltaTime
	suit.Sink = math.clamp(suit.Sink + suit.SinkSpeed * deltaTime, 0, MOST_SINK)
end

local function getShikoPose(suit: Suit, root: BasePart, rig: WeaponRig.Rig): WeaponRig.Pose?
	local startedAt = suit.ShikoAt
	if not startedAt then
		return nil
	end
	local seconds = os.clock() - startedAt
	if seconds > SumoPoses.ShikoSeconds or suit.Walk > 0.3 or suit.Air > 0.3 then
		suit.ShikoAt = nil
		return nil
	end
	if seconds > SumoPoses.StompSeconds and not suit.HasStomped then
		suit.HasStomped = true
		local spot = root.CFrame * Vector3.new(1.35 * rig.Scale, rig.Floor, 0)
		suit.Belly.Speed -= Vector3.yAxis * 9
		for _, handler in stompHandlers do
			handler(spot)
		end
	end
	return SumoPoses.shiko(seconds, os.clock())
end

-- Whether an animation swings what the hands hold.
local function isSwinging(humanoid: Humanoid): boolean
	local animator = humanoid:FindFirstChildOfClass("Animator")
	if not animator then
		return false
	end
	for _, track in animator:GetPlayingAnimationTracks() do
		local priority = track.Priority
		-- Core is the lowest priority, with the highest number.
		local isSwing = priority.Value >= Enum.AnimationPriority.Action2.Value
			and priority ~= Enum.AnimationPriority.Core
		if isSwing and track.WeightTarget > 0 then
			return true
		end
	end
	return false
end

local function isHoldingToy(character: Model): boolean
	for _, child in character:GetChildren() do
		if child:GetAttribute("HeldBy") == "RightHand" then
			return true
		end
	end
	return false
end

local function poseBody(suit: Suit, deltaTime: number)
	local rig, root, humanoid = suit.Rig, suit.Root, suit.Humanoid
	if not rig or not root or not humanoid then
		return
	end
	local now = os.clock()
	local velocity = root.AssemblyLinearVelocity
	local isFree = humanoid.Health > 0
		and not humanoid.Sit
		and not humanoid.PlatformStand
		and not suit.PoppedAt
		and (rule == nil or rule(suit.Character))
	suit.Weight = approach(suit.Weight, if isFree then 1 else 0, deltaTime)
	suit.Arms = approach(suit.Arms, if isFree and not isSwinging(humanoid) then 1 else 0, deltaTime)
	stepSink(suit, humanoid, velocity.Y, deltaTime)
	if suit.Weight < 0.01 then
		return
	end

	local flat = velocity * Vector3.new(1, 0, 1)
	local speed = flat.Magnitude
	local isInAir = humanoid.FloorMaterial == Enum.Material.Air
	suit.Walk = approach(suit.Walk, if speed > SLOWEST_WALK then 1 else 0, deltaTime)
	suit.Air = approach(suit.Air, if isInAir then 1 else 0, deltaTime)
	if speed > SLOWEST_WALK then
		suit.Heading = root.CFrame:VectorToObjectSpace(flat / speed)
		suit.Phase += SumoPoses.getCadence(speed) * deltaTime
	end

	local pose = getShikoPose(suit, root, rig) or SumoPoses.stand(now)
	pose = WeaponRig.mix(pose, SumoPoses.walk(suit.Phase, speed, suit.Heading), suit.Walk)
	pose = WeaponRig.mix(pose, SumoPoses.float(velocity.Y, now), suit.Air)
	pose = SumoPoses.sink(pose, suit.Sink)
	if isHoldingToy(suit.Character) then
		pose = SumoPoses.hold(pose)
	end
	WeaponRig.apply(rig, pose, suit.Arms, suit.Weight, 0)
end

-- Steps a spring whose middle the body carries to a spot. Returns how far it trails.
local function trail(
	spring: Spring,
	feel: Feel,
	spot: Vector3,
	scale: number,
	deltaTime: number
): Vector3
	local lastSpot = spring.LastSpot
	spring.LastSpot = spot
	local carried = if lastSpot then (spot - lastSpot) / deltaTime else Vector3.zero
	if not lastSpot or (spot - lastSpot).Magnitude > TELEPORT then
		spring.Offset, spring.Speed, spring.Carried = Vector3.zero, Vector3.zero, Vector3.zero
		return Vector3.zero
	end
	-- It keeps some of the speed it had while the body already changed.
	local speed = spring.Speed - (carried - spring.Carried) * feel.Inertia
	speed -= (spring.Offset * feel.Stiffness + speed * feel.Damping) * deltaTime
	spring.Carried = carried
	local offset = spring.Offset + speed * deltaTime
	local most = feel.Reach * scale
	if offset.Magnitude > most then
		offset = offset.Unit * most
		speed *= 0.6
	end
	spring.Offset, spring.Speed = offset, speed
	return offset
end

-- How much wider and taller the suit is while it takes a hit.
local function getSquash(suit: Suit): Vector3
	if not suit.PoppedAt then
		return Vector3.one
	end
	local share = math.clamp((os.clock() - suit.PoppedAt) / SuitBuilder.PopSeconds, 0, 1)
	local press = if share < 0.5
		then math.sin(share * 2 * math.pi)
		else -0.5 * math.sin((share - 0.5) * 2 * math.pi)
	return Vector3.new(1 + press * SQUASH * 0.7, 1 - press * SQUASH, 1 + press * SQUASH * 0.7)
end

local function moveBones(suit: Suit, deltaTime: number)
	local body = suit.Body
	if not suit.PoppedAt and suit.Model:GetAttribute("IsPopping") then
		suit.PoppedAt = os.clock()
	end
	local squash = getSquash(suit)
	if suit.PoppedAt then
		body.Size = suit.Size * squash
	end
	local origin = body.CFrame
	local middle = suit.Chest.Limb.CFrame
	local function move(bone: Bone, goal: CFrame)
		if suit.PoppedAt then
			local spot = middle:PointToObjectSpace(goal.Position) * squash
			goal = goal.Rotation + middle:PointToWorldSpace(spot)
		end
		bone.Transform = (origin * bone.CFrame):ToObjectSpace(goal)
	end
	for _, follower in suit.Followers do
		move(follower.Bone, follower.Limb.CFrame)
	end

	local chest, hips = suit.Chest, suit.Hips
	local function carry(follower: Follower, bone: Bone): CFrame
		return follower.Limb.CFrame * follower.Bone.CFrame:ToObjectSpace(bone.CFrame)
	end
	local belly = carry(chest, suit.BellyBone):Lerp(carry(hips, suit.BellyBone), 0.5)
	move(suit.BellyBone, belly + trail(suit.Belly, BELLY, belly.Position, suit.Scale, deltaTime))

	local flap = carry(hips, suit.FlapBone)
	local length = FLAP_LENGTH * suit.Scale
	local tip = flap * Vector3.new(0, -length, 0)
	local swing = flap:VectorToObjectSpace(trail(suit.Flap, FLAP, tip, suit.Scale, deltaTime))
	local ahead = math.clamp(-swing.Z / length, LEAST_FLAP, MOST_FLAP)
	move(suit.FlapBone, flap * CFrame.Angles(ahead, 0, swing.X / length * 0.6))
end

local function getNearby(): { Suit }
	local eye = workspace.CurrentCamera.CFrame.Position
	local nearby: { Suit } = {}
	for model, suit in suits do
		if not model:IsDescendantOf(workspace) or not suit.Chest.Limb.Parent then
			suits[model] = nil
		elseif (suit.Body.Position - eye).Magnitude < FARTHEST then
			table.insert(nearby, suit)
		end
	end
	return nearby
end

-- Looks again and again, since the parts of a suit and of who wears it arrive in any
-- order, and a body that is still loading leaves the world for a moment.
local function refresh()
	for _, model in CollectionService:GetTagged(SuitBuilder.Tag) do
		if not model:IsA("Model") or suits[model] or not model:IsDescendantOf(workspace) then
			continue
		end
		local suit = findSuit(model)
		if not suit then
			continue
		end
		suits[model] = suit
		local putOnAt = model:GetAttribute("PutOnAt")
		if
			typeof(putOnAt) == "number"
			and workspace:GetServerTimeNow() - putOnAt < LATEST_SHIKO
		then
			suit.ShikoAt = os.clock()
		end
	end
end

--[[
	Sets which characters the suit may pose. The others have something else that poses
	them, and the suit only follows.
]]
function Module:SetRule(newRule: (character: Model) -> boolean)
	rule = newRule
end

--[[
	Runs a handler with the spot on the ground each time a foot stomps.
]]
function Module:OnStomp(handler: (spot: Vector3) -> ())
	table.insert(stompHandlers, handler)
end

function Module:Init()
	-- Animations write their poses before this event, so this goes on top.
	RunService.PreSimulation:Connect(function(deltaTime: number)
		local step = math.clamp(deltaTime, 1 / 240, 1 / 30)
		for _, suit in getNearby() do
			poseBody(suit, step)
		end
	end)
	RunService.PreRender:Connect(function(deltaTime: number)
		local step = math.clamp(deltaTime, 1 / 240, 1 / 30)
		for _, suit in getNearby() do
			moveBones(suit, step)
		end
	end)
	task.spawn(function()
		while true do
			refresh()
			task.wait(REFRESH_SECONDS)
		end
	end)
end

return Module
