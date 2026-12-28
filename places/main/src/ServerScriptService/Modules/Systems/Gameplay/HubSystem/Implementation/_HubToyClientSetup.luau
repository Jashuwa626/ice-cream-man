--!strict

const CollectionService = game:GetService("CollectionService")
const ReplicatedStorage = game:GetService("ReplicatedStorage")
const TweenService = game:GetService("TweenService")

const BurstClientService = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/EffectsSystem/SystemPackage/BurstClientService"
)
const HubLayout = require("../SystemPackage/HubLayout")
const playSound = require("@game/ServerScriptService/Modules/Utilities/playSound")

const GOLD = Color3.fromRGB(255, 205, 84)
const PINK = Color3.fromRGB(255, 120, 170)
const MINT = Color3.fromRGB(110, 236, 196)
const WHITE = Color3.fromRGB(255, 250, 240)

local Module = {}

const SURPRISES: { (position: Vector3) -> () } = {
	function(position)
		playSound("Pop", position)
		BurstClientService:Confetti(position, 80)
		BurstClientService:Word(position, "YOU PRESSED IT!", GOLD, 1.4)
	end,
	function(position)
		playSound("Squeak", position)
		BurstClientService:Word(position, "HONK!", PINK, 2)
	end,
	function(position)
		playSound("Boom", position)
		BurstClientService:Pop(position, { WHITE, PINK, GOLD }, 30, 24)
		BurstClientService:Word(position, "ICE CREAM!", PINK, 1.6)
	end,
	function(position)
		playSound("Twinkle", position)
		BurstClientService:Pop(position, { MINT, WHITE }, 26, 18)
		BurstClientService:Word(position, "WHY THOUGH?", MINT, 1.4)
	end,
	function(position)
		playSound("Dizzy", position)
		BurstClientService:Word(position, "STOP THAT!", GOLD, 1.6)
	end,
}

local function onButton(surprise: number, pressCount: number)
	for _, cap in CollectionService:GetTagged("BigButton") do
		if cap:IsA("BasePart") then
			local rest = cap.CFrame.Rotation + HubLayout.BigButton + Vector3.yAxis * 2.3
			cap.CFrame = rest - Vector3.yAxis * 0.6
			TweenService
				:Create(cap, TweenInfo.new(0.7, Enum.EasingStyle.Elastic), { CFrame = rest })
				:Play()
			SURPRISES[surprise](cap.Position + Vector3.yAxis * 1.5)
			if pressCount % 10 == 0 then
				BurstClientService:Word(
					cap.Position + Vector3.yAxis * 6,
					`{pressCount} PRESSES!`,
					WHITE,
					1.2
				)
			end
		end
	end
end

function Module:Start()
	ReplicatedStorage.Remotes.HubToy.OnClientEvent:Connect(onButton)
end

return Module
