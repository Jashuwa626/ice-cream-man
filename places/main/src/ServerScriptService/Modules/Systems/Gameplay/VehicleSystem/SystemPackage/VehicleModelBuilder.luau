--!strict

const Eyes = require("@game/ServerScriptService/Modules/Utilities/Eyes")
const HoseRules = require("./HoseRules")
const Sculpts = require("@game/ServerScriptService/Modules/Utilities/Sculpts")
const Shapes = require("@game/ServerScriptService/Modules/Utilities/Shapes")
const TreadPath = require("./TreadPath")
const VehicleCatalog = require("./VehicleCatalog")
const VehicleDriveModel = require("./VehicleDriveModel")

const TREAD_LUGS = 20
-- What the server hides while the cannon reloads.
const LOAD_NAME = "CannonLoad"
const WHEEL_DIAMETER = 4.4
const BODY_DENSITY = 2
-- A slab this share of its length, turned four times, makes a regular octagon.
const OCTAGON_SIDE = math.tan(math.pi / 8)

const TIRE_COLOR = Color3.fromRGB(44, 44, 48)
const TREAD_COLOR = Color3.fromRGB(70, 66, 64)
const WHITE = Color3.fromRGB(255, 255, 255)
const PUPIL_COLOR = Color3.fromRGB(34, 34, 38)
const GLASS_COLOR = Color3.fromRGB(96, 150, 180)
const CHROME = Color3.fromRGB(206, 210, 218)
const DARK_METAL = Color3.fromRGB(66, 68, 74)
const WAFFLE_COLOR = Color3.fromRGB(236, 172, 92)
const WAFFLE_DARK_COLOR = Color3.fromRGB(204, 134, 66)
const VANILLA_COLOR = Color3.fromRGB(255, 242, 208)
const STRAWBERRY_COLOR = Color3.fromRGB(250, 134, 164)
const MINT_COLOR = Color3.fromRGB(128, 220, 186)
const CHERRY_COLOR = Color3.fromRGB(222, 48, 58)
const LIPSTICK_COLOR = Color3.fromRGB(206, 48, 96)
const GOLD_COLOR = Color3.fromRGB(226, 182, 96)
const POLICE_BLUE = Color3.fromRGB(56, 112, 214)
const LEMON_COLOR = Color3.fromRGB(255, 240, 150)

local Module = {}

-- Clients pose these joints through Transform, which never replicates, so each
-- one wobbles its own copy.
local function addJoint(name: string, from: BasePart, to: BasePart, offset: CFrame)
	local joint = Instance.new("Motor6D")
	joint.Name = name
	joint.Part0 = from
	joint.Part1 = to
	joint.C0 = offset
	joint.Parent = to
end

local function addPivot(
	name: string,
	model: Model,
	from: BasePart,
	offset: CFrame,
	jointName: string?
): Part
	local pivot = Shapes.block(name, Vector3.one * 0.2, from.CFrame * offset, WHITE, {
		Transparency = 1,
		IsWelded = true,
	})
	addJoint(jointName or "Wobble", from, pivot, offset)
	pivot.Parent = model
	return pivot
end

local function addPart(
	model: Model,
	pivot: BasePart,
	offset: CFrame,
	size: Vector3,
	color: Color3,
	material: Enum.Material?
): Part
	local part = Shapes.block(
		"Panel",
		size,
		pivot.CFrame * offset,
		color,
		{ Material = material, IsWelded = true }
	)
	Shapes.weld(part, pivot)
	part.Parent = model
	return part
end

-- Slopes up toward the back of its offset.
local function addWedge(
	model: Model,
	pivot: BasePart,
	offset: CFrame,
	size: Vector3,
	color: Color3,
	material: Enum.Material?
): BasePart
	local wedge = Shapes.wedge(
		"Panel",
		size,
		pivot.CFrame * offset,
		color,
		{ Material = material, IsWelded = true }
	)
	Shapes.weld(wedge, pivot)
	wedge.Parent = model
	return wedge
end

local function addColumn(
	model: Model,
	pivot: BasePart,
	offset: CFrame,
	diameter: number,
	height: number,
	color: Color3,
	material: Enum.Material?
): Part
	local column = Shapes.column(
		"Column",
		diameter,
		height,
		pivot.CFrame * offset,
		color,
		{ Material = material, IsWelded = true }
	)
	Shapes.weld(column, pivot)
	column.Parent = model
	return column
end

local function addCone(
	model: Model,
	pivot: BasePart,
	offset: CFrame,
	diameter: number,
	height: number,
	color: Color3
)
	local cone =
		Shapes.cone("Cone", diameter, height, pivot.CFrame * offset, color, { IsWelded = true })
	Shapes.weld(cone, pivot)
	cone.Parent = model
end

-- A scoop cut like a gemstone: eight sides, with a smaller step on top.
local function addScoop(
	model: Model,
	pivot: BasePart,
	position: Vector3,
	width: number,
	height: number,
	color: Color3
): { Part }
	local pieces: { Part } = {}
	for turn = 0, 3 do
		for step = 0, 1 do
			local share = if step == 0 then 1 else 0.68
			table.insert(
				pieces,
				addPart(
					model,
					pivot,
					CFrame.new(position) * CFrame.Angles(0, turn * math.pi / 4, 0),
					Vector3.new(
						width * share,
						height * (0.62 + step * 0.38),
						width * share * OCTAGON_SIDE
					),
					color
				)
			)
		end
	end
	return pieces
end

-- A waffle cone for a cannon, loaded with one scoop. It hides until the next is ready.
local function addTurret(model: Model, pivot: BasePart, vehicle: VehicleCatalog.Vehicle)
	local paint = vehicle.BodyColor
	addPart(model, pivot, CFrame.new(0, 0.9, 0.7), Vector3.new(5, 2.6, 4.6), paint)
	addWedge(model, pivot, CFrame.new(0, 0.9, -2.2), Vector3.new(5, 2.6, 1.2), paint)
	addPart(model, pivot, CFrame.new(0, 2.3, 0.9), Vector3.new(3.8, 0.4, 3.6), vehicle.TrimColor)
	addColumn(model, pivot, CFrame.new(0.7, 2.7, 1.2), 1.8, 0.5, DARK_METAL, Enum.Material.Metal)
	for _, side in { -1, 1 } do
		addPart(
			model,
			pivot,
			CFrame.new(side * 2.7, 0.8, 1),
			Vector3.new(0.5, 1.4, 3),
			vehicle.TrimColor
		)
	end
	const forward = CFrame.new(0, 1.3, -2.2) * CFrame.Angles(math.rad(-78), 0, 0)
	addColumn(
		model,
		pivot,
		forward * CFrame.new(0, 1.6, 0),
		1.5,
		4,
		DARK_METAL,
		Enum.Material.Metal
	)
	for layer = 2, 5 do
		addColumn(
			model,
			pivot,
			forward * CFrame.new(0, layer * 0.8, 0),
			1.2 + layer * 0.28,
			0.78,
			if layer % 2 == 0 then WAFFLE_COLOR else WAFFLE_DARK_COLOR
		)
	end
	const muzzle = (forward * CFrame.new(0, 4.9, 0)).Position
	for _, piece in addScoop(model, pivot, muzzle, 3, 2.7, STRAWBERRY_COLOR) do
		piece.Name = LOAD_NAME
	end
