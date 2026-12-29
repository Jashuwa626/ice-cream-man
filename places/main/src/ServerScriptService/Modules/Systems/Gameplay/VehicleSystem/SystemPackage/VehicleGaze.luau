--!strict

export type Candidate = { Id: string, Position: Vector3 }

const FARTHEST = 46 -- studs from the player
const WIDEST = math.rad(17) -- off the middle of the view
-- How much closer to the middle another one has to be to take over, so the
-- choice never flickers between neighbors.
const LEAD = math.rad(5)

local Module = {}

--[[
	Returns the id of the vehicle a player looks at, or nil. The one from last
	time stays until another is clearly closer to the middle of the view.
]]
function Module.choose(
	view: CFrame,
	from: Vector3,
	candidates: { Candidate },
	lastId: string?
): string?
	local bestId: string? = nil
	local bestAngle = math.huge
	for _, candidate in candidates do
		local offset = candidate.Position - view.Position
		if (candidate.Position - from).Magnitude > FARTHEST or offset.Magnitude < 0.01 then
			continue
		end
		local angle = math.acos(math.clamp(view.LookVector:Dot(offset.Unit), -1, 1))
		if angle > WIDEST + (if candidate.Id == lastId then LEAD else 0) then
			continue
		end
		local rank = if candidate.Id == lastId then angle - LEAD else angle
		if rank < bestAngle then
			bestId, bestAngle = candidate.Id, rank
		end
	end
	return bestId
end

return Module
