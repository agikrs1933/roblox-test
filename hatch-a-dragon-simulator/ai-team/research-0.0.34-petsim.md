# Riset Visual Pet Simulator X & Pet Simulator 99 — untuk Patch 0.0.34 Hatch A Dragon Simulator

Tanggal riset: 2026-12-15 WIB
Metode: `browser.search` + `browser.open` ke wiki/artikel gameplay. Pencarian YouTube pada sesi ini tidak mengembalikan URL video YouTube langsung yang bisa diverifikasi (hasilnya wiki/guide), jadi tidak ada klaim "menonton video" di dokumen ini — pola visual di bawah disintesis dari struktur area/fasilitas yang terdokumentasi di wiki + deskripsi screenshot HUD + pengetahuan pola genre simulator. Setiap rekomendasi ukuran stud adalah **adaptasi orisinal untuk Hatch**, bukan ukuran resmi BIG Games.

> **Batas hak cipta:** Ambil *pola* (layout, hierarki, ritme warna, skala relatif), jangan menyalin aset, model pet, ikon, nama egg/pet, tekstur, atau UI persis Pet Simulator. Semua aset Hatch harus orisinal (naga chibi, telur speckled versi sendiri, ikon sendiri).

---

## 0. Perbedaan inti PSX vs PS99 (penting untuk memilih arah)

| Aspek | Pet Simulator X | Pet Simulator 99 |
|---|---|---|
| Struktur awal | 1 **Shop** terpusat + biome berurutan (Town → Forest → Beach → Mine → Winter → Glacier → Desert → Volcano → Cave). Spawn World berisi 1 shop + 9 biome. | **Area berurutan bernomor** (Area 1 Spawn, 2 Colorful Forest, 3 Castle, 4 Green Forest, 5 Autumn, dst sampai 99 di Spawn World, lalu Tech/Void/Fantasy). |
| Telur | Membuka biome membuka 2 egg baru + varian golden-nya **di Shop pusat** (total 28 egg Spawn World: 14 normal + 14 golden). Jadi pemain bolak-balik ke shop. | Tiap area punya **egg-nya sendiri di area itu** (Egg Merchant setempat). Spawn: Cracked + Spotted; Area 2: Paw; Area 3: Grass; dst. Pemain maju terus, tidak bolak-balik. |
| Fasilitas | Semua menumpuk di Shop: eggs, mailbox, bank, daycare, leaderboard, golden machine, rank rewards, trading plaza access, dll. | Fasilitas **disebar sebagai alasan berhenti**: Area 4 Pets Equipped machine, Area 8 Egg Machine (multi-hatch), Area 20 Daycare, Area 25 Rebirth 1, dst. |
| Implikasi visual | Plaza shop besar jadi "kota" yang ramai; biome adalah ladang farming bertema. | Tiap area adalah ruangan/pulau bertema mandiri dengan egg stand + breakables + gerbang ke area berikutnya terlihat di ujung. |

**Rekomendasi Hatch:** gabungan yang sudah sejalan dengan desain pemilik — World Home ala PSX Shop (semua egg Map 1–akhir dipajang, terkunci sesuai map) **plus** egg per map ala PS99. Itu keunggulan, bukan kekurangan; pertahankan, tapi buat World Home terasa seperti plaza shop PSX dan tiap map terasa seperti area PS99.

Sumber: Spawn World PSX wiki; daftar 279 area PS99; opening route PS99.

---

## 1. Plaza spawn / area pertama

Pola yang terdokumentasi:
- **PS99 Area 1 "Spawn"** bukan ladang kosong: isinya Shop, Mailbox, Social Rewards, VIP zone, Group Rewards, Pet Box, Index Machine, Leaderboards + 2 egg pertama. Breakables ada **di sekitar spawn** sehingga loop pertama (hancurkan → 90 coins → Cracked Egg) terjadi tanpa berjalan jauh.
- **PSX Shop + Town**: Town adalah biome pertama (gratis), berisi rumah-rumah berwarna (rumah biru, ungu, dll), VIP area di kiri, akses event; Shop terpisah sebagai hub fasilitas. Rumah dipakai sebagai landmark/dekorasi sekaligus pintu rahasia.
- Fantasy World PSX memberi contoh skala shop: dari luar seperti pulau melayang, papan kuning besar berbingkai putih di atasnya, di tengah ada deretan egg melingkar (16 egg untuk 8 area), leaderboard di kanan.

