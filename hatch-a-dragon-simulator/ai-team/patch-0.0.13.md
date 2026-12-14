# Patch 0.0.13 — model terlihat + optimasi + UI orisinal

Publish privat place version 40 (39 sebelum penyesuaian UI), PRIVATE
terbaca balik. Gameplay/rarity/drop/ekonomi tidak diubah, God Tier
terkunci, tanpa Robux.

## Akar masalah model tidak terlihat
Prop/naga/minion dimuat async server via InsertService:LoadAsset saat
server menyala. Di HP + koneksi pengguna model gagal/lambat muncul,
yang terlihat hanya part tiang/pagar. Aset sendiri sehat (Model,
Approved, Active, milik pengguna) — jalur muatnya yang rapuh dan berat:
90+ clone model multi-MeshPart direplikasi setelah join.

## Perbaikan: MeshPart tertanam di file place
- 19 GLB diunggah ulang sebagai assetType Mesh (MeshPart langsung
  ditolak API key; Mesh diterima + Approved), ID di mesh_asset_ids.json.
- Builder menanam MeshPart ber-MeshId langsung: 108 prop di
  Workspace/BlenderProps (stand pink/gold, gerbang, rumah, pohon,
  prop tema, plaza), 120 visual minion sebagai child "Visual",
  6 template naga di ServerStorage/DragonTemplates.
- Server tidak memakai LoadAsset lagi (0 panggilan; sisa 2 komentar).
  Visual minion disinkronkan dari child tertanam; template naga
  di-clone dari ServerStorage. Logging warn bila template/visual hilang.
- Verifikasi file hasil build: 234 MeshPart ber-MeshId (228 Workspace
  + 6 template), BlenderProps 108 anak, DragonTemplates 6.

## Optimasi performa & kuota
- StreamingEnabled true, StreamingMinRadius 64, StreamingTargetRadius
  160: map jauh tidak dimuat sekaligus (dampak kuota terbesar).
- Part Workspace 2.164 -> 1.491 (-673, -31%): ubin plaza chunky
  18 stud (493 -> ~130), bunting/pelangi/titik karpet/orb/awan/tiang
  pagar/lampu lebih jarang tapi lebih besar, dekor non-collide
  CanQuery/CanTouch false.
- AI minion hanya meng-update map yang ada pemainnya di area farming;
  minion diam/mati tidak menulis CFrame tiap tick (replikasi hemat).
- Telur stand berputar update 0.08 -> 0.25 dtk; partikel trail 18->8,
  ekor naga 4->2, kilau stand 2.5->1.2; label MaxDistance 90->60,
  papan 110->80, papan besar 220->160.

## UI orisinal (prinsip layout simulator populer, gaya sendiri)
- Mockup untuk persetujuan: ui-mockup-0.0.13.png (bar mata uang satu
  baris kecil kanan atas tetap, chip misi kiri atas, tombol besar
  berikon sisi kanan: Naga/Telur/Rebirth/Toko/Skill).
- Terpasang sekarang: tombol Toko + Skill jadi tombol sisi kanan
  62x62 berikon dengan stroke putih; tombol Naga/Telur/Rebirth panel
  menunggu persetujuan mockup. Tidak menyalin aset/ikon/nama/kode
  game lain.

## Render & perpustakaan ornamen
- Pratinjau Map 1: preview-map1-0.0.13.png (stand, gerbang, pohon,
  rumah, minion, elite, naga dari model GLB yang sama).
- Perpustakaan 16 ornamen siap patch berikut di blender-props/library/
  (.glb + .png per ornamen + contact-sheet-library.png + KATALOG.md),
  belum diunggah ke Roblox.

## Belum terverifikasi di HP pengguna
- Warna MeshPart dari Mesh asset GLB (material multi-warna menjadi
  vertex color?) dan orientasi hadap mesh in-game.
- Streaming: pop-in saat teleport antar map.
- Keterbacaan tombol sisi kanan baru di layar kecil.
