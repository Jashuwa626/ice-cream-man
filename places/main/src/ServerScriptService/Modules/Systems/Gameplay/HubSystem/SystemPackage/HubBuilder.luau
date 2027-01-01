--!strict

const HubLayout = require("./HubLayout")
const InviteRules = require(
	"@game/ServerScriptService/Modules/Systems/Social/InviteSystem/SystemPackage/InviteRules"
)
const OpnEconomy =
	require("@game/ServerScriptService/Modules/Systems/Core/OpnSystem/SystemPackage/OpnEconomy")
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

const PLACE_LABEL_DISTANCE = 75
const ITEM_LABEL_DISTANCE = 32

const LABEL_NAMES = { "Title", "Line", "Price" }

const BOARD_BULBS = 24
const PLANK_NAMES = { "Quick", "Longer", "Hard" }
const PLANK_COLORS = {
	Color3.fromRGB(74, 142, 122),
	Color3.fromRGB(186, 104, 52),
	Color3.fromRGB(164, 52, 66),
}
const BOARD_POLE_ACROSS = 8.8
const BOARD_POLE_HEIGHT = 16
const BOARD_RIM = Color3.fromRGB(188, 118, 60)
const BOARD_WAFFLE = Color3.fromRGB(226, 160, 88)
const BOARD_GOLD = Color3.fromRGB(238, 186, 76)
const BOARD_RED = Color3.fromRGB(196, 62, 74)
const BOARD_PINK = Color3.fromRGB(240, 150, 176)
const BOARD_CREAM = Color3.fromRGB(252, 242, 222)
const BOARD_COLORS = {
	Color3.fromRGB(236, 140, 166),
	Color3.fromRGB(246, 234, 214),
	Color3.fromRGB(128, 200, 186),
	Color3.fromRGB(240, 194, 90),
}
const BUTTON_RED = Color3.fromRGB(214, 48, 48)

export type ShopStand = {
	Id: string,
	Kind: string,
	Name: string,
	Coins: number?, -- nil for something free
	Robux: number?, -- nil while no pass sells it
	Reach: number,
	OnMain: (player: Player) -> (),
	OnRobux: ((player: Player) -> ())?,
}

local Module = {}

local buttonHandlers: { (player: Player) -> () } = {}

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
	Module.addQuestBoard(folder)
	Module.addBigButton(folder)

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

--[[
	Lets a stand sell something. The prompts carry their final words on the
	client, which knows what its player owns.
]]
function Module.addShop(stand: BasePart, item: ShopStand)
	stand:SetAttribute("ItemId", item.Id)
	stand:SetAttribute("Kind", item.Kind)
	local prompt = Module.addPrompt(stand, item.Name, "Pick", item.Reach, item.OnMain)
	prompt.Name = "MainPrompt"
	-- The shop panel at the bottom of the screen draws these.
	prompt.Style = Enum.ProximityPromptStyle.Custom
	if item.Coins then
		stand:SetAttribute("Coins", item.Coins)
	end
	if item.Robux and item.OnRobux then
		stand:SetAttribute("Robux", item.Robux)
		local words = `Buy for {utf8.char(0xE002)}{item.Robux}`
		local paid = Module.addPrompt(stand, item.Name, words, item.Reach, item.OnRobux)
		paid.Name = "RobuxPrompt"
		paid.KeyboardKeyCode = Enum.KeyCode.R
		paid.GamepadKeyCode = Enum.KeyCode.ButtonY
		paid.Style = Enum.ProximityPromptStyle.Custom
	end
	stand:AddTag("ShopStand")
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
	-- Items for sale speak up when somebody walks over, or the town is all words.
	board.MaxDistance = if hasPrice == nil then PLACE_LABEL_DISTANCE else ITEM_LABEL_DISTANCE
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

