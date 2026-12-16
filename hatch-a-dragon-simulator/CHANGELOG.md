# CHANGELOG — Hatch A Dragon Simulator

> Terakhir diperbarui: 15 Desember 2026.
> Semua publish di bawah **PRIVAT** ke Place 89499371320463
> (Universe 10786680813), anggaran Rp0, kecuali dinyatakan lain.
> Detail tiap patch: `ai-team/patch-0.0.N.md`. Label QA:
> VERIFIED = terukur dari build/audit/publish; SIMULATED = hitung
> script; NOT TESTED = belum diuji di HP pemilik.
> Nomor versi Roblox yang tidak tercatat di laporan ditandai "—".

## Belum terpublish

### 0.0.35 — sedang dikerjakan (15 Des 2026)
Animasi terbang klien diperdalam (kepakan engsel bahu, bob sinkron,
banking, glide saat menyerang) + ornamen baru (`blender-v0035/`,
`blender-v0035-ornamen/`). Belum terpublish saat changelog ini ditulis;
jangan anggap isi workspace = isi game live (live = 0.0.34 v61).

## Terpublish

### 0.0.54 — Roblox v79
Koreksi pemilik: gerakan naga diperlambat (kepakan hover
2,00->0,85Hz, serang 3,00->1,35Hz, bob/roll/pitch/squash/ekor
separuh, follow lembut, terbang tunggangan 27->18 stud/dtk) dan
bug auto-dismount diperbaiki (Seat keluar dari model naga agar
PivotTo visual klien tidak memutus SeatWeld; SeatPart hilang
didudukkan ulang, lompat dikunci selama menunggangi, turun hanya
tombol Turun/teleport/respawn sah). Audit 15/15, publish v79
PRIVATE. NOT TESTED HP pemilik. Detail `ai-team/patch-0.0.54.md`.

### 0.0.53 — Roblox v78
MASTER VISUAL OVERHAUL lanjutan: gestur pemain idle/walk/run/
jump/land/interaksi/hatch/victory, NPC bicara+balon+respon,
naga berkedip/menoleh/perilaku penasaran-ngantuk-bahagia-
bermain/perkenalan, egg cracking sequence lengkap, VFX breath/
wing trail/portal/currency/highlight, environment animation,
UI polish + sound orisinal, shrine Blender 2684 tris Approved
di 6 map. Audit 12/12, publish v78 PRIVATE. NOT TESTED HP
pemilik. Detail `ai-team/patch-0.0.53.md`.

### 0.0.52 — Roblox v76
TOTAL VISUAL OVERHAUL: audit visual, lighting/atmosfer per world
(7 zona), landmark tema + orb/kristal/firefly, NPC Pemandu Naga
hidup, telur melayang+glow, personality+aura naga per rarity,
kilatan hatch + gesture kemenangan, feedback tombol. Emitter
6->56, PointLight 38, audit 16/16, publish v76 PRIVATE.
NOT TESTED HP pemilik. Detail `ai-team/patch-0.0.52.md`.

### 0.0.51 — Roblox v75
God Normal/Limited/Exclusive otomatis diterima pemilik saat join
(idempoten, tetap terkunci player lain), popup informasi hatch
solid terbaca, menu Telur kanan dihapus — ketuk telur naga di map
membuka pilihan hatch x1/x2/x3, GOLD 8x, x5/x10/Max terkunci,
server validasi dekat stand telur. Audit 30/30, publish v75
PRIVATE. NOT TESTED HP pemilik. Detail `ai-team/patch-0.0.51.md`.

### 0.0.50 — Roblox v74
God uji pemilik lewat Debug (Normal/Limited/Exclusive Map 6,
idempoten, God tetap terkunci player lain/topup/event), menu Naga
equip manual semua naga tersimpan per ID + mode Terkuat Otomatis,
tombol Tunggangi/Turun God Exclusive tanpa pelana. Audit 28/28,
publish v74 PRIVATE. NOT TESTED HP pemilik. Detail
`ai-team/patch-0.0.50.md`.

### 0.0.49 — Roblox v73
Render target plaza Map 1 (disetujui pemilik) dipasang: checker
ungu-krem bingkai teal, chevron emas jalur, bola emas gerbang,
pelangi raksasa belakang farming, bukit tengah, awan, bola cyan
Rebirth (+99 part, 5.339 item). Popup menu kanan Naga/Telur/Toko/
Skill/Rebirth solid gelap transparansi 0, isi ZIndex di atas panel,
teks putih stroke gelap. VERIFIED build/audit, publish v73 PRIVATE.
NOT TESTED HP pemilik. Detail `ai-team/patch-0.0.49.md`.

### 0.0.48 — Roblox v72
Plaza Map 1 lebih Pet Simulator: papan tanda in-world diperbesar
7,2x2,0 stud terbaca, lantai checker diperdalam krem/pink pekat,
bingkai mint, 2 papan spawn berlebih dihapus (item 5.256->5.240).
VERIFIED build/audit, publish v72 PRIVATE. NOT TESTED HP pemilik.
Detail `ai-team/patch-0.0.48.md`.

