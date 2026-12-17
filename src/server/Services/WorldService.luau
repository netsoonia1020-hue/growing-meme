-- Builds the map in code: ground, central meme parade (conveyor) and 8 base plots.
local PhysicsService = game:GetService("PhysicsService")
local Lighting = game:GetService("Lighting")

local WorldService = {}

WorldService.PLOT_W = 60
WorldService.PLOT_D = 50
WorldService.WALL_H = 9
WorldService.DOOR_W = 14
WorldService.conveyorPath = { Vector3.new(-135, 0, 0), Vector3.new(135, 0, 0) }
WorldService.plots = {}

local PLOT_X = { -105, -35, 35, 105 }
local PLOT_Z = 62
local SLOT_X = { -21, -7, 7, 21 }
local SLOT_Z = { -6, 4, 14, 22 } -- local z; negative = toward the conveyor (front)

local PALETTE = {
	Color3.fromRGB(255, 120, 150),
	Color3.fromRGB(120, 190, 255),
	Color3.fromRGB(140, 230, 140),
	Color3.fromRGB(255, 200, 90),
	Color3.fromRGB(200, 140, 255),
	Color3.fromRGB(90, 220, 210),
	Color3.fromRGB(255, 150, 90),
	Color3.fromRGB(170, 200, 255),
}

local function part(props): BasePart
	local p = Instance.new(props.Class or "Part")
	props.Class = nil
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in props do
		(p :: any)[k] = v
	end
	return p
end

function WorldService.billboard(adornee: BasePart, offsetY: number, w: number, h: number): (BillboardGui, TextLabel)
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(w, h)
	gui.StudsOffsetWorldSpace = Vector3.new(0, offsetY, 0)
	gui.AlwaysOnTop = false
	gui.MaxDistance = 120
	gui.LightInfluence = 0
	local t = Instance.new("TextLabel")
	t.Name = "Text"
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.Font = Enum.Font.FredokaOne
	t.TextScaled = true
	t.TextColor3 = Color3.new(1, 1, 1)
	t.Text = ""
	local s = Instance.new("UIStroke")
	s.Thickness = 3
	s.Color = Color3.fromRGB(40, 30, 60)
	s.Parent = t
	t.Parent = gui
	gui.Parent = adornee
	return gui, t
end

local function setupCollisionGroups()
	for i = 1, 8 do
		PhysicsService:RegisterCollisionGroup("Door" .. i)
		PhysicsService:RegisterCollisionGroup("Owner" .. i)
	end
	for i = 1, 8 do
		PhysicsService:CollisionGroupSetCollidable("Door" .. i, "Owner" .. i, false)
	end
end

local function buildGround(world: Folder)
	part({
		Name = "Ground",
		Size = Vector3.new(420, 2, 260),
		Position = Vector3.new(0, -1, 0),
		Color = Color3.fromRGB(120, 205, 110),
		Material = Enum.Material.Grass,
		Parent = world,
	})
	-- Parade road
	part({
		Name = "Parade",
		Size = Vector3.new(280, 0.4, 14),
		Position = Vector3.new(0, 0.2, 0),
		Color = Color3.fromRGB(255, 236, 180),
		Material = Enum.Material.SmoothPlastic,
		Parent = world,
	})
	for x = -130, 130, 10 do
		part({
			Name = "Stripe",
			Size = Vector3.new(4, 0.45, 14),
			Position = Vector3.new(x, 0.21, 0),
			Color = Color3.fromRGB(255, 190, 120),
			Material = Enum.Material.SmoothPlastic,
			CanCollide = false,
			Parent = world,
		})
	end
	-- Start and end gates
	for _, x in { -138, 138 } do
		for _, z in { -8, 8 } do
			part({ Name = "GatePost", Size = Vector3.new(2, 14, 2), Position = Vector3.new(x, 7, z),
				Color = Color3.fromRGB(255, 120, 200), Material = Enum.Material.SmoothPlastic, Parent = world })
		end
		local top = part({ Name = "GateTop", Size = Vector3.new(3, 3, 19), Position = Vector3.new(x, 15, 0),
			Color = Color3.fromRGB(255, 120, 200), Material = Enum.Material.SmoothPlastic, Parent = world })
		local _, t = WorldService.billboard(top, 4, 260, 60)
		t.Text = if x < 0 then "밈 행진 출발!" else "밈 행진 끝"
	end
	local spawn = Instance.new("SpawnLocation")
	spawn.Anchored = true
	spawn.Size = Vector3.new(10, 1, 10)
	spawn.Position = Vector3.new(0, 0.5, -18)
	spawn.Transparency = 1
	spawn.CanCollide = false
	spawn.Neutral = true
	spawn.Duration = 0
	spawn.Parent = world
end

