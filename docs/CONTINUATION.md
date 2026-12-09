# Continuation

Notes for whoever continues PROJECT ECLIPSE. Read [ARCHITECTURE.md](ARCHITECTURE.md) first.

## Where things stand

* All 11 phases are implemented in code. The static checkers report 0 errors
  (see [TEST_PLAN.md](TEST_PLAN.md)).
* **The game has never been run in Roblox Studio.** The first job is a real
  play-test.
* Branch: `ccr-a3112f84-5xbqz0`.

## Next tasks, in priority order

1. **First boot in Studio.**
   * Build with Rojo, press Play and fix every error in the Output window.
   * Watch for errors in the `[Server]` boot log (each service prints if it
     fails) and in region builds (`WorldService.Build` pcall-wraps each
     region and names the one that failed).
2. **Walk the world.**
   * Check that each region is traversable: the Frostspire ramp, the Rift
     walkways and stepping stones, and the Underdeep entry steps.
   * Check that shards, NPCs and waystones sit on the ground.
   * Adjust offsets in `Config/Regions.luau` and the anchors returned by
     `World/Regions/*.luau`.
3. **Run through the [TEST_PLAN.md](TEST_PLAN.md) checklist** with 2-4 players
   in a live test server, especially the DataStore session lock, bosses with
   several participants, and parties.
4. **Tune combat feel.**
   * Hitbox reach and width (`GameConfig.WeaponStyles`), knockback, dodge
     distance, i-frame slack and the attack-rate tolerance against real
     latency.
   * Re-run `tools/balance_sim.py` after changing any formula.
5. **Performance.**
   * Measure world build time and part counts. Merge decoration into unions
     or meshes if part counts are high.
   * Profile the enemy tick with many players.
   * Check that `Effects.Quality` scales down well on mobile.
6. **Audio.** Upload or license music and fill `MUSIC` in
   `Controllers/Audio.luau`. Confirm the built-in `rbxasset://sounds/*` SFX
   play.
7. **Art pass (optional).** Replace procedural models with meshes, and poses
   with real animations, through `ModelFactory` and `Poses`. The interfaces
   do not need to change.

## Known gaps and risks

* A player still loading when the server shuts down keeps their session lock
  until it goes stale (10 min). This is safe for their data, but they wait
  before they can rejoin.
* A server that crashes without saving also leaves a lock that takes 10
  minutes to expire.
* Enemies use one `PathfindingService` agent size. Very large bosses never
  path; they are arena-bound.
* The PvP flag exists (`GameConfig.PvPEnabled = false`) but PvP is not
  implemented.
* There is no trading or player-to-player economy.
* There are no anti-cheat bans: exploits are prevented by server authority and
  rate limits, not detected and punished.
* No localisation: all text is in English, inside the Config tables.

## How to add content

| Add | Where |
|---|---|
| Item | `Config/Items.luau`, using the `weapon` / `armorSet` / `accessory` / `consumable` / `material` helpers, then a shop in `Config/Shops.luau` or a drop table in `Config/Enemies.luau` |
| Enemy | `Config/Enemies.luau` (model recipe, attacks from `AttackLibrary`), then a spawner in the `Spawners` list of its region in `Config/Regions.luau` |
| Boss | `Config/Bosses.luau` (phases, attack lists, arena), and the arena anchor in the region builder |
| Ability | `Config/Abilities.luau`. Kinds are handled in `AbilityService`, VFX in `Effects.Ability` |
| Quest | `Config/Quests.luau`. Objective types: Kill, KillAny, KillTier, Boss, Collect, Talk, Discover, Level, Shards |
| Region | a new `World/Regions/<Name>.luau` builder plus an entry in `Config/Regions.luau` |

Run `python3 tools/luau_check.py --warnings` after every change. It catches
typos in module members, registry calls and remote names before Studio does.