### 0.0.47 — Roblox v71
Patung naga Map 1 dipindah dari tengah plaza (10 stud di depan
spawn, memenuhi layar saat login) ke sisi kiri plaza (-50,30),
53 stud dari spawn, diperkecil podium 17->11 dan patung 8,5->6
stud; konsep patung tetap. Label Toko/Skill yang kosong diperbaiki
(caption ZIndex tertutup tombol). VERIFIED build/audit 5.256 item,
publish v71 PRIVATE. NOT TESTED HP pemilik.
Detail `ai-team/patch-0.0.47.md`.

### 0.0.46 — Roblox v70
Pohon/rumput/lantai tema lebih maksimal. Detail
`ai-team/patch-0.0.46.md`.

### 0.0.45 — Roblox v69
Label menu kanan terbaca. Detail `ai-team/patch-0.0.45.md`.

### 0.0.44 — Roblox v68
Minion terkunci keras di area farming semua map (spawn/respawn/
wander/chase diaudit+diperbaiki tiap tick); gerbang visual Map 1
diselaraskan ke pagar z=10 dan lantai farming diperluas penuh.
Tiang/bola lampu, semak bola, bunting bola, bola gerbang dihapus
(item 5155 -> 5061). Label versi v0.0.44. VERIFIED audit 32/32,
120 minion 0 di luar, publish v68 PRIVATE. NOT TESTED HP pemilik.
Detail `ai-team/patch-0.0.44.md`.

### 0.0.43 — Roblox v67
God Limited/Exclusive 12 varian rig lentur dewasa garang terpasang
(60 mesh Approved, <8k tri), God tetap terkunci topup/event, sistem
tunggangan Exclusive belum ada. Telur semua map normal+gold
diperkecil 6,4 -> 3,6 stud, stand 14,6 -> 10,2. VERIFIED audit
32/32, publish v67 PRIVATE. NOT TESTED HP pemilik. Detail
`ai-team/patch-0.0.43.md`.

### 0.0.42 — Roblox v66
Ornamen asimetris alami + spawn minion acak area farming.

### 0.0.41 — Roblox v65
Bersihkan 718 ornamen bertumpuk.

### 0.0.40 — Roblox v64
Pohon menempel tanah, label kanan + panel menu terbaca.

### 0.0.39 — Roblox v63
60 varian naga, minion, telur, mesin gold World 4, aturan gold
8x/1,5-1,7x, hatch 1-3, farming 52%.

### 0.0.34 — Roblox v61
Rombak Map 1 gaya Pet Simulator (plaza checker krem-pink, bukit
berlapis, pelangi raksasa, pohon chunky berbuah, arch DRAGON MEADOW)
+ animasi visual naga/minion dipindah ke client (`AnimClient`,
RenderStepped) karena animasi server tereplikasi patah-patah ke HP.
Gameplay/rarity/drop tidak diubah. VERIFIED build/audit 21/21, session
lock 27/27, publish v61 PRIVATE. NOT TESTED HP pemilik.

### 0.0.33 — Roblox v60
Bangun ulang visual total sesuai render target yang disetujui pemilik:
plaza radial mint-pink, patung naga emas, stall telur, gerbang portal
pusaran bergembok, mesh Blender baru 8/8 Approved <8k tri (6 naga chibi
chunky + minion). Pemilik menilai hasil belum sesuai render.
VERIFIED build/audit 21/21/session lock 27/27. NOT TESTED HP pemilik.

### 0.0.32 — Roblox v59
All-in-one 12 poin: panah chevron progresi, papan info map, gerbang
buka mulus anti double-charge, dan gap lain dari audit 0.0.31.
VERIFIED build XML 4382 item, audit 21/21, session lock 27/27.
NOT TESTED HP pemilik.

### 0.0.31 — Roblox v58
Update besar target 80–90% kualitas Pet Simulator: world 6 map plaza
radial + patung naga, stand telur cincin emas + papan persen drop,
gerbang portal raksasa, jejak kilau naga. NOT TESTED HP pemilik.

### 0.0.30 — Roblox v57
Animasi diperbesar agar terbaca di HP (sayap overlay 4x, kepakan
1,30 rad, bob 0,80; minion loop 20Hz hop/waddle/lunge lebih besar);
ornamen generik dihapus. NOT TESTED HP pemilik.

### 0.0.29 — Roblox v56
Map lebih terkonsep: ornamen acak dikurangi (prop tema 6→2 simetris
per map), pilar/arch/strip tema simetris; animasi elastis harmonik
naga/minion. VERIFIED audit inti 24/25 (1 fail cek versi lama di tes),
session lock 27/27. NOT TESTED HP pemilik.

### 0.0.28 — Roblox v55
Stabilisasi: petunjuk saat ketuk minion dari luar pagar, rate-limit
log debug, perbaikan leak cache sayap/savingPlayers, petunjuk 60 detik.

### 0.0.27 — Roblox v53
Stabilisasi + kesiapan uji pemilik: audit alur inti (hatch/equip/
farming/save), **menu debug khusus pemilik Raic1998** (server-validated),
log error otomatis. Checklist uji: `CHECKLIST-TEST-0.0.27.md`.

