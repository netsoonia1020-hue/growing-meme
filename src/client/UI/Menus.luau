-- Shop (passes/products, remote shop), Index (도감, with spawn odds) and Base menus.
local Players = game:GetService("Players")
local MarketplaceService = game:GetService("MarketplaceService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Products = require(ReplicatedStorage.Shared.Config.Products)
local Memes = require(ReplicatedStorage.Shared.Config.Memes)
local Rarity = require(ReplicatedStorage.Shared.Config.Rarity)
local Stages = require(ReplicatedStorage.Shared.Config.Stages)
local Format = require(ReplicatedStorage.Shared.Logic.Format)
local Net = require(ReplicatedStorage.Shared.Net)
local Theme = require("./Theme")
local Hud = require("./Hud")

local Menus = {}

local state: any = nil
local current: Frame? = nil
local currentName: string? = nil

function Menus.setState(s)
	state = s
end

function Menus.close()
	if current then
		current:Destroy()
		current = nil
		currentName = nil
	end
end

local function open(title: string, name: string): ScrollingFrame
	Menus.close()
	local gui = Hud.gui()
	local panel = Theme.panel({ parent = gui, name = "Menu", size = UDim2.new(0.92, 0, 0.7, 0),
		position = UDim2.fromScale(0.5, 0.47), anchor = Vector2.new(0.5, 0.5) })
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(560, 640)
	limit.Parent = panel
	Theme.text({ parent = panel, text = title, size = UDim2.new(1, -90, 0, 50), position = UDim2.fromOffset(16, 8),
		alignX = Enum.TextXAlignment.Left, maxSize = 36, color = Theme.Colors.Pink, strokeThickness = 3 })
	Theme.button({ parent = panel, text = "X", color = Theme.Colors.Red, size = UDim2.fromOffset(64, 64),
		position = UDim2.new(1, -8, 0, 4), anchor = Vector2.new(1, 0), onClick = Menus.close })
	local scroll = Instance.new("ScrollingFrame")
	scroll.Name = "Content"
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.Size = UDim2.new(1, -24, 1, -84)
	scroll.Position = UDim2.fromOffset(12, 76)
	scroll.ScrollBarThickness = 8
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.CanvasSize = UDim2.new()
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 10)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = scroll
	scroll.Parent = panel
	Theme.pop(panel, 1.05)
	current = panel
	currentName = name
	return scroll
end

local function card(parent: Instance, color: Color3, height: number, order: number): Frame
	local c = Theme.panel({ parent = parent, size = UDim2.new(1, -8, 0, height), color = color, radius = 14 })
	c.LayoutOrder = order
	return c
end

local function header(parent: Instance, text: string, order: number)
	local t = Theme.text({ parent = parent, text = text, size = UDim2.new(1, 0, 0, 36), alignX = Enum.TextXAlignment.Left,
		maxSize = 28, color = Theme.Colors.Ink, outline = false })
	t.LayoutOrder = order
end

-- Shop -------------------------------------------------------------------------------
local function buyPass(name: string)
	local pass = Products.Passes[name]
	if pass.id == 0 then
		Hud.notice("곧 열려요!", "info")
		return
	end
	MarketplaceService:PromptGamePassPurchase(Players.LocalPlayer, pass.id)
end

local function buyItem(name: string)
	local item = Products.Items[name]
	if item.id == 0 then
		Hud.notice("곧 열려요!", "info")
		return
	end
	MarketplaceService:PromptProductPurchase(Players.LocalPlayer, item.id)
end

local function itemRow(parent: Instance, info, owned: boolean, color: Color3, order: number, onBuy: () -> ())
	local c = card(parent, color, 96, order)
	Theme.text({ parent = c, text = info.name, size = UDim2.new(1, -150, 0, 36), position = UDim2.fromOffset(12, 6),
		alignX = Enum.TextXAlignment.Left, maxSize = 28 })
	Theme.text({ parent = c, text = info.desc, size = UDim2.new(1, -150, 0, 44), position = UDim2.fromOffset(12, 44),
		alignX = Enum.TextXAlignment.Left, maxSize = 18, outline = false, color = Theme.Colors.Ink })
	if owned then
		Theme.text({ parent = c, text = "보유 중", size = UDim2.fromOffset(120, 64), position = UDim2.new(1, -10, 0.5, 0),
			anchor = Vector2.new(1, 0.5), maxSize = 24, color = Theme.Colors.Mint })
	else
		Theme.button({ parent = c, text = "R$ " .. info.price, color = Theme.Colors.Mint, size = UDim2.fromOffset(120, 64),
			position = UDim2.new(1, -10, 0.5, 0), anchor = Vector2.new(1, 0.5), onClick = onBuy })
	end
end

local function remoteShop(parent: Instance, order: number)
	header(parent, "원격 상점 (행진로 밈)", order)
	local world = workspace:FindFirstChild("World")
	local list = {}
	if world then
		for _, m in world:GetChildren() do
			local key = m:GetAttribute("ParadeKey")
			if m:IsA("Model") and key and m:GetAttribute("ReservedFor") == 0 then
				table.insert(list, m)
			end
		end
	end
	table.sort(list, function(a, b)
		return a:GetPivot().Position.X > b:GetPivot().Position.X
	end)
	for i, m in list do
		local def = Memes.ById[m:GetAttribute("MemeId")]
		if def then
			local c = card(parent, Theme.rarityColor(def.rarity):Lerp(Color3.new(1, 1, 1), 0.5), 76, order + i)
			Theme.text({ parent = c, text = def.name .. " · " .. Rarity.Info[def.rarity].name, size = UDim2.new(1, -150, 1, -16),
				position = UDim2.fromOffset(12, 8), alignX = Enum.TextXAlignment.Left, maxSize = 24 })
			local key = m:GetAttribute("ParadeKey")
			Theme.button({ parent = c, text = Format.short(def.price), size = UDim2.fromOffset(120, 64),
				position = UDim2.new(1, -6, 0.5, 0), anchor = Vector2.new(1, 0.5), onClick = function()
					Net.get("BuyConveyor"):FireServer(key)
					Menus.close()
				end })
		end
	end
