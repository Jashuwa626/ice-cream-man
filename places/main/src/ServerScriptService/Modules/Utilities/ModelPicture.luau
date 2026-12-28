--!strict

const FIELD_OF_VIEW = 20

local Module = {}

--[[
	Shows a model in a view that fits it, seen from a direction. More room leaves
	a wider edge around it. Returns the view for the caller to place.
]]
function Module.add(model: Model, direction: Vector3, room: number, parent: Instance): ViewportFrame
	local view = Instance.new("ViewportFrame")
	view.Name = "Picture"
	view.BackgroundTransparency = 1
	view.Ambient = Color3.fromRGB(205, 200, 212)
	view.LightColor = Color3.fromRGB(255, 244, 240)
	view.LightDirection =
		Vector3.new(0.4 * math.sign(direction.Z), -1, -0.8 * math.sign(direction.Z))
	model.Parent = view
	local center, size = model:GetBoundingBox()
	-- What the camera sees of the box, across and up.
	local eye = CFrame.lookAlong(Vector3.zero, -direction.Unit)
	local across, up = 0, 0
	for _, x in { -1, 1 } do
		for _, y in { -1, 1 } do
			for _, z in { -1, 1 } do
				local corner = eye:VectorToObjectSpace(
					center:VectorToWorldSpace(size / 2 * Vector3.new(x, y, z))
				)
				across = math.max(across, math.abs(corner.X))
				up = math.max(up, math.abs(corner.Y))
			end
		end
	end
	local reach = math.max(across, up) / math.tan(math.rad(FIELD_OF_VIEW / 2)) * room
	local camera = Instance.new("Camera")
	camera.FieldOfView = FIELD_OF_VIEW
	camera.CFrame = CFrame.lookAt(center.Position + direction.Unit * reach, center.Position)
	camera.Parent = view
	view.CurrentCamera = camera
	view.Parent = parent
	return view
end

return Module
