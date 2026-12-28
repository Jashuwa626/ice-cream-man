--!strict

const ReplicatedStorage = game:GetService("ReplicatedStorage")

const ActorClientService = require("../SystemPackage/ActorClientService")
const HillLayout = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/HillSystem/SystemPackage/HillLayout"
)
const playSound = require("@game/ServerScriptService/Modules/Utilities/playSound")

const FUR = Color3.fromRGB(198, 132, 78)
const CREAM = Color3.fromRGB(255, 236, 206)
const DARK = Color3.fromRGB(74, 50, 42)

const FIRST_DELAY = 1.6
const FAWN_DELAY = 0.9
-- Just past the first haven, in plain view of the start.
const CROSSING_DISTANCE = 104
const START_ACROSS = 52
const RUN_SPEED = 46
const LEAP_LENGTH = 17
const LEAP_HEIGHT = 5

local Module = {}

local function getPieces(scale: number, hasAntlers: boolean): { ActorClientService.ActorPiece }
	local pieces: { ActorClientService.ActorPiece } = {}
	local function add(size: Vector3, offset: Vector3, color: Color3, swing: number?)
		table.insert(pieces, {
			Size = size * scale,
			Offset = CFrame.new(offset * scale),
			Color = color,
			Swing = swing,
		})
	end
	add(Vector3.new(2.6, 2.8, 5), Vector3.new(0, 4.2, 0), FUR)
	add(Vector3.new(2, 1.8, 4), Vector3.new(0, 3.5, 0), CREAM)
	add(Vector3.new(1.4, 3.4, 1.5), Vector3.new(0, 6, -2.2), FUR)
	add(Vector3.new(1.9, 1.8, 2.4), Vector3.new(0, 7.6, -3), FUR)
	add(Vector3.new(1.1, 0.9, 1.2), Vector3.new(0, 7.2, -4.2), CREAM)
	add(Vector3.new(0.6, 0.5, 0.5), Vector3.new(0, 7.5, -4.8), DARK)
	add(Vector3.new(1, 1.4, 0.8), Vector3.new(0, 5.2, 2.6), CREAM)
	for _, side in { -1, 1 } do
		add(Vector3.new(0.5, 0.7, 0.4), Vector3.new(side * 0.75, 8, -3.8), DARK)
		add(Vector3.new(1.2, 0.5, 0.7), Vector3.new(side * 1.4, 8.3, -2.6), FUR)
		add(Vector3.new(0.7, 3.4, 0.7), Vector3.new(side * 0.8, 1.7, -1.7), FUR, 0.8)
		add(Vector3.new(0.7, 3.4, 0.7), Vector3.new(side * 0.8, 1.7, 1.7), FUR, -0.8)
		if hasAntlers then
			add(Vector3.new(0.4, 2, 0.4), Vector3.new(side * 0.7, 9.3, -2.8), DARK)
			add(Vector3.new(1.3, 0.35, 0.35), Vector3.new(side * 1.2, 9.8, -2.8), DARK)
		end
	end
	return pieces
end

local function run(folder: Instance, distance: number, scale: number, hasAntlers: boolean)
	local length = START_ACROSS * 2
	ActorClientService:Add(folder, getPieces(scale, hasAntlers), 13, function(seconds)
		local travelled = seconds * RUN_SPEED
		if travelled > length then
			return nil
		end
		local leap = travelled / LEAP_LENGTH * math.pi
		local lift = math.abs(math.sin(leap)) * LEAP_HEIGHT * scale
		local pitch = math.cos(leap) * math.sign(math.sin(leap)) * 0.3
		local position = HillLayout.toWorld(START_ACROSS - travelled, lift, distance)
		return CFrame.lookAlong(position, -Vector3.xAxis) * CFrame.Angles(pitch, 0, 0)
	end)
end

function Module:Start()
	local state = ReplicatedStorage.RoundState
	state:GetAttributeChangedSignal("Phase"):Connect(function()
		local hill = workspace:FindFirstChild("Hill")
		if
			state:GetAttribute("Phase") ~= "HeadStart"
			or not hill
			or hill:GetAttribute("MapId") ~= "StorybookForest"
		then
			return
		end
		task.delay(FIRST_DELAY, function()
			playSound("Rustle", HillLayout.toWorld(30, 3, CROSSING_DISTANCE))
			run(hill, CROSSING_DISTANCE, 1, true)
			-- A fawn late to catch up makes it a family.
			task.wait(FAWN_DELAY)
			run(hill, CROSSING_DISTANCE + 5, 0.6, false)
		end)
	end)
end

return Module
