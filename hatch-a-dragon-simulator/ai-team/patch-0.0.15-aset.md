# Patch 0.0.15 — Validasi Aset GLB vcolor + Place + Render Bukti Visual (Tugas A)

Tanggal validasi: 2026-12-14. Lingkup: HANYA validasi + render. Tidak publish, tidak mengubah `src/`/`build_place.py`.

> **Render di dokumen ini BUKAN bukti tampilan in-game di HP.** Render Blender hanya membuktikan geometri + vertex color GLB terbaca dan berwarna. Tampilan asli di Roblox (lighting game, streaming, skala/posisi in-game, performa HP) belum terverifikasi dari tugas ini.

## 1. Validasi 19 GLB di `blender-props/vcolor/`

Metode: parse header GLB + chunk JSON + chunk BIN secara programatis; atribut per primitive, accessor COLOR_0 dibaca dari binary untuk cek nilai/alpha.

| Aset | Vertex | Triangle | Primitive | COLOR_0 | UV (TEXCOORD_0) | NORMAL | Material (total/terpakai) | alphaMode | Texture/Image |
|---|---:|---:|---:|---|---|---|---:|---|---|
| cloud.glb | 5,762 | 10,024 | 12 | YA 12/12 | YA 12/12 | YA 12/12 | 6/6 | OPAQUE(default)×6 | 0/0 |
| coral.glb | 6,640 | 11,180 | 15 | YA 15/15 | YA 15/15 | YA 15/15 | 6/6 | OPAQUE(default)×5, BLEND×1 | 0/0 |
| crystal_ice.glb | 1,384 | 2,268 | 7 | YA 7/7 | YA 7/7 | YA 7/7 | 3/3 | OPAQUE(default)×3 | 0/0 |
| dragon1.glb | 47,138 | 84,464 | 50 | YA 50/50 | YA 50/50 | YA 50/50 | 9/9 | OPAQUE(default)×9 | 0/0 |
| dragon2.glb | 36,223 | 64,004 | 46 | YA 46/46 | YA 46/46 | YA 46/46 | 10/10 | OPAQUE(default)×10 | 0/0 |
| dragon3.glb | 36,223 | 64,004 | 46 | YA 46/46 | YA 46/46 | YA 46/46 | 10/10 | OPAQUE(default)×10 | 0/0 |
| dragon4.glb | 40,678 | 72,560 | 46 | YA 46/46 | YA 46/46 | YA 46/46 | 10/10 | OPAQUE(default)×10 | 0/0 |
| dragon5.glb | 47,775 | 85,616 | 51 | YA 51/51 | YA 51/51 | YA 51/51 | 8/8 | OPAQUE(default)×8 | 0/0 |
| dragon6.glb | 48,753 | 87,440 | 51 | YA 51/51 | YA 51/51 | YA 51/51 | 15/15 | OPAQUE(default)×15 | 0/0 |
| eggstand_gold.glb | 16,426 | 28,112 | 34 | YA 34/34 | YA 34/34 | YA 34/34 | 6/6 | OPAQUE(default)×6 | 0/0 |
| eggstand_pink.glb | 16,426 | 28,112 | 34 | YA 34/34 | YA 34/34 | YA 34/34 | 7/7 | OPAQUE(default)×7 | 0/0 |
| galaxy_crystal.glb | 1,384 | 2,268 | 7 | YA 7/7 | YA 7/7 | YA 7/7 | 3/3 | OPAQUE(default)×3 | 0/0 |
| gate.glb | 17,182 | 29,484 | 38 | YA 38/38 | YA 38/38 | YA 38/38 | 6/6 | OPAQUE(default)×6 | 0/0 |
| house.glb | 11,483 | 19,712 | 27 | YA 27/27 | YA 27/27 | YA 27/27 | 10/10 | OPAQUE(default)×10 | 0/0 |
| lavarock.glb | 3,481 | 5,580 | 13 | YA 13/13 | YA 13/13 | YA 13/13 | 3/3 | OPAQUE(default)×3 | 0/0 |
| minion.glb | 9,423 | 15,404 | 28 | YA 28/28 | YA 28/28 | YA 28/28 | 5/5 | OPAQUE(default)×5 | 0/0 |
| minion_elite.glb | 12,329 | 20,028 | 38 | YA 38/38 | YA 38/38 | YA 38/38 | 7/7 | OPAQUE(default)×7 | 0/0 |
| pine.glb | 6,676 | 11,204 | 17 | YA 17/17 | YA 17/17 | YA 17/17 | 7/7 | OPAQUE(default)×7 | 0/0 |
| tree.glb | 6,791 | 11,812 | 12 | YA 12/12 | YA 12/12 | YA 12/12 | 6/6 | OPAQUE(default)×6 | 0/0 |

