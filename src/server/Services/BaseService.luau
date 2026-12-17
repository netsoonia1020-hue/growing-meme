-- Bases: plot assignment, placing memes in slots, growth, income pads, selling, slot expansion, lock.
-- A "base" belongs to a player or to an NPC (see NpcBaseService); stealing treats both the same.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Memes = require(ReplicatedStorage.Shared.Config.Memes)
local Stages = require(ReplicatedStorage.Shared.Config.Stages)
local Growth = require(ReplicatedStorage.Shared.Logic.Growth)
local Economy = require(ReplicatedStorage.Shared.Logic.Economy)
local Format = require(ReplicatedStorage.Shared.Logic.Format)
local MemeModel = require(ReplicatedStorage.Shared.Build.MemeModel)
local Net = require(ReplicatedStorage.Shared.Net)

local DataService = require("./DataService")
local WorldService = require("./WorldService")
local MonetizationService = require("./MonetizationService")

local BaseService = {}

BaseService.bases = {} -- list of base objects
BaseService.byPlayer = {} :: { [Player]: any }
BaseService.byPlot = {} :: { [number]: any }

-- Hooks other services set (avoids require cycles)
BaseService.grabHandler = nil :: ((Player, any, string) -> ())?
BaseService.freeNpcPlot = nil :: (() -> any)?
-- Set by StealService: handles a carrying thief caught inside a base when it locks. Returns true if handled.
BaseService.onExpel = nil :: ((Player) -> boolean)?
BaseService.carryInfo = function(_player: Player): any
	return nil
end
local stageUpFns = {}
local assignedFns = {}
function BaseService.onStageUp(fn)
	table.insert(stageUpFns, fn)
end
function BaseService.onAssigned(fn)
	table.insert(assignedFns, fn)
end

local SOUND_GROW = "rbxasset://sounds/electronicpingshort.wav"

-- Helpers --------------------------------------------------------------------
local function now(): number
	return os.time()
end

function BaseService.slotCount(base): number
	if base.kind == "npc" then
		return Economy.MAX_SLOTS
	end
	local d = DataService.get(base.player)
	if not d then
		return 0
	end
	local bonus = if MonetizationService.has(base.player, "VipBase") then 4 else 0
	return math.min(Economy.MAX_SLOTS, d.slots + bonus)
end

function BaseService.entries(base): { any }
	if base.kind == "npc" then
		return base.memes
	end
	local d = DataService.get(base.player)
	return if d then d.memes else {}
end

function BaseService.freeSlots(base): number
	return BaseService.slotCount(base) - #BaseService.entries(base)
end

function BaseService.freeSlotsOf(player: Player): number
	local base = BaseService.byPlayer[player]
	return if base then BaseService.freeSlots(base) else 0
end

function BaseService.findEntry(base, uid: string): any?
	for _, e in BaseService.entries(base) do
		if e.uid == uid then
			return e
		end
	end
	return nil
end

function BaseService.stageOf(_base, entry): number
	if entry.fixedStage then
		return entry.fixedStage
	end
	local s = Growth.stageAt(now() - entry.bornAt)
	return s
end

function BaseService.incomeOf(player: Player): number
	local base = BaseService.byPlayer[player]
	if not base then
		return 0
	end
	local sum = 0
	for _, e in BaseService.entries(base) do
		sum += Economy.incomePerSecond(e.memeId, BaseService.stageOf(base, e))
	end
	return sum
end

function BaseService.biggestStage(player: Player): number
	local base = BaseService.byPlayer[player]
	local best = 0
	if base then
		for _, e in BaseService.entries(base) do
			best = math.max(best, BaseService.stageOf(base, e))
		end
	end
	return best
end

function BaseService.memeAt(plotIndex: number, slotIndex: number): (any?, string?)
	local base = BaseService.byPlot[plotIndex]
	if not base then
		return nil, nil
	end
	for _, e in BaseService.entries(base) do
		if e.slot == slotIndex then
			return base, e.uid
		end
	end
	return base, nil
end

function BaseService.isLocked(base): boolean
	return now() < base.lockedUntil
end

