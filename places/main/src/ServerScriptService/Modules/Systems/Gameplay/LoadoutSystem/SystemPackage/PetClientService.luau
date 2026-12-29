--!strict

const CollectionService = game:GetService("CollectionService")
const Players = game:GetService("Players")
const RunService = game:GetService("RunService")

const PetModelBuilder = require("./PetModelBuilder")
const PetPieces = require("./PetPieces")
const PetTemperament = require("./PetTemperament")

type Pet = PetModelBuilder.Pet

-- What a pet is up to. Pets decide this on their own.
export type Mood = "Happy" | "Curious" | "Nap" | "Scared"

export type PetEvent = {
	PetId: string,
	Position: Vector3,
	Mood: Mood,
	IsWaking: boolean?,
}

type Display = {
	PetId: string,
	Pet: Pet,
	CFrame: CFrame,
	NapShare: number,
	IsAsleep: boolean,
	AwakeUntil: number,
	SnoresAt: number,
}

type Follower = {
	PetId: string,
	Pet: Pet,
	Position: Vector3,
	Velocity: Vector3,
	Heading: Vector3,
	Lean: Vector3, -- radians: forward, unused, to its left
	WalkShare: number,
	NapShare: number,
	TrickAt: number, -- when it starts its next one
	Stride: number,
	Mood: Mood,
	StillSince: number,
	SpeaksAt: number,
	Phase: number, -- keeps pets from moving in step
}

const FOLLOW_OFFSET = Vector3.new(3.6, -3, 3)
-- A spring, so a pet eases into a run and coasts to a stop.
const FOLLOW_STIFFNESS = 60
const FOLLOW_DAMPING = 13
const LEAN_RESPONSE = 7
const RUN_LEAN = 0.011 -- radians for each stud per second
const MOST_LEAN = 0.32
const SHARE_RESPONSE = 6
const TRICK_SECONDS = 0.8
const TRICK_HEIGHT = 2.2
const TRICK_GAP = NumberRange.new(7, 16)
const TURN_RESPONSE = 8
-- Past this the pet jumps to its owner, as after a trip to the map.
const LOST_DISTANCE = 60
const FLAP_SPEED = 13
const VANISHED_TO_OWNER = 0.65
const CURIOUS_SECONDS = 1.6
const STILL_SPEED = 1.5
const WANDER_REACH = 4.5
const SCARE_RANGE = 60
const SCARE_SPEED = 25
const HIDE_OFFSET = Vector3.new(0, -3, 2.6)
const QUIETEST_SECONDS = 9
const LOUDEST_SECONDS = 20
const SNORE_SECONDS = 3.2
-- A pet in the shop wakes up when a player comes this close.
const WAKE_RANGE = 22
const AWAKE_SECONDS = 5
const NAP_RESPONSE = 5
const BLINK_SECONDS = 0.13
const STEP_ANGLE = 0.6
const ARM_ANGLE = 0.16
const WING_ANGLE = 0.5
const NAP_WING_ANGLE = 0.35
const LEAST_SQUASH = 0.03 -- studs
-- Pets farther from the camera than this hold still, to save the work.
const FARTHEST_POSE = 160
-- On a character that has a pet and no player.
const OWNER_TAG = "PetOwner"

local Module = {}

local followers: { [Instance]: Follower? } = {}
local displays: { Display } = {}
local voiceHandlers: { (event: PetEvent) -> () } = {}
local random = Random.new()
local vanished: { [Model]: boolean? } = {}

local function dismiss(owner: Instance)
	local follower = followers[owner]
	if follower then
		follower.Pet.Model:Destroy()
		followers[owner] = nil
	end
end

local function getOwners(): { Instance }
	local owners: { Instance } = CollectionService:GetTagged(OWNER_TAG)
	for _, player in Players:GetPlayers() do
		table.insert(owners, player)
	end
	return owners
end

