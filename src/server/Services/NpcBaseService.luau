-- NPC bases fill empty plots while fewer than 4 real players are in the server,
-- so there is always someone to steal from (and solo Studio tests work).
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Memes = require(ReplicatedStorage.Shared.Config.Memes)
local Spawner = require(ReplicatedStorage.Shared.Logic.Spawner)

local BaseService = require("./BaseService")
local WorldService = require("./WorldService")

local NpcBaseService = {}

NpcBaseService.TARGET_PLAYERS = 4
NpcBaseService.LOCK_EVERY = 90
NpcBaseService.LOCK_FOR = 30
NpcBaseService.GUARD_SPEED = 10

local NAMES = { "말랑 캠프", "뒹굴 캠프", "꿀잠 캠프", "냠냠 캠프" }
local rng = Random.new()
local npcSeq = 0

local function npcBases(): { any }
	local out = {}
	for _, b in BaseService.bases do
		if b.kind == "npc" and not b.removed then
			table.insert(out, b)
		end
	end
	table.sort(out, function(a, b)
		return a.createdAt < b.createdAt
	end)
	return out
end

local function randomEntry(): any
	local def
	repeat
		def = Memes.ById[Spawner.pickMeme(rng, 1)]
	until def.rarity == "Common" or def.rarity == "Rare" or def.rarity == "Epic"
	npcSeq += 1
	return { uid = "npc" .. npcSeq, memeId = def.id, bornAt = 0, slot = 0, fixedStage = rng:NextInteger(1, 3) }
end

local function buildGuard(plot): Model
	local m = Instance.new("Model")
	m.Name = "Guard"
	local body = Instance.new("Part")
	body.Name = "Body"
	body.Shape = Enum.PartType.Ball
	body.Size = Vector3.new(4, 4, 4)
	body.Color = Color3.fromRGB(80, 120, 230)
	body.Material = Enum.Material.SmoothPlastic
	body.Anchored = true
	body.CanCollide = false
	body.Parent = m
	local hat = Instance.new("Part")
	hat.Name = "Hat"
	hat.Size = Vector3.new(3, 1, 3)
	hat.Color = Color3.fromRGB(40, 50, 90)
	hat.Anchored = true
	hat.CanCollide = false
	hat.CFrame = body.CFrame * CFrame.new(0, 2.3, 0)
	hat.Parent = m
	local light = Instance.new("Part")
	light.Name = "Siren"
	light.Shape = Enum.PartType.Ball
	light.Size = Vector3.new(1, 1, 1)
	light.Material = Enum.Material.Neon
	light.Color = Color3.fromRGB(255, 60, 60)
	light.Anchored = true
	light.CanCollide = false
	light.CFrame = body.CFrame * CFrame.new(0, 3.2, 0)
	light.Parent = m
	for _, side in { -0.8, 0.8 } do
		local eye = Instance.new("Part")
		eye.Shape = Enum.PartType.Ball
		eye.Size = Vector3.new(0.9, 0.9, 0.9)
		eye.Color = Color3.new(1, 1, 1)
		eye.Anchored = true
		eye.CanCollide = false
		eye.CFrame = body.CFrame * CFrame.new(side, 0.5, -1.7)
		eye.Parent = m
	end
	m.PrimaryPart = body
	local _, label = WorldService.billboard(body, 4, 120, 30)
	label.Text = "경비"
	m.Parent = plot.folder
	return m
end

local function create(plot)
	local name = NAMES[(plot.index - 1) % #NAMES + 1]
	local entries = {}
	for _ = 1, rng:NextInteger(3, 6) do
		table.insert(entries, randomEntry())
	end
	local base = BaseService.createNpcBase(plot, name, entries)
	base.guard = buildGuard(plot)
	base.guardT = rng:NextNumber() * 10
	base.nextLockAt = os.time() + rng:NextInteger(20, NpcBaseService.LOCK_EVERY)
	base.nextRefillAt = os.time() + 60
	return base
end

local function remove(base)
	if base.guard then
		base.guard:Destroy()
		base.guard = nil
	end
	BaseService.removeBase(base)
end

-- Frees a plot for a joining real player by removing the newest NPC base.
-- A meme being carried from it stays with its carrier (owner-left rule).
function NpcBaseService.freeNpcPlot()
	local list = npcBases()
	local newest = list[#list]
	if not newest then
		return nil
	end
	local plot = newest.plot
	remove(newest)
	return plot
end

local function balance()
	local real = #Players:GetPlayers()
	local want = math.max(0, NpcBaseService.TARGET_PLAYERS - real)
	local list = npcBases()
	if #list < want then
		local plot = BaseService.freePlot()
		-- keep at least one plot free for the next real player
		local free = 0
		for i = 1, #WorldService.plots do
			if not BaseService.byPlot[i] then
				free += 1
			end
		end
		if plot and free > 1 then
			create(plot)
		end
	elseif #list > want then
		remove(list[#list])
	end
end

local function step(dt: number)
	local t = os.time()
	for _, base in BaseService.bases do
		if base.kind ~= "npc" or base.removed then
			continue
		end
		-- Guard patrols just inside the entrance.
		local guard = base.guard
		if guard and guard.Parent then
			base.guardT += dt
			local span = 13
			local period = (span * 4) / NpcBaseService.GUARD_SPEED
			local phase = (base.guardT % period) / period
			local x = if phase < 0.5 then -span + phase * 4 * span else span - (phase - 0.5) * 4 * span
			local bob = math.abs(math.sin(base.guardT * 8)) * 0.4
			local facing = if phase < 0.5 then -90 else 90
			guard:PivotTo(base.plot.origin * CFrame.new(x, 2.6 + bob, -WorldService.PLOT_D / 2 + 7)
				* CFrame.Angles(0, math.rad(facing), 0))
		end
		if t >= base.nextLockAt then
			base.nextLockAt = t + NpcBaseService.LOCK_EVERY
			BaseService.lock(base, NpcBaseService.LOCK_FOR)
		end
		if t >= base.nextRefillAt then
			base.nextRefillAt = t + 60
			if #base.memes < 3 then
				local e = randomEntry()
				table.insert(base.memes, e)
				BaseService.place(base, e)
			end
		end
	end
end

function NpcBaseService.start()
	BaseService.freeNpcPlot = NpcBaseService.freeNpcPlot
	RunService.Heartbeat:Connect(function(dt)
		local ok, err = pcall(step, dt)
		if not ok then
			warn("NpcBaseService step:", err)
		end
	end)
	task.spawn(function()
		task.wait(2)
		while true do
			pcall(balance)
			task.wait(5)
		end
	end)
end

return NpcBaseService
