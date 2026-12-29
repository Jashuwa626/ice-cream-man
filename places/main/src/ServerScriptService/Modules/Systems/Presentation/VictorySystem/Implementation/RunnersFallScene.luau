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
const RunnerCast = require("./RunnerCast")
const Shapes = require("@game/ServerScriptService/Modules/Utilities/Shapes")
const playSound = require("@game/ServerScriptService/Modules/Utilities/playSound")

type Victim = {
	Model: Model,
	Spot: Vector3,
	Height: number,
	HitAt: number,
	IsHit: boolean,
	HasLanded: boolean,
}

const WIND_UP_AT = 2.2
const SLASH_AT = 4
const SLASH_SECONDS = 0.4
const FALL_SECONDS = 0.85
const TITLE_AT = 6.4
const GLOAT_AT = 8.6
const SCENE_SECONDS = 12.6
const RUNNERS_BACK = 50 -- studs into the castle
const GAP = 6
const MOST_IN_ROW = 6
const BLADE_PIECES = 17
const BLADE_REACH = 30
const WHITE = Color3.new(1, 1, 1)

local Module = {}

local function castVictims(stage: EndingTypes.Stage): { Victim }
	local victims: { Victim } = {}
	local count = #stage.Runners
	for index, model in stage.Runners do
		local row = (index - 1) // MOST_IN_ROW
		local inRow = math.min(count - row * MOST_IN_ROW, MOST_IN_ROW)
		local across = ((index - 1) % MOST_IN_ROW - (inRow - 1) / 2) * GAP
		local spot = HillLayout.CrestPosition + Vector3.new(across, 0, row * 6 - RUNNERS_BACK)
		spot = Vector3.new(spot.X, EndingRoad.findGround(spot), spot.Z)
		model.Parent = stage.Folder
		table.insert(victims, {
			Model = model,
			Spot = spot,
			Height = RunnerCast.getHeight(model),
			HitAt = SLASH_AT + SLASH_SECONDS * 0.7 + (across + 15) / 30 * 0.3 + row * 0.1,
			IsHit = false,
			HasLanded = false,
		})
	end
	return victims
end

local function poseVictim(victim: Victim, time: number)
	local fall = math.clamp((time - victim.HitAt) / FALL_SECONDS, 0, 1)
	-- They back off a little as it winds up.
	local dread = math.clamp((time - WIND_UP_AT) / 1.2, 0, 1)
	local back = dread * 1.5 + fall * 7
	local lift = 4 * 5 * fall * (1 - fall)
	-- On its back, the middle of a body is only as high as it is thick.
	local height = victim.Height + (0.9 - victim.Height) * fall * fall + lift
	victim.Model:PivotTo(
		CFrame.lookAlong(victim.Spot + Vector3.new(0, height, back), -Vector3.zAxis)
			* CFrame.Angles(fall * math.pi / 2, 0, 0)
	)
end

local function poseLimbs(victim: Victim, time: number, index: number)
	local model = victim.Model
	local since = time - victim.HitAt
	if since < 0 then
		-- Hands up in front, shaking.
		local shake = math.sin(time * 34 + index * 2) * 0.06
		local guard = 0.4 + math.clamp((time - WIND_UP_AT) / 0.8, 0, 1) * 1.1
		RunnerCast.turnJoint(model, "RightShoulder", CFrame.Angles(guard + shake, 0, 0.15))
		RunnerCast.turnJoint(model, "LeftShoulder", CFrame.Angles(guard - shake, 0, -0.15))
		RunnerCast.turnJoint(model, "RightElbow", CFrame.Angles(0.9, 0, 0))
		RunnerCast.turnJoint(model, "LeftElbow", CFrame.Angles(0.9, 0, 0))
		RunnerCast.turnJoint(model, "Neck", CFrame.Angles(0.25, 0, shake))
		return
	end
	-- Flung out, and then flat on the floor like a star.
	local flail = math.max(1 - since / FALL_SECONDS, 0) * math.sin(since * 26 + index)
	RunnerCast.turnJoint(model, "RightShoulder", CFrame.Angles(flail, 0, 1.35))
	RunnerCast.turnJoint(model, "LeftShoulder", CFrame.Angles(-flail, 0, -1.35))
	RunnerCast.turnJoint(model, "RightElbow", CFrame.Angles(0.15, 0, 0))
	RunnerCast.turnJoint(model, "LeftElbow", CFrame.Angles(0.15, 0, 0))
	RunnerCast.turnJoint(model, "RightHip", CFrame.Angles(flail * 0.6, 0, 0.35))
	RunnerCast.turnJoint(model, "LeftHip", CFrame.Angles(-flail * 0.6, 0, -0.35))
	RunnerCast.turnJoint(model, "Neck", CFrame.identity)
