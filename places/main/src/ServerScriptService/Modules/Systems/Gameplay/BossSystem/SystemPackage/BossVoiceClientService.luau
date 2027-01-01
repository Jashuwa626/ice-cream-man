--!strict

const BossTypes = require("./BossTypes")
const TalkBeeps = require("@game/ServerScriptService/Modules/Utilities/TalkBeeps")

export type Moment = "Laugh" | "Defeat" | "Win"

const LOUDEST = 1.6
const LOUDEST_RECORDING = 1
const HEARD_FULLY = 260 -- studs
const HEARD_UNTIL = 950
const SECONDS_BETWEEN_OOFS = 5

local Module = {}

local voice: BossTypes.Voice? = nil
local lastOofAt = -math.huge

-- From 0 to 1, by how far away the camera is.
local function getLoudnessShare(from: Vector3): number
	const camera = workspace.CurrentCamera
	if not camera then
		return 0
	end
	const gap = (camera.CFrame.Position - from).Magnitude
	return 1 - math.clamp((gap - HEARD_FULLY) / (HEARD_UNTIL - HEARD_FULLY), 0, 1)
end

local function playRecording(
	recording: BossTypes.Recording,
	region: NumberRange,
	share: number
): boolean
	return TalkBeeps.play({ Id = recording.Id, Region = region }, LOUDEST_RECORDING * share)
end

--[[
	Loads how a boss sounds. The last boss is forgotten.
]]
function Module:Prepare(newVoice: BossTypes.Voice)
	if voice ~= newVoice then
		voice = newVoice
		const recording = newVoice.Recording
		TalkBeeps.prepare({ newVoice.Speaker }, recording and recording.Id)
	end
end

--[[
	Says one of the boss's lines from a place, over whatever it was saying. A line without a
	recording is said in beeps, as fast as its speech bubble writes it.
]]
function Module:Say(text: string, from: Vector3)
	if not voice then
		return
	end
	const share = getLoudnessShare(from)
	const recording = voice.Recording
	const region = recording and recording.Lines[text]
	if recording and region and playRecording(recording, region, share) then
		return
	end
	TalkBeeps.say(voice.Speaker, text, { Volume = LOUDEST * share })
end

--[[
	Cries out from a hit, if an actor recorded it. Never cuts off a line, and
	waits a while before the next one, since rockets can land in a row.
]]
function Module:SayOof(from: Vector3)
	const recording = voice and voice.Recording
	const region = recording and recording.Oof
	if not recording or not region or TalkBeeps.isTalking() then
		return
	end
	if os.clock() - lastOofAt < SECONDS_BETWEEN_OOFS then
		return
	end
	if playRecording(recording, region, getLoudnessShare(from)) then
		lastOofAt = os.clock()
	end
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

return Module
