# Patch 0.0.14 — Laporan untuk Review ChatGPT (Pemimpin)

Fokus hanya Hatch A Dragon Simulator. Starfall Garden suspended, tidak disentuh.
Terpublish privat place version 41, visibility terbaca balik PRIVATE.
Link: https://www.roblox.com/games/89499371320463

## 1. Validasi 234 model tertanam
- File build XML + binary Lune: 234 MeshPart ber-MeshId valid, 19 MeshId unik,
  tidak ada MeshId kosong, tidak ada duplikat (id+posisi), ukuran 2,35–24 stud,
  posisi Y 0–35 masuk akal, semua Anchored.
- 19 aset Mesh dicek via API: semua moderation Approved, state Active, milik pengguna.
- TEMUAN PENTING: GLB sumber multi-material (2–15 material) TANPA vertex color
  (tidak ada COLOR_0). Warna per bagian berisiko hilang saat jadi MeshPart satu warna.
- PERBAIKAN: warna tiap material di-bake menjadi vertex color COLOR_0 di 19 GLB
  (blender-props/vcolor/), diunggah ulang sebagai Mesh, semua Approved/Active,
  mesh_asset_ids.json diperbarui, builder menanam ID baru. Warna kini terbawa di mesh.

## 2. Material, warna, streaming
- Vertex color per bagian (di atas) + MeshPart Color putih agar tidak menimpa warna mesh.
- StreamingMinRadius 64→96, TargetRadius 160 tetap.
- Teleport antar map kini memanggil RequestStreamAroundAsync di area tujuan
  (preload) sebelum pemain dipindah, mengurangi pop-in.

## 3. UI orisinal poles ramah HP (mockup 0.0.13 diterapkan penuh)
- Bar mata uang satu baris kecil kanan atas tetap.
- Tombol besar berikon sisi kanan: Naga, Telur, Toko, Skill, Rebirth.
- Panel koleksi naga baru (12 naga terkuat: nama, rarity, power) dari atribut
  DragonList yang disinkronkan server.
- Panel Telur per map (harga tampil, server validasi unlock + Gold).
- Rebirth dua ketuk (konfirmasi) agar tidak sengaja.
- Panel saling menutup, tidak tumpuk; panel misi kecil tetap.

## 4. Audit ekonomi Gold/Gems (tanpa mengubah rarity/drop terlindungi)
EV per kill acak non-elite: GoldMult 1,709; skala HP 1,784; Gems dasar 0,0907.
| Map | HP/kill | Gold/kill | Gold/1000HP | Gems EV/kill |
|---|---:|---:|---:|---:|
| 1 | 161 | 76,9 | 479 | 0,091 |
| 2 | 289 | 92,3 | 319 | 0,145 |
| 3 | 520 | 110,7 | 212,9 | 0,236 |
| 4 | 936 | 132,9 | 141,9 | 0,317 |
| 5 | 1.685 | 159,5 | 94,6 | 0,435 |
| 6 | 3.034 | 191,4 | 63,1 | 0,544 |
- Gold/HP turun per map, TETAPI power naga naik x1,5/map sehingga
  Gold/menit = 1,2 (drop) x 1,5 (power) / 1,8 (HP) = 1,0 konstan antar map
  bila pemain memakai naga dari map tersebut. Seimbang, tidak ada map timpang.
- Gems EV naik 6x dari Map 1 ke Map 6: farming map tertinggi tetap terbaik.
- Keputusan: TIDAK ada penyesuaian drop. Rarity/drop terlindungi utuh,
  tidak ada drop 100%, God Tier terkunci topup/event, skill berbatas.

## 5. Performa dan QA
- Total part+mesh 1.726 (MeshPart 234), tidak bertambah dari 0.0.13.
- Sintaks Luau lolos parse StyLua (diff format lama saja), build XML valid,
  konversi Lune sukses, publish diterima version 41, universe PRIVATE.

## Hanya bisa diverifikasi pengguna di HP
- Apakah stand/gerbang/pohon/minion/naga kini TERLIHAT dan BERWARNA di game.
- Orientasi hadap mesh, pop-in streaming saat teleport, keterbacaan tombol
  sisi kanan dan panel koleksi di layar kecil, rasa performa dan kuota.
