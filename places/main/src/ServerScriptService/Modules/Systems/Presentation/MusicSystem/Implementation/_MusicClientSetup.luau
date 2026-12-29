--!strict

const Players = game:GetService("Players")
const ReplicatedStorage = game:GetService("ReplicatedStorage")
const RunService = game:GetService("RunService")

const EndingRules = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/VictorySystem/SystemPackage/EndingRules"
)
const MusicClientService = require("../SystemPackage/MusicClientService")
const SettingsClientService = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/SettingsSystem/SystemPackage/SettingsClientService"
)
const SpectateClientService = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/SpectateSystem/SystemPackage/SpectateClientService"
)

type Track = MusicClientService.Track

local function bossSong(id: string, tempo: number): Track
	return {
		Id = "rbxassetid://" .. id,
		Volume = 0.3,
		FadeSeconds = 0.6,
		BeatsPerMinute = tempo,
	}
end

-- Nearly every song is a full one from the APM library that Roblox licenses to
-- all creators: bouncy house, still quiet enough to talk over.
-- Town shuffles the songs of every map in with its own. The volumes here make
-- them all about as loud as each other.
const HUB: { Track } = {
	{ Id = "rbxassetid://1836105254", Volume = 0.2 }, -- Cheerful Tropical House
	{ Id = "rbxassetid://1836105367", Volume = 0.2 }, -- Uplifting Tropical House
	{ Id = "rbxassetid://1836105120", Volume = 0.2 }, -- Tropical House Music
	{ Id = "rbxassetid://9043542688", Volume = 0.55 }, -- Fantastic Adventures
	{ Id = "rbxassetid://1839580471", Volume = 0.32 }, -- Happy Forever Ukulele
	{ Id = "rbxassetid://9047916031", Volume = 0.28 }, -- Happy House
	{ Id = "rbxassetid://1847413166", Volume = 0.31 }, -- Tribal House
}
-- Each map's cutscene song. They all start on their first beat, and the volumes
-- even out how loud each was recorded.
const MAP_TRACKS: { [string]: { Track }? } = {
	["Storybook Forest"] = {
		-- Fantastic Adventures
		{ Id = "rbxassetid://9043542688", Volume = 0.6, FadeSeconds = 1.2 },
	},
	["Sunny Pier"] = {
		-- Happy Forever Ukulele
		{ Id = "rbxassetid://1839580471", Volume = 0.35, FadeSeconds = 1.2 },
	},
	["Sundae Summit"] = {
		-- Candy Shop
		{ Id = "rbxassetid://1848368851", Volume = 0.4, FadeSeconds = 1.2 },
	},
	["San Francisco"] = {
		-- Happy House
		{ Id = "rbxassetid://9047916031", Volume = 0.4, FadeSeconds = 1.2 },
	},
	["Starfall Steps"] = {
		-- Two Greek ones from DistroKid's official catalog, which take turns: Ocean
		-- Bouzouki, a dance track, and BOUZOUKIXDREAMS, a trap one.
		{ Id = "rbxassetid://111228744372317", Volume = 0.36, FadeSeconds = 1.2 },
		{ Id = "rbxassetid://88244456356186", Volume = 0.52, FadeSeconds = 1.2 },
	},
	["Mount Kaboom"] = {
		-- Tribal House
		{ Id = "rbxassetid://1847413166", Volume = 0.4, FadeSeconds = 1.2 },
	},
}
-- From the moment a runner over the finish line wakes the boss until the boss falls.
-- Jersey club, from tools/music/boss_songs.py.
const BOSS_TRACKS: { [string]: { Track }? } = {
	["Sundae Summit"] = { bossSong("125124329881117", 132) },
	["Sunny Pier"] = { bossSong("96171014673828", 134) },
	["San Francisco"] = { bossSong("112415359412575", 130) },
	["Storybook Forest"] = { bossSong("97690987626897", 130) },
	["Mount Kaboom"] = { bossSong("91947564435461", 136) },
	["Starfall Steps"] = { bossSong("119611733552990", 138) },
}
-- From the moment the boss falls until the end of the parade.
const VICTORY: { Track } = {
	{ Id = "rbxassetid://1836080455", Volume = 0.5, FadeSeconds = 1.2 }, -- Proud Brass And Beats
}
const VOICE_LOUDNESS = 0.45
const DEFEAT_LOUDNESS = 0.45
-- Quiet enough to hear the truck coming over it.
const ROUND_LOUDNESS = 0.3

