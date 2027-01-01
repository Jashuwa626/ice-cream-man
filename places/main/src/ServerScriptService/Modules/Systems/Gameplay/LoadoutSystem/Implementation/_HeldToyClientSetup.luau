--!strict

const Players = game:GetService("Players")

const HOLD_ANIMATION = "rbxassetid://507768375"

local Module = {}

local function playHold(character: Model): AnimationTrack?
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

local function onCharacterAdded(character: Model)
	local function onChildAdded(child: Instance)
		if child:GetAttribute("HeldBy") ~= "RightHand" then
			return
		end
		local track = playHold(character)
		if track then
			child.Destroying:Once(function()
				track:Stop()
			end)
		end
	end
	character:WaitForChild("Humanoid"):WaitForChild("Animator")
	character.ChildAdded:Connect(onChildAdded)
	for _, child in character:GetChildren() do
		onChildAdded(child)
	end
end

function Module:Init()
	-- The server starts this pose as well, but a player who is still joining misses it,
	-- and their toy would hang through the floor.
	local player = Players.LocalPlayer
	player.CharacterAdded:Connect(onCharacterAdded)
	if player.Character then
		task.spawn(onCharacterAdded, player.Character)
	end
end

return Module
