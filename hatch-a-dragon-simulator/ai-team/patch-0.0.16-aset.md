# Patch 0.0.16 — Audit Aset GLB vcolor + Decimate Lokal (Tugas E)

Tanggal: 2026-12-14. Lingkup: audit + perbaikan GLB **lokal saja**. Tidak edit `src/`, tidak publish, **tidak upload aset baru** (belum disetujui user).

Label: **VERIFIED** = diukur langsung dari file lokal · **SIMULATED** = hitungan skenario (bila aset baru di-upload & MeshId diganti) · **NOT TESTED** = belum dibuktikan di Roblox/HP. **Tampilan & performa HP: NOT TESTED.**

Snapshot: `HatchADragonSimulator.rbxlx` 2.038.732 byte, sha256 `64ebd86b0c7ae41e6845de1b33e72880d37a5a171469c87780c2dc09dd6f7173`; 19 GLB di `blender-props/vcolor/` (total 17.464.724 byte ≈16,7 MiB); `mesh_asset_ids.json` 19 entri.

## 1. Triangle per GLB & per instance terpasang — VERIFIED

Metode: parse chunk JSON+BIN GLB (triangle = indices/3 per primitive); instance = hitung `MeshId` pada 234 MeshPart di rbxlx, dipetakan lewat `mesh_asset_ids.json` (19/19 cocok, 0 MeshId asing).

| Aset | Tri/GLB | Vertex | Prim | Instance | Tri ter-instance | % total | Tri setelah decimate lokal |
|---|---:|---:|---:|---:|---:|---:|---:|
| minion | 15.404 | 9.423 | 28 | 114 | 1.756.056 | 43,9% | 4.597 |
| eggstand_gold | 28.112 | 16.426 | 34 | 12 | 337.344 | 8,4% | 9.822 |
| eggstand_pink | 28.112 | 16.426 | 34 | 12 | 337.344 | 8,4% | 9.822 |
| gate | 29.484 | 17.182 | 38 | 11 | 324.324 | 8,1% | 10.297 |
| tree | 11.812 | 6.791 | 12 | 19 | 224.428 | 5,6% | 4.707 |
| minion_elite | 20.028 | 12.329 | 38 | 6 | 120.168 | 3,0% | 5.976 |
| pine | 11.204 | 6.676 | 17 | 10 | 112.040 | 2,8% | 4.463 |
| coral | 11.180 | 6.640 | 15 | 10 | 111.800 | 2,8% | 4.455 |
| cloud | 10.024 | 5.762 | 12 | 10 | 100.240 | 2,5% | 3.995 |
| dragon6 | 87.440 | 48.753 | 51 | 1 | 87.440 | 2,2% | 21.831 |
| dragon5 | 85.616 | 47.775 | 51 | 1 | 85.616 | 2,1% | 21.376 |
| dragon1 | 84.464 | 47.138 | 50 | 1 | 84.464 | 2,1% | 21.088 |
| dragon4 | 72.560 | 40.678 | 46 | 1 | 72.560 | 1,8% | 18.116 |
| dragon2 | 64.004 | 36.223 | 46 | 1 | 64.004 | 1,6% | 15.980 |
| dragon3 | 64.004 | 36.223 | 46 | 1 | 64.004 | 1,6% | 15.980 |
| lavarock | 5.580 | 3.481 | 13 | 10 | 55.800 | 1,4% | 2.785 |
| house | 19.712 | 11.483 | 27 | 2 | 39.424 | 1,0% | 7.855 |
| galaxy_crystal | 2.268 | 1.384 | 7 | 10 | 22.680 | 0,6% | 2.268 (tidak di-decimate) |
| crystal_ice | 2.268 | 1.384 | 7 | 2 | 4.536 | 0,1% | 2.268 (tidak di-decimate) |
| **Total** | **653.276 unik** | **372.177** | **572** | **234** | **4.004.272** | 100% | **187.681 unik / 1.312.619 ter-instance** |

