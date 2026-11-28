--!strict
-- Level 4's look: a causeway of basalt tiles over a glowing lava sea, crusts and spires in it,
-- embers rising, and the volcano itself, smoking, lava running down its side.

local M = Enum.Material

local WIDE = 440 -- the sea's half width
local LAVA = Color3.fromRGB(240, 84, 14)
local GLOW = Color3.fromRGB(255, 110, 40)

return {
	floor = {
		material = M.Basalt,
		color = Color3.fromRGB(96, 88, 86),
		line = Color3.fromRGB(128, 120, 118),
		edge = { material = M.Basalt, color = Color3.fromRGB(40, 36, 38) },
	},
	rails = false,
	scenery = function(ctx: any)
		local B, rng = ctx.Build, ctx.rng
		local d0, d1 = ctx.entry.d0, ctx.entry.d1
		local function side(): number
			return if rng:NextNumber() < 0.5 then -1 else 1
		end
		local low = math.huge
		for _, s in ctx.spans do
			low = math.min(low, s.y0, s.y1)
			if (s.piece.kind or "floor") == "floor" then
				-- The causeway, drawn level with the path and down into the sea.
				B.fill(s.d0, s.y0, s.d1, s.y1, -26, 26, -60, -2, M.Basalt)
			end
		end
		-- The sea: Neon, so it glows. Falling in goes under the course's fall line first.
		local sea = low - 10
		local mid = (d0 + d1) / 2
		B.decor({
			Name = "LavaSea",
			Size = Vector3.new(WIDE * 2, 1, d1 - d0 + 30),
			CFrame = CFrame.new(0, sea, -(mid - 15)),
			Material = Enum.Material.Neon,
			Color = LAVA,
			Parent = ctx.parent,
		})
		-- A few lights along the causeway, so the lava lights it from below.
		for i = 0, 5 do
			local light = B.decor({
				Name = "Glow",
				Size = Vector3.one,
				Transparency = 1,
				CFrame = CFrame.new((if i % 2 == 0 then -1 else 1) * 34, sea + 6, -(d0 + (d1 - d0) * (i + 0.5) / 6)),
				Parent = ctx.parent,
			})
			local p = Instance.new("PointLight")
			p.Color = GLOW
			p.Range = 60
			p.Brightness = 3
			p.Parent = light
		end
		-- Embers rising off the sea by the causeway (the emitter's own texture).
		for i = 0, 2 do
			local area = B.decor({
				Name = "Embers",
				Size = Vector3.new(140, 1, (d1 - d0) / 3),
				Transparency = 1,
				CFrame = CFrame.new(0, sea + 1, -(d0 + (d1 - d0) * (i + 0.5) / 3)),
				Parent = ctx.parent,
			})
			local e = Instance.new("ParticleEmitter")
			e.Shape = Enum.ParticleEmitterShape.Box
			e.EmissionDirection = Enum.NormalId.Top
			e.Rate = 30
			e.Lifetime = NumberRange.new(4, 7)
			e.Speed = NumberRange.new(4, 9)
			e.SpreadAngle = Vector2.new(20, 20)
			e.LightEmission = 1
			e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 0) })
			e.Color = ColorSequence.new(Color3.fromRGB(255, 200, 80), Color3.fromRGB(255, 80, 20))
			e.Parent = area
		end
		-- Crusts of basalt in the sea, some with a spire.
		for _ = 1, 40 do
			local r = rng:NextNumber(8, 40)
			local x, d = side() * rng:NextNumber(40 + r * 0.6, WIDE - r), rng:NextNumber(d0 - 30, d1 + 30)
			B.mound(x, sea - 2, d, r, M.Basalt)
			if rng:NextNumber() < 0.4 then
				B.propAt("spire", x, sea + r * 0.3, d, rng:NextNumber(0.8, 1.8), ctx.parent)
			end
		end
		-- The volcano: rings of basalt narrowing up to a crater of lava, two flows down its side.
		local x, d = -260, mid
		local y = sea - 20
		for i = 0, 8 do
			workspace.Terrain:FillCylinder(CFrame.new(x, y + 8, -d), 16, 175 - i * 15, M.Basalt)
			y += 14
		end
		workspace.Terrain:FillBall(Vector3.new(x, y + 20, -d), 44, M.Air)
		local pool = B.decor({
			Name = "Crater",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(2, 76, 76),
			CFrame = CFrame.new(x, y - 8, -d) * CFrame.Angles(0, 0, math.rad(90)),
			Material = Enum.Material.Neon,
			Color = LAVA,
			Parent = ctx.parent,
		})
		local light = Instance.new("PointLight")
		light.Color = GLOW
		light.Range = 60
		light.Brightness = 4
		light.Parent = pool
		for _, a in { -0.3, 0.22 } do
			local top = Vector3.new(x + 46 * math.cos(a), y - 4, -d + 46 * math.sin(a))
			local foot = Vector3.new(x + 184 * math.cos(a), sea + 1, -d + 184 * math.sin(a))
			B.decor({
				Name = "Flow",
				Size = Vector3.new(10, 3, (foot - top).Magnitude),
				CFrame = CFrame.lookAt((top + foot) / 2, foot) * CFrame.new(0, 5, 0),
				Material = Enum.Material.Neon,
				Color = LAVA,
				Parent = ctx.parent,
			})
		end
		local vent = B.decor({ Name = "Vent", Size = Vector3.new(8, 2, 8), Transparency = 1, CFrame = CFrame.new(x, y + 30, -d), Parent = ctx.parent })
		local smoke = Instance.new("Smoke")
		smoke.Color = Color3.fromRGB(70, 60, 60)
		smoke.Opacity = 0.35
		smoke.RiseVelocity = 20
		smoke.Size = 40
		smoke.Parent = vent
	end,
}
