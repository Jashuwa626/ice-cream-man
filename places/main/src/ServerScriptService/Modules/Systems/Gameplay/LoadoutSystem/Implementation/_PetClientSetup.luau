--!strict

const CollectionService = game:GetService("CollectionService")

const HubLayout =
	require("@game/ServerScriptService/Modules/Systems/Gameplay/HubSystem/SystemPackage/HubLayout")
const BurstClientService = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/EffectsSystem/SystemPackage/BurstClientService"
)
const PetClientService = require(
	"@game/ServerScriptService/Modules/Systems/Core/OpnSystem/SystemPackage/PetClientService"
)
const PetTemperament =
	require("@game/ServerScriptService/Modules/Systems/Core/OpnSystem/SystemPackage/PetTemperament")
const playSound = require("@game/ServerScriptService/Modules/Utilities/playSound")

-- Each pet sounds like what it is. One with two sounds picks between them.
const VOICES: { [string]: { string }? } = {
	Sprinkles = { "PetSplat" },
	Boingo = { "PetCroak", "PetBoing" },
	Zoomer = { "PetSlime" },
	BooBubble = { "PetBubble" },
	Toasty = { "PetGrowl" },
	Scoopy = { "PetGoosh", "PetSplish" },
	Oatie = { "PetCrunch" },
	Smudge = { "PetRub" },
	Stubby = { "PetScribble" },
	Sudsy = { "PetSqueeze" },
	Gulp = { "PetGulp" },
	Dumbelle = { "PetClang" },
	Treads = { "PetTire" },
	Globey = { "PetWhoosh" },
	Kettle = { "PetThud" },
	Sparky = { "PetZap" },
	TickTock = { "PetTick" },
	Champ = { "PetClap" },
	Disco = { "PetScratch" },
	Nova = { "PetTwinkle" },
}
const SLEEPY = Color3.fromRGB(190, 220, 255)
const LINE_HEIGHT = 4.2
const SPOKEN = Color3.fromRGB(255, 250, 240)
const ALARMED = Color3.fromRGB(255, 214, 90)
-- How close and how fast the truck has to be to scare a pet.
const SCARE_RANGE = 60
const SCARE_SPEED = 25

local Module = {}

local function isTruckComing(root: BasePart): boolean
	local truck = workspace:FindFirstChild("Truck")
	local chassis = truck and truck:FindFirstChild("Chassis")
	return chassis ~= nil
		and chassis:IsA("BasePart")
		and (chassis.Position - root.Position).Magnitude < SCARE_RANGE
		and chassis.AssemblyLinearVelocity.Magnitude > SCARE_SPEED
end

function Module:Start()
	PetClientService:SetScare(isTruckComing)
	PetClientService:OnVoice(function(event)
		local above = event.Position + Vector3.yAxis * 2
		if event.Mood == "Nap" then
			playSound("PetSnore", event.Position)
			BurstClientService:Doze(above, SLEEPY, 0.5)
			return
		end
		local voices = VOICES[event.PetId]
		if voices then
			playSound(voices[math.random(#voices)], event.Position)
		end
		if event.IsWaking then
			local spot = event.Position + Vector3.yAxis * LINE_HEIGHT
			BurstClientService:Say(spot, PetTemperament.get(event.PetId).Line, SPOKEN, 0.6)
		elseif event.Mood == "Scared" then
			BurstClientService:Word(above, "!", ALARMED, 0.35)
		end
	end)
	local function onStandAdded(stand: Instance)
		local petId = stand:GetAttribute("ItemId")
		if not stand:IsA("BasePart") or typeof(petId) ~= "string" then
			return
		end
		local top = stand.Position + Vector3.yAxis * 1
		-- Looking at the walk from the spawn to the ring, where players are.
		local audience = HubLayout.Center + Vector3.zAxis * 30
		local facing = (audience - top) * Vector3.new(1, 0, 1)
		PetClientService:AddDisplay(petId, CFrame.lookAlong(top, facing))
	end
	CollectionService:GetInstanceAddedSignal("PetStand"):Connect(onStandAdded)
	for _, stand in CollectionService:GetTagged("PetStand") do
		onStandAdded(stand)
	end
end

return Module
