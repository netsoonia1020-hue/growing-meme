local Economy = require("../src/shared/Logic/Economy")
local Growth = require("../src/shared/Logic/Growth")
local Memes = require("../src/shared/Config/Memes")

return function(t)
	t.test("income per second by stage", function()
		t.eq(Economy.incomePerSecond("toast_shark", 1), 1)
		t.eq(Economy.incomePerSecond("toast_shark", 5), 16)
	end)
	t.test("sell price is half of price times stage income mult", function()
		t.eq(Economy.sellPrice("pudding_dog", 1), 110)
		t.eq(Economy.sellPrice("pudding_dog", 3), 440)
	end)
	t.test("slot cost increasing and nil at max", function()
		t.eq(Economy.slotCost(16), nil)
		local prev = 0
		for n = 6, 15 do
			local c = Economy.slotCost(n)
			t.ok(c ~= nil and c > prev, "slot cost at " .. n)
			prev = c
		end
	end)
	t.test("offline payout", function()
		local placed = { { memeId = "toast_shark", stage = 1 }, { memeId = "fridge_penguin", stage = 2 } }
		t.eq(Economy.offlinePayout(placed, -5), 0)
		t.eq(Economy.offlinePayout(placed, 10), 10 * (1 + 4))
	end)
	t.test("first 30 min sim reaches stage 3", function()
		-- greedy: start 0 coins + free toast shark, buy the most expensive affordable common each second
		local commons = {}
		for _, m in Memes.List do if m.rarity == "Common" then table.insert(commons, m) end end
		table.sort(commons, function(a, b) return a.price > b.price end)
		local coins, slots = 0, 6
		local owned = { { id = "toast_shark", born = 0 } }
		local best = 1
		for now = 1, 1800 do
			for _, o in owned do
				local s = Growth.stageAt(now - o.born)
				coins += Economy.incomePerSecond(o.id, s)
				if s > best then best = s end
			end
			if #owned < slots then
				for _, m in commons do
					if coins >= m.price then
						coins -= m.price
						table.insert(owned, { id = m.id, born = now })
						break
					end
				end
			end
		end
		t.ok(best >= 3, "best stage " .. best)
	end)
end
