--!strict

const SoundService = game:GetService("SoundService")

const BossTypes = require("./BossTypes")

export type Moment = "Laugh" | "Defeat" | "Win"

-- Roblox allows about six voice requests a minute for each player, and the announcer
-- needs some of them too.
const REQUEST_GAP = 9
const RETRY_SECONDS = 15
const MOST_TRIES = 4

const LOUDEST = 2.2
const HEARD_FULLY = 260 -- studs
const HEARD_UNTIL = 950

-- What a voice goes through on its way out.
type Throat = {
	Holder: Folder,
	Equalizer: AudioEqualizer,
	Fader: AudioFader,
}

local Module = {}

local voice: BossTypes.Voice? = nil
local throat: Throat? = nil
local lines: { [string]: AudioTextToSpeech? } = {}
local speaking: AudioTextToSpeech? = nil
local loudness = 1

local function connect(source: Instance, target: Instance, holder: Instance)
	local wire = Instance.new("Wire")
	wire.SourceInstance = source
	wire.TargetInstance = target
	wire.Parent = holder
end

local function buildThroat(speaker: BossTypes.Speaker): Throat
	local holder = Instance.new("Folder")
	holder.Name = "BossVoice"
	local equalizer = Instance.new("AudioEqualizer")
	equalizer.LowGain = speaker.Bass
	equalizer.HighGain = -speaker.Bass / 3
	equalizer.Parent = holder
	local reverb = Instance.new("AudioReverb")
	reverb.DecayTime = speaker.Room
	reverb.WetLevel = -9
	reverb.Parent = holder
	local fader = Instance.new("AudioFader")
	fader.Parent = holder
	local output = Instance.new("AudioDeviceOutput")
	output.Parent = holder
	connect(equalizer, reverb, holder)
	connect(reverb, fader, holder)
	connect(fader, output, holder)
	holder.Parent = SoundService
	return { Holder = holder, Equalizer = equalizer, Fader = fader }
end

-- The lines nobody misses come first, in case the fight starts before all are ready.
local function getTexts(newVoice: BossTypes.Voice): { string }
	local texts = { newVoice.Opening, newVoice.Laugh, newVoice.Defeat, newVoice.Yell }
	table.move(newVoice.Hurts, 1, #newVoice.Hurts, #texts + 1, texts)
	for _, attackLines in newVoice.Attacks :: { [string]: { string } } do
		table.move(attackLines, 1, #attackLines, #texts + 1, texts)
	end
	table.insert(texts, newVoice.Win)
	table.move(newVoice.Downs, 1, #newVoice.Downs, #texts + 1, texts)
	table.move(newVoice.Taunts, 1, #newVoice.Taunts, #texts + 1, texts)
	return texts
end

local function loadLineAsync(text: string, speaker: BossTypes.Speaker, into: Throat)
	local speech = Instance.new("AudioTextToSpeech")
	speech.Text = text
	speech.VoiceId = speaker.VoiceId
	speech.Pitch = speaker.Pitch
	speech.Parent = into.Holder
	connect(speech, into.Equalizer, speech)
	for _ = 1, MOST_TRIES do
		-- Loading can throw or fail when the voice service is busy.
		local hasRun, status = pcall(function()
			return speech:LoadAsync()
		end)
		if throat ~= into then
			return
		end
		if hasRun and status == Enum.AssetFetchStatus.Success then
			lines[text] = speech
			return
		end
		task.wait(RETRY_SECONDS)
	end
	speech:Destroy()
end

--[[
	Loads what a boss says, most important lines first. The last boss is forgotten.
]]
function Module:Prepare(newVoice: BossTypes.Voice)
	if voice == newVoice then
		return
	end
	if throat then
		throat.Holder:Destroy()
	end
	local newThroat = buildThroat(newVoice.Speaker)
	voice = newVoice
	throat = newThroat
	lines = {}
	speaking = nil
	task.spawn(function()
		for _, text in getTexts(newVoice) do
			loadLineAsync(text, newVoice.Speaker, newThroat)
			task.wait(REQUEST_GAP)
			if throat ~= newThroat then
				return
			end
		end
	end)
end

--[[
	Says one of the boss's lines from a place, over whatever it was saying. A line that
	has not loaded stays silent, so pair it with a speech bubble.
]]
function Module:Say(text: string, from: Vector3)
	if speaking then
		speaking:Pause()
		speaking = nil
	end
	local speech = lines[text]
	local camera = workspace.CurrentCamera
	if not speech or not throat or not camera then
		return
	end
	local gap = (camera.CFrame.Position - from).Magnitude
	local share = 1 - math.clamp((gap - HEARD_FULLY) / (HEARD_UNTIL - HEARD_FULLY), 0, 1)
	throat.Fader.Volume = LOUDEST * loudness * share
	speech.TimePosition = 0
	speech:Play()
	speaking = speech
end

--[[
	Says what this boss always says at a moment.
]]
function Module:SayMoment(moment: Moment, from: Vector3)
	if not voice then
		return
	end
	Module:Say(voice[moment], from)
end

--[[
	Sets how loud bosses are, from 0 to 1.
]]
function Module:SetLoudness(newLoudness: number)
	loudness = newLoudness
end

return Module
