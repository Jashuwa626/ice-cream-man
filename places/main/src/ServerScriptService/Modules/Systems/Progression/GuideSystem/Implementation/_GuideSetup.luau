--!strict

const Players = game:GetService("Players")
const ReplicatedStorage = game:GetService("ReplicatedStorage")

const GuideRules = require("../SystemPackage/GuideRules")
const HubBuilder =
	require("@game/ServerScriptService/Modules/Systems/Gameplay/HubSystem/SystemPackage/HubBuilder")
const HubLayout =
	require("@game/ServerScriptService/Modules/Systems/Gameplay/HubSystem/SystemPackage/HubLayout")
const HubServerService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/HubSystem/SystemPackage/HubServerService"
)
const MascotBuilder = require("../SystemPackage/MascotBuilder")
const ShopServerService = require(
	"@game/ServerScriptService/Modules/Systems/Economy/WalletSystem/SystemPackage/ShopServerService"
)
const WalletServerService = require(
	"@game/ServerScriptService/Modules/Systems/Economy/WalletSystem/SystemPackage/WalletServerService"
)

const CHECK_SECONDS = 0.1
-- Somebody who walks out of the ring by then wants to look around first.
const ENTER_SECONDS = 12
const STAND_COLOR = Color3.fromRGB(92, 150, 206)

local Module = {}

local function setStep(player: Player, step: number)
	local current = WalletServerService:GetMark(player, GuideRules.Mark) or 0
	if step > current then
		WalletServerService:SetMark(player, GuideRules.Mark, step)
		WalletServerService:Save(player)
	end
	player:SetAttribute("Guide", GuideRules.getStage(math.max(step, current), true))
end

-- Straight into a game, before there is a menu to figure out.
local function enterFirstGameAsync(player: Player)
	local endsAt = os.clock() + ENTER_SECONDS
	while player.Parent and os.clock() < endsAt do
		local activity = player:GetAttribute("Activity")
		if activity ~= nil and activity ~= "Hub" then
			return
		end
		local character = player.Character
		if character and character:GetAttribute("IsSettled") then
			HubServerService:EnterRing(player)
		end
		task.wait(CHECK_SECONDS * 3)
	end
end

local function onPlayerAddedAsync(player: Player)
	while player.Parent and not WalletServerService:IsLoaded(player) do
		task.wait(CHECK_SECONDS)
	end
	if not player.Parent then
		return
	end
	local stage = GuideRules.getStage(
		WalletServerService:GetMark(player, GuideRules.Mark),
		WalletServerService:HasHistory(player)
	)
	player:SetAttribute("Guide", stage)
	if stage ~= "FirstGame" then
		return
	end
	setStep(player, GuideRules.Steps.Started)
	local hasPlayed = false
	local connection: RBXScriptConnection
	connection = player:GetAttributeChangedSignal("Activity"):Connect(function()
		if player:GetAttribute("Activity") == "Round" then
			hasPlayed = true
		elseif hasPlayed then
			connection:Disconnect()
			setStep(player, GuideRules.Steps.Played)
		end
	end)
	enterFirstGameAsync(player)
end

local function onGuideFinished(player: Player)
	if player:GetAttribute("Guide") == "Tour" then
		setStep(player, GuideRules.Steps.Finished)
		WalletServerService:Award(player, GuideRules.Reward, "You know it all now!")
	end
end

local function addStand()
	local position = HubLayout.GuideStand
	local folder = HubServerService:GetFolder()
	local stand = HubBuilder.addStand(folder, position, 5, STAND_COLOR)
	local mascot = MascotBuilder.build()
	mascot.WorldPivot = CFrame.identity
	mascot:PivotTo(CFrame.lookAlong(position + Vector3.yAxis * 1.8, Vector3.new(0.5, 0, 1)))
	mascot.Parent = folder
	HubBuilder.addLabel(stand, MascotBuilder.Name, "New here? Ask me!", 11.4)
	local prompt = HubBuilder.addPrompt(stand, MascotBuilder.Name, "Talk", 10, function() end)
	prompt:AddTag("GuidePrompt")
end

function Module:Init()
	ReplicatedStorage.Remotes.Guide.OnServerEvent:Connect(onGuideFinished)
	if GuideRules.SkipProductId then
		ShopServerService:RegisterProduct(GuideRules.SkipProductId, function(player)
			if not WalletServerService:IsLoaded(player) then
				return false
			end
			setStep(player, GuideRules.Steps.Finished)
			return WalletServerService:SaveAsync(player)
		end)
	end
end

function Module:Start()
	addStand()
	Players.PlayerAdded:Connect(onPlayerAddedAsync)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAddedAsync, player)
	end
end

return Module