end

-- A water gun on a swivel. Clients turn the pivot toward the driver's aim.
local function addHose(model: Model, pivot: BasePart, mount: Vector3)
	addColumn(model, pivot, CFrame.new(0, 0.5, 0), 3, 1, DARK_METAL, Enum.Material.Metal)
	addColumn(model, pivot, CFrame.new(0, 1.5, 0), 1.4, 2, CHROME, Enum.Material.Metal)
	const gun = addPivot("HosePivot", model, pivot, CFrame.new(HoseRules.Pivot - mount), "Hose")
	addPart(model, gun, CFrame.new(0, 0, 0.3), Vector3.new(1.8, 1.8, 2.2), CHERRY_COLOR)
	for _, side in { -1, 1 } do
		addPart(
			model,
			gun,
			CFrame.new(side * 1.1, 0, 0.3),
			Vector3.new(0.4, 1.1, 1.1),
			CHROME,
			Enum.Material.Metal
		)
	end
	const forward = CFrame.Angles(math.rad(-90), 0, 0)
	const length = HoseRules.Barrel
	addColumn(
		model,
		gun,
		CFrame.new(0, 0, -length * 0.45) * forward,
		1.1,
		length * 0.8,
		CHROME,
		Enum.Material.Metal
	)
	addColumn(model, gun, CFrame.new(0, 0, -length * 0.4) * forward, 1.4, 0.5, CHERRY_COLOR)
	-- An oversized brass bell on the end, like a trumpet.
	for ring = 0, 2 do
		addColumn(
			model,
			gun,
			CFrame.new(0, 0, -length * 0.8 - ring * 0.4) * forward,
			1.5 + ring * 0.35,
			0.42,
			if ring == 1 then CHERRY_COLOR else WAFFLE_COLOR
		)
	end
end

-- One lemon scoop over the engine, and a racing wing on the tail.
local function addWing(model: Model, pivot: BasePart, vehicle: VehicleCatalog.Vehicle)
	addPart(model, pivot, CFrame.new(0, 0.15, 0), Vector3.new(2.6, 0.3, 2.6), WAFFLE_COLOR)
	addScoop(model, pivot, Vector3.new(0, 0.9, 0), 2.6, 1.6, LEMON_COLOR)
	addScoop(model, pivot, Vector3.new(0, 1.9, 0), 0.9, 0.8, CHERRY_COLOR)
	const tail = vehicle.Size.Z * 0.31
	for _, side in { -1, 1 } do
		addPart(
			model,
			pivot,
			CFrame.new(side * vehicle.Size.X * 0.32, 0.7, tail),
			Vector3.new(0.3, 1.5, 0.9),
			vehicle.TrimColor
		)
		addPart(
			model,
			pivot,
			CFrame.new(side * vehicle.Size.X * 0.5, 1.55, tail + 0.1),
			Vector3.new(0.25, 0.9, 1.9),
			vehicle.TrimColor
		)
	end
	addPart(
		model,
		pivot,
		CFrame.new(0, 1.5, tail + 0.1) * CFrame.Angles(-0.14, 0, 0),
		Vector3.new(vehicle.Size.X, 0.25, 1.7),
		vehicle.BodyColor
	)
end

-- A strawberry scoop with an enormous ribbon tied on top.
local function addBow(model: Model, pivot: BasePart, vehicle: VehicleCatalog.Vehicle)
	addPart(model, pivot, CFrame.new(0, 0.15, 0), Vector3.new(3, 0.3, 3), WAFFLE_COLOR)
	addScoop(model, pivot, Vector3.new(0, 0.95, 0), 3.2, 1.7, STRAWBERRY_COLOR)
	const ribbon = vehicle.TrimColor
	for _, side in { -1, 1 } do
		const loop = CFrame.new(side * 1.25, 2.6, 0) * CFrame.Angles(0, 0, side * 0.3)
		addPart(model, pivot, loop, Vector3.new(1.5, 1, 0.7), ribbon)
		addPart(
			model,
			pivot,
			loop * CFrame.new(side * 0.85, 0, 0),
			Vector3.new(0.6, 1.7, 0.75),
			ribbon
		)
		addPart(
			model,
			pivot,
			CFrame.new(side * 0.6, 1.75, -0.3) * CFrame.Angles(0, 0, side * 0.5),
			Vector3.new(0.6, 1.4, 0.3),
			ribbon
		)
	end
	addPart(model, pivot, CFrame.new(0, 2.5, 0), Vector3.new(0.8, 0.9, 0.9), GOLD_COLOR)
end

-- A light bar with a little cone in the middle. Clients flash the two sides.
local function addLightBar(model: Model, pivot: BasePart)
	addPart(model, pivot, CFrame.new(0, 0.15, 0), Vector3.new(5.2, 0.3, 1.3), DARK_METAL)
	for _, side in { -1, 1 } do
		const color = if side == 1 then POLICE_BLUE else CHERRY_COLOR
		const lamp = addPart(
			model,
			pivot,
			CFrame.new(side * 1.75, 0.65, 0),
			Vector3.new(1.7, 0.7, 1.1),
			color
		)
		lamp.Name = "SirenLamp"
		lamp:SetAttribute("Side", side)
		addPart(
			model,
			pivot,
			CFrame.new(side * 0.8, 0.6, 0),
			Vector3.new(0.2, 0.6, 1.1),
			CHROME,
			Enum.Material.Metal
		)
	end
	addCone(
		model,
		pivot,
		CFrame.new(0, 1, 0) * CFrame.Angles(math.pi, 0, 0),
		1.4,
		1.4,
		WAFFLE_COLOR
	)
	addScoop(model, pivot, Vector3.new(0, 2, 0), 1.7, 1.1, VANILLA_COLOR)
	addScoop(model, pivot, Vector3.new(0, 2.8, 0), 0.6, 0.5, CHERRY_COLOR)
end

-- Where the topper stands, from the middle of the body.
local function getTopperSpot(vehicle: VehicleCatalog.Vehicle): Vector3
	local height = if vehicle.Topper == "Turret" or vehicle.Topper == "Hose"
		then 0.46
		elseif vehicle.Topper == "Scoops" then 0.2
		elseif vehicle.Topper == "LightBar" then 0.63
		elseif vehicle.Topper == "Wing" or vehicle.Topper == "Bow" then 0.3
		else 0.67
	local back = if vehicle.Topper == "Turret"
		then 0.06
		elseif vehicle.Topper == "Hose" then 0.15
		elseif vehicle.Topper == "Bow" then 0.36
		elseif vehicle.Topper == "LightBar" then 0.06
		else 0.2
	return Vector3.new(0, vehicle.Size.Y * height, vehicle.Size.Z * back)
end

