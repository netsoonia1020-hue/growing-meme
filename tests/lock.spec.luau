local Economy = require("../src/shared/Logic/Economy")

return function(t)
	t.test("lock seconds grow by level", function()
		t.eq(Economy.lockSeconds(1), 60)
		t.eq(Economy.lockSeconds(3), 80)
		t.eq(Economy.lockSeconds(99), 120)
	end)
	t.test("lock upgrade cost and cap", function()
		t.eq(Economy.lockUpgradeCost(1), 300)
		t.eq(Economy.lockUpgradeCost(2), 900)
		t.eq(Economy.lockUpgradeCost(Economy.MAX_LOCK_LEVEL), nil)
	end)
end
