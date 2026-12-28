--!strict

const ReplicatedStorage = game:GetService("ReplicatedStorage")

const RoundTypes = require("./RoundTypes")

type Phase = RoundTypes.Phase
type Outcome = RoundTypes.Outcome

local Module = {}

local outcome: Outcome? = nil

--[[
	Publishes the phase to every client, with a countdown when it has a length.
]]
function Module:SetPhase(phase: Phase, seconds: number?)
	local state = ReplicatedStorage.RoundState
	state:SetAttribute("EndsAt", if seconds then workspace:GetServerTimeNow() + seconds else nil)
	state:SetAttribute("Phase", phase)
end

function Module:SetMatch(driverName: string)
	outcome = nil
	local state = ReplicatedStorage.RoundState
	state:SetAttribute("HuntLeader", nil)
	state:SetAttribute("DriverName", driverName)
	state:SetAttribute("Outcome", nil)
end

--[[
	Announces that a runner reached the rockets, and restarts the clock.
]]
function Module:StartHunt(leaderName: string, seconds: number)
	ReplicatedStorage.RoundState:SetAttribute("HuntLeader", leaderName)
	Module:SetPhase("Live", seconds)
end

function Module:SetRunnerCount(alive: number, total: number)
	local state = ReplicatedStorage.RoundState
	state:SetAttribute("RunnersAlive", alive)
	state:SetAttribute("RunnersTotal", total)
end

--[[
	Ends the round. Only the first outcome counts.
]]
function Module:Finish(newOutcome: Outcome)
	if not outcome then
		outcome = newOutcome
		ReplicatedStorage.RoundState:SetAttribute("Outcome", newOutcome)
	end
end

function Module:GetOutcome(): Outcome?
	return outcome
end

return Module
