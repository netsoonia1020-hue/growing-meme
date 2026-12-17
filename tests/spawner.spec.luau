local Spawner = require("../src/shared/Logic/Spawner")
local Memes = require("../src/shared/Config/Memes")

local function lcg(seed)
	local state = seed
	return { NextNumber = function(_self)
		state = (state * 1103515245 + 12345) % 2147483648
		return state / 2147483648
	end }
end

return function(t)
	t.test("roll extremes", function()
		t.eq(Spawner.pickRarity(0, 1), "Common")
		t.eq(Spawner.pickRarity(0.9999, 1), "Mythic")
	end)
	t.test("distribution matches weights", function()
		local rng = lcg(42)
		local n, c = 100000, {}
		for _ = 1, n do
			local r = Spawner.pickRarity(rng:NextNumber(), 1)
			c[r] = (c[r] or 0) + 1
		end
		t.near(c.Common / n, 0.70, 0.01); t.near(c.Rare / n, 0.20, 0.01); t.near(c.Epic / n, 0.08, 0.01)
	end)
	t.test("luck 2 doubles rare-and-above weight", function()
		local rng = lcg(7)
		local n, rarePlus = 100000, 0
		for _ = 1, n do
			if Spawner.pickRarity(rng:NextNumber(), 2) ~= "Common" then rarePlus += 1 end
		end
		t.near(rarePlus / n, 60 / 130, 0.01)
	end)
	t.test("pickMeme returns a meme of a valid id", function()
		local rng = lcg(1)
		for _ = 1, 50 do
			t.ok(Memes.ById[Spawner.pickMeme(rng, 1)] ~= nil)
		end
	end)
end
