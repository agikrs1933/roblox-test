# Patch 0.0.47 — patung naga Map 1 menjauh dari spawn + label Toko/Skill (publish PRIVAT v71)

Link https://www.roblox.com/games/89499371320463, PRIVATE terbaca balik
(Universe 10786680813, root Place 89499371320463).
Rollback backups/HatchADragonSimulator-0.0.46-v70.rbxl.

Keluhan pemilik 2026-12-16 (screenshot): ornamen/patung naga di tengah
plaza Map 1 memenuhi layar dan mengagetkan setiap login; menu kanan
Toko (oranye) dan Skill (biru) kosong tanpa teks, sedangkan
Naga/Telur/Rebirth terbaca.

Perubahan:
- Patung Map 1 (R33Statue1 + podium 3 tingkat + papan R33PlazaSign1)
  dipindah dari tengah plaza (0,38), hanya 10 stud di depan spawn
  (0,48), ke sisi kiri plaza (-50,30), 53,1 stud dari spawn,
  menghadap diagonal ke spawn/plaza (rot_y -110). Diperkecil:
  podium 17 -> 11 stud, patung 8,5 -> 6,0 stud. Konsep patung emas
  berpodium tetap, tidak dihapus. Patung Map 2-6 tidak berubah.
- Akar label Toko/Skill kosong: addButtonCaption dipanggil SEBELUM
  tombol Toko/Skill diberi ZIndex 10, sehingga caption ZIndex 3
  tertutup badan tombol ZIndex 10. Naga/Telur/Rebirth benar karena
  sideButton memberi ZIndex dulu. Perbaikan di fungsi caption:
  caption.ZIndex = math.max(button.ZIndex + 2, 20), berlaku semua
  tombol kanan dan tidak terulang bila urutan diubah.
- Label versi v0.0.47 (HUD + papan sambutan).

VERIFIED: build XML valid 5.256 item; audit R33Statue1 di (-50,30)
ukuran Y 6,0, jarak spawn 53,1 stud; patung Map 2-6 tetap di posisi
dan ukuran lama; perbaikan caption tertanam di HudClient hasil build;
Lune convert 180.869 byte; publish v71 + PRIVATE terbaca balik.
NOT TESTED: HP pemilik — tampilan login tanpa patung memenuhi layar,
keterbacaan label Toko/Skill, posisi patung baru enak dilihat.
Aturan terlindungi (rarity/drop/God terkunci/ekonomi) tidak berubah.
