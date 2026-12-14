# Patch 0.0.15 — Analisis Streaming + Simulasi Ekonomi (Tugas B)

HANYA analisis. Tidak publish, tidak mengubah `src/`, `build_place.py`,
ekonomi, rarity, atau drop. Semua angka direproduksi oleh
`ai-team/analisis_patch_0_0_15.py` (deterministik, seed tetap):
`python3 ai-team/analisis_patch_0_0_15.py`.
Sumber: `src/GameConfig.lua`, `src/MainServer.server.lua`, `build_place.py`,
`HatchADragonSimulator.rbxlx` (build 0.0.14), `ai-team/patch-0.0.14.md`.

**FPS, memori, waktu muat, dan kuota di HP nyata TIDAK terukur** dalam tugas
ini. Semua kesimpulan streaming di bawah teoretis dari hitungan part/mesh;
verifikasi hanya bisa di HP pengguna.

---

## 1. Streaming

### 1.1 Metode dan batas

- Parse semua BasePart di rbxlx: **1.726** total (Part 1.491, MeshPart 234,
  SpawnLocation 1). Di Workspace **1.720** (MeshPart 228, hanya **13 MeshId
  unik**); 6 MeshPart sisanya template naga di ServerStorage (tidak ikut
  streaming Workspace, di-clone saat dipakai).
- Hitungan radius memakai **jarak pusat part** ke titik acuan (3D). Ini
  proksi, bukan replika persis engine: Roblox men-stream per sel spasial/
  bounding volume, jadi part raksasa (baseplate 185×185, 170×145; lantai
  farming 144×34) bisa ikut termuat walau pusatnya di luar radius, dan
  sebaliknya. `ModelStreamingMode` tidak diset di rbxlx (default engine).
- Tidak terhitung: 81 BillboardGui + IntValue anak part (ikut tereplikasi
  bersama induknya), serta instance runtime (6+ naga pengikut, koin terbang,
  ring, partikel, HP bar) yang tidak ada di rbxlx.
- MeshPart banyak tetapi MeshId unik sedikit: biaya unduh geometri terutama
  per aset unik pertama kali; instance berikutnya tetap biaya
  instance/render, bukan unduh ulang. Jumlah vertex per mesh tidak ada di
  rbxlx dan tidak diukur di sini.

### 1.2 Geometri map

Pusat map (cz) berjarak **200 stud** berurutan: Map1 z=0, Map2 −200,
Map3 −400, Map4 −600, Map5 −800, Map6 −1000 (jarak Map1–Map6 = 1.000).
Spawn Map1 (0,48), Map2–6 di cz+54; tengah farming (0, cz−43), area farming
x −72..72, z cz−60..cz−26. World Home spawn (260,36), 260 stud dari spawn
Map1. Jarak kunci: spawn→tengah farming ≈97 stud (Map1: 91),
spawn→tepi jauh farming 114, tengah farming→sudut farming ≈74,
tengah farming→spawn map berikutnya 103, spawn→tengah farming map
sebelumnya 103.

### 1.3 Part+mesh Workspace dalam radius — dari spawn

Format: total (MeshPart; MeshId unik), % dari 1.720.

| Map | r=64 | r=96 | r=112 | r=128 | r=160 (Target kini) |
|---|---:|---:|---:|---:|---:|
| 1 | 121 (3;2) 7,0% | 220 (16;6) 12,8% | 249 (21;6) 14,5% | 276 (25;7) 16,0% | 287 (26;7) 16,7% |
| 2 | 60 (4;2) 3,5% | 178 (18;6) 10,3% | 218 (29;7) 12,7% | 320 (43;8) 18,6% | 387 (46;8) 22,5% |
| 3 | 57 (2;1) 3,3% | 171 (15;5) 9,9% | 220 (30;6) 12,8% | 329 (49;7) 19,1% | 376 (51;7) 21,9% |
| 4 | 57 (2;1) 3,3% | 181 (18;5) 10,5% | 242 (38;6) 14,1% | 351 (57;7) 20,4% | 397 (59;7) 23,1% |
| 5 | 57 (2;1) 3,3% | 174 (17;5) 10,1% | 245 (44;6) 14,2% | 358 (65;7) 20,8% | 406 (67;7) 23,6% |
| 6 | 58 (2;1) 3,4% | 174 (17;5) 10,1% | 255 (49;6) 14,8% | 367 (72;7) 21,3% | 412 (74;7) 24,0% |

