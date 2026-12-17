local Rarity = require("../src/shared/Config/Rarity")
local Stages = require("../src/shared/Config/Stages")
local Memes = require("../src/shared/Config/Memes")

return function(t)
	t.test("12 memes with 5/3/2/1/1 rarity split", function()
		t.eq(#Memes.List, 12)
		local counts = {}
		for _, m in Memes.List do
			counts[m.rarity] = (counts[m.rarity] or 0) + 1
		end
		t.eq(counts.Common, 5); t.eq(counts.Rare, 3); t.eq(counts.Epic, 2)
		t.eq(counts.Legendary, 1); t.eq(counts.Mythic, 1)
	end)
	t.test("meme ids unique and indexed", function()
		local seen = {}
		for _, m in Memes.List do
			t.ok(not seen[m.id], "duplicate " .. m.id)
			seen[m.id] = true
			t.eq(Memes.ById[m.id], m)
			t.ok(Rarity.Info[m.rarity] ~= nil, "unknown rarity " .. m.rarity)
		end
	end)
	t.test("rarity weights 70/20/8/1.8/0.2 sum to 100", function()
		local w = {Common = 70, Rare = 20, Epic = 8, Legendary = 1.8, Mythic = 0.2}
		local sum = 0
		for _, id in Rarity.Order do
			t.near(Rarity.Info[id].weight, w[id], 1e-9, id)
			sum += Rarity.Info[id].weight
		end
		t.near(sum, 100, 0.001)
	end)
	t.test("stage table matches spec", function()
		local exp = {
			{1, 1, 1.00}, {1.5, 2, 0.90}, {2.2, 4, 0.75}, {3.2, 8, 0.60}, {4.5, 16, 0.45},
		}
		t.eq(#Stages.List, 5)
		for i, e in exp do
			local s = Stages.List[i]
			t.eq(s.size, e[1], "size " .. i); t.eq(s.income, e[2], "income " .. i); t.eq(s.carry, e[3], "carry " .. i)
		end
		t.eq(Stages.List[1].growSeconds, 180)
		local g4 = Stages.List[4].growSeconds
		t.ok(g4 >= 3000 and g4 <= 4200, "stage 4 grow " .. g4)
		t.eq(Stages.List[5].growSeconds, math.huge)
	end)
	t.test("price bands increase by rarity", function()
		local lo, hi = {}, {}
		for _, m in Memes.List do
			lo[m.rarity] = math.min(lo[m.rarity] or math.huge, m.price)
			hi[m.rarity] = math.max(hi[m.rarity] or 0, m.price)
			t.ok(m.baseIncome > 0, "income " .. m.id)
		end
		for i = 1, #Rarity.Order - 1 do
			local a, b = Rarity.Order[i], Rarity.Order[i + 1]
			t.ok(hi[a] < lo[b], a .. " max < " .. b .. " min")
		end
	end)
end
