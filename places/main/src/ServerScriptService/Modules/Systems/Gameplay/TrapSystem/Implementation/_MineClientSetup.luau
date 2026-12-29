--!strict

const CollectionService = game:GetService("CollectionService")
const RunService = game:GetService("RunService")

const BurstClientService = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/EffectsSystem/SystemPackage/BurstClientService"
)
const MineRules = require("../SystemPackage/MineRules")
const playSound = require("@game/ServerScriptService/Modules/Utilities/playSound")

const TAG = "TripMine"
const ARC_HEIGHT = 11
const TURNS = 1.5
const BOUNCE_SECONDS = 0.3
const BOUNCE_HEIGHT = 1.8
const BLINK_SECONDS = 0.9
const RING_TRANSPARENCY = 0.72
const SECOND_BEEP_AFTER = 0.18
const GLOW = Color3.fromRGB(255, 26, 22)
const DIM = Color3.fromRGB(104, 30, 36)
const FLASH = Color3.fromRGB(255, 226, 190)
const STEEL = Color3.fromRGB(190, 196, 208)

type Mine = {
	Ground: CFrame,
	From: Vector3,
	TossedAt: number,
	ArmedAt: number,
	HasLanded: boolean,
	HasSettled: boolean,
	IsArmed: boolean,
	Beeps: number, -- since somebody stepped on it
	Light: BasePart?,
	Ring: BasePart?,
}

-- Flies the driver's mines out of the truck like dropped loot, then beeps and
-- blinks them.
local Module = {}

local mines: { [Model]: Mine } = {}

local function getPose(mine: Mine, now: number): CFrame
	local share = math.clamp((now - mine.TossedAt) / MineRules.TossSeconds, 0, 1)
	if share < 1 then
		local position = mine.From:Lerp(mine.Ground.Position, share)
			+ Vector3.yAxis * ARC_HEIGHT * 4 * share * (1 - share)
		local angle = (1 - share) * TURNS * math.pi * 2
		return CFrame.new(position) * mine.Ground.Rotation * CFrame.Angles(angle, angle / 3, 0)
	end
	local bounce = math.clamp((now - mine.TossedAt - MineRules.TossSeconds) / BOUNCE_SECONDS, 0, 1)
	return mine.Ground * CFrame.new(0, BOUNCE_HEIGHT * 4 * bounce * (1 - bounce), 0)
end

local function land(mine: Mine)
	mine.HasLanded = true
	playSound("MineLand", mine.Ground.Position)
	BurstClientService:Pop(mine.Ground.Position + Vector3.yAxis, { GLOW, STEEL }, 6, 7)
end

local function arm(mine: Mine)
	mine.IsArmed = true
	playSound("MineBeep", mine.Ground.Position)
	if mine.Ring then
		mine.Ring.Transparency = RING_TRANSPARENCY
	end
end

local function updateMine(model: Model, mine: Mine, now: number)
	if not mine.HasSettled then
		model:PivotTo(getPose(mine, now))
		local landsAt = mine.TossedAt + MineRules.TossSeconds
		if not mine.HasLanded and now >= landsAt then
			land(mine)
		end
		mine.HasSettled = now >= landsAt + BOUNCE_SECONDS
	end
	if not mine.IsArmed and now >= mine.ArmedAt then
		arm(mine)
	end
	local trippedAt = model:GetAttribute("TrippedAt")
	local color = DIM
	if typeof(trippedAt) == "number" then
		local since = now - trippedAt
		if mine.Beeps < (if since >= SECOND_BEEP_AFTER then 2 else 1) then
			mine.Beeps += 1
			playSound("MineTripped", mine.Ground.Position)
		end
		color = if since % SECOND_BEEP_AFTER < SECOND_BEEP_AFTER / 2 then FLASH else GLOW
	elseif mine.IsArmed and (now - mine.ArmedAt) % BLINK_SECONDS < BLINK_SECONDS / 2 then
		color = GLOW
	end
	if mine.Light then
		mine.Light.Color = color
	end
end

local function onAdded(model: Instance)
	local from = model:GetAttribute("From")
	local tossedAt = model:GetAttribute("TossedAt")
	local armedAt = model:GetAttribute("ArmedAt")
	if
		not model:IsA("Model")
		or typeof(from) ~= "Vector3"
		or typeof(tossedAt) ~= "number"
		or typeof(armedAt) ~= "number"
	then
		return
	end
	local mine: Mine = {
		Ground = model:GetPivot(),
		From = from,
		TossedAt = tossedAt,
		ArmedAt = armedAt,
		HasLanded = false,
		HasSettled = false,
		IsArmed = false,
		Beeps = 0,
		Light = model:FindFirstChild("Light") :: BasePart?,
		Ring = model:FindFirstChild("Ring") :: BasePart?,
	}
	mines[model] = mine
	updateMine(model, mine, workspace:GetServerTimeNow())
end

function Module:Init()
	CollectionService:GetInstanceAddedSignal(TAG):Connect(onAdded)
	CollectionService:GetInstanceRemovedSignal(TAG):Connect(function(model)
		mines[model :: Model] = nil
	end)
	for _, model in CollectionService:GetTagged(TAG) do
		onAdded(model)
	end
	RunService.PreRender:Connect(function()
		local now = workspace:GetServerTimeNow()
		for model, mine in mines do
			updateMine(model, mine, now)
		end
	end)
end

return Module
