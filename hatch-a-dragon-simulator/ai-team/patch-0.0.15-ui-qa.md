# Patch 0.0.15 — Tugas C: Audit UI + QA Penyimpanan/Multiplayer

Ruang lingkup: hanya `src/HudClient.client.lua`, `src/MainServer.server.lua`,
`src/GameConfig.lua`. Backup sebelum edit: `*.lua.bak014` di `src/`.
Tidak publish, `build_place.py` tidak diubah, rarity/drop/ekonomi/desain
tidak diubah, God Tier tetap terkunci (`Enabled=false`, tanpa remote).
Bukti visual: `render-0.0.15/ui-audit.png` (mockup Pillow dari layout kode,
sudah dilihat; notify konfirmasi memang tampil transient di atas panel).

## Bug ditemukan & diperbaiki

### Kritis / Tinggi
1. **[Kritis] Load DataStore gagal = progres terhapus.** `loadData` lama:
   `GetAsync` gagal → data awal → autosave/PlayerRemoving menimpa save asli.
   Perbaikan `MainServer:1390`: retry 3x; bila tetap gagal/data korup
   (bukan tabel) tandai `loadFailed`, sesi tidak disimpan sama sekali,
   pemain diberi tahu. Juga race keluar-saat-load: data tidak dipasang
   setelah pemain pergi.
2. **[Tinggi] Farming aman dari plaza & map terkunci.** Klik/sentuh minion
   tidak memeriksa posisi/unlock: pemain bisa membunuh minion dari luar
   pagar (minion AI hanya menyerang pemain di dalam farm) atau terbang ke
   map terkunci lalu farming. Perbaikan `MainServer:2217`
   `playerCanAttack`: wajib di AREA FARMING map minion itu + map terbuka,
   dicek saat klik dan tiap pukulan loop serangan.
3. **[Tinggi] Save bersamaan bisa rollback.** `saveData` lama `SetAsync`
   tanpa serialisasi: snapshot lama yang selesai belakangan menimpa yang
   baru (duplikasi setelah belanja). Perbaikan `MainServer:1422`:
   serialisasi per pemain + flag dirty + retry 3x; `requestSave` terkoalesi
   5 detik setelah hatch (hatch sebelumnya tidak disimpan sampai autosave
   120 dtk); autosave bertahap; BindToClose paralel (retry satu pemain
   tidak menunda yang lain).
4. **[Tinggi] Panel menutupi kolom tombol kanan.** Panel x=kanan−262 lebar
   254 menimpa tombol Naga/Telur/Toko/Skill/Rebirth sehingga panel tidak
   bisa ditutup/diganti dari tombolnya. Perbaikan `HudClient:667`
   `fitToScreen`: panel di kiri kolom tombol, tombol tutup ✕ 44×44 tiap
   panel, panel saling menutup tetap.

### Sedang
5. **[Sedang] Target sentuh <44px & teks terpotong.** Baris Toko 38px,
   Telur/Skill 42px; teks skill 3 baris terpotong; label total skill
   menimpa baris terakhir; label point terpotong; notify 1 baris tanpa
   wrap (pesan panjang mengecil/tak terbaca). Perbaikan: baris 44px
   (Skill 52px), semua panel `ScrollingFrame` (`HudClient:175`), wrap di
   semua tombol/label, label total 42px, point dipersingkat, notify wrap
   2 baris lebar responsif, misi wrap.
6. **[Sedang] Layar pendek/sempit rusak.** 5 tombol 62px (342px) terpotong
   /menimpa TopBar di viewport tinggi ≤390; TopBar 346px + misi 196px
   saling menimpa di lebar <550; reveal 380px meluber. Perbaikan
   `fitToScreen`: tombol menyusut 62→44px min, panel lebar/tinggi
   menyesuaikan (scroll), TopBar/misi/reveal `UIScale`. Terverifikasi
   hitungan: 800×360 → tombol 51px kolom 287px; 320px tinggi → 44px.
7. **[Sedang] Transaksi ganda dari client.** Tombol Toko/Skill/Telur
   mengirim remote tiap ketuk tanpa debounce client. Perbaikan
   `HudClient:49` `guardClick` 0,5–0,6 dtk per tombol (server tetap
   validasi + debounce).
8. **[Sedang] Debounce server global membuang aksi sah.** Satu timestamp
   bersama: Skill sesaat setelah Hatch diam-diam dibuang. Perbaikan
   `MainServer:1863`: debounce per aksi (hatch/rebirth/skill/shop/gate).
9. **[Sedang] Konfirmasi Rebirth tidak jelas + pad fisik 1 ketuk.**
   Tombol hanya "Yakin?"; pad Rebirth langsung mengosongkan Gold sekali
   ketuk; timer arm lama bisa membatalkan arm baru. Perbaikan: tombol dan
   pad menampilkan biaya, "SEMUA Gold jadi 0", +point, naga aman; pad dua
   ketuk ≤5 dtk (`MainServer:2895`); token anti-timer-basi di client.
10. **[Sedang] Hatch Otomatis membayar ulang.** Matikan → nyalakan lagi
    membayar 200 Gems lagi (tidak ada flag kepemilikan). Perbaikan
    `MainServer:2519`: `AutoHatchOwned` persisten, toggle gratis,
    migrasi data lama (aktif = sudah punya), label UI menampilkan status.
    Catatan: pemain yang sudah pernah membayar lalu mematikan sebelum
    patch ini tidak bisa dibedakan dari belum membeli.
11. **[Sedang] Overflow mata uang.** leaderstats `IntValue` 32-bit wrap
    negatif di Gold >2,1 miliar (biaya Rebirth x3 melewatinya), HUD ikut
    rusak; `formatNumber` rusak di notasi ilmiah. Perbaikan:
    `NumberValue` (`MainServer:2918`), cap mata uang 1e15, format `%.0f`,
    biaya Rebirth di-cap 1e15 (bukan inf) di `GameConfig`.