Temuan:
- **Total ter-instance ±4,00 juta triangle** bila semua 234 MeshPart termuat sekaligus (VERIFIED sebagai hitungan file; yang benar-benar dirender di HP dikurangi StreamingEnabled + sebaran 6 map + frustum — NOT TESTED).
- **Mesh terberat unik: dragon6 87.440 tri**, lalu dragon5/dragon1 (±85k). Tapi dragon di place hanya 1 template/aset; clone runtime (naga equip) tidak terhitung di file ini — beban runtime dragon bisa berlipat (SIMULATED, jumlah clone tergantung gameplay).
- **Penyumbang ter-instance terbesar bukan dragon, tapi minion: 114 × 15.404 = 1.756.056 tri (43,9%)**. Berikutnya eggstand pink+gold 674.688 (16,9%) dan gate 324.324 (8,1%). Tiga kelompok ini = 68,8% total.
- **Duplikasi geometri (VERIFIED via hash posisi vertex):** `eggstand_pink` ≡ `eggstand_gold` (hash posisi identik, beda warna/material saja) dan `crystal_ice` ≡ `galaxy_crystal` (identik). `dragon2`/`dragon3` sama jumlah tri/vertex (64.004/36.223) tapi hash posisi beda (trait map beda). Konsekuensi: decimate/perbaikan cukup dikerjakan sekali per pasangan identik; tapi di Roblox tetap 2 MeshId terpisah karena warna beda (vertex color menyatu di mesh).
- MeshPart di place (VERIFIED): 234/234 Anchored=true, CanCollide=false, Color putih (1,1,1), Material token 272 (SmoothPlastic), Transparency 0, TextureID kosong. Tidak ada properti DoubleSided/RenderFidelity terserialisasi (default Roblox berlaku — perilaku in-game NOT TESTED).

## 2. baseColorFactor vs COLOR_0 — risiko perkalian ganda NYATA (VERIFIED struktur)

- COLOR_0 ada di **572/572 primitive** (VEC4 ubyte), 3–10 warna unik per GLB, alpha 255 semua kecuali coral (1.821 vertex alpha 0,451, gelembung).
- **Di 100% primitive yang punya baseColorFactor, baseColorFactor = persis warna dominan COLOR_0 primitive itu** (selisih <0,01; dicek satu-satu, mis. dragon1 badan: bcf `[0,047; 0,699; 0,071]` = COLOR_0 dominan `[0,047; 0,698; 0,071]`). Primitive tanpa bcf = bagian putih (default putih, aman).
- Renderer glTF standar mengalikan `baseColorFactor × COLOR_0` → warna **dikuadratkan: lebih gelap & jenuh** dari warna desain. Ini persis risiko yang dicatat di patch-0.0.15-aset.md; audit ini membuktikan angkanya.
- Apakah importer Roblox ikut membakar perkalian itu ke mesh ter-upload, atau mengabaikan bcf dan memakai COLOR_0 murni: **NOT TESTED** (MeshPart hasil upload tidak menyimpan bcf; hanya bisa dibuktikan lewat screenshot in-game vs warna desain, atau upload uji). Dua skenario: (a) Roblox mengabaikan bcf → warna sekarang sudah benar, GLB putih tidak mengubah tampilan; (b) Roblox membakar bcf×COLOR_0 → warna sekarang lebih gelap dari desain, GLB putih akan membuatnya lebih terang sesuai desain. Di kedua skenario GLB putih adalah bentuk yang benar.

### GLB perbaikan lokal — VERIFIED (file), belum di-upload

`blender-props/optimized/<nama>.glb` ×19: baseColorFactor semua material diset `[1,1,1,alpha-asli]` (alpha coral bubble 0,45 dipertahankan). Chunk BIN tidak diubah sama sekali (geometri/COLOR_0/UV/normal identik byte-per-byte); hanya JSON material. Terverifikasi parse ulang: triangle & vertex sama persis dengan aslinya, semua bcf putih, alphaMode coral tetap 1×BLEND. Total 17.393.936 byte (sedikit lebih kecil dari 17.464.724).

## 3. Decimate lokal mesh terberat — VERIFIED (file+render Blender), NOT TESTED di Roblox/HP

Alat: Blender 4.0.2 headless, modifier Decimate (Collapse) per objek, input = GLB putih di atas, output `blender-props/optimized/<nama>_decimated.glb`. Ratio: dragon1–6 0,25 · minion/minion_elite 0,30 · eggstand/gate 0,35 · tree/pine/coral/cloud/house 0,40 · lavarock 0,50 · crystal_ice/galaxy_crystal tidak di-decimate (sudah 2.268 tri). 17 file decimated.

