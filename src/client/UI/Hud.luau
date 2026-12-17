-- HUD: coins + income at the top, status chips, notices, stage-up toast, bottom bar.
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Format = require(ReplicatedStorage.Shared.Logic.Format)
local Theme = require("./Theme")

local Hud = {}

local gui: ScreenGui
local coinText: TextLabel
local incomeText: TextLabel
local chips: Frame
local noticeHolder: Frame
local shownCoins = 0
local coinTween: Tween? = nil

local function fmtTime(s: number): string
	s = math.max(0, math.floor(s))
	if s >= 60 then
		return string.format("%d:%02d", s // 60, s % 60)
	end
	return s .. "초"
end

function Hud.build(onShop: () -> (), onIndex: () -> (), onBase: () -> ())
	local player = Players.LocalPlayer
	gui = Instance.new("ScreenGui")
	gui.Name = "Hud"
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets

	-- Coins
	local coinPanel = Theme.panel({ parent = gui, name = "Coins", size = UDim2.fromOffset(250, 74),
		position = UDim2.new(0.5, 0, 0, 6), anchor = Vector2.new(0.5, 0), color = Color3.fromRGB(255, 244, 200) })
	local coin = Theme.panel({ parent = coinPanel, name = "CoinIcon", size = UDim2.fromOffset(50, 50),
		position = UDim2.new(0, 10, 0.5, 0), anchor = Vector2.new(0, 0.5), color = Theme.Colors.Coin, radius = 25 })
	Theme.text({ parent = coin, text = "C", maxSize = 30 })
	coinText = Theme.text({ parent = coinPanel, text = "0", size = UDim2.new(1, -74, 0, 42),
		position = UDim2.fromOffset(68, 4), alignX = Enum.TextXAlignment.Left, maxSize = 38, strokeThickness = 3 })
	incomeText = Theme.text({ parent = coinPanel, text = "+0/초", size = UDim2.new(1, -74, 0, 24),
		position = UDim2.fromOffset(70, 46), alignX = Enum.TextXAlignment.Left, maxSize = 22,
		color = Color3.fromRGB(255, 236, 140) })

	-- Status chips (protection, lock, boost, luck)
	chips = Instance.new("Frame")
	chips.Name = "Chips"
	chips.BackgroundTransparency = 1
	chips.Size = UDim2.fromOffset(420, 34)
	chips.Position = UDim2.new(0.5, 0, 0, 86)
	chips.AnchorPoint = Vector2.new(0.5, 0)
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.Padding = UDim.new(0, 6)
	layout.Parent = chips
	chips.Parent = gui

	-- Notices
	noticeHolder = Instance.new("Frame")
	noticeHolder.Name = "Notices"
	noticeHolder.BackgroundTransparency = 1
	noticeHolder.Size = UDim2.new(0.9, 0, 0, 200)
	noticeHolder.Position = UDim2.new(0.5, 0, 0, 126)
	noticeHolder.AnchorPoint = Vector2.new(0.5, 0)
	local nl = Instance.new("UIListLayout")
	nl.HorizontalAlignment = Enum.HorizontalAlignment.Center
	nl.Padding = UDim.new(0, 6)
	nl.Parent = noticeHolder
	noticeHolder.Parent = gui

	-- Bottom bar (thumb reach)
	local bar = Instance.new("Frame")
	bar.Name = "BottomBar"
	bar.BackgroundTransparency = 1
	bar.Size = UDim2.fromOffset(3 * 120 + 2 * 12, 72)
	bar.Position = UDim2.new(0.5, 0, 1, -10)
	bar.AnchorPoint = Vector2.new(0.5, 1)
	local bl = Instance.new("UIListLayout")
	bl.FillDirection = Enum.FillDirection.Horizontal
	bl.Padding = UDim.new(0, 12)
	bl.HorizontalAlignment = Enum.HorizontalAlignment.Center
	bl.Parent = bar
	Theme.button({ parent = bar, text = "상점", color = Theme.Colors.Pink, size = UDim2.fromOffset(120, 68), onClick = onShop })
	Theme.button({ parent = bar, text = "도감", color = Theme.Colors.Blue, size = UDim2.fromOffset(120, 68), onClick = onIndex })
	Theme.button({ parent = bar, text = "기지", color = Theme.Colors.Mint, size = UDim2.fromOffset(120, 68), onClick = onBase })
	bar.Parent = gui

	gui.Parent = player:WaitForChild("PlayerGui")
	return gui
end

local function setCoins(target: number)
	if coinTween then
		coinTween:Cancel()
	end
	local v = Instance.new("NumberValue")
	v.Value = shownCoins
	v.Changed:Connect(function(x)
		shownCoins = x
		coinText.Text = Format.short(math.floor(x))
	end)
	local tw = TweenService:Create(v, TweenInfo.new(0.4, Enum.EasingStyle.Quad), { Value = target })
	coinTween = tw
	tw.Completed:Connect(function()
		v:Destroy()
		coinText.Text = Format.short(target)
	end)
	tw:Play()
end

local function chip(text: string, color: Color3)
	local c = Theme.panel({ parent = chips, size = UDim2.fromOffset(130, 32), color = color, radius = 14 })
	Theme.text({ parent = c, text = text, size = UDim2.new(1, -10, 1, -4), position = UDim2.fromOffset(5, 2), maxSize = 18 })
end

local lastCoins = -1
function Hud.update(state)
	if state.coins ~= lastCoins then
		if lastCoins >= 0 and state.coins > lastCoins then
			Theme.pop(coinText.Parent :: GuiObject, 1.08)
		end
		lastCoins = state.coins
		setCoins(state.coins)
	end
	incomeText.Text = "+" .. Format.short(state.income) .. "/초"
	for _, c in chips:GetChildren() do
		if c:IsA("Frame") then
			c:Destroy()
		end
	end
	if state.protectedFor > 0 then
		chip("보호 " .. fmtTime(state.protectedFor), Theme.Colors.Blue)
	end
	if state.lockedFor > 0 then
		chip("잠김 " .. fmtTime(state.lockedFor), Theme.Colors.Red)
	end
	if state.boostLeft > 0 then
		chip("성장x2 " .. fmtTime(state.boostLeft), Theme.Colors.Mint)
	end
	if state.luckLeft > 0 then
		chip("행운x2 " .. fmtTime(state.luckLeft), Theme.Colors.Purple)
	end
end

function Hud.notice(text: string, kind: string?)
	local color = Theme.NoticeColors[kind or "info"] or Theme.NoticeColors.info
	local n = Theme.panel({ parent = noticeHolder, size = UDim2.new(1, 0, 0, 44), color = color, radius = 14 })
	n.BackgroundTransparency = 0.05
	local t = Theme.text({ parent = n, text = text, size = UDim2.new(1, -16, 1, -8), position = UDim2.fromOffset(8, 4), maxSize = 24 })
	local _ = t
	Theme.pop(n, 1.06)
	-- keep at most 3
	local list = {}
	for _, c in noticeHolder:GetChildren() do
		if c:IsA("Frame") then
			table.insert(list, c)
		end
	end
	if #list > 3 then
		list[1]:Destroy()
	end
	task.delay(if kind == "server" then 6 else 3.5, function()
		if n.Parent then
			local tw = TweenService:Create(n, TweenInfo.new(0.3), { BackgroundTransparency = 1 })
			tw:Play()
			tw.Completed:Wait()
			n:Destroy()
		end
	end)
end

function Hud.stageUp(memeName: string, stageName: string, stage: number)
	local t = Theme.text({ parent = gui, text = "쑥! " .. memeName .. " → " .. stageName .. "!",
		size = UDim2.new(0.8, 0, 0, 70), position = UDim2.fromScale(0.5, 0.38), anchor = Vector2.new(0.5, 0.5),
		maxSize = 54, color = if stage >= 5 then Theme.Colors.Coin else Theme.Colors.White, strokeThickness = 4 })
	Theme.pop(t, 1.4)
	task.delay(2, function()
		local tw = TweenService:Create(t, TweenInfo.new(0.4), { TextTransparency = 1, Position = UDim2.fromScale(0.5, 0.3) })
		tw:Play()
		tw.Completed:Wait()
		t:Destroy()
	end)
end

function Hud.gui(): ScreenGui
	return gui
end

return Hud
