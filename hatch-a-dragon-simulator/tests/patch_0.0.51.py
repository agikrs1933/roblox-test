#!/usr/bin/env python3
"""Audit statis 0.0.51: God otomatis pemilik, reveal solid, hatch dari telur map.

Bukan pengganti playtest HP pemilik.
"""
from pathlib import Path
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parents[1]
server = (ROOT / "src/MainServer.server.lua").read_text(encoding="utf-8")
client = (ROOT / "src/HudClient.client.lua").read_text(encoding="utf-8")
config = (ROOT / "src/GameConfig.lua").read_text(encoding="utf-8")
builder = (ROOT / "build_place.py").read_text(encoding="utf-8")

checks = []


def check(name, condition):
    checks.append((name, bool(condition)))


# God otomatis pemilik
check("God tetap Enabled=false player lain", "Enabled = false" in config)
check("auto grant saat join pemilik",
      "if player.UserId == OWNER_USER_ID then" in server
      and "grantOwnerTrialGods(player, true)" in server)
check("auto grant setelah data dimuat",
      server.index("playerData[player] = loaded")
      < server.index("grantOwnerTrialGods(player, true)"))
check("tiga varian God", all(v in server for v in ['"Normal", "Limited", "Exclusive"']))
check("grant idempoten", "sudah kamu miliki masing-masing satu" in server)
check("tombol Debug God tetap ada", "GrantOwnerTrialGods" in server
      and "Ambil God N/L/E (uji)" in client)
check("menu Naga tampilkan God", 'rarityText = "God " .. tostring(dragon.GodVariant)' in client)

# Reveal solid
check("reveal frame solid", "reveal.BackgroundTransparency = 0" in client
      and "reveal.ZIndex = 45" in client)
check("reveal label solid", "label.BackgroundTransparency = 0" in client
      and "label.ZIndex = 46" in client)
check("reveal solid tiap tampil", client.count("reveal.BackgroundTransparency = 0") >= 2)
check("builder reveal label solid", builder.count("# 0.0.51 solid") >= 3)

# Menu Telur kanan dihapus, hatch dari telur map
check("tidak ada eggButton kanan", "eggButton" not in client and "EggButton" not in client)
check("kolom kanan 4 tombol",
      "local sideButtonsInOrder = { dragonButton, shopButton, skillButton, rebirthButton }" in client)
check("remote OpenEggHatch server", 'getOrCreateRemote("OpenEggHatch")' in server)
check("remote OpenEggHatch builder", 'Item("RemoteEvent", "OpenEggHatch")' in builder)
check("klik telur normal buka panel", "openEggHatchRemote:FireClient(player, mapId, false)" in server)
check("klik telur gold buka panel", "openEggHatchRemote:FireClient(player, mapId, true)" in server)
check("prompt tidak hatch langsung", "hatchEgg(player, mapId)" not in server
      and "hatchEgg(player, mapId, true)" not in server)
check("panel pilihan hatch normal", '"HatchNormalButton"' in client
      and "hatchRemote:FireServer(selectedEggMap, false, selectedHatchCount)" in client)
check("panel pilihan hatch gold 8x", '"HatchGoldButton"' in client
      and "hatchRemote:FireServer(selectedEggMap, true, selectedHatchCount)" in client
      and "(8x)" in client)
check("hatch 1-3 sekarang", "MaxHatchCountNow = 3" in config)
check("hatch 5/10/Max terkunci tampil", "Hatch x5 / x10 / Max" in client)
check("server validasi dekat telur", "nearEggStand(player, mapId, isGold == true)" in server)
check("guide tanpa menu Telur", "Ketuk menu Telur" not in client)
check("versi 0.0.51 client", 'versionLabel.Text = "v0.0.51"' in client)
check("versi 0.0.51 builder", "Versi 0.0.51" in builder and '"v0.0.51"' in builder)

place = ROOT / "HatchADragonSimulator.rbxlx"
if place.exists():
    root = ET.parse(place).getroot()
    text = place.read_text(encoding="utf-8", errors="ignore")
    check("XML build valid", root.tag == "roblox")
    check("OpenEggHatch tertanam build", "OpenEggHatch" in text)
    check("versi tertanam build", "v0.0.51" in text and "Versi 0.0.51" in text)
    check("tidak ada EggButton di build", "EggButton" not in text)

failed = [name for name, ok in checks if not ok]
for name, ok in checks:
    print(("PASS " if ok else "FAIL ") + name)
print(f"{len(checks) - len(failed)}/{len(checks)} lulus")
raise SystemExit(1 if failed else 0)
