--!strict

const Lighting = game:GetService("Lighting")
const ReplicatedStorage = game:GetService("ReplicatedStorage")
const RunService = game:GetService("RunService")

const HillLayout = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/HillSystem/SystemPackage/HillLayout"
)
const HubLayout =
	require("@game/ServerScriptService/Modules/Systems/Gameplay/HubSystem/SystemPackage/HubLayout")

type Look = {
	ClockTime: number,
	Latitude: number,
	Brightness: number,
	Ambient: Color3,
	OutdoorAmbient: Color3,
	AirColor: Color3,
	AirDecay: Color3,
	Density: number,
	Haze: number,
	Glare: number,
	Tint: Color3,
	Contrast: number,
	Saturation: number,
	Sky: ("Ashy" | "Starry")?, -- swaps the plain blue sky for another
}

const DAY: Look = {
	ClockTime = 15.6,
	Latitude = 30,
	Brightness = 2.15,
	Ambient = Color3.fromRGB(112, 114, 122),
	OutdoorAmbient = Color3.fromRGB(156, 160, 166),
	AirColor = Color3.fromRGB(190, 206, 222),
	AirDecay = Color3.fromRGB(142, 152, 166),
	Density = 0.26,
	Haze = 1.2,
	Glare = 0.1,
	Tint = Color3.fromRGB(255, 250, 244),
	Contrast = 0.04,
	Saturation = -0.06,
}
-- A day with candy floss along the horizon.
const SWEET: Look = table.clone(DAY)
SWEET.AirColor = Color3.fromRGB(246, 208, 226)
SWEET.AirDecay = Color3.fromRGB(206, 160, 190)
SWEET.Haze = 1.5
SWEET.Saturation = -0.1
-- A latitude at the pole is the only one that puts a low sun over the sea,
-- behind the runners.
const SUNSET: Look = {
	ClockTime = 17,
	Latitude = 90,
	Brightness = 2.1,
	Ambient = Color3.fromRGB(122, 112, 116),
	OutdoorAmbient = Color3.fromRGB(160, 146, 146),
	AirColor = Color3.fromRGB(255, 200, 140),
	AirDecay = Color3.fromRGB(196, 118, 92),
	Density = 0.3,
	Haze = 2.2,
	Glare = 0.6,
	Tint = Color3.fromRGB(255, 246, 236),
	Contrast = 0.04,
	Saturation = -0.06,
}
-- A cool morning, with fog that swallows the far hills and the bridge towers.
const MORNING: Look = {
	ClockTime = 10,
	Latitude = 35,
	Brightness = 2.05,
	Ambient = Color3.fromRGB(116, 118, 124),
	OutdoorAmbient = Color3.fromRGB(156, 158, 164),
	AirColor = Color3.fromRGB(206, 214, 222),
	AirDecay = Color3.fromRGB(162, 172, 184),
	Density = 0.36,
	Haze = 2.1,
	Glare = 0.15,
	Tint = Color3.fromRGB(255, 252, 248),
	Contrast = 0.04,
	Saturation = -0.04,
}
-- Under an ash cloud: a dark sky for the lava to glow against, over ground light
-- enough to spot a runner at the far end of the road.
const ERUPTION: Look = {
	ClockTime = 16.6,
	Latitude = 90,
	Brightness = 2.4,
	Ambient = Color3.fromRGB(186, 162, 152),
	OutdoorAmbient = Color3.fromRGB(206, 180, 168),
	AirColor = Color3.fromRGB(196, 112, 84),
	AirDecay = Color3.fromRGB(104, 50, 46),
	Density = 0.3,
	Haze = 2.4,
	Glare = 0.2,
	Tint = Color3.fromRGB(255, 246, 238),
	Contrast = 0.02,
	Saturation = -0.05,
	Sky = "Ashy",
}
-- A clear night. The moon hangs over the sea, and the light on the ground is far
-- brighter than a real night, so nobody loses the truck or a runner in the dark.
const STARRY: Look = {
	ClockTime = 0.6,
	Latitude = 20,
	Brightness = 2.5,
	Ambient = Color3.fromRGB(150, 146, 166),
	OutdoorAmbient = Color3.fromRGB(166, 164, 190),
	AirColor = Color3.fromRGB(70, 112, 190),
	AirDecay = Color3.fromRGB(34, 58, 130),
	Density = 0.3,
	Haze = 2,
	Glare = 0,
	Tint = Color3.fromRGB(255, 250, 248),
	Contrast = 0.03,
	Saturation = -0.1,
	Sky = "Starry",
}
-- Late light over the ice cream: a violet sky, and warm sun on the sweets.
const DESSERT: Look = {
	ClockTime = 16.7,
	Latitude = 90,
	Brightness = 1.8,
	Ambient = Color3.fromRGB(124, 110, 128),
	OutdoorAmbient = Color3.fromRGB(156, 142, 160),
	AirColor = Color3.fromRGB(244, 178, 214),
	AirDecay = Color3.fromRGB(136, 92, 168),
	Density = 0.28,
	Haze = 2,
	Glare = 0.2,
	Tint = Color3.fromRGB(255, 250, 248),
	Contrast = 0.06,
	Saturation = -0.14,
}
const MAP_LOOKS: { [string]: Look? } = {
	StorybookForest = SWEET,
	SunnyPier = SUNSET,
	SanFrancisco = MORNING,
	MountKaboom = ERUPTION,
	StarfallSteps = STARRY,
	SundaeSummit = DESSERT,
}
-- What castle grounds pull every map's look toward: a stormy, violet sky over ground
-- as bright as the rest of the hill, so the castle and every attack stay easy to see.
const GLOOM = {
	-- The light comes from behind the runners, onto the front of the castle.
	ClockTime = 16.2,
	Latitude = 90,
	Brightness = 1, -- a share of the map's own
	Ambient = Color3.fromRGB(150, 140, 160),
	OutdoorAmbient = Color3.fromRGB(196, 184, 202),
	AirColor = Color3.fromRGB(162, 116, 196),
	AirDecay = Color3.fromRGB(98, 62, 146),
	Density = 0.32,
	Haze = 2.4,
	Tint = Color3.fromRGB(255, 246, 250),
}
const CLOUDS = Color3.fromRGB(235, 240, 245)
const GLOOMY_CLOUDS = Color3.fromRGB(190, 150, 214)
const GLOOM_SECONDS = 1.6
const CHECK_SECONDS = 0.05
const HUB_REACH = 1500

