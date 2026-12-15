# Patch 0.0.28 — terpublish PRIVAT Roblox version 55
Link: https://www.roblox.com/games/89499371320463 (keluar-masuk lagi)
Perintah Antigravity (pemimpin, relay pemilik): stabilisasi, nol error
kritis dari audit. Hasil uji coba 0.0.27 pemilik belum ada, jadi
audit mandiri kode/UI.
- P0: ketuk minion dari luar pagar kini memberi petunjuk
  ter-throttle (bukan diam total); log percobaan debug pemain lain
  di-rate-limit 10 dtk anti spam remote; wingCache dibersihkan saat
  pemain keluar (leak); savingPlayers dibersihkan.
- Petunjuk 60 detik: teks mengajarkan ketuk minion kecil (Common),
  naga menyerang sendiri, hindari Elite dulu; kotak lebih tinggi,
  teks 15px, lebar responsif layar sempit.
- Formasi 9 naga slot tambahan tidak bertumpuk, sudut serangan
  mengikuti jumlah terpasang; snapshot save deep-copy; mode tanpa
  DataStore tampil "tidak disimpan" bukan loading selamanya.
- Menu debug tetap terisolasi UserId pemilik di server, whitelist,
  debounce; aman bila publik nanti (wajib dimatikan sebelum publik).
- Temuan audit dicatat belum diubah (perlu keputusan/simulasi):
  loop 300 Gold pertama >60 dtk secara matematis, tumpang tindih
  HUD layar pendek, misi pasca-hatch lompat ke 30.000, teks <14px
  di sebagian panel, aturan lokasi menu Telur/Rebirth.
Tim: Antigravity pemimpin (relay pemilik), audit UI + review kode
subagent, Groq/Gemini/Cloudflare review layak publish privat,
Muse eksekusi.
VERIFIED: audit statis 25/25, tes mock session lock 27/27, build
XML v0.0.28 + Lune binary, publish v55, PRIVATE terbaca balik,
rollback backups/HatchADragonSimulator-0.0.27-v53.rbxl.
SIMULATED: waktu loop pertama, tumpang tindih HUD, dampak leak fix.
NOT TESTED: HP pemilik — petunjuk, umpan balik pagar, menu debug,
save/load DataStore asli, FPS/kuota. AI bukan penguji pemain.
Aturan terlindungi utuh: rarity/drop, God terkunci, batas skill,
Rp0, privat, Starfall suspended.
