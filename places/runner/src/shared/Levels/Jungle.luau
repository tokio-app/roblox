--!strict
-- Level 2: jungle ruins. A stone path up temple steps, pits to hop, logs swinging from temple
-- gates, a boulder rolling down a lane, a causeway and rope bridges over deep pits.

return {
	id = "Jungle",
	name = { en = "Jungle ruins", es = "Ruinas de la selva" },
	pieces = {
		{ len = 60 },
		{ len = 50, rise = 4 }, -- the temple steps
		{ len = 30 },
		{ kind = "gap", len = 8 },
		{ len = 90 },
		{ len = 50, lanes = { 2 } }, -- the causeway
		{ len = 80 }, -- halfway
		{ kind = "gap", len = 9 },
		{ len = 70 },
		{ len = 60, lanes = { 1, 3 }, width = 6 }, -- two rope bridges
		{ len = 64 },
		{ kind = "gap", len = 8, rise = -2 },
		{ len = 50, rise = -4 },
		{ len = 40 }, -- the gate
	},
	things = {
		{ kind = "log", at = 34 },
		{ kind = "ruin", at = 84, lanes = { 1, 3 } },
		{ kind = "ruin", at = 104, lanes = { 2 } },
		{ kind = "swinglog", at = 178 },
		{ kind = "ruin", at = 214, lanes = { 1, 3 } },
		{ kind = "log", at = 304 },
		{ kind = "boulder", at = 342, lanes = { 3 }, len = 22 },
		{ kind = "ruin", at = 410, lanes = { 1 } },
		{ kind = "ruin", at = 422, lanes = { 3 } },
		{ kind = "boulder", at = 402, lanes = { 2 }, len = 40 }, -- rolls from the far end toward you
		{ kind = "swinglog", at = 538 },
		{ kind = "ruin", at = 600, lanes = { 2 } },
		{ kind = "ruin", at = 616, lanes = { 1, 3 } },
	},
	air = { color = { 178, 212, 168 }, decay = { 72, 112, 70 }, density = 0.36, haze = 2.2, glare = 0.1, tint = { 238, 255, 232 } },
}
