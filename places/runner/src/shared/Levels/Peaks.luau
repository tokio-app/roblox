--!strict
-- Level 5: snowy peaks. A climb, icy slides down, a crevasse, ice that cracks under you,
-- swinging axes, a plank bridge, snowmen and ice walls.

return {
	id = "Peaks",
	name = { en = "Snowy peaks", es = "Picos nevados" },
	pieces = {
		{ len = 40 },
		{ len = 70, rise = 14 },
		{ len = 40 },
		{ kind = "gap", len = 9 },
		{ len = 19 },
		{ len = 90, rise = -22, ice = true }, -- the first slide
		{ len = 70 }, -- halfway
		{ kind = "crumble", len = 58 }, -- cracking ice; ends flush with its last tile
		{ len = 40, rise = 10 },
		{ len = 70 },
		{ len = 40, lanes = { 2 }, width = 8 }, -- the bridge
		{ kind = "gap", len = 9 },
		{ len = 69, rise = -14, ice = true },
		{ kind = "gap", len = 9, rise = -1 },
		{ len = 40 }, -- the gate
	},
	things = {
		{ kind = "snowman", at = 22, lanes = { 2 } },
		{ kind = "icewall", at = 42, lanes = { 2 } },
		{ kind = "icewall", at = 60, lanes = { 1, 3 } },
		{ kind = "icewall", at = 92, lanes = { 2 } },
		{ kind = "snowman", at = 128, lanes = { 1, 3 } },
		{ kind = "snowman", at = 205, lanes = { 2 } },
		{ kind = "snowman", at = 238, lanes = { 1, 3 } },
		{ kind = "icewall", at = 285, lanes = { 1, 2 } },
		{ kind = "icewall", at = 326, lanes = { 1, 3 } },
		{ kind = "snowman", at = 416, lanes = { 2 } },
		{ kind = "swing", at = 456 },
		{ kind = "swing", at = 492 },
		{ kind = "snowman", at = 565, lanes = { 2 } },
		{ kind = "snowman", at = 578, lanes = { 1 } },
		{ kind = "snowman", at = 600, lanes = { 3 } },
	},
	air = {
		color = { 218, 234, 252 },
		decay = { 160, 188, 226 },
		density = 0.3,
		haze = 0.5,
		glare = 0.4,
		tint = { 232, 243, 255 },
		clouds = { 0.72, 0.75 },
	},
}
