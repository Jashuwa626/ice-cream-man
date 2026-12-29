--!strict

const UserInputService = game:GetService("UserInputService")

const InkClientService = require("../SystemPackage/InkClientService")

-- Phones and tablets draw fewer.
const MOST_LINES = 120
const MOST_TOUCH_LINES = 40
-- A line is as many pixels wide on a small screen, so it looks thicker there.
const TOUCH_FADE = 0.15
const FLAT_HEIGHT = 1.3
const GROUND_WIDTH = 64
const FOLDERS = { Hill = true, MapScenery = true, HubScenery = true }
-- Parts other code finds by name right under their folder, and ground.
const LOOSE = {
	FallenCone = true,
	Land = true,
	FarTree = true,
	Petal = true,
	Pollen = true,
	Fleck = true,
	Road = true,
	Rut = true,
	Trail = true,
	Verge = true,
	Shoulder = true,
}
const ACTORS = { Truck = true, Boss = true, BossProp = true, BossThrone = true }

local Module = {}

local function canInk(part: BasePart): boolean
	local size = part.ExtentsSize
	return part.Transparency < 0.5
		and not LOOSE[part.Name]
		-- A line would give a secret away.
		and not part:HasTag("SecretDoor")
		and not part:HasTag("Coin")
		and size.Y > FLAT_HEIGHT
		and math.max(size.X, size.Z) < GROUND_WIDTH
end

local function onChildAdded(child: Instance)
	if FOLDERS[child.Name] then
		InkClientService:AddFolder(child, { "Castle" }, canInk)
	end
end

local function isVanished(character: Instance): boolean
	local vanishedUntil = character:GetAttribute("VanishedUntil")
	return typeof(vanishedUntil) == "number" and vanishedUntil > workspace:GetServerTimeNow()
end

local function getActors(): { Instance }
	local actors: { Instance } = {}
	for _, child in workspace:GetChildren() do
		if child:GetAttribute("IsOffstage") then
			continue
		end
		local isCharacter = child:IsA("Model") and child:FindFirstChildOfClass("Humanoid") ~= nil
		if ACTORS[child.Name] or isCharacter and not isVanished(child) then
			table.insert(actors, child)
		elseif child.Name == "Parade" then
			for _, marcher in child:GetChildren() do
				if marcher.Name == "Marcher" or ACTORS[marcher.Name] then
					table.insert(actors, marcher)
				end
			end
		end
	end
	return actors
end

function Module:Start()
	workspace.ChildAdded:Connect(onChildAdded)
	for _, child in workspace:GetChildren() do
		onChildAdded(child)
	end
	InkClientService:SetActors(getActors)
	const isTouch = UserInputService.TouchEnabled
	InkClientService:Run(
		if isTouch then MOST_TOUCH_LINES else MOST_LINES,
		if isTouch then TOUCH_FADE else 0
	)
end

return Module
