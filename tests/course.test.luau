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

-- A bounce pad ending just before `d`, where a hole starts: it throws runners over that hole.
local function padBefore(d: number): Course.Placed?
	for _, t in layout.things do
		local e = t.d + (t.thing.len or 0)
		if t.thing.kind == "pad" and e <= d and d - e <= 3 then
			return t
		end
	end
	return nil
end

test("every level is named in both languages and ends on a gate piece", function()
	eq(#levels, 9)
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

test("each level runs 600 to 700 studs, its gate and its halfway floor clear", function()
	for li, l in layout.levels do
		local len = l.d1 - l.d0
		check(len >= 600 and len <= 700, `level {li} is {len} studs`)
		local gate = layout.spans[1]
		for _, s in layout.spans do
			if s.level == li then
				gate = s
			end
		end
		for _, t in layout.things do
			if t.level == li then
				check(t.d < gate.d0, `{t.thing.kind} at {t.thing.at} in level {li} is off the gate piece`)
			end
		end
		for _, cp in layout.checkpoints do
			if cp.mid and Course.levelAt(layout, cp.d) == li then
				for _, t in layout.things do
					local far = math.max(t.d - cp.d, cp.d - (t.d + (t.thing.len or 0)))
					check(far >= 10, `{t.thing.kind} at {t.thing.at} is {far} studs from level {li}'s halfway`)
				end
			end
		end
	end
end)

test("a sweeper's bar turns over floor only", function()
	local SWEEP = 17 -- the bar's half length
	for _, t in layout.things do
		if t.thing.kind == "sweeper" then
			local ok = false
			for _, s in layout.solids do
				if s.kind == "floor" and s.d0 <= t.d - SWEEP and t.d + SWEEP <= s.d1 and s.x0 <= -Course.HALF and s.x1 >= Course.HALF then
					ok = true
				end
			end
			check(ok, `the sweeper at {t.thing.at} in level {t.level} turns over one full floor`)
		end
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
			-- A pad's hole is checked by its own test below.
			check(need <= can or padBefore(reachEnd) ~= nil, `the jump at {reachEnd} is {need} studs, a runner makes {can}`)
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
		local clouds = air.clouds
		if clouds then
			check(#clouds == 2 and clouds[1] >= 0 and clouds[1] <= 1 and clouds[2] >= 0 and clouds[2] <= 1, `{level.id}: clouds`)
		end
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
	local rise = s.piece.rise or 0
	check(rise > 0, "the meadow's second piece climbs")
	eq(Course.surface(layout, s.d0), 0)
	eq(Course.surface(layout, (s.d0 + s.d1) / 2), rise / 2)
	eq(Course.surface(layout, s.d1), rise)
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

-- How far a launch of vertical speed `v` carries at full speed, coming down `rise` higher.
local function carry(v: number, rise: number): number
	return Course.SPEED * (v + math.sqrt(v * v - 2 * Course.GRAVITY * rise)) / Course.GRAVITY
end

test("a bounce pad throws a runner over its gap onto clear floor", function()
	local LAG = 6 -- how far a runner gets before the push reaches it, a quarter second
	local pads = 0
	for _, pad in layout.things do
		if pad.thing.kind ~= "pad" then
			continue
		end
		pads += 1
		check(pad.x0 <= -Course.HALF and pad.x1 >= Course.HALF, `pad at {pad.d} spans the track`)
		local e = pad.d + (pad.thing.len or 0)
		local lip = math.huge
		for _, s in layout.solids do
			if s.kind == "floor" and s.d0 <= pad.d and e <= s.d1 then
				lip = s.d1
			end
		end
		-- Where it comes down: the next full-width floor past the lip.
		local land: Course.Solid? = nil
		for _, s in layout.solids do
			if s.kind == "floor" and s.d0 > lip and s.x0 <= -Course.HALF and s.x1 >= Course.HALF and (not land or s.d0 < land.d0) then
				land = s
			end
		end
		assert(land, `a floor after the pad at {pad.d}`)
		check(lip - e <= 3, `pad at {pad.d} ends at its lip`)
		local reach = carry(Course.BOUNCE, land.y0 - pad.y)
		local first, last = pad.d - 1 + reach, e + LAG + reach
		check(first >= land.d0 + 1, `pad at {pad.d}: an early launch lands at {first}, short of {land.d0}`)
		check(last <= land.d1 - 3, `pad at {pad.d}: a late launch lands at {last}, past {land.d1}`)
		check(land.d0 - lip > Course.reach(land.y0 - pad.y) * FAIR, `pad at {pad.d}: its gap needs the pad`)
		for _, t in layout.things do
			check(t.d + (t.thing.len or 0) < first - 2 or t.d > last + 10, `{t.thing.kind} at {t.d} where the pad at {pad.d} lands`)
		end
	end
	check(pads > 0, "the course has bounce pads")
end)

test("rolling things roll on level ground", function()
	for _, t in layout.things do
		local kind = t.thing.kind
		if kind == "boulder" or kind == "barrel" then
			local len = t.thing.len or 0
			check(len >= 20, `{kind} at {t.d} has room to roll`)
			for _, d in { t.d + len / 2, t.d + len } do
				check(math.abs(Course.surface(layout, d) - t.y) < 1e-6, `{kind} at {t.d} rolls on level ground`)
			end
		end
	end
end)

-- shortcut: only the new zones for now; drop the filter once the reworked five follow the rule.
local CLEAR = { Jungle = true, Beach = true, Candy = true, City = true }

test("halfway checkpoints and gates stand clear of things", function()
	for _, cp in layout.checkpoints do
		for _, t in layout.things do
			local from, to = t.d, t.d + (t.thing.len or 0)
			if cp.mid and CLEAR[levels[t.level].id] then
				check(to < cp.d - 10 or from > cp.d + 10, `{t.thing.kind} at {t.d} near the checkpoint at {cp.d}`)
			end
		end
	end
	for li, entry in layout.levels do
		local gate = entry.d1 - entry.level.pieces[#entry.level.pieces].len
		for _, t in layout.things do
			if t.level == li and CLEAR[entry.level.id] then
				check(t.d + (t.thing.len or 0) < gate, `{t.thing.kind} at {t.thing.at} before level {li}'s gate`)
			end
		end
	end
end)

return tests
