--!strict

const Debris = game:GetService("Debris")

const SoundCatalog = require("./SoundCatalog")

const DEFAULT_ROLL_OFF = 280
const LONGEST_SECONDS = 6

--[[
	Plays a catalog sound once from a part, or from a point in the world, and
	returns it.
]]
local function playSound(name: string, source: BasePart | Vector3): Sound
	local entry = SoundCatalog[name]
	assert(entry, "Unknown sound")

	local parent: Instance
	if typeof(source) == "Vector3" then
		local attachment = Instance.new("Attachment")
		attachment.Position = source
		attachment.Parent = workspace.Terrain
		Debris:AddItem(attachment, LONGEST_SECONDS)
		parent = attachment
	else
		parent = source
	end

	local sound = Instance.new("Sound")
	sound.SoundId = entry.Id
	sound.Volume = entry.Volume
	sound.PlaybackSpeed = entry.LowestSpeed
		+ math.random() * (entry.HighestSpeed - entry.LowestSpeed)
	sound.RollOffMinDistance = entry.RollOffMinDistance or 12
	sound.RollOffMaxDistance = entry.RollOffMaxDistance or DEFAULT_ROLL_OFF
	local regions = entry.Regions
	local region = if regions then regions[math.random(#regions)] else entry.Region
	if region then
		sound.PlaybackRegionsEnabled = true
		sound.PlaybackRegion = region
	end
	sound.Parent = parent
	sound:Play()
	Debris:AddItem(sound, LONGEST_SECONDS)
	return sound
end

return playSound
