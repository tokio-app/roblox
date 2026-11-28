# AGENTS.md

## Project

Tokio's own Roblox games, and the kit they share. Tokio, the desktop app at `../tokio`, drives them: LIVE events from TikTok, Twitch, YouTube and Kick become game actions, which reach the games through Tokio's relay (`../tokio-api`) and Roblox's Open Cloud. All the games are places of one universe, "Tokio", with a dev copy. The first is a runner. Repository `tokio-app/roblox`, MIT.

`PROTOCOL.md` is the contract with Tokio and the relay. Read it before touching the kit, and change it only together with both.

## Commands

```sh
.tools\luau.exe tests\run.luau                                             # the tests
.tools\luau-analyze.exe --mode=strict kit\server\core tests places\runner\src\shared  # typecheck the pure modules
.tools\rojo.exe build places\runner\default.project.json -o build\runner.rbxl
.tools\rojo.exe serve places\runner\default.project.json                   # live sync into Studio
node scripts\publish.mjs build\runner.rbxl                                 # Open Cloud publish, env in README.md
```

Rojo and Luau's CLI are pinned in `rokit.toml`; `.tools/` (git-ignored) holds the same releases' executables. Publish only when the user asks.

## Layout

- `kit/server/`: the `Tokio` module places require (ServerScriptService). `core/` holds the pure modules (`Protocol`, `Queue`, `Play`): no Roblox globals, so the tests run them outside Roblox. The rest needs Roblox.
- `kit/client/`: the pairing panel, the on-screen messages and pushes, and Studio's dev panel (StarterPlayerScripts)
- `kit/shared/`: `ReplicatedStorage.Tokio`, where the server adds its remotes; `Theme` copies Tokio's tokens (`../tokio/src/ui/styles/tokens.css`)
- `places/<game>/`: one game each, with its Rojo project, its models in `models/` and its own events in `src/`. The runner builds its map from code: `src/shared/` (ReplicatedStorage.Runner) holds the pure `Course` and each level's data, `src/server/Map/` the builders and each level's look, `src/client/` its screen. A map saved in the place from Studio wins over the code's.
- `tests/`: Luau tests of `kit/server/core` and the runner's `Course`; a new test file goes in `tests/run.luau`'s list
- `scripts/publish.mjs`: Open Cloud place publishing, no dependencies

## Rules

- Every text that comes from Tokio goes through `TextService` before anyone sees it, as coming from the target player. Roblox removes games that skip it.
- Assets (the user's call): our own parts and terrain, Roblox's own assets (Studio templates, its packs, the verified Roblox account), Roblox's generation tools, and Creator Store models from trusted creators. Reference them by asset ID only and list every ID in `ASSETS.md` (what, source, creator); never commit a third-party asset file, since this repo is MIT and theirs aren't. Strip every script from a model before using it: free models are where Roblox backdoors hide. Nothing ripped from other games or copyrighted characters.
- Nothing in a game links or points off Roblox. The pairing panel shows only its code.
- Nothing is sold for TikTok gifts or any other off-Roblox payment.
- Commits follow Conventional Commits (`feat:`, `fix:`), with no co-author or "Generated with" lines.
- The client owns its character's physics, so launches and knockbacks go to it over the `Push` remote.
