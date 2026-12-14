# Patch 0.0.15 — Laporan Validasi & QA (untuk ChatGPT, Pemimpin Teknis)

Hatch A Dragon Simulator, terpublish PRIVAT place version 42.
Link: https://www.roblox.com/games/89499371320463
Starfall Garden suspended, tidak disentuh. Anggaran Rp0.
Pengujian perangkat nyata: **BELUM DILAKUKAN**. AI bukan penguji pemain;
penguji langsung hanya pemilik proyek + satu temannya.

## AI & tools terkoneksi
AI: Muse (pelaksana utama); FREE ROBLOX AI TEAM via OpenRouter model
gratis (Programmer/Designer/Economy/Reviewer); Groq gratis; Gemini AI
Studio gratis; Hugging Face gratis; Cloudflare Workers AI gratis;
OpenAI/ChatGPT API tersambung tapi saldo kosong, kepemimpinan ChatGPT
via relay manual pemilik. Perubahan kode kritis 0.0.15 diperiksa dua AI
berbeda (Groq + Gemini, 1 panggilan masing-masing; Groq: layak publish
privat; Gemini: review terpotong di tengah, tidak dijadikan dasar).
Tools: Blender, Audacity, ImageMagick, FFmpeg, StyLua, Git/GitHub
(repo roblox-test), Lune, Roblox Open Cloud API (publish privat +
upload aset), generator gambar. Gagal dipasang: Krita/GIMP/Inkscape
(konflik paket). Batasan: tidak bisa masuk Roblox sebagai pemain HP,
tidak ada FPS/memori perangkat nyata.

## 1. Hasil setiap pengujian
### VERIFIED (file/kode/API)
- Aset: 19 GLB vcolor, 372.177 vertex, 572 primitive, COLOR_0 572/572,
  UV 572/572 tapi 0 texture (warna murni vertex color), NORMAL 572/572,
  alphaMode OPAQUE kecuali 1 BLEND coral. Place: 234 MeshPart, 19 MeshId
  unik cocok mesh_asset_ids.json 19/19, Anchored 234/234, Color putih,
  SmoothPlastic, Transparency 0, TextureID kosong.
  Detail: patch-0.0.15-aset.md.
- Streaming (hitungan part dari rbxlx): MinRadius 96 titik manis
  (197–219 part dari tengah farming); 64 pop-in map sendiri; 128 memuat
  map tetangga. TargetRadius 160→112 diterapkan. Teleport kini MENUNGGU
  RequestStreamAroundAsync maks 4 dtk (sebelumnya task.spawn, pindah di
  frame sama), timeout/gagal tetap teleport + warn.
- UI/QA kode: bug kritis DataStore (load gagal menimpa save) diperbaiki
  (retry 3x, sesi gagal tidak disimpan, save terserialisasi); farming
  dari plaza/map terkunci ditutup; panel tidak menutupi tombol kanan,
  tombol ≥44px, scroll+wrap; debounce client+server per aksi; konfirmasi
  Rebirth jelas; AutoHatch tidak bayar ulang; overflow NumberValue+cap;
  sanitize data korup; validasi RemoteEvent. Detail: patch-0.0.15-ui-qa.md.
- Build: StyLua parse lolos (diff format lama), build XML valid,
  konversi Lune sukses, 234 MeshPart + label v0.0.15 + TargetRadius 112
  terverifikasi di file, publish version 42, universe PRIVATE terbaca balik.
### SIMULATED (asumsi eksplisit di patch-0.0.15-streaming-ekonomi.md)
- Ekonomi 15/30/60 mnt: Gold/mnt +elite 3.625 (Map1) → 6.027 (Map6);
  Gems/mnt +elite 6,45 → 27,53. Unlock berikut: 8,3 / 36,2 / 160,7 /
  770,9 / 3.488,2 menit; rantai ke Map6 ≈74,4 jam. Rebirth-1 ≈20,7→12,4 mnt.
- Ketidakseimbangan dilaporkan, TIDAK diubah: dinding unlock x5/map vs
  Gold/mnt datar; skill tree tak terjangkau di atas level awal; elite
  mendominasi (uplift Gold 44–55%); surplus Potion Luck; HP naga tak
  berpengaruh ke DPS (pingsan tetap full power).
### NOT TESTED
- Tampilan in-game HP (model terlihat/berwarna/orientasi), FPS, memori,
  waktu muat, kuota, rasa sentuh/scroll UI, DataStore asli, multiplayer
  nyata, pop-in teleport nyata. Menunggu laporan pemilik + teman penguji
  memakai PAKET-TEST-MANUAL-0.0.15.md (dua peran + template bug).

## 2. Bukti screenshot
Screenshot in-game: TIDAK ADA (tidak bisa masuk sebagai pemain).
Render Blender 6 map + contact sheet + mockup UI di render-0.0.15/
BUKAN bukti tampilan in-game.

## 3. Data FPS dan memori
Tidak terukur. Estimasi triangle ter-instance bila semua termuat
±4,0 juta (minion ±1,76 juta) — flag risiko HP, bukan bukti lag.

## 4. Daftar bug
Diperbaiki: lihat UI/QA di atas (1 kritis, 2 tinggi, ±8 sedang, ±5 rendah).
Belum diperbaiki (perlu keputusan ChatGPT): session lock DataStore belum
ada; panel Telur/Rebirth bisa dari mana saja; naga pingsan full power;
inventaris tanpa batas; crystal_ice hanya 2 instance; naga render masih
terkesan imut, taring/mata kecil.

## 5. File berubah
src/MainServer.server.lua, src/HudClient.client.lua (backup .bak014),
build_place.py (label v0.0.15, StreamingTargetRadius 112),
HatchADragonSimulator.rbxlx/.rbxl, ai-team/patch-0.0.15*.md,
render-0.0.15/*.png, PAKET-TEST-MANUAL-0.0.15.md,
CHECKLIST-TEST-HP-0.0.15.md, backups/HatchADragonSimulator-0.0.14-v41.rbxl.

## 6. Aset berubah
Tidak ada aset Roblox baru/diubah di 0.0.15 (19 Mesh 0.0.14 tetap).

## 7. Hasil simulasi ekonomi
Lihat SIMULATED di atas; tabel penuh di patch-0.0.15-streaming-ekonomi.md.
Ekonomi/rarity/drop TIDAK diubah, menunggu persetujuan Lead Developer.

## 8. Risiko belum selesai
Warna ganda baseColorFactor×COLOR_0 di import Roblox belum terverifikasi;
triangle ±4 jt; session lock; dinding unlock & skill tree; elite dominan;
semua NOT TESTED di atas.

## 9. Nomor versi Roblox
Place version 42, visibility PRIVATE, root place 89499371320463.

## 10. Instruksi rollback
Publish ulang backups/HatchADragonSimulator-0.0.14-v41.rbxl ke
Universe 10786680813 Place 89499371320463 via helper roblox.py
publish-place, lalu baca balik universe (PRIVATE). Kode: pulihkan
src/*.lua.bak014. Data pemain tidak perlu rollback (format kompatibel,
sanitize hanya menurunkan nilai korup).
