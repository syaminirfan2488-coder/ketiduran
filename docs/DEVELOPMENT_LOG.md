# Development log

## Phase 1: Foundation
* Rojo project with explicit `$className` for every service and container,
  streaming enabled, `CharacterAutoLoads` off so the menu controls spawning.
* Server and client registries (`S`, `C`) with `Init`/`Start` lifecycles,
  where each stage is pcall-isolated.
* `Remotes` declares all remotes up front. `RateLimiter` uses token buckets per
  player and key.
* `Config/*` data tables and the shared `Formulas` module.

## Phase 2: World
* `World/Builder`: parts, wedges, terrain helpers, mountains, pits, hazards,
  and props.
* Eight region builders, each seeded so every server builds the same world:
  * Dawnreach Isle: starter island and village
  * Port Solenne: harbour city
  * Whisperwood: forest and druid glade
  * Ruins of Aurelith: fallen kingdom
  * Emberfall Caldera: volcano with lava hazards, an ashen camp and an obsidian
    ledge
  * Frostspire Peaks: peaks, the Oracle's Summit ramp, Brann's Hold and a
    frozen lake
  * The Underdeep: a fully enclosed cavern at Y -400 with a crawler nest and
    the horror's den
  * The Eclipse Rift: floating islands, walkways, the archon tower and the
    throne arena
* `WorldService`:
  * Waystones with attunement, healing and fast travel.
  * 24 Sunstone Shards, with a skill point for every 5.
  * Portals gated by level or quest.
  * Boss arena signs with respawn timers.
  * Hazard damage, plus recovery from void falls and sky-island falls.

## Phase 3: Player systems
* `PlayerService` handles:
  * spawn on Play;
  * derived stats;
  * HP, energy, stamina and ultimate resources;
  * buffs, levelling, stat allocation and checkpointing.
* Stats are exposed through attributes. The full profile goes over `DataSync`.
* `DataService` provides:
  * a session lock using UpdateAsync with JobId;
  * retries with backoff;
  * autosave and BindToClose;
  * `Sanitize`, which repairs every field and drops unknown ids;
  * kick-on-failed-load, so default data never overwrites a save;
  * an in-memory fallback in Studio only.

## Phase 4: Combat
* All combat is resolved on the server:
  * attack-rate checks with latency slack;
  * a hard reach cap;
  * hitboxes checked with line of sight;
  * combo, heavy, launcher and air multipliers;
  * crits and damage variance;
  * dodge i-frames, perfect dodge, block, parry and guard break.
* On the client: input buffering, lock-on, procedural poses, weapon trails,
  hit sparks, damage numbers and screen shake.

## Phase 5: Enemy AI
* `Brain` runs a state machine (patrol, chase, attack, reposition, return,
  stunned):
  * It moves directly when it has line of sight, and otherwise uses
    PathfindingService with periodic re-pathing.
  * It jumps when stuck.
  * It leashes and resets when the player gets too far away.
  * A detected player is always engaged.
* `AttackLibrary` provides telegraphed attacks. Each one re-checks line of
  sight at impact, so enemies cannot hit through walls.
* Tier differences:
  * Veterans and Elites strafe, back-step and use specials.
  * Elites have high poise.
* Spawners only activate near players, and enemies far from everyone go dormant.

## Phase 6: Bosses
* Eight bosses, levels 10 to 95, each with:
  * a cinematic intro;
  * phase thresholds with new attack lists;
  * an enrage timer;
  * HP scaled by participant count;
  * target rotation;
  * reset when the arena is empty;
  * loot gated on contribution.

## Phase 7: Progression
* Levels 1 to 100 with four attributes.
* Five ability paths with 8 abilities each (actives, passives and an ultimate),
  arranged in a skill tree with level and point costs.
* Quests: a 16-chapter main story about THE ECLIPSE, 15 side quests and 3
  daily quests drawn from a pool of 6.
* 71 items in 6 rarities. Shops, selling, and blacksmith enhancement to +10
  that uses tiered materials.

## Phase 8: Multiplayer
* Parties of 4 with invites, kicks and leaving. Kill credit is shared within
  220 studs, with an XP bonus for each member.
* Bosses are shared encounters: every contributing player gets their own loot
  roll.

## Phase 9: Polish
* A full UI set built on `UI/Kit`:
  * main menu, HUD, hotbar, tracker, boss bar and intro, feed, death screen;
  * panels: character/inventory, skills, map, quests, dialogue, shop,
    settings, party.
* Device-aware input:
  * keyboard and mouse;
  * gamepad, with menu navigation and the B button for back;
  * touch, with on-screen buttons and adjustable scale.
* Region lighting and ambient particles. SFX use built-in client sounds.
  The music table is left empty on purpose (see SETUP).

## Phase 10: Testing (static)
* Luau toolchain downloads were not available in the build environment, so I
  wrote `tools/luau_check.py`. It is a full Luau lexer and parser with scope
  analysis and project-aware checks.
* `tools/api_check.py` validates API names against the Roblox API dump.
* Issues found and fixed:
  * decorative parts blocked raycasts, fixed with `CanQuery = false`;
  * a misplaced shard anchor on the volcano rim;
  * an unreliable wedge ramp, rebuilt;
  * gaps in the Rift walkways;
  * `%d` format calls that received floats, which would throw at runtime;
  * a missing `$className`;
  * `CharacterUseJumpPower` was not set;
  * a stray `403` match that could disable saving on a live server;
  * the session lock was not released when a player left mid-load;
  * `GetProfile` had no rate limit.
* `tools/balance_sim.py` showed that late-game players became nearly immune.
  Mitigation was redesigned to be relative to the defender's level (see
  BALANCE.md).

## Phase 11: Delivery
* README, SETUP, ARCHITECTURE, TEST_PLAN, BALANCE and CONTINUATION docs.

## Decisions
* **Procedural everything:** the brief required no missing asset IDs. Building
  meshes, animations and VFX in code guarantees that, at the cost of a simpler
  art style.
* **No music shipped:** Roblox audio must be owned or licensed by the
  experience, so bundled IDs could fail. A hook is provided instead.
* **Attributes for live values:** cheap replication and easy UI binding. The
  full profile is synced only when it changes.
