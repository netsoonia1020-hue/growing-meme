-- The meme parade: memes walk down the central road; the first player to press Buy gets them.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Memes = require(ReplicatedStorage.Shared.Config.Memes)
local Rarity = require(ReplicatedStorage.Shared.Config.Rarity)
local Spawner = require(ReplicatedStorage.Shared.Logic.Spawner)
local Claim = require(ReplicatedStorage.Shared.Logic.Claim)
local Format = require(ReplicatedStorage.Shared.Logic.Format)
local MemeModel = require(ReplicatedStorage.Shared.Build.MemeModel)
local Net = require(ReplicatedStorage.Shared.Net)

local DataService = require("./DataService")
local WorldService = require("./WorldService")
local BaseService = require("./BaseService")
local MonetizationService = require("./MonetizationService")
local Telemetry = require("./Telemetry")

local ConveyorService = {}

ConveyorService.SPAWN_EVERY = 3
ConveyorService.SPEED = 6 -- studs per second

local rng = Random.new()
local claim = Claim.new()
local nextKey = 0
local walkers = {} -- key -> {key, memeId, model, x, reservedFor}
local boughtFns = {}
-- Set by StealService so a carrier cannot buy (keeps a free slot for delivery).
ConveyorService.isCarrying = function(_player: Player): boolean
	return false
end

function ConveyorService.onBought(fn: (Player, any) -> ())
	table.insert(boughtFns, fn)
end

local function notice(player: Player, text: string, kind: string)
	Net.get("Notice"):FireClient(player, text, kind)
end

local function priceOf(w): number
	if w.reservedFor ~= 0 then
		return 0
	end
	return Memes.ById[w.memeId].price
end

local function despawn(w)
	walkers[w.key] = nil
	if w.model then
		w.model:Destroy()
	end
end

-- Returns true when bought. Validation order: claim first so two buyers never both pass.
function ConveyorService.tryBuy(player: Player, key: number): boolean
	local w = walkers[key]
	if not w then
		return false
	end
	if w.reservedFor ~= 0 and w.reservedFor ~= player.UserId then
		notice(player, "이 밈은 다른 친구의 첫 선물이에요!", "info")
		return false
	end
	if not claim.try(key, player.UserId) then
		notice(player, "다른 사람이 먼저 샀어요!", "bad")
		return false
	end
	local d = DataService.get(player)
	local base = BaseService.byPlayer[player]
	local price = priceOf(w)
	local reason = nil
	if not d or not base then
		reason = "잠시 후 다시 시도해 주세요"
	elseif ConveyorService.isCarrying(player) then
		reason = "밈을 들고 있을 땐 살 수 없어요"
	elseif BaseService.freeSlots(base) <= 0 then
		reason = "기지가 가득 찼어요! 팔거나 칸을 늘려요"
	elseif not DataService.spend(player, price, false) then
		reason = "코인이 부족해요 (" .. Format.short(price) .. " 필요)"
	end
	if reason then
		claim.release(key)
		notice(player, reason, "bad")
		return false
	end
	despawn(w)
	local entry = DataService.addMeme(player, w.memeId, os.time())
	if entry then
		BaseService.place(base, entry)
	end
	notice(player, Memes.ById[w.memeId].name .. " 구매! 기지로 갔어요", "good")
	Telemetry.once(player, "first_buy")
	for _, fn in boughtFns do
		task.spawn(fn, player, entry)
	end
	return true
end