### 1.4 Part+mesh Workspace dalam radius — dari tengah farming

| Map | r=64 | r=96 | r=112 | r=128 | r=160 |
|---|---:|---:|---:|---:|---:|
| 1 | 122 (13;4) 7,1% | 214 (20;6) 12,4% | 249 (29;9) 14,5% | 332 (30;9) 19,3% | 381 (35;9) 22,2% |
| 2 | 108 (16;3) 6,3% | 197 (22;6) 11,5% | 227 (30;8) 13,2% | 274 (32;8) 15,9% | 326 (37;8) 19,0% |
| 3 | 116 (20;3) 6,7% | 204 (26;6) 11,9% | 232 (32;7) 13,5% | 283 (34;7) 16,5% | 332 (39;7) 19,3% |
| 4 | 124 (24;3) 7,2% | 214 (30;6) 12,4% | 242 (36;7) 14,1% | 291 (38;7) 16,9% | 340 (43;7) 19,8% |
| 5 | 132 (28;3) 7,7% | 219 (34;6) 12,7% | 247 (40;7) 14,4% | 290 (42;7) 16,9% | 339 (47;7) 19,7% |
| 6 | 132 (31;3) 7,7% | 209 (37;6) 12,2% | 232 (41;6) 13,5% | 250 (43;6) 14,5% | 250 (43;6) 14,5% |

World Home dari spawn-nya: r=64 → 101, r=96 → 146 (13 mesh, 4 unik),
r=128 → 215, r=160 → 217. Home relatif padat dan terisolasi (260 stud),
radius besar di sana hampir tidak menambah apa-apa di atas 128.

### 1.5 Analisis trade-off

- **r=64 terlalu kecil untuk map ini.** Dari spawn Map2–6 hanya 57–60
  part+mesh (3,3–3,5%) dan tengah farming (97 stud) di luar radius; dari
  tengah farming, spawn/plaza (97) dan sudut farming (74) di luar radius.
  Jalan plaza↔farming pasti pop-in di dalam map sendiri. Kecepatan jalan 16
  stud/dtk berarti r=64 hanya ≈4 detik pandangan ke depan.
- **r=96 (MinRadius kini) adalah titik manis bawah.** Dari farming memuat
  197–219 (11,5–12,7%), spawn/plaza tepat di tepi radius, dan hanya 5–6%
  isinya dari pita map lain (Map6: 0%). Dari spawn memuat 171–220.
  ≈6 detik jalan ke depan. Pop-in tepi jauh farming (114 dari spawn) masih
  mungkin, tetapi area itu termuat saat pemain mendekat.
- **r=128 mulai memuat map tetangga.** Dari spawn Map2–6 melonjak ke
  320–367 karena tengah farming map sebelumnya hanya 103 stud; dari farming
  14–17% isi berasal dari pita map lain (termasuk spawn map berikutnya yang
  mungkin masih terkunci). Beban naik ±35–110% di atas r=96 tergantung
  titik, tanpa manfaat gameplay sebanding di HP lemah.
- **TargetRadius 160 (kini) boros untuk HP/kuota.** Dari farming Map1–5,
  25–29% isi radius adalah map lain; total termuat 326–381 dari farming dan
  376–412 dari spawn Map2–6 (22–24% seluruh Workspace) padahal pemain hanya
  bisa berada di satu map. Target adalah radius yang diusahakan engine saat
  memori longgar (Min = lantai yang dijamin), jadi 160 berarti HP yang
  sanggup akan menahan ±1,6–1,9× part dibanding lantai 96, dan teleport
  harus mengejar area sebesar itu.
- **Teleport adalah kasus terburuk**, bukan jalan kaki: perpindahan 200–260+
  stud seketika, seluruh area tujuan harus stream dari nol (kecuali yang
  kebetulan sudah termuat). Radius target lebih kecil = lebih sedikit yang
  harus datang sebelum area terasa utuh; radius min lebih besar = lantai
  beban permanen lebih tinggi. Karena itu menaikkan Min ke 128 salah arah
  untuk HP pengguna; menurunkan Target adalah tuas yang benar.

### 1.6 Rekomendasi radius (untuk keputusan patch, tidak diterapkan di sini)