local function addTopper(model: Model, pivot: BasePart, vehicle: VehicleCatalog.Vehicle)
	if vehicle.Topper == "Cone" then
		addPart(
			model,
			pivot,
			CFrame.new(0, 0.2, 0),
			Vector3.new(2.6, 0.4, 2.6),
			DARK_METAL,
			Enum.Material.Metal
		)
		addCone(
			model,
			pivot,
			CFrame.new(0, 2.1, 0) * CFrame.Angles(math.pi, 0, 0),
			4.2,
			3.8,
			WAFFLE_COLOR
		)
		addPart(model, pivot, CFrame.new(0, 3.8, 0), Vector3.new(3.4, 0.6, 3.4), WAFFLE_DARK_COLOR)
		addScoop(model, pivot, Vector3.new(0, 5, 0), 5.2, 3, STRAWBERRY_COLOR)
		addScoop(model, pivot, Vector3.new(0, 7.2, 0), 3.9, 2.4, VANILLA_COLOR)
		addScoop(model, pivot, Vector3.new(0, 8.8, 0), 1.5, 1.3, CHERRY_COLOR)
	elseif vehicle.Topper == "Scoops" then
		-- Two tubs strapped down behind the seats.
		for index, color in { STRAWBERRY_COLOR, MINT_COLOR } do
			local x = index * 2.6 - 3.9
			addPart(
				model,
				pivot,
				CFrame.new(x, 0.3, 1.2),
				Vector3.new(2.3, 1.4, 2.3),
				DARK_METAL,
				Enum.Material.Metal
			)
			addScoop(model, pivot, Vector3.new(x, 1.3, 1.2), 2.4, 1.5, color)
		end
	elseif vehicle.Topper == "Turret" then
		addTurret(model, pivot, vehicle)
	elseif vehicle.Topper == "Hose" then
		addHose(model, pivot, getTopperSpot(vehicle))
	elseif vehicle.Topper == "Wing" then
		addWing(model, pivot, vehicle)
	elseif vehicle.Topper == "Bow" then
		addBow(model, pivot, vehicle)
	elseif vehicle.Topper == "LightBar" then
		addLightBar(model, pivot)
	else
		addPart(model, pivot, CFrame.new(0, 0.3, 0.6), Vector3.new(5.4, 0.6, 5.4), WAFFLE_COLOR)
		addScoop(model, pivot, Vector3.new(0, 1.3, 0.6), 5.4, 1.8, VANILLA_COLOR)
		addScoop(model, pivot, Vector3.new(0, 2.8, 0.6), 3.4, 1.4, VANILLA_COLOR)
		addScoop(model, pivot, Vector3.new(0, 4, 0.6), 1.5, 1.4, CHERRY_COLOR)
	end
end

-- The mouth is a radiator grille, and its shape gives each truck its mood.
local function addGrille(model: Model, pivot: BasePart, size: Vector3, mouth: VehicleCatalog.Mouth)
	local front = -size.Z / 2
	local function add(x: number, y: number, z: number, pieceSize: Vector3, color: Color3)
		addPart(
			model,
			pivot,
			CFrame.new(x, y - size.Y * 0.27, front + z),
			pieceSize,
			color,
			Enum.Material.Metal
		).Name =
			"MouthAwake"
	end
	-- An open mouth to snore with, hidden until clients put the truck to sleep.
	local snore = addPart(
		model,
		pivot,
		CFrame.new(0, -size.Y * 0.27, front - 0.12),
		Vector3.new(1.5, 1.1, 0.4),
		PUPIL_COLOR
	)
	snore.Name = "MouthAsleep"
	snore.Transparency = 1
	if mouth == "Pout" then
		for _, side in { -1, 1 } do
			add(side * 0.42, 0.22, -0.1, Vector3.new(0.8, 0.42, 0.4), LIPSTICK_COLOR)
		end
		add(0, 0, -0.08, Vector3.new(1.9, 0.12, 0.4), PUPIL_COLOR)
		add(0, -0.24, -0.12, Vector3.new(1.3, 0.4, 0.4), LIPSTICK_COLOR)
	elseif mouth == "Grin" then
		add(0, 0, -0.05, Vector3.new(3.4, 0.9, 0.3), PUPIL_COLOR)
		for _, side in { -1, 1 } do
			add(side * 1.95, 0.3, -0.05, Vector3.new(0.6, 0.9, 0.3), PUPIL_COLOR)
		end
		add(0, 0.08, -0.2, Vector3.new(3.4, 0.16, 0.2), CHROME)
	elseif mouth == "BuckTeeth" then
		add(0, 0, -0.05, Vector3.new(2.4, 0.9, 0.3), PUPIL_COLOR)
		for _, side in { -1, 1 } do
			add(side * 0.42, 0, -0.2, Vector3.new(0.6, 0.9, 0.2), CHROME)
		end
	elseif mouth == "Yawn" then
		add(0, 0, -0.05, Vector3.new(3.8, 1.4, 0.3), PUPIL_COLOR)
		for bar = -1, 1 do
			add(0, bar * 0.42, -0.2, Vector3.new(3.8, 0.14, 0.2), CHROME)
		end
	else
		add(0, 0, -0.05, Vector3.new(4.2, 1, 0.3), PUPIL_COLOR)
		for tooth = -2, 2 do
			add(tooth * 0.8, 0, -0.2, Vector3.new(0.5, 0.86, 0.2), CHROME)
		end
	end
end

-- A shut lid with a line of lashes, hidden until clients close the eye.
local function addClosedEye(
	model: Model,
	pivot: BasePart,
	eye: CFrame,
	vehicle: VehicleCatalog.Vehicle,
	side: number
)
	local look = vehicle.Face.Eyes
	local wide = (look.Width or 1) * vehicle.Face.EyeSize * 0.92
	local tall = (look.Height or 1) * vehicle.Face.EyeSize * 0.92
	local pieces = {
		addPart(
			model,
			pivot,
			eye,
			Vector3.new(wide, tall, 0.9),
			look.Lid or vehicle.FenderColor or vehicle.BodyColor
		),
	}
	for bend = -1, 1 do
		table.insert(
			pieces,
			addPart(
				model,
				pivot,
				eye
					* CFrame.new(bend * wide * 0.27, tall * (math.abs(bend) * 0.09 - 0.2), -0.45)
					* CFrame.Angles(0, 0, bend * 0.5),
				Vector3.new(wide * 0.34, 0.18, 0.2),
				PUPIL_COLOR
			)
		)
		if look.HasLashes then
			table.insert(
				pieces,
				addPart(
					model,
					pivot,
					eye
						* CFrame.new(bend * wide * 0.36, tall * -0.36, -0.45)
						* CFrame.Angles(0, 0, bend * 0.5),
					Vector3.new(0.14, 0.4, 0.2),
					PUPIL_COLOR
				)
			)
		end
	end
	for _, piece in pieces do
		piece.Name = "EyeShut"
		piece.Transparency = 1
		piece:SetAttribute("Side", side)
	end
end

-- Lashes that fan out past the frame. Those of a round eye would be buried in a
-- square one.
local function addBigLashes(
	model: Model,
	pivot: BasePart,
	eye: CFrame,
	vehicle: VehicleCatalog.Vehicle,
	side: number
)
	local size = vehicle.Face.EyeSize
	for index = 0, 2 do
		local lean = -side * (0.1 + index * 0.42)
		local root =
			CFrame.new(side * (0.1 + index * 0.22) * size, (0.52 - index * 0.1) * size, -0.6)
		local lash = addPart(
			model,
			pivot,
			eye * root * CFrame.Angles(0, 0, lean) * CFrame.new(0, size * 0.2, 0),
			Vector3.new(0.24, size * 0.5, 0.24),
			PUPIL_COLOR
		)
		lash.Name = "EyeOpen"
		lash:SetAttribute("Side", side)
	end
end

