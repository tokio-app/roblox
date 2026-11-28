--!strict
-- Level 4: a volcano. Basalt over a lava sea, sweeper bars to jump, tiles that crumble under
-- you, and lava pools on the path. Lava sends you back to the checkpoint.

return {
	id = "Volcano",
	name = { en = "Volcano", es = "Volcán" },
	pieces = {
		{ len = 60 },
		{ kind = "gap", len = 8 },
		{ len = 80 },
		{ kind = "crumble", len = 58 },
		{ len = 80 },
		{ len = 100 },
		{ kind = "gap", len = 9, rise = 2 },
		{ len = 80 },
		{ kind = "crumble", len = 68 },
		{ len = 60, rise = 6 },
		{ len = 90 },
		{ kind = "gap", len = 8 },
		{ len = 40 }, -- the gate
	},
	things = {
		{ kind = "rocks", at = 32, lanes = { 2 } },
		{ kind = "lava", at = 82, lanes = { 1, 3 }, len = 12 },
		{ kind = "sweeper", at = 108 },
		{ kind = "lava", at = 300, lanes = { 2 }, len = 30 },
		{ kind = "lava", at = 345, lanes = { 1, 3 }, len = 14 },
		{ kind = "sweeper", at = 437 },
		{ kind = "rocks", at = 600, lanes = { 2 } },
		{ kind = "lava", at = 625, lanes = { 1 }, len = 16 },
		{ kind = "lava", at = 625, lanes = { 3 }, len = 16 },
		{ kind = "sweeper", at = 665 },
	},
	air = { color = { 138, 62, 46 }, decay = { 222, 72, 30 }, density = 0.46, haze = 3, glare = 0.2, tint = { 255, 226, 210 } },
}