local function getCharacter(owner: Instance): Model?
	if owner:IsA("Player") then
		return owner.Character
	end
	return if owner:IsA("Model") then owner else nil
end

-- A quick blink every few seconds, out of step with other pets.
local function getBlink(petId: string, phase: number): number
	local time = (os.clock() + phase * 3) % PetTemperament.get(petId).BlinkSeconds
	return if time < BLINK_SECONDS then 1 else 0
end

-- Turns a limb about the joint it grows from.
local function getLimbTurn(
	limb: PetPieces.Limb,
	stride: number,
	walkShare: number,
	napShare: number
): CFrame
	local turn: CFrame
	local awake = 1 - napShare
	if limb.Kind == "Leg" then
		local step = math.sin(stride) * limb.Side * STEP_ANGLE
		turn = CFrame.Angles(step * walkShare * awake, 0, 0)
	elseif limb.Kind == "Arm" then
		-- Standing pets still sway a little, or they look like statues.
		local sway = math.sin(stride) * -limb.Side * ARM_ANGLE
		turn = CFrame.Angles(sway * (0.35 + walkShare) * awake, 0, 0)
	else
		local beat = math.sin(os.clock() * FLAP_SPEED * 0.6) * WING_ANGLE * awake
		turn = CFrame.Angles(0, 0, limb.Side * (beat - NAP_WING_ANGLE * napShare))
	end
	return CFrame.new(limb.Pivot) * turn * CFrame.new(-limb.Pivot)
end

local function pose(
	pet: Pet,
	base: CFrame,
	stride: number,
	parts: { BasePart },
	cframes: { CFrame },
	napShare: number,
	blinkShare: number,
	walkShare: number
)
	local hop = math.abs(math.sin(stride)) * pet.Bounce * (1 - napShare)
	-- Squashing at the bottom of each hop is most of the jelly feeling.
	local squash = 1 - (1 - math.abs(math.sin(stride))) ^ 3 * 0.22
	-- A napping pet melts into a puddle that breathes.
	local breath = 0.62 + math.sin(stride) * 0.06
	if pet.IsRigid then
		squash = 1
	else
		squash += (breath - squash) * napShare
	end
	local lift = base * CFrame.new(0, pet.Hover * (1 - napShare) + hop, 0)
	if pet.IsRigid then
		-- Hard things cannot melt, so they tip over a little and rock.
		lift *= CFrame.Angles(0, 0, napShare * (0.16 + math.sin(stride) * 0.05))
	end
	local scale = Vector3.new(2 - squash, squash, 2 - squash)
	local flap = math.sin(os.clock() * FLAP_SPEED)
	for _, piece in pet.Pieces do
		local offset = piece.Offset
		local rides = piece.Rides or offset.Position
		local position = offset.Position - rides + rides * scale
		if piece.Blink then
			position += piece.Blink * blinkShare
		end
		local posed = offset.Rotation + position
		if piece.Flap ~= 0 then
			posed = CFrame.new(0, 1.7, 0)
				* CFrame.Angles(0, 0, piece.Flap * flap * (1 - napShare))
				* CFrame.new(0, -1.7, 0)
				* posed
		end
		if piece.Limb then
			posed = getLimbTurn(piece.Limb, stride, walkShare, napShare) * posed
		end
		if piece.IsClosedLid then
			local transparency = if blinkShare > 0.5 then 0 else 1
			if piece.Part.Transparency ~= transparency then
				piece.Part.Transparency = transparency
			end
		elseif piece.IsOpenEye then
			local transparency = if blinkShare > 0.5 then 1 else 0
			if piece.Part.Transparency ~= transparency then
				piece.Part.Transparency = transparency
			end
		end
		if piece.SoftSize then
			local size = piece.SoftSize * scale
			-- Resizing costs more than moving, so a change nobody sees is skipped.
			if (piece.Part.Size - size).Magnitude > LEAST_SQUASH then
				piece.Part.Size = size
			end
		end
		table.insert(parts, piece.Part)
		table.insert(cframes, lift * posed)
	end
