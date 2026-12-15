# Patch 0.0.24 — orientasi naga/minion definitif + performa Gemini
Publish PRIVAT Roblox version 50. Link: https://www.roblox.com/games/89499371320463
Rollback: backups/HatchADragonSimulator-0.0.23-v49.rbxl

## Keluhan pemilik
Naga MASIH membelakangi (bug berulang).

## Rantai orientasi terukur (angka, bukan tebakan)
- Blender make_chibi_dragon.py: mata y=-1,44, moncong y=-1,62,
  ekor y=+1,58 -> wajah -Y Blender.
- GLB dragon1.glb (transform node diterapkan, vertex warna):
  centroid mata gelap z=+1,518, pipi z=+1,18, ujung ekor
  z=-1,668 -> wajah +Z di file GLB.
- Template tanam build_place.py: mesh_part rot_y=0.
- Server lama: CFrame.lookAt (memetakan -Z ke target) lalu
  yaw pi (memetakan +Z ke target). Teori: wajah +Z ke target.
- Fakta in-game pemilik: membelakangi. Kesimpulan satu-satunya
  yang konsisten: konversi upload Open Cloud membalik Z,
  wajah lokal Roblox = -Z, yaw pi = flip ganda.
  dot(wajah, target) lama = -1 untuk semua arah target.
- Perbaikan: MeshYaw pi->0 (naga), pi dihapus (minion,
  facing=atan2(-look.X,-look.Z) sudah memetakan -Z ke target).
  dot(wajah, target) baru = +1,0 terverifikasi numerik untuk
  mengikuti (lookAt arah gerak), menyerang (lookAt minion),
  dan minion (3 contoh arah, dot=1,0).
- Ikut dicerminkan agar konsisten wajah -Z: overlay orn()
  z->-z + rotasi (-rx,-ry,rz), sayap heartbeat z -0,38->+0,38,
  ekor overlay z -1,05->+1,05, mulut napas LookVector*-2,6
  -> *+2,6, tanda sway/pitch/roll dinegasikan (gerakan visual
  sama, hanya orientasi yang berubah).

## Performa (perintah Gemini yang aman)
- Partikel napas: 6+rank*2 -> maks 10 per burst.
- Throttling animasi jarak jauh: >28 stud dan tidak menyerang,
  update tiap 4 frame (LOD >50 stud snap tetap).

## Tim per nama
- Gemini (pemimpin): perintah root cause flip ganda, hapus yaw
  pi, batasi partikel, throttling jarak jauh.
- Groq: review kode orientasi (flip sayap/ekor/mulut, negasi
  pitch/roll/sway diterapkan; saran overlay wajah tetap +Z
  tidak dipakai karena wajah lokal -Z).
- OpenRouter: review (root cause valid, ekonomi aman; verdict
  belum layak sebelum playtest HP dicatat).
- Cloudflare: review performa (partikel/throttling/LOD baik).
- Muse: eksekusi, pengukuran GLB, build, publish, verifikasi.

## VERIFIED
Pengukuran GLB numerik, dot product +1,0, build XML valid
v0.0.24, Lune konversi sukses, StyLua parse lolos (diff format
lama), publish v50, universe PRIVATE terbaca balik.

## SIMULATED
Dampak throttling/partikel ke FPS/kuota HP.

## NOT TESTED
HP pemilik: wajah naga ke arah gerak/target, wajah minion ke
pemain, ornamen di wajah, napas dari mulut, FPS/kuota.
AI bukan penguji pemain.
Rarity/drop/God Tier terkunci/batas skill/ekonomi tidak diubah.
Desain/ukuran/animasi lain tidak diubah. Starfall tidak
disentuh. Rp0.
