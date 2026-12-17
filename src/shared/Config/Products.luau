-- Game passes and developer products.
-- id = 0 until the item is created on the Roblox creator dashboard; every caller treats 0 as "not on sale yet".
local Products = {}

Products.Passes = {
	AutoCollect = { id = 0, price = 149, name = "자동 수금", desc = "수금판을 안 밟아도 코인이 바로 들어와요" },
	SpeedShoes = { id = 0, price = 99, name = "빠른 신발", desc = "걷는 속도 +20% (밈을 들고 있을 땐 꺼져요)" },
	VipBase = { id = 0, price = 249, name = "VIP 기지", desc = "기지 칸 4개를 바로 열어 줘요 (최대 16칸은 그대로)" },
	RemoteShop = { id = 0, price = 199, name = "원격 상점", desc = "어디서든 행진로 밈을 살 수 있어요" },
}

Products.Items = {
	ServerLuck15 = { id = 0, price = 99, name = "서버 행운 15분", desc = "15분 동안 서버 모두의 희귀 밈 등장 확률 2배" },
	GrowthBoost30 = { id = 0, price = 79, name = "성장 부스트 30분", desc = "30분 동안 내 밈이 2배 빨리 자라요" },
	CoinsS = { id = 0, price = 49, name = "코인 조금", desc = "코인 꾸러미" },
	CoinsM = { id = 0, price = 149, name = "코인 많이", desc = "코인 큰 꾸러미" },
	CoinsL = { id = 0, price = 399, name = "코인 산더미", desc = "코인 엄청 큰 꾸러미" },
}

-- Coin packs: max(base, incomePerSecond * seconds)
Products.CoinPacks = {
	CoinsS = { base = 500, seconds = 300 },
	CoinsM = { base = 2000, seconds = 1200 },
	CoinsL = { base = 8000, seconds = 4200 },
}

Products.PassOrder = { "AutoCollect", "SpeedShoes", "VipBase", "RemoteShop" }
Products.ItemOrder = { "GrowthBoost30", "ServerLuck15", "CoinsS", "CoinsM", "CoinsL" }

return Products
