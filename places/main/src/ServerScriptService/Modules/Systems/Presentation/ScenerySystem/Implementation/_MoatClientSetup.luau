--!strict

const RunService = game:GetService("RunService")

const HillLayout = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/HillSystem/SystemPackage/HillLayout"
)
const Shapes = require("@game/ServerScriptService/Modules/Utilities/Shapes")

type Floater = {
	Part: BasePart,
	Side: number,
	Start: number, -- studs along the moat at time zero
	Lane: number, -- studs off the middle of the moat
	Lift: number,
	Spin: number,
}

const SEEN_DISTANCE = 420
const FLOATERS = 56
const SPEED = 11
const SINK = 14 -- studs over which a floater dips under at either end
const DRIP_SPEED = 15
const DRIPS = 4 -- for each fall
const WAFFLE = Color3.fromRGB(214, 160, 96)

local Module = {}

local hill: Instance? = nil
local floaters: { Floater } = {}
local falls: { { Part: BasePart, Fall: BasePart, Share: number } } = {}
local random = Random.new()

-- Around half the castle: out from under the keep, then down its side to the front.
local function getPath(): { Vector3 }
	local crest = HillLayout.CrestPosition + Vector3.yAxis * HillLayout.MoatLevel
	local across = HillLayout.SummitWidth / 2 + HillLayout.MoatWidth / 2
	local back = -HillLayout.SummitDepth - HillLayout.MoatDepth / 2
	return {
		crest + Vector3.new(26, 0, back),
		crest + Vector3.new(across, 0, back),
		crest + Vector3.new(across, 0, -8),
	}
end

local function build(newHill: Instance)
	for _, floater in floaters do
		floater.Part:Destroy()
	end
	for _, drip in falls do
		drip.Part:Destroy()
	end
	table.clear(floaters)
	table.clear(falls)
	local moat = newHill:FindFirstChild("Moat")
	if not moat or not moat:IsA("BasePart") then
		return
	end
	local color = moat.Color
	local colors = {
		color:Lerp(Color3.new(1, 1, 1), 0.45),
		color:Lerp(Color3.new(1, 1, 1), 0.22),
		color:Lerp(Color3.new(0, 0, 0), 0.2),
	}
	for index = 1, FLOATERS do
		local isWafer = index % 9 == 0
		-- Long flat swirls, with a wafer or a round lump here and there.
		local size = if index % 5 == 0
			then Vector3.new(4, 2.6, 4)
			else Vector3.new(random:NextNumber(1.6, 3), 0.5, random:NextNumber(9, 17))
		local part: BasePart = if isWafer
			then Shapes.block("Floater", Vector3.new(2.4, 0.5, 5), CFrame.identity, WAFFLE)
			else Shapes.puff("Floater", size, CFrame.identity, colors[index % 3 + 1])
		part.CastShadow = false
		part.Material = moat.Material
		part.Parent = newHill
		table.insert(floaters, {
			Part = part,
			Side = if index % 2 == 0 then 1 else -1,
			Start = index * 97.3,
			Lane = random:NextNumber(-4.6, 4.6),
			Lift = if index % 5 == 0 then 0.1 else 0.06,
			Spin = if isWafer or index % 5 == 0 then random:NextNumber(-1, 1) else 0,
		})
	end
	for _, fall in newHill:GetChildren() do
		if fall.Name == "CastleFalls" and fall:IsA("BasePart") then
			for drip = 1, DRIPS do
				local size = Vector3.new(fall.Size.X * 0.92, fall.Size.Y * 0.16, fall.Size.Z * 1.25)
				local dripColor = colors[drip % 3 + 1]
				local part: BasePart = Shapes.puff("FallDrip", size, fall.CFrame, dripColor)
				part.CastShadow = false
				part.Parent = newHill
				table.insert(falls, { Part = part, Fall = fall, Share = drip / DRIPS })
			end
		end
	end
end

local function update()
	local current = workspace:FindFirstChild("Hill")
	if current ~= hill then
		hill = current
		if current then
			build(current)
		end
	end
	local camera = workspace.CurrentCamera
	local isSeen = camera ~= nil
		and (camera.CFrame.Position - HillLayout.CrestPosition).Magnitude < SEEN_DISTANCE
	if not current or not isSeen then
		return
	end
	local time = os.clock()
	local path = getPath()
	local first = (path[2] - path[1]).Magnitude
	local total = first + (path[3] - path[2]).Magnitude
	local parts: { BasePart } = {}
	local cframes: { CFrame } = {}
	for _, floater in floaters do
		local distance = (floater.Start + time * SPEED) % total
		local isOnFirst = distance < first
		local from = if isOnFirst then path[1] else path[2]
		local to = if isOnFirst then path[2] else path[3]
		local along = if isOnFirst then distance else distance - first
		local heading = (to - from).Unit
		local across = Vector3.new(heading.Z, 0, -heading.X)
		local edge = math.min(distance, total - distance)
		local dip = math.clamp(1 - edge / SINK, 0, 1) * 3
		local spot = from + heading * along + across * floater.Lane
		local lift = floater.Lift + math.sin(time * 1.6 + floater.Start) * 0.1 - dip
		local mirrored = Vector3.new(spot.X * floater.Side, spot.Y + lift, spot.Z)
		local flow = Vector3.new(heading.X * floater.Side, 0, heading.Z)
		table.insert(parts, floater.Part)
		table.insert(
			cframes,
			CFrame.lookAlong(mirrored, flow) * CFrame.Angles(0, floater.Spin * time, 0)
		)
	end
	for _, drip in falls do
		if drip.Fall.Parent then
			local height = drip.Fall.Size.Y
			local share = (drip.Share + time * DRIP_SPEED / height) % 1
			table.insert(parts, drip.Part)
			table.insert(
				cframes,
				drip.Fall.CFrame * CFrame.new(0, height * (0.42 - share * 0.84), 0)
			)
		end
	end
	workspace:BulkMoveTo(parts, cframes, Enum.BulkMoveMode.FireCFrameChanged)
end

function Module:Start()
	RunService.PreRender:Connect(update)
end

return Module
