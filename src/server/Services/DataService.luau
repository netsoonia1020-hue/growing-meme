-- Player save data (ProfileStore, session locked).
local Players = game:GetService("Players")
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ProfileStore = require("../Vendor/ProfileStore")
local Economy = require(ReplicatedStorage.Shared.Logic.Economy)

local DataService = {}

DataService.TEMPLATE = {
	coins = 0,
	paidCoins = 0, -- part of coins that came from Robux coin packs (cannot buy lock upgrades)
	slots = Economy.START_SLOTS,
	memes = {}, -- { {uid, memeId, bornAt, slot} }
	firstJoinDone = false,
	lastSeen = 0,
	index = {}, -- memeId -> highest stage ever owned
	titles = {}, -- rarity -> true
	dailyStreak = 0,
	lastDaily = 0,
	lockLevel = 1,
	tutorial = 0, -- 0 = not started, 1..5 current step, 6 = done
	boostUntil = 0,
	receipts = {}, -- recent PurchaseIds (array, newest last)
}

local store = ProfileStore.New("GrowingMeme_v1", DataService.TEMPLATE)
local profiles: { [Player]: any } = {}

local loadedFns = {}
local changedFns = {}
local memeAddedFns = {}
local beforeReleaseFns = {}
local beforeLoadedFns = {}
local shutdownFns = {}
local released: { [Player]: boolean } = {}
local shutdownDone = false

-- Listener registration ----------------------------------------------------
function DataService.onLoaded(fn: (Player, any, number) -> ())
	table.insert(loadedFns, fn)
end
function DataService.onChanged(fn: (Player) -> ())
	table.insert(changedFns, fn)
end
function DataService.onMemeAdded(fn: (Player, any) -> ())
	table.insert(memeAddedFns, fn)
end
-- Runs once per player, synchronously, while their data is still loaded: on leaving, when the
-- session is taken by another server, or at shutdown. Handlers must not yield.
function DataService.beforeRelease(fn: (Player) -> ())
	table.insert(beforeReleaseFns, fn)
end
-- Runs (and may yield) after data loads but before onLoaded listeners, e.g. game pass checks.
function DataService.beforeLoaded(fn: (Player, any) -> ())
	table.insert(beforeLoadedFns, fn)
end
-- Runs once when the server starts shutting down, while every profile is still loaded. Must not yield.
function DataService.onShutdown(fn: () -> ())
	table.insert(shutdownFns, fn)
end

local function fire(list, ...)
	for _, fn in list do
		task.spawn(fn, ...)
	end
end

-- Access ---------------------------------------------------------------------
function DataService.get(player: Player): any?
	local p = profiles[player]
	return p and p.Data
end

function DataService.changed(player: Player)
	fire(changedFns, player)
end

function DataService.addCoins(player: Player, n: number)
	local d = DataService.get(player)
	if not d then
		return
	end
	d.coins = math.max(0, math.floor(d.coins + n))
	DataService.changed(player)
end

function DataService.addPaidCoins(player: Player, n: number)
	local d = DataService.get(player)
	if not d then
		return
	end
	d.coins = math.max(0, math.floor(d.coins + n))
	d.paidCoins = math.floor(d.paidCoins + n)
	DataService.changed(player)
end

-- Spends coins; earnedOnly purchases cannot use coins bought with Robux. Returns false if not enough.
function DataService.spend(player: Player, cost: number, earnedOnly: boolean?): boolean
	local d = DataService.get(player)
	if not d then
		return false
	end
	local ok, coins, paid = Economy.spend(d.coins, d.paidCoins, cost, earnedOnly == true)
	if ok then
		d.coins = coins
		d.paidCoins = paid
		DataService.changed(player)
	end
	return ok
end

-- Saves now and waits for the write (used before granting a purchase). Returns true when saved.
function DataService.saveAndWait(player: Player, timeout: number): boolean
	local profile = profiles[player]
	if not profile or not profile:IsActive() then
		return false
	end
	local saved = false
	local conn = profile.OnAfterSave:Connect(function()
		saved = true
	end)
	profile:Save()
	local t0 = os.clock()
	while not saved and os.clock() - t0 < timeout and profile:IsActive() do
		task.wait(0.1)
	end
	conn:Disconnect()
	return saved
end

local function runShutdown()
	if shutdownDone then
		return
	end
	shutdownDone = true
	for _, fn in shutdownFns do
		local ok, err = pcall(fn)
		if not ok then
			warn("onShutdown failed:", err)
		end
	end
end

local function runRelease(player: Player)
	if released[player] then
		return
	end
	released[player] = true
	for _, fn in beforeReleaseFns do
		local ok, err = pcall(fn, player)
		if not ok then
			warn("beforeRelease failed:", err)
		end
	end
	local profile = profiles[player]
	if profile then
		profile.Data.lastSeen = os.time()
	end
