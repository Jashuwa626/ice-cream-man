--!strict

const CollectionService = game:GetService("CollectionService")
const HttpService = game:GetService("HttpService")
const Players = game:GetService("Players")
const ReplicatedStorage = game:GetService("ReplicatedStorage")

const LeaderboardTypes = require("../SystemPackage/LeaderboardTypes")
const formatNumber = require("@game/ServerScriptService/Modules/Utilities/formatNumber")

type Entry = LeaderboardTypes.Entry
type Row = { Frame: Frame, Rank: TextLabel, Name: TextLabel, Score: TextLabel }
type Look = { Title: string, Color: Color3 }

const FONT = Enum.Font.FredokaOne
const NIGHT = Color3.fromRGB(26, 30, 38)
const STRIPE = Color3.fromRGB(40, 46, 56)
const OWN_ROW = Color3.fromRGB(64, 84, 112)
const WHITE = Color3.new(1, 1, 1)
const MEDALS = {
	Color3.fromRGB(255, 205, 84),
	Color3.fromRGB(214, 222, 236),
	Color3.fromRGB(232, 160, 104),
}
const LOOKS: { [string]: Look } = {
	RunnerWins = { Title = "Runner Wins", Color = Color3.fromRGB(112, 168, 146) },
	DriverWins = { Title = "Driver Wins", Color = Color3.fromRGB(196, 104, 96) },
	Knockouts = { Title = "Most Knockouts", Color = Color3.fromRGB(214, 170, 92) },
}
const HEADER_SHARE = 0.15
const ROW_SHARE = (1 - HEADER_SHARE - 0.03) / (LeaderboardTypes.Size + 1)

local Module = {}

const player = Players.LocalPlayer

local function addText(
	parent: Instance,
	x: number,
	width: number,
	color: Color3,
	alignment: Enum.TextXAlignment
): TextLabel
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Position = UDim2.fromScale(x, 0.12)
	label.Size = UDim2.fromScale(width, 0.76)
	label.Font = FONT
	label.TextScaled = true
	label.TextColor3 = color
	label.TextXAlignment = alignment
	label.Text = ""
	label.Parent = parent
	return label
end

local function addRow(board: Frame, index: number): Row
	local frame = Instance.new("Frame")
	frame.Position = UDim2.fromScale(0.03, HEADER_SHARE + 0.015 + ROW_SHARE * (index - 1))
	frame.Size = UDim2.fromScale(0.94, ROW_SHARE * 0.92)
	frame.BackgroundColor3 = STRIPE
	frame.BackgroundTransparency = if index % 2 == 0 then 1 else 0
	frame.BorderSizePixel = 0
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.25, 0)
	corner.Parent = frame
	frame.Parent = board
	return {
		Frame = frame,
		Rank = addText(frame, 0.02, 0.12, MEDALS[index] or WHITE, Enum.TextXAlignment.Center),
		Name = addText(frame, 0.17, 0.56, WHITE, Enum.TextXAlignment.Left),
		Score = addText(frame, 0.75, 0.22, MEDALS[index] or WHITE, Enum.TextXAlignment.Right),
	}
end

local function readEntries(stat: string): { Entry }
	local encoded = ReplicatedStorage.Leaderboards:GetAttribute(stat)
	return if typeof(encoded) == "string" then HttpService:JSONDecode(encoded) else {}
end

local function build(screen: BasePart, stat: string)
	local look = LOOKS[stat]
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Leaderboard" .. stat
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 26
	gui.LightInfluence = 0
	local board = Instance.new("Frame")
	board.Size = UDim2.fromScale(1, 1)
	board.BackgroundColor3 = NIGHT
	board.BorderSizePixel = 0
	board.Parent = gui

	local header = Instance.new("Frame")
	header.Size = UDim2.fromScale(1, HEADER_SHARE)
	header.BackgroundColor3 = look.Color
	header.BorderSizePixel = 0
	header.Parent = board
	addText(header, 0.05, 0.9, NIGHT, Enum.TextXAlignment.Center).Text = look.Title

	local rows: { Row } = {}
	for index = 1, LeaderboardTypes.Size do
		table.insert(rows, addRow(board, index))
	end
	local own = addRow(board, LeaderboardTypes.Size + 1)
	own.Frame.BackgroundTransparency = 0
	own.Frame.BackgroundColor3 = OWN_ROW
	own.Name.Text = "You"

	local function refresh()
		local entries = readEntries(stat)
		for index, row in rows do
			local entry: Entry? = entries[index]
			row.Rank.Text = tostring(index)
			row.Name.Text = if entry then entry.Name else "-"
			row.Score.Text = if entry then formatNumber(entry.Score) else ""
		end
		local score = player:GetAttribute(stat)
		own.Score.Text = formatNumber(if typeof(score) == "number" then score else 0)
	end
	ReplicatedStorage.Leaderboards:GetAttributeChangedSignal(stat):Connect(refresh)
	player:GetAttributeChangedSignal(stat):Connect(refresh)
	refresh()
	gui.Parent = screen
end

local function onScreenAdded(screen: Instance)
	local stat = screen:GetAttribute("Stat")
	if screen:IsA("BasePart") and typeof(stat) == "string" and LOOKS[stat] then
		build(screen, stat)
	end
end

function Module:Start()
	CollectionService:GetInstanceAddedSignal("LeaderboardScreen"):Connect(onScreenAdded)
	for _, screen in CollectionService:GetTagged("LeaderboardScreen") do
		onScreenAdded(screen)
	end
end

return Module
