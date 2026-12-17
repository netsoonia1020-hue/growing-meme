--!strict
local Stages = require("../Config/Stages")

local Growth = {}

-- Returns the stage (1..Max) for a meme of the given age and the 0..1 progress toward the next stage.
function Growth.stageAt(ageSeconds: number, speedMult: number?): (number, number)
	local age = math.max(0, ageSeconds) * (speedMult or 1)
	for i = 1, Stages.Max - 1 do
		local need = Stages.List[i].growSeconds
		if age < need then
			return i, age / need
		end
		age -= need
	end
	return Stages.Max, 1
end

-- Age in seconds at which a meme reaches the given stage (used to keep a stage when an NPC meme is stolen).
function Growth.ageForStage(stage: number): number
	local age = 0
	for i = 1, math.clamp(stage, 1, Stages.Max) - 1 do
		age += Stages.List[i].growSeconds
	end
	return age
end

function Growth.clampElapsed(lastSeen: number, now: number, cap: number): number
	return math.clamp(now - lastSeen, 0, cap)
end

return Growth
