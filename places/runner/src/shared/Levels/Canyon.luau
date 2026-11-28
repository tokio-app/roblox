--!strict
-- Level 3: a sandstone canyon. Chasms to jump, sliding sand that pushes you sideways into
-- cacti that bounce you back, and a narrow bridge with a hole in it.

return {
	id = "Canyon",
	name = { en = "Desert canyon", es = "Cañón del desierto" },
	pieces = {
		{ len = 50 },
		{ kind = "gap", len = 8 },
		{ len = 70 },
		{ len = 80, drift = 10 }, -- sliding sand
		{ len = 40, rise = 4 },
		{ kind = "gap", len = 9 },
		{ len = 90 }, -- halfway
		{ len = 40, lanes = { 2 }, width = 8 }, -- the bridge
		{ kind = "gap", len = 6 },
		{ len = 40, lanes = { 2 }, width = 8 },
		{ len = 60 },
		{ len = 80, rise = -4, drift = -10 },
		{ kind = "gap", len = 8, rise = -2 },
		{ len = 50 },
		{ len = 40 }, -- the gate
	},
	things = {
		{ kind = "cactus", at = 30, lanes = { 2 } },
		{ kind = "rocks", at = 80, lanes = { 1, 3 } },
		{ kind = "wall", at = 110, lanes = { 2 } },
		{ kind = "wall", at = 112, lanes = { 1 } },
		{ kind = "cactus", at = 145, lanes = { 1 } },
		{ kind = "cactus", at = 165, lanes = { 3 } },
		{ kind = "cactus", at = 185, lanes = { 2 } },
		{ kind = "wall", at = 215, lanes = { 1, 3 } },
		{ kind = "cactus", at = 278, lanes = { 2 } },
		{ kind = "rocks", at = 280, lanes = { 1 } },
		{ kind = "cactus", at = 328, lanes = { 1 } }, -- into the middle for the bridge
		{ kind = "cactus", at = 328, lanes = { 3 } },
		{ kind = "rocks", at = 455, lanes = { 2 } },
		{ kind = "cactus", at = 455, lanes = { 1 } },
		{ kind = "boulder", at = 436, lanes = { 3 }, len = 34 }, -- rolls down the lane at you
		{ kind = "wall", at = 480, lanes = { 1, 3 } },
		{ kind = "cactus", at = 510, lanes = { 3 } },
		{ kind = "cactus", at = 530, lanes = { 1 } },
		{ kind = "cactus", at = 552, lanes = { 2 } },
		{ kind = "wall", at = 612, lanes = { 2 } },
		{ kind = "cactus", at = 612, lanes = { 1, 3 } },
	},
	air = {
		color = { 242, 206, 160 },
		decay = { 196, 128, 76 },
		density = 0.3,
		haze = 0.9,
		glare = 0.6,
		tint = { 255, 238, 214 },
		clouds = { 0.22, 0.4 },
	},
}
