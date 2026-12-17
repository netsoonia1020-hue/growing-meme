--!strict
-- 7-day login streak. Days are whole UTC days (os.time() // 86400).
local Daily = {}

Daily.BASE_COINS = { 100, 250, 500, 1000, 2000, 4000, 0 }

function Daily.today(now: number): number
	return now // 86400
end

function Daily.next(streak: number, lastClaimDay: number, todayDay: number): (boolean, number)
	if lastClaimDay ~= 0 and todayDay <= lastClaimDay then
		return false, streak
	end
	if lastClaimDay ~= 0 and todayDay == lastClaimDay + 1 and streak < 7 then
		return true, streak + 1
	end
	return true, 1
end

function Daily.isMemeDay(streak: number): boolean
	return streak == 7
end

-- Coins for a streak day; scales with current income so it stays meaningful later on.
function Daily.coins(streak: number, incomePerSecond: number): number
	local base = Daily.BASE_COINS[streak] or 0
	return math.floor(math.max(base, incomePerSecond * 30 * streak))
end

return Daily
