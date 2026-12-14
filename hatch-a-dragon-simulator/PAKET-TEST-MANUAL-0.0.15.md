# Paket Pengujian Manual 0.0.15 — Hatch A Dragon Simulator

Penguji langsung hanya: **Pemilik proyek** dan **satu teman penguji**.
AI bukan penguji pemain. Pengujian pemain TIDAK dinyatakan berhasil
tanpa laporan penguji.

Setiap pengujian mencatat: versi game, perangkat, langkah,
hasil diharapkan, hasil aktual, screenshot/rekaman bila ada.

## Peran A — Pemilik (gameplay HP, visual, performa, ekonomi)
Satu sesi singkat hemat kuota, urutan ini saja lalu keluar:
1. Masuk game privat, tunggu ±10 detik di plaza Map 1.
2. Visual: stand telur pink/gold, gerbang, pohon, rumah, naga pengikut
   terlihat utuh dan berwarna (bukan tiang polos)? Screenshot plaza.
3. Area farming: masuk celah pagar, minion berwarna, ketuk 1 minion,
   naga menyerang, minion melawan balik, minion tidak keluar pagar.
   Screenshot farming.
4. Performa: rasa lancar/patah, model muncul langsung/terlambat/tidak,
   teleport Map 2 (bila terbuka) pop-in parah atau tidak.
5. Ekonomi rasa: waktu farming untuk telur pertama terasa wajar atau lama.
6. Catat Gold/Gems/naga, keluar, masuk lagi, angka sama.

## Peran B — Teman penguji (multiplayer, UI, teleport, transaksi, bug)
1. Masuk bersamaan dengan pemilik di server yang sama: naga dan minion
   pemain lain terlihat bergerak wajar, tidak ada duplikasi reward saat
   dua pemain menyerang minion yang sama.
2. UI: tombol Naga/Telur/Toko/Skill/Rebirth, panel tidak tumpang tindih,
   teks tidak terpotong, Rebirth meminta konfirmasi.
3. Teleport: pad World Home, kembali, gerbang map terkunci menolak.
4. Transaksi/penyimpanan: beli 1 item toko, hatch 1 telur, keluar-masuk,
   Gold/Gems/naga tersimpan benar, pembelian tidak tercatat ganda.
5. Cari bug: spam ketuk tombol beli/hatch, coba masuk area map terkunci,
   catat semua yang aneh.

## Template laporan bug (salin & isi)
```text
Versi game: 0.0.15 (Roblox version: ___)
Penguji: Pemilik / Teman
Perangkat: (merk/tipe HP, RAM bila tahu)
Koneksi: Wi-Fi / data seluler
Langkah: 1) ... 2) ... 3) ...
Hasil diharapkan: ...
Hasil aktual: ...
Screenshot/rekaman: terlampir / tidak ada
Terjadi berapa kali: selalu / kadang / sekali
```
