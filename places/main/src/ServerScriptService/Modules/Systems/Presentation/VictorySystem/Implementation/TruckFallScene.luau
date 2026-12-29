--!strict

const BossManners = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/BossSystem/SystemPackage/BossManners"
)
const BossPuppet = require("./BossPuppet")
const BossVoiceClientService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/BossSystem/SystemPackage/BossVoiceClientService"
)
const BurstClientService = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/EffectsSystem/SystemPackage/BurstClientService"
)
const EndingRoad = require("./EndingRoad")
const EndingTypes = require("./EndingTypes")
const HillLayout = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/HillSystem/SystemPackage/HillLayout"
)
const Shapes = require("@game/ServerScriptService/Modules/Utilities/Shapes")
const TruckPuppet = require("./TruckPuppet")
const playSound = require("@game/ServerScriptService/Modules/Utilities/playSound")

const BOSS_SIZE = 0.62
const BLAST_AT = 2
const CRASH_AT = 3.4
const DROP_AT = 4.1 -- the boss, out of the sky
const LAND_AT = 5
const REACH_AT = 6.4 -- one last time, for the truck
const GIVE_UP_AT = 8
const SCENE_SECONDS = 12.6
const SMOKE_GAP = 0.4
const DROP_HEIGHT = 190
const TOSS_HEIGHT = 24
const LYING = 11 -- how high its middle is on its back, in the units of a boss
const SOOT = Color3.fromRGB(44, 38, 42)
const FIRE = {
	Color3.fromRGB(255, 176, 72),
	Color3.fromRGB(255, 104, 62),
	Color3.fromRGB(255, 226, 140),
}

local Module = {}

local function burn(model: Model)
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.Color = part.Color:Lerp(SOOT, 0.8)
			if part.Material == Enum.Material.Neon then
				part.Material = Enum.Material.SmoothPlastic
			end
		elseif part:IsA("Decal") then
			part.Color3 = part.Color3:Lerp(SOOT, 0.8)
		elseif part:IsA("Light") then
			part.Enabled = false
		end
	end
end

local function getShots(truckSpot: Vector3, bossSpot: Vector3, toHead: number): { any }
	local middle = truckSpot:Lerp(bossSpot, 0.5)
	return {
		{
			Seconds = BLAST_AT - 0.3,
			FieldOfView = 56,
			From = {
				Eye = truckSpot + Vector3.new(12, 6, 26),
				Target = truckSpot + Vector3.yAxis * 5,
			},
			To = { Eye = truckSpot + Vector3.new(8, 5, 21), Target = truckSpot + Vector3.yAxis * 5 },
		},
		{
			Seconds = LAND_AT + 0.9 - BLAST_AT + 0.3,
			FieldOfView = 70,
			From = { Eye = middle + Vector3.new(4, 5, 62), Target = middle + Vector3.yAxis * 14 },
			To = { Eye = middle + Vector3.new(0, 7, 56), Target = middle + Vector3.yAxis * 12 },
		},
		-- Down over its face.
		{
			Seconds = GIVE_UP_AT + 0.5 - LAND_AT - 0.9,
			FieldOfView = 60,
			From = {
				Eye = bossSpot + Vector3.new(-12, 34, toHead + 20),
				Target = bossSpot + Vector3.new(0, 4, toHead - 5),
			},
			To = {
				Eye = bossSpot + Vector3.new(-6, 29, toHead + 16),
				Target = bossSpot + Vector3.new(0, 4, toHead - 2),
			},
		},
		{
			Seconds = SCENE_SECONDS - GIVE_UP_AT - 0.5,
			FieldOfView = 64,
			From = { Eye = middle + Vector3.new(0, 44, 44), Target = middle + Vector3.zAxis * 6 },
			To = { Eye = middle + Vector3.new(0, 74, 40), Target = middle + Vector3.zAxis * 6 },
		},
	}
end

