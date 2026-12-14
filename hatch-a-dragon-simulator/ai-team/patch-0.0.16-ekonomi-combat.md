# Patch 0.0.16 — Proposal Ekonomi + Audit Combat (Tugas B+C)

**HANYA proposal.** Tidak ada perubahan `src/`, tidak publish, ekonomi baru
tidak diterapkan. Semua angka direproduksi oleh `tests/economy_sim.py`
(deterministik, seed tetap): `python3 tests/economy_sim.py` dari root proyek.
Sumber: `src/GameConfig.lua`, `src/MainServer.server.lua`, `build_place.py`
(angka dasar minion), `ai-team/patch-0.0.15-streaming-ekonomi.md` (asumsi
yang sama agar dapat dibandingkan).

Label: **VERIFIED** = terbaca langsung dari kode/konfigurasi;
**SIMULATED** = hasil hitung script dengan asumsi eksplisit di §1.1;
**NOT TESTED** = belum diuji di Roblox/HP nyata (semua proposal di §2).

---

## 1. Simulasi 15/30/60 menit, enam map (SIMULATED)

### 1.1 Asumsi eksplisit

- **Power tipikal per map**: 6 terkuat hasil 30 telur biasa dari map itu.
  Monte Carlo seed tetap (20.000 trial) atas rarity GameConfig (VERIFIED:
  Basic 60% ×1, Uncommon 25% ×2, Rare 13,5% ×5, Epic 1,35% ×10, Legendary
  0,135% ×25, Mythical 0,0135% ×100, Secret 0,00135% ×300): median jumlah
  multiplier top-6 = **27** (kuartil 21–31), median terkuat ×5, jadi total
  power = 5 × 27 × 1,5^(map−1) = **135 × 1,5^(map−1)**. Optimistis untuk
  pemain yang baru membuka map (naga map sebelumnya ×1/1,5 lebih lemah).
  Tanpa skill, tanpa slot tambahan, tanpa God Tier (terkunci, VERIFIED).
- **Kill rate**: damage per hit = total power tim; hit pertama +0,35 dtk,
  berikutnya tiap 0,55 dtk (VERIFIED); **asumsi overhead 1,2 dtk/kill**
  (pilih target, jalan, sentuh di HP). Target acak mengikuti distribusi
  rarity minion, tidak cherry-pick.
- **Minion** (VERIFIED): Common 55,9 / Uncommon 27 / Rare 12 / Epic 4,5 /
  Legendary 0,5 / Mythical 0,1 (%); Scale HP ×1/1,8/3,2/6/12/25; GoldMult
  ×1/1,5/3/6/15/40; HP dasar round(90×1,8^(map−1)), Gold dasar
  round(45×1,2^(map−1)); slot 10/14/18/22/26/30 termasuk 1 elite;
  respawn normal 10 dtk, elite 25 dtk. Elite 80% Legendary/20% Mythical,
  GemChance elite ×0,5.
- **Gems** (VERIFIED): chance 1/3/15/30/50/60% × pengali chance map
  1,00/0,80/0,65/0,50/0,40/0,30; jumlah 1/1/1/2–3/5–8/15 × pengali jumlah
  map 1/2/4/7/12/20. Gold selalu drop. Potion Luck: Epic 8%, Legendary
  35%, Mythical 100%.
- **Model "+elite"** = bunuh elite setiap respawn, sisa siklus farming
  normal (siklus = waktu bunuh elite + respawn). Permainan optimal satu
  pemain; **multiplayer tidak dimodelkan** (NOT TESTED: elite bisa direbut).
- **Tidak dimodelkan**: naga pingsan (di kode memang tidak mengurangi DPS,
  §3.2), skill tree, potion aktif saat hatch, AutoHatch, jalan antar
  area/toko, jeda pemain. Akumulasi = farming terus tanpa belanja.

### 1.2 Rate per map

| Map | Power | Gold/mnt normal | Gold/mnt +elite | Gems/mnt normal | Gems/mnt +elite | Potion/jam +elite |
|---|---:|---:|---:|---:|---:|---:|
| 1 | 135 | 2.392 | 3.625 | 2,82 | 6,45 | 64,5 |
| 2 | 202 | 2.818 | 4.149 | 4,43 | 9,88 | 61,9 |
| 3 | 304 | 3.234 | 4.668 | 6,86 | 15,12 | 58,9 |
| 4 | 456 | 3.134 | 4.864 | 7,46 | 18,35 | 55,2 |
| 5 | 683 | 3.562 | 5.375 | 9,75 | 23,50 | 52,0 |
| 6 | 1.025 | 4.128 | 6.027 | 11,74 | 27,53 | 49,0 |

