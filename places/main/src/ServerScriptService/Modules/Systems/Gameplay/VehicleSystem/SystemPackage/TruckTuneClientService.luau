--!strict

const ReplicatedStorage = game:GetService("ReplicatedStorage")
const RunService = game:GetService("RunService")
const SoundService = game:GetService("SoundService")

const DopplerRules = require("./DopplerRules")
const TruckSongCatalog = require("./TruckSongCatalog")
const VehicleCatalog = require("./VehicleCatalog")
const VehicleClientService = require("./VehicleClientService")

const NOTE_SECONDS = 0.21
-- Two rounds of "nee-naw", then a rest, so it never drones on.
const FIRE_SIREN: { number | false } = {
	5,
	5,
	5,
	0,
	0,
	0,
	5,
	5,
	5,
	0,
	0,
	0,
	false,
	false,
	false,
	false,
	false,
	false,
	false,
	false,
	false,
	false,
	false,
	false,
	false,
	false,
	false,
	false,
} -- stylua: ignore
-- Two rising whoops, then the same rest.
const POLICE_SIREN: { number | false } = {
	0,
	3,
	6,
	9,
	12,
	false,
	0,
	3,
	6,
	9,
	12,
	false,
	false,
	false,
	false,
	false,
	false,
	false,
	false,
	false,
	false,
	false,
	false,
	false,
	false,
	false,
	false,
	false,
} -- stylua: ignore
const SIREN_VOLUME = 0.22
-- The road is 540 studs long, and runners should hear the truck from most of it.
const ROLL_OFF = NumberRange.new(70, 700)
const PITCH_RESPONSE = 0.15 -- of the way there each frame
const PREVIEW_SECONDS = 8
const FADE_SPEED = 0.8 -- of its full volume a second

--[[
	What everyone hears coming: the song or the siren of the truck.
]]
local Module = {}

local song: Sound? = nil
local preview: Sound? = nil

local function getTruck(): (Model?, BasePart?)
	local model = workspace:FindFirstChild("Truck")
	local chassis = model and model:FindFirstChild("Chassis")
	if model and model:IsA("Model") and chassis and chassis:IsA("BasePart") then
		return model, chassis
	end
	return nil, nil
end

-- The driver rides along with the tune, so only the others hear it bend.
local function getPitch(chassis: BasePart): number
	if VehicleClientService:IsDriving() then
		return 1
	end
	local camera = workspace.CurrentCamera
	local subject = camera.CameraSubject
	local body = if subject and subject:IsA("Humanoid") then subject.RootPart else nil
	return DopplerRules.getPitch(
		DopplerRules.getClosingSpeed(
			chassis.Position,
			chassis.AssemblyLinearVelocity,
			if body then body.Position else camera.CFrame.Position,
			if body then body.AssemblyLinearVelocity else Vector3.zero
		)
	)
end

-- The boss has music of its own.
local function isOff(model: Model, chassis: BasePart): boolean
	return chassis.Anchored
		or model:GetAttribute("IsQuiet") == true
		or ReplicatedStorage.RoundState:GetAttribute("BossStage") ~= nil
end

local function getSiren(model: Model): ("Fire" | "Police")?
	local vehicle = VehicleCatalog.find(model:GetAttribute("VehicleId"))
	return if vehicle then vehicle.Siren else nil
end

local function createSong(model: Model, chassis: BasePart): Sound
	local entry = TruckSongCatalog.find(model:GetAttribute("SongId"))
	local sound = Instance.new("Sound")
	sound.Name = "Song"
	sound.SoundId = entry.SoundId
	sound.Volume = 0
	sound.Looped = true
	sound.RollOffMode = Enum.RollOffMode.InverseTapered
	sound.RollOffMinDistance = ROLL_OFF.Min
	sound.RollOffMaxDistance = ROLL_OFF.Max
	sound.Parent = chassis
	return sound
end

local function updateSong(deltaTime: number)
	local model, chassis = getTruck()
	local entry = TruckSongCatalog.find(model and model:GetAttribute("SongId"))
	if song and (song.Parent ~= chassis or song.SoundId ~= entry.SoundId) then
		song:Destroy()
		song = nil
	end
	if not model or not chassis or getSiren(model) then
		return
	end
	local sound = song or createSong(model, chassis)
	song = sound
	local shouldPlay = not isOff(model, chassis)
	local step = entry.Volume * FADE_SPEED * deltaTime * (if shouldPlay then 1 else -1)
	sound.Volume = math.clamp(sound.Volume + step, 0, entry.Volume)
	local isHeard = shouldPlay or sound.Volume > 0
	if isHeard ~= sound.Playing then
		sound.Playing = isHeard
	end
	sound.PlaybackSpeed += (getPitch(chassis) - sound.PlaybackSpeed) * PITCH_RESPONSE
end

local function playSirenAsync()
	local noteIndex = 0
	while true do
		task.wait(NOTE_SECONDS)
		local model, chassis = getTruck()
		local siren = if model then getSiren(model) else nil
		if not model or not chassis or not siren or isOff(model, chassis) then
			noteIndex = 0
			continue
		end
		local notes = if siren == "Police" then POLICE_SIREN else FIRE_SIREN
		noteIndex = noteIndex % #notes + 1
		local semitone = notes[noteIndex]
		if typeof(semitone) ~= "number" then
			continue
		end
		local sound = Instance.new("Sound")
		sound.SoundId = "rbxasset://sounds/electronicpingshort.wav"
		sound.PlaybackSpeed = 2 ^ (semitone / 12) * getPitch(chassis)
		sound.Volume = SIREN_VOLUME
		sound.RollOffMode = Enum.RollOffMode.InverseTapered
		sound.RollOffMinDistance = ROLL_OFF.Min
		sound.RollOffMaxDistance = ROLL_OFF.Max
		sound.PlayOnRemove = true
		sound.Parent = chassis
		sound:Destroy()
	end
end

function Module:StopPreview()
	if preview then
		preview:Destroy()
		preview = nil
	end
end

--[[
	Plays the start of a song for this player only.
]]
function Module:Preview(id: string)
	Module:StopPreview()
	local entry = TruckSongCatalog.find(id)
	local sound = Instance.new("Sound")
	sound.Name = "SongPreview"
	sound.SoundId = entry.SoundId
	sound.Volume = entry.Volume
	sound.Parent = SoundService
	sound:Play()
	preview = sound
	task.delay(PREVIEW_SECONDS, function()
		if preview == sound then
			Module:StopPreview()
		end
	end)
end

function Module:Init()
	-- Held here, so a truck's song is ready when the truck is.
	for _, entry in TruckSongCatalog.Songs do
		local sound = Instance.new("Sound")
		sound.Name = "PreloadedSong"
		sound.SoundId = entry.SoundId
		sound.Parent = SoundService
	end
	RunService.Heartbeat:Connect(updateSong)
	task.spawn(playSirenAsync)
end

return Module
