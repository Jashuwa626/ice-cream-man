--!strict

--[[
	How characters talk: with an actor's recorded line, or in beeps where nobody has recorded
	one. Every beep is from Roblox's licensed Pro Sound Effects library.
]]

const ContentProvider = game:GetService("ContentProvider")
const RunService = game:GetService("RunService")
const SoundService = game:GetService("SoundService")

const TalkRules = require("./TalkRules")

export type Tone =
	"Blip"
	| "Bloop"
	| "Boink"
	| "Buzz"
	| "Chatter"
	| "Chime"
	| "Growl"
	| "Horn"
	| "Knock"
	| "Reed"
	| "Sax"
	| "Whistle"

export type Voice = {
	Tone: Tone,
	Pitch: number, -- how high it talks, in hertz
	Range: number, -- how far it moves up and down, as a share of its pitch
	Speed: number, -- letters a second
	Volume: number?,
}

-- One recorded line: a slice of a file that holds many of them.
export type Clip = {
	Id: string,
	Region: NumberRange, -- in seconds
}

export type Options = {
	Volume: number?, -- a share of the usual one
	Seconds: number?, -- talks faster where it would take longer than this
}

type ToneEntry = {
	Id: string,
	Region: NumberRange, -- the part with the sound in it, in seconds
	Pitch: number, -- of the sound as it is, in hertz
	Volume: number, -- makes all tones about as loud as each other
}

const TONES: { [Tone]: ToneEntry } = {
	Blip = {
		Id = "rbxassetid://9113880475",
		Region = NumberRange.new(0, 0.12),
		Pitch = 1643,
		Volume = 0.6,
	},
	Bloop = {
		Id = "rbxassetid://9112751731",
		Region = NumberRange.new(0, 0.07),
		Pitch = 422,
		Volume = 0.65,
	},
	Boink = {
		Id = "rbxassetid://9113854528",
		Region = NumberRange.new(0, 0.11),
		Pitch = 187,
		Volume = 0.9,
	},
	Buzz = {
		Id = "rbxassetid://9119715399",
		Region = NumberRange.new(0, 0.28),
		Pitch = 2254,
		Volume = 0.22,
	},
	Chatter = {
		Id = "rbxassetid://9118549378",
		Region = NumberRange.new(0.18, 0.38),
		Pitch = 1878,
		Volume = 0.75,
	},
	Chime = {
		Id = "rbxassetid://9117042092",
		Region = NumberRange.new(0.2, 0.4),
		Pitch = 1643,
		Volume = 0.6,
	},
	Growl = {
		Id = "rbxassetid://9118480950",
		Region = NumberRange.new(0.14, 0.38),
		Pitch = 328,
		Volume = 0.6,
	},
	Horn = {
		Id = "rbxassetid://9113438365",
		Region = NumberRange.new(0, 0.13),
		Pitch = 1174,
		Volume = 0.9,
	},
	Knock = {
		Id = "rbxassetid://9120917794",
		Region = NumberRange.new(0, 0.07),
		Pitch = 751,
		Volume = 0.6,
	},
	Reed = {
		Id = "rbxassetid://9113040066",
		Region = NumberRange.new(0.15, 0.34),
		Pitch = 375,
		Volume = 0.22,
	},
	Sax = {
		Id = "rbxassetid://9113344575",
		Region = NumberRange.new(0.26, 0.42),
		Pitch = 422,
		Volume = 0.32,
	},
	Whistle = {
		Id = "rbxassetid://9125738392",
		Region = NumberRange.new(0.18, 0.4),
		Pitch = 3616,
		Volume = 0.35,
	},
}

local Module = {}

local sounds: { [Tone]: Sound } = {}
local recordings: { [string]: Sound? } = {} -- by asset id
-- Goes up with every line, so the last one knows that it is over.
local turn = 0
local endsAt = 0
local speaking: Sound? = nil
local loudness = 1

local function getSound(tone: Tone): Sound
	const known = sounds[tone]
	if known then
		return known
	end
	const entry = TONES[tone]
	const sound = Instance.new("Sound")
	sound.Name = `Talk {tone}`
	sound.SoundId = entry.Id
	sound.PlaybackRegionsEnabled = true
	sound.PlaybackRegion = entry.Region
	sound.Parent = SoundService
	sounds[tone] = sound
	return sound
end

local function getRecording(id: string): Sound
	const known = recordings[id]
	if known then
		return known
	end
	const sound = Instance.new("Sound")
	sound.Name = "Talk Recording"
	sound.SoundId = id
	sound.PlaybackRegionsEnabled = true
	sound.Parent = SoundService
	recordings[id] = sound
	return sound
end

local function sayAsync(voice: Voice, text: string, volume: number, hurry: number, mine: number)
	const entry = TONES[voice.Tone]
	const sound = getSound(voice.Tone)
	const startedAt = os.clock()
	for _, beat in TalkRules.getBeats(text, voice.Speed, voice.Range) do
		const wait = beat.Time * hurry - (os.clock() - startedAt)
		if wait > 0 then
			task.wait(wait)
		end
		if turn ~= mine then
			return
		end
		sound.PlaybackSpeed = voice.Pitch / entry.Pitch * beat.Pitch
		sound.Volume = entry.Volume * (voice.Volume or 1) * beat.Volume * volume
		sound:Play()
		speaking = sound
	end
end

--[[
	Loads what some voices sound like, and a file of recorded lines if there is one, so that
	their first word is on time.
]]
function Module.prepare(voices: { [any]: Voice }, recordingId: string?)
	if not RunService:IsRunning() then
		return
	end
	const wanted: { Instance } = {}
	for _, voice in voices do
		table.insert(wanted, getSound(voice.Tone))
	end
	if recordingId then
		table.insert(wanted, getRecording(recordingId))
	end
	task.spawn(function()
		ContentProvider:PreloadAsync(wanted)
	end)
end

--[[
	Sets how loud everybody is, from 0 to 1.
]]
function Module.setLoudness(newLoudness: number)
	loudness = newLoudness
end

function Module.stop()
	turn += 1
	endsAt = 0
	if speaking then
		speaking:Stop()
		speaking = nil
	end
end

--[[
	Says a line over whatever was being said.
]]
function Module.say(voice: Voice, text: string, options: Options?)
	Module.stop()
	const volume = (options and options.Volume or 1) * loudness
	const seconds = TalkRules.getSeconds(text, voice.Speed)
	if volume <= 0 or seconds <= 0 then
		return
	end
	const hurry = math.min((options and options.Seconds or seconds) / seconds, 1)
	endsAt = os.clock() + seconds * hurry
	task.spawn(sayAsync, voice, text, volume, hurry, turn)
end

--[[
	Plays a recorded line over whatever was being said. Returns false, and leaves the line
	to the beeps, when the file has not loaded.
]]
function Module.play(clip: Clip, volume: number): boolean
	const sound = getRecording(clip.Id)
	if not sound.IsLoaded then
		return false
	end
	Module.stop()
	if volume * loudness <= 0 then
		return true
	end
	sound.PlaybackRegion = clip.Region
	sound.Volume = volume * loudness
	sound:Play()
	speaking = sound
	endsAt = os.clock() + clip.Region.Max - clip.Region.Min
	return true
end

function Module.isTalking(): boolean
	return os.clock() < endsAt
end

return Module