end

local function getMood(follower: Follower, root: BasePart): Mood
	local truck = workspace:FindFirstChild("Truck")
	local chassis = truck and truck:FindFirstChild("Chassis")
	if chassis and chassis:IsA("BasePart") then
		local isNear = (chassis.Position - root.Position).Magnitude < SCARE_RANGE
		if isNear and chassis.AssemblyLinearVelocity.Magnitude > SCARE_SPEED then
			return "Scared"
		end
	end
	if root.AssemblyLinearVelocity.Magnitude > STILL_SPEED then
		follower.StillSince = os.clock()
	end
	local stillFor = os.clock() - follower.StillSince
	if stillFor > PetTemperament.get(follower.PetId).NapSeconds then
		return "Nap"
	end
	if stillFor > CURIOUS_SECONDS then
		return "Curious"
	end
	return "Happy"
end

local function getGoal(follower: Follower, root: BasePart): CFrame
	local time = os.clock() * 0.7 + follower.Phase
	local temperament = PetTemperament.get(follower.PetId)
	if follower.Mood == "Scared" and not temperament.IsBrave then
		local shiver = Vector3.xAxis * math.sin(os.clock() * 45) * 0.12
		return root.CFrame * CFrame.new(HIDE_OFFSET + shiver)
	elseif follower.Mood == "Curious" then
		local wander = Vector3.new(math.sin(time * 1.7), 0, math.cos(time))
			* WANDER_REACH
			* temperament.Wander
		return root.CFrame * CFrame.new(FOLLOW_OFFSET + wander * Vector3.new(0.4, 1, 0.6))
	end
	return root.CFrame * CFrame.new(FOLLOW_OFFSET)
end

local function speak(petId: string, position: Vector3, mood: Mood, isWaking: boolean?)
	local event: PetEvent = {
		PetId = petId,
		Position = position,
		Mood = mood,
		IsWaking = isWaking,
	}
	for _, handler in voiceHandlers do
		handler(event)
	end
end

local function updateMood(follower: Follower, root: BasePart)
	local mood: Mood = getMood(follower, root)
	local now = os.clock()
	if mood ~= follower.Mood then
		local wasNapping = follower.Mood == "Nap"
		follower.Mood = mood :: Mood
		if wasNapping and mood ~= "Scared" then
			speak(follower.PetId, follower.Position, mood, true)
		end
		if mood == "Scared" then
			speak(follower.PetId, follower.Position, mood)
			follower.SpeaksAt = now + QUIETEST_SECONDS
		elseif mood == "Nap" then
			follower.SpeaksAt = now + SNORE_SECONDS
		end
	end
	if now >= follower.SpeaksAt then
		speak(follower.PetId, follower.Position, mood)
		follower.SpeaksAt = now
			+ (
				if mood == "Nap"
					then SNORE_SECONDS
					else random:NextNumber(QUIETEST_SECONDS, LOUDEST_SECONDS)
			)
	end
end

-- A crouch, a spin in the air, and a landing.
local function getTrick(follower: Follower, isAwake: boolean): CFrame
	local now = os.clock()
	local share = (now - follower.TrickAt) / TRICK_SECONDS
	if share > 1 or not isAwake then
		if share > 0 then
			follower.TrickAt = now + random:NextNumber(TRICK_GAP.Min, TRICK_GAP.Max)
		end
		return CFrame.identity
	elseif share < 0 then
		return CFrame.identity
	end
	local flight = math.clamp((share - 0.15) / 0.7, 0, 1)
	local eased = flight * flight * (3 - 2 * flight)
	local height = 4 * flight * (1 - flight) * TRICK_HEIGHT
	return CFrame.new(0, height, 0) * CFrame.Angles(0, eased * math.pi * 2, 0)
end