**Total: 19 GLB, 372,177 vertex, 653,276 triangle, 572 primitive.**

Temuan:
- **COLOR_0 ada di 572/572 primitive (100%)**, tipe VEC4 unsigned byte (RGBA). Nilai warnanya nyata/bervariasi per aset (3–10 warna unik per GLB), bukan putih polos.
- Alpha vertex = 255 di semua aset **kecuali coral.glb**: 1.821 vertex alpha 115 (gelembung), selaras dengan 1 material `BLEND` (baseColorFactor alpha 0,45); 5 material coral lain OPAQUE.
- **UV/TEXCOORD_0 ada di 572/572 primitive**, tetapi **0 texture dan 0 image di semua GLB** — UV tidak terpakai untuk pewarnaan; warna murni dari COLOR_0.
- **NORMAL ada di 572/572 primitive.**
- alphaMode: semua material OPAQUE (default, tidak ditulis eksplisit) kecuali 1 material BLEND di coral. Tidak ada MASK.
- Semua material terdefinisi benar-benar terpakai primitive (total = terpakai di tiap aset).
- Catatan risiko warna ganda: `baseColorFactor` material juga berwarna (versi linear dari warna vertex). Renderer glTF standar mengalikan baseColorFactor × COLOR_0 sehingga hasil lebih gelap/jenuh. Di place, MeshPart Color putih + TextureID kosong, jadi desainnya mengandalkan vertex color saja. Render bukti di bawah memakai vertex color murni (Mix B diputihkan) untuk meniru itu; apakah import Roblox ikut membakar baseColorFactor **belum terverifikasi in-game**.
- Beban geometri: dragon1–6 masing-masing 36.223–48.753 vertex; eggstand 16.426; gate 17.182. Ini aset unik; beban ter-instance di place lihat bagian 2.

## 2. Validasi `HatchADragonSimulator.rbxlx`

Snapshot file saat validasi: 2.019.427 byte, mtime 2026-12-14 16:44:36 UTC, sha256 `0732e0106c2ba37a82567bf71e9bf0e5f8b248d902f81df09245fc5973eee1a5`. (Agen lain sedang mengedit build; angka di bawah untuk snapshot ini.)

- **MeshPart: 234**
- **MeshId unik: 19**, cocok persis dengan `mesh_asset_ids.json` (**19 entri**): ID JSON yang tidak ada di place = 0, ID place yang tidak ada di JSON = 0.
- Anchored: **true 234/234**. CanCollide: false 234/234.
- Color: **putih (1,1,1) 234/234** — tidak menimpa vertex color.
- Material: **token 272 (SmoothPlastic) 234/234**.
- Transparency: **0.0 pada 234/234** (termasuk coral; transparansi gelembung coral hanya dari alpha vertex/material GLB, bukan Transparency MeshPart).
- TextureID: **kosong/null 234/234**.
- Size per sumbu: min X/Y/Z = 3.831 / 3.2 / 2.351 (template naga); max = 23.885 / 24.0 / 23.129 (gate/house). Komponen terkecil 2.351, terbesar 24.0.
- Posisi CFrame: X -78.0..322.0, **Y 0.0..35.0**, Z -1057.0..58.0. Dasar terendah (Y − SizeY/2) = -1.6 (6 template naga `Body` di Y=0, SizeY 3.2 — template, bukan naga tampil di map); puncak tertinggi = 40.0 (tree pulau melayang Y=35).