local function buildPlot(world: Folder, index: number, origin: CFrame)
	local W, D, H = WorldService.PLOT_W, WorldService.PLOT_D, WorldService.WALL_H
	local color = PALETTE[index]
	local folder = Instance.new("Folder")
	folder.Name = "Plot" .. index
	folder.Parent = world

	local function at(x: number, y: number, z: number): CFrame
		return origin * CFrame.new(x, y, z)
	end

	part({ Name = "Floor", Size = Vector3.new(W, 0.6, D), CFrame = at(0, 0.3, 0),
		Color = color:Lerp(Color3.new(1, 1, 1), 0.55), Material = Enum.Material.SmoothPlastic, Parent = folder })
	-- Walls: back, left, right, and front with a gap for the entrance
	part({ Name = "Wall", Size = Vector3.new(W, H, 1.5), CFrame = at(0, H / 2, D / 2),
		Color = color, Material = Enum.Material.SmoothPlastic, Parent = folder })
	part({ Name = "Wall", Size = Vector3.new(1.5, H, D), CFrame = at(-W / 2, H / 2, 0),
		Color = color, Material = Enum.Material.SmoothPlastic, Parent = folder })
	part({ Name = "Wall", Size = Vector3.new(1.5, H, D), CFrame = at(W / 2, H / 2, 0),
		Color = color, Material = Enum.Material.SmoothPlastic, Parent = folder })
	local side = (W - WorldService.DOOR_W) / 2
	for _, sx in { -1, 1 } do
		part({ Name = "Wall", Size = Vector3.new(side, H, 1.5),
			CFrame = at(sx * (WorldService.DOOR_W / 2 + side / 2), H / 2, -D / 2),
			Color = color, Material = Enum.Material.SmoothPlastic, Parent = folder })
	end
	-- Invisible lid so nobody can jump over the walls
	part({ Name = "Lid", Size = Vector3.new(W, 1, D), CFrame = at(0, H + 0.5, 0), Transparency = 1, Parent = folder })

	-- Laser door (off by default)
	local door = part({ Name = "Door", Size = Vector3.new(WorldService.DOOR_W, H, 1), CFrame = at(0, H / 2, -D / 2),
		Color = Color3.fromRGB(255, 60, 90), Material = Enum.Material.Neon, Transparency = 1, CanCollide = false,
		CollisionGroup = "Door" .. index, Parent = folder })

	-- Sign with owner name and lock state
	local sign = part({ Name = "Sign", Size = Vector3.new(16, 5, 1), CFrame = at(0, H + 3.5, -D / 2),
		Color = color, Material = Enum.Material.SmoothPlastic, Parent = folder })
	local _, signText = WorldService.billboard(sign, 4.5, 300, 70)
	signText.Text = "빈 기지"

	-- Lock button just inside the entrance, to the right
	local lockButton = part({ Name = "LockButton", Size = Vector3.new(3, 1, 3), CFrame = at(10, 1.1, -D / 2 + 4),
		Color = Color3.fromRGB(255, 80, 80), Material = Enum.Material.Neon, Shape = Enum.PartType.Cylinder,
		Parent = folder })
	lockButton.CFrame = at(10, 1.1, -D / 2 + 4) * CFrame.Angles(0, 0, math.rad(90))
	-- Expand sign just inside, to the left
	local expandSign = part({ Name = "ExpandSign", Size = Vector3.new(4, 3, 1), CFrame = at(-10, 2, -D / 2 + 4),
		Color = Color3.fromRGB(255, 230, 120), Material = Enum.Material.SmoothPlastic, Parent = folder })

	-- Zone covers the inside of the base (used for delivery and lock checks)
	local zone = part({ Name = "Zone", Size = Vector3.new(W - 2, 14, D - 2), CFrame = at(0, 7, 0),
		Transparency = 1, CanCollide = false, CanTouch = false, CanQuery = false, Parent = folder })

	local slotCFrames, collectPads = {}, {}
	local n = 0
	for _, z in SLOT_Z do
		for _, x in SLOT_X do
			n += 1
			slotCFrames[n] = at(x, 0.6, z)
			local pad = part({ Name = "Pad" .. n, Size = Vector3.new(5, 0.3, 2.2), CFrame = at(x, 0.75, z - 4.4),
				Color = Color3.fromRGB(255, 215, 80), Material = Enum.Material.Neon, Transparency = 1,
				CanCollide = false, Parent = folder })
			collectPads[n] = pad
		end
	end

	WorldService.plots[index] = {
		index = index,
		origin = origin,
		folder = folder,
		slotCFrames = slotCFrames,
		collectPads = collectPads,
		entrance = door,
		door = door,
		lockButton = lockButton,
		expandSign = expandSign,
		sign = sign,
		signText = signText,
		zone = zone,
		color = color,
		-- outside the door, facing in; used to send intruders out
		outside = at(0, 3, -D / 2 - 6),
		spawn = at(0, 3, -D / 2 + 8),
	}
end

function WorldService.inZone(plot, position: Vector3): boolean
	local rel = plot.zone.CFrame:PointToObjectSpace(position)
	local half = plot.zone.Size / 2
	return math.abs(rel.X) <= half.X and math.abs(rel.Z) <= half.Z and rel.Y <= half.Y and rel.Y >= -half.Y - 4
end

function WorldService.start()
	setupCollisionGroups()
	Lighting.ClockTime = 14
	Lighting.Brightness = 3
	Lighting.OutdoorAmbient = Color3.fromRGB(170, 170, 190)
	local world = Instance.new("Folder")
	world.Name = "World"
	world.Parent = workspace
	buildGround(world)
	local i = 0
	for _, sideZ in { -PLOT_Z, PLOT_Z } do
		for _, x in PLOT_X do
			i += 1
			local center = Vector3.new(x, 0, sideZ)
			-- Look toward the parade so local -Z is the front of the base.
			local origin = CFrame.lookAt(center, Vector3.new(x, 0, 0))
			buildPlot(world, i, origin)
		end
	end
end

return WorldService
