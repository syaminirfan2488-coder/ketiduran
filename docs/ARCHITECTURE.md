# Architecture

## Tree (Rojo → DataModel)

| Folder | Becomes | Contents |
|---|---|---|
| `src/shared` | `ReplicatedStorage.Shared` | `Config/*` (all game data), `Util/Formulas` (pure math), `Remotes` |
| `src/server` | `ServerScriptService.Server` | `init.server.luau` bootstrap, `Services/*`, `Enemies/*`, `World/*`, `Util/*` |
| `src/client` | `StarterPlayerScripts.Client` | `init.client.luau` bootstrap, `Controllers/*`, `UI/*`, `Util/Signal` |
| `src/character` | `StarterCharacterScripts` | `Health.server.luau` (replaces default regen; regen is server-driven) |

## Principles

1. **The server is the authority.** Clients send *intents* (`RequestAttack`,
   `RequestAbility`, `RequestDodge`, `SetBlock`, `BuyItem` and so on). The
   server validates rate, cooldown, stamina/energy, range, line of sight and
   ownership, then resolves damage, loot, XP and gold itself. Every
   client→server remote goes through `Util/RateLimiter`.
2. **Data lives in `Config`.** Items, abilities, enemies, bosses, regions,
   NPCs, quests and shops are plain tables. Tuning never touches logic.
   `GameConfig` holds the global numbers.
3. **One formula module.** `Util/Formulas` is shared, so the UI previews the
   same numbers the server uses. `tools/balance_sim.py` mirrors it.
4. **Everything is procedural.** `World/Builder` builds geometry from parts,
   `Enemies/ModelFactory` builds characters and enemies, `Controllers/Poses`
   animates with Motor6D springs, and `Controllers/Effects` makes VFX from
   parts, beams and particles. No uploaded assets are needed.

## Server

`init.server.luau` loads services into a shared registry `S` in this order:

```
DataService, PlayerService, InventoryService, QuestService, PartyService,
CombatService, AbilityService, LootService, WorldService, NPCService,
EnemyService, BossService, ShopService
```

Boot: `Remotes.Init` → require all → `Init(S)` on each → `WorldService.Build()`
→ `Start()` on each → `workspace:SetAttribute("WorldReady", true)`.
Each stage runs in `pcall`, so one failing service is logged and does not stop
the others.

| Service | Responsibility |
|---|---|
| DataService | Load/save profiles: session lock, retries, autosave, BindToClose, `Sanitize` validation |
| PlayerService | Join flow, character spawn, derived stats, HP/energy/stamina/ultimate, buffs, XP and levels, attributes for the client, `DataSync` |
| InventoryService | Add/remove/stack items, equip/unequip, use consumables, sell, sort |
| QuestService | Main/side/daily quests, objective events (kill, collect, talk, reach, shards), rewards, tracking |
| PartyService | Invites, membership, shared XP and kill credit, `PartyUpdate` |
| CombatService | Basic/heavy/air attacks, hitboxes, dodge i-frames, block/parry/guard break, `DamageEnemy`, `DamagePlayer` |
| AbilityService | Skill unlocks, hotbar, ability execution (projectile, area, beam, cone, dash, buff, heal, passive) |
| LootService | Kill rewards, drop tables, boss loot by contribution, bundles |
| WorldService | Builds all regions, waystones, fast travel, shards, portals, hazards, fall recovery, arena signs |
| NPCService | NPC spawning, dialogue state machine, quest offers and turn-ins |
| EnemyService | Spawners (activate near players), enemy simulation tick, `Brain` |
| BossService | Boss encounters: arena, intro, phases, enrage, participant scaling, reset, respawn |
| ShopService | Buying and blacksmith enhancement (proximity-checked) |

### Enemies

* `Enemy` is the object for each spawned enemy: stats from
  `Formulas.EnemyStats`, HP, poise, stun, model and attributes.
* `Brain` is the AI for Normal, Veteran and Elite enemies. A detected enemy
  always engages. It moves directly when there is line of sight and otherwise
  uses `PathfindingService`. It leashes, resets and never hits through walls,
  because every attack checks `Spatial.HasLineOfSight` at impact.
* `BossBrain` handles arena-bound target rotation, phase attack lists and
  anti-repeat logic.
* `AttackLibrary` contains telegraphed attack types (melee, cone, circle,
  line, projectile, leap, charge, summon and others). It sends `EnemyFX` so
  clients draw the telegraph.

### World

Each `World/Regions/<Name>.luau` is `function(region, rng) -> anchors`. Each
region gets a seeded `Random` (`Index * 7919`), so the layout is identical on
every server. Anchors (named positions) are used by spawners, NPCs, shards and
boss arenas. Decorative non-colliding parts get `CanQuery = false`, so they do
not block ground raycasts or line of sight.

## Client

`init.client.luau` loads controllers into the registry `C` in this order:

```
Store, Input, Audio, Poses, Effects, Movement, Combat, Enemies, World, Interface
```

| Controller | Responsibility |
|---|---|
| Store | Client mirror of the profile (`DataSync`), cooldowns, party, change signals |
| Input | Keyboard/mouse, gamepad and touch mapped to named actions; device detection; hint labels |
| Audio | SFX pool from built-in sounds, region music hook, volume settings |
| Poses | Procedural animation library (Motor6D springs) for players and enemies |
| Effects | Telegraphs, hit sparks, damage numbers, trails, screen shake, ability VFX |
| Movement | Sprint, dodge, double jump, block, knockback reactions |
| Combat | Combo input buffering, aim and lock-on, ability casting (server confirms) |
| Enemies | Health bars and enemy VFX (streaming-aware) |
| World | Region lighting, ambient particles, shard visibility, spinners, arena countdowns |
| Interface | Loads `UI/*` modules, panel stack, toasts, routes UI remotes, device scaling |

`UI/Kit` is the small component library and theme used by every panel.

## Remotes (`src/shared/Remotes.luau`)

* **Client → server:** ReadyToPlay, RequestAttack, RequestAbility, RequestDodge, SetBlock,
  SetSprint, UseItem, EquipItem, UnequipItem, SortInventory, SellItem, BuyItem,
  EnhanceItem, AllocateStat, UnlockSkill, SetHotbar, DialogueChoice, TrackQuest,
  FastTravel, PartyInvite, PartyRespond, PartyLeave, PartyKick, SaveSettings,
  GetProfile (function)
* **Server → client:** DataSync, Notify, OpenDialogue, OpenShop, OpenMap,
  PartyUpdate, PartyInviteReceived, BossEvent, LevelUp, Loot, Knockback,
  PerfectDodge, AbilityAck, QuestComplete, EnemyFX, AbilityFX, CombatFX, DamageFX

## Live state

* Fast-changing values travel as **Player attributes**: HP and MaxHP via the
  Humanoid, and Energy, Stamina, Ult, Level, XP, Gold, Region, Blocking,
  Stunned and `Buff_<id>` via attributes.
* The full profile is sent through `DataSync` when it changes.
* Enemies and bosses publish `Level`, `Tier`, `DisplayName`, phase and enrage
  as Model attributes.