### 1.3 Akumulasi 15/30/60 menit (tanpa belanja)

Gold normal/+elite; Gems normal/+elite.

| Map | Gold 15m | Gold 30m | Gold 60m | Gems 15m | Gems 30m | Gems 60m |
|---|---|---|---|---|---|---|
| 1 | 35.873 / 54.375 | 71.747 / 108.750 | 143.493 / 217.500 | 42 / 97 | 84 / 193 | 169 / 387 |
| 2 | 42.275 / 62.235 | 84.550 / 124.471 | 169.099 / 248.941 | 66 / 148 | 133 / 296 | 266 / 593 |
| 3 | 48.504 / 70.015 | 97.008 / 140.030 | 194.017 / 280.059 | 103 / 227 | 206 / 454 | 411 / 907 |
| 4 | 47.009 / 72.963 | 94.018 / 145.925 | 188.036 / 291.850 | 112 / 275 | 224 / 550 | 448 / 1.101 |
| 5 | 53.437 / 80.630 | 106.873 / 161.260 | 213.747 / 322.520 | 146 / 353 | 292 / 705 | 585 / 1.410 |
| 6 | 61.922 / 90.412 | 123.844 / 180.825 | 247.688 / 361.649 | 176 / 413 | 352 / 826 | 704 / 1.652 |

Bootstrap Map1 (target acak, normal): Baby saja (power 5) 246 Gold/mnt,
telur pertama ±1,2 mnt; 3 Basic 663 Gold/mnt; 6 Basic 1.139 Gold/mnt.
Sensitivitas: overhead 0,6/1,2/2,0 dtk → Gold/mnt normal Map1
3.468/2.392/1.691, Map6 5.263/4.128/3.206; power ×0,5/×1/×2 → Map1
1.744/2.392/2.796, Map6 2.554/4.128/5.844. Kesimpulan kualitatif §2 tidak
berubah pada rentang ini; waktu absolut bergeser ±30–45%.

---

## 2. Proposal per masalah (semua NOT TESTED, tidak diterapkan)

Paket rekomendasi gabungan dihitung di §2.6 karena opsi saling berinteraksi
(nerf elite menurunkan rate, sehingga waktu unlock/rebirth memanjang).

### 2.1 Lonjakan unlock ×5

Kini (VERIFIED): Map2–6 = 30.000/150.000/750.000/3.750.000/18.750.000 Gold
melawan Gold/mnt yang hanya naik ±1,15×/map. Langkah unlock (+elite):
8,3 mnt → 36,2 mnt → 160,7 mnt → 770,9 mnt → 3.488,2 mnt; kumulatif Map6
**74,4 jam** (+elite) / 112,6 jam (normal). Harga telur (×2/map) jadi tidak
relevan di map akhir.

| Opsi | Nilai lama → usulan | Gold/Gems per mnt | Langkah unlock (mnt, +elite kini) | Kumulatif Map6 |
|---|---|---|---|---:|
| **U1 (rekomendasi)** | pertumbuhan unlock ×5 → **×3** (30rb/90rb/270rb/810rb/2,43jt) | tidak berubah | 8,3/21,7/57,8/166,5/452,1 | **11,8 jam** (17,8 normal) |
| U2 | ×5 → ×2,5 (30rb/75rb/187,5rb/468,8rb/1,17jt) | tidak berubah | 8,3/18,1/40,2/96,4/218,0 | 6,3 jam (9,6 normal) — terlalu cepat |
| U3 | ×5 → ×3,5 (30rb/105rb/367,5rb/1,29jt/4,50jt) | tidak berubah | 8,3/25,3/78,7/264,4/837,5 | 20,2 jam (30,6 normal) |
| U4 | unlock ×5 tetap, GoldDrop ×1,2 → ×1,45/map | Gold/mnt +elite Map6 6.027→15.526; Gems tidak berubah | — | 37,0 jam, tetapi telur Map6 9.600 Gold hanya 0,62 mnt (kini 1,59) dan Rebirth ikut runtuh — inflasi |

