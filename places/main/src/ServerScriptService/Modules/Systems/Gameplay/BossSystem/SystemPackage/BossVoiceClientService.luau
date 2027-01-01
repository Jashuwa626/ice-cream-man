--!strict

const BossTypes = require("./BossTypes")
const TalkBeeps = require("@game/ServerScriptService/Modules/Utilities/TalkBeeps")

export type Moment = "Laugh" | "Defeat" | "Win"

const LOUDEST = 1.6
const LOUDEST_RECORDING = 1
const HEARD_FULLY = 260 -- studs
const HEARD_UNTIL = 950

local Module = {}

local voice: BossTypes.Voice? = nil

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
	local camera = workspace.CurrentCamera
	if not voice or not camera then
		return
	end
	local gap = (camera.CFrame.Position - from).Magnitude
	local share = 1 - math.clamp((gap - HEARD_FULLY) / (HEARD_UNTIL - HEARD_FULLY), 0, 1)
	const recording = voice.Recording
	const region = recording and recording.Lines[text]
	if
		recording
		and region
		and TalkBeeps.play({ Id = recording.Id, Region = region }, LOUDEST_RECORDING * share)
	then
		return
	end
	TalkBeeps.say(voice.Speaker, text, { Volume = LOUDEST * share })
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
