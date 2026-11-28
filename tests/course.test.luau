--!strict
local helper = require("./helper")
local Course = require("../places/runner/src/shared/Course")

local tests, test = helper.suite()
local eq = helper.eq

local levels: { Course.Level } = {}
for _, id in Course.ORDER do
	local level: Course.Level = (require :: any)("../places/runner/src/shared/Levels/" .. id)
	table.insert(levels, level)
end
local layout = Course.compile(levels)

-- A jump this share of the full reach at most, so a slightly late press still makes it.
local FAIR = 0.8

local function check(ok: boolean, what: string)
	if not ok then
		error(what, 2)
	end
end

test("every level is named in both languages and ends on a gate piece", function()
	eq(#levels, 5)
	for i, level in levels do
		eq(level.id, Course.ORDER[i])
		check(level.name.en ~= "" and level.name.es ~= "", `{level.id}: a name in en and es`)
		local last = level.pieces[#level.pieces]
		check((last.kind or "floor") == "floor" and last.len >= 30 and last.lanes == nil, `{level.id}: ends on a full floor`)
	end
end)

test("levels run on end to end, each 30 to 60 s at full speed", function()
	for i, l in layout.levels do
		if i > 1 then
			eq(l.d0, layout.levels[i - 1].d1, `level {i} start`)
		end
		local seconds = (l.d1 - l.d0) / Course.SPEED
		check(seconds >= 25 and seconds <= 60, `level {i} takes {seconds} s`)
	end
end)

test("checkpoints go along the run: one halfway through every level, one at every gate", function()
	local last = Course.START
	local halves, gates = {}, 0
	for i, cp in layout.checkpoints do
		check(cp.d > last, `checkpoint {i} after the one before`)
		last = cp.d
		local level = Course.levelAt(layout, cp.d)
		if cp.mid then
			check(halves[level] == nil, `one halfway checkpoint in level {level}`)
			halves[level] = true
		else
			gates += 1
			eq(level, gates, `gate {gates} ends level {gates}`)
		end
	end
	for li = 1, #levels do
		check(halves[li] == true, `level {li} has a halfway checkpoint`)
	end
	eq(gates, #levels - 1)
	check(layout.finish.d > last, "the finish after the last checkpoint")
	eq(Course.levelAt(layout, layout.finish.d), #levels)
end)

test("the start, checkpoints and finish stand on full-width floor", function()
	local spots = { layout.start, layout.finish }
	for _, cp in layout.checkpoints do
		table.insert(spots, cp)
	end
	for _, spot in spots do
		local ok = false
		for _, s in layout.solids do
			if s.kind == "floor" and s.d0 <= spot.d and spot.d <= s.d1 and s.x0 <= -Course.HALF and s.x1 >= Course.HALF then
				ok = true
				eq(math.abs(Course.surface(layout, spot.d) - spot.y) < 1e-6, true, `height at {spot.d}`)
			end
		end
		check(ok, `floor under {spot.d}`)
	end
end)

test("everything on the track stays within the lanes", function()
	for _, s in layout.solids do
		local travel = if s.platform and s.platform.axis == "x" then s.platform.travel else 0
		check(s.x0 - travel >= -Course.HALF - 1e-6 and s.x1 + travel <= Course.HALF + 1e-6, `solid at {s.d0} in the lanes`)
		check(s.d1 > s.d0, `solid at {s.d0} has length`)
	end
	for _, t in layout.things do
		check(t.x0 >= -Course.HALF and t.x1 <= Course.HALF, `{t.thing.kind} at {t.d} in the lanes`)
	end
end)

test("every thing on the track stands on a floor", function()
	for _, t in layout.things do
		local from, to = t.d, t.d + (t.thing.len or 0)
		local ok = false
		for _, s in layout.solids do
			if s.kind == "floor" and s.d0 <= from and to <= s.d1 and s.x0 <= t.x0 + 1e-6 and t.x1 <= s.x1 + 1e-6 then
				ok = true
			end
		end
		check(ok, `{t.thing.kind} at {t.thing.at} in level {t.level} stands on a floor`)
	end
end)

test("every jump fits a runner's jump at full speed", function()
	-- The holes in the run: stretches no solid covers, across all lanes.
	local solids = table.clone(layout.solids)
	table.sort(solids, function(a: Course.Solid, b: Course.Solid): boolean
		return a.d0 < b.d0
	end)
	local reachEnd, endY = solids[1].d1, solids[1].y1
	local jumps = 0
	for i = 2, #solids do
		local s = solids[i]
		if s.d0 > reachEnd + 1e-6 then
			jumps += 1
			local top = s.y0 + (if s.platform and s.platform.axis == "y" then s.platform.travel else 0)
			local need, can = s.d0 - reachEnd, Course.reach(top - endY) * FAIR
			check(need <= can, `the jump at {reachEnd} is {need} studs, a runner makes {can}`)
		end
		if s.d1 >= reachEnd then
			reachEnd, endY = s.d1, s.y1
		end
	end
	check(jumps >= 15, "the course has its jumps")
	check(reachEnd >= layout.finish.d, "solid ground to the finish")
end)

test("everything to jump over clears with room under a runner's jump", function()
	for _, t in layout.things do
		local tall = Course.TALL[t.thing.kind]
		if tall then
			check(tall <= Course.JUMP - 2.5, `{t.thing.kind} is {tall} studs tall`)
		end
	end
	check(Course.TALL.wall >= 4 and Course.TALL.hurdle >= 2.5, "big enough to read on a stream")
end)

test("every level has its own air", function()
	for _, level in levels do
		local air = level.air
		check(#air.color == 3 and #air.decay == 3 and #air.tint == 3, `{level.id}: colors`)
		check(air.density > 0 and air.density < 0.6, `{level.id}: density {air.density}`)
		check(air.haze >= 0 and air.haze <= 10 and air.glare >= 0 and air.glare <= 10, `{level.id}: haze and glare`)
	end
end)

test("level lookup by distance", function()
	eq(Course.levelAt(layout, -1000), 1)
	eq(Course.levelAt(layout, 0), 1)
	for i, l in layout.levels do
		eq(Course.levelAt(layout, l.d0), i, `start of {i}`)
		eq(Course.levelAt(layout, l.d1 - 0.01), i, `end of {i}`)
	end
	eq(Course.levelAt(layout, 1e6), #levels)
end)

test("surface follows the slopes and bridges the gaps", function()
	local s = layout.spans[2] -- meadow's first climb
	eq(Course.surface(layout, s.d0), 0)
	eq(Course.surface(layout, (s.d0 + s.d1) / 2), 3)
	eq(Course.surface(layout, s.d1), 6)
	eq(Course.surface(layout, -1e6), 0)
end)

test("lanes and their ranges", function()
	eq(Course.lane(-30), 1)
	eq(Course.lane(-5), 2)
	eq(Course.lane(7), 3)
	eq(Course.ranges(nil), { { -18, 18 } })
	eq(Course.ranges({ 3, 1 }), { { -18, -6 }, { 6, 18 } })
	eq(Course.ranges({ 2 }, 8), { { -4, 4 } })
end)

test("a jump goes further downhill than up", function()
	local flat = Course.reach(0)
	check(flat > 12 and flat < 14, `flat reach {flat}`)
	check(Course.reach(-3) > flat and Course.reach(3) < flat, "slopes change the reach")
	eq(Course.reach(Course.JUMP + 1), 0)
end)

test("walls and spawns land on the ground ahead", function()
	local x, d = Course.wallSpot(-9, 100, 50)
	eq({ x, d }, { -12, 150 })
	eq((Course.wallSpot(2, 0, 44)), 0)
	eq(Course.standY(10, 5), 12.5)
	eq(Course.standY(10, 3, 1), 12.5)
end)

return tests
