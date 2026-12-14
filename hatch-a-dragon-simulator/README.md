# Hatch A Dragon Simulator — Prototipe v0.1

Tagline: **Hatch them. Raise them. Collect them all.**

Prototipe game Roblox bergenre Pet Collection Simulator untuk akun
**Raic1998**, dibuat tanpa Roblox Studio di sisi pengguna. File place
dihasilkan oleh builder Python dari source Luau di folder `src/`.

> Status: **belum dipublish dan belum teruji di Roblox Studio sungguhan.**
> File `.rbxlx` sudah divalidasi sebagai XML dan script-nya diperiksa
> secara logika, tetapi perilaku di dalam Roblox (fisika, prompt, HUD di
> HP, DataStore) masih harus dibuktikan saat playtest pertama.

## Isi folder

| File | Fungsi |
| --- | --- |
| `HatchADragonSimulator.rbxlx` | File place Roblox (XML) hasil builder, siap dibuka/diimpor di Roblox Studio |
| `build_place.py` | Builder: membuat ulang `.rbxlx` dari `src/` |
| `src/GameConfig.lua` | Harga, rarity, peluang, multiplier power, warna naga |
| `src/MainServer.server.lua` | Script server: data pemain, naga pengikut, koin/peti, hatch, gerbang, Rebirth, DataStore |
| `src/HudClient.client.lua` | HUD: Gold/Gems/Rebirths/power, tombol Hatch & Rebirth, notifikasi |
| `GDD.md` | GDD v1.0 bagian 1 + catatan rarity dari pengguna |
| `README.md` | Dokumen ini |

Untuk mengubah game: edit file di `src/` (atau minta koreksi), lalu jalankan
`python3 build_place.py` untuk menghasilkan `.rbxlx` baru.

## Fitur v0.1

- Pemain mulai dengan **Baby Dragon** yang mengikuti di belakang pemain
  (model sederhana dari Part bawaan, tanpa aset eksternal).
- Leaderstats **Gold / Gems / Rebirths** + HUD yang menampilkan naga
  terpasang (equip limit **6 naga terkuat**; hanya power mereka yang
  dihitung), total power terpasang, dan multiplier Gold.
- **Koin dan peti** di Dunia 1 dan Dunia 2: klik atau sentuh untuk
  menghancurkan; damage = total power 6 naga terkuat terpasang; hadiah
  Gold (dan Gems dari peti); objek respawn otomatis. Map 1: koin biasa
  HP 25/Gold 12, koin besar HP 120/Gold 55, peti HP 350/Gold 175.
  Map 2: HP x1,8, drop Gold x1,2 (koin HP 45/Gold 14, koin besar
  HP 216/Gold 66, peti HP 630/Gold 210).
- **Hatch telur** lewat stand telur (tombol E / prompt) atau tombol HUD.
. Power naga naik 50% per map, HP breakable naik 80% per map, drop
  Gold hanya naik 20% per map, harga telur x2 per map (Map 1: 300 Gold,
  Map 2: 600 Gold), dan biaya membuka map x5 per map. Rarity-nya:

  | Rarity | Peluang | Power | Contoh naga |
  | --- | ---: | ---: | --- |
  | Basic | 60% | x1 | Ember Dragon, Leaf Dragon |
| Uncommon | 25% | x2 | Aqua Dragon |
| Rare | 13,5% | x5 | Storm Dragon |
| Epic | 1,35% | x10 | Frost Dragon |
| Legendary | 0,135% | x25 | Inferno Dragon |
| Mythical | 0,0135% | x100 | Void Dragon |
| Secret | 0,00135% | x300 | Galaxy Dragon |

  
  
  
  
  
  

  Warna model naga dan notifikasi hatch berbeda per rarity. Hanya
  **6 naga terkuat terpasang** yang mengikuti pemain dan power-nya
  dihitung; sisanya tetap di koleksi. Hatch Legendary/Mythical/Secret
  memberi bonus Gems.
