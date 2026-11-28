--!strict
-- Level 8: neon city at night. Rooftops with drops between them, laser gates that take turns,
-- conveyor belts that carry you sideways, moving platforms and a skybridge.

return {
	id = "City",
	name = { en = "Neon city", es = "Ciudad neón" },
	pieces = {
		{ len = 56 },
		{ kind = "gap", len = 10 },
		{ len = 70 },
		{ len = 60, drift = 10 }, -- a conveyor toward lane 3
		{ len = 30 },
		{
			kind = "gap",
			len = 46,
			platforms = {
				{ at = 8, len = 12, axis = "y", travel = 4, period = 2.6 },
				{ at = 26, len = 12, axis = "y", travel = 4, period = 2.6, phase = 0.5 },
			},
		},
		{ len = 40 },
		{ len = 50 }, -- halfway
		{ kind = "gap", len = 9 },
		{ len = 70 },
		{ len = 60, lanes = { 2 } }, -- the skybridge
		{ kind = "gap", len = 10 },
		{ len = 60, drift = -10 }, -- a conveyor toward lane 1
		{ len = 24 },
		{
			kind = "gap",
			len = 46,
			platforms = {
				{ at = 8, len = 12, axis = "x", travel = 8, period = 3.2 },
				{ at = 26, len = 12, axis = "x", travel = 8, period = 3.2, phase = 0.5 },
			},
		},
		{ len = 40 }, -- the gate
	},
	things = {
		{ kind = "vent", at = 26, lanes = { 2 } },
		-- A laser gate over the middle lane and one beside it take turns (Build.luau).
		{ kind = "laser", at = 100, lanes = { 1, 2 } },
		{ kind = "laser", at = 100, lanes = { 3 } },
		{ kind = "pipe", at = 124 },
		{ kind = "vent", at = 172, lanes = { 3 } },
		{ kind = "pipe", at = 294 },
		{ kind = "laser", at = 398, lanes = { 2 } },
		{ kind = "laser", at = 398, lanes = { 1, 3 } },
		{ kind = "vent", at = 428, lanes = { 1, 3 } },
		{ kind = "laser", at = 474, lanes = { 2 } },
		{ kind = "vent", at = 528, lanes = { 3 } },
		{ kind = "vent", at = 545, lanes = { 1 } },
	},
	air = { color = { 44, 40, 86 }, decay = { 96, 44, 150 }, density = 0.42, haze = 1.8, glare = 0, tint = { 180, 180, 228 }, clock = 20 },
}