- **Pemain baru/lama**: map yang sudah terbuka tidak dikunci lagi
  (grandfather); pemain lama yang sudah membayar mahal tidak di-refund
  (atau refund selisih sebagai Gold — keputusan pemimpin, risiko inflasi
  sesaat). Pemain baru mencapai Map6 dalam ±12–16 jam farming tipikal.
- **Risiko inflasi/eksploitasi**: sink Gold terbesar hilang ±87%; Gems
  Map6 (27,53/mnt +elite) tercapai jauh lebih awal sehingga Trail/
  AutoHatch/slot makin trivial. Mitigasi ada di nerf elite (§2.3) dan
  sink telur GOLD/Rebirth yang kini terjangkau (§2.2). Tidak ada celah
  eksploitasi baru (unlock tetap divalidasi server, VERIFIED).
- **Rekomendasi U1 ×3**: langkah terakhir tetap grind terpanjang
  (±7,5 jam pada rate kini, ±9,9 jam pada rate paket §2.6) tanpa dinding
  58 jam. U3 bila pemimpin ingin ±20–26 jam.

### 2.2 Keterjangkauan skill tree 228 point

Kini (VERIFIED): Rebirth 75.000 Gold ×3 tiap kali, Gold **direset ke 0**,
point R_n = 2+n. Pada rate terbaik Map6+elite (6.027 Gold/mnt): 1 skill
maks-5 (24 pt) = R5, total farming 9.075.000 Gold, **25,1 jam**; 1 skill
maks-10 (52 pt) = R8, 246.000.000 Gold, **680 jam**; seluruh tree 228 pt =
R19, 43,6 triliun Gold, **±120 juta jam**. Cap bonus skill (Kekayaan +50%
Gold, Kekuatan +40% damage; bersama-sama rate Map6+elite 6.027→10.265
Gold/mnt, +70%, Gems +12% — SIMULATED) tidak bisa mengejar ×3.

| Opsi | Nilai lama → usulan | Maks-5 (24 pt) | Maks-10 (52 pt) | Tree penuh 228 pt |
|---|---|---:|---:|---:|
| **S1 (rekomendasi)** | pertumbuhan biaya ×3 → **×1,35**; point 2+n & biaya skill 228 tetap | R5, 746.579 Gold, 2,1 jam | R8, 2.149.801 Gold, 5,9 jam | R19, 63.956.125 Gold, **176,8 jam** |
| S2 | ×3 → ×1,6 dan point 2+n → 4+2n | R3, 387.000 Gold, 1,1 jam | R6, 1.972.152 Gold, 5,5 jam | R13, 56.169.995 Gold, 155,3 jam |
| S3 | ×3 → ×2 dan point 2+n → 10+3n | R2, 225.000 Gold, 0,6 jam | R4, 1.125.000 Gold, 3,1 jam | R10, 76.725.000 Gold, 212,2 jam |
| S4 (ditolak) | ×3 → ×1,8 saja | R5, 4,6 jam | R8, 28,3 jam | R19, **18.359 jam** — membuktikan pertumbuhan biaya adalah tuas utama, bukan point |

Jam di atas pada rate Map6+elite kini tanpa bonus skill; dengan
Kekayaan/Kekuatan yang terbuka bertahap, waktu nyata lebih pendek
(sampai ÷1,7 di ujung), dan pada rate paket §2.6 tree penuh S1 = 226,8 jam
tanpa bonus skill. R1 tetap 75.000 Gold (±12–21 mnt) di semua opsi.

- **Dampak Gold/Gems per menit**: tidak langsung; tidak langsung lewat
  skill yang kini tercapai: maks +70% Gold/mnt dan +12% Gems/mnt di Map6
  (SIMULATED di atas), berbatas cap — tidak ada pertumbuhan tak terbatas.
- **Waktu unlock**: tidak berubah langsung; Gold yang tadinya ditabung
  untuk dinding unlock kini bersaing dengan Rebirth (Gold reset), jadi
  urutan optimal berubah — pemain memilih unlock dulu atau Rebirth dulu.
- **Pemain baru/lama**: jumlah Rebirth & point lama dipertahankan apa
  adanya (tidak dihitung ulang); pemain lama yang sudah R5+ langsung
  diuntungkan biaya berikutnya yang jauh lebih murah. Pemain baru melihat
  skill pertama penuh dalam ±2 jam farming terbaik, bukan 25 jam.
