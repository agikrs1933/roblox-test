# God Limited/Exclusive Rig Lentur — Ekspor GLB Berengsel

Sumber: `blender-god-hidup-allmaps/make_god_hidup_all.py` (rig lentur
yang disetujui pemilik). Ekspor saja: **belum upload, belum publish,
belum dipasang** ke template. Rp0.

## Hasil

- `glb/d{map}_god_{limited,exclusive}_{part}.glb` — 60 GLB
  (12 varian × body/wingL/wingR/tail/jaw), kunci file sama persis
  dengan ekspor 0.0.39 sehingga drop-in untuk mesh_ids/builder.
- `bounds.json` — 12 varian, format sama `blender-v0039-dragons/
  bounds.json` (map, rarity, scale, center/min/max_blender,
  bounds_rbx, tris, jaw_chin_added, parts{ bounds_rbx, tris, objects,
  center_blender, pos_rbx_rel_dragon_center, hinge_blender,
  hinge_rbx_rel_part_center, hinge_rbx_rel_dragon_center,
  outer_hinge_* sayap, segment_hinges_blender ekor }) + field ekstra
  template (`DragonTemplate{map}_god_limited/exclusive`), pose_t,
  export_k, source_rig, excluded_objects.
- `export_god_hidup.py` — exporter (`blender -b --python
  export_god_hidup.py -- all` atau `-- <map> <limited|exclusive>`).
- `verify_god_hidup.py` — verifikasi GLB vs bounds (lolos, BAD 0).
- `proof-rakitan-god-hidup-export.png` — rakitan dari GLB hasil
  ekspor (kiri d6_god_exclusive, kanan d1_god_limited), bukan render
  rig asli.

## Tri & bounds per varian (bounds_rbx = [x span, y tinggi, z kedalaman])

Geometri antar-map sama (yang beda palet warna), kecuali ekor Map 6
ada planet bercincin. Bagian: body 5.044, wingL 716, wingR 716,
jaw 320 tri di semua varian; tail 704–710.

| Varian | Tri total | bounds_rbx | scale |
|---|---:|---|---:|
| d1_god_limited | 7.502 | [7.641, 4.222, 8.244] | 1.44 |
| d1_god_exclusive | 7.500 | [8.729, 5.563, 9.418] | 1.60 |
| d2_god_limited | 7.502 | [7.641, 4.222, 8.244] | 1.44 |
| d2_god_exclusive | 7.500 | [8.729, 5.563, 9.418] | 1.60 |
| d3_god_limited | 7.502 | [7.641, 4.222, 8.244] | 1.44 |
| d3_god_exclusive | 7.500 | [8.729, 5.563, 9.418] | 1.60 |
| d4_god_limited | 7.502 | [7.641, 4.222, 8.244] | 1.44 |
| d4_god_exclusive | 7.500 | [8.729, 5.563, 9.418] | 1.60 |
| d5_god_limited | 7.502 | [7.641, 4.222, 8.244] | 1.44 |
| d5_god_exclusive | 7.500 | [8.729, 5.563, 9.418] | 1.60 |
| d6_god_limited | 7.500 | [7.641, 4.222, 8.244] | 1.44 |
| d6_god_exclusive | 7.506 | [8.729, 5.563, 9.418] | 1.60 |

Semua < 8.000 tri/varian. COLOR_0 ada di semua primitive 60/60 GLB,
ukuran POSITION cocok bounds_rbx (toleransi 0,02), tidak ada node
avatar/percikan di GLB mana pun (verify_god_hidup.py).

## Keputusan ekspor

- **Pose netral hidup t=0.06**: mid-upstroke (flap ~0,66 dari maks
  ~1,0), gelombang spine + gait kaki terbaca, rahang sedikit terbuka,
  kepala menoleh halus. Bukan pose render t=0.13 (sayap sudah
  terangkat kuat) karena engsel bahu di game berputar ±1,35 rad —
  pose bakar harus di tengah ayunan.
- **Tanpa avatar penunggang** (13 objek av_* dibuang di semua varian,
  termasuk Exclusive; penunggang = avatar pemain asli di game nanti).
  Percikan aura spark* juga dibuang (26 objek), konvensi sama ekspor
  0.0.39 (aura = efek terpisah). Objek tersembunyi tier (halo/
  permata/ornamen berlebih, gelang kaki Limited) dan cheekspike*2
  degenerat tak ter-pose dibuang otomatis (20–31 objek/varian).
- **Partisi**: tabung badan kontinu dipotong di ring spine 48/78
  (pangkal ekor) menjadi body/tail, ujung potongan ditutup fan agar
  tidak hollow saat ekor berputar. Jaw = rahang + taring/gigi bawah
  + duri dagu (ikut membuka). Wing = membran (di-solidify agar dua
  sisi terlihat) + lengan + jari + bintang sayap. Body = sisanya
  (kepala, kaki IK terbakar pose, mahkota, halo, permata orbit).
- **Engsel**: bahu sayap, pangkal ekor, dan pangkal rahang dihitung
  dari rumus rig yang sama pada pose t=0.06; outer_hinge = siku
  sayap, segment_hinges ekor = titik spine u 0,615/0,78/0,90
  (referensi, mesh ekor tetap satu bagian seperti template existing).
- **Skala**: koordinat rig × 0,848 agar span sayap + tinggi God
  Exclusive cocok bounds God lama 0.0.39 (8,711 × 5,386 → hasil
  8,729 × 5,563); kedalaman tumbuh 2,44 → 9,418 karena badan dewasa
  panjang (desain God Limited/Exclusive). Field `scale` tetap
  1,44/1,60 seperti bounds lama, jadi `dragon_template39()` di
  build_place.py menormalisasi dengan cara yang sama persis dan
  server ScaleTo 0,66/0,74 memberi rasio tampil Limited:Exclusive
  ~0,867 (desain 2,1:2,4 = 0,875; skala relatif Limited 0,875× dari
  rig tetap terbakar). Tinggi bounds Limited lebih rendah dari
  0,875× Exclusive karena halo Exclusive bertumpuk lebih tinggi —
  itu desain tier, bukan kesalahan skala.
- **Warna**: material di-bake ke vertex color COLOR_0 per-face;
  shader sisik dan nebula sayap di-bake prosedural deterministik
  (fbm → ramp palet map/tier + speckle bintang), pendekatan sama
  ekspor 0.0.39. Decimate collapse per objek (budget body 5.000,
  tail 700; sayap/rahang raw sudah kecil) setelah weld verteks
  kutub sphere — tanpa weld decimate mentok dan total >10k tri.

## Jujur

- VERIFIED: 60 file GLB, COLOR_0 semua primitive, tri <8k, bounds
  cocok file, tidak ada avatar, rakitan GLB terbaca utuh di proof
  render, arah wajah -Y Blender (jaw z_rbx negatif, tail positif).
- NOT TESTED: tampilan/animasi engsel/FPS di dalam game dan di HP
  pemilik; belum upload sehingga belum ada mesh_id dan template
  DragonTemplate{map}_god_* di game masih memakai mesh 0.0.39.
- Decimate + bake per-face membuat permukaan berfaset low-poly dan
  corak sisik/nebula lebih kasar dari render shader rig (terlihat
  di proof), sama sifatnya dengan ekspor 0.0.39.
- Kaki, leher, dan gelombang badan terbakar satu pose; animasi
  in-game tetap rotasi engsel sayap/ekor/rahang + bob/bank model
  utuh dari AnimClient existing. Rig lentur penuh (spine/kaki IK
  bergerak) tidak ikut ke Roblox lewat ekspor ini.