--[[
	The truck blows up, and its boss drops out of the sky beside it with crosses for
	eyes.
]]
function Module.build(stage: EndingTypes.Stage): EndingTypes.Scene
	local goal = HillLayout.GoalPosition
	local floor = Vector3.new(goal.X, EndingRoad.findGround(goal), goal.Z)
	local truckSpot = floor - Vector3.xAxis * 20
	local bossSpot = floor + Vector3.new(20, 0, -14)
	local truck = TruckPuppet.build(1, stage.Folder)
	local boss = BossPuppet.build(BOSS_SIZE, stage.Folder)
	local rig = boss.Look.Rig
	local shadow = Shapes.column("Shadow", 1, 0.1, CFrame.new(bossSpot), Color3.new(), {
		Transparency = 1,
	})
	shadow.Parent = stage.Folder
	local glow = Instance.new("PointLight")
	glow.Color = FIRE[1]
	glow.Range = 40
	glow.Brightness = 0
	glow.Parent = truck.Model.PrimaryPart
	local smokeAt = 0
	local last = 0

	local cues: { { At: number, Run: () -> () } } = {
		{
			At = BLAST_AT,
			Run = function()
				burn(truck.Model)
				glow.Brightness = 5
				stage.Flash(0.12)
				stage.Shake(1.6)
				playSound("Boom", truckSpot)
				BurstClientService:Pop(truckSpot + Vector3.yAxis * 5, FIRE, 30, 34)
				BurstClientService:Smoke(truckSpot + Vector3.yAxis * 6, 20)
				BurstClientService:Word(truckSpot + Vector3.yAxis * 16, "KABOOM!", FIRE[1], 3)
			end,
		},
		{
			At = CRASH_AT,
			Run = function()
				stage.Shake(0.8)
				playSound("ConeCrash", truckSpot)
				BurstClientService:Smoke(truckSpot + Vector3.yAxis * 2, 12)
			end,
		},
		{
			At = LAND_AT,
			Run = function()
				BossPuppet.crossEyes(boss)
				stage.Flash(0.12)
				stage.Shake(2)
				playSound("BossSlam", bossSpot)
				BurstClientService:Smoke(bossSpot + Vector3.new(0, 3, 12), 24)
				BurstClientService:Pop(bossSpot + Vector3.new(0, 4, 12), boss.Look.Scoops, 26, 30)
			end,
		},
		{
			At = GIVE_UP_AT,
			Run = function()
				stage.Shake(0.3)
				BossVoiceClientService:SayMoment("Defeat", bossSpot)
			end,
		},
	}

	return {
		Shots = getShots(truckSpot, bossSpot, (rig.Leg + rig.Neck.Y) * boss.Scale),
		Title = "DEFEAT",
		TitleAt = GIVE_UP_AT,
		TitleSeconds = 3.4,
		Voice = "Defeat!",
		VoiceAt = GIVE_UP_AT,
		Update = function(time, deltaTime)
			for _, cue in cues do
				if last < cue.At and time >= cue.At then
					cue.Run()
				end
			end
			last = time

			local pose = CFrame.Angles(0, math.pi + 0.5, 0)
			if time < BLAST_AT then
				local rattle = (time / BLAST_AT) ^ 2
				pose *= CFrame.new(math.sin(time * 70) * 0.25 * rattle, 0, 0) * CFrame.Angles(
					0,
					0,
					math.sin(time * 55) * 0.07 * rattle
				)
			else
				-- Over once in the air, and down on its roof.
				local share = math.clamp((time - BLAST_AT) / (CRASH_AT - BLAST_AT), 0, 1)
				local height = 4 * TOSS_HEIGHT * share * (1 - share)
				pose = CFrame.new(0, height, 0)
					* pose
					* CFrame.Angles(0, 0, share * math.pi * 3 + math.sin(share * math.pi) * 0.4)
			end
			truck.Model:PivotTo(CFrame.new(truckSpot + Vector3.yAxis * truck.Lift) * pose)
			if time - smokeAt > SMOKE_GAP then
				smokeAt = time
				local reach = if time < BLAST_AT then 4 else 6
				BurstClientService:Smoke(
					truckSpot + Vector3.new(math.sin(time * 9) * 3, 11, 0),
					reach
				)
			end

			local wanted = BossManners.getPlain(rig, 0)
			local spread = rig.Shoulder + Vector3.new(24, 4, -2)
			wanted.Haste = 14
			wanted.LeftFoot += Vector3.new(8, 0, 0)
			wanted.RightFoot += Vector3.new(8, 0, 0)
			wanted.Left = spread
			wanted.Right = spread
			wanted.Roar = 0.8
			local height = 0
			if time < LAND_AT then
				local share = math.clamp((time - DROP_AT) / (LAND_AT - DROP_AT), 0, 1)
				height = DROP_HEIGHT * (1 - share * share)
				wanted.Left += Vector3.yAxis * math.sin(time * 26) * 12
				wanted.Right -= Vector3.yAxis * math.sin(time * 26) * 12
				shadow.Transparency = 1 - share * 0.55
				shadow.Size = Vector3.new(0.1, share * 34, share * 34)
				shadow.CFrame = CFrame.new(bossSpot + Vector3.new(0, 0.3, 14))
					* CFrame.Angles(0, 0, math.pi / 2)
			else
				shadow.Transparency = 1
				-- One bounce.
				local bounce = math.clamp((time - LAND_AT) / 0.5, 0, 1)
				height = 4 * 5 * bounce * (1 - bounce)
				if time > REACH_AT and time < GIVE_UP_AT then
					local shiver = math.sin(time * 40) * 1.2
					wanted.Haste = 5
					wanted.Left = rig.Shoulder + Vector3.new(4 + shiver, 6, -34)
					wanted.Roar = 0.4
				elseif time >= GIVE_UP_AT then
					wanted.Haste = 9
					wanted.Tilt = 0.25
					wanted.Roar = 0.55
				end
			end
			local lying = CFrame.new(bossSpot + Vector3.yAxis * (height + LYING * boss.Scale))
				* CFrame.Angles(math.pi / 2, 0, 0)
			BossPuppet.pose(boss, wanted, lying, deltaTime)
		end,
	}
end

return Module