- **Risiko inflasi/eksploitasi**: bonus berbatas cap sehingga tidak ada
  ledakan ekonomi; risiko utama adalah Rebirth terasa rutin di R15+
  (biaya S1 R19 ±11,6jt Gold ≈ 32 jam rate paket — tetap grind).
  Mengganti reset-ke-0 menjadi potong-biaya-saja adalah QoL murni (total
  Gold difarming sama persis) tetapi memungkinkan rantai Rebirth dari
  tabungan; bila diadopsi, batasi 1 Rebirth per kunjungan pad.
- **Rekomendasi S1**: perubahan satu angka, mempertahankan desain point
  2+n dan total 228 yang sudah diputuskan pengguna.

### 2.3 Dominasi elite

Kini (SIMULATED): 1 slot elite respawn 25 dtk memberi uplift Gold
**+44–52%** dan Gems **+121–135%** di semua map (Map1 3.625 Gold/mnt,
6,45 Gems/mnt; Map6 6.027, 27,53). Permainan optimal = menunggu timer
elite; rarity normal sekunder; di multiplayer elite jadi rebutan.

| Opsi | Nilai lama → usulan | Map1 Gold/Gems per mnt (uplift) | Map3 | Map6 |
|---|---|---|---|---|
| E1 | respawn 25 → 60 dtk | 2.975 (+24%) / 4,53 (+61%) | 3.941 (+22%) / 10,93 (+59%) | 5.134 (+24%) / 20,10 (+71%) |
| E2 | reward elite Gold ×0,4, GemChance ×0,5→×0,25, potion ×0,25 | 2.593 (+8%) / 4,34 (+54%) | 3.292 (+2%) / 10,08 (+47%) | 3.982 (−4%) / 17,49 (+49%) |
| E3 | rarity elite 80/20 Leg/Myth → 70% Epic/25% Leg/5% Myth | 2.977 (+24%) / 4,26 (+51%) | 3.904 (+21%) / 10,14 (+48%) | 5.038 (+22%) / 18,22 (+55%) |
| **E3+E1 (rekomendasi)** | rarity E3 + respawn 25 → **45 dtk** | **2.739 (+15%) / 3,67 (+30%)** | **3.639 (+13%) / 8,84 (+29%)** | **4.700 (+14%) / 15,81 (+35%)** |

- E2 membuat elite Map6 merugi Gold (−4%: waktu bunuh lebih mahal dari
  reward-nya) — elite terasa jebakan. E1/E3 sendiri masih +22–24% Gold.
- **Waktu unlock/skill tree**: rate turun 22–25% sehingga semua waktu
  Gold memanjang ±1,3× — sudah termasuk dalam paket §2.6 (unlock Map6
  15,5 jam, tree penuh 226,8 jam tanpa bonus skill).
- **Pemain baru/lama**: pemain lama kehilangan strategi farming terbaiknya
  (Gold/mnt −22–25%); pemain baru tidak pernah mengenalnya. Elite tetap
  target paling berharga per kill, hanya tidak lagi mendominasi menit.
- **Risiko inflasi/eksploitasi**: deflasi terkendali; insentif server-hop
  demi elite segar (1 elite/map/server, timer per server — NOT TESTED di
  multiplayer) turun sebanding uplift-nya. AFK menunggu elite tetap
  mungkin tetapi bayarannya kini ±seperempat.
- **Rekomendasi E3+E1**: mempertahankan tontonan elite Legendary/Mythical
  sesekali (30%) sambil memangkas uplift ke +13–15% Gold / +29–35% Gems.

### 2.4 Surplus Potion Luck

Kini (VERIFIED drop, SIMULATED rate): Epic 8%/Legendary 35%/Mythical 100%
menghasilkan **49–65 potion/jam** (+elite) dan 8–12/jam (normal saja),
padahal Luck ×2 permanen hanya butuh **4/jam** (15 mnt/potion, bertumpuk).
Potion toko 25 Gems tidak bernilai; Luck ×2 efektif permanen, dan bersama
telur GOLD (×3) + Keberuntungan maks (×1,2) menjadi ×7,2: Basic
60%→17,2%, Epic+ 1,50%→3,10%, EV multiplier telur 1,96→2,99 (SIMULATED).

