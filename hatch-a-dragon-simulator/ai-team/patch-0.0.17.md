# Patch 0.0.17 — Laporan

Hatch A Dragon Simulator. **TERPUBLISH PRIVAT versi 43**, label v0.0.17,
link https://www.roblox.com/games/89499371320463 (Universe 10786680813,
visibility PRIVATE terbaca ulang setelah publish). Anggaran Rp0.
Starfall tidak disentuh. Ekonomi/rarity/drop/God Tier/batas skill TIDAK
diubah. Pengujian HP pemilik: **BELUM** untuk versi ini.

Dasar: playtest pemilik (semua minion menyerang sekaligus, minion
terlalu besar, tanpa animasi serangan, ornamen menghalangi layar, naga
tidak sesuai render desain) + 0.0.16 lokal (session lock, aset
decimated) yang belum terpublish — kini ikut terpublish di 0.0.17.
Kepemimpinan setelah publish: Gemini (keputusan pengguna); Muse
pelaksana. Jawaban Gemini: `ai-team/gemini-lead-0.0.17.txt`.

## VERIFIED (kode/file/build/publish)
- **AI target tunggal** (`src/MainServer.server.lua`): minion hanya
  mengejar + menyerang balik pemain yang `attackState`-nya menunjuk
  minion itu (terbaru menang bila 2 pemain menarget sama; pemain harus
  di farm zone map itu, jarak ≤55). Minion lain wander pelan radius
  4 stud dari titik spawn, speed 1,3, tidak menyerang. Ganti target
  menimpa state → minion lama tenang. Cooldown/range serangan balik
  tetap 1,4 dtk/6,5 stud (range disesuaikan ukuran baru).
- **Minion diperkecil**: visual 5→2,75 stud (−45%), elite 7→4 (−43%);
  part klik 3,4×4,2→2,0×2,4, elite 5,2×6,4→3,0×3,7; label
  2,6×1,05→1,9×0,78 + MaxDistance 70; ring rarity 5,2→3,0 (elite 4,0)
  × Size; Size rarity dikompres 0,92–1,6→0,92–1,25 (visual Mythical
  maks 3,44 stud, elite Mythical 5,0). Skala visual kini benar-benar
  diterapkan (Size=BaseSize×Size; sebelumnya ScaleTo gagal diam-diam).
- **Animasi serangan**: naga dive-strike bergantian mengikuti siklus
  hit 0,55 dtk (radius orbit 4,1→1,8, pitch +0,65, roll ±0,55,
  kilatan sabetan 1 part neon 0,2 dtk); minion ancang-ancang mundur →
  lunge + pitch/roll goyang → kembali (5 frame, flag anti-timpa AI).
  Partikel hit 9→7.
- **Ornamen diperkecil/digeser** (`build_place.py`): stand telur
  13,5→9,5; gerbang perbatasan 24→17; gerbang farming 17→12,5; rumah
  16→12 (geser ke x68) & 14→11; pohon 14→9,5; pohon pulau 10→7;
  pohon Home 13→9; prop tema 11–16→8–11; kristal es 12→8 dan
  x±34→±46; prop plaza x±30→±46, tinggi 12→8,5, tepi 13→9,5;
  papan nama 26×6@y12,5→21×4,8@y9,3; pelangi r36→27 (Home 40→30);
  shrine pilar 10→7,5, kristal y14,5→11; orb plaza x±20→±25,
  y6,8→5,6; cakram stand 15→11; tiang gerbang farming 8→6,5.
- **Naga dibangun ulang** (`blender-dragons/make_dragon.py`,
  render `blender-dragons/v0017/dragon1-6.png` + contact sheet):
  badan tegak chibi, kepala lebar, tanduk tube melengkung berusuk,
  alis raksasa miring garang, mata menyipit hitam tebal, moncong
  lebar + taring besar, sayap kelelawar prism berlekuk + jari sayap,
  sisik perut, cakar tangan/kaki, ekor melengkung, ciri per map
  (1 tunas daun/bunga/sulur, 2 mahkota kristal es, 3 api, 4 gelombang
  +kerang/koral, 5 halo+rambut/kerah awan, 6 bintang+pusaran galaksi),
  warna pekat per tema. Triangle/naga 13.480–17.412 (lama
  64.004–87.440). COLOR_0 100% primitive, baseColorFactor putih
  (tidak ada perkalian warna ganda), tanpa UV.
- **Aset decimated+putih ter-upload sebagai Mesh**: 19/19 Approved
  (13 prop optimized + 6 naga baru), ID baru di `mesh_asset_ids.json`
  + `ai-team/mesh_ids_0017.json`, tertanam 234 MeshPart, 0 ID asing.
  Triangle ter-instance **4.004.272 → 1.286.656 (−67,9%)**; minion
  15.404→4.597, elite 20.028→5.976, gate 29.484→10.297, stand
  28.112→9.822.
- **Session lock 0.0.16 dipertahankan**; tes mock
  `lune run tests/session_lock_test.luau` **27/27 lolos**; StyLua
  parse 3 file lolos (format check lama memang tidak bersih);
  build + Lune convert sukses; publish versi **43**; universe
  terbaca ulang **PRIVATE**.
- Review Groq 1×: sebagian kritik salah baca desain (animatingUntil
  tidak di-reset per frame, Alive dicek, lock TTL 120 dtk ada);
  saran normalisasi sin diterapkan. Review+perintah Gemini: lihat
  file di atas (klaim "gagal di HP/lag" TIDAK terverifikasi — belum
  ada tes HP 0.0.17; perintah 0.0.18 belum dijalankan).

## SIMULATED
- Dampak triangle −67,9% ke FPS/kuota HP: belum diukur di perangkat.
- Render Blender naga ≠ tampilan Roblox (lighting/streaming beda).

## NOT TESTED
- HP pemilik: naga baru terlihat/sesuai desain?, minion cukup kecil?,
  hanya yang ditarget menyerang?, animasi terbaca?, ornamen masih
  menghalangi?, FPS/kuota.
- Multiplayer (target per pemain, rebutan elite), DataStore asli +
  session lock antar server, warna vertex di Roblox (putih bcf).

## Perbedaan naga vs render desain yang masih tersisa (jujur)
Tanpa tekstur/detail halus render (sisik perut chevron, kilau bintang,
gradasi tanduk berusuk, sulur detail); api Map3 masih kerucut
berlapis, jambul gelombang Map4 masih gumpalan, bintang Map6 bentuk
dasar; alis sangat besar; mulut senyum sederhana; sayap datar prism.
Siluet + ciri utama sudah mendekati, detail permukaan belum.

## Rollback
- `backups/HatchADragonSimulator-0.0.15-v42.rbxl` (tetap, sebelum
  session lock) dan `backups/HatchADragonSimulator-0.0.17-v43.rbxl`
  (build ini). Rollback = publish ulang file lama ke Universe
  10786680813 / Place 89499371320463, baca balik PRIVATE.

## File berubah
`src/MainServer.server.lua`, `src/HudClient.client.lua` (label),
`build_place.py`, `mesh_asset_ids.json`,
`blender-dragons/make_dragon.py` + `blender-dragons/v0017/`,
`ai-team/upload_mesh_0017.py`, `ai-team/mesh_ids_0017.json`,
`ai-team/gemini-lead-0.0.17.txt`, `ai-team/patch-0.0.17.md` (ini),
build `HatchADragonSimulator.rbxlx/.rbxl`, backup v43.
