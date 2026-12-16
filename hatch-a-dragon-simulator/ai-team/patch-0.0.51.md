# Patch 0.0.51 — God otomatis pemilik + reveal solid + hatch dari telur map (publish PRIVAT v75)

Link https://www.roblox.com/games/89499371320463, PRIVATE terbaca balik
(Universe 10786680813, root Place 89499371320463).
Rollback `backups/HatchADragonSimulator-0.0.50-v74.rbxl`.
File terpublish `backups/HatchADragonSimulator-0.0.51-v75.rbxl`.

Laporan pemilik 2026-12-16: belum mendapat naga God tier, popup
informasi naga hasil hatch masih transparan tidak terlihat, menu
Telur kanan dihilangkan saja karena ada telur naga di map — di telur
itu beri pilihan hatch sesuai instruksi lama.

## God otomatis pemilik

- Raic1998 otomatis menerima masing-masing satu God Normal, Limited,
  Exclusive (Map 6) saat join, setelah data dimuat, idempoten
  (tidak digandakan, persen lama tidak di-roll ulang).
- Tombol Debug "Ambil God N/L/E (uji)" tetap ada sebagai cadangan.
- God tetap terkunci player lain/topup/event (`Enabled=false`),
  Exclusive uji tidak memakan cap global 100.
- God tampil di menu Naga untuk pasang/lepas bertarung.

## Popup hatch solid

- Frame HatchReveal dan label nama/rarity/power dipaksa latar gelap
  penuh transparansi 0, teks putih stroke gelap, ZIndex 45/46,
  di builder dan runtime klien, ditegaskan ulang tiap reveal tampil.

## Hatch dari telur di map

- Tombol Telur di kolom kanan dihapus (tersisa Naga/Toko/Skill/Rebirth).
- Ketuk telur naga fisik di map (normal atau GOLD, termasuk World
  Home) membuka panel pilihan hatch telur itu: jumlah x1/x2/x3,
  Hatch normal, Hatch GOLD 8x (naga emas power x1,5-1,7),
  x5/x10/Max tampil terkunci update berikutnya.
- Server memvalidasi pemain dekat stand telur map tersebut
  (anti hatch jarak jauh); prompt telur tidak lagi hatch langsung.
- Mesin Gold World 4 tetap di panel + prompt fisik mesin.

## Verifikasi

- Audit `tests/patch_0.0.51.py`: **30/30 lulus**. StyLua bersih.
- Build XML valid, Lune convert binary 193.796 byte.
- Publish Roblox **version 75**, visibility **PRIVATE** terbaca balik.
- NOT TESTED di HP pemilik: God muncul otomatis di menu Naga saat
  join, keterbacaan popup hatch, panel pilihan dari klik telur,
  FPS/kuota.
- Rarity/drop Hatch, ekonomi, Robux tidak berubah.
