--!strict
-- Level 1, the warm-up: rolling grass, three creeks to hop and a plank bridge over a fourth,
-- logs, stone walls, fences and rocks to jump or dodge.
-- Pieces run in order; things sit `at` studs from the level's start (Course.luau has the fields).

return {
	id = "Meadow",
	name = { en = "Meadow", es = "Pradera" },
	pieces = {
		{ len = 70 },
		{ len = 70, rise = 5 },
		{ len = 50 },
		{ kind = "gap", len = 8 }, -- a creek
		{ len = 70 },
		{ len = 44, rise = -5 },
		{ len = 40 }, -- halfway
		{ len = 60 },
		{ len = 30, lanes = { 2 }, width = 8 }, -- a plank bridge over a creek
		{ len = 70 },
		{ len = 40, rise = 4 },
		{ len = 30 },
		{ kind = "gap", len = 9, rise = -1 },
		{ len = 37 },
		{ len = 40 }, -- the gate
	},
	things = {
		{ kind = "hurdle", at = 55 },
		{ kind = "wall", at = 95, lanes = { 1, 3 } },
		{ kind = "wall", at = 122, lanes = { 2 } },
		{ kind = "rocks", at = 132, lanes = { 3 } },
		{ kind = "rocks", at = 160, lanes = { 1, 2 } },
		{ kind = "fence", at = 225, lanes = { 2, 3 } },
		{ kind = "rocks", at = 228, lanes = { 1 } },
		{ kind = "hurdle", at = 262 },
		{ kind = "rocks", at = 294, lanes = { 3 } },
		{ kind = "wall", at = 300, lanes = { 1 } },
		{ kind = "hurdle", at = 362 },
		{ kind = "rocks", at = 392, lanes = { 1 } }, -- into the middle for the bridge
		{ kind = "rocks", at = 392, lanes = { 3 } },
		{ kind = "wall", at = 468, lanes = { 1, 2 } },
		{ kind = "fence", at = 492, lanes = { 3 } },
		{ kind = "rocks", at = 500, lanes = { 1 } },
		{ kind = "hurdle", at = 524 },
		{ kind = "wall", at = 555, lanes = { 2 } },
		{ kind = "rocks", at = 612, lanes = { 2 } },
	},
	air = {
		color = { 236, 226, 204 },
		decay = { 150, 138, 112 },
		density = 0.26,
		haze = 1.2,
		glare = 0.3,
		tint = { 255, 247, 230 },
		clouds = { 0.5, 0.55 }, -- Terrain Clouds' cover and density
	},
}