end

function Menus.shop()
	if currentName == "shop" then
		Menus.close()
		return
	end
	Net.get("Track"):FireServer("shop_open")
	Net.get("Track"):FireServer("pass_view")
	local s = open("상점", "shop")
	local passes = state and state.passes or {}
	local order = 0
	if passes.RemoteShop then
		remoteShop(s, order)
		order += 100
	end
	header(s, "게임패스 (편하게!)", order + 1)
	for i, name in Products.PassOrder do
		itemRow(s, Products.Passes[name], passes[name] == true, Color3.fromRGB(255, 236, 245), order + 1 + i, function()
			buyPass(name)
		end)
	end
	header(s, "아이템", order + 20)
	for i, name in Products.ItemOrder do
		itemRow(s, Products.Items[name], false, Color3.fromRGB(235, 245, 255), order + 20 + i, function()
			buyItem(name)
		end)
	end
end

-- Index ------------------------------------------------------------------------------
function Menus.index()
	if currentName == "index" then
		Menus.close()
		return
	end
	Net.get("Track"):FireServer("index_open")
	local s = open("밈 도감", "index")
	local index = state and state.index or {}
	local found = 0
	for _ in index do
		found += 1
	end
	header(s, found .. " / " .. #Memes.List .. " 발견", 0)
	-- Spawn odds are published (spec 5-2).
	local total = 0
	for _, r in Rarity.Order do
		total += Rarity.Info[r].weight
	end
	for i, r in Rarity.Order do
		local info = Rarity.Info[r]
		local pct = info.weight / total * 100
		local c = card(s, Theme.rarityColor(r), 44, i * 20)
		if info.rainbow then
			Theme.rainbow(c)
		end
		local title = state and state.titles and state.titles[r] and "  ★칭호" or ""
		Theme.text({ parent = c, text = string.format("%s  등장 %.1f%%%s", info.name, pct, title),
			size = UDim2.new(1, -16, 1, -8), position = UDim2.fromOffset(8, 4), alignX = Enum.TextXAlignment.Left, maxSize = 22 })
		local n = 0
		for _, def in Memes.List do
			if def.rarity == r then
				n += 1
				local best = index[def.id]
				local row = card(s, if best then Color3.fromRGB(255, 252, 235) else Color3.fromRGB(225, 225, 232), 56, i * 20 + n)
				local label = if best
					then def.name .. "  최고 " .. Stages.List[best].name .. "  (+" .. Format.short(def.baseIncome) .. "/초~)"
					else "???"
				Theme.text({ parent = row, text = label, size = UDim2.new(1, -16, 1, -10), position = UDim2.fromOffset(10, 5),
					alignX = Enum.TextXAlignment.Left, maxSize = 22, outline = false, color = Theme.Colors.Ink })
			end
		end
	end
end

-- Base -------------------------------------------------------------------------------
function Menus.base()
	if currentName == "base" then
		Menus.close()
		return
	end
	local s = open("내 기지", "base")
	if not state then
		return
	end
	local function line(text: string, order: number)
		local c = card(s, Color3.fromRGB(240, 255, 245), 56, order)
		Theme.text({ parent = c, text = text, size = UDim2.new(1, -16, 1, -10), position = UDim2.fromOffset(10, 5),
			alignX = Enum.TextXAlignment.Left, maxSize = 24, outline = false, color = Theme.Colors.Ink })
	end
	line("칸: " .. state.memeCount .. " / " .. state.slots .. "  (최대 " .. state.maxSlots .. ")", 1)
	if state.expandCost then
		line("칸 늘리기: " .. Format.short(state.expandCost) .. " 코인 (기지 입구 노란 간판)", 2)
	end
	line("잠금 시간: " .. state.lockSeconds .. "초 (입구 빨간 버튼)", 3)
	if state.lockUpgradeCost then
		local c = card(s, Color3.fromRGB(255, 240, 240), 84, 4)
		Theme.text({ parent = c, text = "잠금 +10초", size = UDim2.new(1, -150, 1, -16), position = UDim2.fromOffset(10, 8),
			alignX = Enum.TextXAlignment.Left, maxSize = 26 })
		Theme.button({ parent = c, text = Format.short(state.lockUpgradeCost), size = UDim2.fromOffset(120, 64),
			position = UDim2.new(1, -10, 0.5, 0), anchor = Vector2.new(1, 0.5), onClick = function()
				Net.get("UpgradeLock"):FireServer()
				task.delay(0.4, function()
					currentName = nil
					Menus.base()
				end)
			end })
	end
	if state.streak and state.streak > 0 then
		line("연속 접속: " .. state.streak .. "일째 (7일째엔 희귀 이상 밈!)", 5)
	end
	line("밈을 크게 키우면 수익이 2배씩! 도둑은 터치로 막아요", 6)
end

function Menus.isOpen(name: string): boolean
	return currentName == name
end

return Menus
