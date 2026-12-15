#!/usr/bin/env python3
"""Audit 0.0.39 kode saja: gold 8x, mesin gold, hatch 1-3, klik
area farming, animasi serangan, template baru, aturan terlindungi
dibandingkan .bak038."""
import pathlib
import re
import sys

R = pathlib.Path(__file__).resolve().parent.parent
srv = (R / "src/MainServer.server.lua").read_text()
cli = (R / "src/HudClient.client.lua").read_text()
anim = (R / "src/AnimClient.client.lua").read_text()
cfg = (R / "src/GameConfig.lua").read_text()
old_srv = (R / "src/MainServer.server.lua.bak038").read_text()
old_cfg = (R / "src/GameConfig.lua.bak038").read_text()
c = []


def chk(name, cond):
    c.append((name, bool(cond)))
    print(("PASS " if cond else "FAIL ") + name)


def nums(pattern, text):
    return re.findall(pattern, re.sub(r"\s+", "", text))


# Aturan terlindungi tidak berubah dari .bak038
chk("rarity chance tak berubah",
    nums(r"Chance=([\\d.]+)", cfg) == nums(r"Chance=([\\d.]+)", old_cfg))
chk("hatch/unlock cost tak berubah",
    nums(r"HatchCost=(\\d+),UnlockCost=(\\d+)", cfg)
    == nums(r"HatchCost=(\\d+),UnlockCost=(\\d+)", old_cfg))
chk("skill percents/caps tak berubah",
    nums(r"LevelPercents=\\{([^}]+)\\}", cfg)
    == nums(r"LevelPercents=\\{([^}]+)\\}", old_cfg)
    and nums(r"Kekayaan=([\\d.]+),Kekuatan=([\\d.]+)", cfg)
    == nums(r"Kekayaan=([\\d.]+),Kekuatan=([\\d.]+)", old_cfg))
chk("GemChance minion tak berubah (maks 60%)",
    nums(r"GemChance=([\\d.]+)", srv)
    == nums(r"GemChance=([\\d.]+)", old_srv)
    and "math.min(0.6" in srv)
chk("God terkunci topup/event", "Enabled = false" in cfg)

# 1 telur gold
chk("gold 8x config", "GoldEggCostMultiplier = 8" in cfg)
chk("gold power 1,5-1,7 roll simpan",
    "GoldPowerMin = 1.5" in cfg and "GoldPowerMax = 1.7" in cfg
    and "dragon.GoldPower = Config.RollGoldPower" in srv
    and "ClampGoldPower(dragon.GoldPower)" in srv)
chk("flag Gold + tint emas",
    "dragon.Gold = true" in srv and "Config.GoldColor" in srv
    and "★GOLD" in srv)
chk("tidak ada Luck x3 / harga 5x gold",
    "(isGold and 3 or 1)" not in srv and "(isGold and 5 or 1)" not in srv
    and "* 5) .. \" Gold, Luck" not in srv)

# 2 mesin gold
chk("remote+prompt mesin gold",
    'getOrCreateRemote("GoldMachine")' in srv
    and "GoldMachinePrompt" in srv and "GoldMachineButton" in cli)
chk("mesin World4 validasi lokasi",
    "GoldMachineMapId = 4" in cfg and "goldMachinePart" in srv)
chk("mesin 10=100% n/10 konsumsi gagal",
    "GoldMachineSuccessChance" in cfg
    and "used / GameConfig.GoldMachineDragonCost" in cfg
    and "terkonsumsi" in srv and "terkonsumsi" in cli)
chk("mesin atomik anti-duplikasi + rate limit",
    "goldMachineBusy" in srv and '"goldMachine"' in srv
    and "1.5" in srv)
chk("mesin tolak gold/God, identik map+rarity",
    'dragon.Gold ~= true and dragon.Rarity == rarityName' in srv)

# 3 hatch 1-3
chk("hatch maks 3, 5/10/Max terkunci",
    "MaxHatchCountNow = 3" in cfg and "🔒" in cli
    and "IsHatchCountAllowed" in srv)
chk("server validasi jumlah+saldo total",
    "unitCost * count" in srv and "data.Gold < hatchCost" in srv)
chk("animasi telur retak klien",
    "playHatchCrack" in cli and "hatchAnim" in srv
    and "CrackingEgg" in cli)

# 4 klik minion + zona baru
chk("farm zone 52% X-80..80 Z cz-70..cz+10",
    "X1 = -80, X2 = 80, Z1 = cz - 70, Z2 = cz + 10" in srv)
chk("klik jarak area penuh 220", "MaxActivationDistance = 220" in srv)
chk("validasi area/map sama tetap", "isInFarmZone(root.Position, minionMapId)" in srv)
chk("tanpa batas jarak 55 target",
    "Magnitude > 55" not in srv and "Magnitude <= 55" not in srv)
chk("hanya target melawan balik", "targetingPlayer" in srv)

# 5 animasi serangan
chk("state serangan server->klien",
    '"Bite"' in srv and '"Breath"' in srv and "AttackAt" in srv
    and "AttackState" in anim)
chk("gigit lunge rahang klien", "biteLunge" in anim and "jawOpen" in anim)
chk("sembur elemen per map klien",
    "ClientDragonBreath" in anim and "ElementColorForMap" in anim)
chk("kibasan sayap klien", "gust" in anim)
chk("minion lunge dua lengan + recoil",
    "LeftArm" in anim and "RightArm" in anim
    and "HurtAtServer" in anim and '"Lunge"' in srv)
chk("engsel generik pivot attribute",
    "PivotOffset" in srv and "PivotOffset" in anim
    and "BaseRelCFrame" in srv)

# 6 template baru
chk("template naga map_rarityKey",
    '"DragonTemplate" .. mapId .. "_" .. key' in srv
    and "god_" in cfg)
chk("fallback template lama",
    "dragonTemplates[mapId]" in srv and "FallbackParts" in srv)
chk("template minion map/rarity fallback lama",
    "MinionTemplate" in srv and "VisualFallback" in srv
    and "swapMinionVisual" in srv)
chk("bagian Body/Wing/Tail/LowerJaw",
    all(x in srv for x in ['"Body"', '"LeftWing"', '"Tail"', '"LowerJaw"']))

f = [n for n, ok in c if not ok]
print(f"\n{len(c)-len(f)} passed, {len(f)} failed")
sys.exit(1 if f else 0)