end

-- A bright crescent that flies off the boss's claws.
local function buildBlade(color: Color3, folder: Instance): { BasePart }
	local pieces: { BasePart } = {}
	for index = 0, BLADE_PIECES - 1 do
		local share = index / (BLADE_PIECES - 1) * 2 - 1
		local width = 5.5 * (1 - share * share) + 0.4
		local piece = Shapes.block(
			"Blade",
			Vector3.new(BLADE_REACH * 2 / BLADE_PIECES + 1, 0.4, width),
			CFrame.identity,
			color:Lerp(WHITE, 0.55 * (1 - math.abs(share))),
			{ Material = Enum.Material.Neon, Transparency = 1 }
		)
		piece.CastShadow = false
		piece.Parent = folder
		table.insert(pieces, piece)
	end
	return pieces
end

local function moveBlade(blade: { BasePart }, from: Vector3, time: number)
	local share = (time - SLASH_AT) / SLASH_SECONDS
	local isShown = share > 0 and share < 1.6
	for index, piece in blade do
		piece.Transparency = if isShown then math.clamp(share - 0.6, 0, 1) else 1
		if isShown then
			local across = (index - 1) / (BLADE_PIECES - 1) * 2 - 1
			local curve = -9 * across * across
			local spot = from
				+ Vector3.new(across * BLADE_REACH, 3.4 + across * 2, share * 62 + curve)
			piece.CFrame = CFrame.new(spot) * CFrame.Angles(0, across * 0.55, across * 0.05)
		end
	end
end

local function getShots(line: Vector3, bossSpot: Vector3, bossHeight: number): { any }
	return {
		-- From behind them, up at it.
		{
			Seconds = WIND_UP_AT,
			FieldOfView = 62,
			From = {
				Eye = line + Vector3.new(7, 4, 17),
				Target = bossSpot + Vector3.yAxis * bossHeight * 0.55,
			},
			To = {
				Eye = line + Vector3.new(4, 3, 13),
				Target = bossSpot + Vector3.yAxis * bossHeight * 0.6,
			},
		},
		{
			Seconds = SLASH_AT - WIND_UP_AT - 0.1,
			FieldOfView = 50,
			From = {
				Eye = bossSpot + Vector3.new(-8, bossHeight * 0.45, bossHeight * 1.35),
				Target = bossSpot + Vector3.yAxis * bossHeight * 0.72,
			},
			To = {
				Eye = bossSpot + Vector3.new(-5, bossHeight * 0.5, bossHeight * 1.05),
				Target = bossSpot + Vector3.yAxis * bossHeight * 0.76,
			},
		},
		-- Their faces, as it comes at them.
		{
			Seconds = TITLE_AT - SLASH_AT + 0.1,
			FieldOfView = 58,
			From = { Eye = line + Vector3.new(-13, 5, -13), Target = line + Vector3.new(0, 3, 2) },
			To = { Eye = line + Vector3.new(-12, 8, -9), Target = line + Vector3.new(0, 1, 6) },
		},
		-- Straight down at them.
		{
			Seconds = GLOAT_AT - TITLE_AT,
			FieldOfView = 56,
			From = { Eye = line + Vector3.new(0, 19, 1), Target = line + Vector3.new(0, 0, 7) },
			To = { Eye = line + Vector3.new(0, 34, 0), Target = line + Vector3.new(0, 0, 7) },
		},
		-- And the winner of the day.
		{
			Seconds = SCENE_SECONDS - GLOAT_AT,
			FieldOfView = 54,
			From = {
				Eye = bossSpot + Vector3.new(16, bossHeight * 0.42, bossHeight * 1.3),
				Target = bossSpot + Vector3.yAxis * bossHeight * 0.62,
			},
			To = {
				Eye = bossSpot + Vector3.new(7, bossHeight * 0.5, bossHeight * 1.12),
				Target = bossSpot + Vector3.yAxis * bossHeight * 0.66,
			},
		},
	}