local function updateFollower(
	owner: Instance,
	deltaTime: number,
	parts: { BasePart },
	cframes: { CFrame }
)
	local petId = owner:GetAttribute("PetId")
	local character = getCharacter(owner)
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local isOffstage = character ~= nil and character:GetAttribute("IsOffstage") == true
	local isShown = typeof(petId) == "string"
		and root ~= nil
		and not root:IsA("Seat")
		and not isOffstage
	local follower = followers[owner]
	if follower and (not isShown or follower.PetId ~= petId) then
		dismiss(owner)
		follower = nil
	end
	if not isShown or not root or not root:IsA("BasePart") then
		return
	end
	local spot = (root.CFrame * CFrame.new(FOLLOW_OFFSET)).Position
	if not follower then
		local pet = PetModelBuilder.build(petId :: string)
		if not pet then
			return
		end
		pet.Model.Parent = workspace
		local created: Follower = {
			PetId = petId :: string,
			Pet = pet,
			Position = spot,
			Velocity = Vector3.zero,
			Heading = root.CFrame.LookVector,
			Lean = Vector3.zero,
			WalkShare = 0,
			NapShare = 0,
			TrickAt = os.clock() + random:NextNumber(TRICK_GAP.Min, TRICK_GAP.Max),
			Stride = 0,
			Mood = "Happy",
			StillSince = os.clock(),
			SpeaksAt = os.clock() + random:NextNumber(3, QUIETEST_SECONDS),
			Phase = random:NextNumber(0, 6),
		}
		followers[owner] = created
		follower = created
	end
	local current = follower :: Follower
	updateMood(current, root)
	local goal = getGoal(current, root).Position
	local offset = goal - current.Position
	if offset.Magnitude > LOST_DISTANCE then
		current.Position = goal
		current.Velocity = Vector3.zero
	else
		local step = math.min(deltaTime, 1 / 30)
		current.Velocity += (offset * FOLLOW_STIFFNESS - current.Velocity * FOLLOW_DAMPING) * step
		current.Position += current.Velocity * step
	end
	local speed = math.min(offset.Magnitude, 4)
	local isNapping = current.Mood == "Nap"
	local pace = if isNapping then 1.8 else 2.6 + speed * 2.4
	current.Stride += deltaTime * pace
	local settle = 1 - math.exp(-SHARE_RESPONSE * deltaTime)
	current.NapShare += ((if isNapping then 1 else 0) - current.NapShare) * settle
	current.WalkShare += (speed / 4 - current.WalkShare) * settle

	local flat = offset * Vector3.new(1, 0, 1)
	local facing = if flat.Magnitude > 0.7 then flat.Unit else root.CFrame.LookVector
	local turned = current.Heading:Lerp(facing, 1 - math.exp(-TURN_RESPONSE * deltaTime))
	if (turned * Vector3.new(1, 0, 1)).Magnitude > 0.1 then
		current.Heading = turned
	end
	local heading = current.Heading * Vector3.new(1, 0, 1)
	local base = CFrame.lookAlong(
		current.Position,
		if heading.Magnitude > 0.05 then heading else -Vector3.zAxis
	)
	local drift = base:VectorToObjectSpace(current.Velocity) * RUN_LEAN
	local lean = Vector3.new(
		math.clamp(drift.Z, -MOST_LEAN, MOST_LEAN),
		0,
		math.clamp(-drift.X, -MOST_LEAN, MOST_LEAN)
	)
	current.Lean = current.Lean:Lerp(lean, 1 - math.exp(-LEAN_RESPONSE * deltaTime))
	local isPlayful = current.Mood == "Happy" or current.Mood == "Curious"
	pose(
		current.Pet,
		base * getTrick(current, isPlayful) * CFrame.Angles(current.Lean.X, 0, current.Lean.Z),
		current.Stride,
		parts,
		cframes,
		current.NapShare,
		if isNapping then 1 else getBlink(current.PetId, current.Phase),
		current.WalkShare
	)
end

local function setModifier(model: Model, amount: number)
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("BasePart") or descendant:IsA("Decal") then
			(descendant :: any).LocalTransparencyModifier = amount
		end
	end
