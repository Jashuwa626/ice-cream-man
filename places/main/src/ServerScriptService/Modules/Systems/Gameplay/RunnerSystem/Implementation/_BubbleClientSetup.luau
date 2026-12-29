--!strict

const RunService = game:GetService("RunService")

const Shapes = require("@game/ServerScriptService/Modules/Utilities/Shapes")

const SIZE = Vector3.new(4.4, 6, 4.4)
const TRANSPARENCY = 0.87
const FADE_SECONDS = 0.35
const COLOR = Color3.fromRGB(196, 234, 255)

-- The faint bubble around a runner whom the truck can't hurt right after a hit.
local Module = {}

local bubbles: { [Model]: Part } = {}

local function getSecondsLeft(character: Model): number
	local bubbleUntil = character:GetAttribute("BubbleUntil")
	return if typeof(bubbleUntil) == "number" then bubbleUntil - workspace:GetServerTimeNow() else 0
end

local function addBubble(character: Model): Part
	local bubble = Shapes.puff("RunnerBubble", SIZE, character:GetPivot(), COLOR)
	bubble.CastShadow = false
	bubble.Parent = workspace
	bubbles[character] = bubble
	return bubble
end

local function update()
	for character, bubble in bubbles do
		if not character:IsDescendantOf(workspace) or getSecondsLeft(character) <= 0 then
			bubble:Destroy()
			bubbles[character] = nil
		end
	end
	for _, character in workspace:GetChildren() do
		if not character:IsA("Model") or not character:GetAttribute("BubbleUntil") then
			continue
		end
		local left = getSecondsLeft(character)
		local root = character:FindFirstChild("HumanoidRootPart")
		if left <= 0 or not root or not root:IsA("BasePart") then
			continue
		end
		local bubble = bubbles[character] or addBubble(character)
		bubble.CFrame = CFrame.new(root.Position)
		bubble.Transparency = 1 - (1 - TRANSPARENCY) * math.min(left / FADE_SECONDS, 1)
	end
end

function Module:Init()
	RunService.PreRender:Connect(update)
end

return Module
