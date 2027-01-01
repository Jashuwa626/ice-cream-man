--!strict

--[[
	The joystick of a touch screen. Roblox's own one only shows once it is touched, and
	a thumb that lands beside it turns the camera.
]]

const Players = game:GetService("Players")
const RunService = game:GetService("RunService")
const UserInputService = game:GetService("UserInputService")

type Joystick = { Pad: Frame, Knob: Frame, Base: Frame, Edge: UIStroke }

const STEP_NAME = "TouchMove"
-- A thumb covers about this much of any screen. Taller ones are tablets.
const SMALL_SCREEN_HEIGHT = 500
const SMALL_BASE = 128
const LARGE_BASE = 176
-- From the corner of the screen to the middle of the joystick.
const INSET = 38
const KNOB_SHARE = 0.44
-- Touches this far outside the joystick still belong to it, so a thumb that misses a
-- little never turns the camera.
const PAD_MARGIN = 34
const DEAD_ZONE = 0.14
const CREAM = Color3.fromRGB(255, 250, 240)
const INK = Color3.fromRGB(52, 36, 48)
const IDLE_TRANSPARENCY = 0.5
const HELD_TRANSPARENCY = 0.15

local Module = {}

local player = Players.LocalPlayer
local joystick: Joystick? = nil
local held: InputObject? = nil
local move = Vector3.zero
local isShown = false
local isJumpHeld = false

local function createRound(name: string, color: Color3, transparency: number, parent: Instance)
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = UDim2.fromScale(0.5, 0.5)
	frame.BackgroundColor3 = color
	frame.BackgroundTransparency = transparency
	frame.BorderSizePixel = 0
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = frame
	frame.Parent = parent
	return frame
end

local function addEdge(frame: Frame, color: Color3): UIStroke
	local edge = Instance.new("UIStroke")
	edge.Color = color
	edge.Thickness = 3
	edge.Parent = frame
	return edge
end

local function letGo()
	held = nil
	move = Vector3.zero
	local own = joystick
	if own then
		own.Knob.Position = UDim2.fromScale(0.5, 0.5)
		own.Edge.Transparency = IDLE_TRANSPARENCY
	end
end

local function follow(own: Joystick, input: InputObject)
	local reach = own.Base.AbsoluteSize.X / 2
	local middle = own.Base.AbsolutePosition + own.Base.AbsoluteSize / 2
	local offset = (Vector2.new(input.Position.X, input.Position.Y) - middle) / reach
	if offset.Magnitude > 1 then
		offset = offset.Unit
	end
	own.Knob.Position = UDim2.fromScale(0.5 + offset.X / 2, 0.5 + offset.Y / 2)
	local strength = math.clamp((offset.Magnitude - DEAD_ZONE) / (1 - DEAD_ZONE), 0, 1)
	move = if strength > 0 then Vector3.new(offset.X, 0, offset.Y).Unit * strength else Vector3.zero
end

local function build(): Joystick
	local gui = Instance.new("ScreenGui")
	gui.Name = "Joystick"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = -1
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	local pad = Instance.new("Frame")
	pad.Name = "Pad"
	-- An active frame keeps its touches away from the camera, even when they leave it.
	pad.Active = true
	pad.AnchorPoint = Vector2.new(0, 1)
	pad.Position = UDim2.fromScale(0, 1)
	pad.BackgroundTransparency = 1
	pad.Parent = gui
	local base = createRound("Base", INK, 0.65, pad)
	local edge = addEdge(base, CREAM)
	edge.Transparency = IDLE_TRANSPARENCY
	local knob = createRound("Knob", CREAM, 0.15, base)
	knob.Size = UDim2.fromScale(KNOB_SHARE, KNOB_SHARE)
	addEdge(knob, INK)

	local function fit()
		local size = if gui.AbsoluteSize.Y <= SMALL_SCREEN_HEIGHT then SMALL_BASE else LARGE_BASE
		base.Size = UDim2.fromOffset(size, size)
		base.Position = UDim2.new(0, INSET + size / 2, 1, -INSET - size / 2)
		base.AnchorPoint = Vector2.new(0.5, 0.5)
		pad.Size = UDim2.fromOffset(INSET + size + PAD_MARGIN, INSET + size + PAD_MARGIN)
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	fit()
	local own = { Pad = pad, Knob = knob, Base = base, Edge = edge }
	pad.InputBegan:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.Touch and not held then
			held = input
			edge.Transparency = HELD_TRANSPARENCY
			follow(own, input)
		end
	end)
	gui.Parent = player:WaitForChild("PlayerGui")
	return own
end

local function step()
	if not isShown then
		return
	end
	player:Move(move, true)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if isJumpHeld and humanoid then
		humanoid.Jump = true
	end
end

--[[
	Shows or hides the joystick. Hiding it also stops whoever was walking.
]]
function Module:SetShown(shouldShow: boolean)
	if shouldShow == isShown then
		return
	end
	isShown = shouldShow
	letGo()
	isJumpHeld = false
	if not shouldShow then
		player:Move(Vector3.zero, true)
	end
	local own = joystick or build()
	joystick = own
	own.Pad.Visible = shouldShow
end

function Module:IsShown(): boolean
	return isShown
end

--[[
	Returns where the thumb points: X to the right and Z toward the player, up to 1 long.
]]
function Module:GetMoveVector(): Vector3
	return move
end

--[[
	Jumps for as long as its button is held.
]]
function Module:SetJumpHeld(isHeld: boolean)
	isJumpHeld = isHeld
end

function Module:Init()
	UserInputService.InputChanged:Connect(function(input: InputObject)
		if input == held and joystick then
			follow(joystick, input)
		end
	end)
	UserInputService.InputEnded:Connect(function(input: InputObject)
		if input == held then
			letGo()
		end
	end)
	-- A phone that locks or switches apps never says the touch ended.
	UserInputService.WindowFocusReleased:Connect(letGo)
	RunService:BindToRenderStep(STEP_NAME, Enum.RenderPriority.Input.Value + 1, step)
end

return Module
