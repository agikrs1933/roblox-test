# Patch 0.0.20 — koreksi screenshot pemilik v0.0.19
Publish PRIVAT Roblox version 46. Link: https://www.roblox.com/games/89499371320463
Rollback: backups/HatchADragonSimulator-0.0.19-v45.rbxl

## Perbaikan
- Bar mata uang menempel paling atas: ScreenGui IgnoreGuiInset,
  TopBar y=2; notifikasi turun ke y=52 tidak menutupi bar;
  panel misi y=48 di bawah tombol Roblox.
- Menu kanan berlabel teks jelas: caption TextLabel terpisah di
  bawah tiap tombol Naga/Telur/Toko/Skill/Rebirth (ikon emoji
  tampil sebagai gumpalan, teks dalam tombol terpotong).
- Arah hadap naga: wajah mesh +Z lokal (bukti screenshot),
  template diberi MeshYaw=pi, Heartbeat + LOD snap memutar
  180 derajat — wajah ke arah gerak dan ke minion target.
  Minion visual juga +pi di syncBreakableModel.
- Wajah garang: overlay alis miring besar, mata menyipit merah,
  taring putih; animasi bob/roll/pitch/sway/squash diperkuat,
  idle ~30Hz, offset ikut lebih lebar tidak menumpuk.
- Telur lebih kecil sesuai desain awal: stand mesh 9.5 -> 6.8
  stud, podium 10 -> 7.5, telur hatch 2.6x3.4 -> 1.7x2.3.

## VERIFIED
Build XML valid (v0.0.20 + IgnoreGuiInset di file), Lune
konversi sukses, StyLua parse lolos (diff format lama),
publish v46, universe PRIVATE terbaca balik. Review dua AI
gratis: Groq layak publish privat; Cloudflare mengingatkan
risiko bug belum terdeteksi (OpenRouter reviewer timeout).

## SIMULATED
Dampak animasi diperkuat ke rasa hidup naga.

## NOT TESTED
HP pemilik: bar atas, label menu, arah hadap naga/minion,
kegarangan wajah, kehalusan animasi, ukuran telur, FPS/kuota.
AI bukan penguji pemain; penguji hanya pemilik + satu teman.
