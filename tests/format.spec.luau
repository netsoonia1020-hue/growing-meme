local Format = require("../src/shared/Logic/Format")

return function(t)
	t.test("short format", function()
		t.eq(Format.short(999), "999")
		t.eq(Format.short(1200), "1.2K")
		t.eq(Format.short(3400000), "3.4M")
		t.eq(Format.short(5e9), "5B")
		t.eq(Format.short(0), "0")
		t.eq(Format.short(-1500), "-1.5K")
	end)
end