-- Square headlights with pupils and heavy lids, set in dark frames.
local function addFace(model: Model, pivot: BasePart, vehicle: VehicleCatalog.Vehicle)
	local size = vehicle.Size
	local face = vehicle.Face
	local look = face.Eyes
	local front = -size.Z / 2
	for _, side in { -1, 1 } do
		local eye = CFrame.new(side * size.X * face.EyeSpread, size.Y * face.EyeHeight, front)
		addPart(
			model,
			pivot,
			eye * CFrame.new(0, 0, 0.05),
			Vector3.new((look.Width or 1) * 1.22, (look.Height or 1) * 1.22, 0.4) * face.EyeSize,
			-- Dark lashes would vanish against a dark frame.
			if look.HasLashes then vehicle.TrimColor else PUPIL_COLOR
		)
		for _, piece in Eyes.getPieces(look, face.EyeSize * 0.92, side) do
			local part = addPart(model, pivot, eye * piece.Offset, piece.Size, piece.Color)
			part.Name = "EyeOpen"
			part:SetAttribute("Side", side)
		end
		if look.HasLashes then
			addBigLashes(model, pivot, eye, vehicle, side)
		end
		addClosedEye(model, pivot, eye, vehicle, side)
	end
	addGrille(model, pivot, size, face.Mouth)
end

local function addBumpers(model: Model, pivot: BasePart, size: Vector3)
	for _, facing in { -1, 1 } do
		local z = facing * (size.Z / 2 + 0.3)
		addPart(
			model,
			pivot,
			CFrame.new(0, -size.Y * 0.46, z),
			Vector3.new(size.X * 1.04, 0.8, 0.9),
			CHROME,
			Enum.Material.Metal
		)
		for _, side in { -1, 1 } do
			addPart(
				model,
				pivot,
				CFrame.new(side * size.X * 0.24, -size.Y * 0.4, z + facing * 0.3),
				Vector3.new(0.5, 1.3, 0.6),
				DARK_METAL,
				Enum.Material.Metal
			)
		end
	end
	for _, side in { -1, 1 } do
		addPart(
			model,
			pivot,
			CFrame.new(side * size.X * 0.42, -size.Y * 0.16, size.Z / 2),
			Vector3.new(0.8, 1.2, 0.3),
			CHERRY_COLOR
		)
	end
end

-- Flat-topped arches with cut corners over each wheel.
local function addFenders(model: Model, pivot: BasePart, size: Vector3, color: Color3)
	for _, offset in VehicleDriveModel.getWheelOffsets(size) do
		local top = offset.Y - VehicleDriveModel.RestHeight + WHEEL_DIAMETER + 0.35
		local center = CFrame.new(math.sign(offset.X) * (size.X / 2 + 0.1), top, offset.Z)
		addPart(model, pivot, center, Vector3.new(1.5, 0.45, WHEEL_DIAMETER * 0.72), color)
		for _, facing in { -1, 1 } do
			addPart(
				model,
				pivot,
				center
					* CFrame.new(0, -0.62, facing * WHEEL_DIAMETER * 0.48)
					* CFrame.Angles(facing * 0.9, 0, 0),
				Vector3.new(1.5, 0.45, 1.7),
				color
			)
		end
	end
end

-- A roof whose long edges are cut at an angle.
local function addRoof(model: Model, pivot: BasePart, center: Vector3, size: Vector3, color: Color3)
	local slope = size.X * 0.14
	addPart(
		model,
		pivot,
		CFrame.new(center),
		Vector3.new(size.X - slope * 2, size.Y, size.Z),
		color
	)
	for _, side in { -1, 1 } do
		-- The tall end faces the middle of the roof.
		local turn = CFrame.fromMatrix(
			center + Vector3.xAxis * side * (size.X - slope) / 2,
			Vector3.zAxis * side,
			Vector3.yAxis,
			Vector3.xAxis * -side
		)
		addWedge(model, pivot, turn, Vector3.new(size.Z, size.Y, slope), color)
	end
end

-- The serving window: a dark opening, a steel counter, and a canvas awning.
local function addServingWindow(
	model: Model,
	pivot: BasePart,
	vehicle: VehicleCatalog.Vehicle,
	z: number,
	width: number
)
	local size = vehicle.Size
	for _, side in { -1, 1 } do
		local x = side * size.X * 0.5
		addPart(
			model,
			pivot,
			CFrame.new(x, size.Y * 0.3, z),
			Vector3.new(0.3, size.Y * 0.36, width + 0.5),
			vehicle.TrimColor
		)
		addPart(
			model,
			pivot,
			CFrame.new(x + side * 0.1, size.Y * 0.3, z),
			Vector3.new(0.3, size.Y * 0.29, width),
			GLASS_COLOR,
			Enum.Material.Glass
		)
		addPart(
			model,
			pivot,
			CFrame.new(x + side * 0.5, size.Y * 0.1, z),
			Vector3.new(1.1, 0.2, width + 0.4),
			CHROME,
			Enum.Material.Metal
		)
		for stripe = 0, 4 do
			local along = z + (stripe - 2) * width / 4.6
			addPart(
				model,
				pivot,
				CFrame.new(x + side * 0.65, size.Y * 0.5, along) * CFrame.Angles(0, 0, side * -0.55),
				Vector3.new(1.7, 0.16, width / 4.6),
				if stripe % 2 == 0 then vehicle.TrimColor else VANILLA_COLOR,
				Enum.Material.Fabric
			)
		end
	end
end

-- A windshield that leans back between two pillars.
local function addWindshield(
	model: Model,
	pivot: BasePart,
	foot: Vector3,
	size: Vector3,
	paint: Color3
)
	local center = CFrame.new(foot + Vector3.yAxis * size.Y / 2)
	addWedge(
		model,
		pivot,
		center,
		Vector3.new(size.X - 0.8, size.Y, size.Z),
		GLASS_COLOR,
		Enum.Material.Glass
	).Reflectance =
		0.12
	for _, side in { -1, 1 } do
		addWedge(
			model,
			pivot,
			center * CFrame.new(side * (size.X / 2 - 0.2), 0.08, -0.05),
			Vector3.new(0.4, size.Y, size.Z),
			paint
		)
	end
end

-- A step van: a tall square box behind a short nose.
local function addVanBody(model: Model, pivot: BasePart, vehicle: VehicleCatalog.Vehicle)
	local size = vehicle.Size
	addPart(
		model,
		pivot,
		CFrame.new(0, -size.Y * 0.18, 0),
		Vector3.new(size.X, size.Y * 0.56, size.Z),
		vehicle.BodyColor
	)
	addPart(
		model,
		pivot,
		CFrame.new(0, -size.Y * 0.06, 0),
		Vector3.new(size.X + 0.12, size.Y * 0.1, size.Z + 0.12),
		vehicle.TrimColor
	)
	addPart(
		model,
		pivot,
		CFrame.new(0, size.Y * 0.33, size.Z * 0.17),
		Vector3.new(size.X * 0.98, size.Y * 0.5, size.Z * 0.66),
		vehicle.BodyColor
	)
	addWindshield(
		model,
		pivot,
		Vector3.new(0, size.Y * 0.1, -size.Z * 0.27),
		Vector3.new(size.X * 0.98, size.Y * 0.48, size.Z * 0.22),
		vehicle.BodyColor
	)
	addRoof(
		model,
		pivot,
		Vector3.new(0, size.Y * 0.62, size.Z * 0.15),
		Vector3.new(size.X, size.Y * 0.1, size.Z * 0.7),
		vehicle.TrimColor
	)
	addServingWindow(model, pivot, vehicle, size.Z * 0.2, size.Z * 0.36)
