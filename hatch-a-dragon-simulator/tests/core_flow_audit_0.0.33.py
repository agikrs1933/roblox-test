#!/usr/bin/env python3
"""Audit 0.0.33 bangun ulang visual total + aturan terlindungi."""
import pathlib,sys
R=pathlib.Path(__file__).resolve().parent.parent
srv=(R/"src/MainServer.server.lua").read_text(); cli=(R/"src/HudClient.client.lua").read_text()
cfg=(R/"src/GameConfig.lua").read_text(); bld=(R/"build_place.py").read_text()
c=[]
def chk(n,cond): c.append((n,bool(cond))); print(("PASS " if cond else "FAIL ")+n)
chk("plaza radial mint-pink","R33Wedge" in bld and "(140, 235, 205)" in bld)
chk("patung naga emas","R33Statue" in bld and "(255, 205, 80)" in bld)
chk("stall telur kanopi podium emas","StallPost" in bld and "GoldTier" in bld)
chk("portal pusaran bergembok","R33Swirl" in bld and "R33Lock" in bld and "R33Chain" in bld)
chk("fondasi lama diganti","rebuild033(ws)" in bld and "    grand031(ws)" not in bld and "    design(ws)" not in bld)
chk("naga chunky mesh baru","133682221358826" in (R/"mesh_asset_ids.json").read_text() and "96715753604580" in (R/"mesh_asset_ids.json").read_text())
chk("sayap galaxy rarity tinggi","WingStar" in srv)
chk("UI pill gradien berlabel","128, 0, 46" in cli and '"Naga"' in cli and "v0.0.33" in cli)
chk("lighting siang saturasi","1.32" in bld and "0.34" in bld)
chk("streaming ringan","StreamingEnabled" in bld and "StreamingMinRadius\", 70" in bld)
chk("debug pemilik unlock teleport","UnlockAll" in srv and "player.UserId ~= OWNER_USER_ID" in srv)
chk("God terkunci","Enabled = false" in cfg)
for n,p in [("Basic","60"),("Uncommon","25"),("Rare","13.5"),("Epic","1.35"),("Legendary","0.135"),("Mythical","0.0135"),("Secret","0.00135")]:
    chk(f"rarity {n} {p}%",p in cfg)
chk("versi 0.0.33","v0.0.33" in bld and "Versi 0.0.33" in bld)
chk("hanya minion ditarget","targetingPlayer" in srv)
f=[n for n,ok in c if not ok]; print(f"\n{len(c)-len(f)} passed, {len(f)} failed"); sys.exit(1 if f else 0)
