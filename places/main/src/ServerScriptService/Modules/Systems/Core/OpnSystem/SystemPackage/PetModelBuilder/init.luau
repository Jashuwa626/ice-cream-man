--!strict

--[[
	Builds the pets modeled in Blender. Each template in PetModels is a Model of
	MeshParts, each with where it goes ("Offset") and where it turns ("Pivot") as
	attributes. tools/pets in the ice-cream-man repo makes them.
]]

-- How a limb moves: legs step, arms sway against them, and wings beat. Side is -1
-- on the left and 1 on the right.
export type Limb = { Kind: "Arm" | "Leg" | "Wing", Side: number, Pivot: Vector3 }
export type PetPiece = {
	Part: BasePart,
	Offset: CFrame,
	IsClosedLid: boolean, -- only shows while the eyes are closed
	IsOpenEye: boolean, -- only shows while they are open
	SoftSize: Vector3?, -- the size of a mesh that squashes along with the pet
	Limb: Limb?,
}
export type Pet = {
	Model: Model,
	Pieces: { PetPiece },
	Hover: number, -- studs off the ground at rest
	Bounce: number,
	IsRigid: boolean, -- true for hard things, which hop without squashing
}

const LIMBS: { [string]: ("Arm" | "Leg" | "Wing")? } = {
	ArmL = "Arm",
	ArmR = "Arm",
	LegL = "Leg",
	LegR = "Leg",
	WingL = "Wing",
	WingR = "Wing",
}

local Module = {}

--[[
	Builds a pet around its feet, facing -Z, or returns nil for an unknown one. The scale
	makes it smaller or bigger than usual.
]]
function Module.build(petId: string, scale: number?): Pet?
	local times = scale or 1
	local templates = script:FindFirstChild("PetModels")
	local template = templates and templates:FindFirstChild(petId)
	if not template or not template:IsA("Model") then
		return nil
	end
	local model = template:Clone()
	local isRigid = template:GetAttribute("IsRigid") == true
	local pet: Pet = {
		Model = model,
		Pieces = {},
		Hover = ((template:GetAttribute("Hover") :: any) or 0) * times,
		Bounce = ((template:GetAttribute("Bounce") :: any) or 0) * times,
		IsRigid = isRigid,
	}
	for _, part in model:GetChildren() do
		if not part:IsA("BasePart") then
			continue
		end
		local isLid = part.Name == "Lids"
		part.Transparency = if isLid then 1 else 0
		local kind = LIMBS[part.Name]
		local pivot = ((part:GetAttribute("Pivot") :: any) or Vector3.zero) * times
		local offset = (part:GetAttribute("Offset") :: any) or CFrame.identity
		offset = offset.Rotation + offset.Position * times
		part.Size *= times
		part.CFrame = offset
		table.insert(pet.Pieces, {
			Part = part,
			Offset = offset,
			IsClosedLid = isLid,
			IsOpenEye = part.Name == "Eyes",
			SoftSize = if isRigid then nil else part.Size,
			Limb = if kind
				then { Kind = kind, Side = math.sign(pivot.X), Pivot = pivot } :: any
				else nil,
		})
	end
	return pet
end

return Module
