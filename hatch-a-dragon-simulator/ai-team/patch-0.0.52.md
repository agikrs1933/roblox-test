# Patch 0.0.52 — TOTAL VISUAL OVERHAUL (publish PRIVAT v76)

Link https://www.roblox.com/games/89499371320463, PRIVATE terbaca
balik (Universe 10786680813, root Place 89499371320463).
Audit sebelum perubahan: `ai-team/visual-audit-0.0.52.md`.
Rollback `backups/HatchADragonSimulator-0.0.51-v75.rbxl`.
File terpublish `backups/HatchADragonSimulator-0.0.52-v76.rbxl`.
Gameplay/ekonomi/DataStore/rarity/drop/God terkunci tidak berubah.

## Terpasang
- Lighting + atmosfer + saturasi per world (7 zona: Home, Meadow,
  Frost, Inferno, Tides, Sky, Stellar) tween klien mengikuti posisi
  pemain; GlobalShadows tetap mati demi HP.
- Landmark tema tiap map: pilar kembar + orb melayang berdenyut
  (sparkles + PointLight), kluster kristal berdenyut, jamur/karang,
  batu, firefly/bara/gelembung/bintang lingkungan rate rendah.
  Semua tepi plaza, farming tetap hanya minion.
- NPC Pemandu Naga hidup tiap map: napas, kepala menoleh, tangan
  melambai saat pemain dekat (sebelumnya 0 NPC).
- Telur melayang + berputar halus, beam sparkles + PointLight glow
  (gold lebih terang).
- Personality naga per rarity: freq/amplitudo kepakan, sway,
  napas squash berbeda Basic..God; aura partikel eksklusif
  Epic/Legendary/Mythical/Secret/God warna identitas rarity.
- Hatch: kilatan cahaya rarity + gesture kemenangan pemain
  (tangan terangkat), reveal solid tetap.
- UI: feedback tekan tombol skala membal konsisten.
- Emitter 6 -> 56, PointLight 0 -> 38, audit 16/16, StyLua bersih,
  build XML valid, Lune binary 202.285 byte, publish v76 PRIVATE.

## Jujur / belum
- Sound: 0 aset audio berlisensi, tidak dikarang asset ID.
- Player walk/run/jump: animasi bawaan Roblox dipertahankan;
  gesture tambahan hanya kemenangan hatch.
- Render `blender-overhaul052/render-overhaul052-gameplay.png`
  adalah render skematik sudut gameplay, BUKAN screenshot in-game.
- NOT TESTED HP pemilik: rasa lighting per world, NPC, aura,
  telur melayang, FPS/kuota.
