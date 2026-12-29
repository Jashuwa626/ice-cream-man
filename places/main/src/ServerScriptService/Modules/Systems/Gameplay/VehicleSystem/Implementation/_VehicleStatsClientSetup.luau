--!strict

const CollectionService = game:GetService("CollectionService")
const GuiService = game:GetService("GuiService")
const Players = game:GetService("Players")
const RunService = game:GetService("RunService")
const TweenService = game:GetService("TweenService")

const ModalPanel = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/HudSystem/SystemPackage/ModalPanel"
)
const SpectateClientService = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/SpectateSystem/SystemPackage/SpectateClientService"
)
const VehicleCatalog = require("../SystemPackage/VehicleCatalog")
const VehicleGaze = require("../SystemPackage/VehicleGaze")
const VehicleRatings = require("../SystemPackage/VehicleRatings")

type Row = { Fill: Frame, Value: TextLabel }

const DISPLAY_TAG = "TruckDisplay"
const SIZE = Vector2.new(268, 218)
const MARGIN = 16
-- A card this tall next to the screen still leaves the thumbs alone.
const MOST_HEIGHT = 0.5
const LEAST_SCALE = 0.62
-- Above the middle, clear of the jump button.
const HEIGHT_SHARE = 0.4
-- A glance in passing is not a look.
const LOOK_SECONDS = 0.15
const SLIDE_IN = TweenInfo.new(0.38, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
const SLIDE_OUT = TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
const FILL_SECONDS = 0.45
const FILL_STAGGER = 0.06
const FONT = Enum.Font.FredokaOne
const PANEL = Color3.fromRGB(34, 26, 36)
const TRACK = Color3.fromRGB(84, 70, 84)
const TEXT = Color3.fromRGB(255, 250, 240)
const QUIET_TEXT = Color3.fromRGB(206, 194, 200)
const GOLD = Color3.fromRGB(255, 205, 84)
const MINT = Color3.fromRGB(146, 219, 205)

local Module = {}

local player = Players.LocalPlayer
local card: Frame
local accent: Frame
local title: TextLabel
local rows: { Row } = {}
local shownId: string? = nil
local lookedId: string? = nil
local lookedAt = 0
local isOut = false

local function addCorner(parent: GuiObject, radius: number)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius)
	corner.Parent = parent
end

local function addText(name: string, size: number, color: Color3, parent: Instance): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = name
	label.BackgroundTransparency = 1
	label.Font = FONT
	label.TextColor3 = color
	label.TextSize = size
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.Parent = parent
	return label
end

local function addRow(index: number, name: string): Row
	local top = 56 + (index - 1) * 39
	local label = addText(name, 16, QUIET_TEXT, card)
	label.Text = name
	label.Position = UDim2.fromOffset(22, top)
	label.Size = UDim2.fromOffset(170, 18)
	local value = addText("Value", 16, TEXT, card)
	value.AnchorPoint = Vector2.new(1, 0)
	value.Position = UDim2.new(1, -18, 0, top)
	value.Size = UDim2.fromOffset(40, 18)
	value.TextXAlignment = Enum.TextXAlignment.Right
	local track = Instance.new("Frame")
	track.Name = "Track"
	track.Position = UDim2.fromOffset(22, top + 21)
	track.Size = UDim2.new(1, -40, 0, 7)
	track.BackgroundColor3 = TRACK
	track.BorderSizePixel = 0
	addCorner(track, 4)
	track.Parent = card
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.fromScale(0, 1)
	fill.BackgroundColor3 = MINT
	fill.BorderSizePixel = 0
	addCorner(fill, 4)
	fill.Parent = track
	return { Fill = fill, Value = value }
end

local function build()
	local gui = Instance.new("ScreenGui")
	gui.Name = "VehicleStats"
	gui.ResetOnSpawn = false
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	gui.DisplayOrder = -1
	card = Instance.new("Frame")
	card.Name = "Card"
	card.Size = UDim2.fromOffset(SIZE.X, SIZE.Y)
	card.BackgroundColor3 = PANEL
	card.BackgroundTransparency = 0.04
	card.BorderSizePixel = 0
	card.Visible = false
	addCorner(card, 12)
	accent = Instance.new("Frame")
	accent.Name = "Accent"
	accent.Position = UDim2.fromOffset(8, 14)
	accent.Size = UDim2.new(0, 4, 1, -28)
	accent.BorderSizePixel = 0
	addCorner(accent, 2)
	accent.Parent = card
	title = addText("Title", 24, TEXT, card)
	title.Position = UDim2.fromOffset(22, 16)
	title.Size = UDim2.new(1, -40, 0, 28)
	for index, rating in VehicleRatings.rate(VehicleCatalog.Default) do
		table.insert(rows, addRow(index, rating.Name))
	end
	local scale = Instance.new("UIScale")
	scale.Parent = card
	local function fit()
		scale.Scale = math.clamp(gui.AbsoluteSize.Y * MOST_HEIGHT / SIZE.Y, LEAST_SCALE, 1)
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	card.Parent = gui
	gui.Parent = player:WaitForChild("PlayerGui")
	fit()
