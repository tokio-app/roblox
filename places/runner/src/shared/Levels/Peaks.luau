--!strict
-- Level 3: snowy peaks. A climb, icy slides down, swinging axes, snowmen and ice walls.

return {
	id = "Peaks",
	name = { en = "Snowy peaks", es = "Picos nevados" },
	pieces = {
		{ len = 60 },
		{ len = 100, rise = 18 },
		{ len = 40 },
		{ len = 140, rise = -30, ice = true }, -- the first slide
		{ len = 60 },
		{ kind = "gap", len = 8, rise = -2 },
		{ len = 90 },
		{ len = 60, rise = 14 },
		{ len = 120, rise = -22, ice = true },
		{ len = 40 },
		{ kind = "gap", len = 9 },
		{ len = 100, ice = true },
		{ len = 60, rise = 12 },
		{ len = 40 }, -- the gate
	},
	things = {
		{ kind = "snowman", at = 120, lanes = { 2 } },
		{ kind = "snowman", at = 145, lanes = { 1 } },
		{ kind = "snowman", at = 145, lanes = { 3 } },
		{ kind = "icewall", at = 260, lanes = { 1, 3 } },
		{ kind = "icewall", at = 300, lanes = { 2 } },
		{ kind = "swing", at = 430 },
		{ kind = "swing", at = 455 },
		{ kind = "swing", at = 480 },
		{ kind = "snowman", at = 530, lanes = { 1 } },
		{ kind = "icewall", at = 600, lanes = { 2, 3 } },
		{ kind = "icewall", at = 640, lanes = { 1, 2 } },
		{ kind = "swing", at = 755 },
		{ kind = "swing", at = 785 },
		{ kind = "swing", at = 812 },
		{ kind = "snowman", at = 860, lanes = { 2 } },
	},
	air = { color = { 218, 234, 252 }, decay = { 160, 188, 226 }, density = 0.3, haze = 0.5, glare = 0.4, tint = { 232, 243, 255 } },
}
