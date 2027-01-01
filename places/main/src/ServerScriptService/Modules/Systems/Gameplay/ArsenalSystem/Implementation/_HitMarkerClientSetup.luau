--!strict

const ReplicatedStorage = game:GetService("ReplicatedStorage")

const HitMark = require("../SystemPackage/HitMark")
const HitTypes = require("../SystemPackage/HitTypes")
const ShakeClientService = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/EffectsSystem/SystemPackage/ShakeClientService"
)
const playLocalSound = require("@game/ServerScriptService/Modules/Utilities/playLocalSound")

type HitKind = HitTypes.HitKind

const SOUNDS: { [HitKind]: string } = {
	Normal = "HitCrunch",
	Critical = "CritCrunch",
	Final = "FinalCrunch",
}
const KICKS: { [HitKind]: number } = { Normal = 0.07, Critical = 0.2, Final = 0.45 } -- studs
-- Hits that land together make one sound, and quick ones a run of crunches.
const LEAST_GAP = 0.045

local Module = {}

local soundedAt = 0

local function onHit(position: Vector3, damage: number, kind: HitKind)
	HitMark.show(position, damage, kind)
	ShakeClientService:Shake(KICKS[kind])
	local now = os.clock()
	if kind == "Normal" and now - soundedAt < LEAST_GAP then
		return
	end
	soundedAt = now
	playLocalSound(SOUNDS[kind])
end

function Module:Init()
	ReplicatedStorage.Remotes.HitMarker.OnClientEvent:Connect(onHit)
end

return Module
