--!strict
-- Rarity tiers. Weights are percentages (sum 100). rgb is 0-255.
local Rarity = {}

Rarity.Order = { "Common", "Rare", "Epic", "Legendary", "Mythic" }

Rarity.Info = {
	Common = { name = "일반", nameEn = "Common", weight = 70, rgb = { 170, 178, 189 } },
	Rare = { name = "희귀", nameEn = "Rare", weight = 20, rgb = { 64, 156, 255 } },
	Epic = { name = "에픽", nameEn = "Epic", weight = 8, rgb = { 176, 92, 255 } },
	Legendary = { name = "전설", nameEn = "Legendary", weight = 1.8, rgb = { 255, 196, 0 } },
	Mythic = { name = "신화", nameEn = "Mythic", weight = 0.2, rgb = { 255, 90, 170 }, rainbow = true },
}

return Rarity
