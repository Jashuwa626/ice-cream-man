--!strict

--[[
	Turns a line of text into the beeps that say it: when each one comes, and how high
	it is. The same line always sounds the same.
]]

export type Beat = {
	Time: number, -- seconds into the line
	Pitch: number, -- times the voice's own
	Volume: number, -- times the voice's own
}

const LETTERS_PER_BEAT = 2
const COMMA_SECONDS = 0.14
const STOP_SECONDS = 0.26
const PITCHES_OF_A_LETTER = 5
const SHOUT_PITCH = 1.14
const SHOUT_VOLUME = 1.25
const QUIET_VOLUME = 0.8 -- what isn't shouted
const QUESTION_LETTERS = 8 -- how much of its end a question goes up over
const QUESTION_RISE = 0.3

const PAUSES: { [string]: number? } = {
	[","] = COMMA_SECONDS,
	[";"] = COMMA_SECONDS,
	[":"] = COMMA_SECONDS,
	["."] = STOP_SECONDS,
	["!"] = STOP_SECONDS,
	["?"] = STOP_SECONDS,
}

local Module = {}

-- How far through a rising question a letter is, from 0 to 1.
local function getRise(text: string, place: number): number
	const mark = string.find(text, "[%.!%?]", place)
	if not mark or string.sub(text, mark, mark) ~= "?" then
		return 0
	end
	return math.clamp(1 - (mark - place) / QUESTION_LETTERS, 0, 1)
end

local function isShouted(text: string, place: number): boolean
	local from, to = place, place
	while string.find(string.sub(text, from - 1, from - 1), "%a") do
		from -= 1
	end
	while string.find(string.sub(text, to + 1, to + 1), "%a") do
		to += 1
	end
	const word = string.sub(text, from, to)
	return #word > 1 and word == string.upper(word)
end

--[[
	The beeps of a line, for a voice that says so many letters in a second and moves
	up and down by a share of its pitch.
]]
function Module.getBeats(text: string, lettersPerSecond: number, range: number): { Beat }
	const beats: { Beat } = {}
	local time = 0
	local letters = 0
	for place = 1, #text do
		const letter = string.sub(text, place, place)
		const pause = PAUSES[letter]
		if pause then
			-- Dots in a row are one long stop, and not a stop each.
			const isLast = not PAUSES[string.sub(text, place + 1, place + 1)]
			time += if isLast then pause else pause / 3
			letters = 0
		elseif string.find(letter, "%w") then
			if letters % LETTERS_PER_BEAT == 0 then
				const step = string.byte(string.lower(letter)) % PITCHES_OF_A_LETTER
				const share = step / (PITCHES_OF_A_LETTER - 1) * 2 - 1
				const isLoud = isShouted(text, place)
				table.insert(beats, {
					Time = time,
					Pitch = (1 + share * range)
						* (1 + getRise(text, place) * QUESTION_RISE)
						* (if isLoud then SHOUT_PITCH else 1),
					Volume = if isLoud then SHOUT_VOLUME else QUIET_VOLUME,
				})
			end
			letters += 1
			time += 1 / lettersPerSecond
		else
			letters = 0
			time += 1 / lettersPerSecond
		end
	end
	return beats
end

--[[
	How long a line takes to say.
]]
function Module.getSeconds(text: string, lettersPerSecond: number): number
	const beats = Module.getBeats(text, lettersPerSecond, 0)
	const last = beats[#beats]
	return if last then last.Time + LETTERS_PER_BEAT / lettersPerSecond else 0
end

return Module
