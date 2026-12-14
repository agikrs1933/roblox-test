# Patch 0.0.16 — Laporan untuk Lead Developer (ChatGPT)

Hatch A Dragon Simulator. Baseline Roblox v42 (0.0.15).
**BELUM DIPUBLISH** — menunggu review akhir Lead Developer. Label kode
sudah v0.0.16, build lokal sukses, game live tetap v42/0.0.15.
Starfall suspended. Anggaran Rp0. Ekonomi TIDAK diterapkan.
Pengujian perangkat nyata: **BELUM DILAKUKAN**.

## 1. File yang berubah
- `src/MainServer.server.lua` — session lock DataStore (3026→3322 baris)
- `src/HudClient.client.lua`, `build_place.py` — label v0.0.16 saja
- `tests/session_lock_test.luau` — 27 tes mock lock
- `tests/economy_sim.py` — simulasi ekonomi/combat deterministik
- `ai-team/patch-0.0.16.md` (ini), `patch-0.0.16-ekonomi-combat.md`,
  `patch-0.0.16-aset.md`
- `blender-props/optimized/` — 36 GLB lokal (putih + decimated), BELUM upload
- `backups/HatchADragonSimulator-0.0.15-v42.rbxl` — rollback point
- Build lokal `HatchADragonSimulator.rbxlx/.rbxl` (234 MeshPart, v0.0.16)

## 2. Ringkasan perubahan dan alasan
### B. Integritas DataStore (VERIFIED kode+tes mock, NOT TESTED asli)
Session lock di record yang sama `_SessionLock{sessionId GUID, jobId,
expiresAt now+120}`: acquire+load atomik satu UpdateAsync (transform nil
bila lock aktif sesi lain/data korup); terkunci retry 5×/3 dtk lalu mode
tidak-disimpan + notify; refresh 60 dtk hanya bila sessionId cocok; save
UpdateAsync cek lock di transform (lock lain/hilang = batal, tidak
menimpa), serial + retry backoff; release hanya bila cocok dan menunggu
save berjalan maks 12 dtk; PlayerRemoving save→release; BindToClose
paralel antar pemain, sekuensial save→release per pemain, deadline 25 dtk;
crash = lock kedaluwarsa ≤120 dtk. Perbaikan 0.0.15 dipertahankan.
Review dua AI gratis (Groq+Gemini): keduanya menandai risiko
BindToClose/refresh; sebagian kritik keliru membaca desain (acquire+load
memang satu UpdateAsync; BindToClose sekuensial per pemain) — dicatat,
keputusan di Lead Developer. Saran TTL lebih panjang/version flag belum
diterapkan.
### C. Ekonomi (SIMULATED, proposal saja)
Detail: patch-0.0.16-ekonomi-combat.md. Rekomendasi paket: unlock ×3,
biaya Rebirth ×1,35, elite 70/25/5 + respawn 45 dtk, potion 1/5/20%,
pingsan 0% DPS. TIDAK diterapkan.
### D. Combat (VERIFIED formula, SIMULATED tes)
Penyebab pingsan full power: totalPower dari data koleksi, tidak membaca
Fainted; HP/Ketahanan tak berpengaruh kill rate. Scaling naga ×1,5 vs
minion ×1,8 per map. Tes 24 kombinasi rarity×map di laporan detail.
### E. Aset (VERIFIED file, SIMULATED dampak, NOT TESTED HP)
4.004.272 tri ter-instance; minion 43,9%. baseColorFactor = warna
dominan COLOR_0 di 100% primitive (risiko perkalian ganda; perilaku
importer Roblox NOT TESTED). GLB putih + decimated lokal siap:
simulasi total →1.312.619 tri (−67,2%), render banding nyaris identik.
Upload menunggu persetujuan.
### F. Regresi (VERIFIED kode/build)
Fitur v42 tidak dihapus; diff hanya lock+label; build XML valid, Lune
sukses, 234 MeshPart, StyLua parse lolos. Gameplay nyata NOT TESTED.

## 3. Git commit hash
Diisi setelah push backup (lihat laporan akhir ke pemilik).

## 4. Tes otomatis dan simulasi
- `lune run tests/session_lock_test.luau`: 27 passed, 0 failed
  (konflik dua sesi, load/save gagal+retry, lock kedaluwarsa, refresh
  sesi lain ditolak, serialisasi). Mock, bukan DataStore asli.
- `tests/economy_sim.py`: exit 0, deterministik, mereproduksi laporan.
- Build: python3 build_place.py OK, Lune convert OK, 234 MeshId.

## 5. Tabel ekonomi sebelum/sesudah (SIMULATED, proposal)
| Metrik | Sekarang | Paket usulan |
|---|---:|---:|
| Gold/mnt Map6 | 6.027 | 4.700 |
| Gems/mnt Map6 | 27,53 | 15,81 |
| Potion/jam | 49–65 | 3,0–3,7 |
| Kumulatif ke Map6 | 74,4 jam | 15,5 jam |
| Skill tree penuh | ±120 jt jam | 226,8 jam |
Simulasi 15/30/60 mnt tiap map + opsi per masalah: laporan detail.

## 6. Bug tersisa dan severity
- KRITIS: tidak ada yang diketahui di kode; DataStore asli NOT TESTED.
- TINGGI: tampilan/warna model di HP belum terverifikasi (v42 pun belum).
- SEDANG: lock tertinggal ≤120 dtk bila server mati saat load; save
  macet >12 dtk saat keluar bisa batal (save lama aman); transisi versi
  campuran melemahkan lock; panel Telur/Rebirth dari mana saja;
  inventaris tanpa batas; triangle 4,0 jt sebelum optimasi disetujui.
- RENDAH: UV mati ±3 MB; crystal_ice 2 instance; naga render imut.

## 7. Rollback
Game live masih v42, tidak ada yang perlu di-rollback. Bila 0.0.16 nanti
dipublish dan bermasalah: publish ulang
`backups/HatchADragonSimulator-0.0.15-v42.rbxl` ke Universe 10786680813 /
Place 89499371320463, baca balik PRIVATE. Catatan: server lama SetAsync
tanpa _SessionLock menghapus lock selama transisi.

## 8. Tes yang membutuhkan pemilik / satu teman
Pemilik: model terlihat+berwarna di HP, FPS/rasa berat, kuota, UI kanan,
ekonomi terasa. Teman: multiplayer, teleport/streaming, transaksi,
keluar-masuk data tersimpan. Format: PAKET-TEST-MANUAL-0.0.15.md.

## 9. Aturan terlindungi
Rarity naga/minion, drop rate, God Tier topup/event, batas skill:
TIDAK BERUBAH. Tidak ada drop 100%. Tidak publish publik. Rp0.
OpenAI API tidak dipakai (saldo kosong).
