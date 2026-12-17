-- Game passes (convenience only) and developer products.
local Players = game:GetService("Players")
local MarketplaceService = game:GetService("MarketplaceService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Products = require(ReplicatedStorage.Shared.Config.Products)
local Net = require(ReplicatedStorage.Shared.Net)
local DataService = require("./DataService")
local Telemetry = require("./Telemetry")

local MonetizationService = {}

local owned: { [Player]: { [string]: boolean } } = {}
local serverLuckUntil = 0
local passChangedFns = {}
-- Set by BaseService (avoids a require cycle): player -> income per second
MonetizationService.incomeOf = function(_player: Player): number
	return 0
end

function MonetizationService.onPassChanged(fn: (Player, string) -> ())
	table.insert(passChangedFns, fn)
end

function MonetizationService.has(player: Player, passName: string): boolean
	local o = owned[player]
	return o ~= nil and o[passName] == true
end

function MonetizationService.serverLuck(): number
	return if os.time() < serverLuckUntil then 2 else 1
end

function MonetizationService.serverLuckLeft(): number
	return math.max(0, serverLuckUntil - os.time())
end

function MonetizationService.growthMult(player: Player): number
	local d = DataService.get(player)
	return if d and os.time() < d.boostUntil then 2 else 1
end

function MonetizationService.passStates(player: Player): { [string]: boolean }
	local out = {}
	for name in Products.Passes do
		out[name] = MonetizationService.has(player, name)
	end
	return out
end

local function grantPass(player: Player, passName: string)
	owned[player] = owned[player] or {}
	if owned[player][passName] then
		return
	end
	owned[player][passName] = true
	for _, fn in passChangedFns do
		task.spawn(fn, player, passName)
	end
	DataService.changed(player)
end

local function loadPasses(player: Player)
	owned[player] = owned[player] or {}
	for name, pass in Products.Passes do
		if pass.id ~= 0 then
			local ok, has = pcall(MarketplaceService.UserOwnsGamePassAsync, MarketplaceService, player.UserId, pass.id)
			if ok and has then
				grantPass(player, name)
			end
		end
	end
end

local function passNameById(id: number): string?
	for name, pass in Products.Passes do
		if pass.id ~= 0 and pass.id == id then
			return name
		end
	end
	return nil
end

local function itemNameById(id: number): string?
	for name, item in Products.Items do
		if item.id ~= 0 and item.id == id then
			return name
		end
	end
	return nil
end

local function grantItem(player: Player, name: string): boolean
	local d = DataService.get(player)
	if not d then
		return false
	end
	local notice = Net.get("Notice")
	if name == "ServerLuck15" then
		serverLuckUntil = math.max(serverLuckUntil, os.time()) + 15 * 60
		notice:FireAllClients(player.DisplayName .. " 님이 서버 행운을 켰어요! 15분 동안 희귀 밈이 2배!", "server")
	elseif name == "GrowthBoost30" then
		d.boostUntil = math.max(d.boostUntil, os.time()) + 30 * 60
		notice:FireClient(player, "성장 부스트 30분 시작!", "good")
	else
		local pack = Products.CoinPacks[name]
		if not pack then
			return false
		end
		local amount = math.floor(math.max(pack.base, MonetizationService.incomeOf(player) * pack.seconds))
		DataService.addPaidCoins(player, amount)
		notice:FireClient(player, "코인 +" .. amount, "good")
	end
	DataService.changed(player)
	return true
end

local function processReceipt(info)
	local player = Players:GetPlayerByUserId(info.PlayerId)
	if not player or not DataService.get(player) then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local purchaseId = tostring(info.PurchaseId)
	if DataService.hasReceipt(player, purchaseId) then
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end
	local name = itemNameById(info.ProductId)
	if not name then
		warn("Unknown product", info.ProductId)
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	if not grantItem(player, name) then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	-- Grant and receipt are saved together; only report success once the write is done.
	-- If the save fails, Roblox retries later and the stored receipt prevents a second grant.
	DataService.markReceipt(player, purchaseId)
	Telemetry.event(player, "product_buy_" .. name)
	if not DataService.saveAndWait(player, 15) then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	return Enum.ProductPurchaseDecision.PurchaseGranted
end

function MonetizationService.start()
	MarketplaceService.ProcessReceipt = processReceipt
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, purchased)
		if purchased then
			local name = passNameById(passId)
			if name then
				grantPass(player, name)
				Telemetry.event(player, "pass_buy_" .. name)
				Net.get("Notice"):FireClient(player, Products.Passes[name].name .. " 고마워요!", "good")
			end
		end
	end)
	-- Passes load before the base is built, so VIP slots exist when memes are placed.
	DataService.beforeLoaded(function(player)
		loadPasses(player)
	end)
	Players.PlayerRemoving:Connect(function(player)
		owned[player] = nil
	end)
	-- Whitelisted UI analytics
	local allowed = { pass_view = true, shop_open = true, index_open = true }
	Net.get("Track").OnServerEvent:Connect(function(player, name)
		if type(name) == "string" and allowed[name] then
			Telemetry.once(player, name)
		end
	end)
end

-- For Studio testing: grants a pass without a purchase. Only works in Studio.
function MonetizationService.debugGrant(player: Player, passName: string)
	if game:GetService("RunService"):IsStudio() and Products.Passes[passName] then
		grantPass(player, passName)
	end
end

return MonetizationService
