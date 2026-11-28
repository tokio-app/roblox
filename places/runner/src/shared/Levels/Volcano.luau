--!strict
-- Level 7: a volcano. Basalt over a lava sea, sweeper bars to jump, tiles that crumble under
-- you, rafts drifting over the lava, a narrow bridge and lava pools on the path. Lava burns.

return {
	id = "Volcano",
	name = { en = "Volcano", es = "Volcán" },
	pieces = {
		{ len = 40 },
		{ kind = "gap", len = 9 },
		{ len = 60 },
		{ kind = "crumble", len = 58 }, -- ends flush with its last tile
		{ len = 40 },
		{
			kind = "gap",
			len = 46,
			platforms = {
				{ at = 8, len = 12, axis = "x", travel = 10, period = 3.6 },
				{ at = 26, len = 12, axis = "x", travel = 10, period = 3.6, phase = 0.5 },
			},
		},
		{ len = 90 }, -- halfway
		{ len = 60, lanes = { 2 }, width = 6 }, -- the bridge
		{ kind = "gap", len = 9, rise = 2 },
		{ len = 60 },
		{ kind = "crumble", len = 68 },
		{ len = 40, rise = 6 },
		{ kind = "gap", len = 8 },
		{ len = 54 },
		{ len = 40 }, -- the gate
	},
	things = {
		{ kind = "rocks", at = 20, lanes = { 2 } },
		{ kind = "lava", at = 14, lanes = { 1, 3 }, len = 12 },
		{ kind = "sweeper", at = 82 },
		{ kind = "rocks", at = 187, lanes = { 1, 3 } }, -- into the middle for the rafts
		{ kind = "lava", at = 272, lanes = { 2 }, len = 14 },
		{ kind = "lava", at = 318, lanes = { 1, 3 }, len = 20 }, -- into the middle for the bridge
		{ kind = "sweeper", at = 440 },
		{ kind = "lava", at = 460, lanes = { 1, 3 }, len = 10 },
		{ kind = "rocks", at = 560, lanes = { 1, 3 } },
		{ kind = "sweeper", at = 625 }, -- its bar stops 15 studs past the landing
	},
	air = {
		color = { 92, 76, 78 },
		decay = { 150, 84, 60 },
		density = 0.4,
		haze = 1.6,
		glare = 0.2,
		tint = { 244, 236, 234 },
		clouds = { 0.82, 0.9 },
	},
}
