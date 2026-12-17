-- First-join tutorial, 7-day login reward, meme index (도감) and leaderboard.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Memes = require(ReplicatedStorage.Shared.Config.Memes)
local Rarity = require(ReplicatedStorage.Shared.Config.Rarity)
local Stages = require(ReplicatedStorage.Shared.Config.Stages)
local Daily = require(ReplicatedStorage.Shared.Logic.Daily)
local Spawner = require(ReplicatedStorage.Shared.Logic.Spawner)
local Format = require(ReplicatedStorage.Shared.Logic.Format)
local Net = require(ReplicatedStorage.Shared.Net)

local DataService = require("./DataService")
local BaseService = require("./BaseService")
local ConveyorService = require("./ConveyorService")
local MonetizationService = require("./MonetizationService")
local Telemetry = require("./Telemetry")

local RewardService = {}

local rng = Random.new()

local function notice(player: Player, text: string, kind: string)
	Net.get("Notice"):FireClient(player, text, kind)
end

-- Tutorial --------------------------------------------------------------------------
local STEP_TEXT = {
	"행진로에 나타난 무료 밈을 사요!",
	"산 밈이 내 기지 칸으로 갔어요!",
	"노란 수금판을 밟아 코인을 모아요!",
	"밈이 자라는 중! 3분 뒤에 커져요",
	"잠금 버튼으로 기지를 지켜요!",
}
local STEP_NAME = { "buy_first", "see_slot", "collect", "first_grow", "lock" }

local function firstMemeModel(player: Player): (Model?, any?)
	local base = BaseService.byPlayer[player]
	local d = DataService.get(player)
	if not base or not d or not d.memes[1] then
		return nil, nil
	end
	local e = d.memes[1]
	return base.models[e.uid], e
end

local function showStep(player: Player, step: number)
	local d = DataService.get(player)
	local base = BaseService.byPlayer[player]
	if not d or not base then
		return
	end
	d.tutorial = step
	if step > #STEP_TEXT then
		Net.get("Tutorial"):FireClient(player, 0)
		notice(player, "안내 끝! 이제 마음껏 키우고 훔쳐요!", "good")
		Telemetry.funnel(player, 6, "done")
		return
	end
	local target: Instance? = nil
	if step == 1 then
		target = ConveyorService.giftFor(player) or ConveyorService.spawnGift(player)
	elseif step == 2 or step == 4 then
		target = firstMemeModel(player)
	elseif step == 3 then
		local _, e = firstMemeModel(player)
		target = e and base.plot.collectPads[e.slot] or base.plot.collectPads[1]
	elseif step == 5 then
		target = base.plot.lockButton
	end
	if target and target:IsA("Model") then
		target = target.PrimaryPart
	end
	Net.get("Tutorial"):FireClient(player, step, STEP_TEXT[step], target)
	Telemetry.funnel(player, step, STEP_NAME[step])
end

local function advance(player: Player, fromStep: number)
	local d = DataService.get(player)
	if not d or d.tutorial ~= fromStep then
		return
	end
	local nextStep = fromStep + 1
	if nextStep == 3 and MonetizationService.has(player, "AutoCollect") then
		nextStep = 4
	end
	showStep(player, nextStep)
	if nextStep == 2 then
		task.delay(4, advance, player, 2)
	end
end

local function startTutorial(player: Player, data)
	if data.tutorial > #STEP_TEXT then
		return
	end
	local step = data.tutorial
	if step <= 1 then
		step = if #data.memes == 0 then 1 else 3
	elseif step == 2 then
		step = 3
	end
	if step == 4 and BaseService.biggestStage(player) >= 2 then
		step = 5
	end
	task.delay(2, function()
		if player.Parent then
			showStep(player, step)
		end
	end)
end

-- Daily -----------------------------------------------------------------------------
local function rareOrBetter(): any
	local def
	repeat
		def = Memes.ById[Spawner.pickMeme(rng, 1)]
	until def.rarity ~= "Common"
	return def
end