end

-- An open buggy: a wedge nose, a roll cage, and a wing on the back.
local function addBuggyBody(model: Model, pivot: BasePart, vehicle: VehicleCatalog.Vehicle)
	local size = vehicle.Size
	local paint = vehicle.BodyColor
	addPart(
		model,
		pivot,
		CFrame.new(0, -size.Y * 0.24, 0),
		Vector3.new(size.X, size.Y * 0.46, size.Z),
		paint
	)
	addWedge(
		model,
		pivot,
		CFrame.new(0, size.Y * 0.09, -size.Z * 0.3),
		Vector3.new(size.X * 0.7, size.Y * 0.2, size.Z * 0.38),
		vehicle.TrimColor
	)
	addPart(
		model,
		pivot,
		CFrame.new(0, size.Y * 0.1, size.Z * 0.36),
		Vector3.new(size.X * 0.94, size.Y * 0.24, size.Z * 0.26),
		paint
	)
	for _, side in { -1, 1 } do
		local x = side * size.X * 0.44
		for _, z in { -0.1, 0.24 } do
			addPart(
				model,
				pivot,
				CFrame.new(x, size.Y * 0.36, size.Z * z) * CFrame.Angles(z * 0.9, 0, 0),
				Vector3.new(0.4, size.Y * 0.76, 0.4),
				DARK_METAL,
				Enum.Material.Metal
			)
		end
		addPart(
			model,
			pivot,
			CFrame.new(x, size.Y * 0.73, size.Z * 0.08),
			Vector3.new(0.4, 0.4, size.Z * 0.42),
			DARK_METAL,
			Enum.Material.Metal
		)
		addPart(
			model,
			pivot,
			CFrame.new(side * size.X * 0.3, size.Y * 0.42, size.Z * 0.45),
			Vector3.new(0.3, size.Y * 0.4, 0.8),
			DARK_METAL,
			Enum.Material.Metal
		)
	end
	for _, z in { -0.12, 0.28 } do
		addPart(
			model,
			pivot,
			CFrame.new(0, size.Y * 0.73, size.Z * z),
			Vector3.new(size.X * 0.92, 0.4, 0.4),
			DARK_METAL,
			Enum.Material.Metal
		)
	end
	addPart(
		model,
		pivot,
		CFrame.new(0, size.Y * 0.64, size.Z * 0.47) * CFrame.Angles(-0.2, 0, 0),
		Vector3.new(size.X * 1.02, 0.25, 1.7),
		vehicle.TrimColor
	)
end

-- A cab with a separate cargo box, wide and heavy.
local function addHaulerBody(model: Model, pivot: BasePart, vehicle: VehicleCatalog.Vehicle)
	local size = vehicle.Size
	addPart(
		model,
		pivot,
		CFrame.new(0, -size.Y * 0.34, 0),
		Vector3.new(size.X * 0.94, size.Y * 0.24, size.Z),
		DARK_METAL,
		Enum.Material.Metal
	)
	addPart(
		model,
		pivot,
		CFrame.new(0, -size.Y * 0.06, -size.Z * 0.32),
		Vector3.new(size.X, size.Y * 0.44, size.Z * 0.36),
		vehicle.BodyColor
	)
	addWindshield(
		model,
		pivot,
		Vector3.new(0, size.Y * 0.16, -size.Z * 0.34),
		Vector3.new(size.X * 0.92, size.Y * 0.38, size.Z * 0.14),
		vehicle.BodyColor
	)
	addPart(
		model,
		pivot,
		CFrame.new(0, size.Y * 0.35, -size.Z * 0.2),
		Vector3.new(size.X * 0.92, size.Y * 0.38, size.Z * 0.14),
		vehicle.BodyColor
	)
	addPart(
		model,
		pivot,
		CFrame.new(0, size.Y * 0.19, size.Z * 0.2),
		Vector3.new(size.X * 1.04, size.Y * 0.8, size.Z * 0.58),
		vehicle.BodyColor
	)
	-- Ribs down the sides, like a freight box.
	for _, side in { -1, 1 } do
		for rib = 0, 5 do
			addPart(
				model,
				pivot,
				CFrame.new(side * size.X * 0.53, size.Y * 0.19, size.Z * (-0.05 + rib * 0.1)),
				Vector3.new(0.3, size.Y * 0.7, 0.35),
				vehicle.TrimColor
			)
		end
		addColumn(
			model,
			pivot,
			CFrame.new(side * size.X * 0.46, size.Y * 0.62, -size.Z * 0.115),
			0.7,
			size.Y * 0.9,
			CHROME,
			Enum.Material.Metal
		)
	end
	addRoof(
		model,
		pivot,
		Vector3.new(0, size.Y * 0.63, size.Z * 0.2),
		Vector3.new(size.X * 1.06, size.Y * 0.08, size.Z * 0.6),
		vehicle.TrimColor
	)
end

-- A low hull with sloped plates in front and behind.
local function addTankBody(model: Model, pivot: BasePart, vehicle: VehicleCatalog.Vehicle)
	local size = vehicle.Size
	addPart(
		model,
		pivot,
		CFrame.new(0, -size.Y * 0.2, 0),
		Vector3.new(size.X * 0.8, size.Y * 0.56, size.Z),
		vehicle.BodyColor
	)
	addPart(
		model,
		pivot,
		CFrame.new(0, size.Y * 0.28, size.Z * 0.04),
		Vector3.new(size.X * 1.06, size.Y * 0.36, size.Z * 0.62),
		vehicle.BodyColor
	)
	for _, facing in { -1, 1 } do
		addWedge(
			model,
			pivot,
			CFrame.new(0, size.Y * 0.28, size.Z * (0.04 + facing * 0.4))
				* CFrame.Angles(0, if facing == 1 then math.pi else 0, 0),
			Vector3.new(size.X * 1.06, size.Y * 0.36, size.Z * 0.18),
			vehicle.BodyColor
		)
	end
	for _, side in { -1, 1 } do
		addPart(
			model,
			pivot,
			CFrame.new(side * size.X * 0.54, size.Y * 0.1, size.Z * 0.02),
			Vector3.new(0.3, size.Y * 0.3, size.Z * 0.7),
			vehicle.TrimColor
		)
		-- Vents over the engine.
		for vent = 0, 2 do
			addPart(
				model,
				pivot,
				CFrame.new(side * size.X * 0.4, size.Y * 0.47, size.Z * (0.18 + vent * 0.06)),
				Vector3.new(1.3, 0.2, 0.35),
				DARK_METAL,
				Enum.Material.Metal
			)
		end
	end
end

