# AGENTS.md

## Project

Tokio's own Roblox games, and the kit they share. Tokio, the desktop app at `../tokio`, drives them: LIVE events from TikTok, Twitch, YouTube and Kick become game actions, which reach the games through Tokio's relay (`../tokio-api`) and Roblox's Open Cloud. All the games are places of one universe, "Tokio", with a dev copy. The first is a runner. Repository `tokio-app/roblox`, MIT.

`PROTOCOL.md` is the contract with Tokio and the relay. Read it before touching the kit, and change it only together with both.

## Layout

- `kit/`: the shared Luau library every place builds in
- `places/<game>/`: one game each, with its Rojo project, its map (saved from Studio) and its own events
- `tests/`: Luau tests of the kit's pure modules, run with Luau's CLI

## Rules

- Every text that comes from Tokio goes through `TextService` before anyone sees it, as coming from the target player. Roblox removes games that skip it.
- Only our own models, tools, maps, sounds and images: nothing from the Creator Store, for clean licensing.
- Nothing in a game links or points off Roblox. The pairing panel shows only its code.
- Nothing is sold for TikTok gifts or any other off-Roblox payment.
- Commits follow Conventional Commits (`feat:`, `fix:`), with no co-author or "Generated with" lines.
