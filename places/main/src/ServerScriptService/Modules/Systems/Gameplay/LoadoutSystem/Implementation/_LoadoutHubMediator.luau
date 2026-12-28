--!strict

const Players = game:GetService("Players")

const LoadoutServerService = require("../SystemPackage/LoadoutServerService")
const ToyBuilder = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/RunnerSystem/SystemPackage/ToyBuilder"
)

const HOLD_ANIMATION = "rbxassetid://507768375"
const BODY_SECONDS = 10 -- how long a new character gets to load its body

type Carried = { GadgetId: string, Character: Model, Toy: Model, Pose: AnimationTrack? }

local Module = {}

local carriedBy: { [Player]: Carried? } = {}

local function isInHub(player: Player): boolean
	local activity = player:GetAttribute("Activity")
	return activity == "Hub" or activity == "Queued"
end

local function playHoldPose(character: Model): AnimationTrack?
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local animator = humanoid and humanoid:FindFirstChildOfClass("Animator")
	if not animator then
		return nil
	end
	local animation = Instance.new("Animation")
	animation.AnimationId = HOLD_ANIMATION
	local track = animator:LoadAnimation(animation)
	track.Looped = true
	track.Priority = Enum.AnimationPriority.Action
	track:Play()
	return track
end

local function putAway(player: Player)
	local carried = carriedBy[player]
	carriedBy[player] = nil
	if carried then
		carried.Toy:Destroy()
		if carried.Pose then
			carried.Pose:Stop()
		end
	end
end

local function give(character: Model, gadgetId: string): (Model?, AnimationTrack?)
	local isWorn = gadgetId == "PlungerBlaster"
	local limb = character:FindFirstChild(if isWorn then "UpperTorso" else "RightHand")
	if not limb or not limb:IsA("BasePart") then
		return nil, nil
	end
	if isWorn then
		return ToyBuilder.givePlungerBlaster(limb), nil
	elseif gadgetId == "Squeakinator" then
		return ToyBuilder.giveHammer(limb), playHoldPose(character)
	elseif gadgetId == "FizzZapper" then
		return ToyBuilder.giveRayGun(limb), playHoldPose(character)
	end
	return nil, nil
end

-- In the hub a gadget is only for show. A round hands out its own that work.
local function refresh(player: Player)
	local gadget = LoadoutServerService:GetGadget(player)
	local character = player.Character
	local gadgetId = if gadget and isInHub(player) then gadget.Id else nil
	local carried = carriedBy[player]
	if carried and carried.GadgetId == gadgetId and carried.Character == character then
		return
	end
	putAway(player)
	if not gadgetId or not character then
		return
	end
	local toy, pose = give(character, gadgetId)
	if toy then
		carriedBy[player] = { GadgetId = gadgetId, Character = character, Toy = toy, Pose = pose }
	end
end

local function onPlayerAdded(player: Player)
	local function onCharacterAdded(character: Model)
		character:WaitForChild("RightHand", BODY_SECONDS)
		character:WaitForChild("UpperTorso", BODY_SECONDS)
		refresh(player)
	end
	player:GetAttributeChangedSignal("GadgetId"):Connect(function()
		refresh(player)
	end)
	player:GetAttributeChangedSignal("Activity"):Connect(function()
		refresh(player)
	end)
	player.CharacterAdded:Connect(onCharacterAdded)
	if player.Character then
		task.spawn(onCharacterAdded, player.Character)
	end
end

function Module:Init()
	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(function(player: Player)
		carriedBy[player] = nil
	end)
	for _, player in Players:GetPlayers() do
		onPlayerAdded(player)
	end
end

return Module