-- State push -----------------------------------------------------------------
function BaseService.pushState(player: Player)
	local base = BaseService.byPlayer[player]
	local d = DataService.get(player)
	if not base or not d then
		return
	end
	local t = now()
	local slots = BaseService.slotCount(base)
	local expandCost = if slots < Economy.MAX_SLOTS then Economy.slotCost(slots) else nil
	Net.get("DataChanged"):FireClient(player, {
		coins = d.coins,
		income = BaseService.incomeOf(player),
		slots = slots,
		maxSlots = Economy.MAX_SLOTS,
		memeCount = #d.memes,
		expandCost = expandCost,
		lockLevel = d.lockLevel,
		lockSeconds = Economy.lockSeconds(d.lockLevel),
		lockUpgradeCost = Economy.lockUpgradeCost(d.lockLevel),
		lockedFor = math.max(0, base.lockedUntil - t),
		lockReadyIn = math.max(0, base.lockCooldownUntil - t),
		protectedFor = math.max(0, base.protectedUntil - t),
		passes = MonetizationService.passStates(player),
		boostLeft = math.max(0, d.boostUntil - t),
		luckLeft = MonetizationService.serverLuckLeft(),
		index = d.index,
		titles = d.titles,
		streak = d.dailyStreak,
		plot = base.plot.index,
	})
end

-- Models and prompts --------------------------------------------------------------
local function prompt(parent: Instance, action: string, object: string, hold: number, audience: string, ownerId: number)
	local p = Instance.new("ProximityPrompt")
	p.ActionText = action
	p.ObjectText = object
	p.HoldDuration = hold
	p.RequiresLineOfSight = false
	p.MaxActivationDistance = 10
	p:SetAttribute("Audience", audience) -- "owner" | "others"
	p:SetAttribute("OwnerId", ownerId)
	p.Parent = parent
	return p
end

local function ownerId(base): number
	return if base.kind == "player" then base.player.UserId else -1
end

local function placeOnGround(model: Model, cf: CFrame)
	model:PivotTo(cf)
	local bb, size = model:GetBoundingBox()
	local bottom = bb.Position.Y - size.Y / 2
	model:PivotTo(model:GetPivot() + Vector3.new(0, cf.Position.Y - bottom, 0))
end

local function refreshLabel(base, entry, model: Model)
	local stage = BaseService.stageOf(base, entry)
	local ips = Economy.incomePerSecond(entry.memeId, stage)
	MemeModel.setExtra(model, Stages.List[stage].name .. " · +" .. Format.short(ips) .. "/s")
	local sell = model.PrimaryPart and model.PrimaryPart:FindFirstChild("SellPrompt")
	if sell then
		(sell :: ProximityPrompt).ObjectText = "+" .. Format.short(Economy.sellPrice(entry.memeId, stage)) .. " 코인"
	end
	local grab = model.PrimaryPart and model.PrimaryPart:FindFirstChild("GrabPrompt")
	if grab then
		(grab :: ProximityPrompt).MaxActivationDistance = 8 + Stages.List[stage].size * 2
	end
end

local function sellMeme(player: Player, base, uid: string)
	if BaseService.byPlayer[player] ~= base then
		return
	end
	local entry = BaseService.findEntry(base, uid)
	if not entry then
		return
	end
	local stage = BaseService.stageOf(base, entry)
	local price = Economy.sellPrice(entry.memeId, stage)
	BaseService.removeModel(base, uid)
	DataService.removeMeme(player, uid)
	DataService.addCoins(player, price)
	Net.get("Notice"):FireClient(player, Memes.ById[entry.memeId].name .. " 판매 +" .. Format.short(price), "good")
end

function BaseService.removeModel(base, uid: string)
	local m = base.models[uid]
	if m then
		m:Destroy()
		base.models[uid] = nil
	end
	base.stageCache[uid] = nil
end

