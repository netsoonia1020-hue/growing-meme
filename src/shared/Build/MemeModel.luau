-- Builds meme models from the part recipes in Config/Memes.
local Memes = require("../Config/Memes")
local Rarity = require("../Config/Rarity")
local Stages = require("../Config/Stages")

local MemeModel = {}

local SHAPES = {
	Ball = Enum.PartType.Ball,
	Block = Enum.PartType.Block,
	Cylinder = Enum.PartType.Cylinder,
}

local function rgb(c: { number }): Color3
	return Color3.fromRGB(c[1], c[2], c[3])
end

local function makePart(spec, name: string): BasePart
	local p: BasePart
	if spec.shape == "Wedge" then
		p = Instance.new("WedgePart")
	else
		local part = Instance.new("Part")
		part.Shape = SHAPES[spec.shape] or Enum.PartType.Block
		p = part
	end
	p.Name = name
	p.Size = Vector3.new(spec.s[1], spec.s[2], spec.s[3])
	p.Color = rgb(spec.c)
	p.Material = if spec.neon then Enum.Material.Neon elseif spec.glass then Enum.Material.Glass else Enum.Material.SmoothPlastic
	if spec.glass then
		p.Transparency = 0.6
	end
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = true
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	return p
end

local function cframeFor(spec, origin: CFrame): CFrame
	local o = spec.o or { 0, 0, 0 }
	local r = spec.rot or { 0, 0, 0 }
	return origin * CFrame.new(o[1], o[2], o[3]) * CFrame.Angles(math.rad(r[1]), math.rad(r[2]), math.rad(r[3]))
end

local function addEyes(model: Model, body: BasePart)
	local half = body.Size / 2
	for _, x in { -0.35, 0.35 } do
		local eye = Instance.new("Part")
		eye.Name = "Eye"
		eye.Shape = Enum.PartType.Ball
		eye.Size = Vector3.new(0.55, 0.55, 0.55)
		eye.Color = Color3.fromRGB(255, 255, 255)
		eye.Material = Enum.Material.SmoothPlastic
		eye.Anchored = true
		eye.CanCollide = false
		eye.CastShadow = false
		eye.CFrame = body.CFrame * CFrame.new(x * half.X, half.Y * 0.35, -half.Z * 0.92)
		eye.Parent = model
		local pupil = eye:Clone()
		pupil.Name = "Pupil"
		pupil.Size = Vector3.new(0.3, 0.3, 0.3)
		pupil.Color = Color3.fromRGB(20, 20, 30)
		pupil.CFrame = eye.CFrame * CFrame.new(0, 0, -0.2)
		pupil.Parent = model
	end
end

local function makeLabel(memeId: string): BillboardGui
	local def = Memes.ById[memeId]
	local info = Rarity.Info[def.rarity]
	local gui = Instance.new("BillboardGui")
	gui.Name = "Label"
	gui.Size = UDim2.fromOffset(200, 64)
	gui.StudsOffsetWorldSpace = Vector3.new(0, 3, 0)
	gui.AlwaysOnTop = true
	gui.MaxDistance = 80
	gui.LightInfluence = 0

	local function line(name: string, y: number, h: number, color: Color3, text: string)
		local l = Instance.new("TextLabel")
		l.Name = name
		l.BackgroundTransparency = 1
		l.Size = UDim2.new(1, 0, 0, h)
		l.Position = UDim2.fromOffset(0, y)
		l.Font = Enum.Font.FredokaOne
		l.TextScaled = true
		l.TextColor3 = color
		l.Text = text
		local stroke = Instance.new("UIStroke")
		stroke.Thickness = 2
		stroke.Color = Color3.fromRGB(25, 25, 35)
		stroke.Parent = l
		l.Parent = gui
		return l
	end
	line("Name", 0, 24, Color3.new(1, 1, 1), def.name)
	local rar = line("Rarity", 24, 18, Color3.fromRGB(info.rgb[1], info.rgb[2], info.rgb[3]), info.name)
	if info.rainbow then
		local g = Instance.new("UIGradient")
		g.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 80, 80)),
			ColorSequenceKeypoint.new(0.33, Color3.fromRGB(255, 220, 60)),
			ColorSequenceKeypoint.new(0.66, Color3.fromRGB(80, 220, 120)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(90, 140, 255)),
		})
		g.Parent = rar
		rar.TextColor3 = Color3.new(1, 1, 1)
	end
	line("Extra", 42, 20, Color3.fromRGB(255, 230, 120), "")
	return gui
end

-- Returns a Model at the origin whose PrimaryPart is the body. Scaled to the stage size.
function MemeModel.build(memeId: string, stage: number): Model
	local def = Memes.ById[memeId]
	assert(def, "unknown meme " .. tostring(memeId))
	local model = Instance.new("Model")
	model.Name = memeId
	local origin = CFrame.new(0, def.recipe.body.s[2] / 2, 0)
	local body = makePart(def.recipe.body, "Body")
	body.CFrame = cframeFor(def.recipe.body, origin)
	body.Parent = model
	model.PrimaryPart = body
	for i, spec in def.recipe.parts do
		local p = makePart(spec, "Part" .. i)
		p.CFrame = cframeFor(spec, origin)
		p.Parent = model
	end
	addEyes(model, body)
	local label = makeLabel(memeId)
	label.Parent = body
	model:SetAttribute("MemeId", memeId)
	MemeModel.setStage(model, stage)
	return model
end

-- Scales the model to the stage size, keeping its base on the ground.
function MemeModel.setStage(model: Model, stage: number)
	local size = Stages.List[stage].size
	local before = model:GetPivot()
	local _, oldExtents = model:GetBoundingBox()
	local oldBottom = before.Position.Y - oldExtents.Y / 2
	model:ScaleTo(size)
	local cf, ext = model:GetBoundingBox()
	local newBottom = cf.Position.Y - ext.Y / 2
	model:PivotTo(model:GetPivot() + Vector3.new(0, oldBottom - newBottom, 0))
	model:SetAttribute("Stage", stage)
	local label = model.PrimaryPart and model.PrimaryPart:FindFirstChild("Label")
	if label then
		(label :: BillboardGui).StudsOffsetWorldSpace = Vector3.new(0, ext.Y / 2 + 2, 0)
	end
end

function MemeModel.setExtra(model: Model, text: string)
	local label = model.PrimaryPart and model.PrimaryPart:FindFirstChild("Label")
	if label then
		(label:FindFirstChild("Extra") :: TextLabel).Text = text
	end
end

return MemeModel