-- A square cab with a light bar, then lockers and a ladder down the back.
local function addFireEngineBody(model: Model, pivot: BasePart, vehicle: VehicleCatalog.Vehicle)
	local size = vehicle.Size
	local paint = vehicle.BodyColor
	local function add(offset: Vector3, partSize: Vector3, color: Color3, material: Enum.Material?)
		addPart(model, pivot, CFrame.new(offset * size), partSize * size, color, material)
	end
	add(Vector3.new(0, -0.18, 0), Vector3.new(1, 0.56, 1), paint)
	add(Vector3.new(0, 0.33, -0.09), Vector3.new(0.98, 0.5, 0.22), paint)
	add(Vector3.new(0, 0.26, 0.27), Vector3.new(1, 0.36, 0.46), paint)
	-- One white band all the way around, over a thin dark one.
	add(Vector3.new(0, -0.02, 0), Vector3.new(1.02, 0.12, 1.01), vehicle.TrimColor)
	add(Vector3.new(0, -0.1, 0), Vector3.new(1.015, 0.03, 1.005), DARK_METAL)
	addWindshield(
		model,
		pivot,
		Vector3.new(0, size.Y * 0.1, -size.Z * 0.28),
		Vector3.new(size.X * 0.98, size.Y * 0.48, size.Z * 0.16),
		paint
	)
	add(Vector3.new(0, 0.61, -0.09), Vector3.new(1, 0.06, 0.26), vehicle.TrimColor)
	-- The light bar: red, white, blue.
	add(Vector3.new(0, 0.67, -0.12), Vector3.new(0.7, 0.06, 0.08), DARK_METAL)
	for index, color in { CHERRY_COLOR, WHITE, Color3.fromRGB(64, 120, 220) } do
		add(Vector3.new((index - 2) * 0.23, 0.73, -0.12), Vector3.new(0.2, 0.08, 0.07), color)
	end
	for _, side in { -1, 1 } do
		add(
			Vector3.new(side * 0.49, 0.36, -0.09),
			Vector3.new(0.04, 0.3, 0.15),
			GLASS_COLOR,
			Enum.Material.Glass
		)
		for locker = 0, 2 do
			local z = 0.12 + locker * 0.15
			add(
				Vector3.new(side * 0.5, 0.25, z),
				Vector3.new(0.03, 0.24, 0.12),
				CHROME,
				Enum.Material.Metal
			)
			add(Vector3.new(side * 0.52, 0.2, z), Vector3.new(0.02, 0.03, 0.05), DARK_METAL)
		end
		-- The ladder lies on its side along the top edge.
		for _, rail in { 0.49, 0.62 } do
			add(
				Vector3.new(side * 0.46, rail, 0.28),
				Vector3.new(0.04, 0.03, 0.44),
				vehicle.TrimColor
			)
		end
		for rung = 0, 6 do
			add(
				Vector3.new(side * 0.46, 0.555, 0.09 + rung * 0.063),
				Vector3.new(0.03, 0.11, 0.016),
				vehicle.TrimColor
			)
		end
	end
end

-- A low open sports car: a long wedge nose, two humps behind the seats, and air
-- intakes ahead of the back wheels.
local function addRoadsterBody(model: Model, pivot: BasePart, vehicle: VehicleCatalog.Vehicle)
	local size = vehicle.Size
	local paint = vehicle.BodyColor
	local trim = vehicle.TrimColor
	local function add(offset: Vector3, partSize: Vector3, color: Color3, material: Enum.Material?)
		addPart(model, pivot, CFrame.new(offset * size), partSize * size, color, material)
	end
	add(Vector3.new(0, -0.18, 0), Vector3.new(0.98, 0.46, 1), paint)
	add(Vector3.new(0, 0.175, 0.13), Vector3.new(0.94, 0.25, 0.74), paint)
	addWedge(
		model,
		pivot,
		CFrame.new(Vector3.new(0, 0.175, -0.37) * size),
		Vector3.new(0.94, 0.25, 0.26) * size,
		paint
	)
	addWindshield(
		model,
		pivot,
		Vector3.new(0, 0.2, -0.29) * size,
		Vector3.new(0.86, 0.34, 0.13) * size,
		trim
	)
	-- Dark skirts all the way around make it look lower still.
	add(Vector3.new(0, -0.44, 0), Vector3.new(1.02, 0.08, 1.03), trim)
	add(Vector3.new(0, -0.02, 0.5), Vector3.new(0.9, 0.12, 0.02), trim)
	add(Vector3.new(0, -0.02, 0.505), Vector3.new(0.84, 0.05, 0.02), CHERRY_COLOR)
	for _, side in { -1, 1 } do
		addWedge(
			model,
			pivot,
			CFrame.new(Vector3.new(side * 0.29, 0.4, 0.14) * size) * CFrame.Angles(0, math.pi, 0),
			Vector3.new(0.24, 0.2, 0.4) * size,
			paint
		)
		add(Vector3.new(side * 0.475, 0.12, 0.08), Vector3.new(0.05, 0.2, 0.16), trim)
		add(Vector3.new(side * 0.18, 0.22, -0.34), Vector3.new(0.12, 0.06, 0.08), trim)
		addColumn(
			model,
			pivot,
			CFrame.new(Vector3.new(side * 0.12, -0.26, 0.51) * size)
				* CFrame.Angles(math.rad(90), 0, 0),
			0.8,
			0.7,
			CHROME,
			Enum.Material.Metal
		)
	end
end

-- A little convertible in two colors: a short stepped hood, quilted seats, the roof
-- folded down, and a flower in a vase on the dashboard.
local function addCabrioletBody(model: Model, pivot: BasePart, vehicle: VehicleCatalog.Vehicle)
	local size = vehicle.Size
	local paint = vehicle.BodyColor
	local trim = vehicle.TrimColor
	local function add(offset: Vector3, partSize: Vector3, color: Color3, material: Enum.Material?)
		addPart(model, pivot, CFrame.new(offset * size), partSize * size, color, material)
	end
	add(Vector3.new(0, -0.12, 0), Vector3.new(0.98, 0.42, 1), paint)
	add(Vector3.new(0, -0.38, 0), Vector3.new(1, 0.12, 1.01), trim)
	add(Vector3.new(0, -0.3, 0), Vector3.new(1.01, 0.04, 1.02), GOLD_COLOR, Enum.Material.Metal)
	-- The hood and the tail, each sloped at its end.
	add(Vector3.new(0, 0.17, -0.31), Vector3.new(0.7, 0.18, 0.2), paint)
	add(Vector3.new(0, 0.17, 0.3), Vector3.new(0.84, 0.24, 0.24), paint)
	addWedge(
		model,
		pivot,
		CFrame.new(Vector3.new(0, 0.17, -0.455) * size),
		Vector3.new(0.7, 0.18, 0.09) * size,
		paint
	)
	addWedge(
		model,
		pivot,
		CFrame.new(Vector3.new(0, 0.17, 0.46) * size) * CFrame.Angles(0, math.pi, 0),
		Vector3.new(0.84, 0.24, 0.08) * size,
		paint
	)
	add(Vector3.new(0, 0.27, -0.32), Vector3.new(0.08, 0.03, 0.22), trim)
	addWindshield(
		model,
		pivot,
		Vector3.new(0, 0.1, -0.17) * size,
		Vector3.new(0.86, 0.46, 0.1) * size,
		trim
	)
	-- The folded roof behind the seats.
	add(Vector3.new(0, 0.33, 0.17), Vector3.new(0.86, 0.12, 0.09), trim)
	add(Vector3.new(0, 0.42, 0.18), Vector3.new(0.8, 0.06, 0.07), trim)
	for _, side in { -1, 1 } do
		add(Vector3.new(side * 0.2, 0.26, 0.09), Vector3.new(0.3, 0.34, 0.05), trim)
		add(Vector3.new(side * 0.2, 0.3, 0.062), Vector3.new(0.24, 0.04, 0.012), LIPSTICK_COLOR)
		add(
			Vector3.new(side * 0.5, 0, 0.05),
			Vector3.new(0.03, 0.04, 0.09),
			GOLD_COLOR,
			Enum.Material.Metal
		)
	end
	local vase = CFrame.new(Vector3.new(0.3, 0.24, -0.08) * size)
	addColumn(model, pivot, vase, 0.5, 1.1, GLASS_COLOR, Enum.Material.Glass)
	addColumn(model, pivot, vase * CFrame.new(0, 1, 0), 0.12, 1.2, MINT_COLOR)
	local bloom = vase * CFrame.new(0, 1.8, 0)
	for petal = 0, 2 do
		addPart(
			model,
			pivot,
			bloom * CFrame.Angles(0, 0, petal * math.pi / 3),
			Vector3.new(1.3, 0.4, 0.2),
			WHITE
		)
	end
	addPart(model, pivot, bloom, Vector3.new(0.5, 0.5, 0.36), GOLD_COLOR)
