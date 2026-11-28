--!strict
-- Level 9, the finale: sky islands over nothing. Moving platforms between them, the longest
-- jumps, tiles that crumble, a plank bridge, a one-lane ledge under a swinging blade, sweeper
-- bars with no rails to stop a fall, then the finish.

return {
	id = "Sky",
	name = { en = "Sky islands", es = "Islas del cielo" },
	pieces = {
		{ len = 40 },
		{ kind = "gap", len = 9, rise = 2 },
		{ len = 50 },
		{
			kind = "gap",
			len = 46,
			platforms = {
				{ at = 8, len = 12, axis = "x", travel = 10, period = 3.2 },
				{ at = 26, len = 12, axis = "x", travel = 10, period = 3.2, phase = 0.5 },
			},
		},
		{ len = 40 },
		{ kind = "gap", len = 10 }, -- the longest jump
		{ kind = "crumble", len = 28 }, -- ends flush with its last tile
		{ len = 32, lanes = { 2 }, width = 8 }, -- the bridge
		{ kind = "gap", len = 9, rise = 3 },
		{ len = 90 }, -- halfway
		{
			kind = "gap",
			len = 46,
			platforms = {
				{ at = 8, len = 12, axis = "y", travel = 4, period = 2.6 },
				{ at = 26, len = 12, axis = "y", travel = 4, period = 2.6, phase = 0.5 },
			},
		},
		{ len = 40 },
		{ len = 70, lanes = { 2 } }, -- the ledge
		{ kind = "gap", len = 10, rise = -2 },
		{ len = 50 },
		{
			kind = "gap",
			len = 46,
			platforms = {
				{ at = 8, len = 12, axis = "x", travel = 10, period = 2.8, phase = 0.25 },
				{ at = 26, len = 12, axis = "x", travel = 10, period = 2.8, phase = 0.75 },
			},
		},
		{ kind = "crumble", len = 28 },
		{ kind = "gap", len = 9 },
		{ len = 40 }, -- the finish island
	},
	things = {
		{ kind = "sweeper", at = 20 },
		{ kind = "swing", at = 74 },
		{ kind = "swing", at = 284 },
		{ kind = "rocks", at = 335, lanes = { 1, 3 } }, -- into the middle for the platforms
		{ kind = "rocks", at = 425, lanes = { 1, 3 } }, -- and for the ledge
		{ kind = "swing", at = 475, lanes = { 2 } }, -- over the ledge
		{ kind = "sweeper", at = 545 },
	},
	air = {
		color = { 202, 224, 255 },
		decay = { 150, 176, 240 },
		density = 0.2,
		haze = 0.4,
		glare = 0.5,
		tint = { 238, 244, 255 },
		clouds = { 0.35, 0.45 },
	},
}
