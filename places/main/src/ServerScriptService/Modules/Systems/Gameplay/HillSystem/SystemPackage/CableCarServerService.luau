--!strict

const RunService = game:GetService("RunService")

const HillLayout = require("./HillLayout")
const Shapes = require("@game/ServerScriptService/Modules/Utilities/Shapes")
const Trim = require("@game/ServerScriptService/Modules/Utilities/Trim")

type Car = {
	Model: Model,
	Slide: PrismaticConstraint,
	Bell: Sound,
	Heading: number,
	WaitUntil: number,
}

-- Slower than a runner, so it is easy to step around or walk beside.
const SPEED = 9
-- Enough to beat gravity on the slope with some left over to pull away.
const MOTOR_ACCELERATION = 80
const STOP_SECONDS = 3
const DING_GAP = 0.35
const LENGTH = 17
const WIDTH = 7.4
const DECK_HEIGHT = 1.5 -- the middle of the deck above the road
const ROOF_HEIGHT = 8.4 -- above the deck
const DECK_DENSITY = 8

const RED = Color3.fromRGB(132, 50, 46)
const CREAM = Color3.fromRGB(222, 206, 172)
const BLUE = Color3.fromRGB(46, 68, 98)
const GOLD = Color3.fromRGB(176, 142, 82)
const DARK = Color3.fromRGB(48, 46, 50)
const WOOD = Color3.fromRGB(132, 98, 70)
const GLASS = Color3.fromRGB(88, 110, 124)
const LAMP = Color3.fromRGB(255, 236, 170)

local Module = {}

local car: Car? = nil

local function dress(model: Model, deck: Part)
	local function finish(part: Part)
		part.Anchored = false
		part.Massless = true
		Shapes.weld(part, deck)
		part.Parent = model
	end
	local function addBlock(position: Vector3, size: Vector3, color: Color3): Part
		local part = Shapes.block("Car", size, deck.CFrame * CFrame.new(position), color)
		finish(part)
		return part
	end

	-- The closed middle, and an open platform at each end to ride on.
	local cabin = addBlock(Vector3.new(0, 3.9, 0), Vector3.new(5, 6.8, 7), RED)
	cabin.CanCollide = true
	addBlock(Vector3.new(0, 1.2, 0), Vector3.new(5.3, 1, 7.2), CREAM)
	addBlock(Vector3.new(0, 5, 0), Vector3.new(5.2, 2.8, 5.8), GLASS)
	for _, z in { -2.9, -1, 1, 2.9 } do
		addBlock(Vector3.new(0, 5, z), Vector3.new(5.3, 2.8, 0.5), CREAM)
	end
	addBlock(Vector3.new(0, ROOF_HEIGHT, 0), Vector3.new(WIDTH + 0.4, 0.6, LENGTH), CREAM)
	addBlock(Vector3.new(0, ROOF_HEIGHT + 0.7, 0), Vector3.new(4.2, 1, LENGTH - 4), BLUE)
	addBlock(Vector3.new(0, ROOF_HEIGHT + 1.3, 0), Vector3.new(4.8, 0.35, LENGTH - 3), CREAM)
	for _, side in { -1, 1 } do
		addBlock(Vector3.new(side * WIDTH / 2, -0.5, 0), Vector3.new(0.4, 0.9, LENGTH - 1), RED)
		addBlock(Vector3.new(side * WIDTH / 2, 0.1, 0), Vector3.new(0.5, 0.3, LENGTH), GOLD)
		for _, z in { -7.8, -4.6, 4.6, 7.8 } do
			finish(
				Shapes.column(
					"Pole",
					0.35,
					ROOF_HEIGHT,
					deck.CFrame * CFrame.new(side * (WIDTH / 2 - 0.4), ROOF_HEIGHT / 2, z),
					GOLD
				)
			)
		end
		addBlock(Vector3.new(side * 2.4, 1.2, 0), Vector3.new(1, 0.4, 7), WOOD)
	end

	-- A headlight and a number board at each end, because it runs both ways.
	for _, facing in { 0, math.pi } do
		local nose = CFrame.Angles(0, facing, 0) * CFrame.new(0, 0, -LENGTH / 2)
		local board = Shapes.block(
			"Car",
			Vector3.new(5.6, 3, 0.8),
			deck.CFrame * nose * CFrame.new(0, 1, 0.2),
			RED
		)
		finish(board)
		local function addFront(offset: Vector3, size: Vector3, color: Color3): Part
			local part = Shapes.block("Car", size, deck.CFrame * nose * CFrame.new(offset), color)
			finish(part)
			return part
		end
		addFront(Vector3.new(0, 1.3, -0.3), Vector3.new(1.7, 1.7, 0.6), GOLD)
		addFront(Vector3.new(0, 1.3, -0.5), Vector3.new(1.2, 1.2, 0.5), LAMP).Material =
			Enum.Material.Neon
		addFront(Vector3.new(0, -0.7, -0.4), Vector3.new(6.4, 0.7, 0.7), DARK)
		local lamp = Shapes.block(
			"Lamp",
			Vector3.new(1.4, 0.8, 0.8),
			deck.CFrame * nose * CFrame.new(0, ROOF_HEIGHT + 0.9, 0.6),
			LAMP,
			{ Material = Enum.Material.Neon }
		)
		finish(lamp)
	end

	-- Signs are built standing still, so they get welded on after.
	for _, side in { -1, 1 } do
		local wall = deck.CFrame
			* CFrame.new(side * 2.55, 0, 0)
			* CFrame.Angles(0, -side * math.pi / 2, 0)
		local folder = Instance.new("Folder")
		Trim.sign(
			folder,
			wall,
			Vector2.new(0, 2.7),
			Vector2.new(6, 1.2),
			"DING DING LINE",
			BLUE,
			CREAM
		)
		for _, part in folder:GetChildren() do
			finish(part :: Part)
		end
		folder:Destroy()
	end
