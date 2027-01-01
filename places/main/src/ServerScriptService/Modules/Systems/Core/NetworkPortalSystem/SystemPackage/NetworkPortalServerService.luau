--!strict

--[[
	The way back to OPN Hub: a portal for whoever walks into it, or straight there.
]]

const Players = game:GetService("Players")
const RunService = game:GetService("RunService")
const TeleportService = game:GetService("TeleportService")

const NetworkPortalRules = require("./NetworkPortalRules")

const FRAME_COLOR = Color3.fromRGB(48, 36, 92)
const GLOW_COLOR = Color3.fromRGB(160, 96, 255)
const TITLE_COLOR = Color3.fromRGB(255, 214, 64)
-- Where somebody lands when a trip fails: in front of the portal, not in it.
const STEP_BACK = CFrame.new(0, 0, -9)
const STUDIO_TRIP_SECONDS = 2

-- Whoever is on the way.
local travellers: { [Player]: boolean? } = {}
-- The portal each of them went into, if any, for sending them back out.
local portalParts: { [Player]: BasePart? } = {}
local hubPlaceId: number? = nil

local function addPart(
	model: Model,
	name: string,
	size: Vector3,
	frame: CFrame,
	color: Color3
): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.Size = size
	part.CFrame = frame
	part.Color = color
	part.Material = Enum.Material.SmoothPlastic
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = model
	return part
end

local function addText(sign: Part, text: string, color: Color3)
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
		local gui = Instance.new("SurfaceGui")
		gui.Face = face
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 40
		gui.LightInfluence = 0
		local label = Instance.new("TextLabel")
		label.Size = UDim2.fromScale(1, 1)
		label.BackgroundTransparency = 1
		label.Font = Enum.Font.FredokaOne
		label.Text = text
		label.TextColor3 = color
		label.TextScaled = true
		label.Parent = gui
		gui.Parent = sign
	end
end

-- Stands on the ground at the frame and faces the way it looks.
local function build(ground: CFrame): (Model, BasePart)
	local model = Instance.new("Model")
	model.Name = "NetworkPortal"
	addPart(model, "Base", Vector3.new(12, 0.4, 3.4), ground * CFrame.new(0, 0.2, 0), FRAME_COLOR)
	for _, side in { -1, 1 } do
		addPart(
			model,
			"Post",
			Vector3.new(1.4, 10, 1.8),
			ground * CFrame.new(side * 5, 5.4, 0),
			FRAME_COLOR
		)
	end
	local title = addPart(
		model,
		"Title",
		Vector3.new(12, 2.6, 1.8),
		ground * CFrame.new(0, 11.7, 0),
		FRAME_COLOR
	)
	addText(title, "OPN HUB", TITLE_COLOR)

	local portal = addPart(
		model,
		"Portal",
		Vector3.new(8.6, 10, 0.6),
		ground * CFrame.new(0, 5.4, 0),
		GLOW_COLOR
	)
	portal.Material = Enum.Material.Neon
	portal.Transparency = 0.3
	portal.CanCollide = false
	portal.CastShadow = false
	local light = Instance.new("SurfaceLight")
	light.Face = Enum.NormalId.Front
	light.Color = GLOW_COLOR
	light.Brightness = 2
	light.Range = 14
	light.Angle = 120
	light.Parent = portal
	return model, portal
end

-- What has to be done before a player goes, such as saving.
local prepareAsync: ((player: Player) -> ())? = nil

local function onTripFailed(player: Player)
	if not travellers[player] then
		return
	end
	local portalPart = portalParts[player]
	travellers[player] = nil
	portalParts[player] = nil
	if portalPart and player.Character then
		player.Character:PivotTo(portalPart.CFrame * STEP_BACK)
	end
	local failures = player:GetAttribute(NetworkPortalRules.FailuresAttribute)
	player:SetAttribute(
		NetworkPortalRules.FailuresAttribute,
		(if typeof(failures) == "number" then failures else 0) + 1
	)
	player:SetAttribute(NetworkPortalRules.LeavingAttribute, nil)
end

local function travelAsync(player: Player, placeId: number)
	if prepareAsync then
		prepareAsync(player)
	end
	if RunService:IsStudio() then
		-- Studio can't teleport, so a test shows the trip and comes back.
		task.wait(STUDIO_TRIP_SECONDS)
		onTripFailed(player)
		return
	end
	-- Throws when Roblox is down or the hub doesn't let this player in.
	local isStarted, message = pcall(function()
		TeleportService:TeleportAsync(placeId, { player })
	end)
	if not isStarted then
		warn(`{player.Name} couldn't go to the hub: {message}`)
		onTripFailed(player)
	end
end

local Module = {}

--[[
	Sets what runs before every trip. The trip waits for it.
]]
function Module:SetBeforeTrip(newPrepareAsync: (player: Player) -> ())
	prepareAsync = newPrepareAsync
end

--[[
	Takes a player to the hub from wherever they are.
]]
function Module:SendToHub(player: Player)
	assert(hubPlaceId, "Place a portal first, which says which hub to go to")
	if travellers[player] then
		return
	end
	travellers[player] = true
	player:SetAttribute(NetworkPortalRules.LeavingAttribute, true)
	task.spawn(travelAsync, player, hubPlaceId)
end

--[[
	Stands a portal on the ground at a frame, facing the way the frame looks. The
	game's own live universe id says which of the two hubs it leads to.
]]
function Module:Place(ground: CFrame, productionUniverseId: number): Model
	hubPlaceId = NetworkPortalRules.getHubPlaceId(game.GameId, productionUniverseId)
	local model, portal = build(ground)
	portal.Touched:Connect(function(hit)
		local character = hit:FindFirstAncestorOfClass("Model")
		local player = if character then Players:GetPlayerFromCharacter(character) else nil
		if not player or travellers[player] then
			return
		end
		portalParts[player] = portal
		Module:SendToHub(player)
	end)
	model.Parent = workspace
	return model
end

function Module:Init()
	TeleportService.TeleportInitFailed:Connect(function(player, result, message)
		if travellers[player] then
			warn(`{player.Name}'s trip to the hub failed ({result.Name}): {message}`)
			onTripFailed(player)
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		travellers[player] = nil
		portalParts[player] = nil
	end)
end

return Module