Hasil kunci (sebelum → sesudah):
- **minion 15.404 → 4.597 tri (−70%)** — dampak terbesar: 114 instance, hemat 1.231.998 tri ter-instance.
- **dragon6 87.440 → 21.831 (−75%)**; dragon lain 64.004–85.616 → 15.980–21.376.
- eggstand 28.112 → 9.822; gate 29.484 → 10.297; minion_elite 20.028 → 5.976; house 19.712 → 7.855.
- **SIMULATED bila semua diganti:** total ter-instance **4.004.272 → 1.312.619 tri (−67,2%)**; unik 653.276 → 187.681; ukuran GLB 17,46 MB → 6,11 MB (decimated + 2 crystal putih). Ini belum terjadi di game — menunggu persetujuan upload + ganti MeshId.
- Integritas hasil (VERIFIED parse ulang 17/17): COLOR_0 tetap ada di semua primitive, jumlah warna unik sama dengan aslinya, baseColorFactor kosong (=default putih, tidak ada perkalian ganda), alphaMode BLEND coral dipertahankan, emissiveFactor dipertahankan. Bounding box berubah ≤0,03 satuan (siluet/ukuran praktis sama).
- Render banding sebelum/sesudah (Blender Workbench, vertex color, kamera sama): `blender-props/optimized/render-compare/` — `minion-before/after.png`, `dragon6-before/after.png`, `gate-before/after.png`, `eggstand_pink-before/after.png`, `contact-sheet-before-after.png`. Hasil lihat langsung: minion, dragon6, gate nyaris tak terbedakan; eggstand_pink ada sedikit gelombang di batas warna putih/pink kanopi setelah decimate (dilihat dari dekat). **Render Blender ≠ tampilan HP (NOT TESTED).**
- Catatan: decimate menurunkan detail permukaan halus; pada ukuran tampil in-game (minion kecil, dragon ±3–4 stud) perbedaan diperkirakan tidak terlihat, tapi itu **SIMULATED** sampai playtest HP.

## 4. Material / transparansi / UV — ringkas (VERIFIED)

- 137 material total di 19 GLB; alphaMode: 136 OPAQUE (default) + 1 BLEND (bubble coral). Tidak ada MASK. Semua 137 `doubleSided: true` di GLB — tapi MeshPart di place tidak menyerialisasi DoubleSided, jadi sisi belakang (mis. sayap) di game mengikuti default Roblox (NOT TESTED).
- Metallic 0 pada 129/137 material (sisanya 0,1–0,4); roughness 0,15–0,70 (mayoritas 0,42–0,45); 50 material punya emissiveFactor >0 (lava, halo, bintang, kristal, jendela). Di Roblox MeshPart SmoothPlastic + TextureID kosong, metallic/roughness/emissive GLB umumnya tidak terbawa — tampilan akhir ditentukan vertex color + lighting game (NOT TESTED).
- **UV/TEXCOORD_0 ada di 572/572 primitive tapi 0 texture & 0 image di semua GLB** — UV murni beban mati: ±372.177 vertex × 8 byte ≈ 3,0 MB dari total 17,5 MB unik. Menghapus UV saat export berikutnya menghemat unduhan/kuota tanpa mengubah tampilan (SIMULATED; belum dilakukan di file optimized agar perubahan minimal & aman — decimated dari Blender masih membawa UV).
- Transparansi: hanya coral bubble (vertex alpha 0,451 + material BLEND bcf alpha 0,45 — di GLB asli keduanya berkalian jadi alpha efektif ±0,20 di renderer glTF; di GLB putih/decimated alpha efektif 0,451). MeshPart Transparency 0 di semua 234, jadi transparansi gelembung sepenuhnya bergantung pada alpha vertex hasil upload (NOT TESTED in-game).

## 5. Rekomendasi urutan (menunggu persetujuan user)

1. Upload 17 GLB `*_decimated.glb` + 2 GLB putih crystal (total 19, menggantikan MeshId lama) — satu kali upload menyelesaikan warna ganda + −67% triangle sekaligus. Jangan upload versi putih non-decimated terpisah (kerja dua kali).
2. Sebelum/sesudah ganti MeshId: screenshot map yang sama di HP untuk membuktikan skenario warna (a)/(b) di §2 dan siluet decimate — ini satu-satunya bukti tampilan HP.
3. Export berikutnya: matikan UV (tidak ada texture) untuk hemat ±3 MB unik.
4. Bila masih berat di HP setelah decimate: target berikutnya minion (tetap 524.058 tri ter-instance, 39,9% dari total baru) — kurangi jumlah instance per map / ratio 0,2, dan dragon equip runtime (21k tri × clone).

## Berkas yang dibuat tugas ini

- `ai-team/patch-0.0.16-aset.md` (dokumen ini)
- `blender-props/optimized/*.glb` — 19 GLB baseColorFactor putih + 17 GLB decimated (36 file, ±26 MB lokal)
- `blender-props/optimized/render-compare/*.png` — 8 render sebelum/sesudah + contact sheet

Tidak ada perubahan di `src/`, tidak ada publish, tidak ada upload aset.
