# Patch 0.0.49 — render target plaza Map 1 dipasang + popup menu solid (publish PRIVAT v73)

Link https://www.roblox.com/games/89499371320463, PRIVATE terbaca balik
(Universe 10786680813, root Place 89499371320463).
Rollback backups/HatchADragonSimulator-0.0.48-v72.rbxl.
Render target disetujui pemilik 2026-12-16:
blender-plaza048/render-target-plaza-map1-gameplay.png.
Render bukti hasil install (render, bukan screenshot in-game):
blender-plaza049/render-hasil-install-049.png.

Pemilik: "setuju, pasang, sekalian perbaiki menu di sebelah kanan,
sudah terbaca tapi ketika di klick popup dari menu itu masih
transparan dan tidak terbaca".

Visual plaza Map 1 sesuai render (plaza049 di build_place.py):
- Checker plaza ungu-krem (199,132,224)/(242,226,188), bingkai teal.
- Jalur krem tepi pink neon (sudah ada) + 7 chevron emas marka lantai.
- Gerbang farming pink + bola emas di puncak tiang + alas cakram.
- Pelangi raksasa 6 pita di belakang farming, bukit hijau tengah,
  4 kluster awan putih melayang, bola cyan pilar Rebirth + cincin pad.
- +99 part sederhana (5.240 -> 5.339 item), ringan HP, farming
  tetap hanya minion.

Popup menu kanan SOLID (HudClient):
- Panel Naga/Telur/Toko/Skill: latar gelap penuh (30,34,70)
  transparansi 0 (sebelumnya 0,02 warna terang), ZIndex panel 30,
  isi 32-35, tombol tutup 40, tombol isi solid, teks putih stroke
  gelap penuh >=16px, warna tombol isi dipergelap untuk kontras.
- Rebirth: notifyLabel solid gelap transparansi 0 teks putih stroke.
- Panel misi + reveal hatch juga solid.

VERIFIED: build XML valid 5.339 item; R49 99 part tertanam;
v0.0.49 + panel solid tertanam di file; Lune convert binary
183.255 byte; publish v73 + PRIVATE terbaca balik.
NOT TESTED: HP pemilik — kesesuaian visual plaza dengan render,
keterbacaan popup menu saat diklik, FPS/kuota.
Aturan terlindungi (rarity/drop/God terkunci/ekonomi/Robux)
tidak berubah.
