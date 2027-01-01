--!strict

const GuiService = game:GetService("GuiService")
const Players = game:GetService("Players")
const RunService = game:GetService("RunService")

const FADE = 7
const LEAST = 0.02 -- studs

local Module = {}

local amount = 0
local isCalm = false

-- Only moves the camera, because turning it would throw off a player's aim.
local function update(deltaTime: number)
	amount *= math.exp(-FADE * deltaTime)
	local camera = workspace.CurrentCamera
	if amount > LEAST and camera then
		local time = os.clock()
		camera.CFrame *= CFrame.new(math.sin(time * 67) * amount, math.cos(time * 79) * amount, 0)
	end
end

--[[
	Keeps the camera still from now on, for whoever asked for that.
]]
function Module:SetCalm(newIsCalm: boolean)
	isCalm = newIsCalm
end

--[[
	Jolts the camera by up to the given studs, for a player who is in a round.
]]
function Module:Shake(studs: number)
	if isCalm or GuiService.ReducedMotionEnabled then
		return
	end
	if Players.LocalPlayer:GetAttribute("Activity") == "Round" then
		amount = math.max(amount, studs)
	end
end

--[[
	Jolts the camera less the farther away a spot is, and not at all past the reach.
]]
function Module:ShakeFrom(position: Vector3, studs: number, reach: number)
	local camera = workspace.CurrentCamera
	if camera then
		local distance = (camera.CFrame.Position - position).Magnitude
		Module:Shake(studs * math.clamp(1 - distance / reach, 0, 1))
	end
end

function Module:Init()
	RunService:BindToRenderStep("HitShake", Enum.RenderPriority.Camera.Value + 9, update)
end

return Module