Pola visual yang bisa diadaptasi (orisinal):
1. **Satu titik fokus tengah** yang terlihat dari spawn point: patung naga / fountain / pohon raksasa. Pemain baru langsung tahu "ini pusatnya". (Hatch 0.0.31 sudah punya radial plaza + patung — pertahankan, jangan ditambah ornamen acak di tengah jalur jalan.)
2. **Lantai plaza berbeda material/warna dari rumput farming** (mis. lingkaran batu terang + ring aksen warna) supaya batas "zona aman/sosial" vs "zona farming" terbaca tanpa teks.
3. **Fasilitas mengelilingi plaza menghadap ke tengah** (egg stand, hatch, rebirth, leaderboard, mailbox/reward), bukan berjajar di satu dinding. Jarak antar fasilitas cukup untuk kerumunan + pet tanpa saling menutup label.
4. **Jalur utama lebar dan kosong** dari spawn → egg pertama → gerbang Map 1 berikutnya. Di PS99 pemain tidak pernah menebak arah: breakables pertama, egg pertama, dan gerbang berikutnya berada dalam satu garis pandang berurutan.
5. **Landmark vertikal di tiap sisi** (menara jam, gerbang besar, pohon raksasa, papan nama area) agar orientasi tidak hilang saat kamera diputar di HP.
6. Rumah/bangunan dekorasi di tepi plaza: bentuk sederhana, atap segitiga warna kontras, jendela menyala — berfungsi sebagai dinding visual plaza, bukan bangunan yang harus dimasuki.

Ukuran adaptasi Hatch (rekomendasi, bukan data PS): plaza diameter ±90–120 stud; jalur utama lebar 12–16 stud; patung tengah tinggi 18–26 stud (2,5–3,5× tinggi karakter ±5 stud); bangunan tepi tinggi 14–20 stud.

## 2. Stand telur (podium, kanopi, billboard harga/peluang)

Pola yang terdokumentasi:
- PS99: tiap area 1–2 egg; harga naik tajam antar area (90 → 150 → 250 → 650 → 1.500 → 4.000 → 6.000 coins…). Egg dijual Egg Merchant setempat; hatch chance tiap pet ditampilkan sebagai persen (mis. Spotted Egg 64,5% / 29% / 6,45%), plus overlay chance Huge yang sangat kecil ditampilkan terpisah.
- PSX: egg normal + golden berdampingan; golden ≈ 9× harga normal. Pasangan ini menciptakan ritme visual "kiri biasa, kanan emas".
- Billboard egg event di spawn (contoh dari update notes komunitas): menampilkan semua pet + semua chance + model egg 3D yang "bernapas" (scale pulse) + tombol x1/x3/x10/x25/x100 dengan harga live.

Adaptasi orisinal untuk stand Hatch:
1. **Podium bertingkat 2–3 anak tangga** (silinder/kotak membulat), telur tegak speckled di atasnya, sedikit melayang + bobbing + putaran lambat. Telur adalah objek paling terang di stand (emissive ringan / rim), bukan podiumnya.
2. **Kanopi/atap kecil** di atas stand (tenda segitiga / atap melengkung warna tema map) dengan 2–4 tiang ramping. Kanopi menandai "ini toko" dari jauh dan memberi bayangan kontras. Jangan menutup telur dari kamera miring HP: kanopi cukup di atas, sisi terbuka penuh.
3. **Billboard di belakang/di atas telur**, bukan menempel di telur: nama egg (besar), harga dengan ikon mata uang, dan daftar isi + persen peluang dalam baris kecil berwarna rarity. Billboard menghadap jalur masuk stand; ukuran tetap terbaca dari 20–30 stud tapi tidak memenuhi layar saat dekat (pakai jarak render label / skala tetap, sesuai aturan pemilik: label kecil, fixed-size).
4. **Pasangan normal vs gold**: gold egg diberi mahkota + podium emas + partikel sparkle hemat; posisi konsisten (mis. gold selalu di kanan) di semua map agar pemain belajar pola sekali saja.
5. **Zona interaksi terlihat**: lingkaran/karpet di lantai depan podium + prompt "Hatch" saat dekat. Di PS, pemain tahu harus berdiri di mana tanpa tutorial teks panjang.
6. Egg terkunci (map belum terbuka di World Home): telur tetap terlihat tapi desaturasi/gelap + ikon gembok + syarat unlock di billboard. Ini memancing rasa penasaran — pola yang sama dipakai gerbang terkunci.

