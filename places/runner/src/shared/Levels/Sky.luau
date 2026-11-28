--!strict
-- Level 5: sky islands over nothing. Moving platforms between them, the longest jumps, a
-- one-lane ledge, then the finish.

return {
	id = "Sky",
	name = { en = "Sky islands", es = "Islas del cielo" },
	pieces = {
		{ len = 60 },
		{ kind = "gap", len = 9, rise = 2 },
		{ len = 40 },
		{
			kind = "gap",
			len = 46,
			platforms = {
				{ at = 8, len = 12, axis = "x", travel = 10, period = 4 },
				{ at = 26, len = 12, axis = "x", travel = 10, period = 4, phase = 0.5 },
			},
		},
		{ len = 40 },
		{ kind = "gap", len = 10 }, -- the longest jump
		{ len = 30 },
		{ kind = "gap", len = 9, rise = 3 },
		{ len = 40 },
		{
			kind = "gap",
			len = 46,
			platforms = {
				{ at = 8, len = 12, axis = "y", travel = 4, period = 3 },
				{ at = 26, len = 12, axis = "y", travel = 4, period = 3, phase = 0.5 },
			},
		},
		{ len = 50 },
		{ len = 60, lanes = { 2 } }, -- the ledge
		{ kind = "gap", len = 10, rise = -2 },
		{ len = 60 },
		{
			kind = "gap",
			len = 46,
			platforms = {
				{ at = 8, len = 12, axis = "x", travel = 10, period = 3.5, phase = 0.25 },
				{ at = 26, len = 12, axis = "x", travel = 10, period = 3.5, phase = 0.75 },
			},
		},
		{ len = 30 },
		{ kind = "gap", len = 9 },
		{ len = 80 }, -- the finish island
	},
	things = {
		{ kind = "sweeper", at = 355 },
		{ kind = "sweeper", at = 480 },
	},
	air = { color = { 202, 224, 255 }, decay = { 150, 176, 240 }, density = 0.2, haze = 0.4, glare = 0.5, tint = { 238, 244, 255 } },
}
