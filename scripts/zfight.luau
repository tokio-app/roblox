--!nonstrict
-- Finds parts that flicker (z-fighting): faces of two visible parts of different colour or material
-- that lie in one plane (within 0.03 studs, measured locally) and overlap. Run it in a playtest's
-- server, after the map is built (Studio's MCP execute_luau on the Server data model, or the
-- command bar while playing). It checks blocks and cylinder caps, skips faces turned down (the
-- camera is above), and prints each pair of part names with a count and a position.

local CELL, TOL, MIN = 32, 0.03, 0.02
local cells, faces, count = {}, {}, 0

local function addFace(p, n, c, u, v, hu, hv)
	if n.Y < -0.5 then
		return
	end
	local f = { p = p, n = n, c = c, u = u, v = v, hu = hu, hv = hv }
	table.insert(faces, f)
	local ext = Vector3.new(
		math.abs(u.X) * hu + math.abs(v.X) * hv,
		math.abs(u.Y) * hu + math.abs(v.Y) * hv,
		math.abs(u.Z) * hu + math.abs(v.Z) * hv
	)
	local lo, hi = (c - ext) / CELL, (c + ext) / CELL
	for x = math.floor(lo.X), math.floor(hi.X) do
		for y = math.floor(lo.Y), math.floor(hi.Y) do
			for z = math.floor(lo.Z), math.floor(hi.Z) do
				local key = x .. "," .. y .. "," .. z
				cells[key] = cells[key] or {}
				table.insert(cells[key], f)
			end
		end
	end
end

-- Two rectangles in one plane overlap by more than MIN on every separating axis.
local function overlap(a, b)
	for _, ax in { a.u, a.v, b.u, b.v } do
		local ea = math.abs(a.u:Dot(ax)) * a.hu + math.abs(a.v:Dot(ax)) * a.hv
		local eb = math.abs(b.u:Dot(ax)) * b.hu + math.abs(b.v:Dot(ax)) * b.hv
		if math.abs((b.c - a.c):Dot(ax)) > ea + eb - MIN then
			return false
		end
	end
	return true
end

local function differ(a, b)
	local dc = (a.Color.R - b.Color.R) ^ 2 + (a.Color.G - b.Color.G) ^ 2 + (a.Color.B - b.Color.B) ^ 2
	return a.Material ~= b.Material or dc > 0.002
end

for _, p in workspace.Track:GetDescendants() do
	if p:IsA("BasePart") and p.Transparency < 0.98 then
		count += 1
		local cf, s = p.CFrame, p.Size
		if p.ClassName == "Part" and p.Shape == Enum.PartType.Block then
			for _, a in {
				{ cf.XVector, s.X, cf.YVector, s.Y, cf.ZVector, s.Z },
				{ cf.YVector, s.Y, cf.XVector, s.X, cf.ZVector, s.Z },
				{ cf.ZVector, s.Z, cf.XVector, s.X, cf.YVector, s.Y },
			} do
				for _, sign in { 1, -1 } do
					local n = a[1] * sign
					addFace(p, n, cf.Position + n * (a[2] / 2), a[3], a[5], a[4] / 2, a[6] / 2)
				end
			end
		elseif p.ClassName == "Part" and p.Shape == Enum.PartType.Cylinder then
			for _, sign in { 1, -1 } do
				local n = cf.XVector * sign
				local r = math.min(s.Y, s.Z) / 2 * 0.7
				addFace(p, n, cf.Position + n * (s.X / 2), cf.YVector, cf.ZVector, r, r)
			end
		end
		if count % 500 == 0 then
			task.wait()
		end
	end
end

local kinds, at, seen = {}, {}, {}
local checked = 0
for _, list in cells do
	for i = 1, #list do
		local f = list[i]
		for j = i + 1, #list do
			local g = list[j]
			if f.p ~= g.p and f.n:Dot(g.n) > 0.9995 and math.abs(f.n:Dot(g.c - f.c)) < TOL and differ(f.p, g.p) and overlap(f, g) then
				local a, b = f.p, g.p
				seen[a] = seen[a] or {}
				if not seen[a][b] then
					seen[a][b] = true
					seen[b] = seen[b] or {}
					seen[b][a] = true
					local la, lb = a.Parent.Name .. "/" .. a.Name, b.Parent.Name .. "/" .. b.Name
					local kind = if la < lb then la .. " + " .. lb else lb .. " + " .. la
					kinds[kind] = (kinds[kind] or 0) + 1
					at[kind] = at[kind] or string.format("%.1f, %.1f, %.1f", a.Position.X, a.Position.Y, a.Position.Z)
				end
			end
		end
		checked += 1
		if checked % 3000 == 0 then
			task.wait()
		end
	end
end

local out = { string.format("%d visible parts, %d faces; pairs that flicker:", count, #faces) }
for kind, k in kinds do
	table.insert(out, string.format("%4d  %s  (e.g. at %s)", k, kind, at[kind]))
end
if #out == 1 then
	table.insert(out, "none")
end
return table.concat(out, "\n")
