# PROJECT ECLIPSE

An original open-world anime action RPG for Roblox (PC, mobile and console).
The sun is being swallowed by **THE ECLIPSE**. Travel across eight regions,
collect the Sunstone Shards, master one of five ability paths and confront the
Herald of the Eclipse in the Rift above the world.

Everything in the game is built from code: terrain, buildings, characters,
weapons, enemies, animation (procedural Motor6D poses), VFX and UI. No uploaded
meshes, images or animations are required, so there are no missing asset IDs.
The project is a [Rojo](https://rojo.space) project.

> **Status:** code-complete first build, statically validated, **not yet
> play-tested in Roblox Studio**. See [docs/TEST_PLAN.md](docs/TEST_PLAN.md)
> for exactly what has and has not been verified.

## Content

| Area | What's in it |
|---|---|
| World | 8 regions (Dawnreach Isle, Port Solenne, Whisperwood, Ruins of Aurelith, Emberfall Caldera, Frostspire Peaks, The Underdeep, The Eclipse Rift), waystones + fast travel, level-gated portals, 24 Sunstone Shards, hazards (lava, void), fall recovery |
| Combat | 4-hit light combo, heavy / launcher, air attacks, dodge with i-frames and perfect dodge, block and parry, guard break, crits, lock-on, ultimate gauge, 7 weapon styles |
| Enemies | Normal / Veteran / Elite tiers, pathfinding brains with line-of-sight checks, telegraphed attacks, leashing, poise and stagger |
| Bosses | 8 multi-phase bosses with intros, telegraphs, enrage, contribution-based shared loot and respawn timers |
| Progression | Level 1-100, 4 attributes, 5 ability paths (Elements, Blade, Fist, Shadows, Aether) with 40 abilities incl. passives and ultimates |
| Quests | 16-chapter main story about THE ECLIPSE, 15 side quests, rotating daily quests, NPC dialogue |
| Items | 71 items across 6 rarities (Common to Mythic): weapons, armour sets, accessories, consumables, materials; shops, selling, blacksmith enhancement to +10 |
| Multiplayer | Parties of 4 with shared XP / kill credit, shared boss fights scaled by participants, fully server-authoritative combat |
| Data | DataStore profiles with session locking, retries with backoff, autosave, BindToClose, validation, and a hard rule that failed loads never overwrite saves |
| UI | Main menu, HUD, hotbar, quest tracker, boss bar and cinematic intro, character/inventory, skill tree, world map, quest log, dialogue, shop, settings, party; mobile touch controls; gamepad navigation |

## Quick start

```bash
# 1. Install Rojo (https://rojo.space/docs/v7/getting-started/installation/)
# 2. Build a place file
rojo build default.project.json -o ProjectEclipse.rbxlx
# 3. Open ProjectEclipse.rbxlx in Roblox Studio and press Play
```

Or run `rojo serve` and connect with the Rojo Studio plugin. Full instructions,
including DataStore access and music, are in [docs/SETUP.md](docs/SETUP.md).

## Documentation

* [docs/SETUP.md](docs/SETUP.md): building, publishing, DataStores, audio
* [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md): how the code is organised
* [docs/TEST_PLAN.md](docs/TEST_PLAN.md): verified vs unverified, play-test checklist
* [docs/BALANCE.md](docs/BALANCE.md): balance model and current numbers
* [docs/DEVELOPMENT_LOG.md](docs/DEVELOPMENT_LOG.md): what was built and the decisions behind it
* [docs/CONTINUATION.md](docs/CONTINUATION.md): next tasks for whoever picks this up

## Tools

```bash
python3 tools/luau_check.py --warnings      # static Luau checks (syntax, names, requires, remotes, format strings)
python3 tools/api_check.py Full-API-Dump.json  # Roblox API names (enums, classes, properties)
python3 tools/balance_sim.py                # balance model
```