end

local function ringAsync(bell: Sound)
	for _ = 1, 2 do
		bell:Play()
		task.wait(DING_GAP)
	end
end

local function update()
	if not car or os.clock() < car.WaitUntil then
		return
	end
	local slide = car.Slide
	if slide.Velocity == 0 then
		car.Heading = -car.Heading
		slide.Velocity = car.Heading * SPEED
		task.spawn(ringAsync, car.Bell)
		return
	end
	local position = slide.CurrentPosition
	local hasArrived = if car.Heading > 0
		then position > slide.UpperLimit - 0.5
		else position < slide.LowerLimit + 0.5
	if hasArrived then
		slide.Velocity = 0
		car.WaitUntil = os.clock() + STOP_SECONDS
	end
end

function Module:Remove()
	if car then
		car.Model:Destroy()
		car = nil
	end
end

--[[
	Puts a cable car on the middle of the road, going up and down between two
	distances. Runners can ride it, and the truck can't get through it.
]]
function Module:Place(from: number, to: number)
	Module:Remove()
	local model = Instance.new("Model")
	model.Name = "CableCar"
	local start = HillLayout.HillCFrame * CFrame.new(0, DECK_HEIGHT, -from)

	local rail = Shapes.block("Rail", Vector3.one, start, DARK, { Transparency = 1 })
	rail.Parent = model
	local deck = Shapes.block("Deck", Vector3.new(WIDTH, 1, LENGTH), start, WOOD)
	deck.Anchored = false
	deck.CanCollide = true
	deck.CustomPhysicalProperties = PhysicalProperties.new(DECK_DENSITY, 0.6, 0)
	deck.Parent = model
	dress(model, deck)

	-- The truck meets one smooth box in place of poles and steps.
	local guard = Shapes.block(
		"TruckGuard",
		Vector3.new(WIDTH, ROOF_HEIGHT + 1, LENGTH),
		start * CFrame.new(0, ROOF_HEIGHT / 2, 0),
		DARK,
		{ Transparency = 1, IsWelded = true }
	)
	guard.CanCollide = true
	guard.CastShadow = false
	guard.CollisionGroup = "TruckGuard"
	Shapes.weld(guard, deck)
	guard.Parent = model

	local function addAttachment(part: BasePart): Attachment
		local attachment = Instance.new("Attachment")
		attachment.CFrame = CFrame.Angles(0, math.rad(90), 0)
		attachment.Parent = part
		return attachment
	end
	local slide = Instance.new("PrismaticConstraint")
	slide.Attachment0 = addAttachment(rail)
	slide.Attachment1 = addAttachment(deck)
	slide.ActuatorType = Enum.ActuatorType.Motor
	slide.LimitsEnabled = true
	slide.LowerLimit = 0
	slide.UpperLimit = to - from
	slide.MotorMaxForce = deck:GetMass() * 900
	slide.MotorMaxAcceleration = MOTOR_ACCELERATION
	slide.Velocity = 0
	slide.Parent = deck

	local bell = Instance.new("Sound")
	bell.SoundId = "rbxasset://sounds/electronicpingshort.wav"
	bell.PlaybackSpeed = 1.5
	bell.Volume = 0.3
	bell.RollOffMinDistance = 15
	bell.RollOffMaxDistance = 160
	bell.Parent = deck

	model.Parent = workspace
	deck:SetNetworkOwner(nil)
	car = { Model = model, Slide = slide, Bell = bell, Heading = -1, WaitUntil = 0 }
end

function Module:Init()
	RunService.Heartbeat:Connect(update)
end

return Module
