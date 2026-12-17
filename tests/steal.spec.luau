local Steal = require("../src/shared/Logic/Steal")

local function ctx(over)
	local c = { now = 1000, thiefId = 1, ownerId = 2, ownerProtectedUntil = 0, baseLockedUntil = 0,
		thiefCarrying = false, thiefFreeSlots = 1, lastStealFromOwnerAt = nil, stealCooldown = 60 }
	for k, v in over or {} do c[k] = v end
	return c
end

return function(t)
	t.test("allowed by default", function()
		t.eq((Steal.canGrab(ctx())), true)
	end)
	t.test("each refusal reason", function()
		local cases = {
			{ { ownerId = 1 }, "own" },
			{ { ownerProtectedUntil = 1001 }, "protected" },
			{ { baseLockedUntil = 1001 }, "locked" },
			{ { thiefCarrying = true }, "carrying" },
			{ { thiefFreeSlots = 0 }, "no_slot" },
			{ { lastStealFromOwnerAt = 950 }, "cooldown" },
		}
		for _, c in cases do
			local ok, why = Steal.canGrab(ctx(c[1]))
			t.eq(ok, false, c[2]); t.eq(why, c[2])
		end
	end)
	t.test("cooldown expires", function()
		t.eq((Steal.canGrab(ctx({ lastStealFromOwnerAt = 940 }))), true)
	end)
	t.test("protection durations", function()
		t.eq(Steal.protectionUntil(100, true), 700)
		t.eq(Steal.protectionUntil(100, false), 160)
	end)
	t.test("carry speed ignores speed pass", function()
		t.eq(Steal.carrySpeed(16, 1, false), 16)
		t.near(Steal.carrySpeed(16, 5, false), 7.2, 1e-9)
		t.near(Steal.carrySpeed(16, 5, true), 7.2, 1e-9)
	end)
	t.test("walk speed with and without pass", function()
		t.near(Steal.walkSpeed(16, true), 19.2, 1e-9)
		t.eq(Steal.walkSpeed(16, false), 16)
	end)
	t.test("resolution rules", function()
		t.eq(Steal.deliver(1), "to_thief")
		t.eq(Steal.deliver(0), "return_owner")
		t.eq(Steal.resolveCarrierLeft(), "return_owner")
		t.eq(Steal.resolveOwnerLeft(), "carrier_keeps")
	end)
end
