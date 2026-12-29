--!strict

const RunService = game:GetService("RunService")

-- Something with a line around it, as long as it is close enough.
type Drawing = { Model: Model, Center: Vector3 }

type Sheet = {
	Folder: Instance,
	CanInk: (part: BasePart) -> boolean,
	-- Parts whose names start with one of these are one thing, however big it is.
	Wholes: { [string]: Model? },
	Seen: { [Instance]: boolean? }, -- parts that stay loose
	Drawings: { Drawing },
	-- What the last part went into, for the next one.
	Last: { Model: Model, Low: Vector3, High: Vector3 }?,
}

const INK = Color3.fromRGB(74, 56, 74)
-- How see-through a line is: up close, on things that move, and around things too
-- big to have a distance. Lines on scenery fade out completely at REACH.
const NEAR_FADE = 0.5
const ACTOR_FADE = 0.4
const WHOLE_FADE = 0.7
const CHECK_SECONDS = 0.3
const PARTS_PER_CHECK = 900
const REACH = 260
const ACTOR_REACH = 420
const MOST_WIDTH = 46 -- studs, before a row of things is cut in two
const TOUCHING = 0.6
const LONE_WIDTH = 1.4 -- anything smaller is not worth a line
-- Slow computers draw fewer lines, and never none.
const SLOW_FRAME = 1 / 27
const FEWEST = 10
const SLOW_STEP = 12

local Module = {}

local sheets: { Sheet } = {}
local pens: { [Instance]: Highlight } = {}
local limit = 0
local extraFade = 0
local getActors: () -> { Instance } = function()
	return {}
end