**StreamingMinRadius tetap 96, StreamingTargetRadius 160 → 112**
(kompromi: dari farming 227–249 part+mesh, dari spawn 218–255; menutup
spawn↔tengah farming 97 dan sebagian besar map sendiri, jauh di bawah
lonjakan tetangga di 128). Bila di HP masih berat/pop-in parah, alternatif
kedua Target=96 (=Min, beban paling terprediksi); bila terasa kosong di
tepi, naikkan ke 128 dengan sadar biaya tetangga di atas. Jangan kembali ke
Min 64. Ini rekomendasi teoretis; FPS/memori/waktu muat HP nyata tidak
terukur dan harus divalidasi pengguna.

### 1.7 Audit `RequestStreamAroundAsync` — persisnya

Satu-satunya pemanggilan ada di `src/MainServer.server.lua:1807-1808`,
di dalam `teleportPlayer` (baris 1799–1813; nomor baris bergeser +167
dari 1640 saat analisis dimulai karena file diubah pekerjaan lain yang
berjalan bersamaan — isi fungsi tidak berubah, diverifikasi ulang). Konfigurasi streaming di
`build_place.py:1355-1357` (Enabled=true, Min=96, Target=160); tidak ada
pengaturan streaming lain di `src/` maupun rbxlx.

```lua
-- MainServer.server.lua:1805-1811
task.spawn(function()
    pcall(function()
        player:RequestStreamAroundAsync(
            destinationPart.Position, 8)
    end)
end)
root.CFrame = destinationPart.CFrame + Vector3.new(0, 4, 0)
```

Temuan persis:

1. **Timeout ada (8 detik) tetapi tidak pernah ditunggu.** Request dibungkus
   `task.spawn`, lalu baris 1811 memindah karakter **pada frame yang sama**.
   Jadi ini bukan preload yang menjamin area siap; manfaatnya hanya request
   dimulai sesaat lebih awal. Pemain bisa tiba sebelum lantai/stand/minion
   tujuan termuat di kliennya (pop-in, sesaat melayang/jatuh visual).
2. **Failure handling hanya `pcall` penelan error.** Nilai kembali
   (berhasil/timeout) diabaikan, tidak ada `warn`, retry, fallback, atau
   penundaan teleport bila gagal. Kegagalan senyap total.
3. Guard yang ada: teleport hanya jalan bila `root` dan `destinationPart`
   ada (baris 1802); bila tidak, fungsi diam saja — pemanggil seperti
   `useGate` tetap memberi notifikasi sambutan, dan pada cabang unlock Gold
   sudah dipotong + unlock tersimpan sebelum teleport (tidak hilang, hanya
   pemain tidak berpindah).
4. Semua teleport antar map/Home melewati fungsi ini (gate, return pad,
   home pad, baris 1830–2804), jadi satu perbaikan di sini menutup semua.

Rekomendasi perbaikan (keputusan patch berikutnya, tidak diterapkan):
tunggu request dengan timeout lebih pendek (mis. 3–5 dtk) **sebelum**
memindah karakter, periksa nilai kembali, tetap teleport bila timeout agar
pemain tidak terjebak, dan `warn` bila gagal; opsional fade/loading singkat
selama menunggu. Trade-off: teleport terasa lebih lambat tetapi area tujuan
utuh saat tiba.

---

## 2. Simulasi ekonomi 15/30/60 menit, enam map

### 2.1 Asumsi eksplisit (semua dari kode kecuali yang ditandai asumsi)

- **Power naga tipikal per map**: 6 terkuat hasil 30 telur biasa dari map
  itu. Monte Carlo seed tetap (20.000 trial) atas rarity telur GameConfig
  (Basic 60% ×1, Uncommon 25% ×2, Rare 13,5% ×5, Epic 1,35% ×10,
  Legendary 0,135% ×25, Mythical 0,0135% ×100, Secret 0,00135% ×300):
  median jumlah multiplier top-6 = **27** (kuartil 21–31), jadi total power
  = 5 × 27 × 1,5^(map−1) = **135 × 1,5^(map−1)**. Ini optimistis untuk
  pemain yang baru membuka map (naga map sebelumnya lebih lemah ×1/1,5) dan
  mengasumsikan 30 telur sudah dibeli. Tanpa skill, tanpa slot tambahan,
  tanpa God Tier (terkunci).
