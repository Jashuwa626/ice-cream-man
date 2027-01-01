--!strict
const ReplicatedStorage = game:GetService("ReplicatedStorage")

const JestGlobals = require("@game/ServerScriptService/Tests/Packages/JestGlobals")
const afterEach = JestGlobals.afterEach
const beforeEach = JestGlobals.beforeEach
const describe = JestGlobals.describe
const expect = JestGlobals.expect
const it = JestGlobals.it

const SuitBuilder = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/LoadoutSystem/SystemPackage/SuitBuilder"
)

local function addPart(parent: Instance, name: string, transparency: number): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Transparency = transparency
	part.Parent = parent
	return part
end

local function createCharacter(): Model
	local character = Instance.new("Model")
	addPart(character, "Head", 0)
	addPart(character, "UpperTorso", 0.25)
	addPart(character, "RightLowerLeg", 0)
	local hat = Instance.new("Accessory")
	hat.AccessoryType = Enum.AccessoryType.Hat
	addPart(hat, "Handle", 0.5)
	hat.Parent = character
	local arm = addPart(character, "LeftUpperArm", 0)
	local joint = Instance.new("Motor6D")
	joint.Name = "LeftShoulder"
	joint.C0 = CFrame.new(-1, 0.5, 0)
	joint.Parent = arm
	return character
end

local function describeLook(character: Model): { [string]: any }
	local look: { [string]: any } = {}
	for _, descendant in character:GetDescendants() do
		if descendant:IsA("BasePart") then
			look[descendant.Name] = descendant.Transparency
		elseif descendant:IsA("Motor6D") then
			look[descendant.Name] = tostring(descendant.C0)
		end
	end
	return look
end

describe("SuitBuilder", function()
	local models: Folder?
	local character: Model

	beforeEach(function()
		character = createCharacter()
		if not ReplicatedStorage:FindFirstChild("SuitModels") then
			local folder = Instance.new("Folder")
			folder.Name = "SuitModels"
			for _, name in { "Body", "Hair" } do
				local mesh = Instance.new("MeshPart")
				mesh.Name = name
				mesh:SetAttribute("Middle", Vector3.zero)
				mesh.Parent = folder
			end
			folder.Parent = ReplicatedStorage
			models = folder
		end
	end)

	afterEach(function()
		character:Destroy()
		if models then
			models:Destroy()
			models = nil
		end
	end)

	it("hides the body and hat under the suit", function()
		SuitBuilder.wear(character)

		local look = describeLook(character)
		expect({ look.UpperTorso, look.Handle, look.Head }).toEqual({ 1, 1, 0 })
	end)

	it("puts the avatar back exactly as it was when it comes off", function()
		local before = describeLook(character)

		local takeOff = SuitBuilder.wear(character) :: () -> ()
		takeOff()

		expect(describeLook(character)).toEqual(before)
	end)
end)
