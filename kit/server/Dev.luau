--!strict
-- Studio's dev panel, server side: runs sample steps on the player who pressed, through the
-- same parser and queue as Tokio's messages, with no MessagingService. Studio only.

local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local Effects = require(script.Parent.Effects)

local Dev = {}

local function longText(): string
	local text = string.rep("A long chat message from a viewer, to see where it gets cut. ", 4)
	-- Its 200-byte cap falls inside the first rose.
	return string.sub(text, 1, 198) .. "🌹🌹🌹"
end

Dev.TEXTS = {
	short = "Ana sent a Rose",
	emoji = "Ana 🌹 sent 5 Roses 🎉",
	long = longText(),
}

local function children(name: string): { string }
	local list = {}
	local tokio = ServerStorage:FindFirstChild("Tokio")
	local folder = tokio and tokio:FindFirstChild(name)
	if folder then
		for _, c in folder:GetChildren() do
			table.insert(list, c.Name)
		end
	end
	table.sort(list)
	return list
end

type Ctx = {
	events: { [string]: { label: { en: string, es: string } } },
	eventOrder: { string },
	dispatch: (Player, any) -> (),
}

-- Each button: its label and the steps it sends.
local function buttons(ctx: Ctx, text: string): { { key: string, label: string, steps: { any } } }
	local list = {}
	local function add(key: string, label: string, steps: { any })
		table.insert(list, { key = key, label = label, steps = steps })
	end
	for _, m in children("Spawns") do
		add(`spawn:{m}`, `Spawn 3 {m}`, { { type = "spawn", model = m, amount = 3, name = text } })
	end
	for _, t in children("Tools") do
		add(`give:{t}`, `Give {t}`, { { type = "give", tool = t, amount = 1 } })
	end
	add("explosion", "Explosion", { { type = "explosion", kill = false } })
	add("explosion:kill", "Explosion that kills", { { type = "explosion", kill = true } })
	add("launch", "Launch 50 studs", { { type = "launch", height = 50 } })
	local effects = {}
	for e in Effects.DEFS do
		table.insert(effects, e)
	end
	table.sort(effects)
	for _, e in effects do
		add(`effect:{e}`, `Effect {e} 5 s`, { { type = "effect", effect = e, seconds = 5 } })
	end
	add("reset", "Reset", { { type = "reset" } })
	add("heal", "Heal", { { type = "heal" } })
	add("message", "Message", { { type = "message", text = text } })
	for _, id in ctx.eventOrder do
		add(`event:{id}`, `Event: {ctx.events[id].label.en}`, { { type = "event", event = id, text = text } })
	end
	add("unknown", "Unknown step", { { type = "dance" } })
	return list
end

function Dev.start(remotes: Instance, ctx: Ctx)
	if not RunService:IsStudio() then
		return
	end
	local gens: { [Player]: number } = {}
	local count = 0

	local remote = Instance.new("RemoteFunction")
	remote.Name = "Dev"
	remote.OnServerInvoke = function(player: Player, what: any, key: any, textKind: any): any
		local text = Dev.TEXTS[textKind] or Dev.TEXTS.short
		local gen = gens[player] or 0
		if what == "list" then
			local list = {}
			for _, b in buttons(ctx, text) do
				table.insert(list, { key = b.key, label = b.label })
			end
			return list
		elseif what == "stop" then
			gen = DateTime.now().UnixTimestampMillis
			gens[player] = gen
			ctx.dispatch(player, { v = 1, gen = gen, stop = true })
		elseif what == "burst" then
			-- 20 runs of one action, to watch them queue and stop.
			local first = children("Spawns")[1]
			local runs = {}
			for i = 1, 20 do
				count += 1
				local steps = if first
					then { { type = "spawn", model = first, amount = 3, name = `{i}` } }
					else { { type = "message", text = `Run {i}` } }
				runs[i] = { id = `dev-{count}`, action = "dev:burst", steps = steps }
			end
			ctx.dispatch(player, { v = 1, gen = gen, runs = runs })
		elseif what == "run" then
			for _, b in buttons(ctx, text) do
				if b.key == key then
					count += 1
					-- A test action, so its results are kept and printed like a Test from Tokio.
					ctx.dispatch(player, { v = 1, gen = gen, runs = { { id = `dev-{count}`, action = `test:dev-{count}`, steps = b.steps } } })
				end
			end
		end
		return nil
	end
	remote.Parent = remotes
end

return Dev
