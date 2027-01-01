--!strict

--[[
	The box, the prize, and the sounds of one opening, either in the world or in a view.
]]

const Debris = game:GetService("Debris")
const SoundService = game:GetService("SoundService")

const BoxPoser = require("../BoxPoser")
const BoxScene = require("../BoxScene")
const MysteryBoxModel = require("../MysteryBoxModel")

export type Prize = {
	Name: string,
	Line: string, -- such as how rare it is
	Color: Color3,
	Grade: number, -- from 1 for the most common prize up
	Build: () -> Model?,
}
export type Stage = {
	Parent: Instance,
	Height: number, -- of the avatar's middle above the floor
	Box: MysteryBoxModel.Box,
	Prize: Prize,
	PrizeModel: Model?,
	PrizeSize: number,
	HasEffects: boolean, -- lights, particles, and sound from the box itself
	NextCue: number,
}
type SoundEntry = { Id: string, Volume: number, From: number?, To: number?, Farthest: number }
type Cue = { At: number, Sound: string }

const SPARKLE = "rbxasset://textures/particles/sparkles_main.dds"
const GOLD = Color3.fromRGB(255, 214, 90)
const PRIZE_WIDTH = 1.9
const PRIZE_HEIGHT = 2.1
const SOUND_SECONDS = 4
const NEAREST_SOUND = 12
-- In the corner the same sounds come along with a game's own.
const POCKET_SHARE = 0.6
-- Made for Ice Cream Man by its tools/sounds, all in one file of the group's.
const TOY_SOUNDS = "rbxassetid://93299439280961"
const SOUNDS: { [string]: SoundEntry } = {
	Pop = { Id = TOY_SOUNDS, Volume = 0.61, From = 3.881, To = 4.072, Farthest = 120 },
	Land = { Id = TOY_SOUNDS, Volume = 0.27, From = 0.806, To = 1.029, Farthest = 100 },
	Squeak = { Id = TOY_SOUNDS, Volume = 0.17, From = 6.25, To = 6.46, Farthest = 120 },
	Rustle = { Id = TOY_SOUNDS, Volume = 0.29, From = 26.486, To = 27.368, Farthest = 120 },
	Twinkle = { Id = TOY_SOUNDS, Volume = 0.29, From = 25.244, To = 26.366, Farthest = 160 },
	-- From Roblox's licensed library.
	Boing = { Id = "rbxassetid://9113864076", Volume = 0.18, Farthest = 45 },
}
const CUES: { Cue } = {
	{ At = 0, Sound = "Pop" },
	{ At = BoxScene.LandSeconds, Sound = "Land" },
	{ At = BoxScene.OpenSeconds, Sound = "Squeak" },
	{ At = BoxScene.DigSeconds, Sound = "Rustle" },
	{ At = BoxScene.DigSeconds + 0.6, Sound = "Rustle" },
	{ At = BoxScene.FallSeconds, Sound = "Boing" },
	{ At = BoxScene.FallSeconds + 0.4, Sound = "Rustle" },
	{ At = BoxScene.PullSeconds, Sound = "Pop" },
	{ At = BoxScene.RevealSeconds, Sound = "Twinkle" },
}
-- Where the hands of an avatar without R15 joints would be.
const NO_HANDS: { [string]: CFrame } = {
	RightHand = CFrame.new(1.3, 2.4, 0),
	LeftHand = CFrame.new(-1.3, 2.4, 0),
}
const NO_SIZES: { [string]: Vector3 } = { RightHand = Vector3.one, LeftHand = Vector3.one }

local Module = {}

local function playSound(stage: Stage, name: string)
	local entry = SOUNDS[name]
	local sound = Instance.new("Sound")
	sound.SoundId = entry.Id
	sound.Volume = entry.Volume * (if stage.HasEffects then 1 else POCKET_SHARE)
	sound.RollOffMinDistance = NEAREST_SOUND
	sound.RollOffMaxDistance = entry.Farthest
	if entry.From and entry.To then
		sound.PlaybackRegionsEnabled = true
		sound.PlaybackRegion = NumberRange.new(entry.From, entry.To)
	end
	if stage.HasEffects then
		-- The box may be gone before its last sound is over.
		local spot = Instance.new("Attachment")
		spot.Position = stage.Box.Glow.Position
		spot.Parent = workspace.Terrain
		sound.Parent = spot
		Debris:AddItem(spot, SOUND_SECONDS)
	else
		sound.Parent = SoundService
		Debris:AddItem(sound, SOUND_SECONDS)
	end
	sound:Play()
