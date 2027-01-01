--!strict

export type Settings = {
	Music: number, -- 0 to 10
	Sounds: number, -- 0 to 10
	IsMusicMuted: boolean,
	HasMatchMusic: boolean, -- songs during a match, on top of the truck's tune
	HasVoice: boolean,
	HasCalmCamera: boolean,
	HasBuzz: boolean, -- a phone that buzzes with each ability
	TruckSong: string, -- what the free truck plays, empty for its usual song
	Hotbar: string, -- item names in the order of their slots
}

const LOUDEST = 10
const LONGEST_HOTBAR = 80
const LONGEST_SONG = 20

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
		HasMatchMusic = data.HasMatchMusic == true,
		HasVoice = data.HasVoice ~= false,
		HasCalmCamera = data.HasCalmCamera == true,
		HasBuzz = data.HasBuzz ~= false,
		TruckSong = if typeof(data.TruckSong) == "string"
				and #data.TruckSong <= LONGEST_SONG
			then data.TruckSong
			else "",
		Hotbar = if typeof(data.Hotbar) == "string" and #data.Hotbar <= LONGEST_HOTBAR
			then data.Hotbar
			else "",
	}
end

return Module
