# Patch 0.0.50 — God uji pemilik + equip manual + tunggangan Exclusive (publish PRIVAT v74)

Link https://www.roblox.com/games/89499371320463, PRIVATE terbaca balik
(Universe 10786680813, root Place 89499371320463).
Rollback `backups/HatchADragonSimulator-0.0.49-v73.rbxl`.
File terpublish `backups/HatchADragonSimulator-0.0.50-v74.rbxl`.

Permintaan pemilik: masing-masing satu naga God tier untuk dicoba,
menu Naga bisa mengatur equip sesuka hati, tombol Tunggangi God
Exclusive tanpa pelana (avatar duduk langsung di punggung), dan
tombol Turun saat menunggangi.

## God uji pemilik

- Menu Debug pemilik (Raic1998, server-validated) tombol
  **Ambil God N/L/E (uji)** memberi masing-masing satu God Normal,
  Limited, Exclusive Map 6, persen di-roll sekali dalam rentang
  resmi dan tersimpan.
- Idempoten: varian yang sudah dimiliki tidak digandakan dan
  persennya tidak di-roll ulang.
- `GodTier.Enabled` tetap `false`: jalur topup/event dan player
  lain tetap terkunci. Exclusive uji pemilik tidak memakan cap
  global 100 pemilik.
- Menu debug tetap wajib dimatikan sebelum rilis publik.

## Menu Naga equip manual

- Semua naga yang dimiliki tampil sebagai tombol scroll, bukan
  hanya 12 terkuat. Ketuk untuk pasang/lepas slot bertarung,
  termasuk God Normal/Limited/Exclusive yang dimiliki.
- Batas slot 6 dasar (+3 beli Gems), minimal satu terpasang.
- Pilihan tersimpan per ID naga persisten; data lama dimigrasi ID
  sekali. Tombol Terkuat Otomatis mengembalikan mode lama.
- Server memvalidasi kepemilikan ID, batas slot, dan minimal satu.
  Power, follower, dan serangan mengikuti pilihan manual.

## Tunggangan God Exclusive

- Tombol **Tunggangi** muncul bila God Exclusive terpasang;
  berubah **Turun** saat menunggangi.
- Avatar duduk langsung di punggung, tanpa pelana visual. Seat
  tak terlihat hanya mekanisme duduk Roblox.
- Analog/gerakan karakter mengendalikan terbang (kecepatan 27,
  hover mengikuti tanah, banking/pitch/bob, kepakan tetap jalan),
  dibatasi wilayah map/home tempat mulai agar tidak menembus map
  terkunci.
- Turun otomatis sebelum teleport, rebuild follower, karakter
  respawn, naga pingsan, atau pemain keluar.

## Verifikasi

- Audit `tests/god_equip_ride_0.0.50.py`: **28/28 lulus**.
- StyLua bersih; build XML valid; Lune convert binary 192.018 byte.
- Publish Roblox **version 74**, visibility **PRIVATE** terbaca balik.
- NOT TESTED di HP pemilik: ambil God dari Debug, pasang/lepas di
  menu Naga, posisi duduk di punggung, rasa kendali analog,
  tombol Turun, FPS/kuota.
- Rarity/drop Hatch, ekonomi, dan Robux tidak berubah.
