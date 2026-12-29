--!strict

const Debris = game:GetService("Debris")
const ReplicatedStorage = game:GetService("ReplicatedStorage")
const RunService = game:GetService("RunService")
const SoundService = game:GetService("SoundService")

const AmbienceCatalog = require("./AmbienceCatalog")
const HubLayout =
	require("@game/ServerScriptService/Modules/Systems/Gameplay/HubSystem/SystemPackage/HubLayout")
const PlaceRegions = require("./PlaceRegions")

type Ambience = AmbienceCatalog.Ambience
type Call = AmbienceCatalog.Call

-- Everything is in the one file that tools/sounds makes.
const PLACE_SOUNDS = "rbxassetid://132433822083885"
const HUB_REACH = 1500
const FADE_RESPONSE = 1.4
-- The boss has the stage to himself.
const BOSS_SHARE = 0.25
const CALL_DISTANCE = NumberRange.new(45, 120)
const CALL_SECONDS = 6
const AIR_SIZE = Vector3.new(130, 46, 130)
const AIR_HEIGHT = 8
const TEXTURES = {
	Sparkle = "rbxasset://textures/particles/sparkles_main.dds",
	Mist = "rbxasset://textures/particles/smoke_main.dds",
}

local Module = {}

local random = Random.new()
local shown: Ambience? = nil
local bed: Sound? = nil
local callAt = 0
local air: Part? = nil

local function newSound(name: string): Sound
	const sound = Instance.new("Sound")
	sound.Name = name
	sound.SoundId = PLACE_SOUNDS
	sound.PlaybackRegionsEnabled = true
	sound.PlaybackRegion = PlaceRegions[name]
	return sound
end

local function getAmbience(eye: Vector3): Ambience?
	if (eye - HubLayout.Center).Magnitude < HUB_REACH then
		return AmbienceCatalog.Hub
	end
	local hill = workspace:FindFirstChild("Hill")
	return AmbienceCatalog.get(hill and hill:GetAttribute("MapId"))
end

local function fadeOut(sound: Sound)
	task.spawn(function()
		while sound.Volume > 0.003 do
			sound.Volume *= math.exp(-FADE_RESPONSE * 2 * task.wait())
		end
		sound:Destroy()
	end)
end

local function addDrift(part: Part, drift: AmbienceCatalog.Drift)
	local emitter = Instance.new("ParticleEmitter")
	emitter.Texture = TEXTURES[drift.Texture]
	emitter.Color = drift.Colors
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, drift.Size * 0.5),
		NumberSequenceKeypoint.new(0.5, drift.Size),
		NumberSequenceKeypoint.new(1, drift.Size * 0.6),
	})
	-- They blink in and out, so nothing pops into view.
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.25, 1 - drift.Opacity),
		NumberSequenceKeypoint.new(0.5, 1 - drift.Opacity * 0.5),
		NumberSequenceKeypoint.new(0.75, 1 - drift.Opacity),
		NumberSequenceKeypoint.new(1, 1),
	})
	emitter.LightEmission = drift.Glow
	emitter.LightInfluence = 1 - drift.Glow
	emitter.Lifetime = NumberRange.new(6, 9)
	emitter.Speed = NumberRange.new(0.2, 1)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.VelocityInheritance = 0
	emitter.Acceleration = (drift.Wind + Vector3.yAxis * drift.Rise) / 5
	emitter.Shape = Enum.ParticleEmitterShape.Box
	emitter.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	emitter.RotSpeed = NumberRange.new(-20, 20)
	emitter.Rate = drift.Rate
	emitter.Parent = part
end

local function change(ambience: Ambience?)
	shown = ambience
	if bed then
		fadeOut(bed)
		bed = nil
	end
	if air then
		air:Destroy()
		air = nil
	end
	if not ambience then
		return
	end
	local region = PlaceRegions[ambience.Bed]
	local sound = newSound(ambience.Bed)
	sound.Looped = true
	sound.LoopRegion = region
	sound.Volume = 0
	sound.Parent = SoundService
	sound:Play()
	bed = sound
	callAt = os.clock() + random:NextNumber(ambience.Gap.Min, ambience.Gap.Max)
	if ambience.Drift then
		local part = Instance.new("Part")
		part.Name = "Air"
		part.Size = AIR_SIZE
		part.Transparency = 1
		part.Anchored = true
		part.CanCollide = false
		part.CanTouch = false
		part.CanQuery = false
		part.CastShadow = false
		addDrift(part, ambience.Drift)
		part.Parent = workspace
		air = part
	end
end

-- From somewhere around the listener, far enough to be part of the place.
local function playCall(call: Call, eye: Vector3)
	local angle = random:NextNumber(0, math.pi * 2)
	local distance = random:NextNumber(CALL_DISTANCE.Min, CALL_DISTANCE.Max)
	local height = random:NextNumber(call.Height.Min, call.Height.Max)
	local spot = Instance.new("Attachment")
	spot.WorldPosition = eye
		+ Vector3.new(math.cos(angle) * distance, height, math.sin(angle) * distance)
	spot.Parent = workspace.Terrain
	local sound = newSound(call.Name)
	sound.Volume = call.Volume
	sound.PlaybackSpeed = random:NextNumber(0.93, 1.07)
	sound.RollOffMinDistance = CALL_DISTANCE.Min
	sound.RollOffMaxDistance = CALL_DISTANCE.Max * 3
	sound.Parent = spot
	sound:Play()
	Debris:AddItem(spot, CALL_SECONDS)
end

local function update(deltaTime: number)
	local eye = workspace.CurrentCamera.CFrame.Position
	local ambience = getAmbience(eye)
	if ambience ~= shown then
		change(ambience)
	end
	if not ambience then
		return
	end
	local stage = ReplicatedStorage.RoundState:GetAttribute("BossStage")
	local hasBoss = stage ~= nil and ambience ~= AmbienceCatalog.Hub
	if bed then
		local goal = ambience.Volume * (if hasBoss then BOSS_SHARE else 1)
		bed.Volume += (goal - bed.Volume) * (1 - math.exp(-FADE_RESPONSE * deltaTime))
	end
	if air then
		air.Position = eye + Vector3.yAxis * AIR_HEIGHT
	end
	local now = os.clock()
	if now >= callAt then
		callAt = now + random:NextNumber(ambience.Gap.Min, ambience.Gap.Max)
		if not hasBoss then
			playCall(ambience.Calls[random:NextInteger(1, #ambience.Calls)], eye)
		end
	end
end

function Module:Start()
	RunService.Heartbeat:Connect(update)
end

return Module
