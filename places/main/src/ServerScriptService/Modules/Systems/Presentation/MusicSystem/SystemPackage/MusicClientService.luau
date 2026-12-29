--!strict

const SoundService = game:GetService("SoundService")
const TweenService = game:GetService("TweenService")

export type Track = {
	Id: string,
	Volume: number,
	FadeSeconds: number?, -- how long it takes to come in
	BeatsPerMinute: number?, -- of one that somebody dances to
}

-- The first song creeps in, so nobody joins to a wall of sound.
const FIRST_FADE_SECONDS = 7
const FADE_SECONDS = 2.5
-- Two songs with beats of their own share as little time as they can.
const LEAVE_SECONDS = 1.4
-- A breath between songs keeps short ones from wearing out their welcome.
const REST_SECONDS = 5

local Module = {}

local isMuted = false
local loudness = 1
local chosenVolume = 1
local playlist: { Track }? = nil
local version = 0
local current: { Sound: Sound, Track: Track }? = nil
local hasPlayed = false
-- The last two, so town opens with neither the song it played before the round
-- nor the one from the round.
local lastIds: { string } = {}
local random = Random.new()

local function getVolume(volume: number): number
	return if isMuted then 0 else volume * loudness * chosenVolume
end

local function fade(sound: Sound, volume: number, seconds: number)
	TweenService:Create(
		sound,
		TweenInfo.new(seconds, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut),
		{ Volume = volume }
	):Play()
end

local function stopCurrent()
	local last = current
	current = nil
	if last then
		fade(last.Sound, 0, LEAVE_SECONDS)
		task.delay(LEAVE_SECONDS, function()
			last.Sound:Destroy()
		end)
	end
end

-- Every song gets a turn before any comes back, and fresh ones go first.
local function shuffle(tracks: { Track }): { Track }
	local order = table.clone(tracks)
	random:Shuffle(order)
	for _ = 1, #lastIds do
		if table.find(lastIds, order[1].Id) then
			table.insert(order, table.remove(order, 1) :: Track)
		end
	end
	return order
end

local function playAsync(tracks: { Track }, playVersion: number)
	local order = shuffle(tracks)
	local index = 1
	while playVersion == version do
		local track = order[index]
		lastIds = { track.Id, lastIds[1] }
		local sound = Instance.new("Sound")
		sound.Name = "Music"
		sound.SoundId = track.Id
		sound.Volume = 0
		-- The only song of a list has no other to wait for.
		sound.Looped = #tracks == 1
		sound.Parent = SoundService
		current = { Sound = sound, Track = track }
		sound:Play()
		local fadeSeconds = track.FadeSeconds
			or (if hasPlayed then FADE_SECONDS else FIRST_FADE_SECONDS)
		fade(sound, getVolume(track.Volume), fadeSeconds)
		hasPlayed = true
		-- A song that fails to load never ends, so its length is not trusted.
		local startedAt = os.clock()
		repeat
			task.wait(0.5)
		until playVersion ~= version
			or (os.clock() - startedAt > 3 and not sound.IsPlaying)
			or (os.clock() - startedAt > 15 and not sound.IsLoaded)
		if playVersion ~= version then
			return
		end
		current = nil
		sound:Destroy()
		index += 1
		if index > #order then
			index = 1
			order = shuffle(tracks)
		end
		task.wait(REST_SECONDS)
	end
end

--[[
	Loads songs ahead of time, for ones that have to start on cue.
]]
function Module:Preload(tracks: { Track })
	for _, track in tracks do
		local sound = Instance.new("Sound")
		sound.Name = "PreloadedMusic"
		sound.SoundId = track.Id
		sound.Parent = SoundService
	end
end

local function start(tracks: { Track })
	if tracks == playlist then
		return
	end
	playlist = tracks
	version += 1
	stopCurrent()
	task.spawn(playAsync, tracks, version)
end

--[[
	Fades over to a list of songs and keeps going through it in a random order,
	a new one each time.
]]
function Module:PlayShuffled(tracks: { Track })
	start(tracks)
end

--[[
	Fades the music out until something plays again.
]]
function Module:Stop()
	if playlist then
		playlist = nil
		version += 1
		stopCurrent()
	end
end

local function refresh(seconds: number)
	if current then
		fade(current.Sound, getVolume(current.Track.Volume), seconds)
	end
end

--[[
	Returns how many beats into its song the music is, or nil while none plays that
	says how fast it goes.
]]
function Module:GetBeat(): number?
	local tempo = current and current.Track.BeatsPerMinute
	if not current or not tempo or not current.Sound.IsPlaying then
		return nil
	end
	return current.Sound.TimePosition * tempo / 60
end

--[[
	Turns the music down to a share of its volume, to make room for other sounds.
]]
function Module:SetLoudness(share: number)
	if share ~= loudness then
		loudness = share
		refresh(0.6)
	end
end

function Module:SetMuted(newIsMuted: boolean)
	isMuted = newIsMuted
	refresh(0.3)
end

--[[
	Sets the share of full volume the player wants, from 0 to 1.
]]
function Module:SetVolume(share: number)
	chosenVolume = share
	refresh(0.3)
end

return Module