local function spawnWalker(memeId: string, startX: number, reservedFor: number)
	nextKey += 1
	local key = nextKey
	local model = MemeModel.build(memeId, 1)
	model.Name = "Parade_" .. key
	model:SetAttribute("ParadeKey", key)
	model:SetAttribute("ReservedFor", reservedFor)
	local bb, size = model:GetBoundingBox()
	local lift = model:GetPivot().Position.Y - (bb.Position.Y - size.Y / 2)
	local w = { key = key, memeId = memeId, model = model, x = startX, reservedFor = reservedFor, t = rng:NextNumber() * 10, lift = lift }
	local price = priceOf(w)
	MemeModel.setExtra(model, if price == 0 then "무료 선물!" else Format.short(price) .. " 코인")
	local p = Instance.new("ProximityPrompt")
	p.Name = "BuyPrompt"
	p.ActionText = "사기"
	p.ObjectText = Memes.ById[memeId].name .. " · " .. (if price == 0 then "무료" else Format.short(price))
	p.HoldDuration = 0
	p.RequiresLineOfSight = false
	p.MaxActivationDistance = 12
	p:SetAttribute("ReservedFor", reservedFor)
	p.Parent = model.PrimaryPart
	p.Triggered:Connect(function(player)
		ConveyorService.tryBuy(player, key)
	end)
	model.Parent = workspace:FindFirstChild("World") or workspace
	walkers[key] = w
	return w
end

local function spawnRandom()
	local def = Memes.ById[Spawner.pickMeme(rng, MonetizationService.serverLuck())]
	spawnWalker(def.id, WorldService.conveyorPath[1].X, 0)
	if def.rarity == "Mythic" or def.rarity == "Legendary" then
		Net.get("Notice"):FireAllClients(
			Rarity.Info[def.rarity].name .. " 밈 " .. def.name .. " 등장! 행진로로 달려가요!", "server")
	end
end

-- First-ever join: a free common meme appears on the parade right in front of the player's base.
function ConveyorService.spawnGift(player: Player)
	local base = BaseService.byPlayer[player]
	if not base then
		return
	end
	local x = base.plot.origin.Position.X - 12
	local w = spawnWalker("toast_shark", x, player.UserId)
	return w.model
end

function ConveyorService.giftFor(player: Player): Model?
	for _, w in walkers do
		if w.reservedFor == player.UserId then
			return w.model
		end
	end
	return nil
end

-- Remote shop pass: buy a parade meme from anywhere.
local function onRemoteBuy(player: Player, key)
	if type(key) ~= "number" or not MonetizationService.has(player, "RemoteShop") then
		return
	end
	ConveyorService.tryBuy(player, key)
end

function ConveyorService.list(): { any }
	local out = {}
	for _, w in walkers do
		if w.reservedFor == 0 then
			table.insert(out, { key = w.key, memeId = w.memeId, x = w.x })
		end
	end
	table.sort(out, function(a, b)
		return a.x > b.x
	end)
	return out
end

local function step(dt: number)
	local endX = WorldService.conveyorPath[2].X
	local startX = WorldService.conveyorPath[1].X
	for _, w in walkers do
		w.x += ConveyorService.SPEED * dt
		w.t += dt
		if w.x > endX then
			if w.reservedFor ~= 0 then
				local owner = Players:GetPlayerByUserId(w.reservedFor)
				if owner then
					w.x = startX -- keep the gift walking until it is taken
				else
					despawn(w)
					continue
				end
			else
				despawn(w)
				continue
			end
		end
		local bob = math.abs(math.sin(w.t * 6)) * 0.6
		local wobble = math.sin(w.t * 6) * 0.12
		-- Face the walking direction (+X): the model's front is -Z, so turn it.
		w.model:PivotTo(CFrame.new(w.x, bob + 0.4 + w.lift, 0) * CFrame.Angles(0, math.rad(-90), wobble))
	end
end

function ConveyorService.start()
	Net.get("BuyConveyor").OnServerEvent:Connect(onRemoteBuy)
	RunService.Heartbeat:Connect(step)
	task.spawn(function()
		while true do
			spawnRandom()
			task.wait(ConveyorService.SPAWN_EVERY)
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		for _, w in walkers do
			if w.reservedFor == player.UserId then
				despawn(w)
			end
		end
	end)
end

return ConveyorService