## 3. Gerbang antar area

Pola yang terdokumentasi:
- PS99: area dibuka berurutan, tiap gerbang berharga mata uang dunia itu (900 coins ke Area 2, 2,5k ke Area 3, 8k, 20k, 60k… lalu naik ke Gold Bars dst). Gerbang adalah **satu-satunya jalan maju**; tidak bisa melompat area. Rebirth statue berdiri di area milestone (25/50/75/99…) sebagai gerbang sistem, bukan sekadar dekorasi.
- PSX: biome dibuka dengan harga yang sama polanya (Forest 10k, Beach 75k, Mine 400k… Cave 250M); gerbang khusus seperti Dominus/Forsaken Gate berada di tengah-atas Shop sebagai pintu terkunci yang terlihat sejak awal (aspirasi jangka panjang), VIP Gate di kiri Town.

Adaptasi orisinal:
1. **Gerbang adalah bingkai arsitektur, bukan dinding polos**: dua pilar + lengkung/balok atas + papan nama area tujuan + harga unlock besar di tengah. Dari area sekarang, pemain harus bisa **mengintip warna tema area berikutnya** lewat celah gerbang (kabut/portal transparan berwarna tema tujuan).
2. Status terbaca dari jauh: terkunci = portal redup/abu + gembok + harga merah/putih; terbuka = portal terang berputar/pulse + panah lantai menyala menuju gerbang (Hatch 0.0.32 sudah punya progression arrows — samakan bahasa visualnya).
3. **Satu gerbang aspirasi** di World Home (mis. gerbang God Tier yang terkunci total sampai update topup/event, sesuai aturan pemilik) — terlihat sejak hari pertama, tidak bisa dibuka, memberi tujuan jangka panjang seperti Forsaken Gate. Jangan beri harga palsu; tulis "Segera / Event".
4. Lebar bukaan gerbang ≥ 10–14 stud, tinggi ≥ 14–18 stud, supaya pemain + rombongan naga lewat tanpa tersangkut; transisi harus mulus (sudah dikerjakan 0.0.32 — jaga agar dekorasi gerbang tidak menambah part collidable di jalur).

## 4. Area farming / breakables

Pola yang terdokumentasi:
- Jenis breakables PSX/PS99 konsisten: **coin piles (kecil/sedang/besar), crates, presents, safes, vaults, chests (mini/big/boss), diamond piles** yang tersebar acak di ladang area, plus diamond breakables spesial yang bercampur di antara breakables biasa. Mastery PSX mengkategorikan persis jenis-jenis ini.
- Loop visualnya: pet menyerbu target → health bar di atas breakable menyusut → pecah jadi koin/item yang beterbangan → koin tertarik magnet ke pemain. Chest besar/boss chest adalah titik fokus tunggal di area (mis. Huge Volcano Chest di tengah Volcano, Boss Chest di Beach/Underworld) dengan HP jauh lebih besar.
- Kepadatan: ladang terasa "penuh" tapi tiap breakable terpisah cukup jauh agar pet mengelilinginya tanpa bertumpuk; respawn terus-menerus di titik acak dalam batas area.
- Tema area mengubah **kulit** breakables + ornamen, bukan bentuk dasarnya: pemain mengenali "tumpukan koin / peti / brankas" di semua tema.

