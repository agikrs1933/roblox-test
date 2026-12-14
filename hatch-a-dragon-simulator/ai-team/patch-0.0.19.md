# Patch 0.0.19 — perintah Gemini pemimpin penuh
Publish PRIVAT Roblox version 45. Link: https://www.roblox.com/games/89499371320463
Rollback: backups/HatchADragonSimulator-0.0.18-v44.rbxl

## Perubahan
- LOD naga >50 stud dari pemilik: snap ke posisi ikut tanpa
  squash/flap/trigonometri; cache sayap (tanpa FindFirstChild/frame).
- Animasi idle ~20Hz, serangan tiap frame (responsif, hemat idle).
- Streaming 80/96 -> 70/85.
- Hard cap multiplier damage skill x1,40 (SkillHardCaps semua skill).
- Hitbox lunge minion radius 7,5 stud: pemain menjauh tidak kena.
- Ekonomi (rarity/drop terlindungi tidak diubah): unlock antar map
  x5 -> x4 (30rb/120rb/480rb/1,92jt/7,68jt), kumulatif simulasi
  74,4 jam -> ~32,7 jam (cap ~36 jam perintah Gemini).
- Spawn elite -15% (respawn elite /0,85 lebih lama).
- Drop potion -25%: Epic 8->6%, Legendary 35->26,25%,
  Mythical 100->75%.
- UI: panel (termasuk Toko) tetap di kiri kolom tombol kanan,
  layar lebar panel maks 300px, tidak menutupi Rebirth.
- Indikator session lock di HUD (Data aman / sesi tidak disimpan).

## VERIFIED
Build XML valid, Lune konversi sukses, StyLua parse lolos (diff
format lama), streaming 70/85 dan v0.0.19 terverifikasi di file,
publish v45, universe PRIVATE terbaca balik. Review dua AI gratis:
Groq layak publish privat; OpenRouter reviewer menolak publik
(salah baca konteks privat, kritik dicatat). GitHub backup commit
dicatat di laporan patch.

## SIMULATED
Kumulatif unlock ~32,7 jam dari skala biaya terhadap simulasi
0.0.15; dampak LOD/streaming ke FPS/kuota.

## NOT TESTED
HP pemilik: FPS, memori, kuota, pop-in streaming 70/85, rasa
hitbox lunge, keterbacaan indikator lock. AI bukan penguji pemain;
penguji hanya pemilik + satu teman.
