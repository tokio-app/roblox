--!strict
-- Level 4's look: basalt causeways over a lava sea, spires, and the volcano itself, smoking.

local M = Enum.Material

return {
	floor = { material = M.Basalt, color = Color3.fromRGB(62, 58, 60) },
	rails = false,
	scenery = function(ctx: any)
		local B, rng = ctx.Build, ctx.rng
		local d0, d1 = ctx.entry.d0, ctx.entry.d1
		local low = math.huge
		for _, s in ctx.spans do
			low = math.min(low, s.y0, s.y1)
			if (s.piece.kind or "floor") == "floor" then
				B.fill(s.d0, s.y0, s.d1, s.y1, -20, 20, -40, -3, M.Basalt)
			end
		end
		local sea = low - 26
		B.fill(d0 - 20, sea, d1 + 20, sea, -420, 420, -8, 0, M.CrackedLava)
		for _ = 1, 30 do
			local side = if rng:NextNumber() < 0.5 then -1 else 1
			B.prop("spire", side * rng:NextNumber(30, 160), rng:NextNumber(d0, d1), rng:NextNumber(0.7, 1.8), ctx.parent)
		end
		-- The volcano: stacked rings of basalt, lava in its mouth.
		local x, d = -260, (d0 + d1) / 2
		local y = sea
		for i, r in { 170, 135, 100, 70 } do
			local h = 40 + i * 6
			workspace.Terrain:FillCylinder(CFrame.new(x, y + h / 2, -d), h, r, M.Basalt)
			y += h - 8
		end
		B.ball(x, y + 4, d, 34, M.CrackedLava)
		local vent = B.decor({ Name = "Vent", Size = Vector3.new(8, 2, 8), Transparency = 1, CFrame = CFrame.new(x, y + 30, -d), Parent = ctx.parent })
		local smoke = Instance.new("Smoke")
		smoke.Color = Color3.fromRGB(70, 60, 60)
		smoke.Opacity = 0.35
		smoke.RiseVelocity = 20
		smoke.Size = 40
		smoke.Parent = vent
	end,
}
