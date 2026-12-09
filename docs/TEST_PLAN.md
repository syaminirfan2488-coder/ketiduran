# Test plan and verification status

Roblox Studio was **not available** while this build was made. No code in this
repository has been executed inside Roblox. Everything below marked
**Verified** was checked statically, by tools that read the source. Everything
marked **Unverified** is implemented but has never been run. Expect a first
play-test to surface runtime bugs. Use the checklist at the end.

## Verified (static)

| Check | Tool | Result |
|---|---|---|
| All 72 `.luau` files parse (full Luau grammar incl. types, compound assignment, if-expressions, interpolated strings) | `tools/luau_check.py` | 0 errors |
| No undefined variables / accidental globals | `luau_check.py` | 0 errors |
| Every `require` path resolves through the Rojo tree | `luau_check.py` | 0 errors |
| Every member accessed on a required module exists (`Formulas.X`, `Kit.X` ...) | `luau_check.py` | 0 errors |
| Every `S.Service.Fn` / `C.Controller.Fn` registry call exists | `luau_check.py` | 0 errors |
| Every `Remotes.Get("Name")` is declared; every client→server remote has a server handler and a rate limit | `luau_check.py` + manual audit | 0 errors |
| `string.format` argument counts; `%d` never receives a fractional value | `luau_check.py` + manual audit of all `%d` uses | fixed 6 cases |
| Every attribute read is also set somewhere | `luau_check.py --warnings` | 0 warnings |
| Every `Enum.X.Y`, `Instance.new` class (creatable), `GetService` name and property set via prop tables exists in the current Roblox API | `tools/api_check.py` | 0 errors |
| `default.project.json` properties exist on their classes | ad-hoc script against the API dump | 0 errors |
| Combat balance targets (6-9 hits to kill a Normal enemy, 12-16 hits survived) at every level 1-99 | `tools/balance_sim.py` | met (6.0-7.9 / 14.4-17.2) |

Each checker was itself tested by planting deliberate bugs (misspelled
service, class, property, enum item, undefined variable, bad require, wrong
remote name, wrong format arity); all were reported.

## Unverified (needs Studio / live servers)

Implemented, never executed:

* **World generation:** that every region builds without errors and looks as
  intended, that walkways and ramps are walkable, that nothing important is
  buried in terrain, and that streaming behaves well. Build time on a live
  server is unmeasured.
* **Pathfinding:** enemies navigating the generated geometry, especially the
  Underdeep cavern, Rift walkways and the Frostspire ramp.
* **Combat feel:** hitbox ranges, timings, knockback strength, procedural pose
  quality, and camera shake.
* **Networking:** latency tolerance of the attack-rate check, i-frame slack,
  and the bandwidth of the FX remotes with many players.
* **DataStores:** the session lock under real server hops, and save on
  shutdown (the logic is reviewed, but has never run against DataStores).
* **Built-in sound paths:** the `rbxasset://sounds/*` files are believed to
  ship with the client, but have not been confirmed. A missing file only
  makes that sound silent.
* **Mobile:** touch control layout on small phones and safe-area insets.
* **Console:** gamepad navigation through every panel (`GuiService.SelectedObject` paths).
* **Performance:** part counts per region, enemy tick cost, and client FX
  quality scaling.

## Play-test checklist

Run in Studio first (single player), then in a **Team Test / live server with
2-4 players**.

### Boot and data
- [ ] Server output shows every service `Init`/`Start` with no errors and `WorldReady` set
- [ ] Main menu appears; **Play** spawns the character at Dawnreach Village
- [ ] With API access on: gain XP/gold, leave, rejoin → progress restored
- [ ] Join the same account on two servers quickly → second server waits then kicks with the "in use" message, no data loss
- [ ] Disable API access → warning printed, game playable, nothing saved
- [ ] Stop the server while playing → data saved (BindToClose)

### Movement and combat
- [ ] Sprint, double jump, dodge (i-frames: dodge through an enemy hit shows "DODGE")
- [ ] Perfect dodge and parry give energy/ultimate and show feedback
- [ ] 4-hit combo, heavy, launcher after 3rd hit, air attack
- [ ] Block reduces frontal damage only; guard break when stamina runs out
- [ ] Lock-on (Tab / R3) cycles targets
- [ ] Abilities from all 5 paths cast, consume energy, go on cooldown, damage enemies
- [ ] Ultimate fills and fires

### Enemies and bosses
- [ ] Enemies detect, chase around obstacles, attack with visible telegraphs
- [ ] Enemies never damage through walls (stand behind a wall)
- [ ] Leash: run far away → enemy returns home and resets
- [ ] Veteran/Elite strafe and use specials; poise/stagger works
- [ ] Every boss: intro cinematic, health bar, phase change, enrage, defeat banner, loot, arena sign countdown, respawn
- [ ] Two players on one boss: HP scales, both receive loot when contributing ≥3%

### Progression, items, quests
- [ ] Level up: stat points, skill points, banner; allocate stats in Character panel
- [ ] Unlock skills in the tree, assign to hotbar
- [ ] Equip/unequip gear, stats update; use potions/elixirs (buff chips show)
- [ ] Buy, sell, enhance at the blacksmith (gold and materials consumed)
- [ ] Main quest chain 1 → 16 completes; side and daily quests accept and turn in
- [ ] Waystones attune; fast travel via map; portals gated by level/quest
- [ ] All 24 Sunstone Shards collectable; every 5 grants a skill point
- [ ] Fall off the world / into the sky islands' void → recovered at last safe spot

### Multiplayer
- [ ] Party invite, accept, leave, kick; party frames on HUD
- [ ] Shared kill credit within range; XP bonus per member

### Devices
- [ ] Phone emulator: touch buttons, joystick, panels fit the screen
- [ ] Gamepad: every panel navigable, B closes menus, hints show gamepad glyphs
- [ ] Settings (SFX/music volume, VFX quality, camera shake, damage numbers, touch button scale) apply and persist