end

-- A square sedan: a dark hood and trunk, pale doors with a gold star, and a push
-- bar in front.
local function addCruiserBody(model: Model, pivot: BasePart, vehicle: VehicleCatalog.Vehicle)
	local size = vehicle.Size
	local paint = vehicle.BodyColor
	local trim = vehicle.TrimColor
	local function add(offset: Vector3, partSize: Vector3, color: Color3, material: Enum.Material?)
		addPart(model, pivot, CFrame.new(offset * size), partSize * size, color, material)
	end
	add(Vector3.new(0, -0.16, 0), Vector3.new(0.98, 0.5, 1), paint)
	add(Vector3.new(0, -0.44, 0), Vector3.new(1.01, 0.07, 1.01), DARK_METAL)
	-- The hood and the trunk step down from the cabin.
	add(Vector3.new(0, 0.12, -0.35), Vector3.new(0.86, 0.1, 0.27), paint)
	add(Vector3.new(0, 0.13, 0.4), Vector3.new(0.88, 0.12, 0.18), paint)
	add(Vector3.new(0, 0.18, -0.35), Vector3.new(0.12, 0.04, 0.24), trim)
	add(Vector3.new(0, 0.13, 0.08), Vector3.new(0.96, 0.14, 0.5), trim)
	-- The cabin: glass all around under a pale roof.
	add(Vector3.new(0, 0.38, 0.09), Vector3.new(0.84, 0.36, 0.36), GLASS_COLOR, Enum.Material.Glass)
	addWindshield(
		model,
		pivot,
		Vector3.new(0, 0.2, -0.16) * size,
		Vector3.new(0.88, 0.36, 0.14) * size,
		trim
	)
	addWedge(
		model,
		pivot,
		CFrame.new(Vector3.new(0, 0.36, 0.315) * size) * CFrame.Angles(0, math.pi, 0),
		Vector3.new(0.86, 0.34, 0.1) * size,
		trim
	)
	add(Vector3.new(0, 0.59, 0.07), Vector3.new(0.9, 0.07, 0.4), trim)
	for _, side in { -1, 1 } do
		add(Vector3.new(side * 0.43, 0.38, 0.08), Vector3.new(0.04, 0.38, 0.03), trim)
		add(Vector3.new(side * 0.43, 0.38, 0.26), Vector3.new(0.04, 0.38, 0.04), trim)
		-- The pale doors, split by a dark seam.
		add(Vector3.new(side * 0.49, -0.1, 0.07), Vector3.new(0.03, 0.4, 0.38), trim)
		add(Vector3.new(side * 0.5, -0.1, 0.09), Vector3.new(0.02, 0.4, 0.008), DARK_METAL)
		for _, z in { 0.05, 0.23 } do
			add(
				Vector3.new(side * 0.51, 0.04, z),
				Vector3.new(0.02, 0.035, 0.05),
				CHROME,
				Enum.Material.Metal
			)
		end
		-- Two squares, one turned, make the star.
		for turn = 0, 1 do
			addPart(
				model,
				pivot,
				CFrame.new(Vector3.new(side * 0.512, -0.13, -0.02) * size)
					* CFrame.Angles(turn * math.pi / 4, 0, 0),
				Vector3.new(0.14, 0.95, 0.95),
				GOLD_COLOR
			)
		end
		add(Vector3.new(side * 0.49, 0.26, -0.13), Vector3.new(0.1, 0.09, 0.03), paint)
		add(
			Vector3.new(side * 0.17, -0.2, -0.555),
			Vector3.new(0.05, 0.4, 0.03),
			DARK_METAL,
			Enum.Material.Metal
		)
	end
	add(
		Vector3.new(0, -0.36, -0.56),
		Vector3.new(0.56, 0.08, 0.03),
		DARK_METAL,
		Enum.Material.Metal
	)
end

const BODIES: { [VehicleCatalog.BodyStyle]: (Model, BasePart, VehicleCatalog.Vehicle) -> () } = {
	Van = addVanBody,
	Buggy = addBuggyBody,
	Hauler = addHaulerBody,
	Tank = addTankBody,
	FireEngine = addFireEngineBody,
	Roadster = addRoadsterBody,
	Cabriolet = addCabrioletBody,
	Cruiser = addCruiserBody,
}

local function addBody(model: Model, pivot: BasePart, vehicle: VehicleCatalog.Vehicle)
	local size = vehicle.Size
	BODIES[vehicle.Body](model, pivot, vehicle)
	addFace(model, pivot, vehicle)
	-- A sports car brings its own low nose and lights.
	if vehicle.Body ~= "Roadster" then
		addBumpers(model, pivot, size)
	end
	if not vehicle.HasTreads then
		addFenders(model, pivot, size, vehicle.FenderColor or vehicle.TrimColor)
	end
	local topperPivot = addPivot("TopperPivot", model, pivot, CFrame.new(getTopperSpot(vehicle)))
	addTopper(model, topperPivot, vehicle)
end

-- What the pieces of a modeled vehicle are called here, for the code that moves them.
const PIECES: { [string]: { Name: string, Side: number? }? } = {
	EyeOpenL = { Name = "EyeOpen", Side = -1 },
	EyeOpenR = { Name = "EyeOpen", Side = 1 },
	EyeShutL = { Name = "EyeShut", Side = -1 },
	EyeShutR = { Name = "EyeShut", Side = 1 },
	LampL = { Name = "SirenLamp", Side = -1 },
	LampR = { Name = "SirenLamp", Side = 1 },
	Load = { Name = LOAD_NAME },
}
const ON_TOPPER = { Topper = true, LampL = true, LampR = true, Load = true }

local function addSculptedBody(
	model: Model,
	pivot: BasePart,
	vehicle: VehicleCatalog.Vehicle,
	sculpt: Instance
)
	local topper = addPivot("TopperPivot", model, pivot, CFrame.new(getTopperSpot(vehicle)))
	for _, piece in sculpt:GetChildren() do
		if not piece:IsA("MeshPart") or piece.Name == "Wheel" then
			continue
		end
		local holder = if ON_TOPPER[piece.Name] then topper else pivot
		if piece.Name == "Hose" then
			const offset = CFrame.new(HoseRules.Pivot - getTopperSpot(vehicle))
			holder = addPivot("HosePivot", model, topper, offset, "Hose")
		end
		local part = Sculpts.addPiece(piece, pivot.CFrame, holder, model)
		local role = PIECES[piece.Name]
		if role then
			part.Name = role.Name
			part:SetAttribute("Side", role.Side)
		end
		if part.Name == "EyeShut" or part.Name == "MouthAsleep" then
			part.Transparency = 1
		end
	end
