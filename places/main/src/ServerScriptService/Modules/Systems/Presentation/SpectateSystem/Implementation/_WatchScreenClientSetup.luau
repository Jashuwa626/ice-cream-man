--!strict

const CollectionService = game:GetService("CollectionService")
const Players = game:GetService("Players")
const ReplicatedStorage = game:GetService("ReplicatedStorage")
const RunService = game:GetService("RunService")

const HillLayout = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/HillSystem/SystemPackage/HillLayout"
)

type Marker = { Frame: Frame, Model: Instance }

type Screen = {
	Title: TextLabel,
	Clock: TextLabel,
	Hint: TextLabel,
	Track: Frame,
	Prompt: ProximityPrompt?,
	Markers: { [Instance]: Marker? },
	Doors: Folder,
	ShownHill: Instance?, -- the map its doors are for
}

const FONT = Enum.Font.FredokaOne
const NIGHT = Color3.fromRGB(26, 30, 38)
const ROAD = Color3.fromRGB(64, 72, 86)
const WHITE = Color3.new(1, 1, 1)
const GOLD = Color3.fromRGB(255, 205, 84)
const PINK = Color3.fromRGB(255, 110, 160)
const MINT = Color3.fromRGB(120, 235, 190)
const REFRESH_SECONDS = 0.1

local Module = {}

local screens: { Screen } = {}

local function addText(parent: Instance, position: UDim2, size: UDim2, color: Color3): TextLabel
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Position = position
	label.Size = size
	label.Font = FONT
	label.TextScaled = true
	label.TextColor3 = color
	label.Text = ""
	label.Parent = parent
	return label
end

local function round(frame: GuiObject, share: number)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(share, 0)
	corner.Parent = frame
end

local function build(part: BasePart): Screen
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 22
	gui.LightInfluence = 0
	local back = Instance.new("Frame")
	back.Size = UDim2.fromScale(1, 1)
	back.BackgroundColor3 = NIGHT
	back.BorderSizePixel = 0
	back.Parent = gui

	local title = addText(back, UDim2.fromScale(0.05, 0.07), UDim2.fromScale(0.62, 0.2), WHITE)
	title.TextXAlignment = Enum.TextXAlignment.Left
	local clock = addText(back, UDim2.fromScale(0.7, 0.07), UDim2.fromScale(0.25, 0.2), GOLD)
	clock.TextXAlignment = Enum.TextXAlignment.Right
	local hint = addText(back, UDim2.fromScale(0.05, 0.78), UDim2.fromScale(0.9, 0.15), MINT)

	local track = Instance.new("Frame")
	track.Position = UDim2.fromScale(0.07, 0.36)
	track.Size = UDim2.fromScale(0.86, 0.34)
	track.BackgroundColor3 = ROAD
	track.BorderSizePixel = 0
	round(track, 0.2)
	track.Parent = back
	local doors = Instance.new("Folder")
	doors.Name = "Doors"
	doors.Parent = track
	local flag = addText(track, UDim2.fromScale(0.955, 0.25), UDim2.fromScale(0.09, 0.5), GOLD)
	flag.Text = "\u{2605}"
	gui.Parent = part
	return {
		Title = title,
		Clock = clock,
		Hint = hint,
		Track = track,
		Prompt = part:FindFirstChildWhichIsA("ProximityPrompt", true),
		Markers = {},
		Doors = doors,
		ShownHill = nil,
	}
end

-- Little doors mark the hiding spots, on the side of the road they are on. Maps
-- have them in different places.
local function updateDoors(screen: Screen)
	local hill = workspace:FindFirstChild("Hill")
	if not hill or screen.ShownHill == hill then
		return
	end
	screen.ShownHill = hill
	screen.Doors:ClearAllChildren()
	local function addDoor(distance: number, across: number)
		local door = Instance.new("Frame")
		door.AnchorPoint = Vector2.new(0.5, 0.5)
		door.Position = UDim2.fromScale(distance / HillLayout.RampLength, across)
		door.Size = UDim2.fromScale(0.045, 0.16)
		door.BackgroundColor3 = MINT
		round(door, 0.3)
		door.Parent = screen.Doors
	end
	for _, cubby in HillLayout.getCubbies() do
		addDoor(cubby.Distance, if cubby.Side == 1 then 1 else 0)
	end
	local island = HillLayout.getIsland()
	if island then
		addDoor(island.Distance, 0.5)
	end
