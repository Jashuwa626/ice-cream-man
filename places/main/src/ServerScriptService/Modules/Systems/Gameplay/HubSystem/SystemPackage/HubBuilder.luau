--!strict

const HubLayout = require("./HubLayout")
const Shapes = require("@game/ServerScriptService/Modules/Utilities/Shapes")

const GRASS = Color3.fromRGB(134, 160, 92)
const PLAZA = Color3.fromRGB(222, 214, 200)
const PLAZA_DARK = Color3.fromRGB(186, 176, 164)
const PATH = Color3.fromRGB(186, 126, 104)
const CURB = Color3.fromRGB(184, 176, 162)
const FRAME = Color3.fromRGB(66, 68, 74)
const PAD = Color3.fromRGB(44, 74, 118)
const RIM = Color3.fromRGB(226, 222, 212)

const WALL_SEGMENTS = 36
const CURB_STONES = 72

const LEADERBOARD_STATS = { "RunnerWins", "DriverWins", "Knockouts" }

const LABEL_NAMES = { "Title", "Line", "Price" }

local Module = {}

local function addDisc(
	parent: Instance,
	name: string,
	radius: number,
	top: number,
	thickness: number,
	color: Color3,
	material: Enum.Material?
): Part
	local disc = Shapes.column(
		name,
		radius * 2,
		thickness,
		CFrame.new(HubLayout.Center + Vector3.yAxis * (top - thickness / 2)),
		color,
		{ Material = material }
	)
	disc.Parent = parent
	return disc
end

local function onCircle(radius: number, angle: number, height: number): CFrame
	local offset = Vector3.new(math.cos(angle) * radius, height, math.sin(angle) * radius)
	return CFrame.lookAlong(HubLayout.Center + offset, -offset * Vector3.new(1, 0, 1))
end

local function addFloor(parent: Instance)
	local floor = Shapes.block(
		"Floor",
		Vector3.new(560, 8, 560),
		CFrame.new(HubLayout.Center - Vector3.yAxis * 4),
		GRASS,
		{ Material = Enum.Material.Grass }
	)
	floor.CanCollide = true
	floor.CanQuery = true
	floor.Parent = parent

	-- Every layer tops the last by a hair, so their faces never flicker.
	addDisc(parent, "Plaza", HubLayout.PlazaRadius + 8, 0.04, 0.4, PLAZA, Enum.Material.Pavement)
	addDisc(parent, "PlazaBand", 62, 0.07, 0.4, PLAZA_DARK, Enum.Material.Cobblestone)
	addDisc(parent, "PlazaInner", 57, 0.1, 0.4, PLAZA, Enum.Material.Pavement)
	addDisc(parent, "PlazaBand", 30, 0.13, 0.4, PLAZA_DARK, Enum.Material.Cobblestone)
	addDisc(parent, "PlazaInner", 26, 0.16, 0.4, PLAZA, Enum.Material.Pavement)
	for spoke = 0, 7 do
		local spokeFrame = onCircle(56, spoke / 8 * math.pi * 2 + math.pi / 2, 0)
		Shapes.block(
			"Path",
			Vector3.new(if spoke == 0 then 9 else 3, 0.4, 62),
			spokeFrame + Vector3.yAxis * -0.01,
			if spoke == 0 then PATH else PLAZA_DARK,
			{ Material = if spoke == 0 then Enum.Material.Brick else Enum.Material.Cobblestone }
		).Parent =
			parent
	end
	for stone = 1, CURB_STONES do
		local radius = HubLayout.PlazaRadius + 1
		Shapes.block(
			"Curb",
			Vector3.new(radius * math.pi * 2 / CURB_STONES * 0.94, 1, 1.6),
			onCircle(radius, stone / CURB_STONES * math.pi * 2, 0.35),
			CURB,
			{ Material = Enum.Material.Concrete }
		).Parent =
			parent
	end
end

local function addRing(parent: Instance)
	local radius = HubLayout.RingRadius
	addDisc(parent, "RingRim", radius + 2.2, 0.3, 0.6, RIM)
	addDisc(parent, "RingPad", radius + 0.6, 0.34, 0.6, PAD)
end

local function addWalls(parent: Instance)
	local radius = HubLayout.PlazaRadius + 2
	for segment = 1, WALL_SEGMENTS do
		local wall = Shapes.block(
			"HubWall",
			Vector3.new(radius * math.pi * 2 / WALL_SEGMENTS * 1.05, 80, 2),
			onCircle(radius, segment / WALL_SEGMENTS * math.pi * 2, 40),
			Color3.new(1, 1, 1),
			{ Transparency = 1 }
		)
		wall.CanCollide = true
		wall.CastShadow = false
		wall.Parent = parent
	end
end

--[[
	Builds the hub's floor, ring, and edge. Clients add everything that only
	needs to be looked at.
]]
function Module.build(): Folder
	local folder = Instance.new("Folder")
	folder.Name = "Hub"
	addFloor(folder)
	addRing(folder)
	addWalls(folder)
	Module.addWatchScreen(folder)
	Module.addLeaderboards(folder)
	Module.addInviteStand(folder)

	local spawnLocation = Instance.new("SpawnLocation")
	spawnLocation.Name = "HubSpawn"
	spawnLocation.Anchored = true
	spawnLocation.Neutral = true
	spawnLocation.Duration = 0
	spawnLocation.Transparency = 1
	spawnLocation.CanCollide = false
	spawnLocation.Size = Vector3.new(16, 1, 8)
	spawnLocation.CFrame = HubLayout.Spawn - Vector3.yAxis * 2.6
	spawnLocation.Parent = folder
	return folder
