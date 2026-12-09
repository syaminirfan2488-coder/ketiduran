# Balance

Numbers come from `tools/balance_sim.py`. It mirrors
`src/shared/Util/Formulas.luau`, the item stat formulas in `Items.luau` and
`GameConfig`. Re-run it after changing any of them:

```bash
python3 tools/balance_sim.py --markdown
```

## Model player

* Stat points split 50 % STR, 30 % VIT, 20 % AGI
* An Uncommon sword and Uncommon armour set of their own level, enhanced to +2
* Basic 4-hit sword combo only (abilities, heavies and buffs are not modelled, so real kill times are shorter)

## Design targets

* A Normal enemy of equal level dies in **6-9 basic hits**.
* The player survives **12-16 hits** from a Normal enemy of equal level.
* Veterans have ×2.7 HP and Elites ×6. Bosses have ×34 HP, plus +65 % for
  each extra participant.

## Key formulas

| Formula | Definition |
|---|---|
| XP to next level | `floor(60·L^1.35 + 40)` |
| Mitigation | `K / (K + Defense)` with `K = 60 + 9·defenderLevel`, floor 15 % |
| Enemy HP | `(105 + 50·L + 3·L^1.55) × tierHP` |
| Enemy damage | `(7 + 2.6·L + 0.25·L^1.3) × tierDamage` |
| Kill XP | `(18 + 5.5·L + 0.6·L^1.3) × tierXP`, reduced when the player is more than 5 levels above the enemy |

## History

The first pass used a fixed `100 / (100 + Defense)` mitigation. Armour scales
with level, so by level 60 mitigation sat near its 15 % floor. Players then
survived 40-54 hits, and kills took 4-12 hits. Rating defense against the
defender's level and raising enemy HP brought every level into the target band.

## Current table

| Lv | Player HP | Attack | Enemy HP | Enemy dmg | Hits to kill | Hits survived | Kills/level | Gold/kill | Solo boss TTK (s) |
|---|---|---|---|---|---|---|---|---|---|
| 1 | 149 | 20 | 158 | 10 | 6.4 | 17.2 | 4.2 | 5 | 70 |
| 5 | 287 | 55 | 391 | 22 | 6.0 | 16.4 | 11.3 | 12 | 66 |
| 10 | 460 | 100 | 711 | 38 | 6.1 | 16.3 | 16.5 | 20 | 67 |
| 15 | 631 | 144 | 1054 | 54 | 6.3 | 16.0 | 19.7 | 28 | 69 |
| 20 | 803 | 190 | 1416 | 71 | 6.5 | 15.8 | 22.1 | 36 | 71 |
| 30 | 1148 | 278 | 2189 | 106 | 6.9 | 15.5 | 25.7 | 52 | 75 |
| 40 | 1493 | 368 | 3017 | 141 | 7.1 | 15.3 | 28.3 | 68 | 77 |
| 50 | 1836 | 457 | 3894 | 177 | 7.3 | 15.1 | 30.3 | 84 | 79 |
| 60 | 2181 | 546 | 4816 | 214 | 7.5 | 14.9 | 32.2 | 100 | 82 |
| 70 | 2526 | 635 | 5777 | 252 | 7.6 | 14.8 | 33.7 | 116 | 83 |
| 80 | 2869 | 725 | 6777 | 289 | 7.7 | 14.6 | 35.0 | 132 | 84 |
| 90 | 3214 | 815 | 7812 | 328 | 7.8 | 14.5 | 36.2 | 148 | 85 |
| 99 | 3525 | 895 | 8773 | 363 | 7.9 | 14.4 | 37.2 | 162 | 86 |

Normal kills needed for level 1 -> 100 (no quests, no party): 2,795
At ~4 kills/minute that is ~12 hours of pure grinding; quests and shards shorten this.

All levels inside the loose target band (5-10 hits to kill, 10-20 hits survived).