end

local function createMarker(screen: Screen, name: string, isTruck: boolean): Frame
	local frame = Instance.new("Frame")
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Size = UDim2.fromScale(if isTruck then 0.085 else 0.05, if isTruck then 0.36 else 0.3)
	frame.BackgroundColor3 = if isTruck then PINK else GOLD
	frame.BorderSizePixel = 0
	frame.ZIndex = 3
	round(frame, if isTruck then 0.25 else 0.5)
	local label = addText(frame, UDim2.fromScale(0.1, 0.1), UDim2.fromScale(0.8, 0.8), NIGHT)
	label.Text = if isTruck then "TRUCK" else string.upper(string.sub(name, 1, 1))
	label.ZIndex = 4
	frame.Parent = screen.Track
	return frame
end

type Spot = { Position: Vector3, Name: string, IsTruck: boolean }

local function getTracked(): { [Instance]: Spot }
	local tracked: { [Instance]: Spot } = {}
	for _, child in workspace:GetChildren() do
		local isTruck = child.Name == "Truck"
		local root = child:FindFirstChild(if isTruck then "Chassis" else "HumanoidRootPart")
		local humanoid = child:FindFirstChildOfClass("Humanoid")
		local isRunner = child:GetAttribute("IsRunner") == true
			and humanoid ~= nil
			and humanoid.Health > 0
		if root and root:IsA("BasePart") and (isTruck or isRunner) then
			local owner = Players:GetPlayerFromCharacter(child :: Model)
			local spot: Spot = {
				Position = root.Position,
				Name = if owner then owner.DisplayName else child.Name,
				IsTruck = isTruck,
			}
			tracked[child] = spot
		end
	end
	return tracked
end

local function updateMarkers(screen: Screen, isOn: boolean)
	local tracked: { [Instance]: Spot } = if isOn then getTracked() else {}
	for model, marker in screen.Markers do
		if marker and not tracked[model] then
			marker.Frame:Destroy()
			screen.Markers[model] = nil
		end
	end
	for model, spot in tracked do
		local marker = screen.Markers[model]
		if not marker then
			marker = { Frame = createMarker(screen, spot.Name, spot.IsTruck), Model = model }
			screen.Markers[model] = marker
		end
		local hill = HillLayout.toHill(spot.Position)
		local along = math.clamp(hill.Z / HillLayout.RampLength, 0, 1)
		local across = math.clamp(hill.X / HillLayout.getRampWidth() + 0.5, -0.1, 1.1)
		if marker then
			marker.Frame.Position = UDim2.fromScale(along, across)
		end
	end
end

local function update(screen: Screen)
	local state = ReplicatedStorage.RoundState
	local phase = state:GetAttribute("Phase")
	local isOn = phase == "HeadStart" or phase == "Live"
	local endsAt = state:GetAttribute("EndsAt")
	local seconds = if typeof(endsAt) == "number"
		then math.max(math.ceil(endsAt - workspace:GetServerTimeNow()), 0)
		else 0
	screen.Title.Text = if isOn
		then `LIVE  {state:GetAttribute("MapName") or ""}`
		else "No game yet"
	screen.Clock.Text = if isOn then string.format("%d:%02d", seconds // 60, seconds % 60) else ""
	screen.Hint.Text = if isOn then "Walk up to watch!" else "Step in the ring to start one!"
	if screen.Prompt then
		screen.Prompt.Enabled = isOn
	end
	updateDoors(screen)
	updateMarkers(screen, isOn)
end

local function onScreenAdded(part: Instance)
	if part:IsA("BasePart") then
		table.insert(screens, build(part))
	end
end

function Module:Start()
	CollectionService:GetInstanceAddedSignal("WatchScreen"):Connect(onScreenAdded)
	for _, part in CollectionService:GetTagged("WatchScreen") do
		onScreenAdded(part)
	end
	local sinceRefresh = 0
	RunService.Heartbeat:Connect(function(deltaTime: number)
		sinceRefresh += deltaTime
		if sinceRefresh < REFRESH_SECONDS then
			return
		end
		sinceRefresh = 0
		for _, screen in screens do
			update(screen)
		end
	end)
end

return Module
