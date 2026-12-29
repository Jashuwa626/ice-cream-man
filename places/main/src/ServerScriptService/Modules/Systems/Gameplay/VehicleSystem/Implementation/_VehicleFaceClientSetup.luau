--!strict

const CollectionService = game:GetService("CollectionService")
const Players = game:GetService("Players")
const ReplicatedStorage = game:GetService("ReplicatedStorage")
const RunService = game:GetService("RunService")

const BurstClientService = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/EffectsSystem/SystemPackage/BurstClientService"
)
const VehiclePersonality = require("../SystemPackage/VehiclePersonality")
const VehicleWobbleClientService = require("../SystemPackage/VehicleWobbleClientService")
const playSound = require("@game/ServerScriptService/Modules/Utilities/playSound")

type Face = {
	Model: Model,
	Chassis: BasePart,
	Personality: VehiclePersonality.Personality,
	IsDisplay: boolean, -- stands in the hub
	IsAsleep: boolean,
	IsBlinking: boolean,
	LitSide: number, -- of the siren lamps, and 0 for neither
	SleepShare: number,
	MouthSize: Vector3?, -- of the snoring mouth, before it moves
	AwakeUntil: number,
	SnoresAt: number,
	SpeaksAt: number,
}

const DISPLAY_TAG = "TruckDisplay"
const WAKE_RANGE = 24
const AWAKE_SECONDS = 6
const BLINK_SECONDS = 0.14
-- Slow enough that it never counts as flashing.
const LAMP_SECONDS = 0.45
const FALL_ASLEEP_RESPONSE = 4
const QUIET_SECONDS = 5 -- between two lines
const SHORTEST_CHATTER = 11
const LONGEST_CHATTER = 20
-- Vehicles farther from the camera than this keep their pose, to save the work.
const FARTHEST = 520
const SIGN_CLEARANCE = 12.4
const SPOKEN = Color3.fromRGB(255, 250, 240)

local Module = {}

local faces: { [Model]: Face? } = {}
local random = Random.new()

local function show(part: BasePart, isShown: boolean)
	part.Transparency = if isShown then 0 else 1
end

local function drawFace(face: Face)
	local isShut = face.IsAsleep or face.IsBlinking
	for _, part in face.Model:GetChildren() do
		if not part:IsA("BasePart") then
			continue
		end
		local isWatching = face.IsAsleep
			and face.Personality.SleepsWithOneEye
			and part:GetAttribute("Side") == 1
		if part.Name == "EyeOpen" then
			show(part, not isShut or isWatching == true)
		elseif part.Name == "EyeShut" then
			show(part, isShut and not isWatching)
		elseif part.Name == "MouthAwake" then
			show(part, not face.IsAsleep)
		elseif part.Name == "MouthAsleep" then
			show(part, face.IsAsleep)
		end
	end
end

local function lightLamps(face: Face, side: number)
	if side == face.LitSide then
		return
	end
	face.LitSide = side
	for _, part in face.Model:GetChildren() do
		if part.Name == "SirenLamp" and part:IsA("BasePart") then
			part.Material = if part:GetAttribute("Side") == side
				then Enum.Material.Neon
				else Enum.Material.SmoothPlastic
		end
	end
end

