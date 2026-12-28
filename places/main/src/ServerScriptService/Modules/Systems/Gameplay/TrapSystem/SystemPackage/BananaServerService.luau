--!strict

const RunService = game:GetService("RunService")

const PeelBuilder = require("./PeelBuilder")

type Banana = {
	Model: Model,
	Position: Vector3,
	ReadyAt: number,
}

const MOST_ON_ROAD = 24
const SETTLE_SECONDS = 0.35
const SLIP_MARGIN = 1.2

local Module = {}

local bananas: { Banana } = {}
local slippedHandlers: { (position: Vector3) -> boolean } = {}
local getChassis: () -> BasePart? = function()
	return nil
end

local function remove(index: number)
	bananas[index].Model:Destroy()
	table.remove(bananas, index)
end

local function checkTruck()
	local chassis = getChassis()
	if not chassis then
		return
	end
	local half = chassis.Size / 2
	for index = #bananas, 1, -1 do
		local banana = bananas[index]
		local offset = chassis.CFrame:PointToObjectSpace(banana.Position)
		local isUnder = math.abs(offset.X) < half.X + SLIP_MARGIN
			and math.abs(offset.Z) < half.Z + SLIP_MARGIN
			and offset.Y > -half.Y - 5
			and offset.Y < half.Y
		if not isUnder or os.clock() < banana.ReadyAt then
			continue
		end
		for _, handler in slippedHandlers do
			-- A truck that can't slip yet leaves the peel for later.
			if handler(banana.Position) then
				remove(index)
				break
			end
		end
	end
end

--[[
	Leaves a peel on the ground. The oldest goes when the road gets crowded.
]]
function Module:Drop(ground: CFrame)
	if #bananas >= MOST_ON_ROAD then
		remove(1)
	end
	local model = PeelBuilder.build(ground)
	model.Parent = workspace
	table.insert(bananas, {
		Model = model,
		Position = ground.Position,
		ReadyAt = os.clock() + SETTLE_SECONDS,
	})
end

function Module:Clear()
	for index = #bananas, 1, -1 do
		remove(index)
	end
end

--[[
	Calls a handler when the truck rolls over a peel. It returns whether the
	truck slipped.
]]
function Module:OnSlipped(handler: (position: Vector3) -> boolean)
	table.insert(slippedHandlers, handler)
end

function Module:SetTruck(newGetChassis: () -> BasePart?)
	getChassis = newGetChassis
end

function Module:Init()
	RunService.Heartbeat:Connect(checkTruck)
end

return Module
