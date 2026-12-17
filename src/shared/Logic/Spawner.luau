--!strict
local Rarity = require("../Config/Rarity")
local Memes = require("../Config/Memes")

local Spawner = {}

local byRarity: { [string]: { string } } = {}
for _, m in Memes.List do
	byRarity[m.rarity] = byRarity[m.rarity] or {}
	table.insert(byRarity[m.rarity], m.id)
end

-- roll in [0,1). luckMult multiplies the weight of every rarity above Common.
function Spawner.pickRarity(roll: number, luckMult: number): string
	local total = 0
	local weights = {}
	for i, id in Rarity.Order do
		local w = Rarity.Info[id].weight * (if i > 1 then luckMult else 1)
		weights[i] = w
		total += w
	end
	local x = roll * total
	for i, id in Rarity.Order do
		if x < weights[i] then
			return id
		end
		x -= weights[i]
	end
	return Rarity.Order[#Rarity.Order]
end

function Spawner.pickMeme(rng: { NextNumber: (...any) -> number }, luckMult: number): string
	local rarity = Spawner.pickRarity(rng:NextNumber(), luckMult)
	local pool = byRarity[rarity]
	local i = math.clamp(math.floor(rng:NextNumber() * #pool) + 1, 1, #pool)
	return pool[i]
end

return Spawner