12. **[Sedang] Data korup bisa menggantung/menggelembungkan server.**
    `TotalRebirthPointsEarned` loop sebanyak Rebirths korup; multiplier
    naga dipercaya dari data (power raksasa); LuckUntil jauh = luck
    permanen; unlock tidak berantai; point > total perolehan. Perbaikan
    sanitize `MainServer:1300-an`: rumus tertutup point (hasil identik,
    teruji), multiplier diturunkan dari rarity+map, MapId clamp 1–6,
    nama maks 64 char tanpa pemisah, naga maks 10.000, LuckUntil maks
    +30 hari, unlock wajib berantai, point ≤ total perolehan, semua
    angka di-cap dan NaN/inf ditangani.
13. **[Sedang] Prompt bisa terpicu dari jauh.** `ProximityPrompt.Triggered`
    tidak memvalidasi jarak di server (teleport/hatch/rebirth jarak jauh
    bila di-spoof). Perbaikan `MainServer:2760`: jarak karakter ke part
    ≤ MaxActivationDistance+6. Gerbang juga kini debounce dan menolak
    sebelum memotong Gold bila spawn tujuan hilang.
14. **[Sedang] Remote input palsu.** Hatch menerima string/0/999/NaN
    (fallback `GetMap` ke Map 1 menyamarkan), skill/shop tanpa batas
    panjang, attribute LuckMultiplier tanpa batas. Perbaikan: tipe+range
    integer 1–6 untuk mapId, string ≤32 untuk skill/shop, luck clamp
    1–10 dan NaN aman (juga di `GameConfig.RollRarity`). Nilai harga,
    rarity, reward tetap 100% dari server; God Tier tidak terekspos.

### Rendah
15. Koleksi 12 naga: sorting power sama tidak stabil (daftar/equip bisa
    beda), tidak ada penanda terpasang/total. Perbaikan sorting
    deterministik + tie-break (`MainServer:187`), atribut
    `DragonList` kini `Nama|Rarity|Power|Terpasang`, UI menampilkan
    ★ terpasang, "12 terkuat dari N", sisa koleksi, scroll. Satu sort
    per `syncStats` (sebelumnya 3 sort tiap kill).
16. Panel Telur tidak menunjukkan kunci/kurang Gold → kini 🔒 + abu-abu
    bila terkunci, redup bila Gold kurang (atribut baru `UnlockedMaps`,
    `HudClient:541`). Server tetap validasi unlock + Gold.
17. Toko menyimpan DataStore pada aksi gagal/tidak dikenal → kini hanya
    bila berubah. Kebocoran `dragonHpBars`/`attackState` dibersihkan.
    Transparansi cincin rarity respawn tidak lagi ditimpa nilai lama.
    Label versi runtime `v0.0.15` (builder tidak diubah). Angka misi dari
    `GameConfig`, bukan hardcode.

## Sudah benar (diaudit, tidak diubah)
- Minion mati dua kali / reward ganda: `Alive=false` diset sinkron sebelum
  reward, Luau satu thread → kill kedua tidak memberi reward lagi.
- Hatch/skill/shop/rebirth: potong saldo + beri item sinkron setelah
  validasi saldo di server; spam dibatasi debounce per aksi.
- Teleport World Home → map: validasi unlock; telur World Home/panel:
  validasi unlock + Gold; toko wajib di plaza (di luar farm).
- Autosave 120 dtk + BindToClose + PlayerRemoving sudah ada (diperkuat
  di atas). Gems chance akhir ≤60% tetap. Skill point/level divalidasi
  server, naik satu-satu, bonus berbatas tetap.

## Tidak diperbaiki — perlu keputusan / di luar ruang lingkup
- **Session lock DataStore belum ada**: akun yang sama di dua server
  bersamaan = penulis terakhir menang (risiko duplikasi/rollback).
  Implementasi lock penuh berisiko mengunci pemain keluar; disarankan
  pola ProfileStore-style di patch khusus. Mitigasi sekarang: load-fail
  tidak menimpa, save terserialisasi.
- **Panel Telur/Rebirth/Skill bisa dipakai dari mana saja** (hatch map
  terbuka tanpa ke stand). Ini fitur 0.0.14; bila desain final mewajibkan
  menu fisik saja, perlu keputusan pengguna sebelum dibatasi jarak.
- Naga pingsan tetap dihitung power/damage penuh; minion selalu menyerang
  naga terkuat; hanya pembunuh yang dapat reward multiplayer; inventaris
  naga tanpa batas (payload DataStore bisa mendekati batas 4MB pada
  koleksi puluhan ribu — cap sanitize 10.000 hanya untuk data masuk).
- Anti-cheat gerak (terbang/teleport karakter) tidak ada; dampaknya kini
  dibatasi validasi farm+unlock, jarak prompt, dan harga server.

## Tidak bisa diuji tanpa pemain nyata / build
- Perilaku DataStore asli (throttle, retry, BindToClose saat shutdown),
  session lock, dan migrasi data pemain lama.
- Rasa sentuh/scroll panel, keterbacaan font Fredoka/Gotham, emoji di HP
  pengguna, layout viewport persis perangkatnya, pop-in streaming.
- Multiplayer nyata: rebutan minion, reward pembunuh, prompt bersamaan,
  autosave banyak pemain, performa koleksi besar.
- Verifikasi yang dilakukan di sini: parse Luau lolos StyLua (hanya diff
  format lama), rumus point diuji terhadap loop lama, hitungan layout
  beberapa viewport, mockup PNG dilihat. Script belum dijalankan di
  Roblox dan belum di-publish.
