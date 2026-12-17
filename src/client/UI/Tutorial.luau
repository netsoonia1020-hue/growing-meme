-- Tutorial banner and guide arrows (a beam from the player to a target, plus a bouncing marker).
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Theme = require("./Theme")
local Hud = require("./Hud")

local Tutorial = {}

local banner: Frame? = nil
local guides = {} -- name -> {beam, a0, a1, marker, conn}

local function clearGuide(name: string)
	local g = guides[name]
	if g then
		for _, x in { g.beam, g.a0, g.a1, g.marker } do
			if x then
				x:Destroy()
			end
		end
		if g.conn then
			g.conn:Disconnect()
		end
		guides[name] = nil
	end
end

local function showGuide(name: string, target: Instance?, color: Color3)
	clearGuide(name)
	if not target or not target:IsA("BasePart") then
		return
	end
	local character = Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local g = {}
	guides[name] = g
	g.a1 = Instance.new("Attachment")
	g.a1.Parent = target
	if root then
		g.a0 = Instance.new("Attachment")
		g.a0.Parent = root
		local beam = Instance.new("Beam")
		beam.Attachment0 = g.a0
		beam.Attachment1 = g.a1
		beam.Color = ColorSequence.new(color)
		beam.Width0 = 0.8
		beam.Width1 = 0.8
		beam.FaceCamera = true
		beam.LightEmission = 1
		beam.Texture = "rbxasset://textures/ui/Controls/RotateCamera/Arrow.png"
		beam.TextureMode = Enum.TextureMode.Static
		beam.TextureLength = 3
		beam.TextureSpeed = 1.5
		beam.Transparency = NumberSequence.new(0.15)
		beam.Parent = g.a0
		g.beam = beam
	end
	local marker = Instance.new("BillboardGui")
	marker.Size = UDim2.fromOffset(70, 70)
	marker.AlwaysOnTop = true
	marker.StudsOffsetWorldSpace = Vector3.new(0, 6, 0)
	marker.Adornee = target
	local t = Theme.text({ parent = marker, text = "▼", maxSize = 60, color = color, strokeThickness = 4 })
	local _ = t
	marker.Parent = Hud.gui()
	g.marker = marker
	local t0 = os.clock()
	g.conn = RunService.RenderStepped:Connect(function()
		if not target.Parent then
			clearGuide(name)
			return
		end
		marker.StudsOffsetWorldSpace = Vector3.new(0, 6 + math.abs(math.sin((os.clock() - t0) * 4)) * 1.5, 0)
	end)
end

function Tutorial.step(step: number, text: string?, target: Instance?)
	if banner then
		banner:Destroy()
		banner = nil
	end
	clearGuide("tutorial")
	if step == 0 or not text then
		return
	end
	local b = Theme.panel({ parent = Hud.gui(), name = "TutorialBanner", size = UDim2.new(0.86, 0, 0, 58),
		position = UDim2.new(0.5, 0, 1, -96), anchor = Vector2.new(0.5, 1), color = Theme.Colors.Purple })
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(560, 58)
	limit.Parent = b
	Theme.text({ parent = b, text = "안내 " .. step .. "/5  " .. text, size = UDim2.new(1, -20, 1, -10),
		position = UDim2.fromOffset(10, 5), maxSize = 26 })
	Theme.pop(b, 1.08)
	banner = b
	showGuide("tutorial", target, Color3.fromRGB(255, 230, 80))
end

function Tutorial.arrow(target: Instance?, seconds: number)
	showGuide("arrow", target, Color3.fromRGB(255, 80, 80))
	local myTarget = target
	task.delay(math.clamp(seconds or 10, 1, 30), function()
		local g = guides.arrow
		if g and g.a1 and g.a1.Parent == myTarget then
			clearGuide("arrow")
		end
	end)
end

-- Re-attach the beam start after respawn.
function Tutorial.refresh()
	for name, g in guides do
		if g.a1 and g.a1.Parent then
			showGuide(name, g.a1.Parent, (g.beam and g.beam.Color.Keypoints[1].Value) or Color3.new(1, 1, 0))
		end
	end
end

return Tutorial