Adaptasi ke Hatch (ingat: farming Hatch = minion di area berpagar, bukan breakables — jangan mengubah desain pemilik; ambil pola keterbacaannya):
1. **Hierarki target terbaca dari ukuran + warna**: minion biasa kecil-seragam, minion langka/elite lebih besar + aksen emas/neon, "boss chest" versi Hatch = minion raksasa/miniboss tunggal di titik fokus arena. Pemain menilai nilai target dalam 1 detik.
2. **Health bar kecil di atas target yang sedang diserang saja** (bukan semua minion), menyusut + angka damage melayang singkat. Ini bahasa visual PS yang paling dikenali.
3. **Drop beterbangan lalu magnet**: Gold/Gems pecah jadi beberapa keping kecil yang meluncur ke pemain — kepuasan visual utama loop farming. Jaga jumlah partikel hemat untuk HP kentang (pooling, tanpa physics per keping).
4. Arena berpagar: pagar rendah + tiang sudut bertema, lantai arena beda warna dari luar, ornamen tema **di luar pagar / di sudut**, bukan berserakan di tengah arena (sesuai koreksi pemilik 2026-12-15: ornamen harus terkonsep per map).
5. Kepadatan minion: cukup ramai untuk terasa hidup, tapi sisakan ruang gerak; spawn ulang dengan efek pop/scale-in singkat agar tidak muncul tiba-tiba tanpa tanda.

## 5. Pet mengikuti pemain (formasi, animasi, ukuran relatif)

Pola yang terdokumentasi:
- Pet PS berbentuk **blocky/kubus lucu** dengan wajah besar; varian Golden (emas), Rainbow (warna bergeser), Shiny (sparkle). Ukuran adalah bahasa rarity: pet normal kecil di sekitar kaki/pinggang pemain, Huge jauh lebih besar dari pemain, Titanic digambarkan "lebih besar dari rumah" dan mengikuti pemain ke mana-mana — kerumunan berkumpul saat Huge muncul.
- Perilaku: pet yang di-equip mengikuti pemain; saat target dipilih/diketuk, pet menyerbu dan menyerang breakable secara otomatis; di PS99 pet juga bisa menyerang sendiri dan pemain bisa ikut mengetuk target ("pets follow taps").
- Jumlah pet aktif bertambah lewat upgrade (Pets Equipped machine), sehingga formasi membesar seiring progres — kerumunan pet adalah penanda progres yang terlihat pemain lain.

Adaptasi orisinal untuk naga Hatch (sesuai arah pemilik: chibi, terbang, tidak menutupi layar):
1. **Formasi kipas/setengah lingkaran di belakang-samping pemain**, bukan satu baris lurus dan bukan menumpuk di satu titik. Slot formasi tetap per naga + lerp halus; naga terkuat/terlangka di slot tengah-depan formasi.
2. **Ketinggian terbang berlapis** (mis. 2–4 stud di atas tanah, sedikit beda per slot) agar sayap tidak saling menembus dan siluet tiap naga terbaca.
3. **Idle**: bobbing sinkron tapi fase berbeda per naga, kepak sayap penuh, ekor bergelombang, badan miring (banking) saat belok, wajah selalu ke arah gerak/target. Ini persis koreksi pemilik soal animasi kaku — ukur dengan dot product arah hadap, bukan tebakan flip.
4. **Serang**: naga meluncur ke target, berhenti di jarak napas, semburan/serangan berdenyut, lalu kembali ke slot. Hanya naga yang ditugaskan ke target itu; jangan semua naga menyerbu satu minion kecil sampai layar penuh.
5. **Ukuran relatif** (rekomendasi): rarity dasar tinggi badan ±1,2–1,8 stud (sepinggang karakter), rarity menengah ±2–2,5 stud, tertinggi yang bisa di-hatch normal ±3–3,5 stud (setinggi karakter, lebih garang: tanduk/sayap lebih besar). God Tier (nanti, event/topup) boleh ±5–7 stud sebagai "Huge moment" — tapi tetap jangan sebesar Titanic PS karena layar HP pemilik kecil dan kuota/performa.
6. Varian warna sebagai bahasa rarity konsisten di semua map: aksen emas = gold, gradasi pelangi bergerak = rainbow, sparkle = shiny — pola umum genre, gambar sendiri.

## 6. UI HUD

Pola dari deskripsi screenshot + update notes:
- **Mata uang di bawah / kiri-bawah**: ikon + angka ringkas (3 angka signifikan, singkatan k/m/b), mata uang dunia + Diamonds (premium) selalu tampil; display menggabungkan unit besar otomatis (Coins → Gold Bars → Platinum…) agar angka tidak memenuhi layar.
- **Tombol fungsi di tepi kiri dan kanan** (inventory/pet, potion, enchant/buku di kiri; shop, achievement, trading, settings di kanan) berupa ikon kotak membulat dengan badge angka notifikasi. Tengah layar bersih untuk gameplay.
- Panel (inventory/team) adalah jendela putih membulat di tengah dengan grid slot pet, tab bernomor di atas, tombol sortir/kunci/hapus — dibuka saat perlu, bukan permanen.
- Boost/status kecil di pojok bawah; tombol event/gift di sisi kanan dengan label mencolok tapi kecil.
- PSX pernah secara eksplisit **mengecilkan currency interface karena memakan terlalu banyak ruang** — pelajaran langsung untuk HUD Hatch.

