--!strict

const BossManners = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/BossSystem/SystemPackage/BossManners"
)
const BossPuppet = require("./BossPuppet")
const BurstClientService = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/EffectsSystem/SystemPackage/BurstClientService"
)
const CrowdClientService = require("../SystemPackage/CrowdClientService")
const EndingRoad = require("./EndingRoad")
const EndingTypes = require("./EndingTypes")
const HillLayout = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/HillSystem/SystemPackage/HillLayout"
)
const MusicClientService = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/MusicSystem/SystemPackage/MusicClientService"
)
const Shapes = require("@game/ServerScriptService/Modules/Utilities/Shapes")
const TruckPuppet = require("./TruckPuppet")

type Goal = BossManners.Goal

const BEATS_A_SECOND = 2.2 -- with no song to follow
const BOSS_SIZE = 0.5
const APART = 17 -- studs from the middle to each dancer
-- Who has the floor: the truck, the boss, and then both of them.
const BOSS_TURN_AT = 3.4
const BOTH_AT = 6.8
const POSE_AT = 8.8
const SCENE_SECONDS = 12
const TILES = 6 -- to a side
const TILE_SIZE = 11
const TILE_COLORS = {
	Color3.fromRGB(236, 92, 140),
	Color3.fromRGB(92, 170, 236),
	Color3.fromRGB(250, 190, 84),
	Color3.fromRGB(142, 104, 226),
}
const FLOOR_SHADE = Color3.fromRGB(74, 62, 88)
const CROWD_SIZE = 26
const CONFETTI_GAP = 0.45

local Module = {}

-- Up and down once a beat, landing on it.
local function hop(beat: number): number
	return math.abs(math.sin(beat * math.pi))
end

local function sway(beat: number): number
	return math.sin(beat * math.pi)
end

local function ease(share: number): number
	local clamped = math.clamp(share, 0, 1)
	return clamped * clamped * (3 - 2 * clamped)
end

-- One full turn that starts and ends slow.
local function spin(time: number, from: number, seconds: number): number
	return ease((time - from) / seconds) * math.pi * 2
end

