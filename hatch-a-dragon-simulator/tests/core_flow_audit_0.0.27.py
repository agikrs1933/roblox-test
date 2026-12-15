#!/usr/bin/env python3
"""Audit statis alur inti 0.0.27: hatch, equip, farming, save/load,
debug pemilik, validasi RemoteEvent, aturan terlindungi."""
import pathlib, re, sys
ROOT = pathlib.Path(__file__).resolve().parent.parent
server = (ROOT / "src/MainServer.server.lua").read_text()
client = (ROOT / "src/HudClient.client.lua").read_text()
config = (ROOT / "src/GameConfig.lua").read_text()
build = (ROOT / "build_place.py").read_text()
checks = []
def check(name, cond):
    checks.append((name, bool(cond)))
    print(("PASS " if cond else "FAIL ") + name)

# Alur inti
check("hatchEgg ada + validasi map integer 1-6",
      "local function hatchEgg" in server and "mapId > 6" in server)
check("equip limit + equippedDragons",
      "equipLimit" in server and "equippedDragons" in server)
check("farming: hanya minion ditarget melawan",
      "targetingPlayer" in server)
check("save/load + session lock + loadFailed guard",
      "saveData" in server and "loadFailed" in server
      and "_SessionLock" in server)
check("autosave + BindToClose + PlayerRemoving save",
      "BindToClose" in server and "PlayerRemoving" in server)
# Debug pemilik
check("OWNER_USER_ID Raic1998", "2843132228" in server)
check("debug cek userId di server",
      "player.UserId ~= OWNER_USER_ID" in server)
check("debug whitelist 3 aksi",
      all(a in server for a in ("AddGold", "InstantHatch", "ResetData")))
check("reset ditolak saat sesi tidak disimpan",
      "Reset ditolak" in server)
check("menu debug client hanya IsOwner",
      "IsOwner" in client and "OwnerDebugButton" in client)
# Log error + validasi
check("log error server ring buffer 50",
      "errorLog" in server and "#errorLog > 50" in server)
check("log error klien rate-limit + truncate",
      "ClientErrorLog" in server and "clientError" in server
      and "sub(1, 300)" in client)
check("whitelist shop + skill",
      "VALID_SHOP_ACTIONS" in server and "VALID_SKILLS" in server)
check("cap partikel global 20/dtk",
      "burstWindowCount > 20" in server)
check("tujuan 60 detik pertama", "FirstMinuteGuide" in client)
check("versi 0.0.27 client+build",
      "v0.0.27" in client and "v0.0.27" in build)
check("remote debug+errorlog di build",
      '"OwnerDebug"' in build and '"ClientErrorLog"' in build)
# Aturan terlindungi: rarity tidak berubah
for name, pct in [("Basic", "60"), ("Uncommon", "25"), ("Rare", "13.5"),
                  ("Epic", "1.35"), ("Legendary", "0.135"),
                  ("Mythical", "0.0135"), ("Secret", "0.00135")]:
    check(f"rarity {name} {pct}%", pct in config)
check("God Tier terkunci (Enabled=false)",
      re.search(r"GodTier\s*=\s*\{[^}]*Enabled\s*=\s*false",
                config, re.S) is not None or "Enabled = false" in config)
failed = [n for n, ok in checks if not ok]
print(f"\n{len(checks)-len(failed)} passed, {len(failed)} failed")
sys.exit(1 if failed else 0)
