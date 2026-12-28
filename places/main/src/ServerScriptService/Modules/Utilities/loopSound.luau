--!strict

const SoundCatalog = require("./SoundCatalog")

const DEFAULT_ROLL_OFF = 280

--[[
	Starts a catalog sound that repeats until it is destroyed. Its lowest speed is
	the one it starts at.
]]
local function loopSound(name: string, parent: Instance): Sound
	local entry = SoundCatalog[name]
	assert(entry, "Unknown sound")

	local sound = Instance.new("Sound")
	sound.Name = name
	sound.SoundId = entry.Id
	sound.Volume = entry.Volume
	sound.PlaybackSpeed = entry.LowestSpeed
	sound.Looped = true
	sound.RollOffMinDistance = entry.RollOffMinDistance or 12
	sound.RollOffMaxDistance = entry.RollOffMaxDistance or DEFAULT_ROLL_OFF
	if entry.Region then
		sound.PlaybackRegionsEnabled = true
		sound.PlaybackRegion = entry.Region
		sound.LoopRegion = entry.Region
	end
	sound.Parent = parent
	sound:Play()
	return sound
end

return loopSound