end

local function addSparkles(parent: BasePart, color: Color3, rate: number, size: number)
	local sparkles = Instance.new("ParticleEmitter")
	sparkles.Texture = SPARKLE
	sparkles.Color = ColorSequence.new(color)
	sparkles.LightEmission = 0.7
	sparkles.Rate = rate
	sparkles.Lifetime = NumberRange.new(0.5, 1.1)
	sparkles.Speed = NumberRange.new(2, 5)
	sparkles.SpreadAngle = Vector2.new(180, 180)
	sparkles.Size = NumberSequence.new(size, 0)
	sparkles.Parent = parent
end

local function addLight(parent: BasePart, color: Color3, brightness: number, range: number)
	local light = Instance.new("PointLight")
	light.Color = color
	light.Brightness = brightness
	light.Range = range
	light.Parent = parent
end

--[[
	Builds the prize around the middle of its bottom, small enough for two hands.
]]
local function buildPrize(stage: Stage): Model?
	local model = stage.Prize.Build()
	if not model then
		return nil
	end
	local first: BasePart? = nil
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.Anchored = true
			part.CanCollide = false
			part.CanQuery = false
			part.CanTouch = false
			first = first or part
		end
	end
	local center, size = model:GetBoundingBox()
	model.PrimaryPart = nil
	model.WorldPivot = CFrame.new(center.Position - Vector3.yAxis * size.Y / 2)
		* model:GetPivot().Rotation
	stage.PrizeSize = math.min(PRIZE_WIDTH / math.max(size.X, size.Z), PRIZE_HEIGHT / size.Y)
		* model:GetScale()
		* stage.Height
		/ 3
	if first and stage.HasEffects then
		local grade = stage.Prize.Grade
		addSparkles(first, stage.Prize.Color, 10 + grade * 9, 0.35 + grade * 0.06)
		addLight(first, stage.Prize.Color, 0.5 + grade * 0.1, 8 + grade)
	end
	return model
end

function Module.create(parent: Instance, height: number, prize: Prize, hasEffects: boolean): Stage
	local stage: Stage = {
		Parent = parent,
		Height = height,
		Box = MysteryBoxModel.build(BoxScene.getBoxScale(height)),
		Prize = prize,
		PrizeModel = nil,
		PrizeSize = 1,
		HasEffects = hasEffects,
		NextCue = 1,
	}
	return stage
end

--[[
	Moves the box and the prize to where they are at a time, around a base: the middle of
	the avatar. Solved says where its hands are.
]]
function Module.update(
	stage: Stage,
	seconds: number,
	base: CFrame,
	rig: BoxPoser.Rig?,
	solved: BoxPoser.Solved?
)
	local spot, lid = BoxScene.getBox(seconds, stage.Height)
	MysteryBoxModel.place(stage.Box, base * spot, lid)
	stage.Box.Model.Parent = stage.Parent
	while CUES[stage.NextCue] and seconds >= CUES[stage.NextCue].At do
		local cue = CUES[stage.NextCue]
		stage.NextCue += 1
		playSound(stage, cue.Sound)
		if cue.Sound == "Squeak" and stage.HasEffects then
			addLight(stage.Box.Glow, GOLD, 1.2, 7)
			addSparkles(stage.Box.Glow, GOLD, 14, 0.4)
		end
	end
	local place = BoxScene.getPrize(
		seconds,
		stage.Height,
		if solved then solved.Parts else NO_HANDS,
		if rig then rig.Sizes else NO_SIZES
	)
	if not place then
		return
	end
	local model = stage.PrizeModel
	if not model then
		model = buildPrize(stage)
		stage.PrizeModel = model
	end
	if model then
		model:ScaleTo(stage.PrizeSize * BoxScene.getPrizeScale(seconds))
		model:PivotTo(base * place)
		model.Parent = stage.Parent
	end
end

function Module.destroy(stage: Stage)
	if stage.HasEffects then
		playSound(stage, "Pop")
	end
	stage.Box.Model:Destroy()
	if stage.PrizeModel then
		stage.PrizeModel:Destroy()
	end
end

return Module
