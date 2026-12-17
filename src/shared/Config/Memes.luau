--!strict
-- The 12 original memes of v1. recipe drives MemeModel.build (parts relative to body centre, studs at stage 1).
-- shape: "Ball" | "Block" | "Cylinder" | "Wedge"; c = rgb 0-255; o = offset {x,y,z}; s = size {x,y,z}
local Memes = {}

Memes.List = {
	{ id = "toast_shark", name = "토스트상어", nameEn = "Toast Shark", rarity = "Common", price = 15, baseIncome = 1,
		desc = "바삭한 식빵 몸통에 상어 지느러미. 버터 냄새가 나면 달려온다.",
		recipe = { body = { shape = "Block", s = { 2.4, 2.4, 1.2 }, c = { 226, 176, 110 } },
			parts = { { shape = "Wedge", s = { 0.4, 1.2, 1.2 }, o = { 0, 1.7, 0 }, c = { 120, 140, 160 } } } } },
	{ id = "fridge_penguin", name = "냉장고펭귄", nameEn = "Fridge Penguin", rarity = "Common", price = 40, baseIncome = 2,
		desc = "배에 냉장고 문이 달린 펭귄. 문을 열면 시원한 바람이 나온다.",
		recipe = { body = { shape = "Block", s = { 2, 3, 1.6 }, c = { 235, 240, 245 } },
			parts = { { shape = "Block", s = { 0.2, 1, 0.2 }, o = { 0.7, 0, -0.85 }, c = { 150, 150, 160 } },
				{ shape = "Wedge", s = { 0.6, 0.4, 0.6 }, o = { 0, 0.6, -1 }, c = { 255, 170, 40 } } } } },
	{ id = "umbrella_cat", name = "우산고양이", nameEn = "Umbrella Cat", rarity = "Common", price = 80, baseIncome = 4,
		desc = "비가 안 와도 우산을 쓴다. 우산을 뺏으면 운다.",
		recipe = { body = { shape = "Ball", s = { 2.2, 2.2, 2.2 }, c = { 255, 186, 120 } },
			parts = { { shape = "Cylinder", s = { 0.2, 3.4, 3.4 }, o = { 0, 2.2, 0 }, c = { 240, 80, 110 }, rot = { 0, 0, 90 } },
				{ shape = "Wedge", s = { 0.4, 0.6, 0.4 }, o = { -0.6, 1.2, 0 }, c = { 255, 186, 120 } },
				{ shape = "Wedge", s = { 0.4, 0.6, 0.4 }, o = { 0.6, 1.2, 0 }, c = { 255, 186, 120 } } } } },
	{ id = "sock_frog", name = "양말개구리", nameEn = "Sock Frog", rarity = "Common", price = 140, baseIncome = 6,
		desc = "짝 잃은 양말이 개구리가 됐다. 세탁기 소리를 무서워한다.",
		recipe = { body = { shape = "Ball", s = { 2.6, 1.8, 2.2 }, c = { 110, 200, 90 } },
			parts = { { shape = "Block", s = { 2.7, 0.5, 2.3 }, o = { 0, -0.3, 0 }, c = { 240, 240, 240 } } } } },
	{ id = "pudding_dog", name = "푸딩강아지", nameEn = "Pudding Dog", rarity = "Common", price = 220, baseIncome = 9,
		desc = "흔들면 출렁출렁. 머리 위 캐러멜이 자존심이다.",
		recipe = { body = { shape = "Cylinder", s = { 2.4, 2.6, 2.6 }, c = { 255, 214, 100 }, rot = { 0, 0, 90 } },
			parts = { { shape = "Cylinder", s = { 0.5, 2.2, 2.2 }, o = { 0, 1.4, 0 }, c = { 150, 80, 30 }, rot = { 0, 0, 90 } },
				{ shape = "Ball", s = { 0.6, 0.9, 0.4 }, o = { -1.1, 0.8, 0 }, c = { 200, 140, 60 } },
				{ shape = "Ball", s = { 0.6, 0.9, 0.4 }, o = { 1.1, 0.8, 0 }, c = { 200, 140, 60 } } } } },
	{ id = "cactus_dj", name = "선인장DJ", nameEn = "Cactus DJ", rarity = "Rare", price = 1200, baseIncome = 30,
		desc = "가시로 음반을 긁는다. 비트가 떨어지면 꽃이 핀다.",
		recipe = { body = { shape = "Cylinder", s = { 3.2, 1.6, 1.6 }, c = { 60, 170, 80 }, rot = { 0, 0, 90 } },
			parts = { { shape = "Block", s = { 2.4, 0.5, 0.4 }, o = { 0, 0.6, -0.9 }, c = { 30, 30, 30 } },
				{ shape = "Ball", s = { 0.8, 0.8, 0.8 }, o = { 0, 1.9, 0 }, c = { 255, 120, 200 } } } } },
	{ id = "donut_turtle", name = "도넛거북", nameEn = "Donut Turtle", rarity = "Rare", price = 2400, baseIncome = 55,
		desc = "등껍질이 딸기 도넛. 스프링클은 매일 다시 뿌린다.",
		recipe = { body = { shape = "Ball", s = { 3, 1.6, 3 }, c = { 255, 150, 190 } },
			parts = { { shape = "Ball", s = { 1.2, 1.1, 1.2 }, o = { 0, 0.2, -1.7 }, c = { 140, 200, 110 } },
				{ shape = "Cylinder", s = { 0.3, 1, 1 }, o = { 0, 0.8, 0 }, c = { 200, 120, 60 }, rot = { 0, 0, 90 } } } } },
	{ id = "lamp_bunny", name = "스탠드토끼", nameEn = "Lamp Bunny", rarity = "Rare", price = 4200, baseIncome = 90,
		desc = "귀가 전등갓. 밤에 책 읽는 친구를 좋아한다.",
		recipe = { body = { shape = "Ball", s = { 2, 2.4, 2 }, c = { 250, 250, 250 } },
			parts = { { shape = "Cylinder", s = { 1.4, 1.8, 1.8 }, o = { 0, 2.1, 0 }, c = { 255, 230, 120 }, rot = { 0, 0, 90 }, neon = true } } } },
	{ id = "ramen_dragon", name = "라면드래곤", nameEn = "Ramen Dragon", rarity = "Epic", price = 18000, baseIncome = 300,
		desc = "면발로 된 용. 국물이 식으면 기운이 없다.",
		recipe = { body = { shape = "Cylinder", s = { 1.8, 3.2, 3.2 }, c = { 230, 90, 40 }, rot = { 0, 0, 90 } },
			parts = { { shape = "Ball", s = { 1.6, 1.4, 1.8 }, o = { 0, 1.6, -0.6 }, c = { 255, 220, 120 } },
				{ shape = "Wedge", s = { 0.3, 0.8, 0.6 }, o = { -0.5, 2.5, -0.4 }, c = { 255, 220, 120 } },
				{ shape = "Wedge", s = { 0.3, 0.8, 0.6 }, o = { 0.5, 2.5, -0.4 }, c = { 255, 220, 120 } } } } },
	{ id = "astro_burger", name = "우주버거", nameEn = "Astro Burger", rarity = "Epic", price = 45000, baseIncome = 650,
		desc = "헬멧을 쓴 햄버거. 달에서 치즈를 가져왔다고 우긴다.",
		recipe = { body = { shape = "Cylinder", s = { 0.8, 3, 3 }, c = { 110, 60, 30 }, rot = { 0, 0, 90 } },
			parts = { { shape = "Ball", s = { 3, 1.4, 3 }, o = { 0, 0.9, 0 }, c = { 230, 160, 70 } },
				{ shape = "Cylinder", s = { 0.5, 3, 3 }, o = { 0, -0.6, 0 }, c = { 230, 160, 70 }, rot = { 0, 0, 90 } },
				{ shape = "Ball", s = { 4, 4, 4 }, o = { 0, 0.3, 0 }, c = { 200, 230, 255 }, glass = true } } } },
	{ id = "king_banana", name = "바나나왕", nameEn = "Banana King", rarity = "Legendary", price = 300000, baseIncome = 4000,
		desc = "왕관을 쓴 바나나. 껍질을 벗기라고 하면 화낸다.",
		recipe = { body = { shape = "Cylinder", s = { 3.6, 1.4, 1.4 }, c = { 255, 225, 60 }, rot = { 0, 0, 90 } },
			parts = { { shape = "Cylinder", s = { 0.6, 1.4, 1.4 }, o = { 0, 2.1, 0 }, c = { 255, 190, 0 }, rot = { 0, 0, 90 }, neon = true } } } },
	{ id = "rainbow_whale_bus", name = "무지개고래버스", nameEn = "Rainbow Whale Bus", rarity = "Mythic", price = 2500000, baseIncome = 30000,
		desc = "하늘을 달리는 고래 버스. 정류장은 구름이다.",
		recipe = { body = { shape = "Ball", s = { 4, 2.4, 2.4 }, c = { 90, 170, 255 } },
			parts = { { shape = "Block", s = { 2.4, 0.5, 2.5 }, o = { 0, 0.4, 0 }, c = { 255, 255, 255 }, glass = true },
				{ shape = "Wedge", s = { 0.3, 1, 1.2 }, o = { 2.2, 0.6, 0 }, c = { 90, 170, 255 } } } } },
}

Memes.ById = {}
for _, m in Memes.List do
	Memes.ById[m.id] = m
end

return Memes