- **Kill rate**: damage per hit = total power; hit pertama +0,35 dtk,
  berikutnya tiap 0,55 dtk (MainServer); **asumsi overhead 1,2 dtk/kill**
  (pilih target, jalan, sentuh di HP). Target **acak** mengikuti distribusi
  rarity minion, tidak menghindari yang langka, tidak cherry-pick.
  Sensitivitas overhead/power di §2.6.
- **Minion**: rarity Common 55,9 / Uncommon 27 / Rare 12 / Epic 4,5 /
  Legendary 0,5 / Mythical 0,1 (%); Scale HP ×1/1,8/3,2/6/12/25;
  GoldMult ×1/1,5/3/6/15/40; HP dasar round(90×1,8^(map−1)), Gold dasar
  round(45×1,2^(map−1)), pembulatan server persis ditiru. Jumlah slot
  10/14/18/22/26/30 per map termasuk 1 elite; respawn normal 10 dtk,
  elite 25 dtk. Kapasitas slot dicek dan tidak mengikat pada rate tipikal
  (kap 45–136 kill/mnt vs kebutuhan 22–31).
- **Drop Gems**: chance 1/3/15/30/50/60% per rarity × pengali chance map
  1,00/0,80/0,65/0,50/0,40/0,30; jumlah 1/1/1/2–3/5–8/15 × pengali jumlah
  map 1/2/4/7/12/20. Gold selalu drop (100%). Potion Luck: Epic 8%,
  Legendary 35%, Mythical 100%.
- **Elite**: 1 slot/map, 80% Legendary / 20% Mythical, GemChance ×0,5
  tambahan. Model "+elite" = bunuh elite setiap respawn, sisa siklus
  farming normal (siklus = waktu bunuh elite + 25 dtk). Ini permainan
  optimal satu pemain; **multiplayer tidak dimodelkan** (minion dibagi,
  elite bisa direbut pemain lain).
- **Tidak dimodelkan**: naga pingsan (di kode, naga pingsan tetap dihitung
  `totalPower`, jadi memang tidak mengurangi DPS — lihat §2.7), skill tree,
  potion aktif saat hatch, AutoHatch, waktu jalan antar area/toko, jeda
  pemain. Akumulasi = farming terus tanpa belanja.

### 2.2 Rate per map (tipikal)

| Map | Power | HP EV/kill | Gold EV/kill | dtk/kill | kill/mnt | Gold/mnt normal | Gold/mnt +elite | Gems/mnt normal | Gems/mnt +elite | Potion/jam +elite |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| 1 | 135 | 161 | 77,0 | 1,93 | 31,0 | 2.392 | 3.625 | 2,82 | 6,45 | 64,5 |
| 2 | 202 | 289 | 92,3 | 1,96 | 30,5 | 2.818 | 4.149 | 4,43 | 9,88 | 61,9 |
| 3 | 304 | 521 | 111,2 | 2,06 | 29,1 | 3.234 | 4.668 | 6,86 | 15,12 | 58,9 |
| 4 | 456 | 937 | 133,3 | 2,55 | 23,5 | 3.134 | 4.864 | 7,46 | 18,35 | 55,2 |
| 5 | 683 | 1.686 | 159,1 | 2,68 | 22,4 | 3.562 | 5.375 | 9,75 | 23,50 | 52,0 |
| 6 | 1.025 | 3.035 | 191,4 | 2,78 | 21,6 | 4.128 | 6.027 | 11,74 | 27,53 | 49,0 |

Catatan: audit 0.0.14 menyimpulkan Gold/menit konstan antar map dari rasio
1,2×1,5/1,8=1,0. Simulasi diskrit (ceil hit + overhead tetap) menunjukkan
Gold/mnt justru **naik** Map1→6 (+73% normal, +66% +elite) karena overhead
tetap teramortisasi dan pembulatan hit; ada dip kecil di Map4 (ambang hit).
Gems/mnt naik jauh lebih curam (×4,2 normal, ×4,3 +elite).

### 2.3 Akumulasi 15/30/60 menit (tanpa belanja)

Gold normal / +elite; Gems +elite.

