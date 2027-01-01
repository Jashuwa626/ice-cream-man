--!strict

--[[
	Shows everybody a player opening a box. Somebody who stands on the ground with room
	in front of them is held still for it. Anybody else, such as in a car, in the air, or
	in the middle of a match, keeps playing and sees it in a corner of their own screen.

	The prize has to be saved before Show, so leaving early loses nothing.
]]

const Players = game:GetService("Players")
const ReplicatedStorage = game:GetService("ReplicatedStorage")

const BoxScene = require("./BoxScene")
const MysteryBoxModel = require("./MysteryBoxModel")

type Opening = { Root: BasePart?, Ended: { RBXScriptConnection } }

const FOLDER_NAME = "OpnBox"
-- On a player while they are held still, for other systems to leave them alone.
const OPENING_ATTRIBUTE = "IsOpeningBox"
const DIRECTIONS = 8
-- How far off the ground still counts as standing on it.
const MOST_GAP = 0.6
const LEAST_UPRIGHT = 0.9
-- Above the middle of an ordinary avatar, for arms in the air and a prize on top.
const HEADROOM = 5
const MOST_SPEED = 30

local Module = {}

local openings: { [Player]: Opening? } = {}
local folder: Folder? = nil

--[[
	Returns the folder in ReplicatedStorage with the remotes for boxes.
]]
function Module:GetFolder(): Folder
	if folder then
		return folder
	end
	local created = Instance.new("Folder")
	created.Name = FOLDER_NAME
	local event = Instance.new("RemoteEvent")
	event.Name = "Scene"
	event.Parent = created
	created.Parent = ReplicatedStorage
	folder = created
	return created
end

local function getEvent(): RemoteEvent
	return (Module:GetFolder() :: any).Scene
end

--[[
	Turns a player on the spot until the box has room in front of them. Returns where
	their middle goes, and how high that is above the floor, or nil without room.
]]
local function findStance(character: Model, root: BasePart, humanoid: Humanoid): (CFrame?, number)
	local height = humanoid.HipHeight + root.Size.Y / 2
	if
		humanoid.RigType ~= Enum.HumanoidRigType.R15
		or humanoid.Health <= 0
		or humanoid.SeatPart
		or root.Anchored
		or root.CFrame.UpVector.Y < LEAST_UPRIGHT
		or root.AssemblyLinearVelocity.Magnitude > MOST_SPEED
	then
		return nil, height
	end
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = { character }
	params.RespectCanCollide = true
	local size = height / 3
	local floor = workspace:Raycast(root.Position, Vector3.yAxis * -(height + MOST_GAP), params)
	local ceiling = workspace:Raycast(root.Position, Vector3.yAxis * HEADROOM * size, params)
	-- Whatever moves would carry the floor away from under somebody held still.
	if not floor or ceiling or not floor.Instance:IsA("BasePart") then
		return nil, height
	end
	if not (floor.Instance :: BasePart).Anchored then
		return nil, height
	end
	local overlap = OverlapParams.new()
	overlap.FilterDescendantsInstances = { character }
	overlap.RespectCanCollide = true
	local flat = root.CFrame.LookVector * Vector3.new(1, 0, 1)
	local heading = if flat.Magnitude > 0.05 then flat.Unit else -Vector3.zAxis
	local start = CFrame.lookAlong(floor.Position + Vector3.yAxis * height, heading)
	local side = MysteryBoxModel.Size * BoxScene.getBoxScale(height)
	-- Wide enough for the shoulders beside it.
	local room = Vector3.new(side + 2 * size, side, side + 0.5 * size)
	for turn = 0, DIRECTIONS - 1 do
		local stance = start * CFrame.Angles(0, turn / DIRECTIONS * math.pi * 2, 0)
		local spot = stance * BoxScene.getFloorSpot(height)
		local isFree = #workspace:GetPartBoundsInBox(
			spot * CFrame.new(0, side / 2 + 0.3, 0),
			room,
			overlap
		) == 0
		local ground = workspace:Raycast(
			spot.Position + Vector3.yAxis,
			Vector3.yAxis * -(1 + MOST_GAP / 2),
			params
		)
		if isFree and ground then
			return stance, height
		end
	end
	return nil, height
end

--[[
	Whether a player is in the middle of an opening, in the world or in the corner.
]]
function Module:IsShowing(player: Player): boolean
	return openings[player] ~= nil
end

--[[
	Ends a player's scene, such as when they skip it or their match starts.
]]
function Module:End(player: Player)
	local opening = openings[player]
	if not opening then
		return
	end
	openings[player] = nil
	for _, connection in opening.Ended do
		connection:Disconnect()
	end
	if opening.Root then
		opening.Root.Anchored = false
		player:SetAttribute(OPENING_ATTRIBUTE, nil)
		getEvent():FireAllClients("End", player)
	elseif player.Parent then
		getEvent():FireClient(player, "End", player)
	end
end

--[[
	Shows a player's box with a prize that is theirs already. Coins is what they got
	instead of one they had. In a calm moment the whole scene plays in the world, if there
	is a place for it. Returns whether it does.
]]
function Module:Show(player: Player, prizeId: string, coins: number, isCalm: boolean): boolean
	Module:End(player)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = humanoid and humanoid.RootPart
	local stance: CFrame?, height = nil, 3
	if isCalm and character and humanoid and root then
		stance, height = findStance(character, root, humanoid)
	end
	local opening: Opening = { Root = if stance then root else nil, Ended = {} }
	openings[player] = opening
	if stance and root and humanoid and character then
		player:SetAttribute(OPENING_ATTRIBUTE, true)
		root.Anchored = true
		root.CFrame = stance
		for _, signal in { humanoid.Died, character.Destroying } :: { RBXScriptSignal } do
			table.insert(
				opening.Ended,
				signal:Connect(function()
					Module:End(player)
				end)
			)
		end
		getEvent():FireAllClients("Play", player, prizeId, coins, stance, height)
	else
		getEvent():FireClient(player, "Play", player, prizeId, coins)
	end
	task.delay(BoxScene.Seconds, function()
		if openings[player] == opening then
			Module:End(player)
		end
	end)
	return stance ~= nil
end

function Module:Init()
	-- The only thing a client asks for is to skip its own scene.
	getEvent().OnServerEvent:Connect(function(player: Player)
		Module:End(player)
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		Module:End(player)
	end)
end

return Module
