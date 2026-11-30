# Tokio's Roblox games

Roblox games that [Tokio](https://tokio.ialfaro.com), the desktop app, drives from a LIVE: gifts, chat and likes on TikTok, Twitch, YouTube and Kick become spawns, effects and each game's own events. Tokio sends them through its relay and Roblox's Open Cloud; [PROTOCOL.md](PROTOCOL.md) is the contract.

- `kit/`: the Luau kit every game builds in: it takes Tokio's messages, plays their steps on the streamer's character, writes the heartbeat Tokio reads, and runs the **Pair with Tokio** panel.
- `places/runner/`: the first game, a runner through nine levels (meadow, jungle ruins, desert canyon, pirate beach, snowy peaks, candy land, volcano, neon city, sky islands). Gifts add obstacles and boosts on the way to the finish.

## Tools

Rojo (MPL-2.0) syncs and builds the places, and Luau's CLI (MIT) runs the tests. Both are dev-only and never ship in a game. Either:

- install [Rokit](https://github.com/rojo-rbx/rokit) and run `rokit install`, which reads `rokit.toml`, or
- put the executables in `.tools/` (git-ignored): `rojo.exe` from [Rojo 7.7.1](https://github.com/rojo-rbx/rojo/releases/tag/v7.7.1) (`rojo-7.7.1-windows-x86_64.zip`), and `luau.exe` and `luau-analyze.exe` from [Luau 0.748](https://github.com/luau-lang/luau/releases/tag/0.748) (`luau-windows.zip`).

The commands below use `.tools\`; with Rokit, drop the prefix.

## Tests

```sh
.tools\luau.exe tests\run.luau
.tools\luau-analyze.exe --mode=strict kit\server\core tests places\runner\src\shared
```

The tests cover the kit's pure modules in `kit/server/core/`: the protocol, the per-player queue, how a run plays and a pairing code's life on screen. They also check the runner's course (`places/runner/src/shared/`): checkpoints in order, everything within the lanes, every jump one a runner can make. The rest needs Roblox: try it in Studio with the dev panel.

## Working in Studio

1. Install Rojo's Studio plugin once: `.tools\rojo.exe plugin install`, or put `Rojo.rbxm` from the same release in Studio's Plugins folder.
2. Open a new Baseplate (or the game's place) in Studio, then run `.tools\rojo.exe serve places\runner\default.project.json` and press **Connect** in the Rojo plugin. Scripts sync live from here; the map and anything else is built in Studio.
   - If it says it can't start on 34872 (`os error 10013`), Windows has reserved that port (Hyper-V and WSL take blocks of ports; `netsh interface ipv4 show excludedportrange protocol=tcp` lists them). Add `--port 34100`, or any port outside those blocks, and type the same port in the plugin before **Connect**.
3. **Game Settings → Security → Enable Studio Access to API Services**, so MemoryStore works in Studio (its data is separate from live servers').
4. Press **Play**. Without a `Workspace.Track`, the runner builds its map when the server starts.

### The runner's map

The map is code: each level's layout is data in `places/runner/src/shared/Levels/` (its pieces of track, its obstacles, its air), and its look is in `places/runner/src/server/Map/Levels/` (terrain and props). `Course.luau` lays the levels end to end along -Z, `Map/` builds them and `Hazards.luau` runs the moving parts in a game. Obstacles share one mark: Neon yellow edges on what you jump, a yellow disc under what you dodge, a yellow stripe at each jump's lip.

To build it in edit mode, look around and save it with the place, run this in Studio's command bar (with Rojo connected):

```lua
require(game.ServerScriptService.Runner.Map).build()
```

It replaces `Workspace.Track`, all the terrain, the Baseplate template's Baseplate and SpawnLocation, Lighting's Atmosphere and the terrain's Clouds. A saved map wins over the code's: delete `Workspace.Track` to go back to building it at start.

### The dev panel

In Studio only, a panel on the right has a button for every built-in step, every model in `ServerStorage.Tokio.Spawns`, every tool in `Tools` and every event the place registered. They play on you through the kit's own parser and queue, the way Tokio's messages do, without MessagingService. **Text** switches the sample text (short, with emoji, or long enough to be cut), **Burst** sends 20 runs of one action, and **Stop** stops them like Tokio's Pause. Each run's results print in the Output.

Open Cloud publishes reach only published servers, so Tokio itself can't reach a Studio session.

### A place's models, tools and events

- Models Tokio can spawn go in `ServerStorage.Tokio.Spawns`, tools it can give in `ServerStorage.Tokio.Tools`. Their names are what Tokio's Games page lists. Assets follow AGENTS.md's rule: referenced by ID, listed in `ASSETS.md`, never with scripts.
- Models made in Studio are saved with the place file. To keep one in git, right-click it → **Save to File** as `.rbxmx` into the place's `models/Spawns` or `models/Tools`.
- A place's own events:

```lua
local Tokio = require(game:GetService("ServerScriptService").Tokio)

Tokio.configure({ name = "Runner", spawnAhead = 40, aheadDirection = Vector3.new(0, 0, -1) })
Tokio.event("wall", { en = "Wall ahead", es = "Muro adelante" }, function(player, text)
	-- `text` is already filtered, "" when there's none
end)
Tokio.start()
```

`Tokio.effect(player, name, seconds, def?)` starts a built-in effect, or the place's own with `def` (e.g. `{ walk = 0.4 }`). `Tokio.ground(position, ignore?)` is the height of the ground under a point, the way spawns land (nil over a gap), and `Tokio.push(player, velocity)` knocks a character, whose physics its client owns.

## Building and publishing

```sh
.tools\rojo.exe build places\runner\default.project.json -o build\runner.rbxl
```

Publish to the dev universe first, check it there with Tokio's dev build (`TOKIO_ROBLOX=dev`), then publish the same file to prod:

```sh
set ROBLOX_API_KEY=...
set ROBLOX_UNIVERSE_ID=...
set ROBLOX_PLACE_ID=...
node scripts\publish.mjs build\runner.rbxl
```

Then **Migrate to latest update** in the Creator Dashboard moves running servers to it.

A build has no map saved in it: the runner builds its map when a server starts. A map saved in the place from Studio wins over it.

## Roblox setup

- **A community** owns the games, so keys and ownership don't hang on one person's account: **Tokio App**.
- **Two universes** in it, "Runner" and its dev copy "Runner (dev)", each with the runner as its start place (later games become more places in them). Create each by publishing the place from Studio to the community once. Turn on free private servers.

  | | Universe | Runner's place |
  |---|---|---|
  | Runner | `10779578237` | `130955043634714` |
  | Runner (dev) | `10779578379` | `123909966703038` |

  Tokio's `ROBLOX_PLACE_IDS` and the relay's `ROBLOX_UNIVERSE_ID` hold the same numbers.
- **The game page** (live experience): the icon and pictures are in `places/runner/store/`, taken in a playtest with the screen panels hidden (16:9 at 1920×1080, the icon 512×512). They are the community's Image assets: icon `83413098603754`; pictures, in page order, `74417636968895` (meadow), `137204682635755` (jungle), `74306333712874` (beach), `139596295381980` (candy), `80964313910930` (city), `81786516636277` (sky). The description is set in English and Spanish, with Roblox's automatic translation off.
- **Three community API keys** (Creator Dashboard → Open Cloud → API Keys, owned by the community):
  - the prod relay's: `universe-messaging-service:publish` and `memory-store.sorted-map:read` and `:write`, on the prod universe only
  - the dev relay's: the same, on the dev universe only
  - place publishing: `universe-places:write` on both universes, kept on this computer, never in the relay
- The relays' keys live only as the relay's secrets (`../tokio-api`).
