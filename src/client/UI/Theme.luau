-- Look and feel: bright, rounded, outlined text, rarity colors, juicy tweens.
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Rarity = require(ReplicatedStorage.Shared.Config.Rarity)

local Theme = {}

Theme.Font = Enum.Font.FredokaOne
Theme.Colors = {
	Panel = Color3.fromRGB(255, 250, 240),
	Ink = Color3.fromRGB(45, 32, 70),
	Coin = Color3.fromRGB(255, 205, 60),
	Pink = Color3.fromRGB(255, 120, 170),
	Blue = Color3.fromRGB(90, 170, 255),
	Mint = Color3.fromRGB(80, 215, 160),
	Purple = Color3.fromRGB(170, 110, 255),
	Red = Color3.fromRGB(255, 95, 95),
	Gray = Color3.fromRGB(170, 170, 185),
	White = Color3.new(1, 1, 1),
}
Theme.NoticeColors = {
	info = Color3.fromRGB(90, 170, 255),
	good = Color3.fromRGB(80, 205, 120),
	bad = Color3.fromRGB(255, 95, 95),
	server = Color3.fromRGB(190, 110, 255),
}

function Theme.rarityColor(rarity: string): Color3
	local c = Rarity.Info[rarity].rgb
	return Color3.fromRGB(c[1], c[2], c[3])
end

function Theme.rainbow(parent: Instance)
	local g = Instance.new("UIGradient")
	g.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 90, 90)),
		ColorSequenceKeypoint.new(0.25, Color3.fromRGB(255, 220, 80)),
		ColorSequenceKeypoint.new(0.5, Color3.fromRGB(90, 230, 120)),
		ColorSequenceKeypoint.new(0.75, Color3.fromRGB(90, 160, 255)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(210, 100, 255)),
	})
	g.Parent = parent
	return g
end

function Theme.corner(parent: Instance, r: number?)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, r or 16)
	c.Parent = parent
	return c
end

function Theme.stroke(parent: Instance, thickness: number?, color: Color3?)
	local s = Instance.new("UIStroke")
	s.Thickness = thickness or 3
	s.Color = color or Theme.Colors.Ink
	s.ApplyStrokeMode = if parent:IsA("TextLabel") or parent:IsA("TextButton")
		then Enum.ApplyStrokeMode.Contextual
		else Enum.ApplyStrokeMode.Border
	s.Parent = parent
	return s
end

function Theme.text(props): TextLabel
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Font = Theme.Font
	t.TextColor3 = props.color or Theme.Colors.White
	t.TextScaled = true
	t.Text = props.text or ""
	t.Size = props.size or UDim2.fromScale(1, 1)
	t.Position = props.position or UDim2.new()
	t.AnchorPoint = props.anchor or Vector2.zero
	t.TextXAlignment = props.alignX or Enum.TextXAlignment.Center
	t.Name = props.name or "Text"
	if props.outline ~= false then
		Theme.stroke(t, props.strokeThickness or 2.5)
	end
	local c = Instance.new("UITextSizeConstraint")
	c.MaxTextSize = props.maxSize or 40
	c.Parent = t
	t.Parent = props.parent
	return t
end

function Theme.panel(props): Frame
	local f = Instance.new("Frame")
	f.BackgroundColor3 = props.color or Theme.Colors.Panel
	f.BackgroundTransparency = props.transparency or 0
	f.Size = props.size or UDim2.fromScale(1, 1)
	f.Position = props.position or UDim2.new()
	f.AnchorPoint = props.anchor or Vector2.zero
	f.Name = props.name or "Panel"
	Theme.corner(f, props.radius or 16)
	if props.stroke ~= false then
		Theme.stroke(f, 3)
	end
	f.Parent = props.parent
	return f
end

function Theme.pop(gui: GuiObject, amount: number?)
	local scale = gui:FindFirstChildOfClass("UIScale") or Instance.new("UIScale")
	scale.Parent = gui
	scale.Scale = 1
	local up = TweenService:Create(scale, TweenInfo.new(0.08, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Scale = amount or 1.15 })
	up.Completed:Connect(function()
		TweenService:Create(scale, TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 })
			:Play()
	end)
	up:Play()
end

-- Big rounded button with press feedback. Height should be >= 64 px for thumbs.
function Theme.button(props): TextButton
	local b = Instance.new("TextButton")
	b.AutoButtonColor = false
	b.BackgroundColor3 = props.color or Theme.Colors.Coin
	b.Size = props.size or UDim2.fromOffset(120, 64)
	b.Position = props.position or UDim2.new()
	b.AnchorPoint = props.anchor or Vector2.zero
	b.Text = ""
	b.Name = props.name or "Button"
	Theme.corner(b, props.radius or 18)
	Theme.stroke(b, 3)
	local label = Theme.text({ parent = b, text = props.text, size = UDim2.fromScale(0.9, 0.8),
		position = UDim2.fromScale(0.5, 0.5), anchor = Vector2.new(0.5, 0.5), maxSize = props.maxSize or 30 })
	label.Name = "Label"
	b.MouseButton1Down:Connect(function()
		TweenService:Create(b, TweenInfo.new(0.06), { BackgroundColor3 = (props.color or Theme.Colors.Coin):Lerp(Color3.new(0, 0, 0), 0.15) }):Play()
	end)
	local function release()
		TweenService:Create(b, TweenInfo.new(0.12), { BackgroundColor3 = props.color or Theme.Colors.Coin }):Play()
	end
	b.MouseButton1Up:Connect(release)
	b.MouseLeave:Connect(release)
	if props.onClick then
		b.Activated:Connect(function()
			Theme.pop(b, 1.08)
			props.onClick()
		end)
	end
	b.Parent = props.parent
	return b
end

return Theme