-- Puts an entry (already in the base's data) into a free slot and builds its model.
function BaseService.place(base, entry)
	local used = {}
	for _, e in BaseService.entries(base) do
		if e ~= entry and e.slot and e.slot > 0 then
			used[e.slot] = true
		end
	end
	local slots = BaseService.slotCount(base)
	if not entry.slot or entry.slot < 1 or entry.slot > slots or used[entry.slot] then
		entry.slot = 0
		for i = 1, slots do
			if not used[i] then
				entry.slot = i
				break
			end
		end
	end
	if entry.slot == 0 then
		return -- no room; caller checked freeSlots, so this only happens on corrupted data
	end
	BaseService.removeModel(base, entry.uid)
	local stage = BaseService.stageOf(base, entry)
	local model = MemeModel.build(entry.memeId, stage)
	model.Name = "Meme_" .. entry.uid
	model:SetAttribute("Uid", entry.uid)
	model:SetAttribute("OwnerId", ownerId(base))
	placeOnGround(model, base.plot.slotCFrames[entry.slot])
	local body = model.PrimaryPart :: BasePart
	if base.kind == "player" then
		local sp = prompt(body, "팔기", "", 0.6, "owner", ownerId(base))
		sp.Name = "SellPrompt"
		sp.KeyboardKeyCode = Enum.KeyCode.R
		sp.Triggered:Connect(function(who)
			sellMeme(who, base, entry.uid)
		end)
	end
	local gp = prompt(body, "훔치기", Memes.ById[entry.memeId].name, 1.5, "others", ownerId(base))
	gp.Name = "GrabPrompt"
	gp.Triggered:Connect(function(who)
		if BaseService.grabHandler then
			BaseService.grabHandler(who, base, entry.uid)
		end
	end)
	model.Parent = base.plot.folder
	base.models[entry.uid] = model
	base.stageCache[entry.uid] = stage
	refreshLabel(base, entry, model)
end

-- Places any entry that has no model yet (e.g. it did not fit before the VIP pass was known).
function BaseService.placeMissing(base)
	for _, e in BaseService.entries(base) do
		if not base.models[e.uid] then
			BaseService.place(base, e)
		end
	end
end

local function growEffect(model: Model)
	local body = model.PrimaryPart
	if not body then
		return
	end
	local fx = Instance.new("ParticleEmitter")
	fx.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	fx.Rate = 0
	fx.Speed = NumberRange.new(8, 14)
	fx.Lifetime = NumberRange.new(0.6, 1)
	fx.SpreadAngle = Vector2.new(180, 180)
	fx.Color = ColorSequence.new(Color3.fromRGB(255, 240, 120))
	fx.Parent = body
	fx:Emit(40)
	local s = Instance.new("Sound")
	s.SoundId = SOUND_GROW
	s.Volume = 0.8
	s.PlaybackSpeed = 0.8
	s.Parent = body
	s:Play()
	task.delay(2, function()
		fx:Destroy()
		s:Destroy()
	end)
end

-- Pads ----------------------------------------------------------------------------
local function refreshPads(base)
	local slots = BaseService.slotCount(base)
	for i, pad in base.plot.collectPads do
		local active = base.kind == "player" and i <= slots
		pad.Transparency = if active then 0.25 else 1
		local gui = pad:FindFirstChild("PadGui")
		if gui then
			local amount = base.pending[i] or 0
			gui.Enabled = active and amount > 0
			gui.Text.Text = "+" .. Format.short(amount)
		end
	end
end

function BaseService.collect(base, slot: number?)
	if base.kind ~= "player" then
		return
	end
	local total = 0
	for i, amount in base.pending do
		if slot == nil or i == slot then
			total += amount
			base.pending[i] = 0
		end
	end
	total = math.floor(total)
	if total > 0 then
		DataService.addCoins(base.player, total)
		if BaseService.onCollected then
			BaseService.onCollected(base.player, total)
		end
	end
	refreshPads(base)
end
BaseService.onCollected = nil :: ((Player, number) -> ())?

-- Lock ----------------------------------------------------------------------------
local function setDoor(base, locked: boolean)
	local door = base.plot.door
	door.CanCollide = locked
	door.Transparency = if locked then 0.35 else 1
end

function BaseService.lock(base, seconds: number)
	base.lockedUntil = now() + seconds
	base.lockCooldownUntil = base.lockedUntil + Economy.LOCK_COOLDOWN
	setDoor(base, true)
	-- Send intruders outside
	for _, p in Players:GetPlayers() do
		if base.kind ~= "player" or p ~= base.player then
			local root = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
			if root and WorldService.inZone(base.plot, root.Position) then
				-- A thief carrying a meme does not get pushed out with it: the meme goes back first.
				if not (BaseService.onExpel and BaseService.onExpel(p)) then
					p.Character:PivotTo(base.plot.outside)
				end
			end
		end
	end
end

local function tryLock(player: Player, base)
	if BaseService.byPlayer[player] ~= base then
		return
	end
	local t = now()
	if t < base.lockCooldownUntil then
		Net.get("Notice"):FireClient(player, "잠금 준비 중이에요 (" .. (base.lockCooldownUntil - t) .. "초)", "info")
		return
	end
	local d = DataService.get(player)
	BaseService.lock(base, Economy.lockSeconds(d and d.lockLevel or 1))
	Net.get("Notice"):FireClient(player, "기지를 잠갔어요!", "good")
	if BaseService.onLocked then
		BaseService.onLocked(player)
	end
	BaseService.pushState(player)
end
BaseService.onLocked = nil :: ((Player) -> ())?

local function tryExpand(player: Player, base)
	if BaseService.byPlayer[player] ~= base then
		return
	end
	local d = DataService.get(player)
	if not d then
		return
	end
	local slots = BaseService.slotCount(base)
	local cost = Economy.slotCost(slots)
	if not cost then
		Net.get("Notice"):FireClient(player, "기지가 최대 크기예요!", "info")
		return
	end
	if not DataService.spend(player, cost, false) then
		Net.get("Notice"):FireClient(player, "코인이 부족해요 (" .. Format.short(cost) .. " 필요)", "bad")
		return
	end
	d.slots += 1
	BaseService.placeMissing(base)
	Net.get("Notice"):FireClient(player, "칸이 늘었어요! (" .. BaseService.slotCount(base) .. "칸)", "good")
	BaseService.refreshBase(base)
	DataService.changed(player)
end

local function upgradeLock(player: Player)
	local d = DataService.get(player)
	if not d then
		return
	end
	local cost = Economy.lockUpgradeCost(d.lockLevel)
	if not cost then
		return
	end
	-- Spec 5-5: lock time can only be raised with coins earned in play, never with Robux.
	if not DataService.spend(player, cost, true) then
		local msg = if d.coins >= cost then "구매한 코인으로는 잠금을 늘릴 수 없어요. 직접 번 코인으로만 돼요!"
			else "코인이 부족해요"
		Net.get("Notice"):FireClient(player, msg, "bad")
		return
	end
	d.lockLevel += 1
	Net.get("Notice"):FireClient(player, "잠금 시간 " .. Economy.lockSeconds(d.lockLevel) .. "초로 늘었어요!", "good")
	DataService.changed(player)
end

function BaseService.refreshBase(base)
	local expand = base.plot.expandSign:FindFirstChild("ExpandPrompt") :: ProximityPrompt?
	if expand then
		local cost = Economy.slotCost(BaseService.slotCount(base))
		expand.ObjectText = if cost then Format.short(cost) .. " 코인" else "최대"
	end
	refreshPads(base)
end

-- Creating and removing bases --------------------------------------------------------
local function newBase(plot, kind: string, name: string)
	local base = {
		kind = kind,
		name = name,
		plot = plot,
		models = {},
		pending = {},
		stageCache = {},
		lockedUntil = 0,
		lockCooldownUntil = 0,
		protectedUntil = 0,
		memes = {}, -- npc only
		removed = false,
		createdAt = os.clock(),
	}
	BaseService.byPlot[plot.index] = base
	table.insert(BaseService.bases, base)
	plot.signText.Text = name
	for i, pad in plot.collectPads do
		if not pad:FindFirstChild("PadGui") then
			local gui = WorldService.billboard(pad, 2, 90, 30)
			gui.Name = "PadGui"
			gui.Enabled = false
		end
		pad:SetAttribute("Slot", i)
	end
	return base
end

function BaseService.freePlot()
	for i = 1, #WorldService.plots do
		if not BaseService.byPlot[i] then
			return WorldService.plots[i]
		end
	end
	return nil
end

function BaseService.createNpcBase(plot, name: string, entries: { any })
	local base = newBase(plot, "npc", name)
	base.memes = entries
	for _, e in entries do
		BaseService.place(base, e)
	end
	refreshPads(base)
	return base
end

function BaseService.removeBase(base)
	if base.removed then
		return
	end
	base.removed = true
	for uid in base.models do
		BaseService.removeModel(base, uid)
	end
	local plot = base.plot
	for _, child in plot.folder:GetChildren() do
		if child:IsA("Model") then
			child:Destroy()
		end
	end
	for _, pad in plot.collectPads do
		pad.Transparency = 1
		local gui = pad:FindFirstChild("PadGui")
		if gui then
			gui.Enabled = false
		end
	end
	for _, name in { "LockPrompt", "ExpandPrompt" } do
		local p = plot.lockButton:FindFirstChild(name) or plot.expandSign:FindFirstChild(name)
		if p then
			p:Destroy()
		end
	end
	setDoor(base, false)
	plot.signText.Text = "빈 기지"
	BaseService.byPlot[plot.index] = nil
	local i = table.find(BaseService.bases, base)
	if i then
		table.remove(BaseService.bases, i)
	end
	if base.player then
		BaseService.byPlayer[base.player] = nil
	end
end

local function setOwnerGroup(character: Model, index: number)
	local group = "Owner" .. index
	for _, d in character:GetDescendants() do
		if d:IsA("BasePart") then
			d.CollisionGroup = group
		end
	end
	character.DescendantAdded:Connect(function(d)
		if d:IsA("BasePart") then
			d.CollisionGroup = group
		end
	end)
end

local function onCharacter(player: Player, character: Model)
	local base = BaseService.byPlayer[player]
	if not base then
		return
	end
	setOwnerGroup(character, base.plot.index)
	task.defer(function()
		if character.Parent then
			character:PivotTo(base.plot.spawn)
		end
	end)
end

-- Called when a player's data is loaded. Frees an NPC plot if needed.
function BaseService.assign(player: Player, data, offlineSeconds: number)
	local plot = BaseService.freePlot()
	if not plot and BaseService.freeNpcPlot then
		plot = BaseService.freeNpcPlot()
	end
	if not plot then
		player:Kick("서버가 가득 찼어요. 다른 서버로 들어와 주세요.")
		return
	end
	local base = newBase(plot, "player", player.DisplayName .. "의 기지")
	base.player = player
	BaseService.byPlayer[player] = base
	-- Offline income, using stages as they are now (growth already capped by DataService).
	if offlineSeconds > 0 and #data.memes > 0 then
		local placed = {}
		for _, e in data.memes do
			table.insert(placed, { memeId = e.memeId, stage = BaseService.stageOf(base, e) })
		end
		local payout = Economy.offlinePayout(placed, offlineSeconds)
		if payout > 0 then
			data.coins += payout
			task.delay(3, function()
				if player.Parent then
					Net.get("Notice"):FireClient(player,
						"없는 동안 밈들이 자라고 " .. Format.short(payout) .. " 코인을 벌었어요!", "good")
				end
			end)
		end
	end
	-- Slots beyond the current count (e.g. VIP pass expired from data) are re-packed by place().
	for _, e in data.memes do
		BaseService.place(base, e)
	end
	local lp = prompt(plot.lockButton, "잠그기", "기지 잠금", 0.3, "owner", player.UserId)
	lp.Name = "LockPrompt"
	lp.Triggered:Connect(function(who)
		tryLock(who, base)
	end)
	local ep = prompt(plot.expandSign, "칸 늘리기", "", 0.3, "owner", player.UserId)
	ep.Name = "ExpandPrompt"
	ep.Triggered:Connect(function(who)
		tryExpand(who, base)
	end)
	BaseService.refreshBase(base)
	if player.Character then
		onCharacter(player, player.Character)
	end
	for _, fn in assignedFns do
		task.spawn(fn, player, base, data)
	end
	BaseService.pushState(player)
	return base
end

-- Heartbeat -------------------------------------------------------------------------
local function tick()
	local t = now()
	local debugSpeed = workspace:GetAttribute("GROW_SPEED")
	for _, base in table.clone(BaseService.bases) do
		if base.kind ~= "player" or base.removed then
			continue
		end
		local player = base.player
		local d = DataService.get(player)
		if not d then
			continue
		end
		local extra = MonetizationService.growthMult(player) - 1
		if type(debugSpeed) == "number" and debugSpeed > 1 then
			extra += debugSpeed - 1
		end
		local auto = MonetizationService.has(player, "AutoCollect")
		local autoTotal = 0
		for _, e in d.memes do
			if extra > 0 then
				e.bornAt -= extra
			end
			local stage = Growth.stageAt(t - e.bornAt)
			local model = base.models[e.uid]
			local old = base.stageCache[e.uid]
			if model and old and stage ~= old then
				base.stageCache[e.uid] = stage
				MemeModel.setStage(model, stage)
				refreshLabel(base, e, model)
				if stage > old then
					growEffect(model)
					Net.get("StageUp"):FireClient(player, Memes.ById[e.memeId].name, Stages.List[stage].name, stage)
					for _, fn in stageUpFns do
						task.spawn(fn, player, e, stage)
					end
				end
			end
			if model and e.slot > 0 then
				local ips = Economy.incomePerSecond(e.memeId, stage)
				if auto then
					autoTotal += ips
				else
					base.pending[e.slot] = (base.pending[e.slot] or 0) + ips
				end
			end
		end
		if autoTotal > 0 then
			d.coins += math.floor(autoTotal)
		end
		refreshPads(base)
		-- door state
		if base.lockedUntil > 0 and t >= base.lockedUntil then
			base.lockedUntil = 0
			setDoor(base, false)
		end
		BaseService.pushState(player)
	end
	-- NPC base doors
	for _, base in BaseService.bases do
		if base.kind == "npc" and base.lockedUntil > 0 and t >= base.lockedUntil then
			base.lockedUntil = 0
			setDoor(base, false)
		end
	end
end

local function padTouched(pad: BasePart, hit: BasePart)
	local character = hit.Parent
	local player = character and Players:GetPlayerFromCharacter(character)
	if not player then
		return
	end
	local base = BaseService.byPlayer[player]
	if not base or not table.find(base.plot.collectPads, pad) then
		return
	end
	local slot = pad:GetAttribute("Slot")
	if (base.pending[slot] or 0) >= 1 then
		BaseService.collect(base, slot)
	end
end

function BaseService.start()
	MonetizationService.incomeOf = BaseService.incomeOf
	for _, plot in WorldService.plots do
		for _, pad in plot.collectPads do
			pad.Touched:Connect(function(hit)
				padTouched(pad, hit)
			end)
		end
	end
	DataService.onLoaded(function(player, data, offlineSeconds)
		BaseService.assign(player, data, offlineSeconds)
	end)
	DataService.onChanged(function(player)
		local base = BaseService.byPlayer[player]
		if base then
			BaseService.refreshBase(base)
			BaseService.pushState(player)
		end
	end)
	MonetizationService.onPassChanged(function(player, passName)
		local base = BaseService.byPlayer[player]
		if base and passName == "VipBase" then
			BaseService.placeMissing(base)
			BaseService.refreshBase(base)
		end
		if base and passName == "AutoCollect" then
			BaseService.collect(base, nil)
		end
	end)
	DataService.beforeRelease(function(player)
		local base = BaseService.byPlayer[player]
		if base then
			-- Uncollected pad coins are not lost.
			local d = DataService.get(player)
			if d then
				for i, amount in base.pending do
					d.coins += math.floor(amount)
					base.pending[i] = 0
				end
			end
			BaseService.removeBase(base)
		end
	end)
	Players.PlayerAdded:Connect(function(player)
		player.CharacterAdded:Connect(function(c)
			onCharacter(player, c)
		end)
	end)
	for _, player in Players:GetPlayers() do
		player.CharacterAdded:Connect(function(c)
			onCharacter(player, c)
		end)
	end
	Net.get("UpgradeLock").OnServerEvent:Connect(upgradeLock)
	task.spawn(function()
		while true do
			task.wait(1)
			local ok, err = pcall(tick)
			if not ok then
				warn("BaseService tick:", err)
			end
		end
	end)
end

return BaseService