end

-- Off the screen it hangs by its left edge, and on it by its right one.
local function slide(isIn: boolean)
	isOut = isIn
	local goal = {
		AnchorPoint = Vector2.new(if isIn then 1 else 0, 0.5),
		Position = UDim2.new(1, if isIn then -MARGIN else MARGIN, HEIGHT_SHARE, 0),
	}
	if GuiService.ReducedMotionEnabled then
		card.AnchorPoint = goal.AnchorPoint
		card.Position = goal.Position
		card.Visible = isIn
		return
	end
	if isIn and not card.Visible then
		card.AnchorPoint = Vector2.new(0, 0.5)
		card.Position = UDim2.new(1, MARGIN, HEIGHT_SHARE, 0)
	end
	card.Visible = true
	local tween = TweenService:Create(card, if isIn then SLIDE_IN else SLIDE_OUT, goal)
	tween.Completed:Connect(function(state)
		if state == Enum.PlaybackState.Completed and not isOut then
			card.Visible = false
		end
	end)
	tween:Play()
end

local function fillCard(vehicle: VehicleCatalog.Vehicle)
	title.Text = vehicle.Name
	accent.BackgroundColor3 = vehicle.BodyColor:Lerp(TEXT, 0.2)
	for index, rating in VehicleRatings.rate(vehicle) do
		local row = rows[index]
		row.Value.Text = tostring(math.round(rating.Share * 10))
		row.Fill.BackgroundColor3 = if rating.Share >= 0.995 then GOLD else MINT
		local goal = UDim2.fromScale(rating.Share, 1)
		if GuiService.ReducedMotionEnabled then
			row.Fill.Size = goal
			continue
		end
		-- From empty when the card comes in, and from the last car's bar otherwise.
		if not isOut then
			row.Fill.Size = UDim2.fromScale(0, 1)
		end
		local info = TweenInfo.new(
			FILL_SECONDS,
			Enum.EasingStyle.Quint,
			Enum.EasingDirection.Out,
			0,
			false,
			index * FILL_STAGGER
		)
		TweenService:Create(row.Fill, info, { Size = goal }):Play()
	end
end

local function canLook(): boolean
	local activity = player:GetAttribute("Activity")
	local playerGui = player:FindFirstChildOfClass("PlayerGui")
	local guide = playerGui and playerGui:FindFirstChild("Guide")
	return (activity == "Hub" or activity == "Queued")
		and not ModalPanel.isOpen()
		and not SpectateClientService:IsWatching()
		and not player:GetAttribute("IsOpeningBox")
		and not (guide and guide:IsA("ScreenGui") and guide.Enabled)
end

local function findLooked(): string?
	local camera = workspace.CurrentCamera
	local character = player.Character
	if not camera or not character or not canLook() then
		return nil
	end
	local candidates: { VehicleGaze.Candidate } = {}
	for _, model in CollectionService:GetTagged(DISPLAY_TAG) do
		local id = model:GetAttribute("VehicleId")
		if model:IsA("Model") and typeof(id) == "string" then
			table.insert(candidates, { Id = id, Position = model:GetPivot().Position })
		end
	end
	return VehicleGaze.choose(camera.CFrame, character:GetPivot().Position, candidates, shownId)
end

local function update()
	local id = findLooked()
	if id ~= lookedId then
		lookedId = id
		lookedAt = os.clock()
	end
	-- A menu that opens over it cannot wait for the card.
	if id == shownId or id and os.clock() - lookedAt < LOOK_SECONDS then
		return
	end
	shownId = id
	local vehicle = VehicleCatalog.find(id)
	if vehicle then
		fillCard(vehicle)
		if not isOut then
			slide(true)
		end
	elseif isOut then
		slide(false)
	end
end

function Module:Start()
	task.spawn(function()
		build()
		RunService.Heartbeat:Connect(update)
	end)
end

return Module