Adaptasi orisinal:
1. HUD permanen seminimal mungkin: Gold + Gems (kiri-bawah, ikon + angka ringkas), tombol menu kecil di tepi (Pet, Hatch, Rebirth, Setting), indikator map/area kecil di atas. Semua fixed-size, tidak diskalakan memenuhi layar HP (aturan pemilik).
2. Tombol bouncy membulat dengan outline tebal + gradasi (arah 0.0.31) — pertahankan satu bahasa visual untuk semua tombol; badge merah kecil untuk notifikasi.
3. Panel dibuka = satu panel tengah, latar sedikit gelap, tombol tutup besar di pojok panel. Grid naga dengan border warna rarity + label nama kecil.
4. Angka selalu ringkas (1.25k, 3.4M) dan ikon mata uang konsisten dengan ikon di billboard egg/gerbang.
5. Jangan menaruh teks panjang permanen di HUD; tutorial/petunjuk berupa panah dunia + prompt kontekstual yang hilang setelah dipahami.

## 7. Pencahayaan & warna

Pola umum PSX/PS99 dari deskripsi visual: dunia **cerah, jenuh, kartun, ramah anak** — langit biru terang, rumput hijau jenuh, bangunan pastel dengan atap warna kontras, aksen neon pada item premium/event. Tiap area punya palet tema yang langsung terbaca (salju putih-biru, lava hitam-oranye, permen pastel, hutan hijau-emas) sementara mata uang emas dan diamond biru selalu sama warnanya di semua area sebagai jangkar visual.

Adaptasi orisinal (hemat performa HP):
1. Siang cerah permanen di map awal; fog ringan berwarna langit untuk kedalaman tanpa post-processing berat. Hindari bloom/DOF berat; andalkan warna material + emissive secukupnya.
2. **Satu palet dominan + satu aksen kontras per map** (mis. Map 1 hijau daun + aksen bunga pink/kuning; Map 2 putih es + aksen biru kristal). Ornamen mengikuti palet ini — ini obat "ornamen acak tidak jelas".
3. Warna mata uang/rarity tidak berubah antar map: Gold selalu emas, Gems selalu warna khasnya, rarity selalu urutan warna yang sama.
4. Bayangan lembut seperlunya / blob shadow untuk naga terbang agar posisi terbang terbaca; jangan shadow map berat di semua part kecil.
5. Kontras nilai (value) dijaga: lantai area lebih terang/gelap jelas dari objek di atasnya; minion dan telur selalu lebih jenuh/terang dari latarnya.

## 8. Skala bangunan vs karakter

Pola: bangunan PS tidak realistis — pintu dan rumah lebih besar dari karakter (agar kerumunan + pet raksasa muat), papan nama/shop raksasa terbaca dari jauh, pohon besar dengan kanopi bulat sederhana, chest boss sebesar bangunan kecil. Karakter terasa kecil di dunia yang "mainan" (toy-like), dan itu disengaja: dunia terasa megah, pet raksasa terasa lebih megah lagi.

Adaptasi orisinal (karakter Roblox ±5 stud):
- Pintu/gerbang: tinggi 12–18 stud (2,5–3,5× karakter).
- Rumah/bangunan plaza: tinggi 14–22 stud, lebar 16–28 stud, atap segitiga besar.
- Pohon tema: batang 6–10 stud, kanopi bola diameter 10–16 stud.
- Papan nama area di atas gerbang: lebar 16–24 stud, teks terbaca dari 60+ stud.
- Podium telur: telur diameter 3–4,5 stud (setinggi dada–kepala karakter) di podium setinggi 2–3 stud — telur terasa "harta", bukan bola kecil.
- Miniboss/boss chest versi Hatch: 8–12 stud, jadi landmark arena.
- Aturan praktis: sedikit bentuk besar yang terbaca > banyak part kecil (sesuai preferensi performa pemilik).