local Module = {}

local shown: Look? = nil
local gloom = 0
local shownGloom = 0

-- Roblox's own plain backdrop, which takes on the color of the light. The same
-- picture on every side keeps the corners of the sky from showing.
local ashSky
do
	ashSky = Instance.new("Sky")
	ashSky.Name = "AshSky"
	ashSky.SkyboxBk = "rbxasset://textures/sky/indoor512_up.tex"
	ashSky.SkyboxDn = "rbxasset://textures/sky/indoor512_up.tex"
	ashSky.SkyboxFt = "rbxasset://textures/sky/indoor512_up.tex"
	ashSky.SkyboxLf = "rbxasset://textures/sky/indoor512_up.tex"
	ashSky.SkyboxRt = "rbxasset://textures/sky/indoor512_up.tex"
	ashSky.SkyboxUp = "rbxasset://textures/sky/indoor512_up.tex"
	ashSky.CelestialBodiesShown = false
	ashSky.StarCount = 0
end

-- Roblox's own sky with as many stars as it can draw.
local starrySky
do
	starrySky = Instance.new("Sky")
	starrySky.Name = "StarrySky"
	starrySky.StarCount = 5000
	starrySky.MoonAngularSize = 16
end

local function getLook(): Look
	local camera = workspace.CurrentCamera
	if not camera or (camera.CFrame.Position - HubLayout.Center).Magnitude < HUB_REACH then
		return DAY
	end
	local hill = workspace:FindFirstChild("Hill")
	local mapId = hill and hill:GetAttribute("MapId")
	return if typeof(mapId) == "string" then MAP_LOOKS[mapId] or DAY else DAY
