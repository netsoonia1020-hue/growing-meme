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

export type Situation = { ownerPresent: boolean, ownerFree: number, carrierPresent: boolean, carrierFree: number }

-- Where a carried meme goes when the carry ends without a delivery (touched, carrier left or died,
-- server shutting down). ownerPresent means the owner's base exists AND their save data is loaded.
-- A meme is only lost when neither side has loaded data any more.
function Steal.returnTarget(s: Situation): "owner" | "owner_sell" | "carrier" | "carrier_sell" | "lost"
	if s.ownerPresent then
		return if s.ownerFree > 0 then "owner" else "owner_sell"
	elseif s.carrierPresent then
		return if s.carrierFree > 0 then "carrier" else "carrier_sell"
	end
	return "lost"
end

-- Where a meme goes when the carrier reaches their own base.
function Steal.deliverTarget(s: Situation): string
	if s.carrierPresent and s.carrierFree > 0 then
		return "carrier"
	end
	return Steal.returnTarget(s)
end

function Steal.resolveCarrierLeft(): "return_owner"
	return "return_owner"
end

function Steal.resolveOwnerLeft(): "carrier_keeps"
	return "carrier_keeps"
end

return Steal
