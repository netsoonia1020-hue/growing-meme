--!strict
local Stages = require("../Config/Stages")
local Memes = require("../Config/Memes")

local Economy = {}

Economy.START_SLOTS = 6
Economy.MAX_SLOTS = 16
Economy.OFFLINE_CAP = 7200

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
