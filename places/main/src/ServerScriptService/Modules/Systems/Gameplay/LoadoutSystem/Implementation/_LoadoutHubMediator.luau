--!strict

const Players = game:GetService("Players")
const ReplicatedStorage = game:GetService("ReplicatedStorage")

const LoadoutCatalog = require("../SystemPackage/LoadoutCatalog")
const LoadoutServerService = require("../SystemPackage/LoadoutServerService")
const RunnerItems = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/RunnerSystem/SystemPackage/RunnerItems"
)
const ToyBuilder = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/RunnerSystem/SystemPackage/ToyBuilder"
)
const WalletServerService = require(
	"@game/ServerScriptService/Modules/Systems/Economy/WalletSystem/SystemPackage/WalletServerService"
)

const HOLD_ANIMATION = "rbxassetid://507768375"
-- On a player who shows off a banana instead of their gadget.
const BANANA_ATTRIBUTE = "IsShowingBanana"
const BANANA = "Banana"
const BODY_SECONDS = 10 -- how long a new character gets to load its body

type Carried = { ToyId: string, Character: Model, Toy: Model, Pose: AnimationTrack? }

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

local function give(character: Model, toyId: string): (Model?, AnimationTrack?)
	local isWorn = toyId == "PlungerBlaster"
	local limb = character:FindFirstChild(if isWorn then "UpperTorso" else "RightHand")
	if not limb or not limb:IsA("BasePart") then
		return nil, nil
	end
	if isWorn then
		return ToyBuilder.givePlungerBlaster(limb), nil
	elseif toyId == BANANA then
		return ToyBuilder.giveBanana(limb), playHoldPose(character)
	elseif toyId == "Squeakinator" then
		return ToyBuilder.giveHammer(limb), playHoldPose(character)
	elseif toyId == "FizzZapper" then
		return ToyBuilder.giveRayGun(limb), playHoldPose(character)
	end
	return nil, nil
end

-- In the hub a toy is only for show. A round hands out its own that work.
local function refresh(player: Player)
	local gadget = LoadoutServerService:GetGadget(player)
	local character = player.Character
	local toyId: string? = nil
	-- Opening a box takes both hands.
	if isInHub(player) and not player:GetAttribute("IsOpeningBox") then
		toyId = if player:GetAttribute(BANANA_ATTRIBUTE)
			then BANANA
			elseif gadget then gadget.Id
			else nil
	end
	local carried = carriedBy[player]
	if carried and carried.ToyId == toyId and carried.Character == character then
		return
	end
	putAway(player)
	if not toyId or not character then
		return
	end
	local toy, pose = give(character, toyId)
	if toy then
		carriedBy[player] = { ToyId = toyId, Character = character, Toy = toy, Pose = pose }
	end
end

local function onItemSelected(player: Player, itemName: unknown)
	local item = RunnerItems.find(itemName)
	if not item or not isInHub(player) then
		return
	end
	if item.Name == BANANA then
		player:SetAttribute(BANANA_ATTRIBUTE, true)
		return
	end
	local gadget = LoadoutCatalog.find(item.GadgetId)
	if
		gadget and (LoadoutCatalog.isFree(gadget) or WalletServerService:Owns(player, gadget.Id))
	then
		player:SetAttribute(BANANA_ATTRIBUTE, nil)
		LoadoutServerService:Equip(player, gadget)
	end
end

local function onPlayerAdded(player: Player)
	local function onCharacterAdded(character: Model)
		character:WaitForChild("RightHand", BODY_SECONDS)
		character:WaitForChild("UpperTorso", BODY_SECONDS)
		refresh(player)
	end
	player:GetAttributeChangedSignal("GadgetId"):Connect(function()
		-- A gadget from the shop goes straight into the hand.
		player:SetAttribute(BANANA_ATTRIBUTE, nil)
		refresh(player)
	end)
	player:GetAttributeChangedSignal(BANANA_ATTRIBUTE):Connect(function()
		refresh(player)
	end)
	for _, name in { "Activity", "IsOpeningBox" } do
		player:GetAttributeChangedSignal(name):Connect(function()
			refresh(player)
		end)
	end
	player.CharacterAdded:Connect(onCharacterAdded)
	if player.Character then
		task.spawn(onCharacterAdded, player.Character)
	end
end

function Module:Init()
	ReplicatedStorage.Remotes.ItemSelect.OnServerEvent:Connect(onItemSelected)
	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(function(player: Player)
		carriedBy[player] = nil
	end)
	for _, player in Players:GetPlayers() do
		onPlayerAdded(player)
	end
end

return Module