- **Gerbang Dunia 2** (Frost Dragon Peaks): terbuka permanen per pemain
  seharga 30.000 Gold, berisi koin/peti dengan HP 80% lebih sulit dari
  padanannya di Dunia 1, tetapi drop Gold hanya naik 20% (koin HP 45/
  Gold 14, koin besar HP 216/Gold 66, peti HP 630/Gold 210/Gems 2),
  plus pad untuk kembali ke Dunia 1. Biaya membuka map x5 per map:
  pola Map 3 = 150.000 Gold, Map 4 = 750.000 Gold.
- **Rebirth** pertama 75.000 Gold, naik x3 tiap Rebirth berikutnya
  (225.000, 675.000, ...): Gold reset ke 0, naga tetap, multiplier
  Gold permanen +50% per Rebirth. Biaya dinamis tampil di tombol HUD.
- **God Tier** di atas Secret, **terkunci sampai setelah Update 2**
  (`Enabled = false`, belum bisa diperoleh pemain). Sistemnya sudah
  disiapkan: Normal = 50-100% power naga non-God terkuat pemain,
  Limited = 100-200%, Exclusive = 100-200% dengan cap global awal 100
  pemilik yang dijaga DataStore terpisah. Fungsi pemberiannya internal
  server saja, tidak diekspos ke client.
- **DataStore** dengan `pcall`: data tersimpan saat keluar, autosave tiap
  2 menit, dan `BindToClose`. Bila API access mati (mis. playtest privat
  tanpa izin), game tetap jalan dengan data sesi dan memberi peringatan
  di output, bukan error yang menghentikan game.

## Cara publish privat (langkah umum)

Pengguna tidak punya PC/Roblox Studio, jadi langkah ini dilakukan oleh
pihak yang memegang file ini, ke akun Raic1998:

1. Buka `HatchADragonSimulator.rbxlx` di Roblox Studio
   (File → Open from File), atau impor file place ini ke experience baru.
2. Di Studio: File → Publish to Roblox, buat experience baru dengan nama
   "Hatch A Dragon Simulator".
3. **Jangan langsung publik.** Di Creator Hub, buka experience tersebut
   dan pastikan audiens/izinnya **privat** (hanya pemilik dan playtester
   yang diundang yang bisa masuk).
4. Bila ingin data tersimpan saat playtest dari Studio: Game Settings →
   Security → aktifkan akses API Studio. Tanpa itu pun game tetap bisa
   dimainkan, hanya datanya tidak tersimpan antar sesi.
5. Undang akun Raic1998 sebagai playtester bila publish dilakukan dari
   akun lain, lalu kirim link privatnya untuk dicoba.
6. Setelah koreksi selesai dan pengguna setuju, barulah ubah audiens
   menjadi publik.

## Cara playtest

1. Masuk ke game privat dari HP/perangkat pengguna.
2. Pastikan Baby Dragon muncul dan mengikuti, HUD menampilkan
   Gold/Gems/Rebirths.
3. Klik/sentuh koin sampai hancur; cek Gold bertambah dan koin respawn.
4. Kumpulkan 300 Gold, hatch telur dari stand atau tombol HUD; cek naga
   baru muncul, power naik, dan notifikasi berwarna sesuai rarity.
5. Uji gerbang Dunia 2 sebelum cukup Gold (harus menolak dengan pesan),
   lalu setelah 30.000 Gold (harus terbuka dan teleport).
6. Di Dunia 2, hatch telur (harus 600 Gold) dan cek power naga baru
   1,5x power rarity yang sama dari Dunia 1 (mis. Legendary 125 ->
   187, Secret 1.500 -> 2.250); teks tombol Hatch di HUD harus berubah
   mengikuti map. Koin/peti Dunia 2 harus 80% lebih sulit dari
   padanannya di Dunia 1, dengan drop Gold hanya 20% lebih besar.
7. Uji Rebirth di bawah 75.000 Gold (harus menolak dengan biaya
   dinamis yang benar), lalu setelah cukup (Gold reset, multiplier
   Gold x1,5, naga tetap; tombol HUD berubah jadi 225.000 Gold).
8. Keluar dan masuk lagi untuk memeriksa data tersimpan (bila API access
   aktif), termasuk asal map tiap naga.

## Koreksi yang bisa diminta pengguna

