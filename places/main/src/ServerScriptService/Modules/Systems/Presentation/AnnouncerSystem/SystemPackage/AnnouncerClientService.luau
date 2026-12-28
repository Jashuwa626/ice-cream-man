--!strict

const SoundService = game:GetService("SoundService")

const VOICE_ID = "4" -- United States, female
const VOICE_PITCH = 1
const VOICE_VOLUME = 1.1
-- Roblox allows few voice requests a minute, so a failed line waits before it
-- tries again.
const RETRY_SECONDS = 15
const LONGEST_TRIES = 6

-- A single bubble, slowed down and muffled until it is a soft "boop".
const BOOP = "rbxassetid://9112751536"
const BOOP_SPEED = 0.62
const BOOP_VOLUME = 0.6
const MUFFLE = -18 -- decibels taken off the bright end
const GO_PITCHES = { 1, 1.26, 1.5 }

local Module = {}

local lines: { [string]: AudioTextToSpeech? } = {}
local output: AudioDeviceOutput? = nil
local boop: Sound
local isSpeaking = true
local queue: { string } = {}
local isLoading = false

local function loadLineAsync(text: string)
	assert(output, "Prepare lines after Init")
	local speech = Instance.new("AudioTextToSpeech")
	speech.Text = text
	speech.VoiceId = VOICE_ID
	speech.Pitch = VOICE_PITCH
	speech.Volume = VOICE_VOLUME
	speech.Parent = SoundService
	local wire = Instance.new("Wire")
	wire.SourceInstance = speech
	wire.TargetInstance = output
	wire.Parent = speech

	for _ = 1, LONGEST_TRIES do
		-- Loading can throw or fail when the voice service is busy.
		local hasRun, status = pcall(function()
			return speech:LoadAsync()
		end)
		if hasRun and status == Enum.AssetFetchStatus.Success then
			lines[text] = speech
			return
		end
		task.wait(RETRY_SECONDS)
	end
	speech:Destroy()
end

local function playBoop(pitch: number, volume: number)
	local sound = boop:Clone()
	sound.PlaybackSpeed = BOOP_SPEED * pitch
	sound.Volume = BOOP_VOLUME * volume
	sound.Parent = SoundService
	sound.Ended:Once(function()
		sound:Destroy()
	end)
	sound:Play()
end

-- One at a time, so the few requests Roblox allows go to the first lines.
local function loadQueue()
	if isLoading then
		return
	end
	isLoading = true
	task.defer(function()
		while #queue > 0 do
			loadLineAsync(table.remove(queue, 1) :: string)
		end
		isLoading = false
	end)
end

--[[
	Loads spoken lines ahead of time, most urgent first.
]]
function Module:Prepare(texts: { string })
	table.move(texts, 1, #texts, #queue + 1, queue)
	loadQueue()
end

--[[
	Loads a line before every other one still waiting.
]]
function Module:PrepareFirst(text: string)
	table.insert(queue, 1, text)
	loadQueue()
end

--[[
	Speaks a prepared line. A line that never loaded stays silent, so pair it
	with a beep or a word on screen.
]]
function Module:Say(text: string)
	local speech = lines[text]
	if speech and isSpeaking then
		speech.TimePosition = 0
		speech:Play()
	end
end

--[[
	Speaks a prepared line as soon as it has loaded, or not at all once this many
	seconds have passed.
]]
function Module:SayWhenLoadedAsync(text: string, latestSeconds: number)
	local latest = os.clock() + latestSeconds
	while not lines[text] and os.clock() < latest do
		task.wait(0.1)
	end
	Module:Say(text)
end

--[[
	Turns the voice on or off. The boops stay.
]]
function Module:SetSpeaking(newIsSpeaking: boolean)
	isSpeaking = newIsSpeaking
end

function Module:Beep()
	playBoop(1, 1)
end

--[[
	Plays three rising boops that mean go.
]]
function Module:BeepGo()
	for index, pitch in GO_PITCHES do
		task.delay((index - 1) * 0.13, playBoop, pitch, 1)
	end
end

function Module:Init()
	local device = Instance.new("AudioDeviceOutput")
	device.Parent = SoundService
	output = device

	boop = Instance.new("Sound")
	boop.Name = "Boop"
	boop.SoundId = BOOP
	local muffler = Instance.new("EqualizerSoundEffect")
	muffler.HighGain = MUFFLE
	muffler.MidGain = MUFFLE / 4
	muffler.LowGain = 3
	muffler.Parent = boop
	boop.Parent = SoundService
end

return Module
