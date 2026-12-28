--!strict

const CollectionService = game:GetService("CollectionService")
const Players = game:GetService("Players")
const ReplicatedStorage = game:GetService("ReplicatedStorage")
const RunService = game:GetService("RunService")
const TweenService = game:GetService("TweenService")

const BurstClientService = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/EffectsSystem/SystemPackage/BurstClientService"
)
const HubLayout = require("../SystemPackage/HubLayout")
const playSound = require("@game/ServerScriptService/Modules/Utilities/playSound")

-- A major scale, as steps above the first key.
const NOTES = { 0, 2, 4, 5, 7, 9, 11, 12 }
const NOTE_ID = "rbxassetid://9120519034"
const KEY_SINK = 0.22
const GOLD = Color3.fromRGB(255, 205, 84)
const PINK = Color3.fromRGB(255, 120, 170)
const MINT = Color3.fromRGB(110, 236, 196)
const WHITE = Color3.fromRGB(255, 250, 240)
const PRESS_INFO = TweenInfo.new(0.12, Enum.EasingStyle.Quad)

local Module = {}

local isDown: { [BasePart]: boolean? } = {}

local function setKeyDown(pad: BasePart, isPressed: boolean)
	isDown[pad] = isPressed or nil
	local key = pad:GetAttribute("Key")
	if typeof(key) ~= "number" then
		return
	end
	pad.Material = if isPressed then Enum.Material.Neon else Enum.Material.SmoothPlastic
	TweenService:Create(pad, PRESS_INFO, {
		CFrame = HubLayout.getKey(key) * CFrame.new(0, if isPressed then -KEY_SINK else 0, 0),
	}):Play()
	if not isPressed then
		return
	end
	local note = pad:FindFirstChildOfClass("Sound")
	if not note then
		local newNote = Instance.new("Sound")
		newNote.SoundId = NOTE_ID
		newNote.Volume = 0.35
		newNote.RollOffMaxDistance = 90
		newNote.PlaybackSpeed = 0.75 * 2 ^ (NOTES[key] / 12)
		newNote.Parent = pad
		note = newNote
	end
	(note :: Sound):Play()
end

local function getFeet(): { Vector3 }
	local feet: { Vector3 } = {}
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			table.insert(feet, root.Position)
		end
	end
	return feet
end

local function updateKeys()
	local pads = CollectionService:GetTagged("MusicKey")
	if #pads == 0 then
		return
	end
	local feet = getFeet()
	for _, pad in pads do
		if not pad:IsA("BasePart") then
			continue
		end
		local isPressed = false
		for _, position in feet do
			local offset = pad.CFrame:PointToObjectSpace(position)
			isPressed = isPressed
				or math.abs(offset.X) < pad.Size.X / 2
					and math.abs(offset.Z) < pad.Size.Z / 2
					and offset.Y > 0
					and offset.Y < 4.4
		end
		if isPressed ~= (isDown[pad] == true) then
			setKeyDown(pad, isPressed)
		end
	end
end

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
	RunService.Heartbeat:Connect(updateKeys)
end

return Module
