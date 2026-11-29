# Protocol v1

How Tokio, the desktop app, drives Tokio's Roblox games. The kit in `kit/` speaks this, Tokio's `RobloxConnection` (`../tokio`, `src/main/services/games/roblox.ts`) speaks it through the relay (`../tokio-api`, its `API.md`), and the relay only passes it on. Change all three together. Once v1 ships, nothing here changes: a breaking change is v2.

```
Tokio ──HTTPS──► relay ──Open Cloud publish──► MessagingService topic tokio.<userId> ──► kit (game server)
Tokio ◄──HTTPS── relay ◄──Open Cloud read──── MemoryStore sorted maps ◄──────────────── kit
```

All the games are places of one universe (plus a dev copy), so one topic per player and one set of maps serve every game.

## Names (never change)

| What | Name |
|---|---|
| Topic per player | `tokio.<userId>` (the player's `UserId` in decimal) |
| Heartbeat and results | sorted map `tokio`, key `<userId>` |
| The games' lists | sorted map `tokio-places`, key `<placeId>` |
| Pairing codes | sorted map `tokio-pair`, key `<code>` |

## Messages: Tokio → kit

A message is one JSON object, the MessagingService `Data` string, at most **1024 bytes** of UTF-8. Every message has:

- `v`: `1`.
- `gen`: an integer, the time in ms (Tokio's own clock) of Tokio's last start, pause or profile switch.

### Runs

```json
{ "v": 1, "gen": 1764300000000, "runs": [{ "id": "k2f9-41", "action": "a1b2", "steps": [{ "type": "message", "text": "Ana sent a Rose" }] }] }
```

- `id`: a string of 1–32 characters, unique per run. Results quote it.
- `action`: a string of 1–40 characters. Runs with the same `action` play one after another, in the order they arrive; different actions play side by side. A test run's `action` is `test:<id>`, so it never waits behind a playing backlog.
- `steps`: 1–20 steps, played in order.

### Stop

```json
{ "v": 1, "gen": 1764300050000, "stop": true }
```

Sent on a pause and on a profile switch. For that player the kit:

1. Keeps `stopGen`, the largest `gen` of any stop it saw.
2. Drops every queued run whose `gen` is below `stopGen`, tests included.
3. Stops a playing run with an older `gen` at its next gap (between two spawned models or two steps), never inside a step.

Runs that arrive later with a `gen` below `stopGen` are dropped too, so delivery order doesn't matter. Tokio sends every message, tests included, with its current `gen`, so runs sent after a Resume carry the pause's `gen` and play.

### Hello

```json
{ "v": 1, "gen": 1764300000000, "hello": true }
```

Tokio reads the heartbeat (below) only while it's listening: during a LIVE, and for a few minutes after its Games page or a Test asks. When a read finds the player in a game, Tokio says hello: at once if it just found them (they joined, or moved to another of the games), else once a minute went by without any message. So every message tells the kit Tokio is connected: the kit hides the pairing panel from the player while messages come, and shows it again after 150 s without one.

### Steps

Text fields hold text Tokio already filled (viewer names, gift names, chat). They're required strings, `""` for none; a missing one is `bad_value`. Tokio cuts each to its cap at a code point boundary; the kit cuts again to the same caps and filters every text with `TextService` before showing it, as coming from the target player. A text the filter fails on is shown as nothing.

| `type` | Fields | What happens to the target player |
|---|---|---|
| `spawn` | `model` (name in the place's `Spawns`), `amount` 1–100, `name` (≤ 60 bytes, may be `""`) | `amount` copies of the model, 250 ms apart, near the player (ahead of a runner when the place says so), each named `name`; each is removed after 60 s |
| `give` | `tool` (name in the place's `Tools`), `amount` 1–10 | copies of the tool in the backpack |
| `explosion` | `kill` (boolean) | an explosion at the character; it knocks back, and kills only with `kill` |
| `launch` | `height` 5–200 (studs) | an upward push that reaches about `height`; the kit doesn't wait for the flight |
| `effect` | `effect`: `speed`, `jump`, `low_gravity`, `freeze`, `giant` or `tiny`; `seconds` 1–120 | the effect, undone after `seconds`; the same effect again restarts its time |
| `reset` | none | the character dies and respawns |
| `heal` | none | full health |
| `message` | `text` (≤ 200 bytes) | the text on screen for every player in the server |
| `event` | `event` (an id the place registered), `text` (≤ 200 bytes, may be `""`) | the place's own handler runs |

Only `spawn` takes time: a run lasts `(amount − 1) × 250 ms` for each spawn step. Tokio counts on that to pace the next run of an action.

The kit ignores fields it doesn't know. A step with an unknown `type` is skipped.

## Heartbeat and results: kit → Tokio

Sorted map `tokio`, key `<userId>`, a JSON value:

```json
{ "v": 1, "place": 1234567890, "results": [{ "id": "k2f9-41", "steps": [{ "ok": true }, { "ok": false, "code": "unknown_model", "params": { "name": "Zombie" } }] }] }
```

- `place`: the `PlaceId` the player is in. Tokio maps it to one of its games.
- `results`: the last 10 failed runs and test runs, oldest first, one entry per step that played. Runs that went fine aren't listed, except tests; a run stopped midway lists only the steps that played. A run that fails as a whole (a bad `id` or `action`, no steps or more than 20) is dropped with a warning in the game's log and never listed: Tokio checks runs before it sends them.
- Written when the player joins, every 10 s, and right after a test run or a failed run finishes. Expiry 30 s. Removed when the player leaves.
- Its times are never compared with Tokio's clock: an item that exists means the player is in a game.

Result codes, translated by Tokio (an English `message` may follow, for logs only):

| `code` | `params` | Meaning |
|---|---|---|
| `unknown_step` | `type` | this kit doesn't know the step |
| `unknown_model` | `name` | no such model in this place |
| `unknown_tool` | `name` | no such tool in this place |
| `unknown_event` | `event` | this place has no such event (reported for tests only; live runs skip it quietly) |
| `no_character` | none | the player had no character at the time |
| `bad_value` | `field` | a field was missing or out of range |
| `failed` | none | the kit hit an error; the details are in the game's logs |

## The games' lists: kit → Tokio

Sorted map `tokio-places`, key `<placeId>`, written by the place's servers when they start and every 10 min, expiry 45 days (MemoryStore's longest), so Tokio lists a game's names while nobody plays it:

```json
{ "v": 1, "kit": "0.1.0", "name": "Runner", "models": ["Wall", "Barrel"], "tools": ["Boost"], "events": [{ "id": "wall", "label": { "en": "Wall ahead", "es": "Muro adelante" }, "text": true }, { "id": "slow_motion", "label": { "en": "Slow motion", "es": "Cámara lenta" }, "text": false }] }
```

- At most 100 models, 100 tools and 50 events. Names and ids are at most 40 characters; labels at most 60.
- `name` is for logs: Tokio names its games from its own locale files.
- An event's `text` says whether it shows the step's text (in the kit, its handler takes a second parameter). Tokio offers a text box only then, and also when a list doesn't say.

## Pairing: kit → Tokio

Sorted map `tokio-pair`, key `<code>`, expiry 600 s:

```json
{ "v": 1, "userId": 123456789, "name": "Ana" }
```

- `name` is the player's username (`Player.Name`), so Tokio can show who it's paired with.
- The code is 6 characters from `23456789ABCDEFGHJKLMNPQRSTUVWXYZ` (no 0, O, 1 or I).
- **Pair with Tokio** makes a new code each time and removes that player's previous one.
- The panel shows only the code and where to type it, never a link.
- The relay reads the code, deletes it, and links the Tokio install to `userId`.

## Versions

- Messages and items say `v: 1`.
- The kit ignores a message with any other `v`.
- Tokio shows "Update Tokio" when a heartbeat's `v` is newer than its own.
