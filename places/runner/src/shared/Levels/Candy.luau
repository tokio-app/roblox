--!strict
-- Level 6: candy land. Bounce pads over chocolate rivers, gumdrops that bounce you back,
-- candy-cane sweepers, wafers to jump, caramel that slows you and a licorice bridge.

return {
	id = "Candy",
	name = { en = "Candy land", es = "Tierra de dulces" },
	pieces = {
		{ len = 60 },
		{ len = 50, rise = 4 },
		{ len = 30 },
		{ kind = "gap", len = 12 }, -- too far to jump: the pad before it throws you over
		{ len = 90 },
		{ kind = "gap", len = 8 },
		{ len = 50 },
		{ len = 50 }, -- halfway
		{ len = 30 },
		{ kind = "gap", len = 12 },
		{ len = 80 },
		{ len = 60, lanes = { 2 } }, -- the licorice bridge
		{ kind = "gap", len = 8 },
		{ len = 75 },
		{ len = 40 }, -- the gate
	},
	things = {
		{ kind = "gumdrop", at = 34, lanes = { 2 } },
		{ kind = "wafer", at = 34, lanes = { 1, 3 } },
		{ kind = "wafer", at = 86, lanes = { 1, 3 } },
		{ kind = "pad", at = 134, len = 4.5 },
		{ kind = "caramel", at = 180, lanes = { 1, 3 }, len = 16 },
		{ kind = "gumdrop", at = 216, lanes = { 2 } },
		{ kind = "cane", at = 275 },
		{ kind = "gumdrop", at = 352, lanes = { 1 } },
		{ kind = "pad", at = 374, len = 4.5 },
		{ kind = "cane", at = 424 },
		{ kind = "wafer", at = 452, lanes = { 2 } },
		{ kind = "gumdrop", at = 452, lanes = { 1, 3 } },
		{ kind = "caramel", at = 556, lanes = { 2 }, len = 18 },
		{ kind = "gumdrop", at = 578, lanes = { 1 } },
		{ kind = "gumdrop", at = 600, lanes = { 3 } },
	},
	air = { color = { 255, 222, 240 }, decay = { 250, 168, 212 }, density = 0.3, haze = 1.4, glare = 0.4, tint = { 255, 242, 248 } },
}
