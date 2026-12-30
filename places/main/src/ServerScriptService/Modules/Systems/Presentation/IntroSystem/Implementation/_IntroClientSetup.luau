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
const SceneClientService = require("../SystemPackage/SceneClientService")
const ShotClientService = require("../SystemPackage/ShotClientService")
const SettingsClientService = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/SettingsSystem/SystemPackage/SettingsClientService"
)
const SkipClientService = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/SkipSystem/SystemPackage/SkipClientService"
)

type Shot = ShotClientService.Shot

const TITLE_DELAY = 0.7
const TITLE_SECONDS = 6
const SHORT_TITLE_SECONDS = 3.2
-- An intro with less time than this only has room for its first and last shot.
const FULL_INTRO_SECONDS = 6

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
		-- Through the castle gate and up to the Golden Scoop, which is what it is all for.
		{
			Seconds = 2.2,
			FieldOfView = 62,
			From = {
				Eye = crest + Vector3.new(0, 14, 34),
				Target = crest + Vector3.new(0, 34, -184),
			},
			To = {
				Eye = crest + Vector3.new(0, 92, -136),
				Target = HillLayout.ScoopPerch,
			},
		},
	}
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
	SceneClientService:SetGuisShown(false)
	local isSkipped = false
	SkipClientService:Show(function()
		isSkipped = true
		BurnTitleClientService:Hide()
		ShotClientService:Stop()
	end)
	task.delay(TITLE_DELAY, function()
		if not isSkipped and typeof(mapName) == "string" then
			BurnTitleClientService:ShowAsync(mapName, titleSeconds, isStill)
		end
	end)
	ShotClientService:PlayAsync(shots, isStill)
	SceneClientService:ReturnCamera()
	SceneClientService:SetGuisShown(true)
end

function Module:Start()
	local state = ReplicatedStorage.RoundState
	state:GetAttributeChangedSignal("Phase"):Connect(function()
		if state:GetAttribute("Phase") ~= "Intro" then
			SkipClientService:Hide()
		elseif player:GetAttribute("Activity") == "Round" then
			playAsync()
		end
	end)
end

return Module