end

local function updateVanished()
	for _, owner in getOwners() do
		local character = getCharacter(owner)
		if not character then
			continue
		end
		local vanishedUntil = character:GetAttribute("VanishedUntil")
		local isVanished = typeof(vanishedUntil) == "number"
			and vanishedUntil > workspace:GetServerTimeNow()
		if not isVanished and not vanished[character] then
			continue
		end
		-- The camera script resets this every frame, so it is set every frame.
		local hidden = if owner == Players.LocalPlayer then VANISHED_TO_OWNER else 1
		setModifier(character, if isVanished then hidden else 0)
		vanished[character] = if isVanished then true else nil
		local follower = followers[owner]
		if follower then
			setModifier(follower.Pet.Model, if isVanished then hidden else 0)
		end
	end
end

-- Shop pets sleep until somebody comes to look at them.
local function updateDisplay(display: Display, deltaTime: number)
	local now = os.clock()
	local character = Players.LocalPlayer.Character
	local position = display.CFrame.Position
	if character and (character:GetPivot().Position - position).Magnitude < WAKE_RANGE then
		display.AwakeUntil = now + AWAKE_SECONDS
	end
	local isAsleep = now > display.AwakeUntil
	if display.IsAsleep and not isAsleep then
		speak(display.PetId, position, "Happy", true)
	end
	display.IsAsleep = isAsleep
	local goal = if isAsleep then 1 else 0
	display.NapShare += (goal - display.NapShare) * (1 - math.exp(-NAP_RESPONSE * deltaTime))
	if isAsleep and now >= display.SnoresAt then
		display.SnoresAt = now + SNORE_SECONDS
		speak(display.PetId, position, "Nap")
	end
end

local function update(deltaTime: number)
	local parts: { BasePart } = {}
	local cframes: { CFrame } = {}
	for _, owner in getOwners() do
		updateFollower(owner, deltaTime, parts, cframes)
	end
	local now = os.clock()
	local eye = workspace.CurrentCamera.CFrame.Position
	for index, display in displays do
		if (display.CFrame.Position - eye).Magnitude > FARTHEST_POSE then
			continue
		end
		updateDisplay(display, deltaTime)
		local awake = 1 - display.NapShare
		local turn = CFrame.Angles(0, math.sin(now * 0.8 + index) * 0.5 * awake, 0)
		pose(
			display.Pet,
			display.CFrame * turn,
			now * (if display.IsAsleep then 1.8 else 2.4) + index,
			parts,
			cframes,
			display.NapShare,
			if display.IsAsleep then 1 else getBlink(display.PetId, index),
			0
		)
	end
	workspace:BulkMoveTo(parts, cframes, Enum.BulkMoveMode.FireCFrameChanged)
	updateVanished()
end

--[[
	Keeps a pet in one place, for shops. It naps while nobody is near.
]]
function Module:AddDisplay(petId: string, cframe: CFrame)
	local pet = PetModelBuilder.build(petId)
	if pet then
		pet.Model.Parent = workspace
		table.insert(displays, {
			PetId = petId,
			Pet = pet,
			CFrame = cframe,
			NapShare = 1,
			IsAsleep = true,
			AwakeUntil = 0,
			-- Out of step, or they would snore as a choir.
			SnoresAt = os.clock() + random:NextNumber(0, SNORE_SECONDS),
		})
	end
end

--[[
	Calls a handler whenever a pet has something to say, from a snore to a growl.
]]
function Module:OnVoice(handler: (event: PetEvent) -> ())
	table.insert(voiceHandlers, handler)
end

function Module:Init()
	Players.PlayerRemoving:Connect(dismiss)
	CollectionService:GetInstanceRemovedSignal(OWNER_TAG):Connect(dismiss)
	RunService:BindToRenderStep("Pets", Enum.RenderPriority.Last.Value, update)
end

return Module
