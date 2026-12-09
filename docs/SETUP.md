# Setup

## Requirements

* Roblox Studio
* [Rojo 7](https://rojo.space/docs/v7/getting-started/installation/) (CLI) and,
  for live sync, the Rojo Studio plugin
* Python 3.9+ (only for the tools in `tools/`)

## Build and play

```bash
rojo build default.project.json -o ProjectEclipse.rbxlx
```

Open `ProjectEclipse.rbxlx` in Studio and press **Play**. The server builds the
whole world at start-up (`WorldService.Build`), which takes a few seconds; the
main menu appears once `workspace:GetAttribute("WorldReady")` is true.

Live development: run `rojo serve` and click **Connect** in the Rojo plugin of
an empty baseplate place. Every service and container in `default.project.json`
has an explicit `$className`, and the project sets:

* `Workspace.StreamingEnabled = true` (target radius 1024, min radius 256)
* `Players.CharacterAutoLoads = false`: characters spawn after the player
  presses **Play** in the main menu (`ReadyToPlay` remote)
* `Lighting.Technology = ShadowMap`

The default Baseplate is removed by the server automatically.

## Saving (DataStores)

Profiles are saved in the DataStore named in `GameConfig.Data.StoreName`
(`ProjectEclipse_PlayerData_v1`).

* In Studio, saving only works when the place is published and
  **Game Settings → Security → Enable Studio Access to API Services** is on.
  Without it the server logs a warning and uses a temporary profile that is
  never written (so nothing can be overwritten).
* In a live server a failed load **kicks the player** with an explanation
  rather than letting them play on default data.
* A profile is locked to one server while in use. If a server crashes the lock
  becomes stale after `GameConfig.Data.SessionLockStale` (10 minutes).
* Changing the data schema: bump `SchemaVersion` and extend
  `DataService.Sanitize`. Changing `StoreName` starts everyone from scratch.

## Audio

Sound effects use the audio files that ship with every Roblox client
(`rbxasset://sounds/...`), so they need no uploads. **Music is not included**:
Roblox only plays audio that the experience owner may use. To add music, upload
or license your tracks, then fill the `MUSIC` table at the top of
`src/client/Controllers/Audio.luau`:

```lua
local MUSIC = {
	dawnreach = "rbxassetid://<your id>",
	-- one entry per region id from src/shared/Config/Regions.luau
}
```

Regions without an entry simply play no music.

## Publishing checklist

1. Publish the place and enable API services (above).
2. Set the experience to support **Computer, Phone, Tablet and Console** in
   Game Settings → Basic Info. The UI scales automatically, mobile gets touch
   controls and gamepads get full menu navigation.
3. Max players per server: 12 to 20 is recommended (bosses and enemies are
   simulated per server).
4. Run the play-test checklist in [TEST_PLAN.md](TEST_PLAN.md) in a live test
   server with 2 or more players before release.

## Tools

```bash
python3 tools/luau_check.py --warnings
```
A self-contained static checker (no Luau toolchain needed). It reports syntax
errors, undefined variables, accidental globals, `require` paths that don't
resolve through the Rojo tree, members missing from required modules, calls to
unknown services/controllers in the `S`/`C` registries, unknown remote names,
`string.format` argument counts, and (with `--warnings`) attributes that are
read but never set.

```bash
curl -L -o Full-API-Dump.json https://raw.githubusercontent.com/MaximumADHD/Roblox-Client-Tracker/roblox/Full-API-Dump.json
python3 tools/api_check.py Full-API-Dump.json
```
Checks every `Enum.X.Y`, `Instance.new` class, `GetService` name and property
written through prop tables or on typed locals against the Roblox API dump.

```bash
python3 tools/balance_sim.py --markdown
```
Mirrors the damage, stat and enemy formulas and prints the balance table used in
[BALANCE.md](BALANCE.md).
