--!strict

const ReplicatedStorage = game:GetService("ReplicatedStorage")
const SoundService = game:GetService("SoundService")
const TweenService = game:GetService("TweenService")

const BurstClientService = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/EffectsSystem/SystemPackage/BurstClientService"
)
const CrowdClientService = require("../SystemPackage/CrowdClientService")
const EndingRoad = require("./EndingRoad")
const EndingTypes = require("./EndingTypes")
const GoldenScoopBuilder = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/BossSystem/SystemPackage/GoldenScoopBuilder"
)
const HillLayout = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/HillSystem/SystemPackage/HillLayout"
)
const RunnerCast = require("./RunnerCast")
const Shapes = require("@game/ServerScriptService/Modules/Utilities/Shapes")
const ShotClientService = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/IntroSystem/SystemPackage/ShotClientService"
)
const loopSound = require("@game/ServerScriptService/Modules/Utilities/loopSound")

type Shot = ShotClientService.Shot
type Marcher = {
	Model: Model,
	Offset: Vector3,
	Height: number,
	Shoulder: Instance?, -- the joint of the arm it waves with
}

const MARCH_SECONDS = 12.6
const MARCH_SPEED = 8
const MARCH_FROM = 4 -- studs down the road from the castle gate
const CROWD_SIZE = 52
const CROWD_GAP = 5.4
const CONFETTI_GAP = 0.5
const WALK_ANIMATION = "rbxassetid://507777826"
const HOLD_ANIMATION = "rbxassetid://507768375"
const WAVE_SPEED = 9

local Module = {}

local function giveScoop(model: Model)
	local hand = model:FindFirstChild("RightHand")
	if not hand or not hand:IsA("BasePart") then
		return
	end
	local scoop = GoldenScoopBuilder.build(0.62, true)
	local grip = scoop.PrimaryPart :: BasePart
	-- Held out in front, the hand points forward, so this turns the scoop upright.
	scoop:PivotTo(hand.CFrame * CFrame.new(0, -0.3, -0.5) * CFrame.Angles(-math.pi / 2, 0, 0))
	Shapes.weld(grip, hand)
	scoop.Parent = model
	local sparkle = Instance.new("PointLight")
	sparkle.Color = Color3.fromRGB(255, 214, 96)
	sparkle.Range = 12
	sparkle.Parent = grip
end

local function gatherMarchers(folder: Instance): { Marcher }
	local marchers: { Marcher } = {}
	local others = 0
	for _, character in workspace:GetChildren() do
		if not character:IsA("Model") or not character:GetAttribute("IsRunner") then
			continue
		end
		local isHolder = character:GetAttribute("HasGoldenScoop") == true
		local model = RunnerCast.copy(character)
		if not model then
			continue
		end
		model.Parent = folder
		RunnerCast.playTrack(model, WALK_ANIMATION, Enum.AnimationPriority.Movement)
		local offset = Vector3.zero
		if isHolder then
			RunnerCast.playTrack(model, HOLD_ANIMATION, Enum.AnimationPriority.Action)
			giveScoop(model)
		else
			others += 1
			local side = if others % 2 == 0 then 1 else -1
			offset = Vector3.new(side * 5, 0, -2 - 5 * ((others - 1) // 2))
		end
		table.insert(marchers, {
			Model = model,
			Offset = offset,
			Height = RunnerCast.getHeight(model),
			Shoulder = if isHolder then nil else model:FindFirstChild("RightShoulder", true),
		})
	end
	return marchers
end

-- An emote would stop their legs, so the wave goes on top of the walk.
local function wave(marchers: { Marcher }, time: number)
	for index, marcher in marchers do
		if marcher.Shoulder then
			local swing = math.sin(time * WAVE_SPEED + index * 1.7) * 0.35
			(marcher.Shoulder :: any).Transform = CFrame.Angles(math.rad(168), 0, 0.3 + swing)
		end
	end
end

local function fillCrowd(stage: Instance)
	local spots: { CFrame } = {}
	local edge = math.min(HillLayout.getRampWidth() / 2 - 4, 19)
	for index = 0, CROWD_SIZE - 1 do
		local side = if index % 2 == 0 then 1 else -1
		local row = (index // 2) % 2
		local down = (index // 2) * CROWD_GAP / 1.4 + 6
		local spot = EndingRoad.get(side * (edge - 5 + row * 4.4), down)
		local ground = Vector3.new(spot.X, EndingRoad.findGround(spot), spot.Z)
		-- Turned a little uphill, toward whoever is coming.
		table.insert(spots, CFrame.lookAlong(ground, Vector3.new(-side, 0, -0.45)))
	end
	CrowdClientService:Fill(spots, stage)
end

local function getShots(): { Shot }
	local function at(across: number, height: number, down: number): Vector3
		return EndingRoad.get(across, down) + Vector3.yAxis * height
	end
	return {
		-- Out of the gate, with the castle behind them.
		{
			Seconds = 4.2,
			FieldOfView = 60,
			From = { Eye = at(5, 4, 24), Target = at(0, 6, 4) },
			To = { Eye = at(-5, 6, 62), Target = at(0, 6, 34) },
		},
		-- From behind the crowd on one side.
		{
			Seconds = 3.9,
			FieldOfView = 55,
			From = { Eye = at(24, 9, 52), Target = at(0, 3, 40) },
			To = { Eye = at(22, 9, 84), Target = at(0, 3, 68) },
		},
		-- Up and away over everybody, back at the castle on its hill.
		{
			Seconds = MARCH_SECONDS - 4.2 - 3.9,
			FieldOfView = 66,
			From = { Eye = at(0, 9, 104), Target = at(0, 5, 76) },
			To = { Eye = at(0, 34, 138), Target = at(0, 14, 60) },
		},
	}
end

--[[
	The runners march down from the castle with the prize, through a cheering crowd.
]]
function Module.build(stage: EndingTypes.Stage): EndingTypes.Scene
	local marchers = gatherMarchers(stage.Folder)
	fillCrowd(stage.Folder)
	local cheer = loopSound("Crowd", SoundService)
	local confettiAt = 0
	local holder = ReplicatedStorage.RoundState:GetAttribute("ScoopHolder")
	return {
		Shots = getShots(),
		Title = "VICTORY!",
		TitleAt = 0,
		TitleSeconds = 3.6,
		Voice = "Victory!",
		VoiceAt = 0,
		Caption = if typeof(holder) == "string" then `{holder} stole the Golden Scoop!` else nil,
		Update = function(time)
			local down = MARCH_FROM + time * MARCH_SPEED
			for _, marcher in marchers do
				local spot = EndingRoad.get(marcher.Offset.X, down + marcher.Offset.Z)
				local height = EndingRoad.findGround(spot) + marcher.Height
				marcher.Model:PivotTo(
					CFrame.lookAlong(Vector3.new(spot.X, height, spot.Z), Vector3.zAxis)
				)
			end
			if time - confettiAt > CONFETTI_GAP then
				confettiAt = time
				for _, side in { -1, 1 } do
					BurstClientService:Confetti(
						EndingRoad.get(side * 11, down + 6) + Vector3.yAxis * 5,
						if stage.IsStill then 5 else 12
					)
				end
			end
		end,
		Pose = function(time)
			wave(marchers, time)
		end,
		Stop = function()
			CrowdClientService:Clear()
			TweenService:Create(cheer, TweenInfo.new(1), { Volume = 0 }):Play()
			task.delay(1, function()
				cheer:Destroy()
			end)
		end,
	}
end

return Module