end

--[[
	Builds a pedestal and returns its top.
]]
function Module.addStand(parent: Instance, position: Vector3, diameter: number, color: Color3): Part
	Shapes.block(
		"StandFoot",
		Vector3.new(diameter + 1.6, 0.8, diameter + 1.6),
		CFrame.new(position + Vector3.yAxis * 0.4),
		CURB,
		{ Material = Enum.Material.Concrete }
	).Parent =
		parent
	local top =
		Shapes.column("Stand", diameter, 1.8, CFrame.new(position + Vector3.yAxis * 0.9), color)
	top.CanCollide = true
	top.Parent = parent
	Shapes.column("StandLip", diameter + 0.7, 0.4, CFrame.new(position + Vector3.yAxis * 1.7), CURB).Parent =
		parent
	return top
end

--[[
	Adds a button prompt that any input can use.
]]
function Module.addPrompt(
	part: BasePart,
	name: string,
	action: string,
	distance: number,
	onTriggered: (player: Player) -> ()
): ProximityPrompt
	local prompt = Instance.new("ProximityPrompt")
	prompt.ObjectText = name
	prompt.ActionText = action
	prompt.MaxActivationDistance = distance
	prompt.RequiresLineOfSight = false
	prompt.HoldDuration = 0
	prompt.Triggered:Connect(onTriggered)
	prompt.Parent = part
	return prompt
end

function Module.addLabel(
	part: BasePart,
	title: string,
	line: string,
	height: number,
	hasPrice: boolean?
)
	local board = Instance.new("BillboardGui")
	local rows = if hasPrice then 3 else 2
	board.Size = UDim2.fromScale(13, rows * 1.8)
	board.LightInfluence = 0
	board.MaxDistance = 90
	-- A stand lies on its side, so an offset from it would point sideways.
	local top = Instance.new("Attachment")
	top.Parent = part
	top.WorldPosition = part.Position + Vector3.yAxis * height
	local texts = { title, line }
	if hasPrice then
		table.insert(texts, "")
	end
	for index, text in texts do
		local label = Instance.new("TextLabel")
		label.BackgroundTransparency = 1
		label.Font = Enum.Font.Oswald
		label.TextScaled = true
		label.Text = text
		label.TextColor3 = if index == 1 then Color3.new(1, 1, 1) else Color3.fromRGB(255, 232, 150)
		label.Name = LABEL_NAMES[index]
		label.Size = UDim2.fromScale(1, (if index == 1 then 1.12 else 0.8) / rows)
		label.Position = UDim2.fromScale(0, (if index == 1 then 0 else index - 0.84) / rows)
		local stroke = Instance.new("UIStroke")
		stroke.Thickness = 2.5
		stroke.Color = Color3.fromRGB(30, 30, 34)
		stroke.Parent = label
		label.Parent = board
	end
	board.Parent = top
end

--[[
	Builds the big screen that shows the game being played. Clients draw the
	picture and listen to the prompt.
]]
function Module.addWatchScreen(parent: Instance)
	local front = HubLayout.WatchScreen
	local size = Vector3.new(46, 21, 1)
	local center = front * CFrame.new(0, 16, 0)
	Shapes.block(
		"ScreenFrame",
		size + Vector3.new(2, 2, 0.6),
		center * CFrame.new(0, 0, 0.9),
		FRAME
	).Parent =
		parent
	for _, side in { -1, 1 } do
		Shapes.block(
			"ScreenLeg",
			Vector3.new(2, 6, 2),
			front * CFrame.new(side * 16, 3, 0.9),
			FRAME
		).Parent =
			parent
	end
	local screen = Shapes.block("WatchScreen", size, center, Color3.fromRGB(26, 30, 38))
	screen.CanCollide = true
	local foot = Instance.new("Attachment")
	foot.Position = Vector3.new(0, -13, -4)
	foot.Parent = screen
	local prompt = Module.addPrompt(screen, "Live game", "Watch", 24, function() end)
	prompt.Parent = foot
	prompt:AddTag("WatchPrompt")
	screen:AddTag("WatchScreen")
	screen.Parent = parent
end

--[[
	Builds the three boards that show the best players. Clients draw the names.
]]
function Module.addLeaderboards(parent: Instance)
	local front = HubLayout.Leaderboards
	local center = front * CFrame.new(0, 16, 0)
	Shapes.block("BoardFrame", Vector3.new(51, 23, 1.6), center * CFrame.new(0, 0, 0.9), FRAME).Parent =
		parent
	for _, side in { -1, 1 } do
		Shapes.block("BoardLeg", Vector3.new(2, 6, 2), front * CFrame.new(side * 18, 3, 0.9), FRAME).Parent =
			parent
	end
	for index, stat in LEADERBOARD_STATS do
		-- The front looks down -Z, so its left is +X.
		local across = (2 - index) * 16.6
		local screen = Shapes.block(
			"LeaderboardScreen",
			Vector3.new(15.8, 21.4, 1),
			center * CFrame.new(across, 0, 0),
			Color3.fromRGB(26, 30, 38)
		)
		screen.CanCollide = true
		screen:SetAttribute("Stat", stat)
		screen:AddTag("LeaderboardScreen")
		screen.Parent = parent
	end
end

function Module.addInviteStand(parent: Instance)
	local stand = Module.addStand(parent, HubLayout.InviteStand, 6, Color3.fromRGB(74, 116, 98))
	Module.addLabel(stand, "Bring a friend!", "It's more fun together", 6)
	Module.addPrompt(stand, "Friends", "Invite", 10, function() end):AddTag("InvitePrompt")
end

return Module
