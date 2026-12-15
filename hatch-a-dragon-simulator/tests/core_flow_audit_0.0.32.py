#!/usr/bin/env python3
"""Audit 0.0.32: 12 poin all-in-one + aturan terlindungi."""
import pathlib, re, sys
R=pathlib.Path(__file__).resolve().parent.parent
srv=(R/"src/MainServer.server.lua").read_text(); cli=(R/"src/HudClient.client.lua").read_text()
cfg=(R/"src/GameConfig.lua").read_text(); bld=(R/"build_place.py").read_text()
c=[]
def chk(n,cond): c.append((n,bool(cond))); print(("PASS " if cond else "FAIL ")+n)
chk("1 world/zona+panah progresi","progression032" in bld and "P32Arrow" in bld)
chk("2 plaza info","P32Info" in bld)
chk("3 egg stand prompt+chance billboard","Tetaskan Telur" in srv and "60%" in bld or "Basic 60" in bld)
chk("4 gerbang harga+mulus anti double","smoothGateTeleport" in srv and "gateBusy" in srv and "30.000" in bld)
chk("5 aura tier, God terkunci","Enabled = false" in cfg)
chk("6 formasi+stuck reset","FOLLOW_OFFSETS" in srv and "StuckCheckAt" in srv)
chk("7 egg wobble+koin terbang","wobble" in srv)
chk("8 HUD membulat tombol besar","UICorner" in cli and "v0.0.32" in cli)
chk("9 lighting cerah tanpa shadow berat",'GlobalShadows", False' in bld and "1.22" in bld)
chk("10 streaming+cap partikel","StreamingEnabled" in bld and "burstWindowCount > 20" in srv)
chk("11 debounce+leak cleanup","gateBusy[player] = nil" in srv and "BindToClose" in srv)
chk("12 debug unlock-all+teleport map owner-only",
    all(a in srv for a in ("UnlockAll","TeleportMap6")) and "player.UserId ~= OWNER_USER_ID" in srv
    and "Buka Semua Map" in cli)
for n,p in [("Basic","60"),("Uncommon","25"),("Rare","13.5"),("Epic","1.35"),
            ("Legendary","0.135"),("Mythical","0.0135"),("Secret","0.00135")]:
    chk(f"rarity {n} {p}%",p in cfg)
chk("versi 0.0.32 build","v0.0.32" in bld and "Versi 0.0.32" in bld)
chk("hanya minion ditarget melawan","targetingPlayer" in srv)
f=[n for n,ok in c if not ok]; print(f"\n{len(c)-len(f)} passed, {len(f)} failed")
sys.exit(1 if f else 0)
