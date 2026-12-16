# Patch 0.0.54 — gerakan naga pelan + fix auto-dismount (publish PRIVAT v79)

Link https://www.roblox.com/games/89499371320463, PRIVATE terbaca
balik (Universe 10786680813, root Place 89499371320463).
Rollback `backups/HatchADragonSimulator-0.0.53-v78.rbxl`.
File terpublish `backups/HatchADragonSimulator-0.0.54-v79.rbxl`.
Gameplay/ekonomi/DataStore/rarity/drop/God terkunci tidak berubah.

## Laporan pemilik
Gerakan naga terlalu cepat; saat ditunggangi karakter langsung turun.

## Gerakan diperlambat (server + klien sinkron)
- Kepakan hover 2,00Hz -> 0,85Hz, ikut jalan 1,05Hz,
  serang 3,00Hz -> 1,35Hz; amplitudo 1,45 -> 1,05/1,15 rad.
- Bob total server+klien ~0,75 -> ~0,40 stud sefase kepakan.
- Roll/pitch/squash 11 rad/s -> 5,34 rad/s, amplitudo separuh.
- Ekor 7,5 -> 3,8 rad/s; siklus gigit/sembur 1,15 -> 0,72Hz.
- Follow lerp rate 16/20 -> 7/10 (tidak menyentak).
- Terbang tunggangan 27 -> 18 stud/dtk, akselerasi/belok lembut.

## Akar bug auto-dismount + perbaikan
Seat tak terlihat sebelumnya anak model naga. AnimClient
PivotTo model tiap frame (bob/roll lokal) ikut menggeser Seat
menjauhi avatar di klien; SeatWeld putus, SeatPart hilang, dan
server (cek SeatPart setelah 0,6 dtk) menganggap pemain turun.
Perbaikan:
- Seat kini di Workspace, hanya digerakkan server mengikuti
  punggung naga; PivotTo visual klien tidak menyentuhnya.
- SeatPart hilang sesaat bukan perintah turun: server
  mendudukkan ulang (throttle 0,35 dtk), tunggangan bertahan
  sampai tombol Turun ditekan.
- Lompat dikunci selama menunggangi (JumpPower/JumpHeight 0,
  AutoRotate mati) dan dipulihkan saat turun; tombol lompat HP
  tidak lagi melepas Seat.
- Remote hanya menerima aksi "Toggle" eksplisit untuk naik/turun
  (debounce 0,9 dtk); paket Move terpisah.
- Turun sah tetap: tombol Turun, teleport antar map, respawn,
  mati/pingsan, ganti equip/rebuild follower, keluar game.

## Verifikasi
- VERIFIED: audit `tests/patch_0.0.54.py` 15/15, StyLua bersih,
  parse Luau 3 file valid, build XML valid 5.738 item, Lune
  binary 213.190 byte, publish v79 + PRIVATE terbaca balik.
- SIMULATED: hover 2,00->0,85Hz, serang 3,00->1,35Hz; sisa
  jarak follow setelah 0,25 dtk 1,8% -> 17,4% (lebih lembut).
- NOT TESTED HP pemilik: rasa kecepatan gerakan baru, duduk
  bertahan sampai tombol Turun, FPS/kuota.
