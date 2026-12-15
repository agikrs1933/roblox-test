# Patch 0.0.27 — terpublish PRIVAT Roblox version 53
Link: https://www.roblox.com/games/89499371320463 (keluar-masuk lagi)
Perintah Antigravity (pemimpin, relay pemilik): stabilisasi & kesiapan
uji coba pemilik. Tanpa fitur besar baru.
- Alur inti diaudit: hatch (validasi map integer 1-6, map terkunci,
  Gold cukup), equip otomatis naga terkuat (limit 6+slot), farming
  hanya minion ditarget melawan, save/load session lock + guard
  load gagal + autosave + BindToClose.
- Menu debug khusus pemilik Raic1998 (userId dicek server, whitelist,
  debounce 1 dtk, percobaan pemain lain ditolak+tercatat):
  +50.000 Gold, Hatch Instan (gratis, tanpa sinematik), Reset Data
  Saya (konfirmasi 2 ketuk; ditolak saat sesi tidak disimpan).
  Tombol Debug kiri bawah hanya tampil untuk pemilik.
- 60 detik pertama: petunjuk langkah kecil bawah tengah (farming ->
  300 Gold -> hatch telur pink), hilang setelah hatch pertama.
- Log error otomatis: server ring buffer 50 entri + MessageOut error;
  klien mengirim error (rate-limit 5 dtk, truncate 300) ke server.
- Performa: cap partikel burst global 20/detik; aura maks 8/dtk dan
  throttling animasi jarak jauh tetap; streaming 70/85 tetap.
- Validasi RemoteEvent diperketat: whitelist shop/skill/debug,
  hatch integer+rentang, tipe dicek semua handler.
- Checklist uji: CHECKLIST-TEST-0.0.27.md.
Tim: Antigravity pemimpin (perintah via relay pemilik), Groq review
kode/keamanan GO privat, Cloudflare review performa layak privat,
Gemini gagal diperoleh (HTTP 503 sibuk, 1x panggilan), OpenRouter
review desain/ekonomi, Muse eksekusi.
VERIFIED: audit statis alur inti 25/25 (tests/core_flow_audit_0.0.27.py),
tes mock session lock Lune 27/27, parse Luau 3 file OK, build XML
v0.0.27 + Lune binary, publish v53, PRIVATE terbaca balik, rollback
backups/HatchADragonSimulator-0.0.26-v52.rbxl.
SIMULATED: dampak cap partikel/log ke FPS & kuota.
NOT TESTED: HP pemilik — menu debug, petunjuk 60 detik, alur inti,
save/load DataStore asli, FPS/kuota. AI bukan penguji pemain.
Aturan terlindungi utuh: rarity/drop, God terkunci topup/event,
batas skill, Rp0, privat, Starfall suspended.