end

function DataService.findMeme(player: Player, uid: string): (any?, number?)
	local d = DataService.get(player)
	if not d then
		return nil, nil
	end
	for i, m in d.memes do
		if m.uid == uid then
			return m, i
		end
	end
	return nil, nil
end

-- Adds a meme entry and returns it. bornAt keeps the age (so a stolen meme keeps its stage).
function DataService.addMeme(player: Player, memeId: string, bornAt: number): any?
	local d = DataService.get(player)
	if not d then
		return nil
	end
	local entry = { uid = HttpService:GenerateGUID(false), memeId = memeId, bornAt = bornAt, slot = 0 }
	table.insert(d.memes, entry)
	fire(memeAddedFns, player, entry)
	DataService.changed(player)
	return entry
end

function DataService.removeMeme(player: Player, uid: string): any?
	local d = DataService.get(player)
	if not d then
		return nil
	end
	for i, m in d.memes do
		if m.uid == uid then
			table.remove(d.memes, i)
			DataService.changed(player)
			return m
		end
	end
	return nil
end

-- Remembers a purchase id. Returns false if it was already granted.
function DataService.markReceipt(player: Player, purchaseId: string): boolean
	local d = DataService.get(player)
	if not d then
		return false
	end
	for _, id in d.receipts do
		if id == purchaseId then
			return false
		end
	end
	table.insert(d.receipts, purchaseId)
	while #d.receipts > 50 do
		table.remove(d.receipts, 1)
	end
	return true
end

function DataService.hasReceipt(player: Player, purchaseId: string): boolean
	local d = DataService.get(player)
	if not d then
		return false
	end
	return table.find(d.receipts, purchaseId) ~= nil
end

-- Lifecycle ------------------------------------------------------------------
local function applyOffline(data): number
	local now = os.time()
	if data.lastSeen <= 0 then
		data.lastSeen = now
		return 0
	end
	-- Offline time beyond the cap does not count toward growth.
	local beyond = math.max(0, (now - data.lastSeen) - Economy.OFFLINE_CAP)
	if beyond > 0 then
		for _, m in data.memes do
			m.bornAt += beyond
		end
	end
	local elapsed = math.clamp(now - data.lastSeen, 0, Economy.OFFLINE_CAP)
	data.lastSeen = now
	return elapsed
end

local function onPlayerAdded(player: Player)
	local profile = store:StartSessionAsync(tostring(player.UserId), {
		Cancel = function()
			return player.Parent ~= Players
		end,
	})
	if profile == nil then
		player:Kick("데이터를 불러오지 못했어요. 다시 들어와 주세요.")
		return
	end
	profile:AddUserId(player.UserId)
	profile:Reconcile()
	-- Fires before the final write while profile.Data still saves: settle carries and pad coins here.
	profile.OnLastSave:Connect(function(reason)
		if reason == "Shutdown" then
			runShutdown()
		end
		runRelease(player)
	end)
	profile.OnSessionEnd:Connect(function()
		profiles[player] = nil
		player:Kick("다른 서버에서 접속해서 이 서버를 나갔어요.")
	end)
	if player.Parent ~= Players then
		profile:EndSession()
		return
	end
	profiles[player] = profile
	released[player] = nil
	local offlineSeconds = applyOffline(profile.Data)
	for _, fn in beforeLoadedFns do
		local ok, err = pcall(fn, player, profile.Data)
		if not ok then
			warn("beforeLoaded failed:", err)
		end
	end
	if not profiles[player] or player.Parent ~= Players then
		return
	end
	fire(loadedFns, player, profile.Data, offlineSeconds)
end

local function onPlayerRemoving(player: Player)
	runRelease(player)
	local profile = profiles[player]
	if profile then
		profiles[player] = nil
		profile:EndSession()
	end
	task.delay(5, function()
		released[player] = nil
	end)
end

function DataService.start()
	for _, p in Players:GetPlayers() do
		task.spawn(onPlayerAdded, p)
	end
	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(onPlayerRemoving)
	-- Keep lastSeen fresh so a server crash does not give extra offline time.
	task.spawn(function()
		while true do
			task.wait(30)
			for _, profile in profiles do
				profile.Data.lastSeen = os.time()
			end
		end
	end)
	-- ProfileStore's own BindToClose saves every profile (OnLastSave above settles them first).
	-- This one covers Studio mock mode, where ProfileStore does not save on close.
	game:BindToClose(function()
		runShutdown()
		for _, p in Players:GetPlayers() do
			runRelease(p)
		end
	end)
end

return DataService
