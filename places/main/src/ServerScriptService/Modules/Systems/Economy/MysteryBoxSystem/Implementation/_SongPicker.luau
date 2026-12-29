--!strict

const ItemCard = require("./_ItemCard")
const SettingsClientService = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/SettingsSystem/SystemPackage/SettingsClientService"
)
const TruckSongCatalog = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/VehicleSystem/SystemPackage/TruckSongCatalog"
)
const TruckTuneClientService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/VehicleSystem/SystemPackage/TruckTuneClientService"
)

const HEIGHT = 44
const BUTTON_SIZE = Vector2.new(112, 40)
const FROM = 104
const GOLD = Color3.fromRGB(255, 205, 84)
const DARK = Color3.fromRGB(78, 58, 78)
const CREAM = Color3.fromRGB(255, 250, 240)

local Module = {}

Module.Height = HEIGHT

--[[
	Adds a row that picks what the free truck plays. A tap also plays the song.
]]
function Module.build(parent: Instance): Frame
	local row = Instance.new("Frame")
	row.Name = "Songs"
	row.BackgroundTransparency = 1
	row.Size = UDim2.new(1, 0, 0, HEIGHT)
	local title =
		ItemCard.addText(row, "Truck song", 16, UDim2.new(), UDim2.fromOffset(FROM, BUTTON_SIZE.Y))
	title.TextXAlignment = Enum.TextXAlignment.Left

	local buttons: { [string]: TextButton } = {}
	local function refresh()
		local chosen = TruckSongCatalog.find(SettingsClientService:Get().TruckSong)
		for id, button in buttons do
			local isOn = id == chosen.Id
			button.BackgroundColor3 = if isOn then GOLD else DARK
			button.TextColor3 = if isOn then DARK else CREAM
		end
	end
	for index, song in TruckSongCatalog.Songs do
		local button = Instance.new("TextButton")
		button.Name = song.Id
		button.Text = song.Name
		button.Font = Enum.Font.FredokaOne
		button.TextSize = 17
		button.BorderSizePixel = 0
		button.Position = UDim2.fromOffset(FROM + (index - 1) * (BUTTON_SIZE.X + 8), 0)
		button.Size = UDim2.fromOffset(BUTTON_SIZE.X, BUTTON_SIZE.Y)
		ItemCard.addCorner(button, 12)
		button.Activated:Connect(function()
			SettingsClientService:Change({ TruckSong = song.Id })
			TruckTuneClientService:Preview(song.Id)
			refresh()
		end)
		button.Parent = row
		buttons[song.Id] = button
	end
	refresh()
	row.Destroying:Connect(function()
		TruckTuneClientService:StopPreview()
	end)
	row.Parent = parent
	return row
end

return Module
