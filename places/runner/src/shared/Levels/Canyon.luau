--!strict
-- Level 2: a sandstone canyon. Chasms to jump, sliding sand that pushes you sideways, cacti
-- that bounce you back, and a narrow bridge with a hole in it.

return {
	id = "Canyon",
	name = { en = "Desert canyon", es = "Cañón del desierto" },
	pieces = {
		{ len = 60 },
		{ kind = "gap", len = 8 },
		{ len = 80 },
		{ len = 90, drift = 8 }, -- sliding sand
		{ len = 40, rise = 4 },
		{ kind = "gap", len = 9 },
		{ len = 40 },
		{ len = 60, lanes = { 2 }, width = 8 }, -- the bridge
		{ kind = "gap", len = 6 },
		{ len = 60, lanes = { 2 }, width = 8 },
		{ len = 50 },
		{ len = 90, rise = -4, drift = -8 },
		{ kind = "gap", len = 8, rise = -2 },
		{ len = 100 },
		{ len = 60, rise = 6 },
		{ len = 40 }, -- the gate
	},
	things = {
		{ kind = "cactus", at = 100, lanes = { 1 } },
		{ kind = "cactus", at = 118, lanes = { 3 } },
		{ kind = "cactus", at = 136, lanes = { 2 } },
		{ kind = "rocks", at = 180, lanes = { 2 } },
		{ kind = "rocks", at = 215, lanes = { 1, 3 } },
		{ kind = "cactus", at = 478, lanes = { 1 } },
		{ kind = "cactus", at = 478, lanes = { 3 } },
		{ kind = "rocks", at = 540, lanes = { 2 } },
		{ kind = "cactus", at = 630, lanes = { 2 } },
		{ kind = "cactus", at = 650, lanes = { 1 } },
		{ kind = "cactus", at = 670, lanes = { 3 } },
		{ kind = "rocks", at = 690, lanes = { 1, 2 } },
		{ kind = "wall", at = 730, lanes = { 1, 3 } },
	},
	air = { color = { 242, 198, 144 }, decay = { 196, 118, 64 }, density = 0.38, haze = 2.6, glare = 0.8, tint = { 255, 234, 206 } },
}