local Module = {}

local hasBoss = false -- whether this match got as far as its boss

local function getMapTracks(mapName: unknown): { Track }
	return if typeof(mapName) == "string" then MAP_TRACKS[mapName] or HUB else HUB
end

local function getBossTracks(mapName: unknown): { Track }
	local tracks = if typeof(mapName) == "string" then BOSS_TRACKS[mapName] else nil
	return tracks or getMapTracks(mapName)
end

-- The boss fight has its own music, whether or not the player wants any in a match.
local function getFightTracks(phase: unknown): { Track }?
	local state = ReplicatedStorage.RoundState
	local stage = state:GetAttribute("BossStage")
	if phase == "Live" then
		hasBoss = stage ~= nil
	elseif phase ~= "Results" then
		hasBoss = false
	end
	if phase == "Results" then
		local ending = EndingRules.choose(
			state:GetAttribute("Outcome"),
			Players.LocalPlayer:GetAttribute("Side")
		)
		if ending == "Parade" or ending == "TruckFall" then
			return VICTORY
		elseif ending then
			-- This boss is still standing.
			local mapName = state:GetAttribute("MapName")
			return if hasBoss then getBossTracks(mapName) else getMapTracks(mapName)
		end
	elseif stage == "Falling" or stage == "Scoop" then
		return VICTORY
	end
	return if stage ~= nil then getBossTracks(state:GetAttribute("MapName")) else nil
end

local function update()
	local state = ReplicatedStorage.RoundState
	local phase = state:GetAttribute("Phase")
	local activity = Players.LocalPlayer:GetAttribute("Activity")
	local isAtGame = activity == "Round"
		or activity == "Watching"
		or SpectateClientService:IsWatching()
	local isPlaying = phase == "GetReady"
		or phase == "HeadStart"
		or phase == "Live"
		or phase == "Results"
	local fightTracks = if isAtGame and isPlaying then getFightTracks(phase) else nil
	if fightTracks then
		local ending = if phase == "Results"
			then EndingRules.choose(
				state:GetAttribute("Outcome"),
				Players.LocalPlayer:GetAttribute("Side")
			)
			else nil
		local hasLost = ending == "RunnersFall" or ending == "TruckFall"
		MusicClientService:SetLoudness(if hasLost then DEFEAT_LOUDNESS else 1)
		MusicClientService:PlayShuffled(fightTracks)
	elseif isAtGame and isPlaying and not SettingsClientService:Get().HasMatchMusic then
		-- The truck has a tune of its own, and two at once clash.
		MusicClientService:Stop()
	elseif isAtGame and (isPlaying or phase == "Intro") then
		MusicClientService:SetLoudness(if isPlaying then ROUND_LOUDNESS else 1)
		-- Shuffling puts the song heard last at the back.
		MusicClientService:PlayShuffled(getMapTracks(state:GetAttribute("MapName")))
	else
		-- The countdown is spoken.
		MusicClientService:SetLoudness(if phase == "Countdown" then VOICE_LOUDNESS else 1)
		MusicClientService:PlayShuffled(HUB)
	end
end

function Module:Start()
	for _, tracks in MAP_TRACKS do
		MusicClientService:Preload(tracks :: { Track })
	end
	for _, tracks in BOSS_TRACKS do
		MusicClientService:Preload(tracks :: { Track })
	end
	MusicClientService:Preload(VICTORY)
	RunService.Heartbeat:Connect(update)
end

return Module
