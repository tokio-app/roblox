--!strict
-- Level 4: a pirate beach. Docks over the sea with gaps to jump (the water drowns you),
-- barrels rolling down the lanes, crates, cannonballs across the docks and plank bridges.

return {
	id = "Beach",
	name = { en = "Pirate beach", es = "Playa pirata" },
	pieces = {
		{ len = 70 },
		{ kind = "gap", len = 9 },
		{ len = 80 },
		{ kind = "gap", len = 10 },
		{ len = 36 },
		{ len = 60, lanes = { 1, 3 }, width = 6 }, -- two plank bridges
		{ len = 86 }, -- halfway
		{ kind = "gap", len = 9 },
		{ len = 80 },
		{ kind = "gap", len = 10 },
		{ len = 56 },
		{ len = 56, lanes = { 2 }, width = 6 }, -- one plank bridge
		{ len = 64 },
		{ len = 40 }, -- the gate
	},
	things = {
		{ kind = "barrel", at = 18, lanes = { 3 }, len = 40 },
		{ kind = "crate", at = 40, lanes = { 2 } },
		{ kind = "barrel", at = 100, lanes = { 1 }, len = 48 },
		{ kind = "crate", at = 118, lanes = { 3 } },
		{ kind = "crate", at = 132, lanes = { 2 } },
		{ kind = "crate", at = 286, lanes = { 1, 3 } },
		{ kind = "cannon", at = 330 },
		{ kind = "barrel", at = 372, lanes = { 3 }, len = 58 },
		{ kind = "barrel", at = 382, lanes = { 1 }, len = 52 },
		{ kind = "crate", at = 406, lanes = { 2 } },
		{ kind = "cannon", at = 480 },
		{ kind = "crate", at = 586, lanes = { 1, 3 } },
		{ kind = "barrel", at = 600, lanes = { 2 }, len = 22 },
	},
	air = { color = { 214, 236, 246 }, decay = { 116, 168, 212 }, density = 0.22, haze = 1, glare = 0.6, tint = { 250, 252, 255 } },
}