| Map | Gold 15m | Gold 30m | Gold 60m | Gems 15m | Gems 30m | Gems 60m |
|---|---:|---:|---:|---:|---:|---:|
| 1 | 35.873 / 54.375 | 71.747 / 108.750 | 143.493 / 217.500 | 97 | 193 | 387 |
| 2 | 42.275 / 62.235 | 84.550 / 124.471 | 169.099 / 248.941 | 148 | 296 | 593 |
| 3 | 48.504 / 70.015 | 97.008 / 140.030 | 194.017 / 280.059 | 227 | 454 | 907 |
| 4 | 47.009 / 72.963 | 94.018 / 145.925 | 188.036 / 291.850 | 275 | 550 | 1.101 |
| 5 | 53.437 / 80.630 | 106.873 / 161.260 | 213.747 / 322.520 | 353 | 705 | 1.410 |
| 6 | 61.922 / 90.412 | 123.844 / 180.825 | 247.688 / 361.649 | 413 | 826 | 1.652 |

### 2.4 Waktu mencapai telur / unlock / Rebirth pertama

Menit farming di map itu pada rate tipikal +elite (normal dalam kurung
untuk unlock & Rebirth). Harga telur 300×2^(map−1), GOLD ×5; unlock
berikutnya 30rb×5^(map−1) dari Map1; Rebirth-1 75.000.

| Map | 1 telur | 1 telur GOLD | 30 telur | Unlock map berikut | Rebirth-1 |
|---|---:|---:|---:|---:|---:|
| 1 | 0,08 | 0,41 | 2,5 | 8,3 (12,5) | 20,7 (31,4) |
| 2 | 0,14 | 0,72 | 4,3 | 36,2 (53,2) | 18,1 (26,6) |
| 3 | 0,26 | 1,29 | 7,7 | 160,7 (231,9) | 16,1 (23,2) |
| 4 | 0,49 | 2,47 | 14,8 | 770,9 (1.196,6) | 15,4 (23,9) |
| 5 | 0,89 | 4,46 | 26,8 | 3.488,2 (5.263,2) | 14,0 (21,1) |
| 6 | 1,59 | 7,96 | 47,8 | — | 12,4 (18,2) |

Rantai unlock kumulatif (+elite, tanpa belanja lain; dalam kurung bila
sekalian membeli 30 telur tiap map): Map2 **8,3 mnt** (10,8), Map3
**44,4 mnt** (51,3), Map4 **205 mnt ≈3,4 jam** (3,7 jam), Map5
**976 mnt ≈16,3 jam** (16,8 jam), Map6 **4.464 mnt ≈74,4 jam** (75,3 jam).
Bootstrap awal jauh lebih lambat dari rate tipikal: Baby Dragon saja
(power 5, target acak) ≈246 Gold/mnt, telur pertama ≈1,2 mnt; 6 Basic
(power 30) ≈1.139 Gold/mnt. Menghindari Epic+ mempercepat bootstrap
secara nyata (tidak dimodelkan sebagai strategi utama).

### 2.5 Biaya upgrade: toko Gems dan skill tree

Toko Gems (MainServer `SHOP_PRICES`): Potion 25, Trail 100, AutoHatch 200,
Slot +1 naga 150/300/600. Menit farming +elite untuk membelinya:

| Map | Potion 25 | Trail 100 | AutoHatch 200 | Slot 150+300+600 (total) |
|---|---:|---:|---:|---:|
| 1 | 3,9 | 15,5 | 31,0 | 23,3+46,5+93,1 (162,9) |
| 2 | 2,5 | 10,1 | 20,2 | 15,2+30,4+60,7 (106,3) |
| 3 | 1,7 | 6,6 | 13,2 | 9,9+19,8+39,7 (69,4) |
| 4 | 1,4 | 5,5 | 10,9 | 8,2+16,4+32,7 (57,2) |
| 5 | 1,1 | 4,3 | 8,5 | 6,4+12,8+25,5 (44,7) |
| 6 | 0,9 | 3,6 | 7,3 | 5,4+10,9+21,8 (38,1) |

Skill tree hanya dari Rebirth Point (R_n: biaya 75rb×3^(n−1) Gold dan
Gold **direset ke 0**, point 2+n). Total farming Gold kumulatif untuk
target point, dinilai pada rate terbaik Map6+elite (6.027 Gold/mnt;
skill Kekayaan/Kekuatan penuh bisa memangkas ini paling banyak ±2×):

| Target | Rebirth | Point | Total Gold difarming | Jam di rate Map6+elite |
|---|---:|---:|---:|---:|
| Rebirth-1 | 1 | 3 | 75.000 | 0,2 |
| 1 skill maks-5 penuh | 5 | 25 | 9.075.000 | 25,1 |
| 1 skill maks-10 penuh | 8 | 52 | 246.000.000 | 680 |
| Seluruh tree | 19 | 228 | 43.584.804.975.000 | ±120 juta |

