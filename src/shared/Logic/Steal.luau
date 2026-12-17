--!strict
local Stages = require("../Config/Stages")

local Steal = {}

Steal.FIRST_JOIN_PROTECTION = 600
Steal.REJOIN_PROTECTION = 60
Steal.SPEED_PASS_MULT = 1.2
Steal.GRAB_SECONDS = 1.5

export type GrabContext = {
	now: number,
	thiefId: number,
	ownerId: number,
	ownerProtectedUntil: number,
	baseLockedUntil: number,
	thiefCarrying: boolean,
	thiefFreeSlots: number,
	lastStealFromOwnerAt: number?,
	stealCooldown: number,
}

function Steal.canGrab(c: GrabContext): (boolean, string?)
	if c.thiefId == c.ownerId then
		return false, "own"
	elseif c.now < c.ownerProtectedUntil then
		return false, "protected"
	elseif c.now < c.baseLockedUntil then
		return false, "locked"
	elseif c.thiefCarrying then
		return false, "carrying"
	elseif c.thiefFreeSlots <= 0 then
		return false, "no_slot"
	elseif c.lastStealFromOwnerAt and c.now - c.lastStealFromOwnerAt < c.stealCooldown then
		return false, "cooldown"
	end
	return true, nil
end

function Steal.protectionUntil(now: number, isFirstJoin: boolean): number
	return now + (if isFirstJoin then Steal.FIRST_JOIN_PROTECTION else Steal.REJOIN_PROTECTION)
end

-- The speed pass never applies while carrying.
function Steal.carrySpeed(baseSpeed: number, stage: number, _hasSpeedPass: boolean): number
	return baseSpeed * Stages.List[stage].carry
end

function Steal.walkSpeed(baseSpeed: number, hasSpeedPass: boolean): number
	return if hasSpeedPass then baseSpeed * Steal.SPEED_PASS_MULT else baseSpeed
end

function Steal.deliver(thiefFreeSlots: number): "to_thief" | "return_owner"
	return if thiefFreeSlots > 0 then "to_thief" else "return_owner"
end

function Steal.resolveCarrierLeft(): "return_owner"
	return "return_owner"
end

function Steal.resolveOwnerLeft(): "carrier_keeps"
	return "carrier_keeps"
end

return Steal