-- Two candy-striped poles with a line of little flags up to the cone on top.
local function addBunting(parent: Instance, front: CFrame, top: Vector3)
	for _, side in { -1, 1 } do
		local pole = front * CFrame.new(side * BOARD_POLE_ACROSS, 0, 0.6)
		for band = 0, 6 do
			Shapes.column(
				"QuestPole",
				0.9,
				BOARD_POLE_HEIGHT / 7,
				pole * CFrame.new(0, BOARD_POLE_HEIGHT / 7 * (band + 0.5), 0),
				if band % 2 == 0 then BOARD_RED else BOARD_CREAM
			).Parent =
				parent
		end
		Shapes.column("QuestPoleFoot", 2.2, 0.8, pole * CFrame.new(0, 0.4, 0), BOARD_GOLD).Parent =
			parent
		Shapes.puff(
			"QuestPoleBall",
			Vector3.one * 1.7,
			pole * CFrame.new(0, BOARD_POLE_HEIGHT + 0.6, 0),
			BOARD_GOLD
		).Parent =
			parent
		local from = (pole * CFrame.new(0, BOARD_POLE_HEIGHT - 0.2, 0)).Position
		local to = front * (top + Vector3.xAxis * side * 1.6)
		for flag = 1, 5 do
			local share = (flag - 0.5) / 5
			-- The line hangs a little in the middle.
			local spot = from:Lerp(to, share) - Vector3.yAxis * math.sin(share * math.pi) * 0.9
			for _, half in { -1, 1 } do
				Shapes.wedge(
					"QuestFlag",
					Vector3.new(0.16, 1.6, 0.6),
					CFrame.new(spot)
						* front.Rotation
						* CFrame.Angles(0, 0, math.pi)
						* CFrame.new(half * 0.3, 0.5, 0)
						* CFrame.Angles(0, math.rad(-90 * half), 0),
					BOARD_COLORS[flag % #BOARD_COLORS + 1]
				).Parent =
					parent
			end
		end
	end
end

local function addConeTopper(parent: Instance, foot: CFrame)
	local pieces = {
		Shapes.cone(
			"QuestTopper",
			3.2,
			3.8,
			foot * CFrame.new(0, 1.9, 0) * CFrame.Angles(math.pi, 0, 0),
			BOARD_WAFFLE
		),
		Shapes.column("QuestTopper", 3.3, 0.5, foot * CFrame.new(0, 3.7, 0), BOARD_RIM),
		Shapes.puff(
			"QuestTopper",
			Vector3.new(3.8, 3.1, 3.8),
			foot * CFrame.new(0, 5, 0),
			BOARD_PINK
		),
		Shapes.puff(
			"QuestTopper",
			Vector3.new(2.7, 2.2, 2.7),
			foot * CFrame.new(0, 6.9, 0),
			BOARD_CREAM
		),
		Shapes.puff("QuestTopper", Vector3.one * 1.2, foot * CFrame.new(0, 8.3, 0), BOARD_RED),
	}
	for index = 0, 9 do
		local turn = CFrame.Angles(0, index * 2.4, 0)
			* CFrame.Angles(math.rad(40 + index % 3 * 20), 0, 0)
		table.insert(
			pieces,
			Shapes.block(
				"QuestTopper",
				Vector3.new(0.55, 0.2, 0.2),
				foot * CFrame.new(0, 5, 0) * turn * CFrame.new(0, 1.75, 0),
				BOARD_COLORS[index % #BOARD_COLORS + 1]
			)
		)
	end
	for _, piece in pieces do
		piece.Parent = parent
	end
end

-- One of the three quests of a day, with what it pays.
local function addQuestPlank(parent: Instance, center: CFrame, index: number, coins: number)
	local plank = Shapes.block("QuestPlank", Vector3.new(9, 2, 0.4), center, PLANK_COLORS[index], {
		Material = Enum.Material.Wood,
	})
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.LightInfluence = 0
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Position = UDim2.fromScale(0.06, 0.1)
	label.Size = UDim2.fromScale(0.68, 0.8)
	label.Font = Enum.Font.PermanentMarker
	label.Text = `{PLANK_NAMES[index]}  {coins}`
	label.TextColor3 = BOARD_CREAM
	label.TextScaled = true
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 3
	stroke.Color = Color3.fromRGB(70, 36, 30)
	stroke.Parent = label
	label.Parent = gui
	gui.Parent = plank
	plank.Parent = parent
	Shapes.column(
		"QuestCoin",
		1.4,
		0.3,
		center * CFrame.new(-3.3, 0, -0.3) * CFrame.Angles(math.pi / 2, 0, 0),
		BOARD_GOLD,
		{ Material = Enum.Material.Foil }
	).Parent =
		parent
end

-- A tall round board, so the first thing a newcomer sees is what there is to do today.
function Module.addQuestBoard(parent: Instance)
	local front = HubLayout.QuestStand
	local hub = front * CFrame.new(0, 9.6, 0)
	local face = hub * CFrame.Angles(math.pi / 2, 0, 0)
	Shapes.block("QuestBase", Vector3.new(12, 0.8, 5), front * CFrame.new(0, 0.4, 1), CURB, {
		Material = Enum.Material.Concrete,
	}).Parent =
		parent
	Shapes.block("QuestBase", Vector3.new(10, 0.7, 3.6), front * CFrame.new(0, 1.1, 1), BOARD_RED).Parent =
		parent
	for _, side in { -1, 1 } do
		Shapes.block(
			"QuestLeg",
			Vector3.new(1.1, 9, 1.1),
			front * CFrame.new(side * 2.4, 5.4, 1.4) * CFrame.Angles(0, 0, side * 0.24),
			BOARD_GOLD
		).Parent =
			parent
	end
	Shapes.column("QuestBack", 15.4, 0.6, face * CFrame.new(0, 0.3, 0), BOARD_GOLD).Parent = parent
	local rim = Shapes.column("QuestRim", 14.8, 0.8, face, BOARD_RED)
	rim.CanCollide = true
	rim.Parent = parent
	Shapes.column("QuestRimTrim", 12.9, 0.9, face, BOARD_GOLD).Parent = parent
	Shapes.column("QuestFace", 12.3, 0.9, face * CFrame.new(0, -0.1, 0), BOARD_WAFFLE, {
		Material = Enum.Material.WoodPlanks,
	}).Parent =
		parent
	for index, coins in OpnEconomy.QuestCoins do
		addQuestPlank(parent, hub * CFrame.new(0, 5 - index * 2.5, -0.8), index, coins)
	end
	for index = 0, BOARD_BULBS - 1 do
		local angle = index / BOARD_BULBS * math.pi * 2
		local bulb = Shapes.puff(
			"QuestBulb",
			Vector3.one * 0.75,
			hub * CFrame.new(math.sin(angle) * 6.95, math.cos(angle) * 6.95, -0.6),
			BOARD_CREAM,
			{ Material = Enum.Material.Neon }
		)
		bulb:SetAttribute("Index", index)
		-- Clients make the lights run around.
		bulb:AddTag("QuestBulb")
		bulb.Parent = parent
	end
	local top = Vector3.new(0, 16.8, 0.2)
	addConeTopper(parent, front * CFrame.new(top))
	addBunting(parent, front, top + Vector3.yAxis * 1.4)
	Module.addLabel(rim, "Daily quests", "Three new ones every day!", 18.6)
	local foot = Instance.new("Attachment")
	foot.Parent = rim
	foot.WorldPosition = front * Vector3.new(0, 3, -2)
	local prompt = Module.addPrompt(rim, "Daily quests", "Look", 14, function() end)
	prompt.Parent = foot
	prompt:AddTag("QuestPrompt")
end

function Module.addBigButton(parent: Instance)
	local stand = Module.addStand(parent, HubLayout.BigButton, 5, FRAME)
	local cap = Shapes.column(
		"BigButton",
		3.6,
		1,
		CFrame.new(HubLayout.BigButton + Vector3.yAxis * 2.3),
		BUTTON_RED
	)
	cap:AddTag("BigButton")
	cap.Parent = parent
	Module.addLabel(stand, "Do NOT press", "Seriously", 6)
	Module.addPrompt(stand, "Big red button", "Press anyway", 9, function(player)
		for _, handler in buttonHandlers do
			handler(player)
		end
	end)
end

--[[
	Calls a handler with whoever presses the big red button.
]]
function Module.onButtonPressed(handler: (player: Player) -> ())
	table.insert(buttonHandlers, handler)
end

function Module.addInviteStand(parent: Instance)
	local stand = Module.addStand(parent, HubLayout.InviteStand, 6, Color3.fromRGB(74, 116, 98))
	Module.addLabel(stand, "Bring a friend!", InviteRules.Offer, 6)
	Module.addPrompt(stand, "Friends", "Invite", 10, function() end):AddTag("InvitePrompt")
end

return Module
