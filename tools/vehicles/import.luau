--!strict
-- Turns the meshes build.py wrote into the vehicles and toys of the game. Run it in
-- Studio's edit mode, in a place that holds build.py's output as StringValues under
-- ServerStorage.ModelData. It uploads each mesh to the group with the signed-in
-- account, which needs "Allow Local Plugins To Create Assets" in Studio's settings.
-- With ModelData's IsPreview attribute on, nothing is uploaded, and the models last
-- only as long as the Studio session. Save ReplicatedStorage.VehicleModels and
-- ToyModels as .rbxm files afterwards. Running it again goes on where it stopped.

const AssetService = game:GetService("AssetService")
const EncodingService = game:GetService("EncodingService")
const ReplicatedStorage = game:GetService("ReplicatedStorage")
const ServerStorage = game:GetService("ServerStorage")

const GROUP_ID = 15933965
const WORKERS = 6
const VERTEX_BYTES = 18

type Row = { Folder: string, Id: string, Piece: string, Offset: Vector3 }

local data = ServerStorage:FindFirstChild("ModelData") :: Folder

local function readRows(): { Row }
	local rows: { Row } = {}
	for line in string.gmatch((data:FindFirstChild("Index") :: StringValue).Value, "[^\r\n]+") do
		local cells = string.split(line, ",")
		table.insert(rows, {
			Folder = cells[1],
			Id = cells[2],
			Piece = cells[3],
			Offset = Vector3.new(
				tonumber(cells[4]) :: number,
				tonumber(cells[5]) :: number,
				tonumber(cells[6]) :: number
			),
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
		Name = string.gsub(name, "_", " "),
		Description = "A piece of a vehicle or a toy",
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

local function getContentAsync(name: string): Content
	if data:GetAttribute("IsPreview") then
		return Content.fromObject(loadMesh(name))
	end
	return Content.fromAssetId(uploadAsync(name))
end

local function addPieceAsync(row: Row)
	local model = (ReplicatedStorage:FindFirstChild(row.Folder) :: Folder):FindFirstChild(
			row.Id
		) :: Folder
	if model:FindFirstChild(row.Piece) then
		return
	end
	local part = AssetService:CreateMeshPartAsync(getContentAsync(`{row.Id}_{row.Piece}`), {
		CollisionFidelity = Enum.CollisionFidelity.Box,
	})
	part.Name = row.Piece
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = row.Piece == "Body" or row.Piece == "Topper" or row.Piece == "Wheel"
	part.Color = Color3.new(1, 1, 1)
	part.Material = Enum.Material.SmoothPlastic
	part.CFrame = CFrame.new(row.Offset)
	part:SetAttribute("Offset", CFrame.new(row.Offset))
	part.Parent = model
end

local function ensureFolder(parent: Instance, name: string): Instance
	local known = parent:FindFirstChild(name)
	if known then
		return known
	end
	local folder = Instance.new("Folder")
	folder.Name = name
	folder.Parent = parent
	return folder
end

local rows = readRows()
for _, row in rows do
	ensureFolder(ensureFolder(ReplicatedStorage, row.Folder), row.Id)
end

local nextRow, working = 1, WORKERS
local problems: { string } = {}
for _ = 1, WORKERS do
	task.spawn(function()
		while rows[nextRow] do
			local row = rows[nextRow]
			nextRow += 1
			-- Uploading throws when Roblox is busy or refuses.
			local isDone, problem = pcall(addPieceAsync, row)
			if not isDone then
				table.insert(problems, `{row.Id} {row.Piece}: {problem}`)
			end
		end
		working -= 1
	end)
end
repeat
	task.wait(0.2)
until working == 0
return problems
