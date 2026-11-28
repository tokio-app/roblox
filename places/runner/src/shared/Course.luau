--!strict
-- The runner's course as numbers: the lanes, the levels' pieces laid end to end along -Z, and
-- lookups on them. Pure Luau, so the tests run it outside Roblox; the map builds parts and
-- terrain from what `compile` returns.
--
-- Distances: `d` is how far along the run, `d = -z`. Heights: `y` is the top of the running surface.

local Course = {}

-- Modules in Levels/, easiest first.
Course.ORDER = { "Meadow", "Jungle", "Canyon", "Beach", "Peaks", "Candy", "Volcano", "City", "Sky" }
Course.LANES = { -12, 0, 12 } -- each lane's X
Course.LANE_WIDTH = 12
Course.HALF = 18 -- the track's half width
Course.ORIGIN = -30 -- where the first piece starts (behind the start pad)
Course.START = -10 -- the start pad
Course.SPEED = 24 -- the runner's WalkSpeed
Course.JUMP = 7.2 -- its JumpHeight
Course.GRAVITY = 196.2
-- A fall ends in death this far under the course, so the fall shows first. Nothing solid may stand
-- under a gap above it, only water that drowns (a "water" hazard).
Course.DIE = 40
Course.OUT = Course.HALF + 2 -- this far off the center line, past the curbs and rails: death too
-- How tall the things you jump stand over the floor (the map builds them this tall). A jump
-- lifts the feet JUMP studs, so each stays well under it.
Course.TALL = ({
	hurdle = 3,
	wall = 4.5,
	fence = 3.5,
	rocks = 4,
	icewall = 4,
	sweeper = 2.6,
	lava = 0.4,
	log = 3,
	ruin = 4,
	crate = 4,
	wafer = 4,
	cane = 2.6,
	vent = 4,
	pipe = 3,
} :: { [string]: number })
-- A bounce pad's launch: the vertical speed it gives (a jump gives about 53).
Course.BOUNCE = 90

export type Text = { en: string, es: string }

-- A stretch of the run. A floor is solid ground, a gap is nothing (maybe moving platforms),
-- crumble is tiles that fall when stood on.
export type Piece = {
	kind: ("floor" | "gap" | "crumble")?,
	len: number,
	rise: number?,
	lanes: { number }?, -- only these lanes, default all
	width: number?, -- narrower than its lanes, centered on them (a bridge)
	ice: boolean?,
	drift: number?, -- sliding sand: pushes sideways at this speed
	platforms: { Platform }?, -- in a gap
}

export type Platform = { at: number, len: number, axis: "x" | "y", travel: number, period: number, phase: number? }

-- Something on the track, `at` studs from the level's start.
export type Thing = { kind: string, at: number, lanes: { number }?, len: number? }

export type Level = {
	id: string,
	name: Text,
	pieces: { Piece },
	things: { Thing },
	-- The look on the client while in the level: the atmosphere and a tint over the screen, the
	-- terrain clouds' cover and density, and the time of day (Lighting.ClockTime, 14.5 when not given).
	-- `clouds`: Terrain Clouds' cover and density there.
	air: { color: { number }, decay: { number }, density: number, haze: number, glare: number, tint: { number }, clouds: { number }?, clock: number? },
}

export type Span = { d0: number, d1: number, y0: number, y1: number, piece: Piece, level: number }
export type Solid = {
	d0: number,
	d1: number,
	y0: number,
	y1: number,
	x0: number,
	x1: number,
	kind: string, -- "floor", "platform" or "tile"
	piece: Piece,
	platform: Platform?,
	level: number,
}
export type Placed = { thing: Thing, level: number, d: number, y: number, x0: number, x1: number }
export type Spot = { d: number, y: number, mid: boolean? } -- `mid`: halfway through a level, not its gate
export type Layout = {
	levels: { { d0: number, d1: number, level: Level } },
	spans: { Span },
	solids: { Solid },
	things: { Placed },
	checkpoints: { Spot }, -- along the run: every level's middle, and its end but the last one's
	finish: Spot,
	start: Spot,
}

local function all(): { number }
	local l = {}
	for i in Course.LANES do
		l[i] = i
	end
	return l
end

-- The X ranges a set of lanes covers, one per run of neighbouring lanes.
function Course.ranges(lanes: { number }?, width: number?): { { number } }
	local list = table.clone(lanes or all())
	table.sort(list)
	local out: { { number } } = {}
	local half = Course.LANE_WIDTH / 2
	local i = 1
	while i <= #list do
		local j = i
		while j < #list and list[j + 1] == list[j] + 1 do
			j += 1
		end
		local x0, x1 = Course.LANES[list[i]] - half, Course.LANES[list[j]] + half
		if width then
			local c = (x0 + x1) / 2
			x0, x1 = c - width / 2, c + width / 2
		end
		table.insert(out, { x0, x1 })
		i = j + 1
	end
	return out
end

