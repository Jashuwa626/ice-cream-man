--!strict

export type Song = {
	Id: string,
	Name: string,
	SoundId: string,
	Volume: number,
}

-- tools/music/truck_songs.py makes all of them.
const SONGS: { Song } = {
	{ Id = "Classic", Name = "Classic", SoundId = "rbxassetid://78429291909503", Volume = 0.5 },
	{ Id = "Trap", Name = "Trap", SoundId = "rbxassetid://107043349710004", Volume = 0.45 },
	{ Id = "Techno", Name = "Techno", SoundId = "rbxassetid://113851714476113", Volume = 0.45 },
}

local Module = {}

Module.Songs = SONGS

--[[
	Returns a song, or the classic one for anything that is not a song.
]]
function Module.find(id: unknown): Song
	for _, song in SONGS do
		if song.Id == id then
			return song
		end
	end
	return SONGS[1]
end

--[[
	Returns the song after another one, and the first one after the last.
]]
function Module.getNext(id: unknown): Song
	local index = table.find(SONGS, Module.find(id)) or 1
	return SONGS[index % #SONGS + 1]
end

return Module
