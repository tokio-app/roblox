--!strict
-- Tokio's kit: what a place requires to take LIVE events from Tokio (PROTOCOL.md).
--
--   local Tokio = require(game:GetService("ServerScriptService").Tokio)
--   Tokio.configure({ name = "Runner", spawnAhead = 40 })
--   Tokio.event("wall", { en = "Wall ahead", es = "Muro adelante" }, function(player, text) end)
--   Tokio.start()

local HttpService = game:GetService("HttpService")
local MemoryStoreService = game:GetService("MemoryStoreService")
local MessagingService = game:GetService("MessagingService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local Dev = require(script.Dev)
local Effects = require(script.Effects)
local Pairing = require(script.Pairing)
local Play = require(script.core.Play)
local Protocol = require(script.core.Protocol)
local Queue = require(script.core.Queue)
local Steps = require(script.Steps)

local Tokio = {}

Tokio.VERSION = "0.1.0"

local HEARTBEAT_EVERY = 10
local HEARTBEAT_EXPIRY = 30
-- Tokio says hello at least once a minute while it's connected (PROTOCOL.md, "Hello"): after this
-- long without a message from it, the player sees the pairing panel again.
local LINK_TTL = 150
local PLACES_EVERY = 600
local PLACES_EXPIRY = 45 * 24 * 3600 -- MemoryStore's longest: Tokio lists a game's names while nobody plays it
local MAX_LISTED = { models = 100, tools = 100, events = 50 }

export type Config = {
	-- The place's name in Tokio's logs.
	name: string?,
	-- How far ahead of the player models spawn, in studs.
	spawnAhead: number?,
	-- Which way "ahead" is, like a runner's track. Without it, the way the character faces.
	aheadDirection: Vector3?,
	-- Seconds before a spawned model goes away.
	spawnLifetime: number?,
	-- Gives each spawned copy its part in the place, once it's placed: the target player, the
	-- copy (in Workspace, its name maybe a viewer's) and its model's name.
	onSpawn: ((player: Player, copy: Instance, model: string) -> ())?,
}

local config = {
	name = "Tokio game",
	spawnAhead = 8,
	aheadDirection = nil :: Vector3?,
	spawnLifetime = 60,
	onSpawn = nil :: ((Player, Instance, string) -> ())?,
}
local events: { [string]: { label: { en: string, es: string }, handler: (Player, string) -> (), text: boolean } } = {}
local eventOrder: { string } = {}
local started = false

type Session = {
	player: Player,
	key: string,
	queue: Queue.Queue,
	results: { Play.Entry },
	connection: RBXScriptConnection?,
	closed: boolean,
	writing: boolean,
	again: boolean,
	failing: boolean,
	heard: number, -- os.clock() of Tokio's last message
	linked: boolean,
}
local sessions: { [Player]: Session } = {}

local function chars(s: any): number?
	return if type(s) == "string" then utf8.len(s) else nil
end

function Tokio.configure(options: Config)
	assert(not started, "Tokio.configure must come before Tokio.start")
	for k, v in options :: any do
		assert(k == "name" or k == "spawnAhead" or k == "aheadDirection" or k == "spawnLifetime" or k == "onSpawn", `unknown option {k}`)
		;(config :: any)[k] = v
	end
end

-- Registers one of the place's own events. `handler` gets the target player and the step's
-- text, already filtered ("" when there's none or the filter failed). A handler that takes no
-- text (one parameter) tells Tokio the event ignores it: its actions get no text box.
function Tokio.event(id: string, label: { en: string, es: string }, handler: (player: Player, text: string) -> ())
	local n = chars(id)
	assert(n and n >= 1 and n <= 40, "an event id has 1 to 40 characters")
	for _, lang in { "en", "es" } do
		local l = chars((label :: any)[lang])
		assert(l and l >= 1 and l <= 60, `event {id}: label.{lang} has 1 to 60 characters`)
	end
	assert(type(handler) == "function", `event {id}: handler is not a function`)
	if not events[id] then
		assert(#eventOrder < MAX_LISTED.events, "a place has at most 50 events")
		table.insert(eventOrder, id)
	end
	local params, vararg = debug.info(handler, "a")
	events[id] = { label = { en = label.en, es = label.es }, handler = handler, text = params >= 2 or vararg }
end

-- Starts a timed effect on the player's character: a built-in one (`speed`, `freeze`...) or the
-- place's own, given its `def` (e.g. `{ walk = 0.5 }`).
function Tokio.effect(player: Player, name: string, seconds: number, def: Effects.Def?): boolean
	local character = player.Character
	return character ~= nil and Effects.start(character, name, seconds, def)
end

local remotes: Instance
local context: Steps.Context
local linkedRemote: RemoteEvent

-- The top of the ground under `position` (the way spawns land), nil over a gap.
Tokio.ground = Steps.ground

-- Pushes the player's character by `velocity` (Y replaces its vertical speed): the client owns
-- its physics, so a place's knockbacks go through here. Only after Tokio.start.
function Tokio.push(player: Player, velocity: Vector3)
	context.push:FireClient(player, velocity)
end

local heartbeatMap = MemoryStoreService:GetSortedMap("tokio")
local placesMap = MemoryStoreService:GetSortedMap("tokio-places")

local function heartbeat(session: Session)
	if session.closed then
		return
	end
	if session.writing then
		session.again = true
		return
	end
	session.writing = true
	repeat
		session.again = false
		local ok, err = pcall(function()
			heartbeatMap:SetAsync(session.key, { v = 1, place = game.PlaceId, results = session.results }, HEARTBEAT_EXPIRY)
		end)
		if not ok and not session.failing then
			warn(`[Tokio] heartbeat for {session.key} not saved: {err}`)
		end
		session.failing = not ok
	until not session.again or session.closed
	session.writing = false
	if session.closed then
		-- The player left while this write was out: take its item down again.
		pcall(function()
			heartbeatMap:RemoveAsync(session.key)
		end)
	end
end

local function handle(session: Session, raw: any, why: string?)
	local message = raw
	if message == nil then
		warn(`[Tokio] message for {session.key} ignored: {why}`)
		return
	end
	for _, reason in message.skipped do
		warn(`[Tokio] run for {session.key} skipped: {reason}`)
	end
	if message.stop then
		session.queue:stop(message.gen)
	end
	if #message.runs > 0 then
		session.queue:push(message.runs)
	end
end

-- Plays a decoded message for `player` as if it came from Tokio (the dev panel's way in).
local function dispatch(player: Player, raw: any)
	local session = sessions[player]
	if session then
		handle(session, Protocol.parse(raw))
	end
end

-- Any message from Tokio means it's connected: the client hides the pairing panel while they come.
local function heard(session: Session)
	session.heard = os.clock()
	if not session.linked then
		session.linked = true
		linkedRemote:FireClient(session.player, true)
	end
end

local function subscribe(session: Session)
	local topic = "tokio." .. session.key
	for attempt = 1, 5 do
		if session.closed then
			return
		end
		local ok, result = pcall(function()
			return MessagingService:SubscribeAsync(topic, function(message)
				if not session.closed then
					local parsed, why = Protocol.decode(message.Data, function(s)
						return HttpService:JSONDecode(s)
					end)
					if parsed then
						heard(session)
					end
					handle(session, parsed, why)
				end
			end)
		end)
		if ok then
			if session.closed then
				result:Disconnect()
			else
				session.connection = result
			end
			return
		end
		warn(`[Tokio] subscribe {topic} failed (try {attempt}): {result}`)
		task.wait(2 ^ attempt)
	end
end

local function join(player: Player)
	if sessions[player] then
		return
	end
	local session: Session
	session = {
		player = player,
		key = string.format("%d", player.UserId),
		queue = Queue.new(task.spawn, function(run, stopped)
			local ok, err = pcall(function()
				local results, wasStopped = Play.run(run, Steps.hooks(player, stopped, context))
				if RunService:IsStudio() then
					print(`[Tokio] run {run.id} ({run.action}){if wasStopped then " stopped" else ""}:`, results)
				end
				if Play.record(session.results, run, results) then
					task.spawn(heartbeat, session)
				end
			end)
			if not ok then
				warn(`[Tokio] run {run.id} for {player.UserId}: {err}`)
			end
		end),
		results = {},
		connection = nil,
		closed = false,
		writing = false,
		again = false,
		failing = false,
		heard = 0,
		linked = false,
	}
	sessions[player] = session
	task.spawn(heartbeat, session)
	task.spawn(subscribe, session)
end

local function leave(player: Player)
	local session = sessions[player]
	if not session then
		return
	end
	sessions[player] = nil
	session.closed = true
	session.queue:close()
	if session.connection then
		session.connection:Disconnect()
	end
	pcall(function()
		heartbeatMap:RemoveAsync(session.key)
	end)
end

local function names(folderName: string, className: string?, max: number): { string }
	local list = {}
	local tokio = ServerStorage:FindFirstChild("Tokio")
	local folder = tokio and tokio:FindFirstChild(folderName)
	if not folder then
		return list
	end
	for _, child in folder:GetChildren() do
		local n = chars(child.Name)
		if className and not child:IsA(className) then
			continue
		elseif not n or n < 1 or n > 40 then
			warn(`[Tokio] {folderName}.{child.Name} isn't listed: names have 1 to 40 characters`)
		elseif #list >= max then
			warn(`[Tokio] {folderName} lists only its first {max}`)
			break
		else
			table.insert(list, child.Name)
		end
	end
	table.sort(list)
	return list
end

local function writePlaces()
	local list = {}
	for _, id in eventOrder do
		table.insert(list, { id = id, label = events[id].label, text = events[id].text })
	end
	local value = {
		v = 1,
		kit = Tokio.VERSION,
		name = config.name,
		models = names("Spawns", "PVInstance", MAX_LISTED.models),
		tools = names("Tools", "Tool", MAX_LISTED.tools),
		events = list,
	}
	local ok, err = pcall(function()
		placesMap:SetAsync(string.format("%d", game.PlaceId), value, PLACES_EXPIRY)
	end)
	if not ok then
		warn(`[Tokio] games list not saved: {err}`)
	end
end

local function remote(className: string, name: string): any
	local r = Instance.new(className)
	r.Name = name
	r.Parent = remotes
	return r
end

function Tokio.start()
	assert(not started, "Tokio.start runs once")
	started = true

	remotes = ReplicatedStorage:FindFirstChild("Tokio") or Instance.new("Folder")
	remotes.Name = "Tokio"
	remotes.Parent = ReplicatedStorage
	context = {
		config = config :: any,
		events = events,
		message = remote("RemoteEvent", "Message"),
		push = remote("RemoteEvent", "Push"),
	}
	linkedRemote = remote("RemoteEvent", "Linked")
	Pairing.start(remotes)
	Dev.start(remotes, { events = events, eventOrder = eventOrder, dispatch = dispatch })

	Players.PlayerAdded:Connect(join)
	Players.PlayerRemoving:Connect(leave)
	for _, player in Players:GetPlayers() do
		task.spawn(join, player)
	end

	task.spawn(function()
		while true do
			task.wait(HEARTBEAT_EVERY)
			for _, session in sessions do
				if session.linked and os.clock() - session.heard > LINK_TTL then
					session.linked = false
					linkedRemote:FireClient(session.player, false)
				end
				task.spawn(heartbeat, session)
			end
		end
	end)
	task.spawn(function()
		while true do
			writePlaces()
			task.wait(PLACES_EVERY)
		end
	end)

	game:BindToClose(function()
		for player in sessions do
			task.spawn(leave, player)
		end
		task.wait(2)
	end)
end

return Tokio