local function layFloor(middle: Vector3, folder: Instance): { BasePart }
	local tiles: { BasePart } = {}
	for index = 0, TILES * TILES - 1 do
		local offset = Vector3.new(index % TILES, 0, index // TILES)
			- Vector3.new(1, 0, 1) * (TILES - 1) / 2
		local tile = Shapes.block(
			"Tile",
			Vector3.new(TILE_SIZE - 0.5, 0.4, TILE_SIZE - 0.5),
			CFrame.new(middle + offset * TILE_SIZE + Vector3.yAxis * 0.3),
			TILE_COLORS[1]
		)
		tile.CastShadow = false
		tile.Parent = folder
		table.insert(tiles, tile)
	end
	return tiles
end

local function lightFloor(tiles: { BasePart }, beat: number)
	-- Every other beat, so it never flashes fast.
	local step = beat // 2
	for index, tile in tiles do
		local column, row = (index - 1) % TILES, (index - 1) // TILES
		local color = TILE_COLORS[(column + row + step) % #TILE_COLORS + 1]
		tile.Color = tile.Color:Lerp(color:Lerp(FLOOR_SHADE, 0.45), 0.2)
	end
end

local function getTruckPose(time: number, beat: number): CFrame
	if time >= POSE_AT then
		-- Up on its back wheels, engine roaring at the crowd.
		local share = ease((time - POSE_AT) / 0.35)
		return CFrame.new(0, share * 3.4, 0)
			* CFrame.Angles(0, -0.35, 0)
			* CFrame.Angles(share * 0.5, 0, sway(beat) * 0.05)
	elseif time >= BOSS_TURN_AT and time < BOTH_AT then
		-- Nodding along while it waits.
		return CFrame.Angles(0, -0.9, 0) * CFrame.Angles(hop(beat) * 0.06, 0, 0)
	end
	local turn = if time < BOSS_TURN_AT
		then spin(time, 1.5, 1.3)
		else spin(time, BOTH_AT + 1.2, 1.3)
	return CFrame.new(0, hop(beat) * 2.2, 0)
		* CFrame.Angles(0, sway(beat / 2) * 0.5 + turn, 0)
		* CFrame.Angles(0, 0, sway(beat) * 0.16)
end

local function dance(goal: Goal, puppet: BossPuppet.Puppet, time: number, beat: number): number
	local rig = puppet.Look.Rig
	local bounce = hop(beat)
	goal.Haste = 20
	goal.Hips += Vector3.new(sway(beat) * 3, -bounce * 5, 0)
	goal.Lean = Vector3.new(0, sway(beat) * 0.12, sway(beat) * 0.1)
	goal.LeftFoot += Vector3.new(4, 0, 0)
	goal.RightFoot += Vector3.new(4, 0, 0)
	goal.Nod = bounce * 0.2 - 0.05
	local up = rig.Shoulder + Vector3.new(8, 26, -8)
	local low = rig.Shoulder + Vector3.new(14, -10, -14)
	if time >= POSE_AT then
		-- One arm to the sky.
		goal.Hips = goal.Hips * Vector3.new(0, 1, 1) + Vector3.xAxis * 4
		goal.Lean = Vector3.new(0.12, -0.2, -0.14)
		goal.Right = up + Vector3.new(4, 4, 0)
		goal.Left = rig.Shoulder + Vector3.new(4, -26, -10)
		goal.Nod = 0.25
		goal.Roar = 0.9
		return 0.25
	elseif time < BOSS_TURN_AT then
		-- Arms folded, not impressed.
		goal.Hips -= Vector3.new(sway(beat) * 2.4, -bounce * 3.4, 0)
		goal.Left = Vector3.new(2, rig.Shoulder.Y - 12, -18)
		goal.Right = Vector3.new(2, rig.Shoulder.Y - 9, -20)
		return 0.8
	elseif time < BOTH_AT - 1.7 then
		-- Pumps one fist and then the other.
		local share = (sway(beat) + 1) / 2
		goal.Left = low:Lerp(up, share)
		goal.Right = up:Lerp(low, share)
		goal.Roar = bounce * 0.6
		return 0.35
	end
	-- Both arms over its head, from side to side.
	goal.Left = up + Vector3.new(sway(beat) * -10, 0, 0)
	goal.Right = up + Vector3.new(sway(beat) * 10, 0, 0)
	goal.Roar = 0.4
	return 0.35 + (if time < BOTH_AT then spin(time, BOTH_AT - 1.6, 1.3) else 0)
end

local function getShots(middle: Vector3): { any }
	local function at(across: number, height: number, back: number): Vector3
		return middle + Vector3.new(across, height, back)
	end
	return {
		{
			Seconds = BOSS_TURN_AT,
			FieldOfView = 58,
			From = { Eye = at(-4, 7, 40), Target = at(-10, 8, 0) },
			To = { Eye = at(-22, 9, 34), Target = at(-12, 8, 0) },
		},
		{
			Seconds = BOTH_AT - BOSS_TURN_AT,
			FieldOfView = 58,
			From = { Eye = at(4, 5, 42), Target = at(13, 14, 0) },
			To = { Eye = at(26, 8, 40), Target = at(14, 14, 0) },
		},
		{
			Seconds = SCENE_SECONDS - BOTH_AT,
			FieldOfView = 62,
			From = { Eye = at(-14, 20, 58), Target = at(0, 10, 0) },
			To = { Eye = at(8, 9, 50), Target = at(0, 13, 0) },
		},
	}
end

--[[
	The vehicle that won and its boss dance against each other on the castle floor.
]]
function Module.build(stage: EndingTypes.Stage): EndingTypes.Scene
	local goal = HillLayout.GoalPosition
	local middle = Vector3.new(goal.X, EndingRoad.findGround(goal), goal.Z)
	local floorTop = middle + Vector3.yAxis * 0.5
	local tiles = layFloor(middle, stage.Folder)
	local truck = TruckPuppet.build(1, stage.Folder)
	local boss = BossPuppet.build(BOSS_SIZE, stage.Folder)
	local fans: { CFrame } = {}
	for index = 0, CROWD_SIZE - 1 do
		-- Around the back and the sides, out of the way of the camera.
		local angle = math.rad(-20 + 220 * index / (CROWD_SIZE - 1))
		local toFan = Vector3.new(math.cos(angle), 0, -math.sin(angle))
		local spot = middle + toFan * (46 + index % 2 * 4)
		table.insert(fans, CFrame.lookAlong(spot, -toFan))
	end
	CrowdClientService:Fill(fans, stage.Folder)
	local confettiAt = 0
	local hasPosed = false
	return {
		Shots = getShots(middle),
		Title = "VICTORY!",
		TitleAt = BOTH_AT + 0.4,
		TitleSeconds = 3.6,
		Voice = "Victory!",
		VoiceAt = BOTH_AT + 0.4,
		Update = function(time, deltaTime)
			local beat = MusicClientService:GetBeat() or time * BEATS_A_SECOND
			lightFloor(tiles, beat)
			truck.Model:PivotTo(
				CFrame.new(floorTop + Vector3.new(-APART, truck.Lift, 0))
					* CFrame.Angles(0, math.pi, 0)
					* getTruckPose(time, beat)
			)
			local wanted = BossManners.getPlain(boss.Look.Rig, time)
			local turn = dance(wanted, boss, time, beat)
			BossPuppet.pose(
				boss,
				wanted,
				CFrame.new(floorTop + Vector3.xAxis * APART) * CFrame.Angles(0, math.pi - turn, 0),
				deltaTime
			)
			if time >= POSE_AT and not hasPosed then
				hasPosed = true
				stage.Shake(0.5)
				for _, side in { -1, 1 } do
					local spot = floorTop + Vector3.new(side * APART, 8, 8)
					BurstClientService:Pop(spot, TILE_COLORS, 16, 16)
				end
			end
			if time > BOTH_AT and time - confettiAt > CONFETTI_GAP then
				confettiAt = time
				for _, side in { -1, 1 } do
					BurstClientService:Confetti(
						floorTop + Vector3.new(side * 26, 6, 10),
						if stage.IsStill then 5 else 12
					)
				end
			end
		end,
		Stop = function()
			CrowdClientService:Clear()
		end,
	}
end

return Module
