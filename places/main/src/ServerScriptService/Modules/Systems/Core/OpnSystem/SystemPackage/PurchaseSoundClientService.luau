--!strict

--[[
	The happy sound after a purchase, the same in every OPN game. Only the buyer
	hears it. Call Play once the server has confirmed the purchase, never before.
]]

const ContentProvider = game:GetService("ContentProvider")
const SoundService = game:GetService("SoundService")

-- Made by tools/opn/purchase_sound.py and owned by the group, like every OPN game.
const SOUND_ID = "rbxassetid://138689280237019"
const VOLUME = 0.4
-- Somebody who buys a lot at once hears it softer each time instead of a wall of it.
const REPEAT_SECONDS = 6
const REPEAT_SHARE = 0.6
const LEAST_SHARE = 0.25

local Module = {}

local sound: Sound? = nil
local playedAt = -math.huge
local share = 1

function Module:Play()
	if not sound then
		return
	end
	local now = os.clock()
	share = if now - playedAt < REPEAT_SECONDS
		then math.max(share * REPEAT_SHARE, LEAST_SHARE)
		else 1
	playedAt = now
	sound.Volume = VOLUME * share
	sound.TimePosition = 0
	sound:Play()
end

function Module:Init()
	local created = Instance.new("Sound")
	created.Name = "OpnPurchase"
	created.SoundId = SOUND_ID
	created.Volume = VOLUME
	created.Parent = SoundService
	sound = created
	task.spawn(function()
		ContentProvider:PreloadAsync({ created })
	end)
end

return Module