### 0.0.26 — Roblox v52
World dibersihkan (plaza checker rapi, jalur berbingkai, kanopi stand
bergaris, lighting tidak silau); naga diperkecil per rarity
(Basic 0,38 … Secret 1,0; God tetap terbesar).

### 0.0.25 — Roblox v51
Perintah Antigravity: satu sumber yaw arah hadap, sway dibatasi
(dot wajah-target ≥0,9968), visual/performa/UI.

### 0.0.24 — Roblox v50
Orientasi naga/minion definitif: rantai vektor diukur numerik —
upload membalik sumbu Z mesh sehingga yaw 180° tambahan adalah flip
ganda; dihapus, ornamen dicerminkan, asal napas disesuaikan.

### 0.0.23 — Roblox v49
Naga chibi imut (kepala besar, mata berkilau, pipi pink) + animasi
terbang sungguhan, formasi V lebar, skala rarity 0,52–1,38.

### 0.0.22 — Roblox v48
Mesh naga baru 6 map (badan horizontal, leher panjang), rarity makin
garang (skala 0,72–2,15), napas elemen, telur stand tegak berbintik
gaya Pet Simulator menggantikan mangkuk terbalik.

### 0.0.21 — Roblox v47
Desain naga per rarity dan per map: tint, cincin rarity, ciri map,
kerah/tanduk/permata/mahkota/halo/aura God (overlay maks ±24 part/naga).

### 0.0.20 — Roblox v46
Koreksi screenshot pemilik: bar mata uang menempel atas, menu kanan
berlabel teks jelas, arah hadap naga.

### 0.0.19 — Roblox v45
Perintah Gemini: LOD naga >50 stud, idle ±20Hz, streaming 70/85,
hard cap skill, hitbox lunge 7,5 stud, unlock map x4
(kumulatif ±32,7 jam SIMULATED), elite spawn −15%, potion drop −25%.

### 0.0.18 — Roblox v44
Mesh naga/minion tegak 3D dibangun ulang (yaw wajah, kedalaman naga
x1,55), animasi hidup, lebih ringan.

### 0.0.17 — Roblox v43
Koreksi playtest pemilik: hanya minion ditarget menyerang balik,
minion diperkecil + animasi serangan, ornamen tidak menghalangi layar;
session lock 0.0.16 ikut terpublish.

### 0.0.16 — lokal dulu, terpublish bersama 0.0.17
Session lock DataStore + 27 tes mock (`tests/session_lock_test.luau`),
audit aset GLB/decimate, proposal ekonomi (tidak diterapkan).

### 0.0.15 — Roblox v42
Validasi aset GLB vertex-color, analisis streaming + simulasi ekonomi,
audit UI/QA penyimpanan-multiplayer (perbaikan bug kritis load gagal).

### 0.0.14 — Roblox v41
Validasi 234 model tertanam (19 MeshId unik, semua Approved/Active).

### 0.0.13 — Roblox v40
Model terlihat: mesh ditanam di place menggantikan muat async
`InsertService:LoadAsset` yang gagal/lambat di HP; optimasi + UI orisinal.

### 0.0.12 — Roblox —
Biaya point skill bertingkat (skill maks 10 total 52, maks 5 total 24,
seluruh tree 228 point).

### 0.0.11 — Roblox v37
Bonus skill per level bertingkat, batas total sama seperti 0.0.10.

### 0.0.10 — Roblox v36
Rebirth Point + skill tree menggantikan bonus Gold +50%/Rebirth
(keputusan pemilik: bonus lama meledak di Rebirth tinggi).

### 0.0.9 — Roblox —
HUD satu baris kecil di atas kanan; ornamen dimaksimalkan.

### 0.0.8 — Roblox —
Chance Gems menurun saat jumlah naik (pengali chance per map
x1,00/0,80/0,65/0,50/0,40/0,30).

### 0.0.7 — Roblox —
Jumlah Gems berbeda per map (pengali x1/2/4/7/12/20).

### 0.0.6 — Roblox —
Chance drop Gems per minion (1/3/15/30/50/60%), roll saat mati,
tidak ada yang 100%.

### 0.0.5 — Roblox v30
Koreksi pemilik: kotak berpagar = **area farming** (bukan area aman)
berisi hanya minion; breakable koin/peti dihapus total.

### 0.0.4 — Roblox —
Warna naga diperbaiki (konversi sRGB→linear), map lebih besar,
minion Common–Mythical 10–30 per map, toko Gems.

### 0.0.3 — Roblox v27
15 model Blender asli (chunky pastel low-poly) menggantikan part kotak
polos. God Tier tetap terkunci total.

### 0.0.1–0.0.2 / prototipe v0.1 — 13 Des 2026
Prototipe awal dari GDD v1.0: Baby Dragon pengikut, hatch rarity
pemilik, 2 dunia, gerbang, Rebirth, DataStore, God Tier disiapkan
terkunci. Lihat `GDD.md` dan `README.md` (sebagian angka sudah
digantikan patch berikutnya).