-- Lays the levels end to end from ORIGIN at height 0.
function Course.compile(levels: { Level }): Layout
	local layout: Layout = {
		levels = {},
		spans = {},
		solids = {},
		things = {},
		checkpoints = {},
		finish = { d = 0, y = 0 },
		start = { d = Course.START, y = 0 },
	}
	local d, y = Course.ORIGIN, 0
	for li, level in levels do
		local d0, first = d, #layout.spans + 1
		for _, p in level.pieces do
			local rise = p.rise or 0
			local span: Span = { d0 = d, d1 = d + p.len, y0 = y, y1 = y + rise, piece = p, level = li }
			table.insert(layout.spans, span)
			local function at(dd: number): number
				return span.y0 + (span.y1 - span.y0) * (dd - span.d0) / p.len
			end
			local kind = p.kind or "floor"
			if kind == "floor" then
				for _, r in Course.ranges(p.lanes, p.width) do
					table.insert(layout.solids, {
						d0 = span.d0, d1 = span.d1, y0 = span.y0, y1 = span.y1, x0 = r[1], x1 = r[2],
						kind = "floor", piece = p, level = li,
					})
				end
			elseif kind == "crumble" then
				local tile, step = 8, 10
				local t = span.d0
				while t + tile <= span.d1 + 1e-6 do
					for _, r in Course.ranges(p.lanes, p.width) do
						table.insert(layout.solids, {
							d0 = t, d1 = t + tile, y0 = at(t), y1 = at(t + tile), x0 = r[1], x1 = r[2],
							kind = "tile", piece = p, level = li,
						})
					end
					t += step
				end
			else
				for _, pl in p.platforms or {} do
					local a, b = span.d0 + pl.at, span.d0 + pl.at + pl.len
					local h = (at(a) + at(b)) / 2
					table.insert(layout.solids, {
						d0 = a, d1 = b, y0 = h, y1 = h, x0 = -Course.LANE_WIDTH / 2, x1 = Course.LANE_WIDTH / 2,
						kind = "platform", piece = p, platform = pl, level = li,
					})
				end
			end
			d, y = span.d1, span.y1
		end
		table.insert(layout.levels, { d0 = d0, d1 = d, level = level })
		-- Halfway: the middle of the plain, flat, full-width floor piece nearest the level's middle,
		-- within its middle third (a test holds every level to having one).
		local mid, near = (d0 + d) / 2, (d - d0) / 6
		local half: Spot? = nil
		for i = first, #layout.spans - 1 do -- the last piece is the gate's
			local s = layout.spans[i]
			local p = s.piece
			local plain = (p.kind or "floor") == "floor" and not p.lanes and not p.width and not p.ice and not p.drift
			local c = (s.d0 + s.d1) / 2
			if plain and (p.rise or 0) == 0 and p.len >= 24 and math.abs(c - mid) <= near then
				local spot: Spot = { d = c, y = s.y0, mid = true }
				near, half = math.abs(c - mid), spot
			end
		end
		if half then
			table.insert(layout.checkpoints, half)
		end
		-- The gate stands in the middle of the level's last piece.
		local last = layout.spans[#layout.spans]
		local gate: Spot = { d = (last.d0 + last.d1) / 2, y = (last.y0 + last.y1) / 2 }
		if li < #levels then
			table.insert(layout.checkpoints, gate)
		else
			layout.finish = gate
		end
	end
	for li, entry in layout.levels do
		for _, thing in entry.level.things do
			local td = entry.d0 + thing.at
			for _, r in Course.ranges(thing.lanes) do
				table.insert(layout.things, { thing = thing, level = li, d = td, y = Course.surface(layout, td), x0 = r[1], x1 = r[2] })
			end
		end
	end
	return layout
end

-- The course's height at `d` (gaps included, as the line between their two sides).
function Course.surface(layout: Layout, d: number): number
	local spans = layout.spans
	if d <= spans[1].d0 then
		return spans[1].y0
	end
	for _, s in spans do
		if d <= s.d1 then
			return s.y0 + (s.y1 - s.y0) * (d - s.d0) / (s.d1 - s.d0)
		end
	end
	return spans[#spans].y1
end

-- Which level `d` is in: before the course is level 1, after it the last.
function Course.levelAt(layout: Layout, d: number): number
	for i, l in layout.levels do
		if d < l.d1 then
			return i
		end
	end
	return #layout.levels
end

-- The lane (its index) nearest to `x`.
function Course.lane(x: number): number
	local best, distance = 1, math.huge
	for i, laneX in Course.LANES do
		if math.abs(x - laneX) < distance then
			best, distance = i, math.abs(x - laneX)
		end
	end
	return best
end

-- How far a jump at full speed carries before it comes down to `rise` above where it left.
function Course.reach(rise: number): number
	local v = math.sqrt(2 * Course.GRAVITY * Course.JUMP)
	local under = v * v - 2 * Course.GRAVITY * rise
	if under < 0 then
		return 0
	end
	return Course.SPEED * (v + math.sqrt(under)) / Course.GRAVITY
end

-- Where a wall goes: the lane the runner is in, `ahead` studs on.
Course.WALL_AHEAD = { 50, 44, 56, 38, 62 } -- tried in order until one has ground under it
function Course.wallSpot(x: number, d: number, ahead: number): (number, number)
	return Course.LANES[Course.lane(x)], d + ahead
end

-- The center height of something `height` tall standing on `ground`, or `lift` above it to drop.
function Course.standY(ground: number, height: number, lift: number?): number
	return ground + height / 2 + (lift or 0)
end

return Course
