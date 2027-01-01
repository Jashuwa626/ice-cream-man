--!strict
-- Turns the meshes build.py wrote into the sumo suit of the game. Run it in Studio's
-- edit mode, in a place that holds Body.txt, Hair.txt and suit.json as StringValues
-- (Body, Hair, Info) under ServerStorage.SuitData. It uploads both meshes to the group
-- with the signed-in account, which needs "Allow Local Plugins To Create Assets" in
-- Studio's settings. Save ReplicatedStorage.SuitModels as SuitModels.rbxm afterwards.

const AssetService = game:GetService("AssetService")
const EncodingService = game:GetService("EncodingService")
const HttpService = game:GetService("HttpService")
const ReplicatedStorage = game:GetService("ReplicatedStorage")
const ServerStorage = game:GetService("ServerStorage")

const GROUP_ID = 15933965
const VERTEX_BYTES = 26
const MOST_BONES = 4 -- of one corner
-- Shows the suit in this Studio only, without uploading anything.
const IS_TRIAL = ServerStorage:GetAttribute("IsSuitTrial") == true

type Info = { Bones: { { any } }, Body: { number }, Hair: { number } }

const data = ServerStorage:FindFirstChild("SuitData") :: Folder

local function read(name: string): string
	return (data:FindFirstChild(name) :: StringValue).Value
end

const info: Info = HttpService:JSONDecode(read("Info"))

local function toVector(numbers: { number }): Vector3
	return Vector3.new(numbers[1], numbers[2], numbers[3])
end

local function getBoneCFrame(bone: { any }): CFrame
	local position = Vector3.new(bone[2], bone[3], bone[4]) - toVector(info.Body)
	return CFrame.new(position) * CFrame.Angles(0, 0, bone[5])
end

local function loadMesh(name: string): EditableMesh
	local bytes = EncodingService:Base64Decode(buffer.fromstring(read(name)))
	local vertexCount, faceCount = buffer.readu32(bytes, 0), buffer.readu32(bytes, 4)
	local mesh = AssetService:CreateEditableMesh()
	local bones: { number } = {}
	if name == "Body" then
		for _, bone in info.Bones do
			table.insert(
				bones,
				mesh:AddBone({ Name = bone[1], CFrame = getBoneCFrame(bone), Virtual = false })
			)
		end
	end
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
		local vertex = mesh:AddVertex(position)
		table.insert(vertices, vertex)
		table.insert(normals, mesh:AddNormal(normal.Unit))
		table.insert(colors, mesh:AddColor(color, 1))
		if #bones > 0 then
			local ids, weights = {}, {}
			for index = 0, MOST_BONES - 1 do
				local weight = buffer.readu8(bytes, at + 19 + index * 2)
				if weight > 0 then
					table.insert(ids, bones[buffer.readu8(bytes, at + 18 + index * 2) + 1])
					table.insert(weights, weight / 255)
				end
			end
			mesh:SetVertexBones(vertex, ids)
			mesh:SetVertexBoneWeights(vertex, weights)
		end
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

local function getContentAsync(name: string): Content
	local mesh = loadMesh(name)
	if IS_TRIAL then
		return Content.fromObject(mesh)
	end
	local result, assetId = AssetService:CreateAssetAsync(mesh, Enum.AssetType.Mesh, {
		Name = "Sumo suit " .. string.lower(name),
		Description = "The " .. string.lower(name) .. " of the sumo suit",
		CreatorId = GROUP_ID,
		CreatorType = Enum.AssetCreatorType.Group,
	})
	mesh:Destroy()
	if result ~= Enum.CreateAssetResult.Success then
		error(`{name}: {result.Name}`)
	end
	return Content.fromAssetId(assetId)
end

local function createPartAsync(name: string, middle: { number }): MeshPart
	local part = AssetService:CreateMeshPartAsync(getContentAsync(name), {
		CollisionFidelity = Enum.CollisionFidelity.Box,
	})
	part.Name = name
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Massless = true
	part.Material = Enum.Material.SmoothPlastic
	part.Color = Color3.new(1, 1, 1)
	part:SetAttribute("Middle", toVector(middle))
	return part
end

local models = ReplicatedStorage:FindFirstChild("SuitModels") :: Folder? or Instance.new("Folder")
models.Name = "SuitModels"
models:ClearAllChildren()
local body = createPartAsync("Body", info.Body)
for _, description in info.Bones do
	local bone = Instance.new("Bone")
	bone.Name = description[1]
	bone.CFrame = getBoneCFrame(description)
	bone.Parent = body
end
body.Parent = models
createPartAsync("Hair", info.Hair).Parent = models
models.Parent = ReplicatedStorage
return `{body.Size} {(models:FindFirstChild("Hair") :: MeshPart).Size}`