local function say(face: Face, lines: { string })
	local now = os.clock()
	if now < face.SpeaksAt then
		return
	end
	face.SpeaksAt = now + QUIET_SECONDS
	local line = lines[random:NextInteger(1, #lines)]
	if face.IsDisplay then
		-- Over the sign with its name and price.
		local spot = face.Chassis.Position + Vector3.yAxis * SIGN_CLEARANCE
		BurstClientService:Say(spot, line, SPOKEN, 0.8)
	else
		BurstClientService:Say(face.Chassis, line, SPOKEN, 1.2)
	end
end

local function snore(face: Face)
	local chassis = face.Chassis
	local scale = if face.IsDisplay then 1 else 1.7
	local nose = chassis.CFrame
		* CFrame.new(chassis.Size.X * 0.3, chassis.Size.Y * 0.5, -chassis.Size.Z * 0.45)
	BurstClientService:Doze(nose.Position, face.Personality.ZColor, scale)
	-- A whole row of sleepers in the hub only murmurs.
	local sound = playSound(if face.IsDisplay then "PetSnore" else "TruckSnore", chassis)
	sound.PlaybackSpeed = face.Personality.SnoreSpeed
end

local function isSleepy(face: Face): boolean
	if not face.IsDisplay then
		return not face.Model:GetAttribute("IsLive")
	end
	local character = Players.LocalPlayer.Character
	if character then
		local offset = character:GetPivot().Position - face.Chassis.Position
		if offset.Magnitude < WAKE_RANGE then
			face.AwakeUntil = os.clock() + AWAKE_SECONDS
		end
	end
	return os.clock() > face.AwakeUntil
end

-- Slow breaths that rock the whole body, or the light shake of an engine.
local function poseBody(face: Face, deltaTime: number)
	local goal = if face.IsAsleep then 1 else 0
	face.SleepShare += (goal - face.SleepShare) * (1 - math.exp(-FALL_ASLEEP_RESPONSE * deltaTime))
	local asleep = face.SleepShare
	local breath = math.sin(os.clock() * math.pi * 2 / face.Personality.SnoreSeconds)
	local idle = math.sin(os.clock() * 7) * 0.025 * (1 - asleep)
	local pivot = face.Model:FindFirstChild("BodyPivot")
	local joint = pivot and pivot:FindFirstChild("Wobble")
	if joint and joint:IsA("Motor6D") then
		joint.Transform = CFrame.new(0, breath * 0.16 * asleep + idle, 0)
			* CFrame.Angles((breath * 0.022 - 0.03) * asleep, 0, breath * 0.012 * asleep)
	end
	local mouth = face.Model:FindFirstChild("MouthAsleep")
	if mouth and mouth:IsA("BasePart") and face.IsAsleep then
		local open = 1 + breath * 0.35
		face.MouthSize = face.MouthSize or mouth.Size
		local size = face.MouthSize :: Vector3
		mouth.Size = Vector3.new(size.X * (0.75 + open * 0.25), size.Y * open, size.Z)
	end
end

local function updateFace(face: Face, deltaTime: number)
	local now = os.clock()
	local personality = face.Personality
	local isAsleep = isSleepy(face)
	if isAsleep ~= face.IsAsleep then
		face.IsAsleep = isAsleep
		face.IsBlinking = false
		face.SnoresAt = now + 0.6
		drawFace(face)
		if not isAsleep then
			say(face, if face.IsDisplay then personality.Lines.Greet else personality.Lines.Wake)
			if not face.IsDisplay then
				VehicleWobbleClientService:Kick(6)
			end
		end
	end
	lightLamps(
		face,
		if isAsleep then 0 elseif now % (LAMP_SECONDS * 2) < LAMP_SECONDS then -1 else 1
	)
	if isAsleep then
		if now >= face.SnoresAt then
			face.SnoresAt = now + personality.SnoreSeconds
			snore(face)
		end
	else
		local isBlinking = now % personality.BlinkSeconds < BLINK_SECONDS
		if isBlinking ~= face.IsBlinking then
			face.IsBlinking = isBlinking
			drawFace(face)
		end
		local chatter = personality.Lines.Chatter
		if chatter and not face.IsDisplay and now >= face.SpeaksAt + SHORTEST_CHATTER then
			say(face, chatter)
			face.SpeaksAt += random:NextNumber(0, LONGEST_CHATTER - SHORTEST_CHATTER)
		end
	end
	-- On the road the body leans and bounces with the drive instead.
	if face.IsDisplay or isAsleep then
		poseBody(face, deltaTime)
	end
end

local function getFace(model: Model, isDisplay: boolean): Face?
	local known = faces[model]
	if known then
		return known
	end
	local chassis = model:FindFirstChild("Chassis")
	if not chassis or not chassis:IsA("BasePart") then
		return nil
	end
	local face: Face = {
		Model = model,
		Chassis = chassis,
		Personality = VehiclePersonality.get(model:GetAttribute("VehicleId")),
		IsDisplay = isDisplay,
		IsAsleep = true,
		IsBlinking = false,
		LitSide = 0,
		SleepShare = 1,
		AwakeUntil = 0,
		-- Out of step, or a row of them would snore as a choir.
		SnoresAt = os.clock() + random:NextNumber(0.5, 3),
		SpeaksAt = 0,
	}
	faces[model] = face
	drawFace(face)
	return face
end

local function getDriven(): Face?
	local model = workspace:FindFirstChild("Truck")
	return if model and model:IsA("Model") then getFace(model, false) else nil
end

local function update(_time: number, deltaTime: number)
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local eye = camera.CFrame.Position
	local driven = getDriven()
	if driven then
		updateFace(driven, deltaTime)
	end
	-- One that plays in a scene after a match.
	local parade = workspace:FindFirstChild("Parade")
	local actor = parade and parade:FindFirstChild("Truck")
	local acting = if actor and actor:IsA("Model") then getFace(actor, false) else nil
	if acting then
		updateFace(acting, deltaTime)
	end
	for _, model in CollectionService:GetTagged(DISPLAY_TAG) do
		local face = if model:IsA("Model") then getFace(model, true) else nil
		if face and (face.Chassis.Position - eye).Magnitude < FARTHEST then
			updateFace(face, deltaTime)
		end
	end
	for model in faces do
		if not model:IsDescendantOf(workspace) then
			faces[model] = nil
		end
	end
end

local function comment(kind: "Knockout" | "Hurt")
	local face = getDriven()
	if face and not face.IsAsleep and random:NextNumber() < face.Personality.TalkShare then
		say(face, face.Personality.Lines[kind] :: { string })
	end
end

function Module:Init()
	RunService.Stepped:Connect(update)
	ReplicatedStorage.Remotes.RunnerKnockout.OnClientEvent:Connect(function()
		comment("Knockout")
	end)
	ReplicatedStorage.Remotes.Effect.OnClientEvent:Connect(function(effect: string)
		if effect == "ArmorHit" then
			comment("Hurt")
		end
	end)
end

return Module
