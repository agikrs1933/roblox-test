# Patch 0.0.40 — Perbaikan screenshot pemilik (publish PRIVAT v64)

Link: https://www.roblox.com/games/89499371320463 (Universe 10786680813, Place 89499371320463), visibility terbaca balik PRIVATE. Rollback: backups/HatchADragonSimulator-0.0.39-v63.rbxl.

## Akar masalah & perbaikan
1. Pohon/ornamen melayang: sumbu panjang Cylinder Roblox adalah X, bukan Y — batang pohon/tiang/disc yang ditulis tegak jadi horizontal dan kanopi melayang. Builder kini menukar Size X<->Y + rotasi Z 90 untuk semua silinder tanpa rotasi eksplisit (428 silinder diaudit). Mesh ornamen ditenggelamkan base_y=-0,3 agar menempel tanah semua map. Audit file: 0 ornamen pohon/tiang dengan dasar >0,05 stud.
2. Label tombol kanan tak terlihat: UIGradient di TextButton mewarnai teks sewarna tombol (gumpalan warna di screenshot). Gradien dihapus dari semua tombol kanan; label putih FredokaOne 18 stroke gelap penuh.
3. Panel blank hitam: latar panel diterangkan (74,84,140), tombol telur/gold/terkunci diterangkan, semua teks panel dipaksa putih stroke gelap minimal 16px.

## Tim per nama
- Antigravity: pemimpin (CLI headless tidak menghasilkan output pada percobaan ini, dicatat jujur).
- Reviewer tim: mengonfirmasi akar Cylinder sumbu X + UIGradient mewarnai teks, saran sink 0,3-0,6 dan pemisahan label.
- Muse: eksekusi, audit, build, publish, verifikasi.

## VERIFIED / SIMULATED / NOT TESTED
- VERIFIED: build XML valid 5.869 item, audit silinder/ornamen melayang 0, UIGradient TextButton 0, Lune convert binary 185.288 byte, publish v64 + PRIVATE terbaca balik.
- SIMULATED: keterbacaan label/panel di HP dari kontras warna.
- NOT TESTED: HP pemilik — pohon menempel tanah, label Naga/Telur/Toko/Skill/Rebirth terbaca, panel menu terbaca, FPS/kuota.
