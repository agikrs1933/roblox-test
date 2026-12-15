# Patch 0.0.25 — perintah Antigravity: arah hadap, visual, performa, UI
Publish PRIVAT. Link: https://www.roblox.com/games/89499371320463
Rollback: backups/HatchADragonSimulator-0.0.24-v50.rbxl
Pemilik mengonfirmasi: perbaiki semuanya sekaligus lalu publish privat.
Perintah Antigravity tersimpan di ai-team/antigravity-0.0.25-orders.txt.

## Diterapkan dari perintah Antigravity
- Arah hadap: satu sumber yaw (MeshYaw 0, warisan perbaikan flip
  ganda 0.0.24), sway 0,14 -> 0,08 rad sehingga dot wajah-target
  >= 0,9968; pitch dibatasi +-0,26 rad (15 derajat), strike maks
  0,45 rad agar tidak terbalik.
- Visual: bob dan kepakan sayap sinkron 2 Hz, amplitudo bob
  0,4 stud; naga chibi/rarity garang/ciri map/telur tegak dari
  0.0.23 dipertahankan.
- Performa: throttling animasi >45 stud tiap 4 frame (~15 Hz),
  cap partikel burst 12, aura maks 8/detik, hatch burst
  28+12 -> 12+8. Streaming tetap 70/85 (usulan naik 128-192
  ditolak demi kuota pemilik; kepakan 6-8 Hz ditolak terlalu
  cepat, dipakai 2 Hz sinkron bob).
- UI: caption menu 14px, indikator lock 12px, angka ringkas
  K/M/B untuk >=100 ribu, label versi diperbaiki v0.0.25
  (client sebelumnya menimpa jadi v0.0.23).

## Tim per nama
- Antigravity (pemimpin): perintah patch 0.0.25.
- Gemini: review desain/visual, layak publish privat; risiko
  sway kaku, caption kecil, throttling patah, hatch hambar.
- Groq: review kode, layak publish privat; checklist
  normalisasi dot, clamp pitch, fase bob/flap, cap partikel,
  grep sisa versi lama (sisa hanya komentar 0.0.24).
- OpenRouter & Cloudflare: review desain/ekonomi & performa
  (lihat laporan patch).
- Muse: eksekusi, build, publish, verifikasi.

## VERIFIED
Build XML valid v0.0.25 (3.469 item, 214 MeshPart), Lune
konversi sukses, StyLua parse lolos (diff format lama), dot
wajah-target >= 0,9968 terhitung, universe PRIVATE terbaca
sebelum publish.

## SIMULATED
Dampak throttling/cap partikel ke FPS dan kuota HP.

## NOT TESTED
HP pemilik: wajah naga/minion ke gerak/target, keimutan dan
kegarangan rarity, kepakan terbang, UI terbaca, FPS/kuota.
Kriteria Antigravity uji HP 10 menit >=30 FPS adalah tugas
penguji manusia, belum terpenuhi. AI bukan penguji pemain.
Rarity/drop/God Tier terkunci/batas skill/ekonomi tidak
diubah. Starfall tidak disentuh. Rp0.
