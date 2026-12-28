--!strict

const GuiService = game:GetService("GuiService")
const Players = game:GetService("Players")
const ReplicatedStorage = game:GetService("ReplicatedStorage")
const TweenService = game:GetService("TweenService")

const AnnouncerClientService = require("../SystemPackage/AnnouncerClientService")
const HudView = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/HudSystem/SystemPackage/HudView"
)

const ELIMINATED_LINE = "Player eliminated!"
const LAST_LINE = "Last person standing!"
const ELIMINATED_COLOR = Color3.fromRGB(255, 176, 176)
const LAST_COLOR = Color3.fromRGB(255, 214, 110)
const SHOWN_SECONDS = 1.9
const LAST_SHOWN_SECONDS = 3
const FADE_SECONDS = 0.25

type News = { Title: string, Detail: string, Color: Color3, Seconds: number }

local Module = {}

local player = Players.LocalPlayer
local waiting: { News } = {}
local isShowing = false
local banner: TextLabel
local scale: UIScale

local function showAllAsync()
	while #waiting > 0 do
		local news = table.remove(waiting, 1) :: News
		banner.Text = `{news.Title}\n<font size="20" color="#FFFAF0">{news.Detail}</font>`
		banner.TextColor3 = news.Color
		-- Lower while the boss's health bar is up.
		local hasBoss = ReplicatedStorage.RoundState:GetAttribute("BossStage") ~= nil
		banner.Position = UDim2.fromScale(0.5, if hasBoss then 0.38 else 0.27)
		banner.Visible = true
		AnnouncerClientService:Say(news.Title)
		if not GuiService.ReducedMotionEnabled then
			scale.Scale = 0.7
			TweenService
				:Create(scale, TweenInfo.new(FADE_SECONDS, Enum.EasingStyle.Back), { Scale = 1 })
				:Play()
		end
		task.wait(news.Seconds)
		banner.Visible = false
	end
	isShowing = false
end

local function escape(name: string): string
	return (string.gsub(string.gsub(name, "&", "&amp;"), "<", "&lt;"))
end

-- One after the other, since the last hit of a chase can bring both.
local function add(news: News)
	table.insert(waiting, news)
	if not isShowing then
		isShowing = true
		task.spawn(showAllAsync)
	end
end

local function onElimination(name: string, lastName: string?, lastPlayer: Player?)
	local activity = player:GetAttribute("Activity")
	if activity ~= "Round" and activity ~= "Watching" then
		return
	end
	add({
		Title = ELIMINATED_LINE,
		Detail = escape(name),
		Color = ELIMINATED_COLOR,
		Seconds = SHOWN_SECONDS,
	})
	if lastName then
		add({
			Title = LAST_LINE,
			Detail = if lastPlayer == player then "It's all up to you!" else escape(lastName),
			Color = LAST_COLOR,
			Seconds = LAST_SHOWN_SECONDS,
		})
	end
end

function Module:Start()
	AnnouncerClientService:Prepare({ ELIMINATED_LINE, LAST_LINE })
	task.spawn(function()
		local gui = Instance.new("ScreenGui")
		gui.Name = "Elimination"
		gui.ResetOnSpawn = false
		gui.DisplayOrder = 4
		gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
		banner = HudView.createLabel("Banner", 34, gui)
		banner.RichText = true
		banner.AnchorPoint = Vector2.new(0.5, 0.5)
		banner.Position = UDim2.fromScale(0.5, 0.27)
		banner.Visible = false
		scale = Instance.new("UIScale")
		scale.Parent = banner
		gui.Parent = player:WaitForChild("PlayerGui")
		ReplicatedStorage.Remotes.Elimination.OnClientEvent:Connect(onElimination)
	end)
end

return Module
