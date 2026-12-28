--!strict

const GuiService = game:GetService("GuiService")
const Players = game:GetService("Players")
const ReplicatedStorage = game:GetService("ReplicatedStorage")

const BurnTitleClientService = require("../SystemPackage/BurnTitleClientService")
const HillCourse = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/HillSystem/SystemPackage/HillCourse"
)
const HillLayout = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/HillSystem/SystemPackage/HillLayout"
)
const ShotClientService = require("../SystemPackage/ShotClientService")
const SettingsClientService = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/SettingsSystem/SystemPackage/SettingsClientService"
)

type Shot = ShotClientService.Shot

const HIDDEN_GUIS = { "Hud", "Wallet" }
const TITLE_DELAY = 0.7
const TITLE_SECONDS = 6
const SHORT_TITLE_SECONDS = 3.2
-- An intro with less time than this only has room for its first and last shot.
const FULL_INTRO_SECONDS = 6
const RUNNER_VIEW = 70

local Module = {}

local player = Players.LocalPlayer

-- Both maps share a layout, so the same moves show off either one. Together the
-- shots last as long as the Intro phase.
local function getShots(): { Shot }
	local at = HillLayout.toWorld
	local crest = HillLayout.CrestPosition
	-- Houses stand in the way of the usual low shot, so it flies up the stairs.
	local hasStairs = #HillCourse.getCurrent().Terraces > 0
	local street = if hasStairs
		then {
			From = { Eye = at(0, 13, 48), Target = at(0, 13, 130) },
			To = { Eye = at(0, 15, 140), Target = at(0, 13, 230) },
		}
		else {
			From = { Eye = at(16, 9, 85), Target = at(-34, 9, 118) },
			To = { Eye = at(16, 9, 135), Target = at(-34, 9, 168) },
		}
	return {
		-- A drone coming in over the start and up the hill.
		{
			Seconds = 2.2,
			FieldOfView = 65,
			From = { Eye = Vector3.new(30, 62, 190), Target = at(0, 0, 60) },
			To = { Eye = Vector3.new(8, 58, 95), Target = at(0, 0, 170) },
		},
		-- Low along the street, past the buildings.
		{
			Seconds = 2,
			FieldOfView = 60,
			From = street.From,
			To = street.To,
		},
		-- Straight down on the whole route.
		{
			Seconds = 1.6,
			FieldOfView = 60,
			From = { Eye = at(-26, 135, 190), Target = at(0, 0, 225) },
			To = { Eye = at(26, 150, 235), Target = at(0, 0, 265) },
		},
		-- From the top, looking back at the sea or the mountains.
		{
			Seconds = 2.2,
			FieldOfView = 70,
			From = { Eye = crest + Vector3.new(-14, 26, 12), Target = Vector3.new(0, 40, 160) },
			To = { Eye = crest + Vector3.new(10, 40, 4), Target = Vector3.new(0, 28, 260) },
		},
	}
end

local function setGuisShown(isShown: boolean)
	local playerGui = player:FindFirstChild("PlayerGui")
	for _, name in HIDDEN_GUIS do
		local gui = playerGui and playerGui:FindFirstChild(name)
		if gui and gui:IsA("ScreenGui") then
			gui.Enabled = isShown
		end
	end
end

-- The truck's own camera takes over by itself. A runner's needs handing back.
local function returnCamera()
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local camera = workspace.CurrentCamera
	if character and character:GetAttribute("IsRunner") and root and root:IsA("BasePart") then
		camera.FieldOfView = RUNNER_VIEW
		camera.CFrame = CFrame.lookAlong(root.Position, Vector3.new(0, -0.15, -1))
		camera.CameraType = Enum.CameraType.Custom
	end
end

local function isShort(): boolean
	local endsAt = ReplicatedStorage.RoundState:GetAttribute("EndsAt")
	return typeof(endsAt) == "number" and endsAt - workspace:GetServerTimeNow() < FULL_INTRO_SECONDS
end

local function playAsync()
	local shots = getShots()
	local titleSeconds = TITLE_SECONDS
	if isShort() then
		shots = { shots[1], shots[#shots] }
		titleSeconds = SHORT_TITLE_SECONDS
	end
	local isStill = GuiService.ReducedMotionEnabled or SettingsClientService:Get().HasCalmCamera
	local mapName = ReplicatedStorage.RoundState:GetAttribute("MapName")
	setGuisShown(false)
	task.delay(TITLE_DELAY, function()
		if typeof(mapName) == "string" then
			BurnTitleClientService:ShowAsync(mapName, titleSeconds, isStill)
		end
	end)
	ShotClientService:PlayAsync(shots, isStill)
	returnCamera()
	setGuisShown(true)
end

function Module:Start()
	local state = ReplicatedStorage.RoundState
	state:GetAttributeChangedSignal("Phase"):Connect(function()
		if
			state:GetAttribute("Phase") == "Intro"
			and player:GetAttribute("Activity") == "Round"
		then
			playAsync()
		end
	end)
end

return Module
