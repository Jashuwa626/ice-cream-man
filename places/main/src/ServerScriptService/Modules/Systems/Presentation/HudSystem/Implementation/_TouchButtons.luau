--!strict

--[[
	The buttons of a touch screen, in an arc around the right thumb. The one used most
	is the biggest and lies in the corner.
]]

const UserInputService = game:GetService("UserInputService")

const RoundButton = require("../SystemPackage/RoundButton")
const SettingsClientService = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/SettingsSystem/SystemPackage/SettingsClientService"
)
const playLocalSound = require("@game/ServerScriptService/Modules/Utilities/playLocalSound")

export type Place = "Main" | "Left" | "Corner" | "Above" | "FarCorner"

export type Spec = {
	Name: string,
	Place: Place,
	Color: Color3,
	Sound: string,
	Press: () -> (),
	Release: (() -> ())?,
	-- Something else has to happen when it goes away under the thumb.
	Cancel: (() -> ())?,
}

-- 64 units is 10 mm on a phone, the least a child's thumb hits well.
const MAIN_SIZE = 94
const SMALL_SIZE = 64
const MAIN_INSET = 60 -- from the corner of the screen to the middle of the main button
const NEAR = 98
const FAR = 172
-- Degrees up from straight left of the main button.
const PLACES: { [Place]: { Reach: number, Angle: number } } = {
	Main = { Reach = 0, Angle = 0 },
	Left = { Reach = NEAR, Angle = 0 },
	Corner = { Reach = NEAR, Angle = 46 },
	Above = { Reach = NEAR, Angle = 92 },
	FarCorner = { Reach = FAR, Angle = 62 },
}
-- A tablet is held by its sides, so the corner is as near there.
const TABLET_HEIGHT = 600
const TABLET_SCALE = 1.2

type Entry = { Spec: Spec, Button: RoundButton.Button }

local Module = {}

local entries: { [string]: Entry? } = {}
local held: { [InputObject]: Entry? } = {}
local pad: Frame
local buzzer: HapticEffect? = nil

local function buzz()
	if not SettingsClientService:Get().HasBuzz then
		return
	end
	local effect = buzzer or Instance.new("HapticEffect")
	if not buzzer then
		effect.Name = "ButtonBuzz"
		effect.Type = Enum.HapticEffectType.UIClick
		effect.Parent = workspace
		buzzer = effect
	end
	effect:Play()
end

local function onPressed(entry: Entry, input: InputObject)
	if not entry.Button.IsReady then
		RoundButton.deny(entry.Button)
		playLocalSound("NotReady")
		return
	end
	held[input] = entry
	RoundButton.press(entry.Button)
	playLocalSound(entry.Spec.Sound)
	buzz()
	entry.Spec.Press()
end

local function letGo(input: InputObject, isCanceled: boolean)
	local entry = held[input]
	if not entry then
		return
	end
	held[input] = nil
	RoundButton.release(entry.Button)
	if isCanceled and entry.Spec.Cancel then
		entry.Spec.Cancel()
	elseif entry.Spec.Release then
		entry.Spec.Release()
	end
end

--[[
	Builds the space the buttons lie in.
]]
function Module.build(parent: ScreenGui)
	pad = Instance.new("Frame")
	pad.Name = "TouchButtons"
	pad.BackgroundTransparency = 1
	pad.AnchorPoint = Vector2.one
	pad.Position = UDim2.fromScale(1, 1)
	pad.Size = UDim2.fromOffset(1, 1)
	local scale = Instance.new("UIScale")
	scale.Parent = pad
	local function fit()
		scale.Scale = if parent.AbsoluteSize.Y >= TABLET_HEIGHT then TABLET_SCALE else 1
	end
	parent:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	fit()
	pad.Parent = parent
	-- The whole screen, since a thumb often slides off before it lifts.
	UserInputService.InputEnded:Connect(function(input: InputObject)
		letGo(input, false)
	end)
	UserInputService.WindowFocusReleased:Connect(function()
		for input in table.clone(held) do
			letGo(input, true)
		end
	end)
end

function Module.add(spec: Spec)
	local size = if spec.Place == "Main" then MAIN_SIZE else SMALL_SIZE
	local button = RoundButton.new(spec.Name, size, spec.Color, pad)
	local place = PLACES[spec.Place]
	local angle = math.rad(place.Angle)
	button.Frame.Position = UDim2.new(
		1,
		-MAIN_INSET - math.cos(angle) * place.Reach,
		1,
		-MAIN_INSET - math.sin(angle) * place.Reach
	)
	local entry: Entry = { Spec = spec, Button = button }
	entries[spec.Name] = entry
	button.Frame.InputBegan:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.Touch then
			onPressed(entry, input)
		end
	end)
end

--[[
	Shows a button as it is now, or hides it without a state.
]]
function Module.set(
	name: string,
	state: RoundButton.State?,
	pictureKey: string?,
	addPicture: ((parent: Instance) -> GuiObject?)?
)
	local entry = entries[name] :: Entry
	if not state then
		if entry.Button.Frame.Visible then
			entry.Button.Frame.Visible = false
			for input, other in table.clone(held) do
				if other == entry then
					letGo(input, true)
				end
			end
		end
		return
	end
	if pictureKey and addPicture then
		RoundButton.setPicture(entry.Button, pictureKey, addPicture)
	end
	RoundButton.update(entry.Button, state)
	entry.Button.Frame.Visible = true
end

return Module
