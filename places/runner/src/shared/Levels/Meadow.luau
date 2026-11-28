--!strict
-- Level 1, the warm-up: rolling grass, a creek or two to hop, logs and low walls.
-- Pieces run in order; things sit `at` studs from the level's start (Course.luau has the fields).

return {
	id = "Meadow",
	name = { en = "Meadow", es = "Pradera" },
	pieces = {
		{ len = 90 },
		{ len = 80, rise = 6 },
		{ len = 70 },
		{ len = 60, rise = -6 },
		{ kind = "gap", len = 6 }, -- a creek
		{ len = 120 },
		{ len = 60, rise = 5 },
		{ len = 100 },
		{ kind = "gap", len = 7 },
		{ len = 70, rise = -3 },
		{ len = 40 }, -- the gate
	},
	things = {
		{ kind = "hurdle", at = 60 },
		{ kind = "hurdle", at = 130 },
		{ kind = "wall", at = 205, lanes = { 1, 3 } },
		{ kind = "wall", at = 228, lanes = { 2 } },
		{ kind = "hurdle", at = 360 },
		{ kind = "wall", at = 390, lanes = { 1, 2 } },
		{ kind = "wall", at = 412, lanes = { 3 } },
		{ kind = "fence", at = 520, lanes = { 1, 3 } },
		{ kind = "rocks", at = 545, lanes = { 2 } },
		{ kind = "hurdle", at = 630 },
	},
	air = { color = { 236, 226, 204 }, decay = { 150, 138, 112 }, density = 0.26, haze = 1.2, glare = 0.3, tint = { 255, 247, 230 } },
}