end

--[[
	The boss cuts through every runner of the round with one last attack, and they
	fall on their backs with crosses for eyes.
]]
function Module.build(stage: EndingTypes.Stage): EndingTypes.Scene
	local victims = castVictims(stage)
	local boss = BossPuppet.build(1, stage.Folder)
	local rig = boss.Look.Rig
	local middle = HillLayout.BossMiddle
	local bossSpot = Vector3.new(middle.X, EndingRoad.findGround(middle), middle.Z)
	local line = HillLayout.CrestPosition - Vector3.zAxis * RUNNERS_BACK
	line = Vector3.new(line.X, EndingRoad.findGround(line), line.Z)
	local bossHeight = (rig.Leg + rig.Neck.Y + 20) * boss.Scale
	local blade = buildBlade(boss.Look.Scoops[3], stage.Folder)
	local last = 0
	return {
		Shots = getShots(line, bossSpot, bossHeight),
		Title = "DEFEAT",
		TitleAt = TITLE_AT + 0.2,
		TitleSeconds = 3.8,
		Voice = "Defeat!",
		VoiceAt = TITLE_AT + 0.2,
		Update = function(time, deltaTime)
			local function isNow(moment: number): boolean
				return last < moment and time >= moment
			end
			if isNow(WIND_UP_AT) then
				BossVoiceClientService:SayMoment("Laugh", bossSpot)
				stage.Shake(0.6)
			elseif isNow(SLASH_AT) then
				playSound("BossSlam", line)
				stage.Shake(1.2)
			elseif isNow(SLASH_AT + SLASH_SECONDS * 0.7) then
				stage.Flash(0.14)
			elseif isNow(GLOAT_AT) then
				BossVoiceClientService:SayMoment("Win", bossSpot)
			end
			last = time

			for _, victim in victims do
				poseVictim(victim, time)
				if not victim.IsHit and time >= victim.HitAt then
					victim.IsHit = true
					RunnerCast.crossEyes(victim.Model)
					BurstClientService:Pop(
						victim.Spot + Vector3.new(0, 3, 1),
						{ WHITE, boss.Look.Scoops[3] },
						8,
						8
					)
				elseif not victim.HasLanded and time >= victim.HitAt + FALL_SECONDS then
					victim.HasLanded = true
					stage.Shake(0.25)
					playSound("Pop", victim.Spot)
				end
			end
			moveBlade(blade, bossSpot + Vector3.zAxis * 8, time)

			local wanted = BossManners.getPlain(rig, time)
			wanted.LeftFoot += Vector3.new(5, 0, 0)
			wanted.RightFoot += Vector3.new(5, 0, 0)
			if time < WIND_UP_AT then
				wanted.Lean = Vector3.new(-0.08, 0, 0)
				wanted.Nod = -0.2
			elseif time < SLASH_AT then
				-- An arm all the way back, with a laugh.
				wanted.Haste = 7
				wanted.Lean = Vector3.new(0.1, -0.5, 0)
				wanted.Right = rig.Shoulder + Vector3.new(26, 22, 8)
				wanted.Left = rig.Shoulder + Vector3.new(6, -8, -24)
				wanted.Roar = 0.7 + math.sin(time * 18) * 0.3
				wanted.Nod = 0.12
			elseif time >= GLOAT_AT - 0.4 then
				BossManners.get(rig.Stance).Win(wanted, rig, time - GLOAT_AT + 0.4)
			else
				-- Right across its body.
				wanted.Haste = 26
				wanted.Lean = Vector3.new(-0.2, 0.7, 0)
				wanted.Right = Vector3.new(-14, rig.Shoulder.Y - 8, -34)
				wanted.Left = rig.Shoulder + Vector3.new(16, -4, 10)
				wanted.Roar = 1
				wanted.Nod = -0.1
			end
			BossPuppet.pose(
				boss,
				wanted,
				CFrame.new(bossSpot) * CFrame.Angles(0, math.pi, 0),
				deltaTime
			)
		end,
		Pose = function(time)
			for index, victim in victims do
				poseLimbs(victim, time, index)
			end
		end,
	}
end

return Module
