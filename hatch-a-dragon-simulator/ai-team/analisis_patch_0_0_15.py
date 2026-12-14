#!/usr/bin/env python3
"""Analisis Patch 0.0.15 Hatch A Dragon Simulator: streaming + ekonomi.

HANYA analisis. Tidak mengubah src/, build_place.py, ekonomi, rarity, drop.
Sumber angka (dibaca manual, disalin persis di bawah):
- src/GameConfig.lua: BaseDragonPower=5, MaxEquipped=6, rarity telur,
  Maps Power x1.5/map, Difficulty x1.8/map, GoldDrop x1.2/map,
  HatchCost 300 x2/map, UnlockCost Map2 30.000 x5/map,
  Rebirth 75.000 x3, point R_n=2+n, SkillTree maks 52/24, total 228.
- src/MainServer.server.lua: MINION_RARITIES (baris ~1732), GEM_MAP_MULT,
  GEM_CHANCE_MAP_MULT, elite 80% Legendary/20% Mythical, GemChance elite x0.5,
  serangan pertama +0.35 dtk lalu tiap 0.55 dtk, SHOP_PRICES,
  telur GOLD x5 harga Luck x3, potion Luck x2/15 mnt.
- build_place.py: minion per map 10/14/18/22/26/30 (termasuk 1 elite),
  HP dasar round(90*1.8^(m-1)), Gold dasar round(45*1.2^(m-1)),
  respawn normal 10 dtk, elite 25 dtk, pusat map z=0,-200,...,-1000,
  spawn z=cz+48 (Map1) / cz+54 (Map2-6), farm z cz-60..cz-26 x -72..72,
  StreamingEnabled=true, MinRadius=96, TargetRadius=160.
Jalankan: python3 ai-team/analisis_patch_0_0_15.py
Output: tabel Markdown ke stdout (deterministik, seed tetap).
"""
import math
import random
import statistics
import xml.etree.ElementTree as ET
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
RBXLX = ROOT / "HatchADragonSimulator.rbxlx"
RADII = (64, 96, 112, 128, 160)  # 112 = kandidat TargetRadius kompromi
BASE_PART_CLASSES = {"Part", "MeshPart", "SpawnLocation", "WedgePart",
                     "CornerWedgePart", "TrussPart", "Seat", "VehicleSeat"}


# ---------------------------------------------------------------- streaming
def parse_parts():
    """Semua BasePart di rbxlx: (kelas, nama, posisi, ukuran, meshid, di_workspace)."""
    tree = ET.parse(RBXLX)
    parts = []

    def walk(item, in_workspace):
        cls = item.get("class")
        here = in_workspace or cls == "Workspace"
        if cls in BASE_PART_CLASSES:
            props = item.find("Properties")
            name = pos = size = meshid = None
            if props is not None:
                for p in props:
                    pname = p.get("name")
                    if pname == "Name":
                        name = p.text
                    elif pname == "CFrame":
                        pos = tuple(float(p.find(t).text) for t in "XYZ")
                    elif pname == "Size":
                        size = tuple(float(p.find(t).text) for t in "XYZ")
                    elif pname == "MeshId":
                        url = p.find("url")
                        meshid = url.text if url is not None else p.text
            if pos:
                parts.append(dict(cls=cls, name=name, pos=pos, size=size,
                                  meshid=meshid, ws=here))
        for child in item.findall("Item"):
            walk(child, here)

    for item in tree.getroot().findall("Item"):
        walk(item, False)
    return parts


def dist(a, b):
    return math.dist(a, b)


def count_radius(parts, center, radius):
    inside = [p for p in parts if dist(p["pos"], center) <= radius]
    mesh = [p for p in inside if p["cls"] == "MeshPart"]
    return len(inside), len(mesh), len({p["meshid"] for p in mesh})


