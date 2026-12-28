--!strict

const Players = game:GetService("Players")
const ReplicatedStorage = game:GetService("ReplicatedStorage")
const RunService = game:GetService("RunService")

const MusicClientService = require("../SystemPackage/MusicClientService")
const SpectateClientService = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/SpectateSystem/SystemPackage/SpectateClientService"
)

type Track = MusicClientService.Track

-- Every song is a full one from the APM library that Roblox licenses to all
-- creators: bouncy house, still quiet enough to talk over.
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
-- Each map's cutscene song, which plays on quietly through the round. They all
-- start on their first beat, and the volumes even out how loud each was recorded.
const MAP_TRACKS: { [string]: { Track }? } = {
	["Storybook Forest"] = {
		-- Fantastic Adventures
		{ Id = "rbxassetid://9043542688", Volume = 0.6, FadeSeconds = 0.3 },
	},
	["Sunny Pier"] = {
		-- Happy Forever Ukulele
		{ Id = "rbxassetid://1839580471", Volume = 0.35, FadeSeconds = 0.3 },
	},
	["San Francisco"] = {
		-- Happy House
		{ Id = "rbxassetid://9047916031", Volume = 0.4, FadeSeconds = 0.3 },
	},
	["Mount Kaboom"] = {
		-- Tribal House
		{ Id = "rbxassetid://1847413166", Volume = 0.4, FadeSeconds = 0.3 },
	},
}
const VOICE_LOUDNESS = 0.45
-- Quiet enough to hear the truck coming over it.
const ROUND_LOUDNESS = 0.3

local Module = {}

local function getMapTracks(mapName: unknown): { Track }
	return if typeof(mapName) == "string" then MAP_TRACKS[mapName] or HUB else HUB
end

local function update()
	local state = ReplicatedStorage.RoundState
	local phase = state:GetAttribute("Phase")
	local activity = Players.LocalPlayer:GetAttribute("Activity")
	local isAtGame = activity == "Round"
		or activity == "Watching"
		or SpectateClientService:IsWatching()
	local isPlaying = phase == "HeadStart" or phase == "Live" or phase == "Results"
	if isAtGame and (isPlaying or phase == "Intro") then
		MusicClientService:SetLoudness(if isPlaying then ROUND_LOUDNESS else 1)
		MusicClientService:Play(getMapTracks(state:GetAttribute("MapName")))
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
	RunService.Heartbeat:Connect(update)
end

return Module
