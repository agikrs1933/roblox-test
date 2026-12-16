# Patch 0.0.48 — plaza Map 1 lebih Pet Simulator + papan terbaca (publish PRIVAT v72)

Link https://www.roblox.com/games/89499371320463, PRIVATE terbaca balik
(Universe 10786680813, root Place 89499371320463).
Rollback backups/HatchADragonSimulator-0.0.47-v71.rbxl.
Render skema sebelum publish: blender-plaza048/render-skema-plaza048.png
(render skema, bukan screenshot in-game).

Audit screenshot pemilik 2026-12-16 (0.0.46): lantai plaza checker
krem-pink pucat tercuci cahaya; papan tanda in-world kecil
(billboard 4,4x1,25 stud, teks 2-3 baris) terbaca sebagai coretan;
tiang papan tampak tongkat cokelat berserakan; 3 papan
(Welcome/HowTo/Mission) menumpuk di sekitar spawn.

Perubahan (satu fitur: plaza Map 1):
- sign(): billboard 4,4x1,25 -> 7,2x2,0 stud, StudsOffset 3,1,
  MaxDistance 80 -> 115, TextStrokeTransparency 0,55 -> 0,25.
  Semua papan (telur/Rebirth/gerbang/map) kini besar terbaca.
- Lantai plaza Map 1 diperdalam: krem (250,230,195)->(255,214,150),
  pink (246,185,215)->(244,140,195); bingkai plaza putih -> mint
  (95,225,175); jalur krem (250,238,210)->(255,232,190).
- Papan HowTo + Mission di spawn dihapus (misi sudah di HUD
  atas-kiri), papan sambutan dipindah ke kiri spawn (-24,44).
  Item 5.256 -> 5.240, lebih ringan, ornamen tidak bertumpuk.
- Label versi v0.0.48.

VERIFIED: build XML valid 5.240 item; billboard 7,2 tertanam
80 papan; HowTo/Mission 0; Lune convert binary 180.586 byte;
publish v72 + PRIVATE terbaca balik.
NOT TESTED: HP pemilik — keterbacaan papan, kepekatan lantai,
plaza bersih, FPS/kuota.
Aturan terlindungi (rarity/drop/God terkunci/ekonomi/Robux)
tidak berubah.