local function getWhole(sheet: Sheet, name: string): Model?
	for prefix, whole in sheet.Wholes do
		if string.sub(name, 1, #prefix) == prefix then
			return whole
		end
	end
	return nil
end

local function addDrawing(sheet: Sheet, model: Model)
	table.insert(sheet.Drawings, { Model = model, Center = model:GetPivot().Position })
end

-- A thing is built one part after another, so parts that come in a row and touch
-- belong together.
local function sort(sheet: Sheet, part: BasePart)
	local whole = getWhole(sheet, part.Name)
	if whole then
		if not whole.Parent then
			whole.Parent = sheet.Folder
		end
		part.Parent = whole
		return
	end
	local half = part.ExtentsSize / 2
	local low, high = part.Position - half, part.Position + half
	local last = sheet.Last
	if last then
		local bottom, top = last.Low:Min(low), last.High:Max(high)
		local gap = (low - last.High):Max(last.Low - high)
		local span = top - bottom
		if
			math.max(gap.X, gap.Y, gap.Z) < TOUCHING
			and math.max(span.X, span.Z) < MOST_WIDTH
			and last.Model.Parent
		then
			last.Low = bottom
			last.High = top
			part.Parent = last.Model
			return
		end
	end
	if math.max(half.X, half.Y, half.Z) * 2 < LONE_WIDTH then
		sheet.Seen[part] = true
		return
	end
	local model = Instance.new("Model")
	model.Name = "Drawing"
	model.Parent = sheet.Folder
	part.Parent = model
	sheet.Last = { Model = model, Low = low, High = high }
	table.insert(sheet.Drawings, { Model = model, Center = part.Position })
end

local function sortSome(sheet: Sheet, budget: number): number
	for _, child in sheet.Folder:GetChildren() do
		if budget <= 0 then
			break
		end
		if sheet.Seen[child] then
			continue
		end
		if not child:IsA("BasePart") then
			sheet.Seen[child] = true
			if child:IsA("Model") and child.Name ~= "Drawing" then
				addDrawing(sheet, child)
			end
			continue
		end
		budget -= 1
		if sheet.CanInk(child) then
			sort(sheet, child)
		else
			sheet.Seen[child] = true
		end
	end
	return budget
end

local function draw(wanted: { [Instance]: number? })
	local free: { Highlight } = {}
	for model, pen in pens do
		if not wanted[model] then
			pens[model] = nil
			table.insert(free, pen)
		end
	end
	for model, fade in wanted do
		local held = pens[model]
		if held then
			held.OutlineTransparency = fade
			continue
		end
		local pen: Highlight = table.remove(free) or Instance.new("Highlight")
		pen.Name = "Ink"
		pen.FillTransparency = 1
		pen.OutlineColor = INK
		pen.OutlineTransparency = fade
		pen.DepthMode = Enum.HighlightDepthMode.Occluded
		pen.Adornee = model
		pen.Parent = workspace.CurrentCamera
		pens[model] = pen
	end
	for _, pen in free do
		pen:Destroy()
	end
end

-- Returns everything that gets a line, with how see-through the line is.
local function getWanted(): { [Instance]: number? }
	local view = workspace.CurrentCamera.CFrame
	local wanted: { [Instance]: number? } = {}
	local count = 0
	for _, actor in getActors() do
		local place = if actor:IsA("Model") then actor:GetPivot().Position else view.Position
		if (place - view.Position).Magnitude < ACTOR_REACH then
			wanted[actor] = ACTOR_FADE + extraFade
			count += 1
		end
	end
	local near: { { Model: Model, Gap: number } } = {}
	for _, sheet in sheets do
		for prefix, whole in sheet.Wholes do
			if whole and whole.Parent and #prefix > 0 then
				wanted[whole] = WHOLE_FADE + extraFade
				count += 1
			end
		end
		for _, drawing in sheet.Drawings do
			local offset = drawing.Center - view.Position
			local gap = offset.Magnitude
			local isAhead = gap < 40 or offset:Dot(view.LookVector) > gap * 0.35
			if gap < REACH and isAhead and drawing.Model.Parent then
				table.insert(near, { Model = drawing.Model, Gap = gap })
			end
		end
	end
	table.sort(near, function(first, second)
		return first.Gap < second.Gap
	end)
	for index = 1, math.min(#near, limit - count) do
		local drawing = near[index]
		local fade = NEAR_FADE + extraFade
		wanted[drawing.Model] = fade + (1 - fade) * drawing.Gap / REACH
	end
	return wanted
end

--[[
	Gathers the loose parts of a folder into the things they make up, now and as more
	arrive, and draws a line around the ones closest to the camera.
]]
function Module:AddFolder(folder: Instance, wholes: { string }, canInk: (part: BasePart) -> boolean)
	local models: { [string]: Model? } = {}
	for _, prefix in wholes do
		local model = Instance.new("Model")
		model.Name = prefix
		models[prefix] = model
	end
	table.insert(sheets, {
		Folder = folder,
		CanInk = canInk,
		Wholes = models,
		Seen = {},
		Drawings = {},
	})
end

--[[
	Sets what finds everything that moves by itself. It gets a line before anything
	else does.
]]
function Module:SetActors(finder: () -> { Instance })
	getActors = finder
end

--[[
	Starts drawing, with at most this many lines at a time, each see-through by this
	much more than usual.
]]
function Module:Run(most: number, fade: number)
	limit = most
	extraFade = fade
	local sinceCheck = 0
	local frames = 0
	RunService.Heartbeat:Connect(function(deltaTime: number)
		sinceCheck += deltaTime
		frames += 1
		if sinceCheck < CHECK_SECONDS then
			return
		end
		if sinceCheck / frames > SLOW_FRAME then
			limit = math.max(limit - SLOW_STEP, FEWEST)
		end
		sinceCheck = 0
		frames = 0
		local budget = PARTS_PER_CHECK
		for index = #sheets, 1, -1 do
			local sheet = sheets[index]
			if sheet.Folder.Parent then
				budget = sortSome(sheet, budget)
			else
				table.remove(sheets, index)
			end
		end
		draw(getWanted())
	end)
end

return Module