local function claimDaily(player: Player, data)
	local today = Daily.today(os.time())
	local ok, streak = Daily.next(data.dailyStreak, data.lastDaily, today)
	if not ok then
		return
	end
	data.dailyStreak = streak
	data.lastDaily = today
	local text
	if Daily.isMemeDay(streak) then
		local def = rareOrBetter()
		local base = BaseService.byPlayer[player]
		if base and BaseService.freeSlots(base) > 0 then
			local e = DataService.addMeme(player, def.id, os.time())
			if e then
				BaseService.place(base, e)
			end
			text = "7일 연속 접속! " .. Rarity.Info[def.rarity].name .. " 밈 " .. def.name .. " 선물!"
		else
			DataService.addCoins(player, def.price)
			text = "7일 연속 접속! 기지가 가득 차서 " .. Format.short(def.price) .. " 코인으로 줬어요"
		end
	else
		local coins = Daily.coins(streak, BaseService.incomeOf(player))
		DataService.addCoins(player, coins)
		text = streak .. "일째 접속 보상 +" .. Format.short(coins) .. " 코인"
	end
	task.delay(5, function()
		if player.Parent then
			notice(player, text, "good")
		end
	end)
end

-- Index -----------------------------------------------------------------------------
local function onMemeAdded(player: Player, entry)
	local d = DataService.get(player)
	if not d or d.index[entry.memeId] ~= nil then
		return
	end
	local def = Memes.ById[entry.memeId]
	d.index[entry.memeId] = 1
	local reward = math.floor(def.price * 0.25) + 10
	d.coins += reward
	notice(player, "새 밈 발견! 도감에 " .. def.name .. " 등록 +" .. Format.short(reward), "good")
	-- Rarity set complete -> title
	if not d.titles[def.rarity] then
		local all = true
		for _, m in Memes.List do
			if m.rarity == def.rarity and d.index[m.id] == nil then
				all = false
				break
			end
		end
		if all then
			d.titles[def.rarity] = true
			notice(player, Rarity.Info[def.rarity].name .. " 밈을 모두 모았어요! 칭호 획득!", "good")
		end
	end
	DataService.changed(player)
end

local function onStageUp(player: Player, entry, stage: number)
	local d = DataService.get(player)
	if not d then
		return
	end
	local best = d.index[entry.memeId] or 0
	if stage > best then
		d.index[entry.memeId] = stage
		if stage == Stages.Max then
			notice(player, "처음으로 초거대 " .. Memes.ById[entry.memeId].name .. "!", "good")
		end
	end
	if stage == 2 then
		Telemetry.once(player, "first_grow")
		if d.tutorial == 4 then
			notice(player, "더 크게 키우면 더 많이 벌어요. 하지만 도둑을 조심하세요!", "info")
			advance(player, 4)
		end
	end
end

-- Leaderboard -------------------------------------------------------------------------
local function setupLeaderstats(player: Player)
	local ls = Instance.new("Folder")
	ls.Name = "leaderstats"
	local income = Instance.new("IntValue")
	income.Name = "초당 수익"
	income.Parent = ls
	local biggest = Instance.new("IntValue")
	biggest.Name = "최대 단계"
	biggest.Parent = ls
	ls.Parent = player
end

local function updateLeaderstats()
	for _, player in Players:GetPlayers() do
		local ls = player:FindFirstChild("leaderstats")
		if ls then
			(ls:FindFirstChild("초당 수익") :: IntValue).Value = math.floor(BaseService.incomeOf(player))
			;(ls:FindFirstChild("최대 단계") :: IntValue).Value = BaseService.biggestStage(player)
		end
	end
end

function RewardService.start()
	BaseService.onAssigned(function(player, _base, data)
		setupLeaderstats(player)
		claimDaily(player, data)
		startTutorial(player, data)
	end)
	DataService.onMemeAdded(onMemeAdded)
	BaseService.onStageUp(onStageUp)
	ConveyorService.onBought(function(player)
		advance(player, 1)
	end)
	BaseService.onCollected = function(player)
		advance(player, 3)
	end
	BaseService.onLocked = function(player)
		advance(player, 5)
	end
	task.spawn(function()
		while true do
			task.wait(2)
			pcall(updateLeaderstats)
		end
	end)
end

return RewardService