### 2.6 Sensitivitas

Gold/mnt normal Map1 / Map6: overhead 0,6/1,2/2,0 dtk →
3.468/2.392/1.691 dan 5.263/4.128/3.206. Power ×0,5/×1/×2 →
1.744/2.392/2.796 dan 2.554/4.128/5.844. Kesimpulan kualitatif (dinding
unlock, elite dominan, potion surplus) tidak berubah pada rentang ini;
waktu absolut bergeser ±30–45%.

### 2.7 Ketidakseimbangan yang ditemukan (dilaporkan, TIDAK diubah)

1. **Dinding unlock meledak, pendapatan datar.** Unlock ×5/map melawan
   Gold/mnt yang hanya naik ±1,15×/map: langkah unlock 8 mnt → 36 mnt →
   2,7 jam → 12,8 jam → 58 jam. Map2–3 terbuka dalam <1 jam, Map6 butuh
   ±74 jam farming tipikal. Harga telur (×2/map) jadi tidak relevan di map
   akhir: 30 telur Map5 hanya 27 mnt vs 58 jam unlock Map6.
2. **Skill tree praktis tidak terjangkau di atas level awal.** R1 mudah
   (12–21 mnt), tetapi satu skill maks-5 penuh = 25 jam di rate terbaik
   (yang sendiri butuh ±74 jam untuk dicapai), maks-10 = 680 jam, tree
   penuh astronomis. Biaya Rebirth ×3 melawan pendapatan datar adalah
   penyebabnya; cap bonus skill (±+50% Gold) tidak bisa mengejar ×3.
   Ditambah Gold direset ke 0 (bukan dikurangi biaya), kelebihan Gold saat
   Rebirth hangus.
3. **Elite mendominasi farming optimal.** Satu slot elite respawn 25 dtk
   memberi uplift Gold +44–55% dan Gems ×±2,3 di semua map (EV elite
   Map1: 900 Gold, 2,20 Gems, 0,48 potion per kill; Map6: 2.240 Gold,
   13,20 Gems). Permainan optimal = menunggu timer elite; distribusi
   rarity normal jadi sekunder. Di multiplayer satu elite per map juga
   jadi rebutan.
4. **Potion Luck surplus besar.** +elite menghasilkan 49–65 potion/jam
   (elite saja 0,48/kill), padahal permanen Luck ×2 hanya butuh 4/jam.
   Potion toko 25 Gems tidak punya nilai; Luck ×2 efektif permanen, dan
   dengan telur GOLD (×3) + skill Keberuntungan maks (×1,2) menjadi ×7,2:
   Basic turun 60%→17,2%, EV multiplier telur 1,96→2,99. Rarity terlindungi
   tidak diubah di sini, tetapi ekonomi luck-nya bocor lewat drop potion.
5. **HP naga tidak berpengaruh ke DPS.** Naga pingsan bangkit 6 dtk, tetapi
   `totalPower` tidak mengecualikan naga pingsan, jadi serangan minion dan
   skill Ketahanan tidak mengubah kill rate sama sekali dalam simulasi
   maupun kode. Elite Mythical Map6 (HP 42.525, damage besar) tetap bisa
   difarming tanpa risiko kehilangan damage.
6. **Toko Gems timpang antar item.** Di Map6 Trail/AutoHatch hanya
   3,6/7,3 mnt farming, sedangkan total 3 slot 38 mnt dan di Map1 163 mnt;
   slot adalah satu-satunya sink Gems jangka menengah. Bonus Gems dari
   hatch (EV 0,0115/telur) tidak berarti.
7. **Gold/mnt naik antar map** (lihat §2.2), berlawanan dengan niat
   "Gold/HP turun" — bukan masalah besar, tetapi farming map tertinggi
   selalu terbaik untuk Gold maupun Gems, tidak ada alasan kembali ke map
   lama selain elite timer yang sama di semua map.

Yang seimbang: kapasitas slot minion tidak mengikat, Gems/mnt naik monoton
dengan map, telur GOLD (×5 harga, Luck ×3) masuk akal sebagai sink, dan
Rebirth-1 tercapai dalam satu sesi. Tidak ada rekomendasi perubahan angka
di laporan ini — keputusan balancing ada di pemimpin/pengguna.
