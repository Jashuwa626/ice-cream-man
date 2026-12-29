--!strict

const Players = game:GetService("Players")
const ReplicatedStorage = game:GetService("ReplicatedStorage")
const RunService = game:GetService("RunService")

const EndingRules = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/VictorySystem/SystemPackage/EndingRules"
)
const HillLayout = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/HillSystem/SystemPackage/HillLayout"
)
const MusicClientService = require("../SystemPackage/MusicClientService")
const SettingsClientService = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/SettingsSystem/SystemPackage/SettingsClientService"
)
const SpectateClientService = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/SpectateSystem/SystemPackage/SpectateClientService"
)

type Track = MusicClientService.Track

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
		{ Id = "rbxassetid://9043542688", Volume = 0.6, FadeSeconds = 0.3 },
	},
	["Sunny Pier"] = {
		-- Happy Forever Ukulele
		{ Id = "rbxassetid://1839580471", Volume = 0.35, FadeSeconds = 0.3 },
	},
	["Sundae Summit"] = {
		-- Candy Shop
		{ Id = "rbxassetid://1848368851", Volume = 0.4, FadeSeconds = 0.3 },
	},
	["San Francisco"] = {
		-- Happy House
		{ Id = "rbxassetid://9047916031", Volume = 0.4, FadeSeconds = 0.3 },
	},
	["Starfall Steps"] = {
		-- Two Greek ones from DistroKid's official catalog, which take turns: Ocean
		-- Bouzouki, a dance track, and BOUZOUKIXDREAMS, a trap one.
		{ Id = "rbxassetid://111228744372317", Volume = 0.36, FadeSeconds = 0.3 },
		{ Id = "rbxassetid://88244456356186", Volume = 0.52, FadeSeconds = 0.3 },
	},
	["Mount Kaboom"] = {
		-- Tribal House
		{ Id = "rbxassetid://1847413166", Volume = 0.4, FadeSeconds = 0.3 },
	},
}
-- Inside the castle and for as long as the boss is up. Songs added here take turns.
const CASTLE: { Track } = {
	{ Id = "rbxassetid://86504306067434", Volume = 0.45, FadeSeconds = 0.1 }, -- Carnage, made for this game
}
-- From the moment the boss falls until the end of the parade.
const VICTORY: { Track } = {
	{ Id = "rbxassetid://1836080455", Volume = 0.5, FadeSeconds = 0.4 }, -- Proud Brass And Beats
}
const VOICE_LOUDNESS = 0.45
const DEFEAT_LOUDNESS = 0.45
-- Quiet enough to hear the truck coming over it.
const ROUND_LOUDNESS = 0.3

local Module = {}

local function getMapTracks(mapName: unknown): { Track }
	return if typeof(mapName) == "string" then MAP_TRACKS[mapName] or HUB else HUB
end

-- The castle has its own music, whether or not the player wants any in a match.
local function getCastleTracks(phase: unknown): { Track }?
	local stage = ReplicatedStorage.RoundState:GetAttribute("BossStage")
	local outcome = ReplicatedStorage.RoundState:GetAttribute("Outcome")
	if phase == "Results" then
		local ending = EndingRules.choose(outcome, Players.LocalPlayer:GetAttribute("Side"))
		if ending then
			return if ending == "Parade" then VICTORY else CASTLE
		end
	elseif stage == "Falling" or stage == "Scoop" then
		return VICTORY
	end
	local camera = workspace.CurrentCamera
	local isInside = phase == "Live"
		and camera ~= nil
		and HillLayout.hasCrossed(camera.CFrame.Position)
		and workspace:FindFirstChild("Hill") ~= nil
	return if stage ~= nil or isInside then CASTLE else nil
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
	local castleTracks = if isAtGame and isPlaying then getCastleTracks(phase) else nil
	if castleTracks then
		local ending = if phase == "Results"
			then EndingRules.choose(
				state:GetAttribute("Outcome"),
				Players.LocalPlayer:GetAttribute("Side")
			)
			else nil
		local hasLost = ending == "RunnersFall" or ending == "TruckFall"
		MusicClientService:SetLoudness(if hasLost then DEFEAT_LOUDNESS else 1)
		MusicClientService:PlayShuffled(castleTracks)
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
	MusicClientService:Preload(CASTLE)
	MusicClientService:Preload(VICTORY)
	RunService.Heartbeat:Connect(update)
end

return Module
