#!/usr/bin/env python3
"""
balance_sim.py - offline balance model for PROJECT ECLIPSE.

Mirrors src/shared/Util/Formulas.luau, the weapon/armor stat formulas in
src/shared/Config/Items.luau and the numbers in GameConfig.luau. If you change
those files, update the constants below (they are deliberately duplicated so
the sim has no Luau dependency).

The model player:
  * spends stat points 50 % STR, 30 % VIT, 20 % AGI
  * wears an Uncommon sword + Uncommon armor set of their own level (+2 enhance)
  * attacks with a 4-hit sword combo (interval 0.32 s), no abilities

Design targets checked (from Formulas.EnemyStats):
  * a Normal enemy of equal level dies in 6-9 basic hits
  * the player survives 12-16 hits from a Normal enemy of equal level

Usage: python3 tools/balance_sim.py [--markdown]
"""

import sys

MAX_LEVEL = 100
STAT_POINTS = 3
TIERS = {
    "Normal": dict(HP=1.0, Damage=1.0, XP=1.0, Gold=1.0),
    "Veteran": dict(HP=2.7, Damage=1.3, XP=2.6, Gold=2.6),
    "Elite": dict(HP=6.0, Damage=1.6, XP=6.5, Gold=7.0),
    "Boss": dict(HP=34, Damage=1.9, XP=40, Gold=45),
}
COMBO = [1.0, 1.08, 1.18, 1.65]
SWORD_INTERVAL = 0.32
BASE_CRIT, BASE_CRIT_DMG = 0.05, 1.5
ENHANCE_STEP = 0.08
UNCOMMON = 1.12
HP_BASE, HP_LIN, HP_POW = 105, 50, 3.0


def xp_to_next(level):
    return float("inf") if level >= MAX_LEVEL else int(60 * level ** 1.35 + 40)


def mitigation(defense, level):
    k = 60 + 9 * level  # defense is rated against the defender's own level
    return max(0.15, k / (k + max(0, defense)))


def enemy(level, tier):
    t = TIERS[tier]
    hp = (HP_BASE + level * HP_LIN + level ** 1.55 * HP_POW) * t["HP"]
    dmg = (7 + level * 2.6 + level ** 1.3 * 0.25) * t["Damage"]
    return int(hp), dmg, level * 1.4


def kill_rewards(level, tier):
    t = TIERS[tier]
    return int((18 + level * 5.5 + level ** 1.3 * 0.6) * t["XP"]), int((4 + level * 1.6) * t["Gold"])


def player(level, enh=2):
    pts = STAT_POINTS * (level - 1)
    STR, VIT, AGI = pts * 0.5, pts * 0.3, pts * 0.2
    mult = 1 + enh * ENHANCE_STEP
    weapon_atk = int((5 + 3.1 * level) * UNCOMMON) * mult
    chest_def = (3 + 1.35 * level) * UNCOMMON
    chest_hp = (12 + 5.2 * level) * UNCOMMON
    armor_def = (int(chest_def * 0.6) + int(chest_def) + int(chest_def * 0.45)) * mult
    armor_hp = (int(chest_hp * 0.55) + int(chest_hp) + int(chest_hp * 0.35)) * mult
    return dict(
        MaxHP=int(100 + level * 9 + VIT * 14 + armor_hp),
        Attack=8 + level * 1.6 + STR * 2.2 + weapon_atk,
        Defense=VIT * 0.6 + level * 0.4 + armor_def,
        Crit=min(0.75, BASE_CRIT + AGI * 0.0025),
        CritDmg=BASE_CRIT_DMG + STR * 0.002,
    )


def avg_hit(p, enemy_def, level):
    combo = sum(COMBO) / len(COMBO)
    crit = 1 + p["Crit"] * (p["CritDmg"] - 1)
    return p["Attack"] * combo * crit * mitigation(enemy_def, level)


def row(level):
    p = player(level)
    hp, dmg, edef = enemy(level, "Normal")
    hits_to_kill = hp / avg_hit(p, edef, level)
    hits_survived = p["MaxHP"] / (dmg * mitigation(p["Defense"], level))
    xp, gold = kill_rewards(level, "Normal")
    boss_hp = enemy(level, "Boss")[0]
    boss_ttk = boss_hp / avg_hit(p, edef, level) * SWORD_INTERVAL
    return dict(level=level, php=p["MaxHP"], atk=p["Attack"], ehp=hp, edmg=dmg,
                hits=hits_to_kill, survive=hits_survived, kills=xp_to_next(level) / xp,
                gold=gold, boss=boss_ttk)


def main():
    md = "--markdown" in sys.argv
    rows = [row(l) for l in range(1, MAX_LEVEL)]
    head = ["Lv", "Player HP", "Attack", "Enemy HP", "Enemy dmg", "Hits to kill", "Hits survived", "Kills/level", "Gold/kill", "Solo boss TTK (s)"]
    sample = [r for r in rows if r["level"] in (1, 5, 10, 15, 20, 30, 40, 50, 60, 70, 80, 90, 99)]
    if md:
        print("| " + " | ".join(head) + " |")
        print("|" + "---|" * len(head))
    else:
        print("  ".join(f"{h:>12}" for h in head))
    for r in sample:
        vals = [r["level"], r["php"], f'{r["atk"]:.0f}', r["ehp"], f'{r["edmg"]:.0f}', f'{r["hits"]:.1f}',
                f'{r["survive"]:.1f}', f'{r["kills"]:.1f}', r["gold"], f'{r["boss"]:.0f}']
        print(("| " + " | ".join(str(v) for v in vals) + " |") if md else "  ".join(f"{v:>12}" for v in vals))

    total_kills = sum(r["kills"] for r in rows)
    print(f"\nNormal kills needed for level 1 -> {MAX_LEVEL} (no quests, no party): {total_kills:,.0f}")
    print(f"At ~4 kills/minute that is ~{total_kills / 4 / 60:.0f} hours of pure grinding; quests and shards shorten this.")
    off = [r for r in rows if not (5 <= r["hits"] <= 10) or not (10 <= r["survive"] <= 20)]
    if off:
        print(f"\nLevels outside the loose target band (5-10 hits to kill, 10-20 hits survived): "
              + ", ".join(f'{r["level"]}({r["hits"]:.1f}/{r["survive"]:.1f})' for r in off[:25])
              + (" ..." if len(off) > 25 else ""))
    else:
        print("\nAll levels inside the loose target band (5-10 hits to kill, 10-20 hits survived).")


if __name__ == "__main__":
    main()