def streaming_tables(parts):
    ws = [p for p in parts if p["ws"]]
    print(f"Total BasePart rbxlx: {len(parts)} "
          f"(Part {sum(p['cls']=='Part' for p in parts)}, "
          f"MeshPart {sum(p['cls']=='MeshPart' for p in parts)}, "
          f"SpawnLocation {sum(p['cls']=='SpawnLocation' for p in parts)}); "
          f"di Workspace {len(ws)} "
          f"(MeshPart {sum(p['cls']=='MeshPart' for p in ws)}, "
          f"MeshId unik {len({p['meshid'] for p in ws if p['meshid']})}); "
          f"di luar Workspace {len(parts)-len(ws)} (template ServerStorage).")
    spawns = {}
    for p in ws:
        if p["name"] == "SpawnLocation":
            spawns[1] = p["pos"]
        elif p["name"] and p["name"].startswith("World") \
                and p["name"].endswith("Spawn"):
            spawns[int(p["name"][5])] = p["pos"]
        elif p["name"] == "HomeSpawn":
            spawns["Home"] = p["pos"]
    print("Spawn terbaca dari rbxlx:", spawns)
    centers = {m: (0.0, 0.0, -200.0 * (m - 1)) for m in range(1, 7)}
    print("\nJarak antar pusat map (stud):")
    for a in range(1, 7):
        print(f"  Map{a}: " + " ".join(
            f"{dist(centers[a], centers[b]):.0f}" for b in range(1, 7)))
    print(f"  Pusat Map1 ke World Home (260,-12): "
          f"{dist(centers[1], (260, 0, -12)):.0f}; "
          f"spawn Map1 ke HomeSpawn: {dist(spawns[1], spawns['Home']):.0f}")
    for label, points in (
            ("SPAWN", {m: spawns[m] for m in range(1, 7)}),
            ("TENGAH FARMING (0,cz-43)",
             {m: (0.0, 2.0, -200.0 * (m - 1) - 43) for m in range(1, 7)})):
        print(f"\n### Part+mesh Workspace dalam radius dari {label} "
              f"(total (mesh; MeshId unik), % dari {len(ws)})")
        print("| Map | Titik | " + " | ".join(f"r={r}" for r in RADII) + " |")
        print("|---|---|" + "---|" * len(RADII))
        for m in range(1, 7):
            cells = []
            for r in RADII:
                n, mesh, uniq = count_radius(ws, points[m], r)
                cells.append(f"{n} ({mesh};{uniq}) {100*n/len(ws):.1f}%")
            pt = points[m]
            print(f"| {m} | ({pt[0]:.0f},{pt[2]:.0f}) | " + " | ".join(cells) + " |")
    n, mesh, uniq = count_radius(ws, spawns["Home"], 96)
    print(f"\nWorld Home spawn r=96: {n} part+mesh ({mesh} mesh, {uniq} MeshId unik); "
          f"r=64: {count_radius(ws, spawns['Home'], 64)[0]}; "
          f"r=128: {count_radius(ws, spawns['Home'], 128)[0]}; "
          f"r=160: {count_radius(ws, spawns['Home'], 160)[0]}")
    # Berapa part map tetangga ikut masuk: pisah per pita z 200 stud.
    def band(p):
        if p["pos"][0] > 150:
            return "Home"
        return max(1, min(6, round(-p["pos"][2] / 200) + 1))
    for m in range(1, 7):
        farm = (0.0, 2.0, -200.0 * (m - 1) - 43)
        for r in (96, 128, 160):
            inside = [p for p in ws if dist(p["pos"], farm) <= r]
            foreign = [p for p in inside if band(p) != m]
            print(f"Farm Map{m} r={r}: {len(inside)} total, "
                  f"{len(foreign)} dari pita map lain/Home "
                  f"({100*len(foreign)/max(1,len(inside)):.0f}%)")
    # Ukuran part terbesar: hitung-pusat meremehkan part raksasa.
    big = sorted(ws, key=lambda p: max(p["size"] or (0,)), reverse=True)[:5]
    print("Part terpanjang:", [(p["name"], p["size"], p["pos"]) for p in big])


