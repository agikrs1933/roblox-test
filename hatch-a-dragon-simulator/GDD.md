# Hatch A Dragon Simulator

Hatch them. Raise them. Collect them all.

GDD Version 1.0 · 13 Desember 2026 · Design Blueprint

## 1. Visi dan identitas game

Hatch A Dragon Simulator adalah game Roblox bergenre Pet Collection Simulator yang mengambil inspirasi dari gameplay Pet Simulator X era awal, dengan naga sebagai pusat seluruh pengalaman.

Pemain memulai dari seekor Baby Dragon, mengumpulkan Gold, menetaskan telur, mengoleksi naga, menghancurkan peti, membuka dunia, melakukan Rebirth, dan mengejar naga dengan rarity paling tinggi.

---

> Catatan prototipe v0.1: Dokumen ini baru memuat GDD bagian 1 di atas.
> Bagian lanjutan GDD belum diterima. Rarity diatur pengguna; balancing
> progresi (dragon power, drop Gold, harga telur, biaya membuka map,
> Rebirth) diserahkan pengguna untuk diatur agar pemain tidak terlalu
> cepat menyelesaikan semua map, dan dapat dikoreksi setelah playtest.

## Catatan rarity dari pengguna (13 Desember 2026)

Tier rarity yang dipakai prototipe v0.1 (boleh disesuaikan bila GDD
lanjutan datang):

| Rarity | Peluang | Power | Contoh naga |
| --- | ---: | ---: | --- |
| Basic | 60% | x1 | Ember Dragon, Leaf Dragon |
| Uncommon | 25% | x2 | Aqua Dragon |
| Rare | 13,5% | x5 | Storm Dragon |
| Epic | 1,35% | x10 | Frost Dragon |
| Legendary | 0,135% | x25 | Inferno Dragon |
| Mythical | 0,0135% | x100 | Void Dragon |
| Secret | 0,00135% | x300 | Galaxy Dragon |

Starter: Baby Dragon. Warna tiap rarity berbeda jelas di model naga dan
notifikasi hatch.

## Progresi jangka panjang (balancing, 13 Desember 2026)

Pengguna mengatur rarity; progresi diatur agar pemain tidak terlalu
cepat menyelesaikan semua map:

- **Equip limit 6**: hanya 6 naga terkuat yang terpasang, mengikuti
  pemain, dan power-nya dihitung. Naga lain tetap di koleksi. Ini kunci
  anti-cepat-tamat: hatch ratusan naga lemah tidak menumpuk power.
- Power naga naik **50% per map** (`1,5^(map-1)`).
- Kesulitan HP breakable naik **80% per map** (`1,8^(map-1)`).
- Drop Gold hanya naik **20% per map** (`1,2^(map-1)`).
- Harga telur **x2 per map**, biaya membuka map **x5 per map**.

Rumus power: `power = 5 (base) x multiplier rarity x multiplier power
map asal` (dibulatkan ke bawah). Map pemain saat hatch ditentukan dari
posisi karakter (Dunia 2 di sekitar z=-135, jadi z < -80 dianggap
Map 2); naga menyimpan asal map-nya.

| Map | Power | HP | Drop Gold | Harga telur | Biaya membuka | Status |
| --- | ---: | ---: | ---: | ---: | ---: | --- |
| Map 1: Dragon Meadow | x1 | x1 | x1 | 300 Gold | - | Sudah dibangun |
| Map 2: Frost Dragon Peaks | x1,5 | x1,8 | x1,2 | 600 Gold | 30.000 Gold | Sudah dibangun |
| Map 3 (belum bernama) | x2,25 | x3,24 | x1,44 | 1.200 Gold | 150.000 Gold | Pola saja |
| Map 4 (belum bernama) | x3,375 | x5,832 | x1,728 | 2.400 Gold | 750.000 Gold | Pola saja |
| Map 5 (belum bernama) | x5,0625 | x10,4976 | x2,0736 | 4.800 Gold | 3.750.000 Gold | Pola saja |
| Map 6 (belum bernama) | x7,59375 | x18,89568 | x2,48832 | 9.600 Gold | 18.750.000 Gold | Pola saja |

Breakable Map 1: koin biasa (10 buah) HP 25/Gold 12/respawn 8 detik,
koin besar (2) HP 120/Gold 55/respawn 15 detik, peti (3) HP 350/
Gold 175/Gems 1/respawn 30 detik. Map 2 mengikuti pola HP x1,8 dan
drop Gold x1,2 dengan jumlah dan respawn yang sama: koin HP 45/
Gold 14, koin besar HP 216/Gold 66, peti HP 630/Gold 210/Gems 2.

Contoh power tiap rarity (base 5, dibulatkan ke bawah):

| Rarity | Multiplier rarity | Power Map 1 (x1) | Power Map 2 (x1,5) |
| --- | ---: | ---: | ---: |
| Basic | x1 | 5 | 7 |
| Uncommon | x2 | 10 | 15 |
| Rare | x5 | 25 | 37 |
| Epic | x10 | 50 | 75 |
| Legendary | x25 | 125 | 187 |
| Mythical | x100 | 500 | 750 |
| Secret | x300 | 1.500 | 2.250 |

### Rebirth

Rebirth pertama **75.000 Gold**, naik **x3 tiap Rebirth** berikutnya
(75.000, 225.000, 675.000, ...). Bonus multiplier Gold permanen
**+50% per Rebirth** (x1,5, x2, x2,5, ...). Gold reset ke 0, naga
tetap aman. Biaya dinamis tampil di tombol HUD dan notifikasi.

### Estimasi waktu (simulasi, bukan playtest)

Estimasi simulasi ekonomi, bukan hasil playtest: menyelesaikan Map 1
(membuka Map 2) sekitar **35-40 menit** bermain aktif optimal;
Map 2 ke Map 3 sekitar **1,5-2 jam**; map berikutnya makin lama.
Pemain kasual akan lebih lama dari estimasi ini.

## God Tier (di atas Secret, setelah Update 2)

God Tier adalah tier di atas Secret yang **dibuka setelah Update 2**.
Saat ini God Tier **terkunci** (`Enabled = false`): belum bisa diperoleh
pemain dengan cara apa pun, sistemnya hanya disiapkan.

Power God Dragon bersifat dinamis, bukan angka tetap: persennya di-roll
sekali saat God diperoleh dan tersimpan, lalu power-nya adalah persen
itu dari power naga non-God terkuat yang dimiliki pemain saat ini.
Artinya power God ikut naik bila naga terkuat pemain naik. God tidak
dihitung sebagai patokan bagi God lain (tidak rekursi).

| Varian God | Power | Keterangan |
| --- | --- | --- |
| Normal | 50-100% dari power naga terkuat | Varian standar |
| Limited | 100-200% dari power naga terkuat | Lebih kuat dari naga terkuat |
| Exclusive | 100-200% dari power naga terkuat | Sama seperti Limited, tetapi jumlah pemain yang bisa memilikinya terbatas secara global (cap awal 100 pemain, bisa diubah) |

Contoh: naga terkuat pemain adalah Secret dari Map 2 (power 2.250).
God Normal-nya berpower 1.125-2.250, God Limited/Exclusive-nya
2.250-4.500, tergantung persen hasil roll.

Cap Exclusive dijaga lewat DataStore global terpisah: slot diklaim
secara atomik, dan bila DataStore tidak tersedia klaim ditolak agar cap
tidak jebol. Fungsi pemberian God hanya ada di server dan tidak
diekspos ke client, untuk mencegah eksploitasi.
