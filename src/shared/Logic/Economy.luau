--!strict
local Stages = require("../Config/Stages")
local Memes = require("../Config/Memes")

local Economy = {}

Economy.START_SLOTS = 6
Economy.MAX_SLOTS = 16
Economy.OFFLINE_CAP = 7200
Economy.MAX_LOCK_LEVEL = 7
Economy.LOCK_COOLDOWN = 30

-- Base lock lasts 60 s at level 1 and +10 s per level, up to 120 s. Only coins raise it.
function Economy.lockSeconds(level: number): number
	return 60 + (math.clamp(level, 1, Economy.MAX_LOCK_LEVEL) - 1) * 10
end

function Economy.lockUpgradeCost(level: number): number?
	if level >= Economy.MAX_LOCK_LEVEL then
		return nil
	end
	return 300 * 3 ^ (level - 1)
end

function Economy.incomePerSecond(memeId: string, stage: number): number
	return Memes.ById[memeId].baseIncome * Stages.List[stage].income
end

function Economy.sellPrice(memeId: string, stage: number): number
	return math.floor(Memes.ById[memeId].price * Stages.List[stage].income * 0.5)
end

-- Cost of buying the next slot when the base currently has `currentSlots`. nil when already at max.
function Economy.slotCost(currentSlots: number): number?
	if currentSlots >= Economy.MAX_SLOTS then
		return nil
	end
	return math.floor(100 * 2.4 ^ (currentSlots - Economy.START_SLOTS) + 0.5)
end

function Economy.offlinePayout(placed: { { memeId: string, stage: number } }, elapsed: number): number
	if elapsed <= 0 then
		return 0
	end
	local perSecond = 0
	for _, p in placed do
		perSecond += Economy.incomePerSecond(p.memeId, p.stage)
	end
	return math.floor(perSecond * elapsed)
end

return Economy
