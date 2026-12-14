#!/usr/bin/env python3
"""Simulasi ekonomi + combat Patch 0.0.16 Hatch A Dragon Simulator.

HANYA proposal/simulasi. Tidak mengubah src/, tidak publish, tidak
menerapkan ekonomi baru. Semua opsi di bawah adalah skenario hitung.

Jalankan dari root proyek:
    python3 tests/economy_sim.py

Sumber angka dasar (dibaca manual, disalin persis):
- src/GameConfig.lua: BaseDragonPower=5, MaxEquipped=6 (+3 slot toko),
  rarity telur Basic..Secret (chance & PowerMultiplier), Maps
  Power x1,5/map, Difficulty x1,8/map, GoldDrop x1,2/map,
  HatchCost 300 x2/map, UnlockCost Map2 30.000 x5/map,
  Rebirth 75.000 x3, point R_n=2+n, SkillTree total 228 point
  (maks-10: 52, maks-5: 24), GodTier terkunci (Normal 50-100%,
  Limited/Exclusive 100-200% power naga non-God terkuat).
- src/MainServer.server.lua: dragonPower=floor(5 x mult rarity x mult
  map); totalPower = jumlah power terpasang x (1+Kekuatan), TANPA
  mengecualikan naga pingsan; MaxHP naga = max(60, floor(12 x power
  x (1+Ketahanan))); pingsan bangkit HP penuh setelah 6 dtk; regen
  2% MaxHP/dtk setelah 5 dtk tanpa kena pukul; serangan pertama
  +0,35 dtk lalu tiap 0,55 dtk; MINION_RARITIES, GEM_MAP_MULT,
  GEM_CHANCE_MAP_MULT, elite 80% Legendary/20% Mythical, GemChance
  elite x0,5; damage minion = round(Damage dasar x (0,7+0,3xScale));
  AI minion menyerang tiap 1,4 dtk bila jarak <9, kecepatan 7,5
  (elite 6), radius kejar 52 dari rumah; damage selalu ke naga
  pengikut pertama yang tidak pingsan (urutan terkuat dulu);
  bila semua pingsan pemain kena min(5, 0,4x damage) bila HP>30;
  Rebirth: Gold direset ke 0; potion Luck x2/15 mnt, bertumpuk;
  telur GOLD x5 harga Luck x3; SHOP_PRICES Potion 25 Gems.
- build_place.py: minion per map 10/14/18/22/26/30 (termasuk 1 elite),
  HP dasar round(90x1,8^(m-1)), Gold dasar round(45x1,2^(m-1)),
  Damage dasar round(6x1,8^(m-1)), respawn normal 10 dtk, elite 25 dtk.
- ai-team/patch-0.0.15-streaming-ekonomi.md: asumsi power tipikal &
  overhead yang sama dipakai di sini agar angka dapat dibandingkan.

Label: VERIFIED = terbaca langsung dari kode/konfigurasi di atas;
SIMULATED = hasil hitung script ini dengan asumsi eksplisit;
NOT TESTED = belum diuji di Roblox/HP nyata (semua proposal).
"""
import math
import random
import statistics

# ------------------------------------------------------------------ dasar
EGG_RARITIES = [  # (nama, chance%, power mult) GameConfig.Rarities
    ("Basic", 60, 1), ("Uncommon", 25, 2), ("Rare", 13.500135, 5),
    ("Epic", 1.3500135, 10), ("Legendary", 0.13500135, 25),
    ("Mythical", 0.013500135, 100), ("Secret", 0.0013500135, 300)]
MINIONS = [  # nama, chance%, Scale HP, GoldMult, GemChance, gems min, max, potion
    ("Common", 55.9, 1, 1, 0.01, 1, 1, 0),
    ("Uncommon", 27, 1.8, 1.5, 0.03, 1, 1, 0),
    ("Rare", 12, 3.2, 3, 0.15, 1, 1, 0),
    ("Epic", 4.5, 6, 6, 0.30, 2, 3, 0.08),
    ("Legendary", 0.5, 12, 15, 0.50, 5, 8, 0.35),
    ("Mythical", 0.1, 25, 40, 0.60, 15, 15, 1.0)]
