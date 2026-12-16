#!/usr/bin/env python3
"""Audit statis 0.0.50: God uji pemilik, equip manual, tunggangan.

Bukan pengganti playtest HP: memeriksa invariant kode dan file build
agar jalur player lain tetap terkunci dan pilihan equip persisten.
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


check("God tetap Enabled=false untuk topup/event", "Enabled = false" in config)
check("owner trial hanya user pemilik", "options.OwnerTrial == true and player.UserId == OWNER_USER_ID" in server)
check("grant God menolak non-owner saat terkunci", "if not Config.GodTier.Enabled and not ownerTrial" in server)
check("tiga varian God uji", all(v in server for v in ['"Normal", "Limited", "Exclusive"']))
check("grant God idempoten", "sudah kamu miliki masing-masing satu" in server)
check("God uji Map 6", "local mapId = ownerTrial and 6" in server)
check("Exclusive uji tidak makan cap global", 'variantName == "Exclusive" and not ownerTrial' in server)
check("ID naga persisten", "Id = newDragonId" in server and "seenIds[dragonId]" in server)
check("pilihan equip tersimpan", "EquippedDragonIds" in server)
check("equip validasi kepemilikan", "if not ownedDragon then" in server)
check("equip batas slot", "#chosen >= equipLimit(data)" in server)
check("equip minimal satu", "#chosen <= 1" in server)
check("mode otomatis tersedia", 'dragonId == "AUTO"' in server)
check("koleksi lengkap RemoteFunction", "dragonCollectionRemote.OnServerInvoke" in server)
check("menu Naga tombol pasang/lepas", "Ketuk naga untuk pasang/lepas" in client)
check("tombol Tunggangi", '"Tunggangi"' in client)
check("tombol Turun", '"Turun"' in client)
check("seat tak terlihat tanpa pelana", 'seat.Name = "RideSeatNoSaddle"' in server and "seat.Transparency = 1" in server)
check("tidak ada part pelana visual", "SaddleMesh" not in server and "Pelana" not in server)
check("ride validasi Exclusive terpasang", "findEquippedGodExclusive" in server)
check("ride input analog klien", 'rideRemote:FireServer("Move", humanoid.MoveDirection)' in client)
check("turun sebelum teleport/rebuild", server.count("clearRide(player,") >= 5)
check("versi 0.0.50 client", 'versionLabel.Text = "v0.0.50"' in client)
check("versi 0.0.50 builder", "Versi 0.0.50" in builder and '"v0.0.50"' in builder)
check("remote builder lengkap", all(
    name in builder
    for name in ["DragonEquipToggle", "RideGodExclusive", "DragonCollection"]
))

place = ROOT / "HatchADragonSimulator.rbxlx"
if place.exists():
    root = ET.parse(place).getroot()
    text = place.read_text(encoding="utf-8", errors="ignore")
    check("XML build valid", root.tag == "roblox")
    check("remote tertanam di build", all(
        name in text for name in ["DragonEquipToggle", "RideGodExclusive", "DragonCollection"]
    ))
    check("versi tertanam di build", "v0.0.50" in text and "Versi 0.0.50" in text)

failed = [name for name, ok in checks if not ok]
for name, ok in checks:
    print(("PASS " if ok else "FAIL ") + name)
print(f"{len(checks) - len(failed)}/{len(checks)} lulus")
raise SystemExit(1 if failed else 0)