# ------------------------------------------------------------------ ekonomi
EGG_RARITIES = [  # (chance%, power mult) GameConfig.Rarities
    (60, 1), (25, 2), (13.500135, 5), (1.3500135, 10),
    (0.13500135, 25), (0.013500135, 100), (0.0013500135, 300)]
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
OVERHEAD = 1.2  # dtk/kill: pilih target + jalan + sentuh (asumsi, diuji sensitivitas)


def typical_power_mult_sum(hatches=30, trials=20000, seed=42):
    """Median jumlah multiplier 6 naga terkuat hasil `hatches` telur biasa."""
    rng = random.Random(seed)
    total = sum(c for c, _ in EGG_RARITIES)
    vals = []
    for _ in range(trials):
        ds = []
        for _ in range(hatches):
            roll, acc = rng.random() * total, 0.0
            for chance, mult in EGG_RARITIES:
                acc += chance
                if roll <= acc:
                    ds.append(mult)
                    break
        vals.append(sum(sorted(ds, reverse=True)[:6]))
    vals.sort()
    return statistics.median(vals), vals[len(vals) // 4], vals[3 * len(vals) // 4]


def kill_profile(map_id, power, elite=False, overhead=OVERHEAD):
    """EV per kill: waktu, Gold, Gems, potion, HP. Random target, tanpa skill."""
    base_hp = round(90 * 1.8 ** (map_id - 1))
    base_gold = round(45 * 1.2 ** (map_id - 1))
    if elite:
        dist_r = [(MINIONS[4], 0.8), (MINIONS[5], 0.2)]
    else:
        dist_r = [(r, r[1] / 100) for r in MINIONS]
    ev = dict(time=0.0, gold=0.0, gems=0.0, potion=0.0, hp=0.0, hits=0.0)
    for (_, _, scale, gold_mult, gem_ch, g_min, g_max, potion), prob in dist_r:
        hp = max(1, round(base_hp * scale))
        hits = math.ceil(hp / power)
        # serangan pertama +0.35 dtk, berikutnya tiap 0.55 dtk (MainServer)
        t = overhead + 0.35 + (hits - 1) * 0.55
        gold = max(1, round(base_gold * gold_mult))
        gem_ev = (gem_ch * GEM_CHANCE_MAP_MULT[map_id - 1]
                  * (0.5 if elite else 1)
                  * (g_min + g_max) / 2 * GEM_MAP_MULT[map_id - 1])
        ev["time"] += prob * t
        ev["gold"] += prob * gold
        ev["gems"] += prob * gem_ev
        ev["potion"] += prob * potion
        ev["hp"] += prob * hp
        ev["hits"] += prob * hits
    return ev


def rates(map_id, power, overhead=OVERHEAD):
    """Gold/Gems per menit: (a) normal saja, (b) campur elite tiap respawn."""
    n = kill_profile(map_id, power, elite=False, overhead=overhead)
    e = kill_profile(map_id, power, elite=True, overhead=overhead)
    kills_min = 60 / n["time"]
    # Kapasitas slot normal: tiap slot siklus kill+respawn 10 dtk.
    slots = MINION_COUNT[map_id] - 1
    cap = slots * 60 / (n["time"] + 10)
    # Elite: siklus = waktu bunuh + respawn 25 dtk; sisa waktu farming normal.
    cycle = e["time"] + 25
    blend_gold = (e["gold"] + (25 / n["time"]) * n["gold"]) / cycle * 60
    blend_gems = (e["gems"] + (25 / n["time"]) * n["gems"]) / cycle * 60
    blend_potion = (e["potion"] + (25 / n["time"]) * n["potion"]) / cycle * 60
    return dict(normal=n, elite=e, kills_min=kills_min, cap=cap,
                gold_min=kills_min * n["gold"], gems_min=kills_min * n["gems"],
                potion_min=kills_min * n["potion"],
                blend_gold=blend_gold, blend_gems=blend_gems,
                blend_potion=blend_potion, cycle=cycle)


def fmt(x):
    return f"{x:,.0f}".replace(",", ".")


def economy_tables():
    med, q1, q3 = typical_power_mult_sum()
    print(f"\nPower tipikal: 30 telur biasa -> median jumlah multiplier top-6 "
          f"={med:.0f} (kuartil {q1:.0f}-{q3:.0f}); total power = 5 x {med:.0f} "
          f"x 1.5^(map-1) = {5*med:.0f} x 1.5^(map-1). Overhead {OVERHEAD} dtk/kill.")
    rows = {}
    print("\n| Map | Power | HP EV/kill | Gold EV/kill | dtk/kill | kill/mnt | "
          "Gold/mnt normal | Gold/mnt +elite | Gems/mnt normal | Gems/mnt +elite | "
          "potion/jam +elite |")
    print("|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|")
    for m in range(1, 7):
        power = 5 * med * 1.5 ** (m - 1)
        r = rates(m, power)
        rows[m] = (power, r)
        print(f"| {m} | {fmt(power)} | {fmt(r['normal']['hp'])} | "
              f"{r['normal']['gold']:.1f} | {r['normal']['time']:.2f} | "
              f"{r['kills_min']:.1f} (kap {r['cap']:.0f}) | {fmt(r['gold_min'])} | "
              f"{fmt(r['blend_gold'])} | {r['gems_min']:.2f} | {r['blend_gems']:.2f} | "
              f"{r['blend_potion']*60:.1f} |")
    print("\nAkumulasi farming terus (tanpa belanja), Gold normal / +elite; Gems +elite:")
    print("| Map | Gold 15m | Gold 30m | Gold 60m | Gems 15m | Gems 30m | Gems 60m |")
    print("|---|---:|---:|---:|---:|---:|---:|")
    for m in range(1, 7):
        r = rows[m][1]
        print(f"| {m} | {fmt(15*r['gold_min'])} / {fmt(15*r['blend_gold'])} | "
              f"{fmt(30*r['gold_min'])} / {fmt(30*r['blend_gold'])} | "
              f"{fmt(60*r['gold_min'])} / {fmt(60*r['blend_gold'])} | "
              f"{15*r['blend_gems']:.0f} | {30*r['blend_gems']:.0f} | "
              f"{60*r['blend_gems']:.0f} |")
    print("\nWaktu capai (menit farming di map itu, rate +elite; normal dalam kurung):")
    print("| Map | 1 telur | 1 telur GOLD (x5) | 30 telur | unlock map berikut | "
          "Rebirth-1 75rb |")
    print("|---|---:|---:|---:|---:|---:|")
    for m in range(1, 7):
        r = rows[m][1]
        nxt = (f"{UNLOCK_COST[m+1]/r['blend_gold']:.1f} ({UNLOCK_COST[m+1]/r['gold_min']:.1f})"
               if m < 6 else "-")
        print(f"| {m} | {HATCH_COST[m]/r['blend_gold']:.2f} | "
              f"{5*HATCH_COST[m]/r['blend_gold']:.2f} | "
              f"{30*HATCH_COST[m]/r['blend_gold']:.1f} | {nxt} | "
              f"{75000/r['blend_gold']:.1f} ({75000/r['gold_min']:.1f}) |")
    # Rantai unlock kumulatif dari Map1 (rate tipikal tiap map, +elite).
    cum = cum_eggs = 0.0
    print("\nRantai unlock kumulatif (+elite, tanpa belanja lain):")
    for m in range(1, 6):
        t = UNLOCK_COST[m + 1] / rows[m][1]["blend_gold"]
        cum += t
        cum_eggs += t + 30 * HATCH_COST[m] / rows[m][1]["blend_gold"]
        print(f"  buka Map{m+1}: +{t:.1f} mnt di Map{m}; kumulatif {cum:.1f} mnt "
              f"({cum/60:.2f} jam); bila +30 telur tiap map: {cum_eggs:.1f} mnt "
              f"({cum_eggs/60:.2f} jam)")
    print("\nElite per map (EV): HP, Gold, Gems, potion, dtk bunuh, siklus+respawn:")
    for m in range(1, 7):
        e = rows[m][1]["elite"]
        print(f"  Map{m}: HP {fmt(e['hp'])}, Gold {fmt(e['gold'])}, "
              f"Gems {e['gems']:.2f}, potion {e['potion']:.2f}, "
              f"{e['time']:.1f} dtk, siklus {rows[m][1]['cycle']:.1f} dtk, "
              f"uplift Gold vs normal "
              f"{100*(rows[m][1]['blend_gold']/rows[m][1]['gold_min']-1):.0f}%")
    print("\nToko Gems: menit farming (+elite) untuk Potion 25 / Trail 100 / "
          "AutoHatch 200 / Slot 150+300+600:")
    for m in range(1, 7):
        g = rows[m][1]["blend_gems"]
        print(f"  Map{m}: {25/g:.1f} / {100/g:.1f} / {200/g:.1f} / "
              f"{150/g:.1f}+{300/g:.1f}+{600/g:.1f} mnt "
              f"(total slot {1050/g:.1f} mnt)")
    # Skill tree via Rebirth: biaya Gold kumulatif per target point.
    print("\nSkill tree: Rebirth ke-n biaya 75rb x3^(n-1), point 2+n "
          "(Gold direset 0 tiap Rebirth, jadi biaya harus difarming ulang):")
    cum_gold, cum_pts, n = 0, 0, 0
    targets = {3: "R1", 24: "1 skill maks-5 penuh", 52: "1 skill maks-10 penuh",
               228: "seluruh tree"}
    best = rows[6][1]["blend_gold"]
    while cum_pts < 228:
        n += 1
        cum_gold += 75000 * 3 ** (n - 1)
        cum_pts += 2 + n
        for t, label in list(targets.items()):
            if cum_pts >= t:
                print(f"  {label}: {n} Rebirth, {cum_pts} point, total farming "
                      f"{fmt(cum_gold)} Gold = {cum_gold/best/60:.1f} jam "
                      f"di rate Map6+elite")
                del targets[t]
    # Sensitivitas overhead & power, Map1 dan Map6.
    print("\nSensitivitas Gold/mnt normal (overhead 0.6/1.2/2.0 dtk; "
          "power x0.5/x1/x2 pada overhead 1.2):")
    for m in (1, 6):
        power = rows[m][0]
        oh = [rates(m, power, overhead=o)["gold_min"] for o in (0.6, 1.2, 2.0)]
        pw = [rates(m, power * f)["gold_min"] for f in (0.5, 1, 2)]
        print(f"  Map{m}: overhead " + "/".join(fmt(x) for x in oh) +
              "; power " + "/".join(fmt(x) for x in pw))
    # Bootstrap Map1: hanya Baby Dragon power 5, target acak vs hindari langka.
    for power, label in ((5, "Baby saja"), (15, "3 Basic"), (30, "6 Basic")):
        r = rates(1, power)
        print(f"Bootstrap Map1 {label} power {power}: {r['normal']['time']:.1f} "
              f"dtk/kill acak, Gold/mnt {fmt(r['gold_min'])}, telur pertama "
              f"{300/r['gold_min']:.1f} mnt (target acak; menghindari "
              f"Epic+ mempercepat jauh)")
    # EV power per telur & bonus Gems hatch.
    ev_mult = sum(c / 100 * mult for c, mult in EGG_RARITIES)
    print(f"\nEV multiplier power per telur biasa: {ev_mult:.3f}; "
          f"EV bonus Gems hatch: "
          f"{0.0013500135*5 + 0.00013500135*25 + 0.000013500135*100:.4f}/telur")
    # RollRarity: Basic tetap, Uncommon+ dikali luck lalu dinormalisasi.
    for luck in (1, 2, 3, 6, 7.2):
        w = [c if i == 0 else c * luck
             for i, (c, _) in enumerate(EGG_RARITIES)]
        tot = sum(w)
        print(f"  Luck x{luck}: Basic {100*w[0]/tot:.1f}%, "
              f"Epic+ {100*sum(w[3:])/tot:.2f}%, EV multiplier "
              f"{sum(x/tot*m for x, (_, m) in zip(w, EGG_RARITIES)):.3f}")


if __name__ == "__main__":
    streaming_tables(parse_parts())
    economy_tables()