GEM_MAP_MULT = [1, 2, 4, 7, 12, 20]
GEM_CHANCE_MAP_MULT = [1.00, 0.80, 0.65, 0.50, 0.40, 0.30]
MINION_COUNT = {1: 10, 2: 14, 3: 18, 4: 22, 5: 26, 6: 30}  # incl. 1 elite
HATCH_COST = {m: 300 * 2 ** (m - 1) for m in range(1, 7)}
UNLOCK_COST = {1: 0, **{m: 30000 * 5 ** (m - 2) for m in range(2, 7)}}
OVERHEAD = 1.2  # dtk/kill: pilih target + jalan + sentuh (ASUMSI, sama 0.0.15)
BASE_POWER = 5
SKILL_TOTAL_POINTS = 228


def fmt(x, dec=0):
    s = f"{x:,.{dec}f}"
    return s.replace(",", "X").replace(".", ",").replace("X", ".")


def typical_power_mult_sum(hatches=30, trials=20000, seed=42):
    """Median jumlah multiplier 6 naga terkuat hasil `hatches` telur biasa."""
    rng = random.Random(seed)
    total = sum(c for _, c, _ in EGG_RARITIES)
    vals, strongest = [], []
    for _ in range(trials):
        ds = []
        for _ in range(hatches):
            roll, acc = rng.random() * total, 0.0
            for _, chance, mult in EGG_RARITIES:
                acc += chance
                if roll <= acc:
                    ds.append(mult)
                    break
        ds.sort(reverse=True)
        vals.append(sum(ds[:6]))
        strongest.append(ds[0])
    vals.sort()
    return (statistics.median(vals), vals[len(vals) // 4],
            vals[3 * len(vals) // 4], statistics.median(strongest))


MED, Q1, Q3, MED_STRONGEST = typical_power_mult_sum()


def typical_power(map_id):
    return BASE_POWER * MED * 1.5 ** (map_id - 1)


# ------------------------------------------------------- profil kill/rate
# elite_cfg: dict(respawn, dist=[(indeks MINIONS, prob)], gold_scale,
#                 gem_chance_scale (pengganti x0,5 kini), potion_scale)
ELITE_NOW = dict(respawn=25, dist=[(4, 0.8), (5, 0.2)], gold_scale=1.0,
                 gem_chance_scale=0.5, potion_scale=1.0)


def kill_profile(map_id, power, elite_cfg=None, overhead=OVERHEAD,
                 potion_chances=None, gold_mult_bonus=1.0):
    """EV per kill. potion_chances: dict nama rarity -> chance baru."""
    base_hp = round(90 * 1.8 ** (map_id - 1))
    base_gold = round(45 * 1.2 ** (map_id - 1))
    if elite_cfg:
        dist_r = [(MINIONS[i], p) for i, p in elite_cfg["dist"]]
    else:
        dist_r = [(r, r[1] / 100) for r in MINIONS]
    ev = dict(time=0.0, gold=0.0, gems=0.0, potion=0.0, hp=0.0, hits=0.0)
    for (name, _, scale, gold_mult, gem_ch, g_min, g_max, potion), prob in dist_r:
        hp = max(1, round(base_hp * scale))
        hits = math.ceil(hp / power)
        t = overhead + 0.35 + (hits - 1) * 0.55
        gold = max(1, round(base_gold * gold_mult
                            * (elite_cfg["gold_scale"] if elite_cfg else 1)))
        gem_ev = (gem_ch * GEM_CHANCE_MAP_MULT[map_id - 1]
                  * (elite_cfg["gem_chance_scale"] if elite_cfg else 1)
                  * (g_min + g_max) / 2 * GEM_MAP_MULT[map_id - 1])
        pot = potion_chances.get(name, potion) if potion_chances else potion
        if elite_cfg:
            pot *= elite_cfg["potion_scale"]
        ev["time"] += prob * t
        ev["gold"] += prob * gold * gold_mult_bonus
        ev["gems"] += prob * gem_ev
        ev["potion"] += prob * pot
        ev["hp"] += prob * hp
        ev["hits"] += prob * hits
    return ev


def rates(map_id, power=None, elite_cfg=ELITE_NOW, overhead=OVERHEAD,
          potion_chances=None, gold_mult_bonus=1.0):
    """Gold/Gems/potion per menit: normal saja vs campur elite tiap respawn."""
    if power is None:
        power = typical_power(map_id)
    n = kill_profile(map_id, power, None, overhead, potion_chances,
                     gold_mult_bonus)
    e = kill_profile(map_id, power, elite_cfg, overhead, potion_chances,
                     gold_mult_bonus)
    kills_min = 60 / n["time"]
    respawn = elite_cfg["respawn"]
    cycle = e["time"] + respawn
    blend = {k: (e[k] + (respawn / n["time"]) * n[k]) / cycle * 60
             for k in ("gold", "gems", "potion")}
    return dict(power=power, normal=n, elite=e, kills_min=kills_min,
                gold_min=kills_min * n["gold"], gems_min=kills_min * n["gems"],
                potion_min=kills_min * n["potion"],
                blend_gold=blend["gold"], blend_gems=blend["gems"],
                blend_potion=blend["potion"], cycle=cycle)


BASE_RATES = {m: rates(m) for m in range(1, 7)}


def unlock_chain(gold_per_min, growth, base=30000):
    """Menit per langkah + kumulatif membuka Map2..6 pada rate per map."""
    steps, cum = [], 0.0
    for m in range(1, 6):
        cost = base * growth ** (m - 1)
        t = cost / gold_per_min[m]
        cum += t
        steps.append((m + 1, cost, t, cum))
    return steps


def rebirth_scenario(growth, points_fn, base_cost=75000, gold_per_min=None):
    """Total Gold difarming & jam (rate terbaik) s.d. target point tercapai."""
    if gold_per_min is None:
        gold_per_min = BASE_RATES[6]["blend_gold"]
    targets = [(24, "1 skill maks-5 (24 pt)"), (52, "1 skill maks-10 (52 pt)"),
               (SKILL_TOTAL_POINTS, "seluruh tree (228 pt)")]
    out, cum_gold, cum_pts, n = [], 0.0, 0, 0
    while targets and n < 100:
        n += 1
        cum_gold += base_cost * growth ** (n - 1)
        cum_pts += points_fn(n)
        while targets and cum_pts >= targets[0][0]:
            out.append((targets[0][1], n, cum_pts, cum_gold,
                        cum_gold / gold_per_min / 60))
            targets.pop(0)
    return out


# ------------------------------------------------------------------ combat
def dragon_power(mult, map_id):
    return math.floor(BASE_POWER * mult * 1.5 ** (map_id - 1))


def dragon_max_hp(power, ketahanan=0.0):
    return max(60, math.floor(12 * power * (1 + ketahanan)))


def minion_stats(map_id, rarity_name):
    r = next(x for x in MINIONS if x[0] == rarity_name)
    base_hp = round(90 * 1.8 ** (map_id - 1))
    base_dmg = round(6 * 1.8 ** (map_id - 1))
    hp = max(1, round(base_hp * r[2]))
    dmg = max(1, round(base_dmg * (0.7 + r[2] * 0.3)))
    return hp, dmg


def elite_ev(map_id):
    """HP & damage EV elite kini (80% Legendary / 20% Mythical)."""
    hp = dmg = 0.0
    for name, p in (("Legendary", 0.8), ("Mythical", 0.2)):
        h, d = minion_stats(map_id, name)
        hp += p * h
        dmg += p * d
    return hp, dmg


def ttk(hp, power):
    """(hits, detik) serangan pertama +0,35 lalu tiap 0,55; tanpa overhead."""
    hits = math.ceil(hp / power)
    return hits, 0.35 + (hits - 1) * 0.55


def survival(dragon_hp, minion_dmg):
    """(pukulan s.d. pingsan, detik) minion memukul tiap 1,4 dtk, pukulan
    pertama t=0, tanpa regen (LastHurtAt terus diperbarui)."""
    hits = math.ceil(dragon_hp / minion_dmg)
    return hits, (hits - 1) * 1.4


def faint_cascade(map_id, fainted_frac, composition=(5, 5, 5, 5, 5, 2)):
    """Simulasi diskrit tim vs 1 elite EV. frac = pangsa DPS naga pingsan
    (1=kini, 0,5=F2, 0=F1). Mengembalikan (TTK, jumlah pingsan)."""
    powers = [dragon_power(mult, map_id) for mult in composition]
    hps = [dragon_max_hp(p) for p in powers]
    max_hps = list(hps)
    revive_at = [None] * len(powers)
    e_hp, e_dmg = elite_ev(map_id)
    t, next_hit, next_minion, faints = 0.0, 0.35, 1.4, 0
    while t < 3600:
        t = min(next_hit, next_minion,
                min([r for r in revive_at if r is not None], default=1e18))
        for i, r in enumerate(revive_at):
            if r is not None and t >= r:
                hps[i], revive_at[i] = max_hps[i], None
        if t == next_minion:
            next_minion += 1.4
            for i in range(len(powers)):
                if revive_at[i] is None:
                    hps[i] -= e_dmg
                    if hps[i] <= 0:
                        revive_at[i] = t + 6
                        faints += 1
                    break
        if t == next_hit:
            next_hit += 0.55
            dmg = sum(p if revive_at[i] is None else p * fainted_frac
                      for i, p in enumerate(powers))
            e_hp -= dmg
            if e_hp <= 0:
                return t, faints
    return t, faints


# ------------------------------------------------------------------- cetak
def main():
    assert abs(sum(c for _, c, _ in EGG_RARITIES) - 100) < 0.01
    assert abs(sum(r[1] for r in MINIONS) - 100) < 0.01
    assert 3 * 52 + 3 * 24 == SKILL_TOTAL_POINTS
    print("=== PATCH 0.0.16 EKONOMI + COMBAT (SIMULATED, proposal saja) ===")
    print(f"Power tipikal: 30 telur biasa -> median jumlah multiplier top-6 "
          f"={MED:.0f} (kuartil {Q1:.0f}-{Q3:.0f}), median terkuat "
          f"x{MED_STRONGEST:.0f}; total power = 135 x 1,5^(map-1). "
          f"Overhead {OVERHEAD} dtk/kill (asumsi).")

    print("\n--- 1. RATE + AKUMULASI 15/30/60 MENIT (tanpa belanja) ---")
    print("| Map | Power | Gold/mnt normal | Gold/mnt +elite | Gems/mnt "
          "normal | Gems/mnt +elite | Potion/jam +elite |")
    print("|---|---:|---:|---:|---:|---:|---:|")
    for m in range(1, 7):
        r = BASE_RATES[m]
        print(f"| {m} | {fmt(r['power'])} | {fmt(r['gold_min'])} | "
              f"{fmt(r['blend_gold'])} | {fmt(r['gems_min'], 2)} | "
              f"{fmt(r['blend_gems'], 2)} | {fmt(r['blend_potion'] * 60, 1)} |")
    print("\n| Map | Gold 15m norm/+elite | Gold 30m | Gold 60m | "
          "Gems 15m norm/+elite | Gems 30m | Gems 60m |")
    print("|---|---|---|---|---|---|---|")
    for m in range(1, 7):
        r = BASE_RATES[m]
        cells = [f"{fmt(t * r['gold_min'])} / {fmt(t * r['blend_gold'])}"
                 for t in (15, 30, 60)]
        gems = [f"{fmt(t * r['gems_min'])} / {fmt(t * r['blend_gems'])}"
                for t in (15, 30, 60)]
        print(f"| {m} | " + " | ".join(cells + gems) + " |")
    print("\nBootstrap Map1 (target acak, normal):")
    for power, label in ((5, "Baby saja"), (15, "3 Basic"), (30, "6 Basic")):
        r = rates(1, power=power)
        print(f"  {label} power {power}: {fmt(r['gold_min'])} Gold/mnt, "
              f"{fmt(r['gems_min'], 2)} Gems/mnt, telur pertama "
              f"{fmt(300 / r['gold_min'], 1)} mnt")
    print("Sensitivitas Gold/mnt normal Map1/Map6 overhead 0,6/1,2/2,0: "
          + "; ".join("/".join(fmt(rates(m, overhead=o)["gold_min"])
                               for o in (0.6, 1.2, 2.0)) for m in (1, 6))
          + "; power x0,5/x1/x2: "
          + "; ".join("/".join(fmt(rates(m, power=typical_power(m) * f)
                                   ["gold_min"]) for f in (0.5, 1, 2))
                      for m in (1, 6)))

    print("\n--- 2A. OPSI UNLOCK (rate +elite kini; Gold/Gems per menit "
          "tidak berubah oleh opsi ini) ---")
    blend = {m: BASE_RATES[m]["blend_gold"] for m in range(1, 7)}
    normal = {m: BASE_RATES[m]["gold_min"] for m in range(1, 7)}
    for label, growth in (("kini x5", 5), ("U1 x3", 3), ("U2 x2,5", 2.5),
                          ("U3 x3,5", 3.5)):
        steps = unlock_chain(blend, growth)
        print(f"{label}: biaya " + "/".join(fmt(c) for _, c, _, _ in steps)
              + "; menit/langkah " + "/".join(fmt(t, 1) for _, _, t, _ in steps)
              + f"; kumulatif Map6 {fmt(steps[-1][3], 1)} mnt "
              f"({fmt(steps[-1][3] / 60, 1)} jam) +elite, "
              f"{fmt(unlock_chain(normal, growth)[-1][3] / 60, 1)} jam normal")
    # U4: biaya x5 tetap, GoldDrop growth 1,2 -> 1,45 (rate diskrit dihitung
    # ulang: Gold EV/kill diskalakan rasio pengali baru/lama per map).
    u4 = {}
    for m in range(1, 7):
        ratio = (1.45 / 1.2) ** (m - 1)
        u4[m] = rates(m, gold_mult_bonus=ratio)["blend_gold"]
    steps = unlock_chain(u4, 5)
    print("U4 GoldDrop x1,45/map, unlock x5 tetap: Gold/mnt +elite "
          + "/".join(fmt(u4[m]) for m in range(1, 7))
          + f"; kumulatif Map6 {fmt(steps[-1][3] / 60, 1)} jam; "
          f"telur Map6 {fmt(HATCH_COST[6])} Gold = "
          f"{fmt(HATCH_COST[6] / u4[6], 2)} mnt (kini "
          f"{fmt(HATCH_COST[6] / blend[6], 2)} mnt)")

    print("\n--- 2B. OPSI SKILL TREE / REBIRTH (jam pada rate Map6 +elite "
          f"{fmt(blend[6])} Gold/mnt; skill penuh memangkas s.d. ~1,7x) ---")
    scenarios = [
        ("kini x3, point 2+n", 3.0, lambda n: 2 + n),
        ("S1 x1,35, point 2+n (tetap)", 1.35, lambda n: 2 + n),
        ("S2 x1,6, point 4+2n", 1.6, lambda n: 4 + 2 * n),
        ("S3 x2, point 10+3n", 2.0, lambda n: 10 + 3 * n),
        ("S4 x1,8, point 2+n saja", 1.8, lambda n: 2 + n),
    ]
    for label, growth, fn in scenarios:
        rows = rebirth_scenario(growth, fn)
        print(label + ": " + "; ".join(
            f"{t} = R{n} ({pts} pt), total {fmt(g)} Gold, {fmt(h, 1)} jam"
            for t, n, pts, g, h in rows))
    # Dampak rate bila skill Kekayaan+Kekuatan penuh tercapai lebih awal.
    full = rates(6, power=typical_power(6) * 1.4, gold_mult_bonus=1.5)
    print(f"Rate Map6 +elite dengan Kekuatan maks (+40% damage) & Kekayaan "
          f"maks (+50% Gold): {fmt(full['blend_gold'])} Gold/mnt "
          f"(+{fmt(100 * (full['blend_gold'] / blend[6] - 1))}%), "
          f"{fmt(full['blend_gems'], 2)} Gems/mnt "
          f"(+{fmt(100 * (full['blend_gems'] / BASE_RATES[6]['blend_gems'] - 1))}%)")

    print("\n--- 2C. OPSI ELITE (uplift vs farming normal saja) ---")
    elite_variants = [
        ("kini respawn25 Leg/Myth", ELITE_NOW),
        ("E1 respawn60", dict(ELITE_NOW, respawn=60)),
        ("E2 reward Gold x0,4, GemChance x0,25, potion x0,25",
         dict(ELITE_NOW, gold_scale=0.4, gem_chance_scale=0.25,
              potion_scale=0.25)),
        ("E3 rarity 70% Epic/25% Leg/5% Myth",
         dict(ELITE_NOW, dist=[(3, 0.7), (4, 0.25), (5, 0.05)])),
        ("E3+E1 rarity baru + respawn45",
         dict(ELITE_NOW, respawn=45, dist=[(3, 0.7), (4, 0.25), (5, 0.05)])),
    ]
    for label, cfg in elite_variants:
        parts = []
        for m in (1, 3, 6):
            r = rates(m, elite_cfg=cfg)
            parts.append(
                f"Map{m} Gold {fmt(r['blend_gold'])}/mnt "
                f"(+{fmt(100 * (r['blend_gold'] / r['gold_min'] - 1))}%), "
                f"Gems {fmt(r['blend_gems'], 2)} "
                f"(+{fmt(100 * (r['blend_gems'] / r['gems_min'] - 1))}%), "
                f"potion {fmt(r['blend_potion'] * 60, 1)}/jam")
        print(label + ": " + "; ".join(parts))

    print("\n--- 2D. OPSI POTION LUCK (kebutuhan permanen x2 = 4/jam) ---")
    potion_variants = [
        ("kini Epic8/Leg35/Myth100%", None),
        ("P1 Epic1/Leg5/Myth20%",
         {"Epic": 0.01, "Legendary": 0.05, "Mythical": 0.20}),
        ("P2 Epic0,5/Leg2/Myth10%",
         {"Epic": 0.005, "Legendary": 0.02, "Mythical": 0.10}),
        ("P3 kini tapi durasi 5 mnt (kebutuhan 12/jam)", None),
    ]
    for label, chances in potion_variants:
        parts = []
        for m in (1, 3, 6):
            r = rates(m, potion_chances=chances)
            parts.append(f"Map{m} {fmt(r['blend_potion'] * 60, 1)}/jam +elite, "
                         f"{fmt(r['potion_min'] * 60, 1)}/jam normal")
        print(label + ": " + "; ".join(parts))
    for luck in (1, 2, 3, 6, 7.2):
        w = [c if i == 0 else c * luck
             for i, (_, c, _) in enumerate(EGG_RARITIES)]
        tot = sum(w)
        print(f"  Luck x{fmt(luck, 1)}: Basic {fmt(100 * w[0] / tot, 1)}%, "
              f"Epic+ {fmt(100 * sum(w[3:]) / tot, 2)}%, EV multiplier "
              f"{fmt(sum(x / tot * mult for x, (_, _, mult)
                         in zip(w, EGG_RARITIES)), 2)}")

    print("\n--- 2E. OPSI NAGA PINGSAN (tim tipikal: terkuat median "
          f"x{MED_STRONGEST:.0f} dari total x{MED:.0f}) ---")
    share = MED_STRONGEST / MED
    print(f"Pangsa power naga terkuat tim tipikal: {fmt(100 * share, 1)}%. "
          f"F1 pingsan=0% DPS: DPS tim turun {fmt(100 * share, 1)}% selama "
          f"pingsan (6 dtk kini); F2 pingsan=50%: turun "
          f"{fmt(50 * share, 1)}%; kini turun 0%.")
    for m in (1, 3, 6):
        power = typical_power(m)
        strongest = dragon_power(MED_STRONGEST, m)
        hp = dragon_max_hp(strongest)
        e_hp, e_dmg = elite_ev(m)
        hits, t_die = survival(hp, e_dmg)
        k_hits, t_kill = ttk(e_hp, power)
        print(f"  Map{m}: tim power {fmt(power)}, terkuat {fmt(strongest)} "
              f"HP {fmt(hp)}; elite EV HP {fmt(e_hp)} dmg {fmt(e_dmg)}/1,4dtk; "
              f"TTK elite {k_hits} hit {fmt(t_kill, 2)} dtk; terkuat pingsan "
              f"setelah {hits} pukulan elite ({fmt(t_die, 1)} dtk) bila elite "
              f"menyerang terus")

    print("  Cascade pingsan vs elite EV (komposisi asumsi [5,5,5,5,5,2] "
          "x power dasar map; pukulan minion pertama t=1,4 dtk; bangkit "
          "6 dtk HP penuh; target terkuat dulu):")
    for m in (1, 3, 6):
        for label, frac in (("kini 100%", 1.0), ("F2 50%", 0.5),
                            ("F1 0%", 0.0)):
            t_kill, faints = faint_cascade(m, frac)
            print(f"    Map{m} {label}: TTK elite {fmt(t_kill, 2)} dtk, "
                  f"{faints} kali pingsan selama pertarungan")

    print("\n--- 2F. PAKET REKOMENDASI GABUNGAN (U1 x3 + S1 x1,35 + "
          "E3/E1 respawn45 + P1 + F1) ---")
    rec_cfg = dict(ELITE_NOW, respawn=45, dist=[(3, 0.7), (4, 0.25), (5, 0.05)])
    p1 = {"Epic": 0.01, "Legendary": 0.05, "Mythical": 0.20}
    rec = {m: rates(m, elite_cfg=rec_cfg, potion_chances=p1)
           for m in range(1, 7)}
    for m in range(1, 7):
        r, b = rec[m], BASE_RATES[m]
        print(f"  Map{m}: Gold {fmt(b['blend_gold'])}->{fmt(r['blend_gold'])}/mnt "
              f"({fmt(100 * (r['blend_gold'] / b['blend_gold'] - 1))}%), "
              f"Gems {fmt(b['blend_gems'], 2)}->{fmt(r['blend_gems'], 2)}/mnt, "
              f"potion {fmt(b['blend_potion'] * 60, 1)}->"
              f"{fmt(r['blend_potion'] * 60, 1)}/jam")
    rec_gold = {m: rec[m]["blend_gold"] for m in range(1, 7)}
    steps = unlock_chain(rec_gold, 3)
    print("  Unlock x3 pada rate paket: menit/langkah "
          + "/".join(fmt(t, 1) for _, _, t, _ in steps)
          + f"; kumulatif Map6 {fmt(steps[-1][3] / 60, 1)} jam "
          f"(kini {fmt(unlock_chain(blend, 5)[-1][3] / 60, 1)} jam). "
          "F1 belum termasuk (DPS turun hanya saat ada yang pingsan).")
    rows = rebirth_scenario(1.35, lambda n: 2 + n,
                            gold_per_min=rec_gold[6])
    print("  Rebirth S1 pada rate paket Map6: " + "; ".join(
        f"{t} = R{n}, {fmt(h, 1)} jam" for t, n, _, _, h in rows))

    print("\n--- 3. COMBAT: 1 NAGA RARITY x MAP 1/3/6 "
          "(DPS solo; TTK tanpa overhead; bertahan vs 1 penyerang) ---")
    print("God contoh = Limited/Exclusive 150% power Secret map sama "
          "(asumsi patokan terkuat=Secret; God terkunci).")
    print("| Rarity | Map | Power | HP naga | DPS solo | TTK Common | "
          "TTK elite EV | Bertahan vs Common | Bertahan vs elite EV |")
    print("|---|---:|---:|---:|---:|---|---|---|---|")
    god_mult = {m: None for m in (1, 3, 6)}
    for name, _, mult in EGG_RARITIES:
        for m in (1, 3, 6):
            p = dragon_power(mult, m)
            hp = dragon_max_hp(p)
            c_hp, c_dmg = minion_stats(m, "Common")
            e_hp, e_dmg = elite_ev(m)
            _, t_c = ttk(c_hp, p)
            _, t_e = ttk(e_hp, p)
            _, s_c = survival(hp, c_dmg)
            _, s_e = survival(hp, e_dmg)
            print(f"| {name} | {m} | {fmt(p)} | {fmt(hp)} | {fmt(p / 0.55)} | "
                  f"{fmt(t_c, 2)} dtk | {fmt(t_e, 2)} dtk | {fmt(s_c, 1)} dtk | "
                  f"{fmt(s_e, 1)} dtk |")
    for m in (1, 3, 6):
        p = math.floor(dragon_power(300, m) * 1.5)
        hp = dragon_max_hp(p)
        c_hp, c_dmg = minion_stats(m, "Common")
        e_hp, e_dmg = elite_ev(m)
        _, t_c = ttk(c_hp, p)
        _, t_e = ttk(e_hp, p)
        _, s_c = survival(hp, c_dmg)
        _, s_e = survival(hp, e_dmg)
        print(f"| God 150% Secret | {m} | {fmt(p)} | {fmt(hp)} | "
              f"{fmt(p / 0.55)} | {fmt(t_c, 2)} dtk | {fmt(t_e, 2)} dtk | "
              f"{fmt(s_c, 1)} dtk | {fmt(s_e, 1)} dtk |")
    print("\nMinion per map (HP/damage):")
    for m in range(1, 7):
        cells = []
        for name, *_ in MINIONS:
            hp, dmg = minion_stats(m, name)
            cells.append(f"{name} {fmt(hp)}/{fmt(dmg)}")
        e_hp, e_dmg = elite_ev(m)
        print(f"  Map{m}: " + ", ".join(cells)
              + f"; elite EV {fmt(e_hp)}/{fmt(e_dmg)}")
    print("\nScaling: power & HP naga x1,5/map; HP & damage dasar minion "
          "x1,8/map -> TTK rarity sama x1,2/map, waktu bertahan x0,833/map "
          f"(Map6 vs Map1: TTK x{fmt(1.2 ** 5, 2)}, bertahan "
          f"x{fmt((1.5 / 1.8) ** 5, 2)}). Regen 2%/dtk setelah 5 dtk: "
          "pulih penuh dari ~0 dalam ~55 dtk; pingsan bangkit penuh 6 dtk.")


if __name__ == "__main__":
    main()