end

local function addSpokes(model: Model, wheel: Part, side: number, trimColor: Color3)
	local hubs = {
		{ Share = 0.68, Color = CHROME },
		{ Share = 0.52, Color = trimColor },
		{ Share = 0.2, Color = DARK_METAL },
	}
	for layer, look in hubs do
		local hub = Shapes.block(
			"Hub",
			Vector3.new(0.3, WHEEL_DIAMETER * look.Share, WHEEL_DIAMETER * look.Share),
			wheel.CFrame * CFrame.new(side * (1 + layer * 0.08), 0, 0),
			look.Color,
			{ IsWelded = true }
		)
		hub.Shape = Enum.PartType.Cylinder
		Shapes.weld(hub, wheel)
		hub.Parent = model
	end
	-- Crossed spokes make the spin visible.
	for spoke = 0, 1 do
		local bar = Shapes.block(
			"Hub",
			Vector3.new(0.24, WHEEL_DIAMETER * 0.62, 0.42),
			wheel.CFrame * CFrame.new(side * 1.2, 0, 0) * CFrame.Angles(spoke * math.pi / 2, 0, 0),
			CHROME,
			{ Material = Enum.Material.Metal, IsWelded = true }
		)
		Shapes.weld(bar, wheel)
		bar.Parent = model
	end
end

local function addWheels(model: Model, chassis: Part, trimColor: Color3, sculpt: Instance?)
	local sculptedWheel = sculpt and sculpt:FindFirstChild("Wheel")
	for index, offset in VehicleDriveModel.getWheelOffsets(chassis.Size) do
		local side = math.sign(offset.X)
		local axle = CFrame.new(
			offset - Vector3.yAxis * (VehicleDriveModel.RestHeight - WHEEL_DIAMETER / 2)
		) + Vector3.xAxis * side * 0.6
		-- Built in its place, since a joint moves nothing in an anchored copy.
		local wheel = Shapes.block(
			"Wheel" .. index,
			Vector3.new(2.2, WHEEL_DIAMETER, WHEEL_DIAMETER),
			chassis.CFrame * axle,
			TIRE_COLOR,
			{ IsWelded = true }
		)
		wheel.Shape = Enum.PartType.Cylinder
		addJoint("Axle", chassis, wheel, axle)
		if sculptedWheel and sculptedWheel:IsA("MeshPart") then
			-- Modeled for the left, facing out.
			local turn = CFrame.Angles(0, if side == 1 then math.pi else 0, 0)
			Sculpts.addPiece(sculptedWheel, wheel.CFrame * turn, wheel, model)
		elseif not sculpt then
			addSpokes(model, wheel, side, trimColor)
		end
		wheel.Transparency = if sculpt then 1 else 0
		wheel.Parent = model
	end
end

-- Steel links, each on its own joint so clients can run the belt.
local function addTreads(model: Model, chassis: Part)
	model:SetAttribute("HasTreads", true)
	const length = TreadPath.getLength(chassis.Size)
	for _, side in { -1, 1 } do
		for lug = 1, TREAD_LUGS do
			const distance = lug / TREAD_LUGS * length
			const offset = TreadPath.getPoint(chassis.Size, side, distance)
			const link = Shapes.block(
				"Tread",
				Vector3.new(2.9, 0.5, length / TREAD_LUGS * 0.94),
				chassis.CFrame * offset,
				if lug % 2 == 0 then TIRE_COLOR else TREAD_COLOR,
				{ IsWelded = true }
			)
			link:SetAttribute("Side", side)
			link:SetAttribute("Distance", distance)
			addJoint("Belt", chassis, link, offset)
			link.Parent = model
		end
	end
end

local function addDust(chassis: Part)
	for _, side in { -1, 1 } do
		local attachment = Instance.new("Attachment")
		attachment.Name = "DustPoint"
		attachment.Position = Vector3.new(
			side * chassis.Size.X * 0.4,
			-chassis.Size.Y / 2 - 1.4,
			chassis.Size.Z * 0.42
		)
		local dust = Instance.new("ParticleEmitter")
		dust.Name = "Dust"
		dust.Texture = "rbxasset://textures/particles/smoke_main.dds"
		dust.Color = ColorSequence.new(Color3.fromRGB(196, 180, 160), Color3.fromRGB(176, 170, 162))
		dust.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.3, 3.4),
			NumberSequenceKeypoint.new(1, 0),
		})
		dust.Transparency = NumberSequence.new(0.35, 0.9)
		dust.Lifetime = NumberRange.new(0.5, 0.9)
		dust.Speed = NumberRange.new(4, 9)
		dust.SpreadAngle = Vector2.new(35, 35)
		dust.EmissionDirection = Enum.NormalId.Back
		dust.RotSpeed = NumberRange.new(-90, 90)
		dust.Rate = 0
		dust.LightEmission = 0.2
		dust.Parent = attachment
		attachment.Parent = chassis
	end
end

--[[
	Builds an anchored vehicle at a position. The invisible Chassis is the only
	part that collides, and the Seat holds the driver.
]]
function Module.build(vehicle: VehicleCatalog.Vehicle, cframe: CFrame): Model
	local model = Instance.new("Model")
	model.Name = "Truck"
	model:SetAttribute("VehicleId", vehicle.Id)

	local chassis = Instance.new("Part")
	chassis.Name = "Chassis"
	chassis.Size = vehicle.Size
	chassis.CFrame = cframe
	chassis.Transparency = 1
	chassis.Anchored = true
	chassis.RootPriority = 127
	chassis.CollisionGroup = "Truck"
	-- Slick sides let the truck slide along hedges and huts instead of
	-- snagging on them.
	chassis.CustomPhysicalProperties = PhysicalProperties.new(BODY_DENSITY, 0.05, 0, 100, 1)
	chassis.Parent = model
	model.PrimaryPart = chassis

	local seat = Instance.new("Seat")
	seat.Name = "DriverSeat"
	seat.Size = Vector3.new(2, 0.4, 2)
	seat.CFrame = cframe * CFrame.new(0, -vehicle.Size.Y * 0.2, -vehicle.Size.Z * 0.18)
	seat.Transparency = 1
	seat.CanCollide = false
	seat.CanTouch = false
	seat.CanQuery = false
	seat.Massless = true
	seat.Parent = model
	Shapes.weld(seat, chassis)

	local bodyPivot = addPivot("BodyPivot", model, chassis, CFrame.identity)
	local sculpt = Sculpts.get("VehicleModels", vehicle.Id)
	if sculpt then
		addSculptedBody(model, bodyPivot, vehicle, sculpt)
	else
		addBody(model, bodyPivot, vehicle)
	end
	addWheels(model, chassis, vehicle.TrimColor, sculpt)
	if vehicle.HasTreads then
		addTreads(model, chassis)
	end
	addDust(chassis)

	return model
end

return Module