| Opsi | Nilai lama → usulan | Potion/jam +elite Map1/3/6 | Normal Map1/3/6 |
|---|---|---|---|
| P1 | drop Epic 8→1%, Leg 35→5%, Myth 100→20% | 10,5/9,6/8,0 | 1,7/1,6/1,2 |
| P2 | drop Epic 8→0,5%, Leg 35→2%, Myth 100→10% | 4,8/4,4/3,6 | 0,8/0,7/0,5 |
| P3 | drop tetap, durasi 15→5 mnt (kebutuhan 4→12/jam) | 64,5/58,9/49,0 (surplus ×4–5 tetap) | 11,8/11,1/8,2 |

- **Rekomendasi: P1 bila digabung nerf elite E3+E1** (pasokan paket
  3,0–3,7/jam, sedikit di bawah kebutuhan 4/jam sehingga toko 25 Gems
  kembali jadi sink kecil yang masuk akal); **P2 bila elite tidak diubah**
  (3,6–4,8/jam ≈ kebutuhan). Menerapkan P2 + nerf elite bersamaan
  memangkas pasokan dua kali (1,4–1,7/jam) — terlalu langka.
- **Dampak Gold/Gems per menit**: tidak langsung; tidak langsung lewat
  hatch: Luck ×2 yang tidak lagi permanen menurunkan EV multiplier telur
  2,37→1,96 pada hatch tanpa potion, memperlambat pertumbuhan power
  ±17% per telur biasa (SIMULATED). Gems toko kembali terpakai ±25
  Gems/potion kekurangan.
- **Waktu unlock/skill tree**: tidak berubah langsung (rate farming sama);
  power tumbuh lebih lambat bila pemain berhenti memakai potion — di luar
  model rate tipikal.
- **Pemain baru/lama**: stok potion lama dipertahankan (tidak disita);
  pemain lama dengan stok ratusan tetap Luck ×2 permanen sampai stok
  habis — masa transisi, bukan celah permanen. Pemain baru mengenal
  potion sebagai sumber daya.
- **Risiko inflasi/eksploitasi**: penimbunan sebelum patch diumumkan
  adalah satu-satunya eksploitasi; umumkan bersamaan dengan penerapan.
  Stacking durasi tanpa cap (VERIFIED: cap simpan 30 hari) tetap aman
  karena pasokan kini di bawah konsumsi.

### 2.5 Naga pingsan tetap full power

Penyebab di §3.2 (VERIFIED). Pangsa power naga terkuat tim tipikal
18,5% (×5 dari ×27). Simulasi cascade vs elite EV (komposisi asumsi
[5,5,5,5,5,2], target terkuat dulu, bangkit 6 dtk HP penuh):

