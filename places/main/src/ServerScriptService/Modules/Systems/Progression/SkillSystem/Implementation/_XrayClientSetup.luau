--!strict

const CollectionService = game:GetService("CollectionService")
const Players = game:GetService("Players")
const RunService = game:GetService("RunService")

const HillLayout = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/HillSystem/SystemPackage/HillLayout"
)
const Shapes = require("@game/ServerScriptService/Modules/Utilities/Shapes")
const playLocalSound = require("@game/ServerScriptService/Modules/Utilities/playLocalSound")

const SECRET_TAGS = { "SecretDoor", "WeaponPickup" }
const RED = Color3.fromRGB(255, 50, 44)
const RIM = Color3.fromRGB(255, 190, 180)
const FILL_TRANSPARENCY = 0.35
const RANGE = 170 -- studs, about four havens up the hill
const DOT_EVERY = 2 -- points of a trail's curve
const FADE_SECONDS = 0.5

local Module = {}

local player = Players.LocalPlayer
local shown: Folder? = nil

local function addHighlight(target: Instance, folder: Folder)
	local highlight = Instance.new("Highlight")
	highlight.Adornee = target
	highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	highlight.FillColor = RED
	highlight.OutlineColor = RIM
	highlight.FillTransparency = FILL_TRANSPARENCY
	highlight.Parent = folder
end

-- Red footprints of light along the way a hidden door leads.
local function addTrails(folder: Folder)
	local model = Instance.new("Model")
	model.Name = "Trails"
	for _, cubby in HillLayout.getCubbies() do
		for _, trail in HillLayout.getTrails(cubby) do
			for index = 1, #trail, DOT_EVERY do
				local point = trail[index]
				local spot = HillLayout.toWorld(point.X, 1.4, point.Z)
				Shapes.block("Dot", Vector3.new(1.1, 0.4, 1.1), CFrame.new(spot), RED, {
					Material = Enum.Material.Neon,
				}).Parent =
					model
			end
		end
	end
	model.Parent = folder
	addHighlight(model, folder)
end

local function show(position: Vector3): Folder
	local folder = Instance.new("Folder")
	folder.Name = "Xray"
	for _, tag in SECRET_TAGS do
		for _, secret in CollectionService:GetTagged(tag) do
			if
				secret:IsA("BasePart")
				and secret:IsDescendantOf(workspace)
				and secret.Transparency < 1
				and (secret.Position - position).Magnitude < RANGE
			then
				addHighlight(secret, folder)
			end
		end
	end
	addTrails(folder)
	folder.Parent = workspace
	playLocalSound("Scan")
	return folder
end

local function update()
	local character = player.Character
	local scanUntil = character and character:GetAttribute("XrayUntil")
	local left = if typeof(scanUntil) == "number"
		then scanUntil - workspace:GetServerTimeNow()
		else 0
	if left <= 0 then
		if shown then
			shown:Destroy()
			shown = nil
		end
		return
	end
	if not shown and character then
		shown = show(character:GetPivot().Position)
	end
	if shown and left < FADE_SECONDS then
		for _, child in shown:GetChildren() do
			if child:IsA("Highlight") then
				local share = left / FADE_SECONDS
				child.FillTransparency = 1 - (1 - FILL_TRANSPARENCY) * share
				child.OutlineTransparency = 1 - share
			end
		end
	end
end

function Module:Init()
	RunService.Heartbeat:Connect(update)
end

return Module