- Nama game, nama dunia, nama/warna/bentuk naga, dan contoh naga per rarity.
- Harga telur, harga Dunia 2, harga Rebirth, dan hadiah koin/peti
  (terlalu cepat/lambat mengumpulkan Gold).
- Peluang rarity dan multiplier power.
- Ukuran/posisi map, stand telur, gerbang, dan dekorasi.
- Tampilan HUD dan tombol di HP (ukuran, posisi, bahasa teks).
- Fitur berikutnya dari GDD lanjutan, misalnya: telur berbeda per dunia,
  upgrade/fusi naga, shop, quest, leaderboard global, musik/efek suara,
  animasi hatch, dan dunia ketiga.

## Keterbatasan v0.1

- Belum teruji di Roblox Studio / server Roblox sungguhan; baru validasi
  XML, pemeriksaan script, dan logika di atas kertas.
- Model naga masih bentuk Part sederhana, belum ada animasi sayap/ekor
  selain gerakan mengambang mengikuti pemain.
- Naga belum menyerang otomatis seperti pet di Pet Simulator X; pemain
  mengklik/menyentuh koin dan peti, damage-nya dari total power naga.
- Hanya satu jenis telur dan dua dunia; belum ada shop, quest, trading,
  atau gamepass.
- Gerbang Dunia 2 memakai teleport per pemain; dinding gerbang hanya
  visual, jadi pemain yang belum membuka tetap tidak bisa masuk karena
  teleport-nya yang dikunci, bukan karena dinding fisik.

## Progresi jangka panjang & God Tier

Balancing agar pemain tidak terlalu cepat menyelesaikan semua map:
**equip limit 6 naga terkuat** (hanya power mereka yang dihitung),
power naga +50% per map, HP breakable +80% per map, drop Gold hanya
+20% per map, harga telur x2 per map, biaya membuka map x5 per map.

| Map | Power | HP | Drop Gold | Telur | Biaya membuka |
| --- | ---: | ---: | ---: | ---: | ---: |
| Map 1 Dragon Meadow | x1 | x1 | x1 | 300 Gold | - |
| Map 2 Frost Dragon Peaks | x1,5 | x1,8 | x1,2 | 600 Gold | 30.000 Gold |
| Map 3 (pola) | x2,25 | x3,24 | x1,44 | 1.200 Gold | 150.000 Gold |
| Map 4 (pola) | x3,375 | x5,832 | x1,728 | 2.400 Gold | 750.000 Gold |
| Map 5 (pola) | x5,0625 | x10,4976 | x2,0736 | 4.800 Gold | 3.750.000 Gold |
| Map 6 (pola) | x7,59375 | x18,89568 | x2,48832 | 9.600 Gold | 18.750.000 Gold |

Breakable Map 1: koin HP 25/Gold 12/respawn 8 dtk (10 buah), koin besar
HP 120/Gold 55/respawn 15 dtk (2), peti HP 350/Gold 175/Gems 1/respawn
30 dtk (3). Map 2 (HP x1,8, Gold x1,2, jumlah/respawn sama): koin
HP 45/Gold 14, koin besar HP 216/Gold 66, peti HP 630/Gold 210/Gems 2.
Contoh power: Legendary Map 1 = 125, Map 2 = 187; Secret Map 1 =
1.500, Map 2 = 2.250. Tabel lengkap tiap rarity ada di `GDD.md`.

Rebirth: pertama 75.000 Gold, naik x3 tiap Rebirth, bonus multiplier
Gold +50% per Rebirth, naga tetap aman.

Estimasi simulasi ekonomi (bukan playtest): Map 1 selesai (membuka
Map 2) sekitar 35-40 menit bermain aktif optimal, Map 2 ke Map 3
sekitar 1,5-2 jam, map berikutnya makin lama; pemain kasual lebih lama.

God Tier (Normal 50-100%, Limited 100-200%, Exclusive 100-200% dengan
cap global awal 100 pemilik, semuanya dari power naga non-God terkuat
pemain) baru dibuka setelah Update 2 dan saat ini terkunci. Contoh:
naga terkuat Secret Map 2 (2.250) membuat God Normal berpower
1.125-2.250 dan God Limited/Exclusive 2.250-4.500.