---

## 9. Checklist penerapan patch 0.0.34 (prioritas visual)

1. [ ] Plaza: titik fokus tengah + lantai ring kontras + fasilitas menghadap tengah + jalur utama kosong ke egg pertama & gerbang.
2. [ ] Stand telur seragam semua map: podium bertingkat, kanopi tema, billboard nama+harga+peluang, pasangan gold bermahkota, lingkaran interaksi, status terkunci terbaca.
3. [ ] Gerbang: pilar+lengkung+papan nama+harga, intipan warna area tujuan, status kunci/buka terbaca dari jauh, satu gerbang aspirasi God Tier terkunci.
4. [ ] Arena farming: pagar + lantai beda warna, ornamen tema di luar/di sudut arena, hierarki ukuran minion, health bar hanya pada target aktif, drop magnet hemat partikel.
5. [ ] Formasi naga kipas berlapis ketinggian, idle bobbing fase beda + kepak penuh + banking + wajah ke target (verifikasi numerik), ukuran per rarity dibatasi agar tidak menutup layar.
6. [ ] HUD minimal fixed-size: mata uang ringkas kiri-bawah, tombol tepi ikon membulat, panel tengah saat dibuka, tengah layar bersih.
7. [ ] Palet per map: 1 dominan + 1 aksen; warna Gold/Gems/rarity konstan; siang cerah + fog ringan, tanpa post-processing berat.
8. [ ] Skala toy-like konsisten (gerbang/bangunan/papan besar, sedikit bentuk besar terbaca).
9. [ ] Semua aset orisinal; tidak ada model/ikon/nama dari Pet Simulator.

## Sumber

- Spawn World (Pet Simulator X) — struktur Shop + 9 biome, egg per biome + golden, Forsaken/VIP gate: https://petsimulatorwiki.com/wiki/spawn-world-pet-simulator-x/
- Fantasy World (Pet Simulator X) — skala shop, papan besar, deretan egg melingkar, leaderboard: https://pet-simulator.fandom.com/wiki/Fantasy_World_(Pet_Simulator_X)
- All 279 Areas in Pet Simulator 99 — urutan area, harga gerbang, fasilitas per area, egg per area: https://bloxodes.com/wiki/pet-simulator-99/areas
- Opening Route: First Eggs, Areas, and Machines — loop awal, harga egg pertama, fasilitas Spawn: https://www.petsimulator99-wiki.wiki/guides/opening-route/
- All Eggs in Pet Simulator 99 — harga + persen peluang hatch per egg: https://techwiser.com/all-eggs-in-pet-simulator-99/
- Eggs and Hatching in Pet Simulator 99 — Egg Merchant per area, overlay Huge chance, golden/rainbow: https://petsimulator99wiki.wiki/guides/eggs-and-hatching/
- Getting Started in Pet Simulator 99 — loop breakables, egg merchant, rebirth shrine: https://petsimulator99wiki.wiki/guides/getting-started/
- Pet Simulator 99 (Bloxdex) — loop inti, breakables, dunia/area: https://bloxdex.gg/games/pet-simulator-99
- Diamonds Farming in Pet Simulator 99 — diamond breakables, chest/present/safe: https://petsimulator99wiki.wiki/guides/diamonds-farming/
- Mastery (Pet Simulator X) — kategori breakables: coin/diamond piles, crates, presents, vaults & safes, chests: https://pet-simulator.fandom.com/wiki/Mastery_(Pet_Simulator_X)
- Pet Simulator X Halloween Update (BIG Games) — currency interface dikecilkan karena memakan ruang, trading plaza dibuat lebih kecil/cozy: https://www.biggames.io/post/pet-simulator-x-halloween-update
- Pet Simulator 99 (Roblox Wiki) — pet menyerang sendiri, pemain mengetuk target, pets follow taps: https://robloxs.wiki/wiki/big-games-pets/pet-simulator-99/
- Currencies PS99 — tangga mata uang, display ringkas maksimal 3 unit: https://bloxodes.com/wiki/pet-simulator-99/currencies
- How to Get Diamonds PS99 — posisi display mata uang, pembulatan 3 angka signifikan: https://www.petsimulator99.wiki/diamonds/pet-simulator-99-how-to-get-diamonds/
