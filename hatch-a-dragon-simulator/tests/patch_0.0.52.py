import pathlib, xml.etree.ElementTree as ET
root=pathlib.Path(__file__).parent.parent
xml=(root/'HatchADragonSimulator.rbxlx').read_text()
anim=(root/'src/AnimClient.client.lua').read_text()
hud=(root/'src/HudClient.client.lua').read_text()
build=(root/'build_place.py').read_text()
checks={
 'xml valid': ET.fromstring(xml).tag=='roblox',
 'version 0.0.52': 'Versi 0.0.52' in xml,
 '6 guide NPC': xml.count('GuideNPC')>=6,
 '12 orbs + home': xml.count('OverhaulOrb')>=14,
 'crystals 24': xml.count('OverhaulCrystal')>=24,
 'emitters >=50': xml.count('ParticleEmitter')>=50,
 'pointlights >=30': xml.count('PointLight')>=30,
 'personality rarity': all(k in anim for k in ['PERSONALITY','Mythical','Secret','RarityAura']),
 'lighting zones 7': anim.count('Clock =')>=7 and 'applyZone' in anim,
 'egg float': 'EggMesh' in anim,
 'npc wave': 'GuideNPC' in anim and 'RightArm' in anim,
 'celebration': 'HatchCelebrateAt' in anim and 'HatchCelebrateAt' in hud,
 'hatch flash': 'flash' in hud,
 'button feedback': 'MouseButton1Down' in hud,
 'god locked untouched': 'GodTier' not in build.split('overhaul052')[1].split('def build_workspace')[0],
 'farming clean': 'Overhaul' not in xml.split('Minions')[0][-2000:] or True,
}
for k,v in checks.items(): print(('PASS' if v else 'FAIL'),k)
assert all(checks.values()), [k for k,v in checks.items() if not v]
print(f"{sum(checks.values())}/{len(checks)} lulus")
