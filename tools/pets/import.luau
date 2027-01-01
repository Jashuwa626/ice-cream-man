--!strict
-- Turns the meshes build.py wrote into the pets of the game. Run it in Studio's
-- edit mode, in a place that holds build.py's output as StringValues under
-- ServerStorage.PetData. It uploads each mesh to the group with the signed-in
-- account, which needs "Allow Local Plugins To Create Assets" in Studio's
-- settings. Save ReplicatedStorage.PetModels afterwards as PetModels.rbxm in the shared
-- package of opn-hub, where every game gets its pets from.
-- Running it again goes on where it stopped.

const AssetService = game:GetService("AssetService")
const EncodingService = game:GetService("EncodingService")
const ReplicatedStorage = game:GetService("ReplicatedStorage")
const ServerStorage = game:GetService("ServerStorage")

const GROUP_ID = 15933965
const WORKERS = 6
const VERTEX_BYTES = 18

type Row = {
	Pet: string,
	Piece: string,
	Offset: Vector3,
	Pivot: Vector3,
	Hover: number,
	Bounce: number,
	IsRigid: boolean,
}

local data = ServerStorage:FindFirstChild("PetData") :: Folder

local function readRows(): { Row }
	local rows: { Row } = {}
	for line in string.gmatch((data:FindFirstChild("Index") :: StringValue).Value, "[^\r\n]+") do
		local cells = string.split(line, ",")
		local numbers: { number } = {}
		for index = 3, 10 do
			table.insert(numbers, tonumber(cells[index]) :: number)
		end
		table.insert(rows, {
			Pet = cells[1],
			Piece = cells[2],
			Offset = Vector3.new(numbers[1], numbers[2], numbers[3]),
			Pivot = Vector3.new(numbers[4], numbers[5], numbers[6]),
			Hover = numbers[7],
			Bounce = numbers[8],
			IsRigid = cells[11] == "1",
		})
	end
	return rows
end

local function loadMesh(name: string): EditableMesh
	local text = (data:FindFirstChild(name) :: StringValue).Value
	local bytes = EncodingService:Base64Decode(buffer.fromstring(text))
	local vertexCount, faceCount = buffer.readu32(bytes, 0), buffer.readu32(bytes, 4)
	local mesh = AssetService:CreateEditableMesh()
	local vertices, normals, colors = {}, {}, {}
	local at = 8
	for _ = 1, vertexCount do
		local position = Vector3.new(
			buffer.readf32(bytes, at),
			buffer.readf32(bytes, at + 4),
			buffer.readf32(bytes, at + 8)
		)
		local normal = Vector3.new(
			buffer.readi8(bytes, at + 12),
			buffer.readi8(bytes, at + 13),
			buffer.readi8(bytes, at + 14)
		)
		local color = Color3.fromRGB(
			buffer.readu8(bytes, at + 15),
			buffer.readu8(bytes, at + 16),
			buffer.readu8(bytes, at + 17)
		)
		table.insert(vertices, mesh:AddVertex(position))
		table.insert(normals, mesh:AddNormal(normal.Unit))
		table.insert(colors, mesh:AddColor(color, 1))
		at += VERTEX_BYTES
	end
	for _ = 1, faceCount do
		local a = buffer.readu16(bytes, at) + 1
		local b = buffer.readu16(bytes, at + 2) + 1
		local c = buffer.readu16(bytes, at + 4) + 1
		at += 6
		local face = mesh:AddTriangle(vertices[a], vertices[b], vertices[c])
		mesh:SetFaceNormals(face, { normals[a], normals[b], normals[c] })
		mesh:SetFaceColors(face, { colors[a], colors[b], colors[c] })
	end
	return mesh
end

local function uploadAsync(name: string): number
	local known = data:GetAttribute(name)
	if typeof(known) == "number" then
		return known
	end
	local mesh = loadMesh(name)
	local result, assetId = AssetService:CreateAssetAsync(mesh, Enum.AssetType.Mesh, {
		Name = "Pet " .. string.gsub(name, "_", " "),
		Description = "A pet's mesh",
		CreatorId = GROUP_ID,
		CreatorType = Enum.AssetCreatorType.Group,
	})
	mesh:Destroy()
	if result ~= Enum.CreateAssetResult.Success then
		error(`{name}: {result.Name}`)
	end
	data:SetAttribute(name, assetId)
	return assetId
end

local function addPieceAsync(models: Folder, row: Row)
	local model = models:FindFirstChild(row.Pet) :: Model
	if model:FindFirstChild(row.Piece) then
		return
	end
	local assetId = uploadAsync(`{row.Pet}_{row.Piece}`)
	local part = AssetService:CreateMeshPartAsync(Content.fromAssetId(assetId), {
		CollisionFidelity = Enum.CollisionFidelity.Box,
	})
	part.Name = row.Piece
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = row.Piece == "Body"
	part.Color = Color3.new(1, 1, 1)
	part.Material = if row.Piece == "Glow" then Enum.Material.Neon else Enum.Material.SmoothPlastic
	part.CFrame = CFrame.new(row.Offset)
	part:SetAttribute("Offset", CFrame.new(row.Offset))
	part:SetAttribute("Pivot", row.Pivot)
	part.Parent = model
end

local rows = readRows()
local models = ReplicatedStorage:FindFirstChild("PetModels") :: Folder? or Instance.new("Folder")
models.Name = "PetModels"
models.Parent = ReplicatedStorage
for _, row in rows do
	if not models:FindFirstChild(row.Pet) then
		local model = Instance.new("Model")
		model.Name = row.Pet
		model:SetAttribute("Hover", row.Hover)
		model:SetAttribute("Bounce", row.Bounce)
		model:SetAttribute("IsRigid", row.IsRigid)
		model.Parent = models
	end
end

local nextRow, working = 1, WORKERS
local problems: { string } = {}
for _ = 1, WORKERS do
	task.spawn(function()
		while rows[nextRow] do
			local row = rows[nextRow]
			nextRow += 1
			-- Uploading throws when Roblox is busy or refuses.
			local isDone, problem = pcall(addPieceAsync, models, row)
			if not isDone then
				table.insert(problems, `{row.Pet} {row.Piece}: {problem}`)
			end
		end
		working -= 1
	end)
end
repeat
	task.wait(0.2)
until working == 0
return problems
