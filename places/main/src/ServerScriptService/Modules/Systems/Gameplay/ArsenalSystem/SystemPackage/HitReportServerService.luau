--!strict

const ReplicatedStorage = game:GetService("ReplicatedStorage")

const CriticalRules = require("./CriticalRules")
const HitTypes = require("./HitTypes")

type HitKind = HitTypes.HitKind

local Module = {}

--[[
	Tells one player that they hit something, with no damage for a stun. Nobody else sees or hears it.
]]
function Module:Report(player: Player?, position: Vector3, damage: number, kind: HitKind)
	if player and player.Parent then
		ReplicatedStorage.Remotes.HitMarker:FireClient(player, position, math.round(damage), kind)
	end
end

--[[
	Returns what a hit on a boss, counted in rockets, shows as.
]]
function Module:GetPoints(rockets: number): number
	return rockets * CriticalRules.PointsPerRocket
end

return Module
