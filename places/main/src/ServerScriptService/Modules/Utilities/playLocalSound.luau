--!strict

const Debris = game:GetService("Debris")
const SoundService = game:GetService("SoundService")

const SoundCatalog = require("./SoundCatalog")

const LONGEST_SECONDS = 4

--[[
	Plays a catalog sound for this player alone, with no place in the world.
]]
local function playLocalSound(name: string)
	local entry = SoundCatalog[name]
	assert(entry, "Unknown sound")

	local sound = Instance.new("Sound")
	sound.SoundId = entry.Id
	sound.Volume = entry.Volume
	sound.PlaybackSpeed = entry.LowestSpeed
		+ math.random() * (entry.HighestSpeed - entry.LowestSpeed)
	local regions = entry.Regions
	local region = if regions then regions[math.random(#regions)] else entry.Region
	if region then
		sound.PlaybackRegionsEnabled = true
		sound.PlaybackRegion = region
	end
	sound.Parent = SoundService
	sound:Play()
	Debris:AddItem(sound, LONGEST_SECONDS)
end

return playLocalSound
