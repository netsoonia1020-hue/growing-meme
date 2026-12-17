--!strict
-- Growth stages. growSeconds = time spent in this stage before reaching the next one.
local Stages = {}

Stages.List = {
	{ name = "아기", nameEn = "Baby", size = 1, income = 1, carry = 1.00, growSeconds = 180 },
	{ name = "보통", nameEn = "Normal", size = 1.5, income = 2, carry = 0.90, growSeconds = 600 },
	{ name = "큰", nameEn = "Big", size = 2.2, income = 4, carry = 0.75, growSeconds = 1500 },
	{ name = "거대", nameEn = "Huge", size = 3.2, income = 8, carry = 0.60, growSeconds = 3600 },
	{ name = "초거대", nameEn = "Giant", size = 4.5, income = 16, carry = 0.45, growSeconds = math.huge },
}

Stages.Max = #Stages.List

return Stages
