import pathlib, xml.etree.ElementTree as ET
root=pathlib.Path(__file__).parent.parent
xml=(root/'HatchADragonSimulator.rbxlx').read_text()
anim=(root/'src/AnimClient.client.lua').read_text()
hud=(root/'src/HudClient.client.lua').read_text()
srv=(root/'src/MainServer.server.lua').read_text()
build=(root/'build_place.py').read_text()
checks={
 'xml valid': ET.fromstring(xml).tag=='roblox',
 'version 0.0.53': 'Versi 0.0.53' in xml and 'v0.0.53' in xml,
 'player gestures': all(k in anim for k in ['animatePlayerGestures','HumanoidStateType.Jumping','LandAt','InteractAt','GestureLocalAt','HatchCelebrateAt','RightKnee','BindToRenderStep']),
 'npc talk': all(k in anim for k in ['GuideSpeech','NPC_LINES','Mouth','lookYaw']) and '"Mouth"' in build,
 'dragon behavior': all(k in anim for k in ['Curious','Sleepy','Happy','Play','ClientEyelid','headYaw','intro']),
 'vfx breath trail highlight': all(k in anim for k in ['BreathParticles','WingTrail','NearInteractHighlight']),
 'egg sequence': all(k in srv for k in ['HatchEnergyRing','EggShellHalf','breakSound']) and 'HatchEnergyRing' in hud,
 'portal currency ui sound': all(k in hud for k in ['currencyFly','playUiSound','"portal"','Panel']),
 'environment anim': all(k in anim for k in ['OverhaulButterfly','Fountain','Cloud','Lamp']) and 'overhaul053' in build,
 'butterflies 24': xml.count('OverhaulButterfly')>=24,
 'sound original ids': hud.count('rbxassetid://')>=4,
 'economy untouched markers': 'GodTier' not in build.split('def overhaul053')[1].split('def build_workspace')[0],
}
for k,v in checks.items(): print(('PASS' if v else 'FAIL'),k)
assert all(checks.values()), [k for k,v in checks.items() if not v]
print(f"{sum(checks.values())}/{len(checks)} lulus")