| Opsi | Nilai lama → usulan | DPS tim saat 1 pingsan | TTK elite Map1/3/6 |
|---|---|---|---|
| **F1 (rekomendasi)** | pingsan menyumbang 100% → **0%** DPS | −18,5% | 5,30/8,05/**15,20 dtk** (kini 13,55; +12% di Map6, 2× pingsan) |
| F2 | 100% → 50% DPS | −9,3% | 5,30/8,05/14,10 dtk |
| F3 | DPS tetap 100%, bangkit 6→15 dtk | 0% (tetap visual saja) | tidak berubah — ditolak, HP tetap tidak berarti |

- Di Map1/3 tim tipikal membunuh elite sebelum ada yang pingsan (1
  penyerang); perbedaan muncul di Map6 dan bila banyak minion menyerang
  bersamaan (jumlah penyerang nyata NOT TESTED). F1 membuat Ketahanan
  (+60% HP maks) dan posisi/kiting benar-benar bernilai.
- **Dampak Gold/Gems per menit**: hanya selama ada naga pingsan;
  farming normal Map1–5 hampir tidak berubah, elite Map6 ±12% lebih lama
  per kill (SIMULATED cascade di atas).
- **Waktu unlock/skill tree**: tidak berubah berarti; Ketahanan naik
  nilai relatifnya dalam tree.
- **Pemain baru/lama**: tim lemah (Basic/Uncommon) paling terpukul —
  naga mereka pingsan dalam 0–4,2 dtk vs elite Map6 (§3.3) — tetapi
  mereka memang belum seharusnya farming elite map akhir. Pemain lama
  dengan Legendary+ hampir tidak merasakan.
- **Risiko inflasi/eksploitasi**: tidak ada inflasi. Eksploitasi baru:
  kiting (kecepatan pemain 16 vs minion 7,5/elite 6, VERIFIED) untuk
  menghindari pukulan sama sekali — sudah mungkin kini, hanya kini
  berhadiah. Implementasi F1 butuh `totalPower` membaca status pingsan
  follower (kini fungsi murni dari data) — NOT TESTED, perlu uji build.
- **Rekomendasi F1**, dengan target minion dipertahankan terkuat-dulu
  (naga terkuat jadi tank; pingsannya terasa tetapi adil).

### 2.6 Paket rekomendasi gabungan: sebelum / sesudah

U1 (unlock ×3) + S1 (Rebirth ×1,35) + E3+E1 (elite 70/25/5, respawn 45)
+ P1 (drop potion 1/5/20%) + F1 (pingsan 0% DPS). Rate paket SIMULATED;
F1 belum termasuk dalam rate (hanya saat ada yang pingsan).

| Ukuran | Kini | Paket usulan |
|---|---|---|
| Gold/mnt +elite Map1 / Map3 / Map6 | 3.625 / 4.668 / 6.027 | 2.739 / 3.639 / 4.700 (−22–25%) |
| Gems/mnt +elite Map1 / Map3 / Map6 | 6,45 / 15,12 / 27,53 | 3,67 / 8,84 / 15,81 (−43–44%) |
| Potion/jam +elite Map1–6 | 49,0–64,5 | 3,0–3,7 (kebutuhan 4) |
| Unlock Map2→6, langkah (mnt) | 8,3/36,2/160,7/770,9/3.488,2 | 11,0/28,2/74,2/222,0/594,1 |
| Kumulatif membuka Map6 | 74,4 jam | **15,5 jam** |
| Skill maks-5 / maks-10 / tree 228 | 25,1 / 680 / ±120 jt jam | 2,6 / 7,6 / **226,8 jam** (rate paket, tanpa bonus skill; s.d. ÷1,7 dengan bonus) |
| Uplift elite Gold / Gems | +44–52% / +121–135% | +13–15% / +29–35% |
| DPS saat naga terkuat pingsan | 100% | 81,5% tim tipikal |

Catatan urutan: terapkan paket sekaligus; menerapkan nerf elite/potion
tanpa U1+S1 membuat dinding unlock 74 jam menjadi ±95 jam dan tree makin
mustahil. Semua angka paket NOT TESTED di game nyata.

---

## 3. Audit combat

### 3.1 Formula dari kode (VERIFIED)

- **Power/damage naga**: `floor(5 × multiplier rarity × multiplier map
  asal)`; God = GodPercent% power non-God terkuat. Damage per hit tim =
  `totalPower` = jumlah power terpasang (6 + slot toko maks 3) ×
  (1 + Kekuatan, maks +40%). Hit pertama +0,35 dtk, lalu tiap 0,55 dtk
  selama target hidup dan pemain dalam 55 stud + area farming map itu.
  DPS tunak tim = totalPower / 0,55.
- **HP naga**: `MaxHP = max(60, floor(12 × power × (1 + Ketahanan, maks
  +60%)))`. Pingsan: bangkit HP penuh setelah **6 dtk**. **Regen**:
  2% MaxHP/dtk setelah 5 dtk tanpa kena pukul (≈55 dtk dari ~0 ke penuh —
  lebih lambat dari bangkit pingsan, insentif terbalik).
- **Minion**: HP = round(HP dasar map × Scale rarity), HP dasar
  round(90×1,8^(map−1)); **damage** = round(Damage dasar × (0,7+0,3×Scale)),
  Damage dasar round(6×1,8^(map−1)) — Common ×1,0, Epic ×2,5, Legendary
  ×4,3, Mythical ×8,2 dari dasar. AI: kejar radius 52 dari rumah, serang
  tiap **1,4 dtk** bila jarak <9, kecepatan 7,5 (elite 6) vs pemain 16.
- **Targeting**: damage minion selalu ke naga pengikut **pertama yang
  tidak pingsan** dalam urutan terpasang = terkuat dulu (VERIFIED).
  Bila semua pingsan: pemain kena min(5, 0,4×damage) bila HP>30 + knockback.

HP/damage minion per map (HP/damage per pukulan):

| Map | Common | Uncommon | Rare | Epic | Legendary | Mythical | Elite EV |
|---|---|---|---|---|---|---|---|
| 1 | 90/6 | 162/7 | 288/10 | 540/15 | 1.080/26 | 2.250/49 | 1.314/31 |
| 2 | 162/11 | 292/14 | 518/18 | 972/28 | 1.944/47 | 4.050/90 | 2.365/56 |
| 3 | 292/19 | 526/24 | 934/32 | 1.752/48 | 3.504/82 | 7.300/156 | 4.263/97 |
| 4 | 525/35 | 945/43 | 1.680/58 | 3.150/88 | 6.300/150 | 13.125/287 | 7.665/177 |
| 5 | 945/63 | 1.701/78 | 3.024/105 | 5.670/158 | 11.340/271 | 23.625/517 | 13.797/320 |
| 6 | 1.701/113 | 3.062/140 | 5.443/188 | 10.206/282 | 20.412/486 | 42.525/927 | 24.835/574 |

### 3.2 Penyebab naga pingsan tetap full power (VERIFIED)

`totalPower(data)` hanya membaca data koleksi + skill Kekuatan; ia tidak
punya akses ke model follower/atribut `Fainted`, dan `applyHit` memakai
`totalPower(data)` apa adanya. Status pingsan hanya mengubah visual
(miring), HP bar, dan siapa yang bisa dipukul berikutnya. Akibatnya HP
naga, damage minion, dan skill Ketahanan **tidak berpengaruh sama sekali**
ke kill rate; elite Mythical Map6 (HP 42.525, damage 927/1,4 dtk) bisa
difarming tanpa risiko kehilangan damage. Perbaikan = opsi F1/F2 §2.5.

### 3.3 Tes otomatis rarity × map 1/3/6 (SIMULATED, dari script)

1 naga rarity tersebut dari map tersebut, tanpa skill. DPS solo =
power/0,55 (di game nyata DPS adalah total tim). TTK tanpa overhead:
hits = ceil(HP target/power), waktu 0,35+(hits−1)×0,55. Bertahan vs
**1 penyerang** yang memukul tiap 1,4 dtk (pukulan pertama t=0), tanpa
regen; banyak penyerang bersamaan memangkasnya (NOT TESTED jumlahnya).
God contoh = Limited/Exclusive 150% power Secret map sama (asumsi
patokan terkuat = Secret; God terkunci, VERIFIED). Bertahan 0,0 dtk =
pingsan oleh pukulan pertama.

| Rarity | Map | Power | HP naga | DPS solo | TTK Common | TTK elite EV | Bertahan vs Common | Bertahan vs elite EV |
|---|---:|---:|---:|---:|---|---|---|---|
| Basic | 1 | 5 | 60 | 9 | 9,70 dtk | 144,45 dtk | 12,6 dtk | 1,4 dtk |
| Basic | 3 | 11 | 132 | 20 | 14,65 dtk | 213,20 dtk | 8,4 dtk | 1,4 dtk |
| Basic | 6 | 37 | 444 | 67 | 25,10 dtk | 369,40 dtk | 4,2 dtk | 0,0 dtk |
| Uncommon | 1 | 10 | 120 | 18 | 4,75 dtk | 72,40 dtk | 26,6 dtk | 4,2 dtk |
| Uncommon | 3 | 22 | 264 | 40 | 7,50 dtk | 106,50 dtk | 18,2 dtk | 2,8 dtk |
| Uncommon | 6 | 75 | 900 | 136 | 12,45 dtk | 182,40 dtk | 9,8 dtk | 1,4 dtk |
| Rare | 1 | 25 | 300 | 45 | 2,00 dtk | 28,95 dtk | 68,6 dtk | 12,6 dtk |
| Rare | 3 | 56 | 672 | 102 | 3,10 dtk | 42,15 dtk | 49,0 dtk | 8,4 dtk |
| Rare | 6 | 189 | 2.268 | 344 | 4,75 dtk | 72,40 dtk | 28,0 dtk | 4,2 dtk |
| Epic | 1 | 50 | 600 | 91 | 0,90 dtk | 14,65 dtk | 138,6 dtk | 26,6 dtk |
| Epic | 3 | 112 | 1.344 | 204 | 1,45 dtk | 21,25 dtk | 98,0 dtk | 18,2 dtk |
| Epic | 6 | 379 | 4.548 | 689 | 2,55 dtk | 36,10 dtk | 56,0 dtk | 9,8 dtk |
| Legendary | 1 | 125 | 1.500 | 227 | 0,35 dtk | 5,85 dtk | 348,6 dtk | 68,6 dtk |
| Legendary | 3 | 281 | 3.372 | 511 | 0,90 dtk | 8,60 dtk | 247,8 dtk | 47,6 dtk |
| Legendary | 6 | 949 | 11.388 | 1.725 | 0,90 dtk | 14,65 dtk | 140,0 dtk | 26,6 dtk |
| Mythical | 1 | 500 | 6.000 | 909 | 0,35 dtk | 1,45 dtk | 1.398,6 dtk | 274,4 dtk |
| Mythical | 3 | 1.125 | 13.500 | 2.045 | 0,35 dtk | 2,00 dtk | 994,0 dtk | 194,6 dtk |
| Mythical | 6 | 3.796 | 45.552 | 6.902 | 0,35 dtk | 3,65 dtk | 564,2 dtk | 110,6 dtk |
| Secret | 1 | 1.500 | 18.000 | 2.727 | 0,35 dtk | 0,35 dtk | 4.198,6 dtk | 823,2 dtk |
| Secret | 3 | 3.375 | 40.500 | 6.136 | 0,35 dtk | 0,90 dtk | 2.983,4 dtk | 585,2 dtk |
| Secret | 6 | 11.390 | 136.680 | 20.709 | 0,35 dtk | 1,45 dtk | 1.692,6 dtk | 333,2 dtk |
| God 150% Secret | 1 | 2.250 | 27.000 | 4.091 | 0,35 dtk | 0,35 dtk | 6.298,6 dtk | 1.234,8 dtk |
| God 150% Secret | 3 | 5.062 | 60.744 | 9.204 | 0,35 dtk | 0,35 dtk | 4.475,8 dtk | 877,8 dtk |
| God 150% Secret | 6 | 17.085 | 205.020 | 31.064 | 0,35 dtk | 0,90 dtk | 2.539,6 dtk | 499,8 dtk |

### 3.4 Scaling map akhir

Power & HP naga ×1,5/map melawan HP & damage dasar minion ×1,8/map:
TTK rarity sama memburuk ×1,2/map dan waktu bertahan ×0,833/map
(Map6 vs Map1: TTK ×2,49, bertahan ×0,40 — SIMULATED). Jadi map akhir
memang lebih berbahaya per naga setara, tetapi karena pingsan tidak
mengurangi DPS (§3.2) bahaya itu kini hanya kosmetik. Tim tipikal Map6
(power 1.025, terkuat Rare HP 2.268) membunuh elite EV dalam 13,55 dtk
sementara terkuatnya pingsan setelah ±4 pukulan elite (4,2 dtk dari
pukulan pertama) — di bawah F1 pertarungan itu memanjang ke 15,20 dtk
dengan 2× pingsan (cascade §2.5). Legendary+ praktis kebal terhadap
1 penyerang di semua map (bertahan ≥26,6 dtk vs elite, TTK elite solo
≤14,65 dtk); Basic–Rare tidak bisa solo elite di map mana pun dan harus
mengandalkan tim — sesuai desain, asalkan F1 membuat HP berarti.

---

## 4. Ringkasan rekomendasi (keputusan pemimpin/pengguna)

1. **U1** unlock ×5→×3; **S1** Rebirth ×3→×1,35 (point & 228 tetap);
   **E3+E1** elite 70/25/5 + respawn 45; **P1** drop potion 1/5/20%
   (P2 hanya bila elite tidak diubah); **F1** pingsan = 0% DPS.
2. Hasil paket (SIMULATED): Map6 terbuka ±15,5 jam (dari 74,4), tree
   penuh ±227 jam rate paket tanpa bonus skill (dari ±120 juta jam),
   uplift elite +13–15% Gold, potion 3,0–3,7/jam vs kebutuhan 4/jam.
3. Terapkan sebagai satu paket; jangan nerf elite/potion sendirian.
4. NOT TESTED: semua proposal di Roblox/HP nyata, multiplayer (rebutan
   elite, server-hop), jumlah penyerang bersamaan, implementasi F1.