end

local function mix(look: Look, share: number): Look
	local mixed = table.clone(look)
	mixed.Brightness = look.Brightness * (1 - share * (1 - GLOOM.Brightness))
	mixed.Ambient = look.Ambient:Lerp(GLOOM.Ambient, share * 0.7)
	mixed.OutdoorAmbient = look.OutdoorAmbient:Lerp(GLOOM.OutdoorAmbient, share * 0.7)
	mixed.AirColor = look.AirColor:Lerp(GLOOM.AirColor, share * 0.75)
	mixed.AirDecay = look.AirDecay:Lerp(GLOOM.AirDecay, share * 0.75)
	mixed.Density = look.Density + (GLOOM.Density - look.Density) * share
	mixed.Haze = look.Haze + (GLOOM.Haze - look.Haze) * share
	mixed.Glare = look.Glare * (1 - share)
	mixed.Tint = look.Tint:Lerp(GLOOM.Tint, share)
	-- A night map keeps its stars, under the brighter ground light.
	if share > 0.5 and look.Sky ~= "Starry" then
		mixed.ClockTime = GLOOM.ClockTime
		mixed.Latitude = GLOOM.Latitude
		mixed.Sky = nil
	end
	return mixed
end

-- Whether the castle's shadow hangs over the view: past its gate, and everywhere
-- while the boss is up.
local function isGloomy(): boolean
	local camera = workspace.CurrentCamera
	if not camera or not workspace:FindFirstChild("Hill") then
		return false
	end
	local position = camera.CFrame.Position
	if (position - HubLayout.Center).Magnitude < HUB_REACH then
		return false
	end
	local state = ReplicatedStorage.RoundState
	local stage = state:GetAttribute("BossStage")
	if stage == "Falling" or stage == "Scoop" or state:GetAttribute("Phase") == "Results" then
		return false
	end
	return stage ~= nil or HillLayout.hasCrossed(position)
end

-- Looks switch at once, because the camera jumps between places too.
local function show(look: Look)
	Lighting.ClockTime = look.ClockTime
	Lighting.GeographicLatitude = look.Latitude
	Lighting.Brightness = look.Brightness
	Lighting.Ambient = look.Ambient
	Lighting.OutdoorAmbient = look.OutdoorAmbient
	ashSky.Parent = if look.Sky == "Ashy" then Lighting else nil
	starrySky.Parent = if look.Sky == "Starry" then Lighting else nil
	local clouds = workspace.Terrain:FindFirstChildOfClass("Clouds")
	if clouds then
		clouds.Enabled = look.Sky ~= "Starry"
		clouds.Color = CLOUDS:Lerp(GLOOMY_CLOUDS, gloom)
	end
	local air = Lighting:FindFirstChildOfClass("Atmosphere")
	if air then
		air.Color = look.AirColor
		air.Decay = look.AirDecay
		air.Density = look.Density
		air.Haze = look.Haze
		air.Glare = look.Glare
	end
	local grade = Lighting:FindFirstChildOfClass("ColorCorrectionEffect")
	if grade then
		grade.TintColor = look.Tint
		grade.Contrast = look.Contrast
		grade.Saturation = look.Saturation
	end
end

function Module:Start()
	local sinceCheck = 0
	RunService.Heartbeat:Connect(function(deltaTime: number)
		sinceCheck += deltaTime
		if sinceCheck < CHECK_SECONDS then
			return
		end
		local step = sinceCheck / GLOOM_SECONDS
		sinceCheck = 0
		local look = getLook()
		gloom = math.clamp(gloom + (if isGloomy() then step else -step), 0, 1)
		if look ~= shown or gloom ~= shownGloom then
			shown = look
			shownGloom = gloom
			show(mix(look, gloom))
		end
	end)
end

return Module