| Aset (dari MeshId) | Jumlah MeshPart | Size unik (X×Y×Z) | Y pusat |
|---|---:|---|---|
| cloud | 10 | 13.074×11.0×6.886; 14.263×12.0×7.512; 15.452×13.0×8.138 | 5.5..6.5 |
| coral | 10 | 10.588×12.0×9.314; 11.471×13.0×10.09 | 6.0..6.5 |
| crystal_ice | 2 | 9.585×12.0×6.87 | 6.0..6.0 |
| dragon1 | 1 | 3.831×3.2×2.351 | 0.0..0.0 |
| dragon2 | 1 | 3.831×3.2×2.351 | 0.0..0.0 |
| dragon3 | 1 | 3.831×3.2×2.351 | 0.0..0.0 |
| dragon4 | 1 | 3.831×3.2×2.351 | 0.0..0.0 |
| dragon5 | 1 | 3.831×3.2×2.351 | 0.0..0.0 |
| dragon6 | 1 | 3.831×3.2×2.351 | 0.0..0.0 |
| eggstand_gold | 12 | 12.464×13.5×12.186 | 6.75..6.75 |
| eggstand_pink | 12 | 12.464×13.5×12.186 | 6.75..6.75 |
| galaxy_crystal | 10 | 9.585×12.0×6.87; 10.384×13.0×7.442; 11.182×14.0×8.015 | 6.0..7.0 |
| gate | 11 | 16.918×17.0×6.184; 23.885×24.0×8.73 | 8.5..12.0 |
| house | 2 | 20.238×14.0×20.238; 23.129×16.0×23.129 | 7.0..8.0 |
| lavarock | 10 | 12.0×12.0×11.048; 13.0×13.0×11.968 | 6.0..6.5 |
| minion | 114 | 5.517×5.0×3.399 | 2.5..2.5 |
| minion_elite | 6 | 6.935×7.0×4.273 | 3.5..3.5 |
| pine | 10 | 7.001×12.0×7.001; 7.585×13.0×7.585; 9.335×16.0×9.335 | 6.0..8.0 |
| tree | 19 | 7.647×10.0×6.047; 9.176×12.0×7.256; 9.941×13.0×7.861; 10.706×14.0×8.466 | 6.0..35.0 |

Temuan:
- Minion mendominasi: minion 114 + minion_elite 6 = 120/234 MeshPart (nama `Visual`); eggstand pink+gold 24; gate 11; tree 19.
- **crystal_ice hanya 2** (sepasang di plaza), jauh lebih sedikit dari prop tema map lain (lavarock/coral/cloud/galaxy_crystal/pine masing-masing 10) — tema es Map 2 di place bertumpu pada pine.
- dragon1–6 masing-masing hanya 1 MeshPart (template `Body`); naga tampil in-game hasil clone template itu, tidak terhitung di file.
- Estimasi triangle ter-instance bila **semua** 234 MeshPart termuat sekaligus: **±4.004.272 triangle** (minion saja 114×15.404=1.756.056; eggstand 674.688; gate 324.324). StreamingEnabled/LOD Roblox dan sebaran 6 map mengurangi yang benar-benar dirender di HP, tapi ini flag performa yang perlu dipantau di playtest HP — bukan bukti lag.

## 3. Render bukti visual 6 map (`render-0.0.15/`)

Metode: Blender 4.0.2, EEVEE 16 sample, 960×720, view transform Standard. Tiap map: naga map tersebut di tengah depan, gate di belakang, eggstand_pink + eggstand_gold, prop tema map (Map1 tree+house, Map2 pine+crystal_ice, Map3 lavarock, Map4 coral, Map5 cloud, Map6 galaxy_crystal), minion + minion_elite. Warna = vertex color murni (lihat catatan warna ganda). Tanah/jalan/langit adalah properti render saja, bukan aset game. Tinggi model dinormalisasi untuk komposisi (gate 13, stand 7.5, naga 6.2, minion 3.2/elite 3.9 satuan Blender) — **bukan skala in-game**.

- Map 1 Dragon Meadow: `render-0.0.15/map1-dragon-meadow.png`
- Map 2 Frost Dragon Peaks: `render-0.0.15/map2-frost-dragon-peaks.png`
- Map 3 Crimson Inferno: `render-0.0.15/map3-crimson-inferno.png`
- Map 4 Abyssal Tides: `render-0.0.15/map4-abyssal-tides.png`
- Map 5 Skyward Horizons: `render-0.0.15/map5-skyward-horizons.png`
- Map 6 Stellar Nexus: `render-0.0.15/map6-stellar-nexus.png`
- Contact sheet: `render-0.0.15/contact-sheet-0.0.15.png`

Hasil lihat langsung (semua PNG dibuka dan diperiksa; tidak ada yang kosong/gelap): keenam naga terbaca dan berbeda warna per map (hijau/biru muda/merah/biru laut/kuning emas/ungu), sayap + tanduk terlihat, gate pink-putih dan kedua stand konsisten, prop tema terbaca (pohon berbuah, pinus salju + kristal es tembus cahaya, batu lava menyala, koral pink + gelembung, awan pelangi, kristal galaksi ungu), minion hijau dan elite ungu bermahkota jelas. Kesan naga masih chibi imut — mata kecil/tertutup, taring nyaris tak terlihat dari jarak ini; kesan "galak" belum kuat di render komposisi.

**Sekali lagi: render ini membuktikan aset GLB berwarna dan berbentuk seperti di gambar saat dirender Blender. Ini BUKAN bukti tampilan in-game di HP** — itu hanya bisa dibuktikan screenshot/playtest di perangkat.
