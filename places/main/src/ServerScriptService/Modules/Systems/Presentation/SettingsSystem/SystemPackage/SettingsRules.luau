--!strict

export type Settings = {
	Music: number, -- 0 to 10
	Sounds: number, -- 0 to 10
	IsMusicMuted: boolean,
	HasVoice: boolean,
	HasCalmCamera: boolean,
}

const LOUDEST = 10

local Module = {}

Module.Loudest = LOUDEST

local function readVolume(value: unknown): number
	-- value ~= value catches NaN, which passes every range check.
	if typeof(value) ~= "number" or value ~= value then
		return LOUDEST
	end
	return math.clamp(math.round(value), 0, LOUDEST)
end

--[[
	Turns saved or sent data into settings, with the default for anything that is
	missing or makes no sense.
]]
function Module.read(value: unknown): Settings
	local data = (if typeof(value) == "table" then value else {}) :: { [string]: unknown }
	return {
		Music = readVolume(data.Music),
		Sounds = readVolume(data.Sounds),
		IsMusicMuted = data.IsMusicMuted == true,
		HasVoice = data.HasVoice ~= false,
		HasCalmCamera = data.HasCalmCamera == true,
	}
end

return Module
